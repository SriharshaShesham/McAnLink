package dev.mcanlink.app.ui

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.service.quicksettings.TileService
import android.widget.Toast
import dev.mcanlink.app.features.ClipboardFeature
import dev.mcanlink.app.features.HandoffFeature
import dev.mcanlink.app.features.TransferFeature
import dev.mcanlink.app.net.ControlServer
import dev.mcanlink.app.settings.Feature
import dev.mcanlink.app.settings.SettingsStore

/**
 * Invisible activity that reads the clipboard and sends it to the Mac.
 * Android 10+ only lets the focused app read the clipboard, so the tile and
 * the notification action open this for an instant.
 */
class ClipboardActivity : Activity() {
    private var sent = false

    companion object {
        /** Set by the automatic path: no toast, no animation. */
        const val EXTRA_SILENT = "silent"
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (!hasFocus || sent) return
        sent = true
        val text = ClipboardFeature.readPrimaryText(this)
        if (intent.getBooleanExtra(EXTRA_SILENT, false)) {
            // Opened by the control service after a copy: send quietly, no toast.
            if (!text.isNullOrEmpty() && SettingsStore.isEnabled(Feature.CLIPBOARD) && ControlServer.controlSessions().isNotEmpty()) {
                ClipboardFeature.sendToMac(this, text)
            }
            finish()
            overridePendingTransition(0, 0)
            return
        }
        val message = when {
            ControlServer.controlSessions().isEmpty() -> "No Mac is connected"
            !SettingsStore.isEnabled(Feature.CLIPBOARD) -> "Shared clipboard is off in Settings"
            !SettingsStore.clipboardToMac -> "Phone to Mac is off in McAnLink's Clipboard on your Mac"
            text.isNullOrEmpty() -> "The clipboard is empty"
            ClipboardFeature.sendToMac(this, text) -> "Clipboard sent to your Mac"
            else -> "Already on your Mac"
        }
        Toast.makeText(this, message, Toast.LENGTH_SHORT).show()
        finish()
    }
}

/** Share sheet target "Send to Mac": links continue on the Mac, text goes to its clipboard, files are copied. */
class ShareToMacActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val message = if (ControlServer.controlSessions().isEmpty()) "No Mac is connected" else handle(intent)
        Toast.makeText(this, message, Toast.LENGTH_SHORT).show()
        finish()
    }

    private fun handle(intent: Intent): String {
        val uris: List<Uri> = when (intent.action) {
            Intent.ACTION_SEND_MULTIPLE -> if (Build.VERSION.SDK_INT >= 33)
                intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java).orEmpty()
            else @Suppress("DEPRECATION") intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM).orEmpty()
            else -> listOfNotNull(
                if (Build.VERSION.SDK_INT >= 33) intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                else @Suppress("DEPRECATION") intent.getParcelableExtra(Intent.EXTRA_STREAM)
            )
        }
        if (uris.isNotEmpty()) {
            if (!SettingsStore.isEnabled(Feature.PHOTOS)) return "Photos and files is off in Settings"
            uris.forEach { TransferFeature.sendUri(this, it, "share") }
            return if (uris.size == 1) "Sending to your Mac" else "Sending ${uris.size} files to your Mac"
        }
        val text = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim().orEmpty()
        if (text.isEmpty()) return "Nothing to send"
        val url = Regex("https?://\\S+").find(text)?.value
        if (url != null) {
            val title = intent.getStringExtra(Intent.EXTRA_SUBJECT) ?: text.replace(url, "").trim().ifEmpty { url }
            val source = callingPackage?.let { runCatching { packageManager.getApplicationLabel(packageManager.getApplicationInfo(it, 0)).toString() }.getOrNull() } ?: "Phone"
            return if (HandoffFeature.sendToMac(url, title, source)) "Opening on your Mac" else "Continue on the other device is off in Settings"
        }
        return when {
            ClipboardFeature.sendToMac(this, text) -> "Copied to your Mac's clipboard"
            !SettingsStore.clipboardToMac -> "Phone to Mac is off in McAnLink's Clipboard on your Mac"
            else -> "Shared clipboard is off in Settings"
        }
    }
}

/** Quick Settings tile: "Send clipboard to Mac". */
class ClipboardTileService : TileService() {
    override fun onClick() {
        super.onClick()
        val intent = Intent(this, ClipboardActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (Build.VERSION.SDK_INT >= 34) {
            startActivityAndCollapse(
                android.app.PendingIntent.getActivity(this, 3, intent, android.app.PendingIntent.FLAG_IMMUTABLE)
            )
        } else {
            @Suppress("DEPRECATION") startActivityAndCollapse(intent)
        }
    }
}
