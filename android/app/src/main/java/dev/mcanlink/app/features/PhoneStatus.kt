package dev.mcanlink.app.features

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.media.session.MediaController
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.BatteryManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.telephony.TelephonyManager
import androidx.core.app.NotificationCompat
import dev.mcanlink.app.net.Msg
import dev.mcanlink.app.notifications.NotificationBridgeService
import dev.mcanlink.app.service.Channels
import dev.mcanlink.app.service.LinkState
import org.json.JSONObject

/** Sends one message to every connected Mac. */
internal fun broadcast(type: String, body: JSONObject) {
    LinkState.outbound.tryEmit(Msg.of(type, body))
}

internal val mainHandler = Handler(Looper.getMainLooper())

object StatusFeature {

    fun snapshot(context: Context): JSONObject {
        val battery = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val level = battery?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
        val scale = battery?.getIntExtra(BatteryManager.EXTRA_SCALE, 100) ?: 100
        val status = battery?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
        val charging = status == BatteryManager.BATTERY_STATUS_CHARGING || status == BatteryManager.BATTERY_STATUS_FULL

        val nm = context.getSystemService(NotificationManager::class.java)
        val audio = context.getSystemService(AudioManager::class.java)

        return JSONObject()
            .put("battery_percent", if (level >= 0) level * 100 / scale.coerceAtLeast(1) else -1)
            .put("charging", charging)
            .put("network_type", networkType(context))
            .put("signal_bars", signalBars(context))
            .put("do_not_disturb", nm.currentInterruptionFilter > NotificationManager.INTERRUPTION_FILTER_ALL)
            .put("dnd_access", nm.isNotificationPolicyAccessGranted)
            .put("ringer_mode", when (audio.ringerMode) {
                AudioManager.RINGER_MODE_SILENT -> "silent"
                AudioManager.RINGER_MODE_VIBRATE -> "vibrate"
                else -> "normal"
            })
            .put("media", mediaSnapshot(context) ?: JSONObject.NULL)
            .apply {
                runCatching {
                    val fs = android.os.StatFs(android.os.Environment.getDataDirectory().path)
                    put("storage_total", fs.totalBytes); put("storage_free", fs.availableBytes)
                }
                put("model", "${Build.MANUFACTURER.replaceFirstChar { it.uppercase() }} ${Build.MODEL}")
                put("android", Build.VERSION.RELEASE)
                put("apps_count", runCatching {
                    context.packageManager.queryIntentActivities(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0)
                        .distinctBy { it.activityInfo.packageName }.size
                }.getOrDefault(0))
            }
    }

    fun broadcastNow(context: Context) = broadcast("phone_status", snapshot(context))

    private fun networkType(context: Context): String {
        val cm = context.getSystemService(ConnectivityManager::class.java)
        val caps = cm.getNetworkCapabilities(cm.activeNetwork) ?: return "Offline"
        return when {
            caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> "Wi-Fi"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "Ethernet"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "Mobile data"
            else -> "Connected"
        }
    }

    private fun signalBars(context: Context): Int = runCatching {
        val tm = context.getSystemService(TelephonyManager::class.java)
        if (Build.VERSION.SDK_INT >= 28) tm.signalStrength?.level ?: -1 else -1
    }.getOrDefault(-1)

    // ---- Media ------------------------------------------------------------

    private fun controller(context: Context): MediaController? = runCatching {
        val msm = context.getSystemService(MediaSessionManager::class.java)
        val sessions = msm.getActiveSessions(ComponentName(context, NotificationBridgeService::class.java))
        sessions.firstOrNull { it.playbackState?.state == PlaybackState.STATE_PLAYING } ?: sessions.firstOrNull()
    }.getOrNull()

    private fun mediaSnapshot(context: Context): JSONObject? {
        val c = controller(context) ?: return null
        val meta = c.metadata ?: return null
        val title = meta.getString(MediaMetadata.METADATA_KEY_TITLE) ?: return null
        val appLabel = runCatching {
            context.packageManager.getApplicationLabel(context.packageManager.getApplicationInfo(c.packageName, 0)).toString()
        }.getOrDefault(c.packageName)
        return JSONObject()
            .put("title", title)
            .put("artist", meta.getString(MediaMetadata.METADATA_KEY_ARTIST) ?: "")
            .put("app", appLabel)
            .put("playing", c.playbackState?.state == PlaybackState.STATE_PLAYING)
    }

    fun mediaControl(context: Context, action: String) {
        val controls = controller(context)?.transportControls ?: return
        when (action) {
            "play_pause" -> {
                val playing = controller(context)?.playbackState?.state == PlaybackState.STATE_PLAYING
                if (playing) controls.pause() else controls.play()
            }
            "play" -> controls.play()
            "pause" -> controls.pause()
            "next" -> controls.skipToNext()
            "previous" -> controls.skipToPrevious()
        }
        mainHandler.postDelayed({ broadcastNow(context) }, 400)
    }

    // ---- Do Not Disturb ---------------------------------------------------

    fun setDoNotDisturb(context: Context, on: Boolean) {
        val nm = context.getSystemService(NotificationManager::class.java)
        if (!nm.isNotificationPolicyAccessGranted) {
            askForPolicyAccess(context)
            return
        }
        nm.setInterruptionFilter(if (on) NotificationManager.INTERRUPTION_FILTER_PRIORITY else NotificationManager.INTERRUPTION_FILTER_ALL)
        broadcastNow(context)
    }

    private fun askForPolicyAccess(context: Context) {
        val intent = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val pending = PendingIntent.getActivity(context, 61, intent, PendingIntent.FLAG_IMMUTABLE)
        notifyUser(context, 61, "Let your Mac set Do Not Disturb", "Tap and allow McAnLink under Do Not Disturb access", pending)
    }
}

/** Posts a tappable notification on the "From your Mac" channel. */
internal fun notifyUser(context: Context, id: Int, title: String, text: String, tap: PendingIntent?, channel: String = Channels.FROM_MAC) {
    val n = NotificationCompat.Builder(context, channel)
        .setSmallIcon(dev.mcanlink.app.R.drawable.ic_stat_mcanlink)
        .setContentTitle(title)
        .setContentText(text)
        .setStyle(NotificationCompat.BigTextStyle().bigText(text))
        .setAutoCancel(true)
        .apply { if (tap != null) setContentIntent(tap) }
        .build()
    context.getSystemService(NotificationManager::class.java).notify(id, n)
}

/** Rings the phone at alarm volume until stopped or 30 seconds pass. */
object FindPhone {
    private var player: MediaPlayer? = null
    private const val NOTIFICATION_ID = 62

    fun ring(context: Context) = mainHandler.post {
        stop()
        val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM) ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
        val audio = context.getSystemService(AudioManager::class.java)
        runCatching { audio.setStreamVolume(AudioManager.STREAM_ALARM, audio.getStreamMaxVolume(AudioManager.STREAM_ALARM), 0) }
        player = MediaPlayer().apply {
            setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build())
            setDataSource(context, uri)
            isLooping = true
            prepare()
            start()
        }
        val stopIntent = PendingIntent.getBroadcast(
            context, NOTIFICATION_ID,
            Intent(context, StopRingReceiver::class.java),
            PendingIntent.FLAG_IMMUTABLE
        )
        notifyUser(context, NOTIFICATION_ID, "Your Mac is ringing this phone", "Tap to stop", stopIntent, Channels.ALERTS)
        mainHandler.postDelayed({ stop() }, 30_000)
    }

    fun stop() {
        player?.runCatching { stop(); release() }
        player = null
    }
}

class StopRingReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        FindPhone.stop()
        context.getSystemService(NotificationManager::class.java).cancel(62)
    }
}
