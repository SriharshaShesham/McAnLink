package dev.mcanlink.app.features

import android.content.Context
import android.net.Uri
import android.os.Environment
import dev.mcanlink.app.net.Session
import dev.mcanlink.app.settings.Permissions
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * Browse the phone's shared storage from the Mac. Needs "All files access"
 * (MANAGE_EXTERNAL_STORAGE), which only the direct build declares. Paths on
 * the wire are relative to shared storage and never escape it.
 */
object FileBrowser {
    private const val MAX_ENTRIES = 2000

    private fun root(): File = Environment.getExternalStorageDirectory().canonicalFile

    /** Resolves a relative path inside shared storage, or null if it escapes it. */
    private fun resolve(path: String): File? {
        val root = root()
        val f = File(root, path.trimStart('/')).canonicalFile
        return if (f == root || f.path.startsWith(root.path + File.separator)) f else null
    }

    fun list(session: Session, path: String, replyTo: Long) {
        val reply = JSONObject().put("path", path.trim('/'))
        if (!Permissions.hasAllFilesAccess()) {
            session.send("files_list", reply.put("items", JSONArray()).put("error", if (Permissions.isDirectBuild) "no_access" else "not_in_build"), replyTo)
            return
        }
        val dir = resolve(path)
        if (dir == null || !dir.isDirectory) {
            session.send("files_list", reply.put("items", JSONArray()).put("error", "not_found"), replyTo)
            return
        }
        val entries = (dir.listFiles() ?: emptyArray())
            .filter { !it.name.startsWith(".") }
            .sortedWith(compareBy<File>({ !it.isDirectory }, { it.name.lowercase() }))
        val items = JSONArray()
        entries.take(MAX_ENTRIES).forEach { f ->
            items.put(JSONObject()
                .put("name", f.name)
                .put("dir", f.isDirectory)
                .put("size", if (f.isFile) f.length() else (f.list()?.size ?: 0).toLong())
                .put("modified_ms", f.lastModified()))
        }
        session.send("files_list", reply.put("items", items).put("truncated", entries.size > MAX_ENTRIES), replyTo)
    }

    fun fetch(context: Context, session: Session, path: String, purpose: String = "file", requestId: String = "") {
        if (!Permissions.hasAllFilesAccess()) return
        val f = resolve(path)?.takeIf { it.isFile } ?: return
        TransferFeature.sendUri(context, Uri.fromFile(f), purpose, session, requestId = requestId.ifEmpty { path }, nameOverride = f.name)
    }

    /**
     * Deletes files and folders (with what's inside) in shared storage, then
     * rescans them so the gallery and other apps forget them. Replies with
     * `files_deleted`: the paths deleted and the ones that couldn't be.
     */
    fun delete(context: Context, session: Session, paths: List<String>, replyTo: Long) {
        val deleted = JSONArray()
        val failed = JSONArray()
        val gone = mutableListOf<String>()
        val root = root()
        for (p in paths) {
            val f = resolve(p)
            if (!Permissions.hasAllFilesAccess() || f == null || f == root || !f.exists()) { failed.put(p); continue }
            val inside = if (f.isDirectory) f.walkBottomUp().filter { it.isFile }.take(5000).map { it.path }.toList() else listOf(f.path)
            if (if (f.isDirectory) f.deleteRecursively() else f.delete()) {
                deleted.put(p)
                gone += inside
            } else failed.put(p)
        }
        if (gone.isNotEmpty()) android.media.MediaScannerConnection.scanFile(context, gone.toTypedArray(), null, null)
        session.send("files_deleted", JSONObject().put("deleted", deleted).put("failed", failed), replyTo)
    }

    /**
     * A writable folder for a file dropped onto the Mac's phone browser, or
     * null when browsing isn't allowed (the file then goes to Download/McAnLink).
     */
    fun destination(path: String): File? {
        if (!Permissions.hasAllFilesAccess()) return null
        return resolve(path)?.takeIf { it.isDirectory && it.canWrite() }
    }
}
