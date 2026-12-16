package dev.mcanlink.app.notifications

import android.app.Notification
import android.app.RemoteInput
import android.content.Intent
import android.os.Bundle
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import androidx.core.graphics.drawable.toBitmap
import dev.mcanlink.app.features.StatusFeature
import dev.mcanlink.app.features.mainHandler
import dev.mcanlink.app.features.pngBase64
import dev.mcanlink.app.net.Msg
import dev.mcanlink.app.net.Session
import dev.mcanlink.app.service.LinkState
import dev.mcanlink.app.settings.Feature
import dev.mcanlink.app.settings.SettingsStore
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.ConcurrentHashMap

/**
 * Mirrors notifications to the Mac and carries out the Mac's replies,
 * dismissals and actions.
 *
 * Android 15+ redacts one-time codes before they reach companion apps unless
 * they hold RECEIVE_SENSITIVE_NOTIFICATIONS, which third-party apps cannot;
 * that is passed along as `sensitive_redacted`. Ongoing progress
 * notifications (rides, deliveries, timers) also go out as live updates.
 */
class NotificationBridgeService : NotificationListenerService() {

    private val icons = ConcurrentHashMap<String, String>()
    private val liveKeys = ConcurrentHashMap.newKeySet<String>()

    override fun onListenerConnected() { instance = this }
    override fun onListenerDisconnected() { if (instance === this) instance = null }
    override fun onDestroy() { if (instance === this) instance = null; super.onDestroy() }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        if (sbn.packageName == packageName) return
        val n = sbn.notification
        if (n.extras.containsKey(Notification.EXTRA_MEDIA_SESSION)) {
            scheduleStatus()
            return
        }
        if (isLive(sbn)) {
            if (SettingsStore.isEnabled(Feature.LIVE_UPDATES)) {
                liveKeys.add(sbn.key)
                emit(Msg.of("live_update", liveBody(sbn)))
            }
            return
        }
        if (!sbn.isClearable) return
        if (!SettingsStore.shouldForwardNotification(sbn.packageName, macId = null)) return
        body(sbn)?.let { emit(Msg.of("notification_posted", it)) }
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification) {
        if (liveKeys.remove(sbn.key)) {
            emit(Msg.of("live_update_ended", JSONObject().put("key", sbn.key)))
            return
        }
        emit(Msg.of("notification_removed", JSONObject().put("key", sbn.key)))
    }

    private fun emit(msg: JSONObject) { LinkState.outbound.tryEmit(msg) }

    private var statusPending = false
    private fun scheduleStatus() {
        if (statusPending) return
        statusPending = true
        mainHandler.postDelayed({ statusPending = false; StatusFeature.broadcastNow(this) }, 500)
    }

    /** Sends what is in the shade now to a Mac that just connected. */
    fun resendActive(session: Session) {
        val active = runCatching { activeNotifications }.getOrNull() ?: return
        active.sortedBy { it.postTime }.takeLast(40).forEach { sbn ->
            if (sbn.packageName == packageName || !sbn.isClearable) return@forEach
            if (!SettingsStore.shouldForwardNotification(sbn.packageName, session.macId)) return@forEach
            body(sbn)?.let { session.send(Msg.of("notification_posted", it)) }
        }
    }

    /** Dismiss, run an action, or reply, as asked by the Mac. */
    fun perform(body: JSONObject) {
        val key = body.optString("key")
        if (body.optBoolean("dismiss")) {
            runCatching { cancelNotification(key) }
            return
        }
        if (!body.has("action_index")) return
        val sbn = runCatching { activeNotifications }.getOrNull()?.firstOrNull { it.key == key } ?: return
        val action = sbn.notification.actions?.getOrNull(body.optInt("action_index")) ?: return
        val reply = body.optString("reply_text")
        val inputs = action.remoteInputs
        if (reply.isNotEmpty() && !inputs.isNullOrEmpty()) {
            val fill = Intent()
            val results = Bundle().apply { inputs.forEach { putCharSequence(it.resultKey, reply) } }
            RemoteInput.addResultsToIntent(inputs, fill, results)
            runCatching { action.actionIntent.send(this, 0, fill) }
        } else {
            runCatching { action.actionIntent.send() }
        }
    }

    private fun isLive(sbn: StatusBarNotification): Boolean {
        val n = sbn.notification
        if (n.flags and Notification.FLAG_ONGOING_EVENT == 0) return false
        val extras = n.extras
        val template = extras.getString(Notification.EXTRA_TEMPLATE).orEmpty()
        return extras.getInt(Notification.EXTRA_PROGRESS_MAX, 0) > 0 ||
            extras.getBoolean(Notification.EXTRA_PROGRESS_INDETERMINATE, false) ||
            template.contains("ProgressStyle") ||
            extras.getBoolean("android.requestPromotedOngoing", false) ||
            n.category == Notification.CATEGORY_NAVIGATION ||
            (n.category == Notification.CATEGORY_PROGRESS && extras.getCharSequence(Notification.EXTRA_TITLE) != null)
    }

    private fun liveBody(sbn: StatusBarNotification): JSONObject {
        val e = sbn.notification.extras
        val max = e.getInt(Notification.EXTRA_PROGRESS_MAX, 0)
        val progress = e.getInt(Notification.EXTRA_PROGRESS, 0)
        val short = e.getCharSequence("android.shortCriticalText")?.toString()
            ?: e.getCharSequence(Notification.EXTRA_SUB_TEXT)?.toString() ?: ""
        return JSONObject()
            .put("key", sbn.key)
            .put("app_label", appLabel(sbn.packageName))
            .put("title", e.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty())
            .put("text", e.getCharSequence(Notification.EXTRA_TEXT)?.toString().orEmpty())
            .put("progress_percent", if (max > 0) progress * 100 / max else -1)
            .put("short_critical_text", short)
            .put("updated_at_ms", System.currentTimeMillis())
            .put("icon_png", icon(sbn.packageName))
    }

    private fun body(sbn: StatusBarNotification): JSONObject? {
        val extras = sbn.notification.extras
        val title = (extras.getCharSequence(Notification.EXTRA_CONVERSATION_TITLE)
            ?: extras.getCharSequence(Notification.EXTRA_TITLE))?.toString().orEmpty()
        val text = (extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
            ?: extras.getCharSequence(Notification.EXTRA_TEXT))?.toString().orEmpty()
        if (title.isEmpty() && text.isEmpty()) return null

        val actions = JSONArray()
        sbn.notification.actions?.forEachIndexed { index, action ->
            actions.put(JSONObject()
                .put("index", index)
                .put("label", action.title?.toString().orEmpty())
                .put("accepts_text", action.remoteInputs?.isNotEmpty() == true))
        }
        return JSONObject()
            .put("key", sbn.key)
            .put("package_name", sbn.packageName)
            .put("app_label", appLabel(sbn.packageName))
            .put("title", title)
            .put("text", text.take(2000))
            .put("posted_at_ms", sbn.postTime)
            .put("sensitive_redacted", text.contains("sensitive notification content hidden", ignoreCase = true))
            .put("conversation", sbn.notification.category == Notification.CATEGORY_MESSAGE)
            .put("actions", actions)
            .put("icon_png", icon(sbn.packageName))
    }

    private fun appLabel(pkg: String): String =
        runCatching { packageManager.getApplicationLabel(packageManager.getApplicationInfo(pkg, 0)).toString() }.getOrDefault(pkg)

    private fun icon(pkg: String): String = icons.getOrPut(pkg) {
        runCatching { pngBase64(packageManager.getApplicationIcon(pkg).toBitmap(48, 48)) }.getOrDefault("")
    }

    companion object {
        @Volatile var instance: NotificationBridgeService? = null
    }
}
