import CryptoKit
import Foundation
import Testing
@testable import McAnLink

// Swift Testing (not XCTest) so the suite runs with Command Line Tools alone.
@Suite struct PairingCodeTests {
    // Shared with android/.../pairing/PairingCodeTest.kt. If one side changes
    // the algorithm, both tests must be updated with a freshly derived vector.
    let a = Data(repeating: 0x01, count: 32)
    let b = Data(repeating: 0x02, count: 32)
    let nonce = Data(repeating: 0x03, count: 16)

    @Test func sharedVector() {
        #expect(PairingCode.compute(localPublicKey: a, remotePublicKey: b, nonce: nonce) == "222261")
    }

    @Test func orderIndependent() {
        #expect(
            PairingCode.compute(localPublicKey: a, remotePublicKey: b, nonce: nonce)
                == PairingCode.compute(localPublicKey: b, remotePublicKey: a, nonce: nonce)
        )
    }

    @Test func nonceChangesCode() {
        #expect(
            PairingCode.compute(localPublicKey: a, remotePublicKey: b, nonce: nonce)
                != PairingCode.compute(localPublicKey: a, remotePublicKey: b, nonce: Data(repeating: 0x04, count: 16))
        )
    }

    @Test func framesRoundTrip() throws {
        var bytes = try Frames.encode(Frames.envelope("ping", id: 7, body: ["sent_at_ms": 123]))
        bytes.append(try Frames.encode(Frames.envelope("pong", id: 8, replyTo: 7)))
        let frames = try Frames.drain(&bytes)
        #expect(frames.count == 2)
        #expect(bytes.isEmpty)
        #expect((frames[0]["ping"] as? [String: Any])?["sent_at_ms"] as? Int == 123)
        #expect(frames[1]["reply_to"] as? Int == 7)
    }

    @Test func presenceTokenMatchesPhone() {
        // Shared with android/.../PresenceTokenTest.kt.
        let key = SymmetricKey(data: Data((0..<32).map { UInt8($0) }))
        let token = PresenceMonitor.token(key: key, epoch: 5_900_000)
        #expect(token.map { String(format: "%02x", $0) }.joined() == "6c68ed40493b7f60")
    }
}

