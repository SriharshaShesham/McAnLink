package dev.mcanlink.app.net

import org.json.JSONObject
import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.DataOutputStream
import java.util.concurrent.atomic.AtomicLong
import javax.net.ssl.SSLSocket

/** Builds envelopes with process-unique ids. */
object Msg {
    private val ids = AtomicLong(1)
    private val envelopeKeys = setOf("protocol_version", "id", "reply_to")

    fun of(type: String, body: JSONObject = JSONObject(), replyTo: Long = 0): JSONObject =
        Frames.envelope(type, ids.getAndIncrement(), replyTo, body)

    /** The envelope's message type: its one key besides the envelope fields. */
    fun typeOf(frame: JSONObject): String? = frame.keys().asSequence().firstOrNull { it !in envelopeKeys }
}

/**
 * One authenticated (or authenticating) TLS connection from a Mac.
 *
 * `channel` is "control" for the main link or "screen" for the binary
 * screen-mirroring stream, which a Mac opens as a second connection.
 */
class Session(val socket: SSLSocket) {
    val input = BufferedInputStream(socket.inputStream)
    private val output = BufferedOutputStream(socket.outputStream, 64 * 1024)

    @Volatile var macId: String? = null
    @Volatile var macName: String = "Mac"
    @Volatile var macKey: ByteArray? = null
    @Volatile var channel: String = "control"
    @Volatile var authenticated = false

    fun send(frame: JSONObject): Boolean = synchronized(output) {
        runCatching { Frames.write(output, frame) }.isSuccess
    }

    fun send(type: String, body: JSONObject = JSONObject(), replyTo: Long = 0): Boolean =
        send(Msg.of(type, body, replyTo))

    /** Binary packet on the screen channel: kind byte, 4-byte length, payload. */
    fun writePacket(kind: Int, payload: ByteArray, offset: Int = 0, length: Int = payload.size): Boolean =
        synchronized(output) {
            runCatching {
                val data = DataOutputStream(output)
                data.writeByte(kind)
                data.writeInt(length)
                data.write(payload, offset, length)
                data.flush()
            }.isSuccess
        }

    fun close() { runCatching { socket.close() } }
}
