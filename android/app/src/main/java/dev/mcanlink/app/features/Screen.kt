package dev.mcanlink.app.features

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.app.Activity
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Path
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import dev.mcanlink.app.settings.Permissions
import dev.mcanlink.app.settings.SettingsStore
import dev.mcanlink.app.net.ControlServer
import android.os.Bundle
import android.os.SystemClock
import android.util.Log
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import dev.mcanlink.app.net.Session
import dev.mcanlink.app.service.Channels
import dev.mcanlink.app.service.CompanionService
import kotlinx.coroutines.flow.MutableStateFlow
import org.json.JSONObject
import java.util.concurrent.CopyOnWriteArrayList
import kotlin.concurrent.thread
import kotlin.math.max
import kotlin.math.roundToInt

/**
 * Phone screen on the Mac.
 *
 * The Mac asks with `screen_start`; Android then needs the person's consent
 * (every session, by Android rule). After consent the companion service
 * becomes a mediaProjection foreground service and hands the projection to
 * [startEncoding]. Encoded H.264 goes to every attached "screen" channel as
 * packets: 1 = codec config (SPS/PPS), 2 = frame, 3 = JSON stream info.
 */
object ScreenFeature {
    private const val TAG = "Screen"
    const val PACKET_CONFIG = 1
    const val PACKET_FRAME = 2
    const val PACKET_INFO = 3

    private val sessions = CopyOnWriteArrayList<Session>()
    @Volatile private var config: ByteArray? = null
    @Volatile private var encoder: ScreenEncoder? = null
    @Volatile private var params = JSONObject()
    val active = MutableStateFlow(false)

    /** The Mac still wants the screen after Android ended sharing at lock; ask again on unlock. */
    @Volatile private var resumeWanted = false
    @Volatile private var displayOn = true
    /** Message while Android has paused sharing (screen locked); null otherwise. */
    @Volatile private var pausedMessage: String? = null
    private var awakeLock: android.os.PowerManager.WakeLock? = null

    /**
     * Until this time the accessibility service may press the share prompt's
     * button: only for a prompt this app opened to resume a session the Mac
     * already had, with the person's setting on.
     */
    @Volatile var autoAcceptUntil = 0L
        private set
    private var screenReceiver: android.content.BroadcastReceiver? = null

    /**
     * The only way a share prompt appears: the person chose to view the phone
     * on the Mac. `resume_only` (sent after a reconnect) rejoins a running
     * share but never asks again.
     */
    fun requestStart(context: Context, body: JSONObject) {
        if (encoder != null) { params = body; resumeWanted = true; encoder?.requestKeyFrame(); announce(); return }
        if (body.optBoolean("resume_only")) { announce(); return }
        params = body
        resumeWanted = true
        val intent = Intent(context, ScreenCaptureActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        // Works when the app is in front; otherwise the notification is the way in.
        runCatching { context.startActivity(intent) }
        val pending = PendingIntent.getActivity(context, 64, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        notifyUser(context, 64, "Show this phone's screen on your Mac?", "Tap, then choose Start", pending, Channels.ALERTS)
    }

    fun onConsent(context: Context, resultCode: Int, data: Intent) {
        context.getSystemService(android.app.NotificationManager::class.java).cancel(64)
        CompanionService.startProjection(context, resultCode, data)
    }

    /** Called by the service once it is a mediaProjection foreground service. */
    fun startEncoding(context: Context, projection: MediaProjection) {
        stopEncoderOnly()
        val maxSize = params.optInt("max_size", 1600).coerceIn(480, 2400)
        val bitrate = params.optInt("bitrate_kbps", 8000).coerceIn(1000, 20000) * 1000
        val e = ScreenEncoder(context, projection, maxSize, bitrate) { kind, bytes ->
            if (kind == PACKET_CONFIG) config = bytes
            sessions.forEach { s -> if (!s.writePacket(kind, bytes)) { sessions.remove(s); s.close() } }
        }
        try {
            e.start()
        } catch (t: Throwable) {
            Log.w(TAG, "encoder failed", t)
            runCatching { projection.stop() }
            broadcast("screen_state", JSONObject().put("active", false).put("error", "The phone's video encoder refused to start"))
            CompanionService.stopProjection(context)
            return
        }
        encoder = e
        active.value = true
        pausedMessage = null
        autoAcceptUntil = 0L
        holdAwake(context)
        displayOn = context.getSystemService(android.os.PowerManager::class.java).isInteractive
        watchDisplay(context.applicationContext)
        announce()
    }

    /**
     * Screen off: the projection keeps running and the encoder repeats the last
     * frame, so the Mac keeps its stream and shows "screen is off". Screen on:
     * a fresh keyframe. If Android ended sharing at lock, unlocking asks again.
     */
    private fun watchDisplay(context: Context) {
        if (screenReceiver != null) return
        val receiver = object : android.content.BroadcastReceiver() {
            override fun onReceive(c: Context, intent: Intent) {
                Log.i(TAG, "display ${intent.action} encoder=${encoder != null} resume=$resumeWanted macs=${ControlServer.controlSessions().size}")
                when (intent.action) {
                    Intent.ACTION_SCREEN_OFF -> { displayOn = false; announce() }
                    Intent.ACTION_SCREEN_ON -> {
                        displayOn = true; encoder?.requestKeyFrame(); announce()
                        // USER_PRESENT isn't reliably delivered to runtime receivers, so watch the keyguard.
                        if (encoder == null && pausedMessage != null) awaitUnlock(c.applicationContext, System.currentTimeMillis() + 60_000)
                    }
                    Intent.ACTION_USER_PRESENT -> resumeAfterUnlock(c)
                }
            }
        }
        context.registerReceiver(receiver, android.content.IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_OFF); addAction(Intent.ACTION_SCREEN_ON); addAction(Intent.ACTION_USER_PRESENT)
        })
        screenReceiver = receiver
    }

    private fun awaitUnlock(context: Context, until: Long) {
        mainHandler.postDelayed({
            if (encoder != null || pausedMessage == null || System.currentTimeMillis() > until) return@postDelayed
            val locked = context.getSystemService(android.app.KeyguardManager::class.java).isKeyguardLocked
            if (locked) awaitUnlock(context, until)
            else resumeAfterUnlock(context)
        }, 500)
    }

    private fun resumeAfterUnlock(context: Context) {
        if (encoder != null || !resumeWanted || pausedMessage == null || ControlServer.controlSessions().isEmpty()) return
        // Without auto-accept this would be an unasked-for prompt: wait for Resume on the Mac instead.
        if (!autoResumeAvailable()) return
        Log.i(TAG, "unlocked: asking to resume sharing")
        pausedMessage = "Resuming: tap Share screen on the phone if it asks."
        autoAcceptUntil = System.currentTimeMillis() + 10_000
        requestStart(context, params)
    }

    private fun autoResumeAvailable() =
        SettingsStore.autoResumeMirroring && Permissions.isDirectBuild && InputService.instance != null

    private fun unwatchDisplay(context: Context) {
        screenReceiver?.let { runCatching { context.applicationContext.unregisterReceiver(it) } }
        screenReceiver = null
    }

    /** Android ended the projection itself (screen lock on newer versions, or the system "Stop sharing" chip). */
    fun onSystemStop(context: Context) {
        val locked = context.getSystemService(android.app.KeyguardManager::class.java).isKeyguardLocked ||
            !context.getSystemService(android.os.PowerManager::class.java).isInteractive
        if (!locked) { stop(context); return }
        // Locked: pause, keep the receiver, and ask again once the person unlocks.
        stopEncoderOnly()
        config = null
        active.value = false
        displayOn = false
        pausedMessage = if (autoResumeAvailable())
            "The phone locked, so Android paused sharing. Unlock the phone (click here to wake it) and mirroring resumes by itself."
        else "The phone locked, so Android paused sharing. Unlock the phone, then click Resume sharing."
        announce()
        CompanionService.stopProjection(context)
    }

    /** Turns the display on for a click from the Mac while the phone sleeps. */
    fun wake(context: Context) {
        val pm = context.getSystemService(android.os.PowerManager::class.java)
        if (pm.isInteractive) return
        @Suppress("DEPRECATION")
        val lock = pm.newWakeLock(
            android.os.PowerManager.SCREEN_BRIGHT_WAKE_LOCK or android.os.PowerManager.ACQUIRE_CAUSES_WAKEUP, "McAnLink:wake"
        )
        lock.acquire(3_000)
    }

    /** Dims instead of sleeping while mirroring, so Android never ends sharing for a screen timeout. */
    @Suppress("DEPRECATION")
    private fun holdAwake(context: Context) {
        releaseAwake()
        if (!SettingsStore.keepAwakeWhileMirroring) return
        awakeLock = context.getSystemService(android.os.PowerManager::class.java)
            .newWakeLock(android.os.PowerManager.SCREEN_DIM_WAKE_LOCK, "McAnLink:mirroring")
            .apply { setReferenceCounted(false); acquire(4 * 60 * 60 * 1000L) }
    }

    private fun releaseAwake() {
        awakeLock?.let { if (it.isHeld) runCatching { it.release() } }
        awakeLock = null
    }

    private fun announce() {
        val e = encoder
        val paused = if (e == null) pausedMessage else null
        broadcast("screen_state", JSONObject()
            .put("active", e != null)
            .put("display_on", displayOn)
            .apply { if (paused != null) put("paused", true).put("message", paused) }
            .put("width", e?.width ?: 0)
            .put("height", e?.height ?: 0))
    }

    fun attach(context: Context, session: Session) {
        sessions.add(session)
        val e = encoder
        session.writePacket(PACKET_INFO, JSONObject().put("width", e?.width ?: 0).put("height", e?.height ?: 0).toString().toByteArray())
        config?.let { session.writePacket(PACKET_CONFIG, it) }
        e?.requestKeyFrame()
    }

    fun detach(session: Session) { sessions.remove(session) }

    fun consumeAutoAccept() { autoAcceptUntil = 0L }

    fun stop(context: Context) {
        resumeWanted = false
        pausedMessage = null
        autoAcceptUntil = 0L
        unwatchDisplay(context)
        stopEncoderOnly()
        config = null
        active.value = false
        announce()
        CompanionService.stopProjection(context)
    }

    private fun stopEncoderOnly() {
        releaseAwake()
        encoder?.stop()
        encoder = null
    }

    /** Size of the stream, for mapping Mac clicks to screen pixels. */
    fun streamSize(): Pair<Int, Int>? = encoder?.let { it.width to it.height }
}

class ScreenEncoder(
    private val context: Context,
    private val projection: MediaProjection,
    private val maxSize: Int,
    private val bitrate: Int,
    private val sink: (Int, ByteArray) -> Unit,
) {
    var width = 0; private set
    var height = 0; private set
    private lateinit var codec: MediaCodec
    private var display: VirtualDisplay? = null
    @Volatile private var running = false

    fun start() {
        val (realW, realH, dpi) = realDisplay(context)
        val scale = minOf(1.0, maxSize.toDouble() / max(realW, realH))
        width = ((realW * scale).roundToInt() / 16) * 16
        height = ((realH * scale).roundToInt() / 16) * 16

        codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        // Encoders differ in which tuning keys they accept; fall back step by step.
        var lastError: Throwable? = null
        for (level in 0..2) {
            try {
                codec.configure(format(level), null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                lastError = null
                break
            } catch (e: IllegalArgumentException) {
                lastError = e
                codec.reset()
            } catch (e: MediaCodec.CodecException) {
                lastError = e
                codec.reset()
            }
        }
        lastError?.let { throw it }
        val surface = codec.createInputSurface()
        codec.start()
        running = true

        projection.registerCallback(object : MediaProjection.Callback() {
            override fun onStop() { if (running) ScreenFeature.onSystemStop(context) }
        }, mainHandler)
        display = projection.createVirtualDisplay(
            "McAnLink", width, height, dpi,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR, surface, null, null
        )
        thread(name = "screen-encoder") { drain() }
    }

    /** Level 0: full low-latency tuning. 1: without the optional keys. 2: bare minimum at 30 fps. */
    private fun format(level: Int): MediaFormat =
        MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
            setInteger(MediaFormat.KEY_BIT_RATE, bitrate)
            setInteger(MediaFormat.KEY_FRAME_RATE, if (level < 2) 60 else 30)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
            if (level < 2) {
                // Keep frames flowing on a still screen, and repeat SPS/PPS on keyframes for late joiners.
                setLong(MediaFormat.KEY_REPEAT_PREVIOUS_FRAME_AFTER, 100_000)
                setInteger(MediaFormat.KEY_PREPEND_HEADER_TO_SYNC_FRAMES, 1)
            }
            if (level == 0) {
                setInteger(MediaFormat.KEY_PRIORITY, 0)
                if (Build.VERSION.SDK_INT >= 30) setInteger(MediaFormat.KEY_LATENCY, 1)
            }
        }

    private fun drain() {
        val info = MediaCodec.BufferInfo()
        while (running) {
            val index = try { codec.dequeueOutputBuffer(info, 10_000) } catch (_: IllegalStateException) { break }
            if (index < 0) continue
            val buffer = codec.getOutputBuffer(index)
            if (buffer != null && info.size > 0) {
                val bytes = ByteArray(info.size)
                buffer.position(info.offset)
                buffer.get(bytes)
                val kind = if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0) ScreenFeature.PACKET_CONFIG else ScreenFeature.PACKET_FRAME
                sink(kind, bytes)
            }
            runCatching { codec.releaseOutputBuffer(index, false) }
        }
    }

    fun requestKeyFrame() {
        runCatching { codec.setParameters(Bundle().apply { putInt(MediaCodec.PARAMETER_KEY_REQUEST_SYNC_FRAME, 0) }) }
    }

    fun stop() {
        running = false
        runCatching { display?.release() }
        runCatching { codec.stop(); codec.release() }
        runCatching { projection.stop() }
    }
}

internal fun realDisplay(context: Context): Triple<Int, Int, Int> {
    val wm = context.getSystemService(WindowManager::class.java)
    val dpi = context.resources.displayMetrics.densityDpi
    return if (Build.VERSION.SDK_INT >= 30) {
        val b = wm.maximumWindowMetrics.bounds
        Triple(b.width(), b.height(), dpi)
    } else {
        val m = android.util.DisplayMetrics()
        @Suppress("DEPRECATION") wm.defaultDisplay.getRealMetrics(m)
        Triple(m.widthPixels, m.heightPixels, dpi)
    }
}

/** Invisible activity that asks Android for screen-capture consent. */
class ScreenCaptureActivity : ComponentActivity() {
    private val consent = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
        val data = result.data
        if (result.resultCode == Activity.RESULT_OK && data != null) ScreenFeature.onConsent(this, result.resultCode, data)
        finish()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) {
            val manager = getSystemService(MediaProjectionManager::class.java)
            // Android 14+: ask for the whole screen only, so the dialog skips
            // the "Share one app / entire screen" picker. The Mac mirrors the
            // whole phone, and one-app capture would stream a blank screen
            // whenever the person leaves that app.
            val intent = if (Build.VERSION.SDK_INT >= 34)
                manager.createScreenCaptureIntent(android.media.projection.MediaProjectionConfig.createConfigForDefaultDisplay())
            else manager.createScreenCaptureIntent()
            consent.launch(intent)
        }
    }
}

// ---------------------------------------------------------------------------
// Remote input
// ---------------------------------------------------------------------------

/** Receives taps, swipes, text and buttons from the Mac and performs them. */
class InputService : AccessibilityService() {
    override fun onServiceConnected() { instance = this; resendCapabilities(this) }
    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (System.currentTimeMillis() < ScreenFeature.autoAcceptUntil) acceptSharePrompt()
        if (event != null && looksLikeCopy(event)) ClipboardWatch.onCopy(this)
    }

    /**
     * Android 10+ lets only the focused app read the clipboard, so a copy is
     * spotted from what it looks like: a "Copy" button or menu item tapped,
     * a "Copied" toast, or the system clipboard overlay appearing.
     */
    private fun looksLikeCopy(event: AccessibilityEvent): Boolean {
        val words = (event.text.joinToString(" ") + " " + (event.contentDescription ?: "")).lowercase()
        return when (event.eventType) {
            AccessibilityEvent.TYPE_VIEW_CLICKED ->
                words.trim() == "copy" || words.contains("copy link") || words.contains("copy text") || words.trim().startsWith("copy ")
            AccessibilityEvent.TYPE_NOTIFICATION_STATE_CHANGED -> words.contains("copied")
            AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED ->
                (event.packageName == "com.android.systemui" && (event.className?.toString()?.contains("clipboard", true) == true || words.contains("copied"))) ||
                    words.contains("copied to clipboard")
            else -> false
        }
    }

    /** Presses the share prompt's confirm button (resume only; see [ScreenFeature.autoAcceptUntil]). */
    private fun acceptSharePrompt() {
        val labels = listOf("Share screen", "Start now", "Start", "Share")
        for (window in windows) {
            val root = window.root ?: continue
            if (root.packageName?.toString() != "com.android.systemui") continue
            for (label in labels) {
                val node = root.findAccessibilityNodeInfosByText(label)
                    .firstOrNull { it.isClickable && it.isEnabled && it.text?.toString().equals(label, ignoreCase = true) }
                if (node != null && node.performAction(android.view.accessibility.AccessibilityNodeInfo.ACTION_CLICK)) {
                    ScreenFeature.consumeAutoAccept()
                    return
                }
            }
        }
    }
    override fun onInterrupt() = Unit
    override fun onDestroy() { instance = null; resendCapabilities(this); super.onDestroy() }

    companion object {
        @Volatile var instance: InputService? = null
    }
}

object InputFeature {
    private val points = ArrayList<Pair<Float, Float>>()
    private var downAt = 0L

    fun handle(context: Context, body: JSONObject) {
        // Any input wakes a sleeping phone first; system button 6 only wakes.
        // Waking works even without the accessibility service.
        ScreenFeature.wake(context)
        if (body.optInt("system_button") == 6) return
        val service = InputService.instance ?: return
        body.optJSONObject("touch")?.let { touch(service, it); return }
        body.optJSONObject("text")?.let { typeText(service, it.optString("text")); return }
        body.optJSONObject("key")?.let { key(service, it); return }
        body.optJSONObject("scroll")?.let { scroll(service, it); return }
        if (body.has("system_button")) {
            when (body.optInt("system_button")) {
                1 -> service.performGlobalAction(AccessibilityService.GLOBAL_ACTION_BACK)
                2 -> service.performGlobalAction(AccessibilityService.GLOBAL_ACTION_HOME)
                3 -> service.performGlobalAction(AccessibilityService.GLOBAL_ACTION_RECENTS)
                4 -> service.performGlobalAction(AccessibilityService.GLOBAL_ACTION_NOTIFICATIONS)
                5 -> service.performGlobalAction(AccessibilityService.GLOBAL_ACTION_LOCK_SCREEN)
            }
        }
    }

    private fun toScreen(service: Context, x: Double, y: Double): Pair<Float, Float> {
        val (w, h, _) = realDisplay(service)
        return (x.coerceIn(0.0, 1.0) * w).toFloat() to (y.coerceIn(0.0, 1.0) * h).toFloat()
    }

    private fun touch(service: InputService, t: JSONObject) {
        val p = toScreen(service, t.optDouble("x"), t.optDouble("y"))
        when (t.optInt("action")) {
            0 -> { points.clear(); points.add(p); downAt = SystemClock.uptimeMillis() }
            2 -> if (points.isNotEmpty()) points.add(p)
            1 -> {
                if (points.isEmpty()) return
                points.add(p)
                val duration = (SystemClock.uptimeMillis() - downAt).coerceIn(40, 4000)
                dispatch(service, ArrayList(points), duration)
                points.clear()
            }
        }
    }

    private fun dispatch(service: InputService, pts: List<Pair<Float, Float>>, duration: Long) {
        val path = Path().apply {
            moveTo(pts.first().first, pts.first().second)
            // A tap that barely moved stays a tap; otherwise follow the drag.
            val moved = pts.any { kotlin.math.hypot(it.first - pts.first().first, it.second - pts.first().second) > 12f }
            if (moved) pts.drop(1).forEach { lineTo(it.first, it.second) }
        }
        val stroke = GestureDescription.StrokeDescription(path, 0, duration)
        service.dispatchGesture(GestureDescription.Builder().addStroke(stroke).build(), null, null)
    }

    private fun scroll(service: InputService, s: JSONObject) {
        val (x, y) = toScreen(service, s.optDouble("x", 0.5), s.optDouble("y", 0.5))
        val (_, h, _) = realDisplay(service)
        val dy = (s.optDouble("v") * h * 0.25).toFloat()
        val dx = (s.optDouble("h") * h * 0.25).toFloat()
        dispatch(service, listOf(x to y, (x + dx) to (y + dy)), 220)
    }

    private fun focused(service: InputService): AccessibilityNodeInfo? =
        service.rootInActiveWindow?.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)

    private fun typeText(service: InputService, text: String) {
        val node = focused(service) ?: return
        val current = node.text?.toString().orEmpty().let { if (node.isShowingHintText) "" else it }
        setText(node, current + text)
    }

    private fun key(service: InputService, k: JSONObject) {
        if (k.optInt("action") != 0) return
        when (k.optInt("keycode")) {
            67 -> focused(service)?.let { node ->   // KEYCODE_DEL
                val current = node.text?.toString().orEmpty()
                if (current.isNotEmpty() && !node.isShowingHintText) setText(node, current.dropLast(1))
            }
            66 -> focused(service)?.let { node ->   // KEYCODE_ENTER
                if (Build.VERSION.SDK_INT >= 30) node.performAction(android.R.id.accessibilityActionImeEnter)
            }
            4 -> service.performGlobalAction(AccessibilityService.GLOBAL_ACTION_BACK)
            3 -> service.performGlobalAction(AccessibilityService.GLOBAL_ACTION_HOME)
        }
    }

    private fun setText(node: AccessibilityNodeInfo, text: String) {
        node.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, Bundle().apply {
            putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, text)
        })
    }
}

/** Opens the invisible clipboard reader shortly after a copy (see [InputService.looksLikeCopy]). */
object ClipboardWatch {
    @Volatile private var lastAt = 0L

    fun onCopy(context: Context) {
        if (!SettingsStore.autoSendClipboard || !Permissions.isDirectBuild) return
        // The Mac just set the clipboard: that is its own copy, not one to send back.
        if (System.currentTimeMillis() - ClipboardFeature.lastFromMacAt < 2500) return
        if (!SettingsStore.isEnabled(dev.mcanlink.app.settings.Feature.CLIPBOARD)) return
        if (ControlServer.controlSessions().isEmpty()) return
        val now = System.currentTimeMillis()
        if (now - lastAt < 1500) return
        lastAt = now
        mainHandler.postDelayed({
            runCatching {
                context.startActivity(Intent(context, dev.mcanlink.app.ui.ClipboardActivity::class.java)
                    .putExtra(dev.mcanlink.app.ui.ClipboardActivity.EXTRA_SILENT, true)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NO_ANIMATION))
            }.onFailure { Log.w("ClipboardWatch", "could not open reader: ${it.message}") }
        }, 300)
    }
}
