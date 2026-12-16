package dev.mcanlink.app.service

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import dev.mcanlink.app.settings.SettingsStore

/**
 * Restarts the link after a reboot or an app update when "Start link when the
 * phone starts" is on and the link was on before. `connectedDevice` foreground
 * services may start from BOOT_COMPLETED.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED && intent.action != Intent.ACTION_MY_PACKAGE_REPLACED) return
        SettingsStore.init(context)
        if (SettingsStore.startOnBoot && SettingsStore.linkWanted) {
            runCatching { CompanionService.start(context) }
        }
    }
}
