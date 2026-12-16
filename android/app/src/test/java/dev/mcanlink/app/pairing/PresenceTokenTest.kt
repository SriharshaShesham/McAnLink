package dev.mcanlink.app.pairing

import dev.mcanlink.app.features.Presence
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

class PresenceTokenTest {
    // Shared with the Mac's PresenceMonitor: HMAC-SHA256(key, epoch as 8 bytes big-endian), first 8 bytes.
    private val key = ByteArray(32) { it.toByte() }

    @Test
    fun tokenIsEightBytesAndStablePerEpoch() {
        val a = Presence.token(key, 5_900_000)
        assertEquals(8, a.size)
        assertArrayEquals(a, Presence.token(key, 5_900_000))
        assertFalse(a.contentEquals(Presence.token(key, 5_900_001)))
    }

    @Test
    fun matchesSharedVector() {
        val hex = Presence.token(key, 5_900_000).joinToString("") { "%02x".format(it) }
        assertEquals(EXPECTED, hex)
    }

    companion object {
        const val EXPECTED = "6c68ed40493b7f60"
    }
}
