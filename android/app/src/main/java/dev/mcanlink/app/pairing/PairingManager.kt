package dev.mcanlink.app.pairing

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import dev.mcanlink.app.MainActivity
import dev.mcanlink.app.service.Channels
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.flow.MutableStateFlow

data class PairingRequest(val macId: String, val macName: String, val code: String)

/**
 * Holds the one pairing request waiting for the person's answer. The network
 * thread waits on the returned deferred; the UI shows the code from
 * [pending] and calls [respond]. A heads-up notification brings the app
 * forward when it is in the background.
 */
object PairingManager {
    private const val NOTIFICATION_ID = 40
    val pending = MutableStateFlow<PairingRequest?>(null)
    private var decision: CompletableDeferred<Boolean>? = null

    @Synchronized
    fun begin(context: Context, request: PairingRequest): CompletableDeferred<Boolean> {
        decision?.complete(false)
        val next = CompletableDeferred<Boolean>()
        decision = next
        pending.value = request
        notify(context, request)
        return next
    }

    @Synchronized
    fun respond(context: Context, accept: Boolean) {
        decision?.complete(accept)
        decision = null
        pending.value = null
        context.getSystemService(NotificationManager::class.java).cancel(NOTIFICATION_ID)
    }

    @Synchronized
    fun cancel(context: Context, macId: String) {
        if (pending.value?.macId == macId) respond(context, false)
    }

    private fun notify(context: Context, request: PairingRequest) {
        val open = PendingIntent.getActivity(
            context, NOTIFICATION_ID,
            Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val notification = NotificationCompat.Builder(context, Channels.ALERTS)
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setContentTitle("Link ${request.macName}?")
            .setContentText("Check that ${request.code.chunked(2).joinToString(" ")} also shows on the Mac")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_CALL)
            .setContentIntent(open)
            .setFullScreenIntent(open, true)
            .setAutoCancel(true)
            .build()
        context.getSystemService(NotificationManager::class.java).notify(NOTIFICATION_ID, notification)
    }
}
