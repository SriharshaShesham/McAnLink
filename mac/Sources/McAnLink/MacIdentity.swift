import Foundation
import CryptoKit

/// This Mac's long-term P-256 identity.
///
/// Phase 0 keeps the raw private key in Application Support with 0600
/// permissions so the device id survives relaunches. Finishing Phase 0 moves it to the
/// Keychain (Secure Enclave where available) and wraps the public key in a
/// self-signed certificate for mutual TLS.
struct MacIdentity {
    let privateKey: P256.Signing.PrivateKey

    /// X.509 SubjectPublicKeyInfo, the same encoding Android's `PublicKey.encoded` produces.
    var publicKeyBytes: Data { privateKey.publicKey.derRepresentation }

    var deviceId: String {
        let digest = SHA256.hash(data: publicKeyBytes)
        return Data(digest).base64URLEncodedString().prefix(22).description
    }

    var displayName: String { Host.current().localizedName ?? "Mac" }

    static func load() -> MacIdentity {
        let url = storageURL()
        if let data = try? Data(contentsOf: url), let key = try? P256.Signing.PrivateKey(rawRepresentation: data) {
            return MacIdentity(privateKey: key)
        }
        let key = P256.Signing.PrivateKey()
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try key.rawRepresentation.write(to: url, options: [.atomic, .completeFileProtection])
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        } catch {
            NSLog("Could not persist identity: \(error)")
        }
        return MacIdentity(privateKey: key)
    }

    private static func storageURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("McAnLink", isDirectory: true).appendingPathComponent("identity.p256")
    }
}

extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
