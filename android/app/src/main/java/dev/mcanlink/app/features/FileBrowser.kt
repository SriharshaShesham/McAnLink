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
     * A writable folder for a file dropped onto the Mac's phone browser, or
     * null when browsing isn't allowed (the file then goes to Download/McAnLink).
     */
    fun destination(path: String): File? {
        if (!Permissions.hasAllFilesAccess()) return null
        return resolve(path)?.takeIf { it.isDirectory && it.canWrite() }
    }
}
