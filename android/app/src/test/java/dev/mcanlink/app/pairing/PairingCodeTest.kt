package dev.mcanlink.app.pairing

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Test

class PairingCodeTest {
    // Shared with mac/Tests/McAnLinkTests/PairingCodeTests.swift.
    private val a = ByteArray(32) { 0x01 }
    private val b = ByteArray(32) { 0x02 }
    private val nonce = ByteArray(16) { 0x03 }

    @Test
    fun sharedVector() {
        assertEquals("222261", PairingCode.compute(a, b, nonce))
    }

    @Test
    fun orderIndependent() {
        assertEquals(PairingCode.compute(a, b, nonce), PairingCode.compute(b, a, nonce))
    }

    @Test
    fun nonceChangesCode() {
        assertNotEquals(PairingCode.compute(a, b, nonce), PairingCode.compute(a, b, ByteArray(16) { 0x04 }))
    }
}
