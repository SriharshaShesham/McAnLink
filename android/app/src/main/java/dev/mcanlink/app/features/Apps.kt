package dev.mcanlink.app.features

import android.app.AppOpsManager
import android.app.PendingIntent
import android.app.usage.StorageStatsManager
import android.app.usage.UsageStatsManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.os.Build
import android.os.Process
import android.os.storage.StorageManager
import android.provider.Settings
import android.util.Log
import androidx.core.content.ContextCompat
import androidx.core.graphics.drawable.toBitmap
import dev.mcanlink.app.net.ControlServer
import dev.mcanlink.app.net.Session
import dev.mcanlink.app.service.Channels
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.ConcurrentLinkedQueue
import java.util.concurrent.Executors

/**
 * The Mac's Apps manager.
 *
 * `apps_list` carries metadata only; icons follow in `apps_icons` batches so
 * no frame comes near the 1 MiB cap (one frame with every icon used to fail
 * silently and leave the Mac's list empty). Usage and size need "Usage access"
 * (`usage_access` says whether it is on). Uninstalls run one at a time, each
 * behind Android's own confirmation.
 */
object AppsFeature {
    private const val TAG = "Apps"
    private const val ICONS_PER_FRAME = 30
    private const val DAY = 24 * 60 * 60 * 1000L
    private val worker = Executors.newSingleThreadExecutor()

    fun send(context: Context, session: Session, replyTo: Long) = worker.execute {
        val app = context.applicationContext
        val pm = app.packageManager
        val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val infos = pm.queryIntentActivities(launcher, 0)
            .distinctBy { it.activityInfo.packageName }
            .filter { it.activityInfo.packageName != app.packageName }
            .sortedBy { it.loadLabel(pm).toString().lowercase() }

        val access = hasUsageAccess(app)
        val now = System.currentTimeMillis()
        val usage = if (access) runCatching {
            app.getSystemService(UsageStatsManager::class.java)
                .queryAndAggregateUsageStats(now - 30 * DAY, now)
        }.getOrNull() ?: emptyMap() else emptyMap()
        val storage = if (access) app.getSystemService(StorageStatsManager::class.java) else null

        val apps = JSONArray()
        for (info in infos) {
            val pkg = info.activityInfo.packageName
            val ai = info.activityInfo.applicationInfo
            val pi = runCatching { pm.getPackageInfo(pkg, 0) }.getOrNull()
            val system = ai.flags and ApplicationInfo.FLAG_SYSTEM != 0
            val o = JSONObject()
                .put("package_name", pkg)
                .put("label", info.loadLabel(pm).toString())
                .put("version", pi?.versionName ?: "")
                .put("installed_at", pi?.firstInstallTime ?: 0)
                .put("updated_at", pi?.lastUpdateTime ?: 0)
                .put("system", system)
                .put("can_uninstall", !system || ai.flags and ApplicationInfo.FLAG_UPDATED_SYSTEM_APP != 0)
            if (access) {
                val u = usage[pkg]
                o.put("last_used", u?.lastTimeUsed ?: 0)
                o.put("foreground_ms_30d", u?.totalTimeInForeground ?: 0)
                storage?.let { s ->
                    runCatching { s.queryStatsForPackage(StorageManager.UUID_DEFAULT, pkg, Process.myUserHandle()) }
                        .getOrNull()?.let { o.put("size_bytes", it.appBytes + it.dataBytes + it.cacheBytes) }
                }
            }
            apps.put(o)
        }
        session.send("apps_list", JSONObject().put("apps", apps).put("usage_access", access), replyTo)

        infos.chunked(ICONS_PER_FRAME).forEach { chunk ->
            val icons = JSONObject()
            chunk.forEach { info ->
                runCatching { icons.put(info.activityInfo.packageName, pngBase64(info.loadIcon(pm).toBitmap(64, 64))) }
            }
            if (!session.send("apps_icons", JSONObject().put("icons", icons))) return@execute
        }
    }

    fun hasUsageAccess(context: Context): Boolean {
        val ops = context.getSystemService(AppOpsManager::class.java)
        @Suppress("DEPRECATION")
        val mode = if (Build.VERSION.SDK_INT >= 29)
            ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
        else ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
        return mode == AppOpsManager.MODE_ALLOWED
    }

    /** Opens Usage access settings on the phone (or a notification that does). */
    fun promptUsageAccess(context: Context) {
        val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        runCatching { context.startActivity(intent) }
        val pending = PendingIntent.getActivity(context, 66, intent, PendingIntent.FLAG_IMMUTABLE)
        notifyUser(context, 66, "Let your Mac see app usage", "Tap, then turn on Usage access for McAnLink", pending, Channels.ALERTS)
    }

    /** Opens an app on the phone itself (the Mac falls back to this without Power mode). */
    fun launch(context: Context, pkg: String) {
        val intent = context.packageManager.getLaunchIntentForPackage(pkg)?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) ?: return
        runCatching { context.startActivity(intent) }.onFailure { Log.w(TAG, "launch $pkg", it) }
    }

    // Uninstall queue: Android confirms each app, so they go one after another.

    private const val ACTION_RESULT = "dev.mcanlink.app.UNINSTALL_RESULT"
    private val queue = ConcurrentLinkedQueue<String>()
    @Volatile private var current: String? = null
    /** Android's confirmation for [current], shown again if the Mac asks while it waits. */
    @Volatile private var pendingConfirm: Intent? = null
    private var receiver: BroadcastReceiver? = null

    fun uninstall(context: Context, packages: List<String>) {
        val app = context.applicationContext
        packages.filter { it.isNotBlank() && it != app.packageName && it !in queue && it != current }.forEach { queue.add(it) }
        ensureReceiver(app)
        if (current == null) next(app)
        else pendingConfirm?.let { showConfirm(app, current ?: return, it) }
    }

    private fun ensureReceiver(context: Context) {
        if (receiver != null) return
        val r = object : BroadcastReceiver() {
            override fun onReceive(c: Context, intent: Intent) {
                val pkg = intent.getStringExtra(PackageInstaller.EXTRA_PACKAGE_NAME) ?: current ?: return
                when (val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)) {
                    PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                        @Suppress("DEPRECATION")
                        val confirm = (if (Build.VERSION.SDK_INT >= 33) intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
                        else intent.getParcelableExtra(Intent.EXTRA_INTENT)) ?: return
                        confirm.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        pendingConfirm = confirm
                        showConfirm(c, pkg, confirm)
                    }
                    else -> {
                        c.getSystemService(android.app.NotificationManager::class.java).cancel(67)
                        pendingConfirm = null
                        val ok = status == PackageInstaller.STATUS_SUCCESS
                        report(pkg, ok, intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE))
                        current = null
                        next(c.applicationContext)
                    }
                }
            }
        }
        ContextCompat.registerReceiver(context, r, IntentFilter(ACTION_RESULT), ContextCompat.RECEIVER_NOT_EXPORTED)
        receiver = r
    }

    private fun showConfirm(context: Context, pkg: String, confirm: Intent) {
        runCatching { context.startActivity(confirm) }
        // Background starts can be blocked: the notification is the way in.
        val pending = PendingIntent.getActivity(context, 67, confirm, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val more = if (queue.isEmpty()) "" else " (${queue.size} more after this)"
        notifyUser(context, 67, "Uninstall ${label(context, pkg)}?", "Your Mac asked. Tap to confirm on the phone$more", pending, Channels.ALERTS)
    }

    private fun next(context: Context) {
        val pkg = queue.poll() ?: return
        current = pkg
        val sender = PendingIntent.getBroadcast(
            context, pkg.hashCode(),
            Intent(ACTION_RESULT).setPackage(context.packageName).putExtra(PackageInstaller.EXTRA_PACKAGE_NAME, pkg),
            PendingIntent.FLAG_MUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        ).intentSender
        try {
            context.packageManager.packageInstaller.uninstall(pkg, sender)
        } catch (t: Throwable) {
            Log.w(TAG, "uninstall $pkg", t)
            report(pkg, false, t.message)
            current = null
            next(context)
        }
    }

    private fun report(pkg: String, ok: Boolean, message: String?) {
        val body = JSONObject().put("package_name", pkg).put("ok", ok).put("remaining", queue.size)
        if (!ok && message != null) body.put("message", message)
        ControlServer.controlSessions().forEach { it.send("app_uninstall_result", body) }
    }

    private fun label(context: Context, pkg: String): String = runCatching {
        val pm = context.packageManager
        pm.getApplicationLabel(pm.getApplicationInfo(pkg, PackageManager.GET_META_DATA)).toString()
    }.getOrDefault(pkg)
}
