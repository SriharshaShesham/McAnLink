package dev.mcanlink.app.settings

import android.content.Context
import android.content.SharedPreferences
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import org.json.JSONArray
import org.json.JSONObject

/**
 * Feature switches on the Settings screen. `built` is false for features the
 * app cannot do yet; the UI shows those with a "Soon" label and a disabled
 * switch instead of pretending they work.
 */
enum class Feature(val key: String, val default: Boolean, val built: Boolean) {
    NOTIFICATIONS("notifications", true, true),
    MESSAGES("messages", true, true),
    CALLS("calls", true, true),
    PHOTOS("photos", true, true),
    CLIPBOARD("clipboard", true, true),
    SCREEN("screen", true, true),
    CONTINUE("continue", true, true),
    LIVE_UPDATES("live_updates", true, true),
    HOTSPOT("hotspot", false, true),
    FOCUS("focus", false, true),
    INSERT("insert", true, true),
    PRESENCE("presence", true, true),
    UNLOCK("unlock", false, true),
}

/** Persisted text fields (hotspot name and password). */
object TextKeys {
    const val HOTSPOT_SSID = "hotspot.ssid"
    const val HOTSPOT_PASS = "hotspot.pass"
}

data class LinkedMac(
    val id: String,
    val name: String,
    val alias: String?,
    val linkedSince: Long,
    val lastSeen: Long,
    val shareNotifications: Boolean,
    /** Base64 SubjectPublicKeyInfo pinned at pairing; the Mac must prove it holds this key. */
    val publicKey: String = "",
    /** Base64 secret shared at pairing for the rotating Bluetooth presence token. */
    val advKey: String = "",
) {
    val displayName: String get() = alias?.takeIf { it.isNotBlank() } ?: name
}

/**
 * Small preferences-backed store. Readers observe [version] to recompose after
 * any change; every setter bumps it. Safe to call from the network thread.
 */
object SettingsStore {
    private var prefs: SharedPreferences? = null
    private val _version = MutableStateFlow(0)
    val version: StateFlow<Int> = _version

    fun init(context: Context) {
        if (prefs == null) {
            prefs = context.applicationContext.getSharedPreferences("mcanlink.settings", Context.MODE_PRIVATE)
        }
    }

    private val p: SharedPreferences get() = checkNotNull(prefs) { "SettingsStore.init was not called" }
    private fun changed() { _version.value = _version.value + 1 }

    // ---- Features ----------------------------------------------------------

    fun isEnabled(feature: Feature): Boolean =
        feature.built && p.getBoolean("feature.${feature.key}", feature.default)

    fun setEnabled(feature: Feature, on: Boolean) {
        p.edit().putBoolean("feature.${feature.key}", on).apply()
        changed()
    }

    // ---- Connection --------------------------------------------------------

    var startOnBoot: Boolean
        get() = p.getBoolean("conn.start_on_boot", true)
        set(value) { p.edit().putBoolean("conn.start_on_boot", value).apply(); changed() }

    /** Phone → Mac clipboard without a tap: the control service notices a copy (direct build). */
    /** Offer nightly builds too, not just releases. */
    var nightlyUpdates: Boolean
        get() = p.getBoolean("update.nightly", false)
        set(value) { p.edit().putBoolean("update.nightly", value).putLong("update.last_check_reset", System.currentTimeMillis()).apply(); changed() }

    /** Which way the Mac shares the clipboard (set from the Mac's Clipboard screen). */
    var clipboardToMac: Boolean
        get() = p.getBoolean("clipboard.to_mac", true)
        set(value) { p.edit().putBoolean("clipboard.to_mac", value).apply(); changed() }

    var clipboardToPhone: Boolean
        get() = p.getBoolean("clipboard.to_phone", true)
        set(value) { p.edit().putBoolean("clipboard.to_phone", value).apply(); changed() }

    var autoSendClipboard: Boolean
        get() = p.getBoolean("clipboard.auto_send", true)
        set(value) { p.edit().putBoolean("clipboard.auto_send", value).apply(); changed() }

    /** Dim instead of sleeping while the Mac mirrors the screen (Android ends sharing when the screen turns off). */
    var keepAwakeWhileMirroring: Boolean
        get() = p.getBoolean("screen.keep_awake", true)
        set(value) { p.edit().putBoolean("screen.keep_awake", value).apply(); changed() }

    /** After an unlock, reopen the share prompt and accept it for a session the Mac had (needs control on). */
    var autoResumeMirroring: Boolean
        // Off by default (new key, so earlier installs start off too): share prompts only come from the Mac.
        get() = p.getBoolean("screen.auto_resume.v2", false)
        set(value) { p.edit().putBoolean("screen.auto_resume.v2", value).apply(); changed() }

    /** Switch wireless debugging back on while a paired Mac is linked (needs the Mac's one-time USB setup). */
    var keepWirelessDebugging: Boolean
        get() = p.getBoolean("adb.keep_wifi", true)
        set(value) { p.edit().putBoolean("adb.keep_wifi", value).apply(); changed() }

    /** True while the person wants the link on; survives restarts for the boot receiver. */
    var linkWanted: Boolean
        get() = p.getBoolean("state.link_wanted", false)
        set(value) { p.edit().putBoolean("state.link_wanted", value).apply(); changed() }

    fun text(key: String): String = p.getString(key, "") ?: ""
    fun setText(key: String, value: String) { p.edit().putString(key, value).apply(); changed() }

    // ---- Per-app notifications --------------------------------------------

    private fun mutedApps(): Set<String> = p.getStringSet("notif.muted", emptySet()) ?: emptySet()

    fun isAppMuted(packageName: String): Boolean = packageName in mutedApps()

    fun setAppMuted(packageName: String, muted: Boolean) {
        val next = mutedApps().toMutableSet().apply { if (muted) add(packageName) else remove(packageName) }
        p.edit().putStringSet("notif.muted", next).apply()
        changed()
    }

    fun unmuteAllApps() {
        p.edit().remove("notif.muted").apply()
        changed()
    }

    /** Whether a notification from this app may go to the Mac with this id. */
    fun shouldForwardNotification(packageName: String, macId: String?): Boolean =
        isEnabled(Feature.NOTIFICATIONS) && !isAppMuted(packageName) &&
            (macId == null || macAllowsNotifications(macId))

    // ---- Linked Macs -------------------------------------------------------

    @Synchronized
    fun linkedMacs(): List<LinkedMac> {
        val raw = p.getString("macs", null) ?: return emptyList()
        return runCatching {
            val array = JSONArray(raw)
            (0 until array.length()).map { i ->
                val o = array.getJSONObject(i)
                LinkedMac(
                    id = o.getString("id"),
                    name = o.optString("name", "Mac"),
                    alias = o.optString("alias").takeIf { it.isNotEmpty() },
                    linkedSince = o.optLong("linkedSince"),
                    lastSeen = o.optLong("lastSeen"),
                    shareNotifications = o.optBoolean("shareNotifications", true),
                    publicKey = o.optString("publicKey"),
                    advKey = o.optString("advKey"),
                )
            }
        }.getOrDefault(emptyList())
    }

    @Synchronized
    private fun saveMacs(macs: List<LinkedMac>) {
        val array = JSONArray()
        macs.forEach { m ->
            array.put(
                JSONObject()
                    .put("id", m.id)
                    .put("name", m.name)
                    .put("alias", m.alias ?: "")
                    .put("linkedSince", m.linkedSince)
                    .put("lastSeen", m.lastSeen)
                    .put("shareNotifications", m.shareNotifications)
                    .put("publicKey", m.publicKey)
                    .put("advKey", m.advKey)
            )
        }
        p.edit().putString("macs", array.toString()).apply()
        changed()
    }

    /** Adds a newly paired Mac, or refreshes its name and key. */
    @Synchronized
    fun pairMac(id: String, name: String, publicKey: String, advKey: String) {
        val now = System.currentTimeMillis()
        val macs = linkedMacs().toMutableList()
        val index = macs.indexOfFirst { it.id == id }
        if (index >= 0) macs[index] = macs[index].copy(name = name, lastSeen = now, publicKey = publicKey, advKey = advKey)
        else macs.add(LinkedMac(id, name, null, now, now, true, publicKey, advKey))
        saveMacs(macs)
    }

    /** True when this exact Mac key was paired before. */
    fun isPaired(id: String, publicKey: String): Boolean =
        linkedMacs().any { it.id == id && it.publicKey == publicKey }

    @Synchronized
    fun markSeen(id: String, name: String) {
        val now = System.currentTimeMillis()
        saveMacs(linkedMacs().map { if (it.id == id) it.copy(name = name, lastSeen = now) else it })
    }

    @Synchronized
    fun touchMac(id: String) {
        val macs = linkedMacs().map { if (it.id == id) it.copy(lastSeen = System.currentTimeMillis()) else it }
        saveMacs(macs)
    }

    @Synchronized
    fun renameMac(id: String, alias: String) =
        saveMacs(linkedMacs().map { if (it.id == id) it.copy(alias = alias.trim()) else it })

    @Synchronized
    fun setMacShareNotifications(id: String, on: Boolean) =
        saveMacs(linkedMacs().map { if (it.id == id) it.copy(shareNotifications = on) else it })

    @Synchronized
    fun removeMac(id: String) = saveMacs(linkedMacs().filterNot { it.id == id })

    @Synchronized
    fun removeAllMacs() = saveMacs(emptyList())

    fun macAllowsNotifications(id: String): Boolean =
        linkedMacs().firstOrNull { it.id == id }?.shareNotifications ?: true
}
