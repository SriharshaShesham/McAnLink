import Foundation
import Network
import CryptoKit
import Security

/// A phone this Mac has paired with, remembered across launches.
struct PairedPhone: Codable, Identifiable, Hashable {
    var id: String            // device id = hash of the phone's public key
    var name: String
    var advKey: String        // base64, for the Bluetooth presence token
    var lastHost: String?
    var lastPort: Int?
    var pairedAt: Date
    var lastConnected: Date? = nil
}

/// Remembers paired phones in Application Support (pins, not secrets: the
/// phone's id is a hash of its public key).
@MainActor
final class PairedPhoneStore: ObservableObject {
    @Published private(set) var phones: [PairedPhone] = []
    private let url: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        url = base.appendingPathComponent("McAnLink", isDirectory: true).appendingPathComponent("phones.json")
        if let data = try? Data(contentsOf: url), let decoded = try? JSONDecoder().decode([PairedPhone].self, from: data) {
            phones = decoded
        }
    }

    func phone(id: String) -> PairedPhone? { phones.first { $0.id == id } }

    func upsert(_ phone: PairedPhone) {
        phones.removeAll { $0.id == phone.id }
        phones.insert(phone, at: 0)
        save()
    }

    func updateAddress(id: String, host: String, port: Int) {
        guard var p = phone(id: id) else { return }
        p.lastHost = host; p.lastPort = port
        upsert(p)
    }

    /// Most recently connected first.
    var recent: [PairedPhone] {
        phones.sorted { ($0.lastConnected ?? $0.pairedAt) > ($1.lastConnected ?? $1.pairedAt) }
    }

    func markConnected(id: String) {
        guard var p = phone(id: id) else { return }
        p.lastConnected = Date()
        upsert(p)
    }

    func remove(id: String) {
        phones.removeAll { $0.id == id }
        save()
    }

    private func save() {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(phones) { try? data.write(to: url, options: .atomic) }
    }
}

/// Device id from a SubjectPublicKeyInfo: base64url(SHA-256)[0:22], same as the phone.
func deviceId(forSPKI spki: Data) -> String {
    String(Data(SHA256.hash(data: spki)).base64URLEncodedString().prefix(22))
}

/// What the TLS verify block saw, shared with the link that owns it.
final class TrustState: @unchecked Sendable {
    let expectedPhoneId: String?
    private let lock = NSLock()
    private var _spki: Data?
    init(expectedPhoneId: String?) { self.expectedPhoneId = expectedPhoneId }
    var spki: Data? { lock.withLock { _spki } }
    func set(_ value: Data) { lock.withLock { _spki = value } }
}

/// One TLS connection to the phone (control or screen channel).
///
/// Order of events, mirroring the phone's ControlServer:
///  1. TLS. The verify block extracts the phone's key; if the phone is paired
///     its id must match the pin, otherwise the pairing code protects us.
///  2. Mac sends `hello` (its key and id), phone answers `hello` and
///     `auth_challenge`.
///  3. Mac signs the challenge. For an unpaired phone both screens show a code
///     and the person confirms; the phone replies `pair_result`.
///  4. `auth_ok` (control) or binary packets (screen).
final class PhoneLink: @unchecked Sendable {
    enum Event {
        case authenticated(phoneId: String, phoneName: String, phoneKey: Data)
        case pairingCode(code: String, phoneName: String, phoneId: String)
        case paired(phoneId: String, phoneName: String, advKey: String)
        case message(type: String, body: [String: Any], id: UInt64)
        case packet(kind: UInt8, payload: Data)
        case closed(reason: String?)
    }

    let channel: String
    let endpoint: NWEndpoint
    private let identity: MacIdentity
    private let expectedPhoneId: String?
    private let connection: NWConnection
    private let queue: DispatchQueue
    private var buffer = Data()
    private var nextId: UInt64 = 1
    private let trust: TrustState
    private var peerSPKI: Data? { trust.spki }
    private var phoneName = "Phone"
    private var phoneId = ""
    private var authenticated = false
    private var closed = false
    var onEvent: ((Event) -> Void)?

    init(endpoint: NWEndpoint, identity: MacIdentity, expectedPhoneId: String?, channel: String = "control") {
        self.endpoint = endpoint
        self.identity = identity
        self.expectedPhoneId = expectedPhoneId
        self.channel = channel
        self.queue = DispatchQueue(label: "dev.mcanlink.link.\(channel)")

        // The pinning check must be installed before the parameters are handed
        // to NWConnection, which copies them; it records what it saw in `trust`.
        let trust = TrustState(expectedPhoneId: expectedPhoneId)
        self.trust = trust
        let tls = NWProtocolTLS.Options()
        let sec = tls.securityProtocolOptions
        sec_protocol_options_set_min_tls_protocol_version(sec, .TLSv12)
        sec_protocol_options_set_verify_block(sec, { _, secTrustRef, complete in
            let secTrust = sec_trust_copy_ref(secTrustRef).takeRetainedValue()
            guard let chain = SecTrustCopyCertificateChain(secTrust) as? [SecCertificate],
                  let leaf = chain.first,
                  let key = SecCertificateCopyKey(leaf),
                  let x963 = SecKeyCopyExternalRepresentation(key, nil) as Data?,
                  let pub = try? P256.Signing.PublicKey(x963Representation: x963) else {
                complete(false); return
            }
            let spki = pub.derRepresentation
            trust.set(spki)
            if let expected = trust.expectedPhoneId {
                complete(deviceId(forSPKI: spki) == expected)
            } else {
                complete(true)   // first contact: the pairing code guards against a man in the middle
            }
        }, DispatchQueue(label: "dev.mcanlink.trust"))
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        tcp.enableKeepalive = true
        tcp.keepaliveIdle = 15
        tcp.connectionTimeout = 8
        let params = NWParameters(tls: tls, tcp: tcp)
        params.includePeerToPeer = true
        self.connection = NWConnection(to: endpoint, using: params)
    }

    func start() {
        connection.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                self.sendHello()
                self.receive()
            case .failed(let error):
                self.finish("Connection failed: \(error.localizedDescription)")
            case .waiting(let error):
                self.finish("Can't reach the phone: \(error.localizedDescription)")
            case .cancelled:
                self.finish(nil)
            default: break
            }
        }
        connection.start(queue: queue)
    }

    func stop() { connection.cancel() }

    private func finish(_ reason: String?) {
        guard !closed else { return }
        closed = true
        connection.cancel()
        onEvent?(.closed(reason: reason))
    }

    /// Remote host and port once connected, for reconnecting later.
    var remoteAddress: (String, Int)? {
        guard case .hostPort(let host, let port) = connection.currentPath?.remoteEndpoint else { return nil }
        // Keep an IPv6 zone ("%en0"): a link-local address can't be dialled without it.
        return ("\(host)", Int(port.rawValue))
    }

    // MARK: Sending

    func send(_ type: String, _ body: [String: Any] = [:], replyTo: UInt64 = 0, completion: (() -> Void)? = nil) {
        queue.async {
            let id = self.nextId; self.nextId += 1
            guard let data = try? Frames.encode(Frames.envelope(type, id: id, replyTo: replyTo, body: body)) else { return }
            self.connection.send(content: data, completion: .contentProcessed { _ in completion?() })
        }
    }

    private func sendHello() {
        send("hello", [
            "device_id": identity.deviceId,
            "device_name": identity.displayName,
            "kind": "MAC",
            "public_key": identity.publicKeyBytes.base64EncodedString(),
            "protocol_version": Frames.protocolVersion,
            "channel": channel,
        ])
    }

    func confirmPairing() { send("pair_confirm") }
    func cancelPairing() { send("pair_cancel"); queue.asyncAfter(deadline: .now() + 0.5) { self.finish("Pairing cancelled") } }

    // MARK: Receiving

    private func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 256 * 1024) { [weak self] content, _, isComplete, error in
            guard let self else { return }
            if let content { self.buffer.append(content) }
            do {
                try self.process()
            } catch {
                self.finish("Protocol error: \(error)")
                return
            }
            if isComplete || error != nil {
                self.finish(error.map { "Connection closed: \($0.localizedDescription)" } ?? "The phone closed the link")
                return
            }
            self.receive()
        }
    }

    private func process() throws {
        if authenticated && channel == "screen" {
            // Binary packets: kind (1), length (4), payload.
            while buffer.count >= 5 {
                let kind = buffer[buffer.startIndex]
                let length = Int(buffer.dropFirst().prefix(4).reduce(UInt32(0)) { ($0 << 8) | UInt32($1) })
                guard length >= 0, length < 16 << 20 else { throw Frames.FrameError.badLength(length) }
                guard buffer.count >= 5 + length else { break }
                let start = buffer.startIndex + 5
                let payload = buffer.subdata(in: start..<(start + length))
                buffer.removeSubrange(buffer.startIndex..<(start + length))
                onEvent?(.packet(kind: kind, payload: payload))
            }
            return
        }
        // One JSON frame at a time: the screen channel turns binary right after auth.
        while let frame = try Frames.next(&buffer) {
            handle(frame)
            if authenticated && channel == "screen" { try process(); return }
        }
    }

    private func handle(_ frame: [String: Any]) {
        let reserved: Set<String> = ["protocol_version", "id", "reply_to"]
        guard let type = frame.keys.first(where: { !reserved.contains($0) }) else { return }
        let body = frame[type] as? [String: Any] ?? [:]
        let id = (frame["id"] as? NSNumber)?.uint64Value ?? 0

        switch type {
        case "hello":
            guard let keyB64 = body["public_key"] as? String, let key = Data(base64Encoded: keyB64),
                  key == peerSPKI, body["device_id"] as? String == deviceId(forSPKI: key) else {
                finish("The phone's identity didn't match its certificate")
                return
            }
            phoneId = deviceId(forSPKI: key)
            phoneName = body["device_name"] as? String ?? "Phone"
        case "auth_challenge":
            guard let nonceB64 = body["nonce"] as? String, let nonce = Data(base64Encoded: nonceB64), let phoneKey = peerSPKI else { return }
            let message = Data("mcanlink-auth-v1".utf8) + nonce + phoneKey + identity.publicKeyBytes
            guard let signature = try? identity.privateKey.signature(for: message) else { return }
            send("auth_response", ["signature": signature.derRepresentation.base64EncodedString()])
            let paired = body["paired"] as? Bool ?? false
            if !paired {
                let code = PairingCode.compute(localPublicKey: identity.publicKeyBytes, remotePublicKey: phoneKey, nonce: nonce)
                onEvent?(.pairingCode(code: code, phoneName: phoneName, phoneId: phoneId))
            } else if channel == "screen" {
                // The phone streams packets straight after a successful check.
                authenticated = true
            }
        case "pair_result":
            if body["accepted"] as? Bool == true {
                onEvent?(.paired(phoneId: phoneId, phoneName: phoneName, advKey: body["adv_key"] as? String ?? ""))
            } else {
                finish("Pairing was declined on the phone")
            }
        case "auth_ok":
            authenticated = true
            onEvent?(.authenticated(phoneId: phoneId, phoneName: phoneName, phoneKey: peerSPKI ?? Data()))
        case "error":
            let message = body["message"] as? String ?? "The phone refused the connection"
            finish(message == "not paired" ? "This phone isn't paired yet" : message)
        default:
            if authenticated { onEvent?(.message(type: type, body: body, id: id)) }
        }
    }
}
