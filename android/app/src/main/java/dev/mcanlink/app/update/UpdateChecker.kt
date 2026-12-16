package dev.mcanlink.app.update

import android.app.DownloadManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import dev.mcanlink.app.BuildConfig
import dev.mcanlink.app.MainActivity
import dev.mcanlink.app.service.Channels
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

data class UpdateInfo(val version: String, val notes: String, val apkUrl: String, val apkName: String, val pageUrl: String)

/**
 * Checks the app's GitHub releases and offers newer versions.
 *
 * Only the direct build does this (Play builds update through Play). The
 * latest release's tag (vX.Y.Z) is compared with this build's versionName;
 * "Update" downloads the release's Android APK and opens the system
 * installer, which always asks the person to confirm.
 *
 * The update must be signed with the same key as the installed app, so
 * release APKs have to come from the same signing setup.
 */
object UpdateChecker {
    val available = MutableStateFlow<UpdateInfo?>(null)
    val downloading = MutableStateFlow(false)
    private const val PREFS = "mcanlink.update"
    private const val NOTIFICATION_ID = 70

    val enabled: Boolean get() = BuildConfig.UPDATE_REPO.isNotEmpty()

    sealed interface Result {
        data class Newer(val info: UpdateInfo) : Result
        data object UpToDate : Result
        data class Failed(val message: String) : Result
    }

    /**
     * Stable: the latest release. Nightly (Settings › Nightly builds): the
     * newest of the recent releases, pre-releases included. Releases say
     * "Build: N" in their notes; a higher N than this app's versionCode is newer.
     */
    suspend fun check(context: Context): Result = withContext(Dispatchers.IO) {
        if (!enabled) return@withContext Result.UpToDate
        val nightly = dev.mcanlink.app.settings.SettingsStore.nightlyUpdates
        val url = URL("https://api.github.com/repos/${BuildConfig.UPDATE_REPO}/" + if (nightly) "releases?per_page=20" else "releases/latest")
        val conn = (url.openConnection() as HttpURLConnection).apply {
            connectTimeout = 10_000; readTimeout = 10_000
            setRequestProperty("Accept", "application/vnd.github+json")
            setRequestProperty("User-Agent", "McAnLink-Updater")
        }
        try {
            when (conn.responseCode) {
                200 -> Unit
                404 -> return@withContext Result.Failed(if (nightly) "No releases published yet" else "No release published yet")
                else -> return@withContext Result.Failed("GitHub answered ${conn.responseCode}")
            }
            val text = conn.inputStream.bufferedReader().readText()
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putLong("last_check", System.currentTimeMillis()).apply()
            val releases = if (nightly) org.json.JSONArray(text).let { a -> (0 until a.length()).map { a.getJSONObject(it) } }
                           else listOf(JSONObject(text))
            val candidates = releases.filter { !it.optBoolean("draft") }.mapNotNull { toInfo(it) }
            val best = candidates.maxWithOrNull(compareBy<Pair<UpdateInfo, Int?>> { it.second ?: 0 }.thenComparator { a, b -> compare(a.first.version, b.first.version) })
            if (best == null) { available.value = null; return@withContext Result.UpToDate }
            val (info, build) = best
            val newer = if (build != null) build > BuildConfig.VERSION_CODE else compare(info.version, BuildConfig.VERSION_NAME) > 0
            if (!newer) { available.value = null; return@withContext Result.UpToDate }
            available.value = info
            Result.Newer(info)
        } catch (e: Exception) {
            Result.Failed(e.message ?: "Couldn't reach GitHub")
        } finally {
            conn.disconnect()
        }
    }

    private val buildLine = Regex("""(?im)^\W*build:?\s*(\d+)""")

    /** A release with an Android APK, and its build number when the notes give one. */
    private fun toInfo(json: JSONObject): Pair<UpdateInfo, Int?>? {
        val assets = json.optJSONArray("assets") ?: return null
        for (i in 0 until assets.length()) {
            val a = assets.getJSONObject(i)
            val name = a.optString("name")
            if (name.endsWith(".apk") && name.contains("android", ignoreCase = true)) {
                val body = json.optString("body").trim()
                val version = json.optString("name").ifBlank { json.optString("tag_name") }.removePrefix("McAnLink ").removePrefix("v").trim()
                val build = buildLine.find(body)?.groupValues?.get(1)?.toIntOrNull()
                val notes = body.lines().filterNot { buildLine.matches(it) || buildLine.containsMatchIn(it) && it.length < 20 }.joinToString("\n").trim()
                return UpdateInfo(version, notes, a.optString("browser_download_url"), name, json.optString("html_url")) to build
            }
        }
        return null
    }

    /** Background check every few hours (more often for nightly); notifies once per new version. */
    suspend fun backgroundCheck(context: Context) {
        if (!enabled) return
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val every = if (dev.mcanlink.app.settings.SettingsStore.nightlyUpdates) 2 * 3600_000L else 6 * 3600_000L
        if (System.currentTimeMillis() - prefs.getLong("last_check", 0) < every) return
        val result = check(context)
        if (result is Result.Newer && prefs.getString("notified", null) != result.info.version) {
            prefs.edit().putString("notified", result.info.version).apply()
            val open = PendingIntent.getActivity(
                context, NOTIFICATION_ID,
                Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                PendingIntent.FLAG_IMMUTABLE
            )
            val n = NotificationCompat.Builder(context, Channels.FROM_MAC)
                .setSmallIcon(android.R.drawable.stat_sys_download_done)
                .setContentTitle("McAnLink ${result.info.version} is available")
                .setContentText("Tap to update")
                .setContentIntent(open)
                .setAutoCancel(true)
                .build()
            context.getSystemService(NotificationManager::class.java).notify(NOTIFICATION_ID, n)
        }
    }

    /** Numeric comparison of dotted versions: 0.10.0 > 0.9.2. */
    fun compare(a: String, b: String): Int {
        val x = a.split('.', '-').map { it.toIntOrNull() ?: 0 }
        val y = b.split('.', '-').map { it.toIntOrNull() ?: 0 }
        for (i in 0 until maxOf(x.size, y.size)) {
            val d = (x.getOrElse(i) { 0 }).compareTo(y.getOrElse(i) { 0 })
            if (d != 0) return d
        }
        return 0
    }

    fun canInstall(context: Context): Boolean =
        Build.VERSION.SDK_INT < 26 || context.packageManager.canRequestPackageInstalls()

    fun installPermissionIntent(context: Context): Intent =
        Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${context.packageName}"))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

    /** Downloads the APK, then opens the system installer for it. */
    fun download(context: Context, info: UpdateInfo) {
        val app = context.applicationContext
        val dir = File(app.getExternalFilesDir(null), "updates").apply { mkdirs() }
        dir.listFiles()?.forEach { it.delete() }
        val file = File(dir, info.apkName)
        val dm = app.getSystemService(DownloadManager::class.java)
        val id = dm.enqueue(
            DownloadManager.Request(Uri.parse(info.apkUrl))
                .setTitle("McAnLink ${info.version}")
                .setDescription("Downloading update")
                .setMimeType("application/vnd.android.package-archive")
                .setDestinationUri(Uri.fromFile(file))
                .setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE)
        )
        downloading.value = true
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(ctx: Context, intent: Intent) {
                if (intent.getLongExtra(DownloadManager.EXTRA_DOWNLOAD_ID, -1) != id) return
                runCatching { app.unregisterReceiver(this) }
                downloading.value = false
                if (file.exists() && file.length() > 0) install(app, file)
            }
        }
        ContextCompat.registerReceiver(app, receiver, IntentFilter(DownloadManager.ACTION_DOWNLOAD_COMPLETE), ContextCompat.RECEIVER_EXPORTED)
    }

    /**
     * Opens the system installer. Android blocks that from the background, so
     * a "tap to install" notification is posted too.
     */
    private fun install(context: Context, file: File) {
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.files", file)
        val intent = Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        val tap = PendingIntent.getActivity(context, NOTIFICATION_ID + 1, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val n = NotificationCompat.Builder(context, Channels.FROM_MAC)
            .setSmallIcon(android.R.drawable.stat_sys_download_done)
            .setContentTitle("McAnLink update downloaded")
            .setContentText("Tap to install")
            .setContentIntent(tap)
            .setAutoCancel(true)
            .build()
        context.getSystemService(NotificationManager::class.java).notify(NOTIFICATION_ID, n)
        runCatching { context.startActivity(intent) }
    }
}
