package dev.mcanlink.app.features

import android.app.PendingIntent
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.util.Base64
import android.util.Log
import android.util.Size
import android.webkit.MimeTypeMap
import dev.mcanlink.app.net.Msg
import dev.mcanlink.app.net.Session
import dev.mcanlink.app.service.LinkState
import org.json.JSONArray
import org.json.JSONObject
import java.io.OutputStream
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

/**
 * File transfer in both directions, plus the recent-photos list.
 *
 * Phase 0 keeps everything on the control channel: `file_offer`, then
 * base64 `file_chunk`s of [CHUNK] bytes, the last one flagged. Received files
 * go to Download/McAnLink through MediaStore, so no storage permission is
 * needed to write them.
 */
object TransferFeature {
    private const val TAG = "Transfer"
    const val CHUNK = 192 * 1024
    private val io = Executors.newSingleThreadExecutor()
    /** Previews have their own threads, so a long video never holds up the next photo. */
    private val previewIo = Executors.newFixedThreadPool(2)
    private val FILES_URI: Uri = MediaStore.Files.getContentUri("external")

    /** [where] is shown to the person; [file] is set when written straight to a folder. */
    private class Incoming(
        val uri: Uri, val stream: OutputStream, val name: String, val mime: String,
        val where: String, val file: java.io.File? = null, var received: Long = 0,
    )
    private val incoming = ConcurrentHashMap<String, Incoming>()

    // ---- From the Mac -----------------------------------------------------

    fun receive(context: Context, session: Session, type: String, body: JSONObject) {
        val id = body.optString("transfer_id")
        when (type) {
            "file_offer" -> {
                val name = body.optString("name", "File").replace('/', '_').take(120)
                val mime = body.optString("mime_type").ifBlank { guessMime(name) }
                val target = openTarget(context, name, mime, body.optString("dest"), body.optString("dest_dir"))
                    ?: return session.send("file_error", JSONObject().put("transfer_id", id).put("message", "Could not save on the phone")).let { }
                incoming[id] = target
                session.send("file_accept", JSONObject().put("transfer_id", id).put("accept", true).put("saved_to", target.where))
            }
            "file_chunk" -> {
                val file = incoming[id] ?: return
                val bytes = Base64.decode(body.optString("data"), Base64.DEFAULT)
                file.stream.write(bytes)
                file.received += bytes.size
                if (body.optBoolean("last")) finishIncoming(context, session, id, file)
            }
            "file_cancel" -> incoming.remove(id)?.let { f ->
                runCatching { f.stream.close() }
                if (f.file != null) f.file.delete() else context.contentResolver.delete(f.uri, null, null)
            }
        }
    }

    /**
     * Where a file from the Mac goes: `dest = "photos"` puts pictures and videos
     * in the gallery (Pictures/McAnLink, Movies/McAnLink); `dest_dir` is a
     * folder in shared storage chosen in the Mac's phone browser (needs All
     * files access). Anything else lands in Download/McAnLink.
     */
    private fun openTarget(context: Context, name: String, mime: String, dest: String, destDir: String): Incoming? {
        if (destDir.isNotEmpty() || dest == "folder") {
            val dir = FileBrowser.destination(destDir)
            if (dir != null) {
                var f = java.io.File(dir, name)
                var n = 2
                val base = name.substringBeforeLast(".")
                val ext = name.substringAfterLast(".", "")
                while (f.exists()) { f = java.io.File(dir, if (ext.isEmpty()) "$base ($n)" else "$base ($n).$ext"); n++ }
                val stream = runCatching { java.io.FileOutputStream(f) }.getOrNull() ?: return null
                val shown = destDir.trim('/').ifEmpty { "Phone storage" }.replace("/", " › ")
                return Incoming(Uri.fromFile(f), stream, f.name, mime, shown, f)
            }
        }
        val (collection, folder) = when {
            dest == "photos" && mime.startsWith("image/") -> MediaStore.Images.Media.EXTERNAL_CONTENT_URI to "Pictures/McAnLink"
            dest == "photos" && mime.startsWith("video/") -> MediaStore.Video.Media.EXTERNAL_CONTENT_URI to "Movies/McAnLink"
            else -> MediaStore.Downloads.EXTERNAL_CONTENT_URI to "Download/McAnLink"
        }
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, mime)
            put(MediaStore.MediaColumns.RELATIVE_PATH, folder)
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val uri = context.contentResolver.insert(collection, values) ?: return null
        val stream = context.contentResolver.openOutputStream(uri) ?: return null
        return Incoming(uri, stream, name, mime, folder.replace("/", " › "))
    }

    private fun finishIncoming(context: Context, session: Session, id: String, file: Incoming) {
        incoming.remove(id)
        file.stream.close()
        val viewUri = if (file.file != null) {
            android.media.MediaScannerConnection.scanFile(context, arrayOf(file.file.path), arrayOf(file.mime), null)
            runCatching {
                androidx.core.content.FileProvider.getUriForFile(context, "${context.packageName}.files", file.file)
            }.getOrNull()
        } else {
            context.contentResolver.update(file.uri, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
            file.uri
        }
        session.send("file_done", JSONObject().put("transfer_id", id).put("size", file.received).put("saved_to", file.where))
        val open = if (viewUri == null) null else PendingIntent.getActivity(
            context, id.hashCode(),
            Intent(Intent.ACTION_VIEW).setDataAndType(viewUri, file.mime)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE
        )
        notifyUser(context, id.hashCode(), "Received from your Mac", "${file.name} is in ${file.where}", open)
    }

    /** Saves image bytes to Pictures/McAnLink and returns the new URI. */
    fun saveImage(context: Context, name: String, bytes: ByteArray): Uri? {
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, "image/png")
            put(MediaStore.MediaColumns.RELATIVE_PATH, "Pictures/McAnLink")
        }
        val uri = context.contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values) ?: return null
        context.contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
        return uri
    }

    // ---- To the Mac -------------------------------------------------------

    /**
     * Streams a content URI to the Mac. With a [session] it goes to that Mac
     * only; otherwise to every connected Mac. [purpose] tells the Mac what to
     * do with it ("share", "photo", "insert"); [requestId] ties it to a request.
     */
    fun sendUri(context: Context, uri: Uri, purpose: String, session: Session? = null, requestId: String = "", nameOverride: String? = null) {
        (if (purpose == "preview") previewIo else io).execute {
            try {
                val (name, size) = queryNameAndSize(context, uri)
                val finalName = nameOverride ?: name
                val mime = context.contentResolver.getType(uri) ?: guessMime(finalName)
                val id = UUID.randomUUID().toString()
                // Written straight to each socket (not the drop-on-overflow broadcast
                // buffer), so no chunk is ever lost.
                val targets = if (session != null) listOf(session) else dev.mcanlink.app.net.ControlServer.controlSessions()
                if (targets.isEmpty()) return@execute
                fun emit(type: String, body: JSONObject) {
                    val msg = Msg.of(type, body)
                    targets.forEach { it.send(msg) }
                }
                emit("file_offer", JSONObject()
                    .put("transfer_id", id).put("name", finalName).put("size", size)
                    .put("mime_type", mime).put("purpose", purpose).put("request_id", requestId))
                context.contentResolver.openInputStream(uri)?.use { input ->
                    val buffer = ByteArray(CHUNK)
                    var sent = 0L
                    while (true) {
                        val n = input.readFully(buffer)
                        if (n <= 0) break
                        sent += n
                        val last = n < CHUNK || (size in 1..sent)
                        emit("file_chunk", JSONObject()
                            .put("transfer_id", id)
                            .put("data", Base64.encodeToString(buffer, 0, n, Base64.NO_WRAP))
                            .put("last", last))
                        if (last) break
                    }
                    if (sent == 0L) emit("file_chunk", JSONObject().put("transfer_id", id).put("data", "").put("last", true))
                }
            } catch (e: Exception) {
                Log.w(TAG, "send failed", e)
            }
        }
    }

    private fun java.io.InputStream.readFully(buffer: ByteArray): Int {
        var total = 0
        while (total < buffer.size) {
            val n = read(buffer, total, buffer.size - total)
            if (n < 0) break
            total += n
        }
        return total
    }

    private fun queryNameAndSize(context: Context, uri: Uri): Pair<String, Long> {
        var name = uri.lastPathSegment ?: "File"
        var size = -1L
        if (uri.scheme == "file") {
            val f = java.io.File(uri.path ?: "")
            return f.name to f.length()
        }
        runCatching {
            context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    c.getString(0)?.let { name = it }
                    if (!c.isNull(1)) size = c.getLong(1)
                }
            }
        }
        return name to size
    }

    private fun guessMime(name: String): String =
        MimeTypeMap.getSingleton().getMimeTypeFromExtension(name.substringAfterLast('.', "").lowercase()) ?: "application/octet-stream"

    // ---- Recent photos ----------------------------------------------------

    fun sendPhotoList(context: Context, session: Session, limit: Int, replyTo: Long) {
        io.execute {
            // Sent in batches: each control frame must stay under 1 MiB, and real
            // photo thumbnails add up fast.
            var items = JSONArray()
            var batchBytes = 0
            var batches = 0
            fun flush(done: Boolean) {
                session.send("photos_list", JSONObject().put("items", items).put("append", batches > 0).put("done", done)
                    .put("permission", items.length() > 0 || batches > 0 || hasPhotoAccess(context)), replyTo)
                batches++
                items = JSONArray()
                batchBytes = 0
            }
            var total = 0
            val projection = arrayOf(
                MediaStore.MediaColumns._ID, MediaStore.MediaColumns.DISPLAY_NAME,
                MediaStore.MediaColumns.DATE_TAKEN, MediaStore.MediaColumns.DATE_ADDED,
                MediaStore.MediaColumns.WIDTH, MediaStore.MediaColumns.HEIGHT, MediaStore.MediaColumns.SIZE,
                MediaStore.Files.FileColumns.MEDIA_TYPE, MediaStore.MediaColumns.DURATION
            )
            val video = MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO
            runCatching {
                // Photos and videos together, newest first (they share one id space).
                context.contentResolver.query(
                    FILES_URI, projection,
                    "${MediaStore.Files.FileColumns.MEDIA_TYPE} IN (?, ?)",
                    arrayOf(MediaStore.Files.FileColumns.MEDIA_TYPE_IMAGE.toString(), video.toString()),
                    "${MediaStore.MediaColumns.DATE_ADDED} DESC"
                )?.use { c ->
                    while (c.moveToNext() && total < limit.coerceIn(1, 300)) {
                        val id = c.getLong(0)
                        val isVideo = c.getInt(7) == video
                        val uri = typedUri(id, isVideo)
                        val thumb = runCatching { jpegBase64(context.contentResolver.loadThumbnail(uri, Size(240, 240), null), 65) }.getOrDefault("")
                        val taken = if (!c.isNull(2)) c.getLong(2) else c.getLong(3) * 1000
                        val item = JSONObject()
                            .put("media_id", id).put("name", c.getString(1) ?: if (isVideo) "Video" else "Photo")
                            .put("date_ms", taken).put("width", c.getInt(4)).put("height", c.getInt(5))
                            .put("size", c.getLong(6)).put("thumb_jpeg", thumb)
                            .put("kind", if (isVideo) "video" else "image")
                        if (isVideo && !c.isNull(8)) item.put("duration_ms", c.getLong(8))
                        val bytes = thumb.length + 200
                        if (batchBytes + bytes > 700_000 && items.length() > 0) flush(done = false)
                        items.put(item)
                        batchBytes += bytes
                        total++
                    }
                }
            }.onFailure { Log.w(TAG, "photo query failed: ${it.message}") }
            flush(done = true)
        }
    }

    private fun hasPhotoAccess(context: Context): Boolean =
        dev.mcanlink.app.settings.Permissions.all(context).firstOrNull { it.kind == dev.mcanlink.app.settings.PermissionKind.PHOTOS }?.granted == true

    fun sendPhoto(context: Context, session: Session, mediaId: Long, purpose: String = "photo", requestId: String = "") {
        sendUri(context, mediaUri(context, mediaId), purpose, session, requestId = requestId.ifEmpty { mediaId.toString() })
    }

    private fun typedUri(id: Long, video: Boolean): Uri = ContentUris.withAppendedId(
        if (video) MediaStore.Video.Media.EXTERNAL_CONTENT_URI else MediaStore.Images.Media.EXTERNAL_CONTENT_URI, id)

    /** The photo or video uri for a gallery id (the two share one id space). */
    fun mediaUri(context: Context, id: Long): Uri {
        val type = runCatching {
            context.contentResolver.query(ContentUris.withAppendedId(FILES_URI, id),
                arrayOf(MediaStore.Files.FileColumns.MEDIA_TYPE), null, null, null)?.use { if (it.moveToFirst()) it.getInt(0) else null }
        }.getOrNull()
        return typedUri(id, type == MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO)
    }
}
