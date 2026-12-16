package dev.mcanlink.app.features

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.app.PendingIntent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.provider.MediaStore
import android.provider.Settings
import android.util.Base64
import androidx.core.graphics.drawable.toBitmap
import dev.mcanlink.app.net.Session
import dev.mcanlink.app.service.Channels
import dev.mcanlink.app.settings.Feature
import dev.mcanlink.app.settings.SettingsStore
import dev.mcanlink.app.settings.TextKeys
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream

object ClipboardFeature {
    /** The last text the Mac set, so the phone never echoes it straight back. */
    @Volatile private var lastFromMac: String? = null
    /** When the Mac last set the clipboard; that change is not a copy to send back. */
    @Volatile var lastFromMacAt = 0L
        private set

    fun setFromMac(context: Context, body: JSONObject) {
        if (!SettingsStore.clipboardToPhone) return
        val text = body.optString("text").takeIf { it.isNotEmpty() }
        val image = body.optString("image_png").takeIf { it.isNotEmpty() }
        mainHandler.post {
            val cm = context.getSystemService(ClipboardManager::class.java)
            when {
                text != null -> {
                    lastFromMac = text
                    lastFromMacAt = System.currentTimeMillis()
                    cm.setPrimaryClip(ClipData.newPlainText("From Mac", text))
                }
                image != null -> {
                    // Images land in Pictures/McAnLink and the clipboard gets their content URI.
                    val bytes = Base64.decode(image, Base64.DEFAULT)
                    val uri = TransferFeature.saveImage(context, "Clipboard ${System.currentTimeMillis()}.png", bytes)
                    lastFromMacAt = System.currentTimeMillis()
                    if (uri != null) cm.setPrimaryClip(ClipData.newUri(context.contentResolver, "From Mac", uri))
                }
            }
        }
    }

    /** Called from a foreground UI (tile, notification action, share sheet). */
    fun sendToMac(context: Context, text: String): Boolean {
        if (!SettingsStore.isEnabled(Feature.CLIPBOARD) || !SettingsStore.clipboardToMac || text.isEmpty() || text == lastFromMac) return false
        broadcast("clipboard_set", JSONObject().put("text", text.take(256 * 1024)))
        return true
    }

    /** Reads the clipboard; only works while one of our activities has focus (Android 10+ rule). */
    fun readPrimaryText(context: Context): String? {
        val clip = context.getSystemService(ClipboardManager::class.java).primaryClip ?: return null
        if (clip.itemCount == 0) return null
        return clip.getItemAt(0).coerceToText(context)?.toString()
    }
}

object HandoffFeature {
    private var nextId = 300

    fun fromMac(context: Context, body: JSONObject) {
        val url = body.optString("url").takeIf { it.startsWith("http://") || it.startsWith("https://") } ?: return
        val title = body.optString("title").ifBlank { url }
        val source = body.optString("source_app").ifBlank { "your Mac" }
        val open = PendingIntent.getActivity(
            context, nextId,
            Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE
        )
        notifyUser(context, nextId++, "Continue from $source", title, open)
    }

    fun sendToMac(url: String, title: String, sourceApp: String): Boolean {
        if (!SettingsStore.isEnabled(Feature.CONTINUE)) return false
        broadcast("handoff_activity", JSONObject()
            .put("url", url).put("title", title).put("source_app", sourceApp)
            .put("created_at_ms", System.currentTimeMillis()))
        return true
    }
}

object HotspotFeature {
    /** Sends the hotspot name and password the person saved in Settings. */
    fun offer(context: Context, session: Session) {
        if (!SettingsStore.isEnabled(Feature.HOTSPOT)) return
        val ssid = SettingsStore.text(TextKeys.HOTSPOT_SSID)
        if (ssid.isBlank()) return
        session.send("hotspot_offer", JSONObject()
            .put("ssid", ssid)
            .put("passphrase", SettingsStore.text(TextKeys.HOTSPOT_PASS)))
    }

    fun offerToAll(context: Context) {
        dev.mcanlink.app.net.ControlServer.controlSessions().forEach { offer(context, it) }
    }

    /** Apps can't switch tethering on, so the person gets one tap to the right screen. */
    fun askToEnable(context: Context) {
        val tether = Intent("android.settings.TETHER_SETTINGS").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val intent = if (tether.resolveActivity(context.packageManager) != null) tether
        else Intent(Settings.ACTION_WIRELESS_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val pending = PendingIntent.getActivity(context, 63, intent, PendingIntent.FLAG_IMMUTABLE)
        notifyUser(context, 63, "Your Mac wants to use your hotspot", "Tap to turn on the hotspot", pending, Channels.ALERTS)
    }
}

internal fun pngBase64(bitmap: Bitmap): String {
    val out = ByteArrayOutputStream()
    bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
    return Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
}

internal fun jpegBase64(bitmap: Bitmap, quality: Int = 75): String {
    val out = ByteArrayOutputStream()
    bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)
    return Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
}

@Suppress("unused")
internal fun decodeBitmap(bytes: ByteArray): Bitmap? = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)

@Suppress("unused")
private val keepMediaStoreImport = MediaStore.AUTHORITY
