package dev.mcanlink.app.net

import android.content.Context
import android.os.Build
import android.util.Base64
import android.util.Log
import dev.mcanlink.app.features.Router
import dev.mcanlink.app.pairing.PairingCode
import dev.mcanlink.app.pairing.PairingManager
import dev.mcanlink.app.pairing.PairingRequest
import dev.mcanlink.app.service.LinkState
import dev.mcanlink.app.settings.SettingsStore
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import org.json.JSONArray
import org.json.JSONObject
import java.net.BindException
import java.net.InetSocketAddress
import java.net.SocketTimeoutException
import java.security.KeyFactory
import java.security.SecureRandom
import java.security.Signature
import java.security.spec.X509EncodedKeySpec
import java.util.concurrent.CopyOnWriteArrayList
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLServerSocket
import javax.net.ssl.SSLSocket

/**
 * The phone's TLS listener.
 *
 * Every connection goes through the same sequence before anything else is
 * parsed:
 *  1. TLS: the phone presents its Keystore certificate; the Mac pins it.
 *  2. `hello` from the Mac, whose `device_id` must be the hash of the key it
 *     sends (no self-asserted ids).
 *  3. `auth_challenge` from the phone; the Mac signs
 *     "mcanlink-auth-v1" || nonce || phoneKey || macKey with its key.
 *  4. A known Mac is in. An unknown one starts pairing: both screens show the
 *     same 6-digit code and both people must confirm.
 * Only then does the session reach [Router].
 */
class ControlServer(
    context: Context,
    private val identity: DeviceIdentity,
    private val scope: CoroutineScope,
) {
    private val appContext = context.applicationContext
    private val server: SSLServerSocket = openServer()
    private var acceptJob: Job? = null
    private val random = SecureRandom()

    val port: Int get() = server.localPort

    private fun openServer(): SSLServerSocket {
        val tls = SSLContext.getInstance("TLS").apply { init(arrayOf(identity.keyManager()), null, null) }
        val socket = tls.serverSocketFactory.createServerSocket() as SSLServerSocket
        socket.reuseAddress = true
        try {
            socket.bind(InetSocketAddress(DEFAULT_PORT))
        } catch (_: BindException) {
            socket.bind(InetSocketAddress(0))
        }
        socket.enabledProtocols = socket.supportedProtocols.filter { it == "TLSv1.3" || it == "TLSv1.2" }.toTypedArray()
        socket.needClientAuth = false
        return socket
    }

    fun start() {
        acceptJob = scope.launch {
            while (isActive && !server.isClosed) {
                val client = try {
                    server.accept() as SSLSocket
                } catch (e: Exception) {
                    if (server.isClosed) break
                    Log.w(TAG, "accept failed", e)
                    continue
                }
                launch { serve(Session(client)) }
            }
        }
    }

    fun stop() {
        acceptJob?.cancel()
        sessions.forEach { it.close() }
        runCatching { server.close() }
    }

    private suspend fun serve(session: Session) {
        val socket = session.socket
        socket.tcpNoDelay = true
        socket.soTimeout = HANDSHAKE_TIMEOUT_MS
        try {
            socket.startHandshake()
            if (!authenticate(session)) return
            socket.soTimeout = IDLE_TIMEOUT_MS
            sessions.add(session)
            onAuthenticated(session)
            if (session.channel == "screen") {
                // The Mac never writes here, so no read timeout: a dead Mac shows up
                // as a failed packet write instead.
                socket.soTimeout = 0
                Router.attachScreen(appContext, session)
                // The Mac sends nothing on this channel; block until it closes.
                while (Frames.read(session.input) != null) Unit
                return
            }
            while (true) {
                val frame = Frames.read(session.input) ?: break
                Router.handle(appContext, session, frame)
            }
        } catch (e: SocketTimeoutException) {
            Log.i(TAG, "session timed out")
        } catch (e: Exception) {
            Log.w(TAG, "session ended: ${e.message}")
        } finally {
            sessions.remove(session)
            session.close()
            onClosed(session)
        }
    }

    /** Steps 2–4 above. Returns false (and closes) on any failure. */
    private suspend fun authenticate(session: Session): Boolean {
        val first = Frames.read(session.input) ?: return false
        val hello = first.optJSONObject("hello") ?: return reject(session, "expected hello")
        val macKey = runCatching { Base64.decode(hello.getString("public_key"), Base64.DEFAULT) }.getOrNull()
            ?: return reject(session, "missing key")
        val macId = DeviceIdentity.idFor(macKey)
        if (hello.optString("device_id") != macId) return reject(session, "device id does not match key")
        session.macId = macId
        session.macKey = macKey
        session.macName = hello.optString("device_name", "Mac").take(64)
        session.channel = hello.optString("channel", "control")

        val keyB64 = Base64.encodeToString(macKey, Base64.NO_WRAP)
        val known = SettingsStore.isPaired(macId, keyB64)
        if (!known && session.channel != "control") return reject(session, "not paired")

        val nonce = ByteArray(32).also(random::nextBytes)
        session.send(helloReply(first.optLong("id")))
        session.send("auth_challenge", JSONObject()
            .put("nonce", Base64.encodeToString(nonce, Base64.NO_WRAP))
            .put("paired", known))

        val response = Frames.read(session.input)?.optJSONObject("auth_response") ?: return reject(session, "expected auth_response")
        val signature = runCatching { Base64.decode(response.getString("signature"), Base64.DEFAULT) }.getOrNull()
            ?: return reject(session, "missing signature")
        if (!verify(macKey, authMessage(nonce, identity.publicKeyBytes, macKey), signature)) {
            return reject(session, "signature check failed")
        }

        if (!known) {
            val code = PairingCode.compute(identity.publicKeyBytes, macKey, nonce)
            val decision = PairingManager.begin(appContext, PairingRequest(macId, session.macName, code))
            // If the person declines on the phone first, close the socket so the
            // blocking read below ends at once.
            val watcher = scope.launch { if (!decision.await()) session.close() }
            // Wait for the Mac to confirm or cancel; the socket timeout bounds the wait.
            var macConfirmed = false
            while (true) {
                val frame = Frames.read(session.input) ?: break
                if (frame.has("pair_confirm")) { macConfirmed = true; break }
                if (frame.has("pair_cancel")) break
            }
            watcher.cancel()
            val phoneConfirmed = macConfirmed && (withTimeoutOrNull(PAIRING_TIMEOUT_MS) { decision.await() } ?: false)
            if (!macConfirmed) PairingManager.cancel(appContext, macId)
            if (!phoneConfirmed) {
                session.send("pair_result", JSONObject().put("accepted", false))
                return reject(session, "pairing declined")
            }
            val advKey = ByteArray(32).also(random::nextBytes)
            val advB64 = Base64.encodeToString(advKey, Base64.NO_WRAP)
            SettingsStore.pairMac(macId, session.macName, keyB64, advB64)
            session.send("pair_result", JSONObject().put("accepted", true).put("adv_key", advB64))
        } else {
            SettingsStore.markSeen(macId, session.macName)
        }
        session.authenticated = true
        return true
    }

    private fun onAuthenticated(session: Session) {
        if (session.channel != "control") return
        LinkState.connectedMacName.value = session.macName
        LinkState.connectedMacId.value = session.macId
        session.send("auth_ok", JSONObject())
        session.send("capabilities", JSONObject().put("features", JSONArray(Router.capabilities(appContext))))
        Router.onConnected(appContext, session)

        // Relay broadcast events (notifications, status, live updates) to this Mac.
        val relay = scope.launch {
            LinkState.outbound.collect { body ->
                val macId = session.macId ?: return@collect
                if (body.has("notification_posted")) {
                    val pkg = body.getJSONObject("notification_posted").optString("package_name")
                    if (!SettingsStore.shouldForwardNotification(pkg, macId)) return@collect
                }
                if (body.has("notification_removed") && !SettingsStore.macAllowsNotifications(macId)) return@collect
                if (!session.send(body)) session.close()
            }
        }
        val kicker = scope.launch {
            LinkState.disconnectRequests.collect { id -> if (id == session.macId || id == ALL) session.close() }
        }
        jobs[session] = listOf(relay, kicker)
    }

    private fun onClosed(session: Session) {
        jobs.remove(session)?.forEach { it.cancel() }
        session.macId?.let { PairingManager.cancel(appContext, it) }
        if (session.channel == "screen") Router.detachScreen(session)
        if (session.channel == "control" && sessions.none { it.channel == "control" && it.macId == session.macId }) {
            session.macId?.let { id -> if (SettingsStore.linkedMacs().any { it.id == id }) SettingsStore.touchMac(id) }
            if (LinkState.connectedMacId.value == session.macId) {
                LinkState.connectedMacName.value = null
                LinkState.connectedMacId.value = null
            }
        }
    }

    private fun reject(session: Session, reason: String): Boolean {
        Log.w(TAG, "rejecting ${session.macName}: $reason")
        session.send("error", JSONObject().put("code", 401).put("message", reason))
        session.close()
        return false
    }

    private fun helloReply(replyTo: Long): JSONObject = Msg.of(
        "hello",
        JSONObject()
            .put("device_id", identity.deviceId)
            .put("device_name", deviceName())
            .put("kind", "PHONE")
            .put("public_key", Base64.encodeToString(identity.publicKeyBytes, Base64.NO_WRAP))
            .put("protocol_version", Frames.PROTOCOL_VERSION),
        replyTo
    )

    private val jobs = java.util.concurrent.ConcurrentHashMap<Session, List<Job>>()

    companion object {
        private const val TAG = "ControlServer"
        const val DEFAULT_PORT = 47123
        /** Emit on [LinkState.disconnectRequests] to drop every connected Mac. */
        const val ALL = "*"
        private const val HANDSHAKE_TIMEOUT_MS = 150_000
        private const val IDLE_TIMEOUT_MS = 60_000
        private const val PAIRING_TIMEOUT_MS = 120_000L

        /** Every authenticated session, control and screen. */
        val sessions = CopyOnWriteArrayList<Session>()

        fun controlSessions(): List<Session> = sessions.filter { it.channel == "control" && it.authenticated }

        fun deviceName(): String {
            val manufacturer = Build.MANUFACTURER.replaceFirstChar { it.uppercase() }
            val model = Build.MODEL
            return if (model.startsWith(manufacturer, ignoreCase = true)) model else "$manufacturer $model"
        }

        fun authMessage(nonce: ByteArray, phoneKey: ByteArray, macKey: ByteArray): ByteArray =
            "mcanlink-auth-v1".toByteArray() + nonce + phoneKey + macKey

        fun verify(spki: ByteArray, message: ByteArray, signature: ByteArray): Boolean = runCatching {
            val key = KeyFactory.getInstance("EC").generatePublic(X509EncodedKeySpec(spki))
            Signature.getInstance("SHA256withECDSA").run {
                initVerify(key)
                update(message)
                verify(signature)
            }
        }.getOrDefault(false)
    }
}
