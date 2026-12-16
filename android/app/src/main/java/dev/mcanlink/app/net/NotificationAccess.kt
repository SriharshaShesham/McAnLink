package dev.mcanlink.app.net

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.provider.Settings
import dev.mcanlink.app.notifications.NotificationBridgeService

object NotificationAccess {
    fun isGranted(context: Context): Boolean {
        val component = ComponentName(context, NotificationBridgeService::class.java)
        val enabled = Settings.Secure.getString(context.contentResolver, "enabled_notification_listeners") ?: return false
        return enabled.split(':').any { ComponentName.unflattenFromString(it) == component }
    }

    fun settingsIntent(): Intent =
        Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
}
