package dev.mcanlink.app.features

import android.Manifest
import android.annotation.SuppressLint
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.database.ContentObserver
import android.net.Uri
import android.os.Build
import android.provider.CallLog
import android.provider.ContactsContract
import android.provider.Telephony
import android.telecom.TelecomManager
import android.telephony.SmsManager
import android.telephony.TelephonyManager
import android.util.Log
import androidx.core.content.ContextCompat
import dev.mcanlink.app.net.Session
import dev.mcanlink.app.settings.Feature
import dev.mcanlink.app.settings.SettingsStore
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

private val messagingIo = Executors.newSingleThreadExecutor()

private fun Context.granted(vararg permissions: String) =
    permissions.all { ContextCompat.checkSelfPermission(this, it) == PackageManager.PERMISSION_GRANTED }

/** Contact names for phone numbers, cached for the life of the process. */
object Contacts {
    private val cache = ConcurrentHashMap<String, String>()

    fun nameFor(context: Context, number: String): String? {
        if (number.isBlank() || !context.granted(Manifest.permission.READ_CONTACTS)) return null
        cache[number]?.let { return it.ifEmpty { null } }
        val name = runCatching {
            val uri = Uri.withAppendedPath(ContactsContract.PhoneLookup.CONTENT_FILTER_URI, Uri.encode(number))
            context.contentResolver.query(uri, arrayOf(ContactsContract.PhoneLookup.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) c.getString(0) else null
            }
        }.getOrNull()
        cache[number] = name ?: ""
        return name
    }
}

object SmsFeature {
    private const val TAG = "Sms"
    private var observer: ContentObserver? = null

    fun sendConversations(context: Context, session: Session, replyTo: Long) = messagingIo.execute {
        if (!context.granted(Manifest.permission.READ_SMS)) {
            session.send("sms_conversations", JSONObject().put("conversations", JSONArray()).put("permission", false), replyTo)
            return@execute
        }
        val latest = LinkedHashMap<Long, JSONObject>()
        val unread = HashMap<Long, Int>()
        context.contentResolver.query(
            Telephony.Sms.CONTENT_URI,
            arrayOf(Telephony.Sms.THREAD_ID, Telephony.Sms.ADDRESS, Telephony.Sms.BODY, Telephony.Sms.DATE, Telephony.Sms.READ, Telephony.Sms.TYPE),
            null, null, "${Telephony.Sms.DATE} DESC"
        )?.use { c ->
            var scanned = 0
            while (c.moveToNext() && scanned++ < 3000) {
                val thread = c.getLong(0)
                if (c.getInt(4) == 0 && c.getInt(5) == Telephony.Sms.MESSAGE_TYPE_INBOX) unread[thread] = (unread[thread] ?: 0) + 1
                if (latest.containsKey(thread) || latest.size >= 80) continue
                val address = c.getString(1) ?: ""
                latest[thread] = JSONObject()
                    .put("thread_id", thread)
                    .put("addresses", JSONArray().put(address))
                    .put("display_name", Contacts.nameFor(context, address) ?: address)
                    .put("snippet", (c.getString(2) ?: "").take(160))
                    .put("updated_at_ms", c.getLong(3))
            }
        }
        val list = JSONArray()
        latest.forEach { (thread, o) -> list.put(o.put("unread", unread[thread] ?: 0)) }
        session.send("sms_conversations", JSONObject().put("conversations", list).put("permission", true), replyTo)
    }

    fun sendThread(context: Context, session: Session, threadId: Long, replyTo: Long) = messagingIo.execute {
        if (!context.granted(Manifest.permission.READ_SMS)) return@execute
        val messages = ArrayList<JSONObject>()
        context.contentResolver.query(
            Telephony.Sms.CONTENT_URI,
            arrayOf(Telephony.Sms._ID, Telephony.Sms.ADDRESS, Telephony.Sms.BODY, Telephony.Sms.DATE, Telephony.Sms.TYPE),
            "${Telephony.Sms.THREAD_ID} = ?", arrayOf(threadId.toString()), "${Telephony.Sms.DATE} DESC"
        )?.use { c ->
            while (c.moveToNext() && messages.size < 300) {
                val type = c.getInt(4)
                messages.add(JSONObject()
                    .put("id", c.getLong(0))
                    .put("address", c.getString(1) ?: "")
                    .put("body", c.getString(2) ?: "")
                    .put("date_ms", c.getLong(3))
                    .put("outgoing", type != Telephony.Sms.MESSAGE_TYPE_INBOX)
                    .put("failed", type == Telephony.Sms.MESSAGE_TYPE_FAILED))
            }
        }
        val array = JSONArray()
        messages.asReversed().forEach { array.put(it) }
        session.send("sms_thread", JSONObject().put("thread_id", threadId).put("messages", array), replyTo)
    }

    @SuppressLint("MissingPermission")
    fun send(context: Context, session: Session, body: JSONObject, replyTo: Long) = messagingIo.execute {
        val ref = body.optString("client_ref")
        val addresses = body.optJSONArray("addresses")
        val text = body.optString("body")
        val result = JSONObject().put("client_ref", ref)
        if (!context.granted(Manifest.permission.SEND_SMS) || addresses == null || addresses.length() == 0 || text.isBlank()) {
            session.send("sms_sent", result.put("ok", false).put("error", "Allow SMS on the phone first"), replyTo)
            return@execute
        }
        try {
            val manager = if (Build.VERSION.SDK_INT >= 31) context.getSystemService(SmsManager::class.java) else @Suppress("DEPRECATION") SmsManager.getDefault()
            for (i in 0 until addresses.length()) {
                val to = addresses.getString(i)
                manager.sendMultipartTextMessage(to, null, manager.divideMessage(text), null, null)
            }
            session.send("sms_sent", result.put("ok", true), replyTo)
        } catch (e: Exception) {
            Log.w(TAG, "send failed", e)
            session.send("sms_sent", result.put("ok", false).put("error", e.message ?: "Sending failed"), replyTo)
        }
    }

    /** Tells every Mac to refresh when the SMS store changes (new message, sent, read). */
    fun startObserving(context: Context) {
        if (observer != null || !context.granted(Manifest.permission.READ_SMS)) return
        val o = object : ContentObserver(mainHandler) {
            private var pending = false
            override fun onChange(selfChange: Boolean) {
                if (pending || !SettingsStore.isEnabled(Feature.MESSAGES)) return
                pending = true
                mainHandler.postDelayed({ pending = false; broadcast("sms_changed", JSONObject()) }, 800)
            }
        }
        context.contentResolver.registerContentObserver(Uri.parse("content://sms"), true, o)
        observer = o
    }

    fun stopObserving(context: Context) {
        observer?.let { context.contentResolver.unregisterContentObserver(it) }
        observer = null
    }
}

object CallsFeature {
    private var receiver: BroadcastReceiver? = null

    fun sendCallLog(context: Context, session: Session, replyTo: Long) = messagingIo.execute {
        val entries = JSONArray()
        if (context.granted(Manifest.permission.READ_CALL_LOG)) {
            context.contentResolver.query(
                CallLog.Calls.CONTENT_URI,
                arrayOf(CallLog.Calls.NUMBER, CallLog.Calls.CACHED_NAME, CallLog.Calls.TYPE, CallLog.Calls.DATE, CallLog.Calls.DURATION),
                null, null, "${CallLog.Calls.DATE} DESC"
            )?.use { c ->
                while (c.moveToNext() && entries.length() < 150) {
                    val number = c.getString(0) ?: ""
                    entries.put(JSONObject()
                        .put("number", number)
                        .put("name", c.getString(1) ?: Contacts.nameFor(context, number) ?: "")
                        .put("type", when (c.getInt(2)) {
                            CallLog.Calls.INCOMING_TYPE -> "incoming"
                            CallLog.Calls.OUTGOING_TYPE -> "outgoing"
                            CallLog.Calls.MISSED_TYPE -> "missed"
                            CallLog.Calls.REJECTED_TYPE -> "declined"
                            else -> "other"
                        })
                        .put("date_ms", c.getLong(3))
                        .put("duration_s", c.getLong(4)))
                }
            }
        }
        session.send("call_log", JSONObject().put("entries", entries)
            .put("permission", context.granted(Manifest.permission.READ_CALL_LOG)), replyTo)
    }

    @SuppressLint("MissingPermission")
    fun dial(context: Context, number: String) {
        if (number.isBlank() || !context.granted(Manifest.permission.CALL_PHONE)) return
        // placeCall works from the background, unlike starting ACTION_CALL.
        context.getSystemService(TelecomManager::class.java).placeCall(Uri.fromParts("tel", number, null), null)
    }

    @SuppressLint("MissingPermission")
    fun answer(context: Context) {
        if (!context.granted(Manifest.permission.ANSWER_PHONE_CALLS)) return
        @Suppress("DEPRECATION")
        context.getSystemService(TelecomManager::class.java).acceptRingingCall()
    }

    @SuppressLint("MissingPermission")
    fun end(context: Context) {
        if (!context.granted(Manifest.permission.ANSWER_PHONE_CALLS)) return
        @Suppress("DEPRECATION")
        runCatching { context.getSystemService(TelecomManager::class.java).endCall() }
    }

    /** Pushes ringing / in-call / idle to every Mac. */
    fun startWatching(context: Context) {
        if (receiver != null || !context.granted(Manifest.permission.READ_PHONE_STATE)) return
        val r = object : BroadcastReceiver() {
            override fun onReceive(ctx: Context, intent: Intent) {
                if (!SettingsStore.isEnabled(Feature.CALLS)) return
                val state = when (intent.getStringExtra(TelephonyManager.EXTRA_STATE)) {
                    TelephonyManager.EXTRA_STATE_RINGING -> "ringing"
                    TelephonyManager.EXTRA_STATE_OFFHOOK -> "active"
                    else -> "idle"
                }
                @Suppress("DEPRECATION")
                val number = intent.getStringExtra(TelephonyManager.EXTRA_INCOMING_NUMBER) ?: ""
                // PHONE_STATE arrives twice (with and without number); skip the empty ringing one.
                if (state == "ringing" && number.isEmpty() && ctx.granted(Manifest.permission.READ_CALL_LOG)) return
                broadcast("call_state", JSONObject()
                    .put("state", state)
                    .put("number", number)
                    .put("name", Contacts.nameFor(ctx, number) ?: ""))
            }
        }
        ContextCompat.registerReceiver(context, r, IntentFilter(TelephonyManager.ACTION_PHONE_STATE_CHANGED), ContextCompat.RECEIVER_EXPORTED)
        receiver = r
    }

    fun stopWatching(context: Context) {
        receiver?.let { runCatching { context.unregisterReceiver(it) } }
        receiver = null
    }
}
