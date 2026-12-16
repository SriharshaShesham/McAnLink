package dev.mcanlink.app.features

import android.content.Context
import android.util.Log
import dev.mcanlink.app.net.Msg
import dev.mcanlink.app.net.NotificationAccess
import dev.mcanlink.app.net.Session
import dev.mcanlink.app.notifications.NotificationBridgeService
import dev.mcanlink.app.settings.Feature
import dev.mcanlink.app.settings.Permissions
import dev.mcanlink.app.settings.SettingsStore
import org.json.JSONObject

/**
 * Dispatches messages from an authenticated Mac to the feature that owns
 * them. Every handler checks its feature switch first, so turning a feature
 * off in Settings stops it even for a Mac that keeps asking.
 */
object Router {
    private const val TAG = "Router"

    fun capabilities(context: Context): List<String> = buildList {
        add("STATUS"); add("FIND_PHONE")
        if (NotificationAccess.isGranted(context) && SettingsStore.isEnabled(Feature.NOTIFICATIONS)) add("NOTIFICATIONS")
        if (SettingsStore.isEnabled(Feature.CLIPBOARD)) {
            add("CLIPBOARD_TO_PHONE"); add("CLIPBOARD_FROM_PHONE")
            // Every copy, keyboard included, once the Mac has granted log access over adb.
            if (ClipboardLogWatch.isGranted(context)) add("CLIPBOARD_AUTO")
        }
        if (SettingsStore.isEnabled(Feature.PHOTOS)) {
            add("FILES"); add("PHOTOS")
            if (Permissions.isDirectBuild) add("BROWSE_FILES")
            add("DELETE")   // photos_delete, and files_delete where browsing is allowed
        }
        if (SettingsStore.isEnabled(Feature.MESSAGES) && Permissions.isDirectBuild) add("SMS")
        if (SettingsStore.isEnabled(Feature.CALLS) && Permissions.isDirectBuild) add("CALLS")
        if (SettingsStore.isEnabled(Feature.SCREEN)) {
            add("SCREEN")
            // Control needs the accessibility service; Android may hold it behind
            // "restricted settings", so only claim it once it is really on.
            if (Permissions.isInputServiceEnabled(context)) add("INPUT")
        }
        if (SettingsStore.isEnabled(Feature.CONTINUE)) add("HANDOFF")
        if (SettingsStore.isEnabled(Feature.LIVE_UPDATES)) add("LIVE_UPDATES")
        if (SettingsStore.isEnabled(Feature.HOTSPOT)) add("HOTSPOT")
        if (SettingsStore.isEnabled(Feature.FOCUS)) add("FOCUS_SYNC")
        if (SettingsStore.isEnabled(Feature.INSERT)) add("INSERT_FROM_PHONE")
        if (SettingsStore.isEnabled(Feature.UNLOCK)) add("UNLOCK")
        add("APPS"); add("APPS_MANAGE"); add("PERMISSIONS")
        if (ContactsFeature.granted(context)) add("CONTACTS")
        if (Permissions.isDirectBuild) add("ADB_WIFI")
        if (AppsFeature.hasUsageAccess(context)) add("APP_USAGE")
    }

    fun onConnected(context: Context, session: Session) {
        session.send("phone_status", StatusFeature.snapshot(context))
        WirelessDebugging.ensureOn(context)
        session.send("adb_wifi_state", WirelessDebugging.state(context))
        session.send("permissions", PhonePermissions.list(context))
        HotspotFeature.offer(context, session)
        NotificationBridgeService.instance?.resendActive(session)
    }

    fun handle(context: Context, session: Session, frame: JSONObject) {
        val type = Msg.typeOf(frame) ?: return
        val body = frame.optJSONObject(type) ?: JSONObject()
        val id = frame.optLong("id")
        try {
            when (type) {
                "ping" -> session.send("pong", JSONObject()
                    .put("sent_at_ms", body.optLong("sent_at_ms"))
                    .put("received_at_ms", System.currentTimeMillis()), id)

                "notification_action" -> NotificationBridgeService.instance?.perform(body)
                "status_request" -> session.send("phone_status", StatusFeature.snapshot(context), id)
                "media_control" -> StatusFeature.mediaControl(context, body.optString("action"))
                "set_dnd" -> if (SettingsStore.isEnabled(Feature.FOCUS)) StatusFeature.setDoNotDisturb(context, body.optBoolean("on"))
                "open_control_setup" -> ControlSetup.prompt(context)
                "find_phone" -> if (body.optBoolean("ring", true)) FindPhone.ring(context) else FindPhone.stop()

                "clipboard_set" -> if (SettingsStore.isEnabled(Feature.CLIPBOARD)) ClipboardFeature.setFromMac(context, body)
                "clipboard_mode" -> {
                    SettingsStore.clipboardToMac = body.optBoolean("to_mac", true)
                    SettingsStore.clipboardToPhone = body.optBoolean("to_phone", true)
                }

                "file_offer", "file_chunk", "file_cancel" ->
                    if (SettingsStore.isEnabled(Feature.PHOTOS)) TransferFeature.receive(context, session, type, body)
                "photos_list_request" ->
                    if (SettingsStore.isEnabled(Feature.PHOTOS)) TransferFeature.sendPhotoList(context, session, body.optInt("limit", 60), id)
                "files_list_request" ->
                    if (SettingsStore.isEnabled(Feature.PHOTOS)) FileBrowser.list(session, body.optString("path"), id)
                "phone_file_fetch" ->
                    if (SettingsStore.isEnabled(Feature.PHOTOS)) FileBrowser.fetch(context, session, body.optString("path"), body.optString("purpose", "file"), body.optString("request_id"))
                "open_files_setup" -> ControlSetup.promptFiles(context)
                "photos_delete" ->
                    if (SettingsStore.isEnabled(Feature.PHOTOS)) DeleteFeature.deletePhotos(context, session, body.optJSONArray("media_ids").longs(), id)
                "files_delete" ->
                    if (SettingsStore.isEnabled(Feature.PHOTOS)) FileBrowser.delete(context, session, body.optJSONArray("paths").strings(), id)
                "photo_fetch" ->
                    if (SettingsStore.isEnabled(Feature.PHOTOS)) TransferFeature.sendPhoto(context, session, body.optLong("media_id"), body.optString("purpose", "photo"), body.optString("request_id"))

                "handoff_activity" -> if (SettingsStore.isEnabled(Feature.CONTINUE)) HandoffFeature.fromMac(context, body)

                "sms_conversations_request" -> if (smsAllowed()) SmsFeature.sendConversations(context, session, id)
                "sms_thread_request" -> if (smsAllowed()) SmsFeature.sendThread(context, session, body.optLong("thread_id"), id)
                "sms_send" -> if (smsAllowed()) SmsFeature.send(context, session, body, id)

                "call_log_request" -> if (callsAllowed()) CallsFeature.sendCallLog(context, session, id)
                "call_dial" -> if (callsAllowed()) CallsFeature.dial(context, body.optString("number"))
                "call_answer" -> if (callsAllowed()) CallsFeature.answer(context)
                "call_end" -> if (callsAllowed()) CallsFeature.end(context)

                "hotspot_enable_request" -> if (SettingsStore.isEnabled(Feature.HOTSPOT)) HotspotFeature.askToEnable(context)

                "insert_request" -> if (SettingsStore.isEnabled(Feature.INSERT)) InsertFeature.request(context, body)

                "screen_start" -> if (SettingsStore.isEnabled(Feature.SCREEN)) ScreenFeature.requestStart(context, body)
                "screen_stop" -> ScreenFeature.stop(context)
                "input_event" -> if (SettingsStore.isEnabled(Feature.SCREEN)) InputFeature.handle(context, body)

                "apps_list_request" -> AppsFeature.send(context, session, id)
                "app_launch" -> AppsFeature.launch(context, body.optString("package_name"))
                "app_uninstall" -> AppsFeature.uninstall(context, body.optJSONArray("packages")?.let { a -> List(a.length()) { a.optString(it) } } ?: emptyList())
                "open_usage_setup" -> AppsFeature.promptUsageAccess(context)
                "contacts_request" -> ContactsFeature.send(context, session, id)
                "permissions_request" -> session.send("permissions", PhonePermissions.list(context), id)
                "permission_prompt" -> PhonePermissions.prompt(context, body.optString("kind"))
                "adb_wifi_request" -> { WirelessDebugging.ensureOn(context); session.send("adb_wifi_state", WirelessDebugging.state(context), id) }
                "adb_wifi_keep" -> WirelessDebugging.setKeepOn(context, body.optBoolean("on", true))

                "unlock_register_request" -> if (SettingsStore.isEnabled(Feature.UNLOCK)) UnlockFeature.register(context, session, id)
                "unlock_challenge" -> if (SettingsStore.isEnabled(Feature.UNLOCK)) UnlockFeature.challenge(context, session, body)

                else -> Log.d(TAG, "unhandled $type")
            }
        } catch (e: Exception) {
            Log.w(TAG, "handler for $type failed", e)
            session.send("error", JSONObject().put("code", 500).put("message", "$type failed: ${e.message}"), id)
        }
    }

    private fun smsAllowed() = Permissions.isDirectBuild && SettingsStore.isEnabled(Feature.MESSAGES)
    private fun callsAllowed() = Permissions.isDirectBuild && SettingsStore.isEnabled(Feature.CALLS)

    fun attachScreen(context: Context, session: Session) = ScreenFeature.attach(context, session)
    fun detachScreen(session: Session) = ScreenFeature.detach(session)
}

/** After a Settings change: restart watchers and tell connected Macs what changed. */
fun settingsChanged(context: Context) {
    dev.mcanlink.app.service.CompanionService.refresh(context)
    resendCapabilities(context)
}

/** Tells connected Macs what this phone can do now. */
fun resendCapabilities(context: Context) {
    val caps = org.json.JSONArray(Router.capabilities(context))
    dev.mcanlink.app.net.ControlServer.controlSessions().forEach { it.send("capabilities", JSONObject().put("features", caps)) }
}

/** Walks the person through turning on "McAnLink control" when a Mac asks. */
object ControlSetup {
    private const val NOTIFICATION_ID = 64
    private const val FILES_NOTIFICATION_ID = 65

    /** The Mac wants to browse files but All files access is off: open that switch. */
    fun promptFiles(context: Context) {
        if (Permissions.hasAllFilesAccess() || !Permissions.isDirectBuild) return
        val intent = Permissions.settingsIntent(context, dev.mcanlink.app.settings.PermissionKind.ALL_FILES)
        runCatching { context.startActivity(intent) }
        val open = android.app.PendingIntent.getActivity(context, FILES_NOTIFICATION_ID, intent,
            android.app.PendingIntent.FLAG_IMMUTABLE or android.app.PendingIntent.FLAG_UPDATE_CURRENT)
        notifyUser(context, FILES_NOTIFICATION_ID, "Let your Mac browse this phone's files",
            "Tap, then turn on Allow access to manage all files for McAnLink.", open, dev.mcanlink.app.service.Channels.ALERTS)
    }

    fun prompt(context: Context) {
        if (Permissions.isInputServiceEnabled(context)) return
        dev.mcanlink.app.service.LinkState.openRequest.value = "control_setup"
        val open = android.app.PendingIntent.getActivity(
            context, NOTIFICATION_ID,
            android.content.Intent(context, dev.mcanlink.app.MainActivity::class.java)
                .putExtra(dev.mcanlink.app.MainActivity.EXTRA_OPEN, "control_setup")
                .addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK or android.content.Intent.FLAG_ACTIVITY_SINGLE_TOP),
            android.app.PendingIntent.FLAG_IMMUTABLE or android.app.PendingIntent.FLAG_UPDATE_CURRENT
        )
        notifyUser(context, NOTIFICATION_ID, "Turn on control from your Mac",
            "Tap to allow your Mac to tap and type on this phone.", open, dev.mcanlink.app.service.Channels.ALERTS)
    }
}

private fun org.json.JSONArray?.longs(): List<Long> = if (this == null) emptyList() else List(length()) { optLong(it) }.filter { it > 0 }
private fun org.json.JSONArray?.strings(): List<String> = if (this == null) emptyList() else List(length()) { optString(it) }.filter { it.isNotBlank() }
