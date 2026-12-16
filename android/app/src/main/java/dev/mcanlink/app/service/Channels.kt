package dev.mcanlink.app.service

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context

object Channels {
    const val LINK = "mcanlink.link"
    /** Pairing, unlock approvals, screen-share consent: needs the person now. */
    const val ALERTS = "mcanlink.alerts"
    /** Things the Mac sent: pages to continue, files, copied text. */
    const val FROM_MAC = "mcanlink.from_mac"

    fun create(context: Context) {
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(LINK, "Mac link", NotificationManager.IMPORTANCE_LOW).apply {
                description = "Shows while this phone is linked to a Mac"
                setShowBadge(false)
            }
        )
        manager.createNotificationChannel(
            NotificationChannel(ALERTS, "Requests from your Mac", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "Pairing, unlock approvals and screen sharing"
            }
        )
        manager.createNotificationChannel(
            NotificationChannel(FROM_MAC, "From your Mac", NotificationManager.IMPORTANCE_DEFAULT).apply {
                description = "Pages to continue, files and photos sent from the Mac"
            }
        )
    }
}
