package dev.mcanlink.app.service

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

/**
 * Lets the Mac turn the link back on over adb (USB or wireless debugging)
 * after it was switched off on the phone:
 * `am broadcast -n <pkg>/dev.mcanlink.app.service.StartLinkReceiver`.
 * Guarded by DUMP, which the adb shell holds and other apps cannot get.
 * Starting the link only opens the listener; the Mac still has to authenticate.
 */
class StartLinkReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        runCatching { CompanionService.start(context) }
            .onFailure { Log.w("StartLinkReceiver", "could not start the link", it) }
    }
}
