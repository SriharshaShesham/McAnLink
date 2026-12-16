import Foundation
import CryptoKit

/// The 6-digit number both screens show during pairing. Must stay identical
/// to android/.../pairing/PairingCode.kt:
///
///   digest = SHA-256(min(pkA, pkB) || max(pkA, pkB) || nonce)
///   code   = first 4 bytes of digest, big-endian unsigned, mod 1_000_000
enum PairingCode {
    static func compute(localPublicKey: Data, remotePublicKey: Data, nonce: Data) -> String {
        let (first, second) = localPublicKey.lexicographicallyPrecedesOrEquals(remotePublicKey)
            ? (localPublicKey, remotePublicKey)
            : (remotePublicKey, localPublicKey)
        var hasher = SHA256()
        hasher.update(data: first)
        hasher.update(data: second)
        hasher.update(data: nonce)
        let digest = Data(hasher.finalize())
        let n = digest.prefix(4).reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        return String(format: "%06d", Int(n % 1_000_000))
    }

    static func makeNonce() -> Data {
        Data((0..<16).map { _ in UInt8.random(in: .min ... .max) })
    }
}

private extension Data {
    /// Unsigned lexicographic order; the shorter value wins a tie on prefix.
    func lexicographicallyPrecedesOrEquals(_ other: Data) -> Bool {
        for (a, b) in zip(self, other) where a != b { return a < b }
        return count <= other.count
    }
}
