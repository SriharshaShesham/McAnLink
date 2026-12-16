package dev.mcanlink.app.features

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.background
import androidx.compose.material3.Text
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import androidx.activity.compose.setContent
import dev.mcanlink.app.net.Session
import dev.mcanlink.app.service.Channels
import dev.mcanlink.app.ui.DisplayStyle
import dev.mcanlink.app.ui.EyebrowStyle
import dev.mcanlink.app.ui.McAnLinkTheme
import dev.mcanlink.app.ui.OutlineButton
import dev.mcanlink.app.ui.Peacock
import dev.mcanlink.app.ui.PrimaryButton
import dev.mcanlink.app.ui.SubtitleStyle
import org.json.JSONObject
import java.nio.ByteBuffer
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.PrivateKey
import java.security.Signature
import java.security.spec.ECGenParameterSpec
import java.util.concurrent.ConcurrentHashMap

/**
 * Unlock or approve on the Mac with this phone (opt-in, power mode).
 *
 * A separate Keystore key that can only sign after a strong biometric check.
 * The Mac registers its public key once, then sends a fresh challenge each
 * time; the person sees what is being approved and confirms with a
 * fingerprint. Presence alone never approves anything.
 */
object UnlockFeature {
    private const val ALIAS = "mcanlink-unlock-v1"
    private const val NOTIFICATION_ID = 66

    data class Challenge(val session: Session, val nonce: ByteArray, val purpose: String, val detail: String, val expiresAt: Long)
    private val pending = ConcurrentHashMap<String, Challenge>()

    fun canUseBiometrics(context: Context): Boolean =
        BiometricManager.from(context).canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_STRONG) == BiometricManager.BIOMETRIC_SUCCESS

    private fun publicKey(): ByteArray {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        ks.getCertificate(ALIAS)?.publicKey?.let { return it.encoded }
        val spec = KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_SIGN)
            .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
            .setDigests(KeyProperties.DIGEST_SHA256)
            .setUserAuthenticationRequired(true)
            .setInvalidatedByBiometricEnrollment(true)
            .apply {
                if (Build.VERSION.SDK_INT >= 30) setUserAuthenticationParameters(0, KeyProperties.AUTH_BIOMETRIC_STRONG)
                else @Suppress("DEPRECATION") setUserAuthenticationValidityDurationSeconds(-1)
            }
            .build()
        return KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, "AndroidKeyStore")
            .apply { initialize(spec) }.generateKeyPair().public.encoded
    }

    private fun privateKey(): PrivateKey =
        KeyStore.getInstance("AndroidKeyStore").apply { load(null) }.getKey(ALIAS, null) as PrivateKey

    fun register(context: Context, session: Session, replyTo: Long) {
        if (!canUseBiometrics(context)) {
            session.send("unlock_key", JSONObject().put("error", "Set up a fingerprint or face unlock on the phone first"), replyTo)
            return
        }
        val key = runCatching { publicKey() }.getOrElse {
            session.send("unlock_key", JSONObject().put("error", it.message ?: "Key creation failed"), replyTo); return
        }
        session.send("unlock_key", JSONObject().put("public_key", Base64.encodeToString(key, Base64.NO_WRAP)), replyTo)
    }

    fun challenge(context: Context, session: Session, body: JSONObject) {
        val nonce = Base64.decode(body.optString("nonce"), Base64.DEFAULT)
        val expires = body.optLong("expires_at_ms")
        if (nonce.size != 32 || expires < System.currentTimeMillis()) return
        val id = Base64.encodeToString(nonce, Base64.NO_WRAP or Base64.URL_SAFE)
        pending[id] = Challenge(session, nonce, body.optString("purpose", "SCREEN_UNLOCK"), body.optString("detail"), expires)
        val intent = Intent(context, UnlockActivity::class.java).putExtra("id", id).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        runCatching { context.startActivity(intent) }
        val tap = PendingIntent.getActivity(context, NOTIFICATION_ID, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        notifyUser(context, NOTIFICATION_ID, "Unlock ${session.macName}?", "Tap and confirm with your fingerprint", tap, Channels.ALERTS)
    }

    fun get(id: String): Challenge? = pending[id]?.takeIf { it.expiresAt > System.currentTimeMillis() }

    fun message(c: Challenge): ByteArray =
        "mcanlink-unlock-v1".toByteArray() + c.nonce + c.purpose.toByteArray() +
            ByteBuffer.allocate(8).putLong(c.expiresAt).array()

    fun respond(context: Context, id: String, signature: ByteArray?) {
        val c = pending.remove(id) ?: return
        context.getSystemService(android.app.NotificationManager::class.java).cancel(NOTIFICATION_ID)
        c.session.send("unlock_response", JSONObject()
            .put("nonce", Base64.encodeToString(c.nonce, Base64.NO_WRAP))
            .put("approved", signature != null)
            .put("signature", signature?.let { Base64.encodeToString(it, Base64.NO_WRAP) } ?: ""))
    }

    fun signer(): Signature = Signature.getInstance("SHA256withECDSA").apply { initSign(privateKey()) }
}

/** Shows what the Mac is asking for, then runs the biometric prompt. */
class UnlockActivity : FragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val id = intent.getStringExtra("id").orEmpty()
        val challenge = UnlockFeature.get(id)
        if (challenge == null) { finish(); return }
        val what = if (challenge.purpose == "APPROVE_PROMPT") "Approve on ${challenge.session.macName}?" else "Unlock ${challenge.session.macName}?"
        setContent {
            McAnLinkTheme {
                Box(Modifier.fillMaxSize().background(Peacock.groundBrush).safeDrawingPadding().padding(24.dp)) {
                    Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
                        Text(challenge.session.macName.uppercase(), style = EyebrowStyle)
                        Text(what, style = DisplayStyle.copy(fontSize = 32.sp))
                        Text(challenge.detail.ifBlank { "Your Mac is asking to unlock with this phone." }, style = SubtitleStyle.copy(fontSize = 15.sp))
                        PrimaryButton("Confirm with fingerprint", Modifier.fillMaxWidth()) { prompt(id, challenge, what) }
                        OutlineButton("Not me, keep it locked", Modifier.fillMaxWidth(), destructive = true) {
                            UnlockFeature.respond(this@UnlockActivity, id, null); finish()
                        }
                    }
                }
            }
        }
        if (savedInstanceState == null) prompt(id, challenge, what)
    }

    private fun prompt(id: String, challenge: UnlockFeature.Challenge, title: String) {
        val signature = runCatching { UnlockFeature.signer() }.getOrElse {
            UnlockFeature.respond(this, id, null); finish(); return
        }
        val prompt = BiometricPrompt(this, ContextCompat.getMainExecutor(this), object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                val s = result.cryptoObject?.signature ?: return
                s.update(UnlockFeature.message(challenge))
                UnlockFeature.respond(this@UnlockActivity, id, s.sign())
                finish()
            }
            override fun onAuthenticationError(errorCode: Int, errString: CharSequence) = Unit
        })
        prompt.authenticate(
            BiometricPrompt.PromptInfo.Builder()
                .setTitle(title)
                .setSubtitle(challenge.detail.ifBlank { "McAnLink" })
                .setNegativeButtonText("Cancel")
                .setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG)
                .build(),
            BiometricPrompt.CryptoObject(signature)
        )
    }
}
