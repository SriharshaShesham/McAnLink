package dev.mcanlink.app.features

import android.Manifest
import android.content.ClipboardManager
import android.content.Context
import android.content.pm.PackageManager
import android.util.Log
import dev.mcanlink.app.settings.Permissions
import java.util.Locale

/**
 * Spots every clipboard change on the phone, keyboard copies included.
 *
 * Android 10+ won't let a background app read the clipboard, but it does log
 * "Denying clipboard access to <package>" each time it skips our change
 * listener. With READ_LOGS (granted once over adb, from the Mac's Settings ›
 * Clipboard) we watch for that line and open the invisible reader, which can
 * read the clipboard because it briefly has focus. Starting the reader from
 * the background also needs "display over other apps", granted the same way,
 * or the control service.
 *
 * Android 13+ asks the person to approve log access, and only while the app
 * is in front, so [start] is called from the main screen. Direct build only.
 */
object ClipboardLogWatch {
    private const val TAG = "ClipboardLogWatch"
    @Volatile private var process: Process? = null
    private var listener: ClipboardManager.OnPrimaryClipChangedListener? = null

    fun isGranted(context: Context): Boolean =
        Permissions.isDirectBuild &&
            context.checkSelfPermission(Manifest.permission.READ_LOGS) == PackageManager.PERMISSION_GRANTED

    fun start(context: Context) {
        if (!isGranted(context) || process?.isAlive == true) return
        val app = context.applicationContext
        if (listener == null) {
            // Our listener is what makes the system log each denied change.
            val l = ClipboardManager.OnPrimaryClipChangedListener { }
            app.getSystemService(ClipboardManager::class.java).addPrimaryClipChangedListener(l)
            listener = l
        }
        val since = System.currentTimeMillis().let { String.format(Locale.US, "%d.%03d", it / 1000, it % 1000) }
        val needle = "clipboard access to ${app.packageName}"
        Thread({
            try {
                val p = Runtime.getRuntime().exec(arrayOf("logcat", "-T", since, "-v", "brief", "ClipboardService:E", "*:S"))
                process = p
                p.inputStream.bufferedReader().useLines { lines ->
                    lines.forEach { line -> if (line.contains(needle)) ClipboardWatch.onCopy(app) }
                }
            } catch (e: Exception) {
                Log.w(TAG, "log watch ended: ${e.message}")
            } finally {
                process = null
            }
        }, "clipboard-log").apply { isDaemon = true }.start()
        resendCapabilities(app)
    }
}
