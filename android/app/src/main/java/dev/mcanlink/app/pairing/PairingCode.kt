package dev.mcanlink.app.pairing

import java.nio.ByteBuffer
import java.security.MessageDigest

/**
 * The 6-digit number both screens show during pairing.
 *
 *   digest = SHA-256(min(pkA, pkB) || max(pkA, pkB) || nonce)
 *   code   = first 4 bytes of digest, big-endian unsigned, mod 1_000_000
 *
 * Both sides compute it from the public keys exchanged in `hello` and a
 * session nonce the Mac generates, so a man in the middle who swapped a key
 * produces a different number on one screen. The Swift side has the same
 * function in Pairing.swift; PairingCodeTest pins a shared vector.
 */
object PairingCode {
    fun compute(localPublicKey: ByteArray, remotePublicKey: ByteArray, nonce: ByteArray): String {
        val (first, second) =
            if (compareUnsigned(localPublicKey, remotePublicKey) <= 0) localPublicKey to remotePublicKey
            else remotePublicKey to localPublicKey
        val digest = MessageDigest.getInstance("SHA-256").apply {
            update(first)
            update(second)
            update(nonce)
        }.digest()
        val n = ByteBuffer.wrap(digest, 0, 4).int.toLong() and 0xFFFF_FFFFL
        return "%06d".format(n % 1_000_000)
    }

    /** Lexicographic comparison of unsigned bytes, shorter array first on a tie. */
    private fun compareUnsigned(a: ByteArray, b: ByteArray): Int {
        val n = minOf(a.size, b.size)
        for (i in 0 until n) {
            val diff = (a[i].toInt() and 0xFF) - (b[i].toInt() and 0xFF)
            if (diff != 0) return diff
        }
        return a.size - b.size
    }
}
