package dev.mcanlink.app.features

import android.Manifest
import android.app.Activity
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Bundle
import android.provider.ContactsContract
import android.provider.Settings
import android.util.Log
import androidx.core.content.ContextCompat
import dev.mcanlink.app.net.ControlServer
import dev.mcanlink.app.net.Session
import dev.mcanlink.app.service.Channels
import dev.mcanlink.app.settings.PermissionKind
import dev.mcanlink.app.settings.Permissions
import dev.mcanlink.app.settings.SettingsStore
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.Executors

/**
 * Keeps Android's wireless debugging on while a paired Mac is linked, so the
 * Mac can show the screen without a share prompt and without the cable.
 *
 * Needs WRITE_SECURE_SETTINGS, which only adb can grant: the Mac does that
 * once over USB ("View and control your phone"). Only Macs whose adb key the
 * person has already allowed can connect, over TLS.
 */
object WirelessDebugging {
    private const val KEY = "adb_wifi_enabled"

    fun canManage(context: Context) =
        ContextCompat.checkSelfPermission(context, "android.permission.WRITE_SECURE_SETTINGS") == PackageManager.PERMISSION_GRANTED

    fun isOn(context: Context) = Settings.Global.getInt(context.contentResolver, KEY, 0) == 1

    /** Switches wireless debugging back on (after a restart or Wi-Fi change) when allowed. */
    fun ensureOn(context: Context) {
        if (!Permissions.isDirectBuild || !SettingsStore.keepWirelessDebugging || !canManage(context) || isOn(context)) return
        runCatching { Settings.Global.putInt(context.contentResolver, KEY, 1) }
            .onFailure { Log.w("WirelessDebugging", "couldn't switch on", it) }
    }

    fun state(context: Context): JSONObject = JSONObject()
        .put("manageable", canManage(context))
        .put("on", isOn(context))
        .put("keep_on", SettingsStore.keepWirelessDebugging)

    fun setKeepOn(context: Context, on: Boolean) {
        SettingsStore.keepWirelessDebugging = on
        if (on) ensureOn(context)
        ControlServer.controlSessions().forEach { it.send("adb_wifi_state", state(context)) }
    }
}

/** The phone's permissions as the Mac shows them: each can be allowed or skipped there. */
object PhonePermissions {
    fun list(context: Context): JSONObject {
        val items = JSONArray()
        Permissions.all(context).filter { it.inThisBuild }.forEach {
            items.put(JSONObject().put("kind", it.kind.name).put("title", it.title).put("purpose", it.purpose).put("granted", it.granted))
        }
        return JSONObject().put("items", items)
    }

    fun broadcast(context: Context) {
        val body = list(context)
        ControlServer.controlSessions().forEach { it.send("permissions", body) }
    }

    /** Shows Android's dialog (or Settings screen) for one permission the Mac asked about. */
    fun prompt(context: Context, kindName: String) {
        val kind = runCatching { PermissionKind.valueOf(kindName) }.getOrNull() ?: return
        val status = Permissions.all(context).firstOrNull { it.kind == kind } ?: return
        if (status.granted || !status.inThisBuild) return broadcast(context)
        val intent = if (status.runtime.isNotEmpty())
            Intent(context, PermissionRequestActivity::class.java)
                .putExtra(PermissionRequestActivity.EXTRA_PERMISSIONS, status.runtime.toTypedArray())
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        else Permissions.settingsIntent(context, kind).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        runCatching { context.startActivity(intent) }
        // Background starts can be blocked: the notification is the way in.
        val tap = PendingIntent.getActivity(context, 68, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        notifyUser(context, 68, "Allow ${status.title}?", "Your Mac asked: ${status.purpose}. Tap to choose.", tap, Channels.ALERTS)
    }
}

/** Asks for runtime permissions, then tells the Mac the result. */
class PermissionRequestActivity : Activity() {
    companion object { const val EXTRA_PERMISSIONS = "permissions" }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val wanted = intent.getStringArrayExtra(EXTRA_PERMISSIONS) ?: return finish()
        getSystemService(android.app.NotificationManager::class.java).cancel(68)
        requestPermissions(wanted, 1)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        PhonePermissions.broadcast(applicationContext)
        resendCapabilities(applicationContext)
        dev.mcanlink.app.service.CompanionService.refresh(applicationContext)
        finish()
    }
}

/** The phone's contacts for the Mac's Contacts screen; photos follow in batches. */
object ContactsFeature {
    private val worker = Executors.newSingleThreadExecutor()
    private const val PHOTOS_PER_FRAME = 40

    fun granted(context: Context) =
        ContextCompat.checkSelfPermission(context, Manifest.permission.READ_CONTACTS) == PackageManager.PERMISSION_GRANTED

    fun send(context: Context, session: Session, replyTo: Long) = worker.execute {
        val app = context.applicationContext
        if (!granted(app)) {
            session.send("contacts", JSONObject().put("permission", false).put("contacts", JSONArray()), replyTo)
            return@execute
        }
        data class Entry(val name: String, val starred: Boolean, val photo: String?,
                         val numbers: MutableList<Pair<String, String>> = mutableListOf(),
                         val emails: MutableList<String> = mutableListOf())
        val byId = LinkedHashMap<Long, Entry>()
        val cr = app.contentResolver
        runCatching {
            cr.query(ContactsContract.Contacts.CONTENT_URI,
                arrayOf(ContactsContract.Contacts._ID, ContactsContract.Contacts.DISPLAY_NAME_PRIMARY,
                    ContactsContract.Contacts.STARRED, ContactsContract.Contacts.PHOTO_THUMBNAIL_URI),
                null, null, ContactsContract.Contacts.DISPLAY_NAME_PRIMARY + " COLLATE LOCALIZED ASC")?.use { c ->
                while (c.moveToNext()) {
                    val name = c.getString(1)?.takeIf { it.isNotBlank() } ?: continue
                    byId[c.getLong(0)] = Entry(name, c.getInt(2) == 1, c.getString(3))
                }
            }
            cr.query(ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                arrayOf(ContactsContract.CommonDataKinds.Phone.CONTACT_ID, ContactsContract.CommonDataKinds.Phone.NUMBER,
                    ContactsContract.CommonDataKinds.Phone.TYPE, ContactsContract.CommonDataKinds.Phone.LABEL),
                null, null, null)?.use { c ->
                while (c.moveToNext()) {
                    val e = byId[c.getLong(0)] ?: continue
                    val number = c.getString(1) ?: continue
                    val label = ContactsContract.CommonDataKinds.Phone.getTypeLabel(app.resources, c.getInt(2), c.getString(3)).toString()
                    if (e.numbers.none { it.first.filter(Char::isDigit) == number.filter(Char::isDigit) }) e.numbers.add(number to label)
                }
            }
            cr.query(ContactsContract.CommonDataKinds.Email.CONTENT_URI,
                arrayOf(ContactsContract.CommonDataKinds.Email.CONTACT_ID, ContactsContract.CommonDataKinds.Email.ADDRESS),
                null, null, null)?.use { c ->
                while (c.moveToNext()) {
                    val e = byId[c.getLong(0)] ?: continue
                    c.getString(1)?.let { if (it !in e.emails) e.emails.add(it) }
                }
            }
        }.onFailure { Log.w("Contacts", "query", it) }

        val list = JSONArray()
        byId.forEach { (id, e) ->
            list.put(JSONObject().put("id", id).put("name", e.name).put("starred", e.starred)
                .put("numbers", JSONArray().apply { e.numbers.forEach { put(JSONObject().put("number", it.first).put("label", it.second)) } })
                .put("emails", JSONArray(e.emails)))
        }
        session.send("contacts", JSONObject().put("permission", true).put("contacts", list), replyTo)

        byId.entries.filter { it.value.photo != null }.chunked(PHOTOS_PER_FRAME).forEach { chunk ->
            val photos = JSONObject()
            chunk.forEach { (id, e) ->
                runCatching {
                    cr.openInputStream(android.net.Uri.parse(e.photo))?.use { BitmapFactory.decodeStream(it) }?.let { bmp ->
                        val scaled = Bitmap.createScaledBitmap(bmp, 96, 96, true)
                        photos.put(id.toString(), pngBase64(scaled))
                    }
                }
            }
            if (!session.send("contact_photos", JSONObject().put("photos", photos))) return@execute
        }
    }
}
