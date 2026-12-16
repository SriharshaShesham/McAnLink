package dev.mcanlink.app.net

import org.json.JSONObject
import java.io.DataInputStream
import java.io.DataOutputStream
import java.io.EOFException
import java.io.InputStream
import java.io.OutputStream

/**
 * Phase 0 wire format: 4-byte big-endian length, then a UTF-8 JSON object with
 * the same field names as proto/mcanlink.proto. Finishing Phase 0 swaps the JSON body
 * for a serialized protobuf Envelope without changing the framing.
 */
object Frames {
    const val PROTOCOL_VERSION = 1
    private const val MAX_FRAME = 1 shl 20 // 1 MiB on the control channel

    fun write(out: OutputStream, body: JSONObject) {
        val bytes = body.toString().toByteArray(Charsets.UTF_8)
        require(bytes.size <= MAX_FRAME) { "frame too large: ${bytes.size}" }
        val data = DataOutputStream(out)
        data.writeInt(bytes.size)
        data.write(bytes)
        data.flush()
    }

    /** Returns null on a clean end of stream. */
    fun read(input: InputStream): JSONObject? {
        val data = DataInputStream(input)
        val length = try {
            data.readInt()
        } catch (_: EOFException) {
            return null
        }
        if (length <= 0 || length > MAX_FRAME) throw IllegalStateException("bad frame length $length")
        val bytes = ByteArray(length)
        data.readFully(bytes)
        return JSONObject(String(bytes, Charsets.UTF_8))
    }

    fun envelope(type: String, id: Long, replyTo: Long = 0, body: JSONObject = JSONObject()): JSONObject =
        JSONObject()
            .put("protocol_version", PROTOCOL_VERSION)
            .put("id", id)
            .put("reply_to", replyTo)
            .put(type, body)
}
