package dev.mcanlink.app.features

import android.app.Activity
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import android.util.Log
import dev.mcanlink.app.net.Session
import dev.mcanlink.app.service.Channels
import dev.mcanlink.app.settings.Permissions
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

/**
 * Deletes gallery photos and videos the Mac asked to delete. Android lets an
 * app delete other apps' media (the camera's) only with the person's consent,
 * unless it has All files access; so each item is tried directly, then through
 * its file with All files access, and whatever is left goes to Android's own
 * "Allow McAnLink to delete…?" dialog on the phone, once per batch.
 *
 * Replies with `photos_deleted` {deleted, failed, pending}; items waiting on
 * the phone's dialog follow in a second `photos_deleted` once it's answered.
 */
object DeleteFeature {
    private const val TAG = "Delete"
    private const val NOTIFICATION_ID = 71
    private val io = Executors.newSingleThreadExecutor()
    private val waiting = ConcurrentHashMap<String, Pair<Session, List<Long>>>()

    fun deletePhotos(context: Context, session: Session, ids: List<Long>, replyTo: Long) = io.execute {
        val app = context.applicationContext
        val deleted = mutableListOf<Long>()
        val failed = mutableListOf<Long>()
        val ask = mutableListOf<Pair<Long, Uri>>()
        for (id in ids) {
            val uri = TransferFeature.mediaUri(app, id)
            val result = try {
                app.contentResolver.delete(uri, null, null) > 0
            } catch (e: SecurityException) {
                null
            } catch (e: Exception) {
                Log.w(TAG, "delete $id failed: ${e.message}"); false
            }
            when {
                result == true -> deleted += id
                result == null && deleteFile(app, uri) -> deleted += id
                result == null -> ask += id to uri
                else -> failed += id
            }
        }
        var pending = emptyList<Long>()
        if (ask.isNotEmpty()) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val key = UUID.randomUUID().toString()
                pending = ask.map { it.first }
                waiting[key] = session to pending
                val request = MediaStore.createDeleteRequest(app.contentResolver, ask.map { it.second })
                askOnPhone(app, request, key, ask.size)
            } else failed += ask.map { it.first }
        }
        session.send("photos_deleted", JSONObject()
            .put("deleted", JSONArray(deleted)).put("failed", JSONArray(failed)).put("pending", JSONArray(pending)), replyTo)
    }

    /** With All files access: delete the file itself, then rescan so the gallery forgets it. */
    private fun deleteFile(context: Context, uri: Uri): Boolean {
        if (!Permissions.hasAllFilesAccess()) return false
        val path = runCatching {
            @Suppress("DEPRECATION")
            context.contentResolver.query(uri, arrayOf(MediaStore.MediaColumns.DATA), null, null, null)
                ?.use { if (it.moveToFirst()) it.getString(0) else null }
        }.getOrNull() ?: return false
        val f = File(path)
        if (!f.delete()) return false
        MediaScannerConnection.scanFile(context, arrayOf(path), null, null)
        return true
    }

    private fun askOnPhone(context: Context, request: PendingIntent, key: String, count: Int) {
        val intent = Intent(context, DeleteConfirmActivity::class.java)
            .putExtra(DeleteConfirmActivity.EXTRA_REQUEST, request)
            .putExtra(DeleteConfirmActivity.EXTRA_KEY, key)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        runCatching { context.startActivity(intent) }
        // Background starts can be blocked: the notification is the way in.
        val tap = PendingIntent.getActivity(context, NOTIFICATION_ID, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val what = if (count == 1) "1 item" else "$count items"
        notifyUser(context, NOTIFICATION_ID, "Delete $what from your gallery?", "Your Mac asked to delete $what. Tap to confirm.", tap, Channels.ALERTS)
    }

    /** The phone's dialog was answered. */
    fun answered(key: String, allowed: Boolean) {
        val (session, ids) = waiting.remove(key) ?: return
        session.send("photos_deleted", JSONObject()
            .put("deleted", JSONArray(if (allowed) ids else emptyList<Long>()))
            .put("failed", JSONArray(if (allowed) emptyList<Long>() else ids))
            .put("pending", JSONArray())
            .put("cancelled", !allowed))
    }
}

/** Shows Android's delete confirmation for media the Mac asked to delete. */
class DeleteConfirmActivity : Activity() {
    companion object {
        const val EXTRA_REQUEST = "request"
        const val EXTRA_KEY = "key"
    }

    private var key = ""

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        key = intent.getStringExtra(EXTRA_KEY) ?: return finish()
        @Suppress("DEPRECATION")
        val request = intent.getParcelableExtra<PendingIntent>(EXTRA_REQUEST) ?: return finish()
        getSystemService(android.app.NotificationManager::class.java).cancel(71)
        if (savedInstanceState == null) {
            runCatching { startIntentSenderForResult(request.intentSender, 1, null, 0, 0, 0) }
                .onFailure { DeleteFeature.answered(key, false); finish() }
        }
    }

    @Deprecated("Activity result API isn't used in this translucent activity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        DeleteFeature.answered(key, resultCode == RESULT_OK)
        finish()
    }
}

