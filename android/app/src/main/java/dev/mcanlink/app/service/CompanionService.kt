package dev.mcanlink.app.service

import android.app.Notification
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.IBinder
import android.util.Log
import androidx.core.content.ContextCompat
import dev.mcanlink.app.MainActivity
import dev.mcanlink.app.features.CallsFeature
import dev.mcanlink.app.features.Presence
import dev.mcanlink.app.features.ScreenFeature
import dev.mcanlink.app.features.SmsFeature
import dev.mcanlink.app.features.StatusFeature
import dev.mcanlink.app.features.mainHandler
import dev.mcanlink.app.net.ControlServer
import dev.mcanlink.app.net.DeviceIdentity
import dev.mcanlink.app.net.Discovery
import dev.mcanlink.app.settings.SettingsStore
import dev.mcanlink.app.ui.ClipboardActivity
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/**
 * The long-lived link to the Mac.
 *
 * A `connectedDevice` foreground service (not `dataSync`, which Android 15
 * caps at 6 hours a day). While the phone screen is shared it also carries the
 * `mediaProjection` type, which Android requires for screen capture.
 */
class CompanionService : Service() {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var server: ControlServer? = null
    private var discovery: Discovery? = null
    private var projecting = false

    private val statusReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) = scheduleStatus()
    }
    private val periodicStatus = object : Runnable {
        override fun run() {
            if (ControlServer.controlSessions().isNotEmpty()) StatusFeature.broadcastNow(this@CompanionService)
            mainHandler.postDelayed(this, 60_000)
        }
    }
    private var statusPending = false
    private fun scheduleStatus() {
        if (statusPending) return
        statusPending = true
        mainHandler.postDelayed({ statusPending = false; StatusFeature.broadcastNow(this) }, 700)
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                SettingsStore.linkWanted = false
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_START_PROJECTION -> {
                goForeground(withProjection = true)
                val data = if (Build.VERSION.SDK_INT >= 33) intent.getParcelableExtra(EXTRA_DATA, Intent::class.java)
                else @Suppress("DEPRECATION") intent.getParcelableExtra(EXTRA_DATA)
                val code = intent.getIntExtra(EXTRA_CODE, 0)
                if (data != null) {
                    runCatching {
                        val projection = getSystemService(MediaProjectionManager::class.java).getMediaProjection(code, data)
                        ScreenFeature.startEncoding(this, projection)
                    }.onFailure { Log.w(TAG, "projection failed", it) }
                }
                ensureServer()
                return START_STICKY
            }
            ACTION_END_SHARING -> {
                // "Stop sharing" in the notification: tells the Mac and drops the projection.
                ScreenFeature.stop(this)
                return START_STICKY
            }
            ACTION_STOP_PROJECTION -> {
                projecting = false
                goForeground(withProjection = false)
                return START_STICKY
            }
            ACTION_REFRESH -> {
                startWatchers()
                Presence.restart(this)
                return START_STICKY
            }
        }
        SettingsStore.linkWanted = true
        goForeground(withProjection = projecting)
        ensureServer()
        return START_STICKY
    }

    private fun ensureServer() {
        if (server != null) return
        val identity = DeviceIdentity.get(this)
        val started = ControlServer(this, identity, scope).also { it.start() }
        server = started
        discovery = Discovery(this).also { it.advertise(started.port, identity.deviceId) }
        LinkState.serviceRunning.value = true
        LinkState.listeningPort.value = started.port
        startWatchers()
        Presence.restart(this)
        scope.launch { dev.mcanlink.app.update.UpdateChecker.backgroundCheck(this@CompanionService) }
        Log.i(TAG, "listening on ${started.port} as ${identity.deviceId}")
    }

    private var watchersStarted = false
    private fun startWatchers() {
        if (!watchersStarted) {
            val filter = IntentFilter().apply {
                addAction(Intent.ACTION_BATTERY_CHANGED)
                addAction(Intent.ACTION_POWER_CONNECTED)
                addAction(Intent.ACTION_POWER_DISCONNECTED)
                addAction("android.media.RINGER_MODE_CHANGED")
                addAction("android.app.action.INTERRUPTION_FILTER_CHANGED")
            }
            ContextCompat.registerReceiver(this, statusReceiver, filter, ContextCompat.RECEIVER_EXPORTED)
            mainHandler.postDelayed(periodicStatus, 60_000)
            watchersStarted = true
        }
        // These need runtime permissions, so retry whenever settings change.
        SmsFeature.startObserving(this)
        CallsFeature.startWatching(this)
    }

    private fun goForeground(withProjection: Boolean) {
        projecting = withProjection
        var type = ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE
        if (withProjection) type = type or ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
        startForeground(NOTIFICATION_ID, buildNotification(), type)
    }

    override fun onDestroy() {
        // Mark stopped first so ScreenFeature.stop doesn't ask this service to restart.
        LinkState.serviceRunning.value = false
        if (watchersStarted) runCatching { unregisterReceiver(statusReceiver) }
        mainHandler.removeCallbacks(periodicStatus)
        SmsFeature.stopObserving(this)
        CallsFeature.stopWatching(this)
        Presence.stop(this)
        ScreenFeature.stop(this)
        discovery?.stop()
        server?.stop()
        scope.cancel()
        LinkState.serviceRunning.value = false
        LinkState.listeningPort.value = 0
        super.onDestroy()
    }

    private fun buildNotification(): Notification {
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val stop = PendingIntent.getService(
            this, 1, Intent(this, CompanionService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val clipboard = PendingIntent.getActivity(
            this, 2, Intent(this, ClipboardActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val mac = LinkState.connectedMacName.value
        val builder = Notification.Builder(this, Channels.LINK)
            .setSmallIcon(dev.mcanlink.app.R.drawable.ic_stat_mcanlink)
            .setContentTitle(if (projecting) "Sharing screen with ${mac ?: "your Mac"}" else "McAnLink")
            .setContentText(
                if (projecting) "Tap Stop sharing to end it. The link stays on."
                else mac?.let { "Linked to $it" } ?: "Waiting for your Mac on this network"
            )
            .setContentIntent(open)
            .setOngoing(true)
        if (projecting) {
            val endSharing = PendingIntent.getService(
                this, 3, Intent(this, CompanionService::class.java).setAction(ACTION_END_SHARING),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
            // Only "Stop sharing" while sharing: an "Unlink" beside it was easy to
            // tap by mistake and switched the whole link (notifications too) off.
            builder.addAction(Notification.Action.Builder(null, "Stop sharing", endSharing).build())
        } else {
            builder.addAction(Notification.Action.Builder(null, "Send clipboard", clipboard).build())
            builder.addAction(Notification.Action.Builder(null, "Turn off link", stop).build())
        }
        return builder.build()
    }

    companion object {
        private const val TAG = "CompanionService"
        private const val NOTIFICATION_ID = 1
        private const val ACTION_STOP = "dev.mcanlink.app.STOP"
        private const val ACTION_START_PROJECTION = "dev.mcanlink.app.START_PROJECTION"
        private const val ACTION_STOP_PROJECTION = "dev.mcanlink.app.STOP_PROJECTION"
        private const val ACTION_END_SHARING = "dev.mcanlink.app.END_SHARING"
        private const val ACTION_REFRESH = "dev.mcanlink.app.REFRESH"
        private const val EXTRA_CODE = "code"
        private const val EXTRA_DATA = "data"

        fun start(context: Context) {
            ContextCompat.startForegroundService(context, Intent(context, CompanionService::class.java))
        }

        fun stop(context: Context) {
            context.startService(Intent(context, CompanionService::class.java).setAction(ACTION_STOP))
        }

        /** Re-checks permissions and restarts watchers after a Settings change. */
        fun refresh(context: Context) {
            if (LinkState.serviceRunning.value) {
                context.startService(Intent(context, CompanionService::class.java).setAction(ACTION_REFRESH))
            }
        }

        fun startProjection(context: Context, code: Int, data: Intent) {
            ContextCompat.startForegroundService(
                context,
                Intent(context, CompanionService::class.java).setAction(ACTION_START_PROJECTION)
                    .putExtra(EXTRA_CODE, code).putExtra(EXTRA_DATA, data)
            )
        }

        fun stopProjection(context: Context) {
            if (LinkState.serviceRunning.value) {
                context.startService(Intent(context, CompanionService::class.java).setAction(ACTION_STOP_PROJECTION))
            }
        }
    }
}
