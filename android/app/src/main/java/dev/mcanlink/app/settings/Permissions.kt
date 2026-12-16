package dev.mcanlink.app.settings

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.content.ContextCompat
import dev.mcanlink.app.BuildConfig
import dev.mcanlink.app.net.NotificationAccess

enum class PermissionKind { NOTIFICATION_ACCESS, NEARBY, POST_NOTIFICATIONS, PHOTOS, CONTACTS, SMS, PHONE, BLUETOOTH, CONTROL, DND, BATTERY, ALL_FILES }

/**
 * One row on the Permissions screen.
 *
 * [runtime] holds the Android runtime permissions to request with the system
 * dialog; when it is empty the row opens a Settings screen instead.
 * [inThisBuild] is false for permissions the Play build does not declare.
 */
data class PermissionStatus(
    val kind: PermissionKind,
    val title: String,
    val purpose: String,
    val granted: Boolean,
    val inThisBuild: Boolean,
    val runtime: List<String>,
)

object Permissions {
    val isDirectBuild: Boolean get() = BuildConfig.FLAVOR == "direct"

    fun all(context: Context): List<PermissionStatus> {
        fun has(vararg names: String) = names.all {
            ContextCompat.checkSelfPermission(context, it) == PackageManager.PERMISSION_GRANTED
        }
        val nearby = if (Build.VERSION.SDK_INT >= 33) listOf(Manifest.permission.NEARBY_WIFI_DEVICES) else emptyList()
        val post = if (Build.VERSION.SDK_INT >= 33) listOf(Manifest.permission.POST_NOTIFICATIONS) else emptyList()
        val photos = if (Build.VERSION.SDK_INT >= 34)
            listOf(Manifest.permission.READ_MEDIA_IMAGES, Manifest.permission.READ_MEDIA_VIDEO, Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED)
        else if (Build.VERSION.SDK_INT >= 33)
            listOf(Manifest.permission.READ_MEDIA_IMAGES, Manifest.permission.READ_MEDIA_VIDEO)
        else listOf(Manifest.permission.READ_EXTERNAL_STORAGE)
        // Full or "limited" (chosen photos) access both count.
        val photosGranted = if (Build.VERSION.SDK_INT >= 34)
            has(Manifest.permission.READ_MEDIA_IMAGES) || has(Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED)
        else has(*photos.toTypedArray())
        val sms = listOf(Manifest.permission.READ_SMS, Manifest.permission.SEND_SMS, Manifest.permission.RECEIVE_SMS)
        val phone = listOf(Manifest.permission.READ_CALL_LOG, Manifest.permission.CALL_PHONE, Manifest.permission.READ_PHONE_STATE, Manifest.permission.ANSWER_PHONE_CALLS)
        val bluetooth = if (Build.VERSION.SDK_INT >= 31) listOf(Manifest.permission.BLUETOOTH_ADVERTISE) else emptyList()
        val nm = context.getSystemService(android.app.NotificationManager::class.java)

        return listOf(
            PermissionStatus(PermissionKind.NOTIFICATION_ACCESS, "Notification access", "Mirror notifications and reply",
                NotificationAccess.isGranted(context), true, emptyList()),
            PermissionStatus(PermissionKind.NEARBY, "Nearby devices", "Find your Mac on Wi-Fi",
                nearby.isEmpty() || has(*nearby.toTypedArray()), true, nearby),
            PermissionStatus(PermissionKind.POST_NOTIFICATIONS, "Show notifications", "The link status in your notification shade",
                post.isEmpty() || has(*post.toTypedArray()), true, post),
            PermissionStatus(PermissionKind.PHOTOS, "Photos and videos", "Recent photos on the Mac",
                photosGranted, true, photos),
            PermissionStatus(PermissionKind.ALL_FILES, "All files access", "Browse the phone's storage from the Mac",
                hasAllFilesAccess(), isDirectBuild, emptyList()),
            PermissionStatus(PermissionKind.CONTACTS, "Contacts", "Names in messages and calls",
                has(Manifest.permission.READ_CONTACTS), true, listOf(Manifest.permission.READ_CONTACTS)),
            PermissionStatus(PermissionKind.SMS, "SMS and MMS", "Read and send texts from the Mac",
                isDirectBuild && has(*sms.toTypedArray()), isDirectBuild, sms),
            PermissionStatus(PermissionKind.PHONE, "Phone and call log", "Calls and recent calls on the Mac",
                isDirectBuild && has(*phone.toTypedArray()), isDirectBuild, phone),
            PermissionStatus(PermissionKind.BLUETOOTH, "Bluetooth nearby", "Let your Mac notice when this phone is near",
                bluetooth.isEmpty() || has(*bluetooth.toTypedArray()), true, bluetooth),
            PermissionStatus(PermissionKind.CONTROL, "Control from the Mac", "Tap, swipe and type while sharing the screen",
                isInputServiceEnabled(context), true, emptyList()),
            PermissionStatus(PermissionKind.DND, "Do Not Disturb access", "Let your Mac turn Do Not Disturb on and off",
                nm.isNotificationPolicyAccessGranted, true, emptyList()),
            PermissionStatus(PermissionKind.BATTERY, "Unrestricted battery", "Stay linked with the screen off",
                isIgnoringBatteryOptimizations(context), true, emptyList()),
        )
    }

    fun hasAllFilesAccess(): Boolean = isDirectBuild && android.os.Environment.isExternalStorageManager()

    fun isInputServiceEnabled(context: Context): Boolean {
        val enabled = Settings.Secure.getString(context.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: return false
        val me = android.content.ComponentName(context, dev.mcanlink.app.features.InputService::class.java)
        return enabled.split(':').any { android.content.ComponentName.unflattenFromString(it) == me }
    }

    fun isIgnoringBatteryOptimizations(context: Context): Boolean =
        context.getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(context.packageName)

    /** The Settings screen for a row that has no runtime dialog. */
    fun settingsIntent(context: Context, kind: PermissionKind): Intent = when (kind) {
        PermissionKind.NOTIFICATION_ACCESS -> NotificationAccess.settingsIntent()
        PermissionKind.BATTERY -> batteryIntent(context)
        PermissionKind.ALL_FILES -> Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION, Uri.parse("package:${context.packageName}"))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        PermissionKind.CONTROL -> Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        PermissionKind.DND -> Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        else -> appInfoIntent(context)
    }

    fun batteryIntent(context: Context): Intent =
        if (isDirectBuild) {
            // Direct build declares REQUEST_IGNORE_BATTERY_OPTIMIZATIONS: one-tap system dialog.
            Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:${context.packageName}"))
        } else {
            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
        }.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

    /**
     * Android 13+ blocks sideloaded apps (the direct build) from turning on an
     * accessibility service or notification access until the person taps
     * App info › ⋮ › Allow restricted settings. The app op is hidden API, so an
     * unknown answer counts as "may be restricted" and the steps are shown.
     */
    fun restrictedSettingsBlocked(context: Context): Boolean {
        if (android.os.Build.VERSION.SDK_INT < android.os.Build.VERSION_CODES.TIRAMISU) return false
        return try {
            val ops = context.getSystemService(android.app.AppOpsManager::class.java)
            ops.unsafeCheckOpNoThrow("android:access_restricted_settings", android.os.Process.myUid(), context.packageName) !=
                android.app.AppOpsManager.MODE_ALLOWED
        } catch (_: Exception) {
            isDirectBuild
        }
    }

    /** Rows whose Settings screen Android guards with "restricted settings". */
    fun isRestrictedKind(kind: PermissionKind) = kind == PermissionKind.CONTROL || kind == PermissionKind.NOTIFICATION_ACCESS

    fun appInfoIntent(context: Context): Intent =
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${context.packageName}"))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
}
