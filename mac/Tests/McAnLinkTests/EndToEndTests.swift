import Foundation
import Network
import Testing
@testable import McAnLink

/// Drives the real Mac link code against a phone (or the emulator) reached
/// through `adb forward tcp:47124 tcp:47123`. Skipped unless
/// MCANLINK_E2E=1 is set; pairing is confirmed on the Mac side here and on
/// the phone side by the person (or adb input in CI).
/// Unbuffered log line, so a harness watching the output sees it at once.
func e2eLog(_ items: Any...) {
    FileHandle.standardError.write(Data((items.map { "\($0)" }.joined(separator: " ") + "\n").utf8))
}

@Suite(.enabled(if: ProcessInfo.processInfo.environment["MCANLINK_E2E"] == "1"))
struct EndToEndTests {

    final class Recorder: @unchecked Sendable {
        private let lock = NSLock()
        private var _events: [String] = []
        private var _bodies: [String: [String: Any]] = [:]
        var events: [String] { lock.withLock { _events } }
        func add(_ name: String, _ body: [String: Any] = [:]) { lock.withLock { _events.append(name); _bodies[name] = body } }
        func body(_ name: String) -> [String: Any]? { lock.withLock { _bodies[name] } }
        func clear() { lock.withLock { _events.removeAll(); _bodies.removeAll() } }
        func wait(for name: String, timeout: TimeInterval) -> Bool {
            let deadline = Date().addingTimeInterval(timeout)
            while Date() < deadline { if events.contains(name) { return true }; Thread.sleep(forTimeInterval: 0.1) }
            return false
        }
    }

    @Test func linkPairAndExercise() async throws {
        let identity = MacIdentity.load()
        let expected = ProcessInfo.processInfo.environment["MCANLINK_PHONE_ID"]
        let link = PhoneLink(endpoint: .hostPort(host: "127.0.0.1", port: 47124), identity: identity, expectedPhoneId: expected)
        let r = Recorder()
        link.onEvent = { event in
            switch event {
            case .pairingCode(let code, _, _):
                r.add("pairingCode", ["code": code])
                print("PAIRING CODE: \(code)")
                link.confirmPairing()
            case .paired(let id, _, let adv): r.add("paired", ["id": id, "adv": adv])
            case .authenticated(let id, let name, _): r.add("authenticated", ["id": id, "name": name]); print("AUTHENTICATED \(name) \(id)")
            case .message(let type, let body, _): r.add(type, body)
            case .closed(let reason): r.add("closed", ["reason": reason ?? ""]); print("CLOSED: \(reason ?? "")")
            case .packet: break
            }
        }
        link.start()
        #expect(r.wait(for: "authenticated", timeout: 150))
        #expect(r.wait(for: "capabilities", timeout: 5))
        print("CAPABILITIES:", r.body("capabilities")?["features"] ?? "")
        #expect(r.wait(for: "phone_status", timeout: 5))
        print("STATUS:", r.body("phone_status") ?? [:])

        link.send("ping", ["sent_at_ms": Int64(Date().timeIntervalSince1970 * 1000)])
        #expect(r.wait(for: "pong", timeout: 5))

        link.send("apps_list_request")
        #expect(r.wait(for: "apps_list", timeout: 10))
        print("APPS:", (r.body("apps_list")?["apps"] as? [Any])?.count ?? 0)

        link.send("photos_list_request", ["limit": 5])
        #expect(r.wait(for: "photos_list", timeout: 10))

        link.send("sms_conversations_request")
        #expect(r.wait(for: "sms_conversations", timeout: 10))
        print("SMS:", r.body("sms_conversations") ?? [:])

        link.send("call_log_request")
        #expect(r.wait(for: "call_log", timeout: 10))

        // File to the phone.
        let id = UUID().uuidString
        let payload = Data("Hello from the Mac end-to-end test\n".utf8)
        link.send("file_offer", ["transfer_id": id, "name": "mcanlink-e2e.txt", "size": payload.count, "mime_type": "text/plain"])
        #expect(r.wait(for: "file_accept", timeout: 10))
        link.send("file_chunk", ["transfer_id": id, "data": payload.base64EncodedString(), "last": true])
        #expect(r.wait(for: "file_done", timeout: 10))

        link.send("clipboard_set", ["text": "Clipboard from the Mac e2e test"])
        link.send("handoff_activity", ["url": "https://example.com/e2e", "title": "E2E page", "source_app": "Test"])

        // A screen-share request should come back as an error-free no-op until consent.
        try await Task.sleep(nanoseconds: 1_000_000_000)
        #expect(!r.events.contains("error"), "phone reported: \(r.body("error") ?? [:])")
        link.stop()
    }

    /// Needs MCANLINK_PHONE_ID (already paired). The harness injects an SMS,
    /// a call and a notification with adb, and taps screen-share consent.
    @Test func pinnedLinkLiveEvents() async throws {
        guard let phoneId = ProcessInfo.processInfo.environment["MCANLINK_PHONE_ID"] else { return }
        let identity = MacIdentity.load()
        let link = PhoneLink(endpoint: .hostPort(host: "127.0.0.1", port: 47124), identity: identity, expectedPhoneId: phoneId)
        let r = Recorder()
        link.onEvent = { event in
            switch event {
            case .authenticated: r.add("authenticated")
            case .pairingCode: r.add("pairingCode")
            case .message(let type, let body, _): r.add(type, body); e2eLog("EVENT \(type)")
            case .closed(let reason): r.add("closed", ["reason": reason ?? ""])
            default: break
            }
        }
        link.start()
        #expect(r.wait(for: "authenticated", timeout: 20))
        #expect(!r.events.contains("pairingCode"), "a paired phone must not ask to pair again")
        // Keep the link alive the way the app does (the phone drops silent sessions after 60 s).
        let keepAlive = Task {
            while !Task.isCancelled {
                link.send("ping", ["sent_at_ms": Int64(Date().timeIntervalSince1970 * 1000)])
                try? await Task.sleep(nanoseconds: 10_000_000_000)
            }
        }
        defer { keepAlive.cancel() }
        e2eLog("READY FOR EVENTS")

        #expect(r.wait(for: "sms_changed", timeout: 60))
        link.send("sms_conversations_request")
        #expect(r.wait(for: "sms_conversations", timeout: 10))
        e2eLog("SMS:", r.body("sms_conversations") ?? [:])
        #expect(r.wait(for: "call_state", timeout: 60))
        e2eLog("CALL:", r.body("call_state") ?? [:])
        link.send("call_end")
        #expect(r.wait(for: "notification_posted", timeout: 60))
        e2eLog("NOTIFICATION:", r.body("notification_posted")?["title"] ?? "")

        // Screen: request, wait for consent (tapped by the harness), stream.
        link.send("screen_start", ["max_size": 1280, "bitrate_kbps": 4000])
        e2eLog("WAITING FOR SCREEN CONSENT")
        #expect(r.wait(for: "screen_state", timeout: 90))
        let state = r.body("screen_state") ?? [:]
        e2eLog("SCREEN STATE:", state)
        let screen = PhoneLink(endpoint: .hostPort(host: "127.0.0.1", port: 47124), identity: identity, expectedPhoneId: phoneId, channel: "screen")
        let counts = Recorder()
        let renderer = H264Renderer()
        screen.onEvent = { event in
            if case .packet(let kind, let payload) = event {
                counts.add("kind\(kind)")
                if kind == 1 || kind == 2 { renderer.feed(payload); counts.add("frame") }
            }
            if case .closed(let reason) = event { e2eLog("SCREEN CLOSED:", reason ?? "") }
        }
        screen.start()
        #expect(counts.wait(for: "kind1", timeout: 20) || counts.wait(for: "frame", timeout: 5))
        try await Task.sleep(nanoseconds: 4_000_000_000)
        let frames = counts.events.filter { $0 == "frame" }.count
        e2eLog("SCREEN PACKETS:", counts.events.count, "frames:", frames)
        #expect(frames > 5)
        // A tap and Home through the accessibility service.
        link.send("input_event", ["system_button": 2])
        link.send("screen_stop")
        try await Task.sleep(nanoseconds: 1_000_000_000)
        screen.stop()
        link.stop()
    }

    @Test func screenStreamAndInput() async throws {
        guard let phoneId = ProcessInfo.processInfo.environment["MCANLINK_PHONE_ID"] else { return }
        let identity = MacIdentity.load()
        let link = PhoneLink(endpoint: .hostPort(host: "127.0.0.1", port: 47124), identity: identity, expectedPhoneId: phoneId)
        let r = Recorder()
        link.onEvent = { event in
            if case .authenticated = event { r.add("authenticated") }
            if case .message(let type, let body, _) = event { r.add(type, body) }
        }
        link.start()
        #expect(r.wait(for: "authenticated", timeout: 20))
        link.send("screen_start", ["max_size": 1280, "bitrate_kbps": 4000])
        let deadline = Date().addingTimeInterval(120)
        while Date() < deadline {
            if (r.body("screen_state")?["active"] as? Bool) == true { break }
            if Int(Date().timeIntervalSince1970) % 10 == 0 { link.send("ping", ["sent_at_ms": 0]) }
            try await Task.sleep(nanoseconds: 1_000_000_000)
        }
        let state = r.body("screen_state") ?? [:]
        e2eLog("SCREEN STATE:", state)
        #expect(state["active"] as? Bool == true)

        let screen = PhoneLink(endpoint: .hostPort(host: "127.0.0.1", port: 47124), identity: identity, expectedPhoneId: phoneId, channel: "screen")
        let counts = Recorder()
        let renderer = H264Renderer()
        screen.onEvent = { event in
            if case .packet(let kind, let payload) = event {
                counts.add("kind\(kind)")
                if kind == 1 || kind == 2 { renderer.feed(payload); counts.add("frame") }
            }
        }
        screen.start()
        for _ in 0..<8 {
            link.send("ping", ["sent_at_ms": 0])
            try await Task.sleep(nanoseconds: 1_000_000_000)
        }
        // Swipe up from the home screen, then go Home: exercises the accessibility service.
        link.send("input_event", ["touch": ["pointer_id": 0, "action": 0, "x": 0.5, "y": 0.8]])
        link.send("input_event", ["touch": ["pointer_id": 0, "action": 2, "x": 0.5, "y": 0.5]])
        link.send("input_event", ["touch": ["pointer_id": 0, "action": 1, "x": 0.5, "y": 0.3]])
        try await Task.sleep(nanoseconds: 2_000_000_000)
        link.send("input_event", ["system_button": 2])
        try await Task.sleep(nanoseconds: 1_000_000_000)
        let events = counts.events
        let frames = events.filter { $0 == "frame" }.count
        e2eLog("SCREEN PACKETS:", events.count, "config:", events.filter { $0 == "kind1" }.count, "frames:", frames,
               "decoder status:", renderer.layer.status.rawValue)
        #expect(frames > 5)
        link.send("screen_stop")
        try await Task.sleep(nanoseconds: 1_000_000_000)
        screen.stop()
        link.stop()
    }
    /// Mirroring survives the phone's display going off for longer than the
    /// 60 s idle timeout and coming back on. The harness script turns the
    /// emulator's display off and on with adb while this waits.
    @Test func screenSurvivesDisplayOff() async throws {
        guard let phoneId = ProcessInfo.processInfo.environment["MCANLINK_PHONE_ID"],
              ProcessInfo.processInfo.environment["MCANLINK_SCREEN_OFF_TEST"] != nil else { return }
        let identity = MacIdentity.load()
        let link = PhoneLink(endpoint: .hostPort(host: "127.0.0.1", port: 47124), identity: identity, expectedPhoneId: phoneId)
        let r = Recorder()
        link.onEvent = { event in
            if case .authenticated = event { r.add("authenticated") }
            if case .message(let type, let body, _) = event {
                r.add(type, body)
                if type == "screen_state" { r.add("display_on=\(body["display_on"] as? Bool ?? true) active=\(body["active"] as? Bool ?? false)") }
            }
        }
        link.start()
        #expect(r.wait(for: "authenticated", timeout: 20))
        link.send("screen_start", ["max_size": 1280, "bitrate_kbps": 4000])
        var deadline = Date().addingTimeInterval(120)
        while Date() < deadline, (r.body("screen_state")?["active"] as? Bool) != true {
            link.send("ping", ["sent_at_ms": 0])
            try await Task.sleep(nanoseconds: 2_000_000_000)
        }
        #expect(r.body("screen_state")?["active"] as? Bool == true)

        let screen = PhoneLink(endpoint: .hostPort(host: "127.0.0.1", port: 47124), identity: identity, expectedPhoneId: phoneId, channel: "screen")
        let counts = Recorder()
        screen.onEvent = { event in
            if case .packet(let kind, _) = event, kind == 2 { counts.add("frame") }
            if case .closed = event { counts.add("closed") }
        }
        screen.start()
        try await Task.sleep(nanoseconds: 5_000_000_000)
        let before = counts.events.filter { $0 == "frame" }.count
        // Marker file tells the harness to switch the display off now.
        FileManager.default.createFile(atPath: "/tmp/mcanlink_screen_off_go", contents: nil)
        // Stay linked (pings on the control channel) through 90 s of display-off.
        deadline = Date().addingTimeInterval(90)
        while Date() < deadline {
            link.send("ping", ["sent_at_ms": 0])
            try await Task.sleep(nanoseconds: 5_000_000_000)
        }
        let offFrames = counts.events.filter { $0 == "frame" }.count
        // Harness turns the display back on after 80 s; then a click (wake) arrives too.
        link.send("input_event", ["system_button": 6])
        try await Task.sleep(nanoseconds: 6_000_000_000)
        let after = counts.events.filter { $0 == "frame" }.count
        e2eLog("SCREEN OFF TEST frames before:", before, "through off:", offFrames, "after on:", after,
               "closed:", counts.events.contains("closed"), "states:", r.events.filter { $0.hasPrefix("display_on") })
        #expect(!counts.events.contains("closed"))
        #expect(after > offFrames)
        #expect(r.events.contains("display_on=false active=true"))
        link.send("screen_stop")
        try await Task.sleep(nanoseconds: 1_000_000_000)
        screen.stop()
        link.stop()
    }
    /// Locking the phone mid-session: either sharing survives, or the Mac is
    /// told it's paused and, after unlock, it resumes. The harness script locks
    /// and unlocks the emulator (with a PIN) when the marker files appear.
    @Test func screenResumesAfterLock() async throws {
        guard let phoneId = ProcessInfo.processInfo.environment["MCANLINK_PHONE_ID"],
              ProcessInfo.processInfo.environment["MCANLINK_LOCK_TEST"] != nil else { return }
        let identity = MacIdentity.load()
        let link = PhoneLink(endpoint: .hostPort(host: "127.0.0.1", port: 47124), identity: identity, expectedPhoneId: phoneId)
        let r = Recorder()
        link.onEvent = { event in
            if case .authenticated = event { r.add("authenticated") }
            if case .message(let type, let body, _) = event, type == "screen_state" {
                r.add(type, body)
                r.add("state active=\(body["active"] as? Bool ?? false) display_on=\(body["display_on"] as? Bool ?? true) paused=\(body["paused"] as? Bool ?? false)")
            }
        }
        link.start()
        #expect(r.wait(for: "authenticated", timeout: 20))
        func waitActive(_ seconds: Double) async throws -> Bool {
            let deadline = Date().addingTimeInterval(seconds)
            while Date() < deadline {
                if (r.body("screen_state")?["active"] as? Bool) == true { return true }
                link.send("ping", ["sent_at_ms": 0])
                try await Task.sleep(nanoseconds: 2_000_000_000)
            }
            return false
        }
        link.send("screen_start", ["max_size": 1280, "bitrate_kbps": 4000])
        #expect(try await waitActive(120))
        FileManager.default.createFile(atPath: "/tmp/mcanlink_lock_go", contents: nil)
        for _ in 0..<12 { link.send("ping", ["sent_at_ms": 0]); try await Task.sleep(nanoseconds: 5_000_000_000) }
        let duringLock = r.body("screen_state") ?? [:]
        FileManager.default.createFile(atPath: "/tmp/mcanlink_unlock_go", contents: nil)
        // Sharing resumes only when the person asks again from the Mac (no unasked prompts).
        try await Task.sleep(nanoseconds: 8_000_000_000)
        link.send("screen_start", ["max_size": 1280, "bitrate_kbps": 4000])
        let resumed = try await waitActive(60)
        e2eLog("LOCK TEST during lock:", duringLock, "resumed:", resumed, "states:", r.events.filter { $0.hasPrefix("state ") })
        #expect(resumed)
        link.send("screen_stop")
        try await Task.sleep(nanoseconds: 1_000_000_000)
        link.stop()
    }
    /// Many real-size photos arrive (in batches under the 1 MiB frame cap), and
    /// the phone's storage can be browsed and a file downloaded.
    @Test func photosAndFileBrowser() async throws {
        guard let phoneId = ProcessInfo.processInfo.environment["MCANLINK_PHONE_ID"],
              ProcessInfo.processInfo.environment["MCANLINK_FILES_TEST"] != nil else { return }
        let identity = MacIdentity.load()
        let link = PhoneLink(endpoint: .hostPort(host: "127.0.0.1", port: 47124), identity: identity, expectedPhoneId: phoneId)
        let r = Recorder()
        link.onEvent = { event in
            if case .authenticated = event { r.add("authenticated") }
            if case .message(let type, let body, _) = event {
                r.add(type, body)
                if type == "photos_list" {
                    r.add("batch \((body["items"] as? [Any])?.count ?? 0) append=\(body["append"] as? Bool ?? false) done=\(body["done"] as? Bool ?? false)")
                }
            }
        }
        link.start()
        #expect(r.wait(for: "authenticated", timeout: 20))
        link.send("photos_list_request", ["limit": 120])
        var deadline = Date().addingTimeInterval(90)
        while Date() < deadline, !r.events.contains(where: { $0.hasPrefix("batch") && $0.hasSuffix("done=true") }) {
            try await Task.sleep(nanoseconds: 1_000_000_000)
        }
        let batches = r.events.filter { $0.hasPrefix("batch") }
        let total = batches.compactMap { Int($0.split(separator: " ")[1]) }.reduce(0, +)
        e2eLog("PHOTO BATCHES:", batches, "total:", total)
        #expect(total >= 60)
        #expect(batches.count > 1)

        link.send("files_list_request", ["path": ""])
        try await Task.sleep(nanoseconds: 3_000_000_000)
        let root = r.body("files_list") ?? [:]
        let names = (root["items"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String }
        e2eLog("FILES ROOT:", root["error"] ?? "ok", names.prefix(12))
        #expect(names.contains("DCIM"))
        link.send("files_list_request", ["path": "DCIM/Noise"])
        try await Task.sleep(nanoseconds: 3_000_000_000)
        let dcim = (r.body("files_list")?["items"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String }
        e2eLog("FILES DCIM/Noise:", dcim.count)
        #expect(dcim.count >= 60)
        if let first = dcim.first {
            link.send("phone_file_fetch", ["path": "DCIM/Noise/" + first])
            deadline = Date().addingTimeInterval(30)
            while Date() < deadline, !r.events.contains("file_offer") { try await Task.sleep(nanoseconds: 500_000_000) }
            e2eLog("FILE OFFER:", r.body("file_offer") ?? [:])
            #expect(r.body("file_offer")?["name"] as? String == first)
        }
        // Escaping shared storage is refused.
        link.send("files_list_request", ["path": "../../data"])
        try await Task.sleep(nanoseconds: 2_000_000_000)
        e2eLog("ESCAPE:", r.body("files_list")?["error"] ?? "none")
        #expect(r.body("files_list")?["error"] as? String == "not_found")
        link.stop()
    }
    /// A copy made on the phone reaches the Mac with no tap. The harness types
    /// and copies text on the emulator while this listens.
    /// The Apps manager: metadata list, icons in batches under the frame cap,
    /// launch, and a queued uninstall (confirmed on the phone by the harness).
    @Test func appsManager() async throws {
        guard let phoneId = ProcessInfo.processInfo.environment["MCANLINK_PHONE_ID"],
              ProcessInfo.processInfo.environment["MCANLINK_APPS_TEST"] != nil else { return }
        let link = PhoneLink(endpoint: .hostPort(host: "127.0.0.1", port: 47124), identity: MacIdentity.load(), expectedPhoneId: phoneId)
        let r = Recorder()
        let icons = Recorder()
        link.onEvent = { event in
            if case .authenticated = event { r.add("authenticated") }
            if case .message(let type, let body, _) = event {
                r.add(type, body)
                if type == "apps_icons" { for k in (body["icons"] as? [String: Any] ?? [:]).keys { icons.add(k) } }
            }
        }
        link.start()
        #expect(r.wait(for: "authenticated", timeout: 20))
        link.send("apps_list_request")
        #expect(r.wait(for: "apps_list", timeout: 30))
        let apps = (r.body("apps_list")?["apps"] as? [[String: Any]] ?? []).map(PhoneApp.init(json:))
        let iconDeadline = Date().addingTimeInterval(20)
        while Date() < iconDeadline, Set(icons.events).count < apps.count { try await Task.sleep(nanoseconds: 500_000_000) }
        e2eLog("APPS:", apps.count, "icons:", Set(icons.events).count, "usage:", r.body("apps_list")?["usage_access"] ?? "nil",
               "sample:", apps.prefix(3).map { "\($0.label) \($0.version) last=\(String(describing: $0.lastUsed)) fg=\(String(describing: $0.foreground30d)) size=\(String(describing: $0.sizeBytes))" })
        #expect(apps.count > 5)
        #expect(Set(icons.events).count == apps.count)
        if let target = ProcessInfo.processInfo.environment["MCANLINK_UNINSTALL"] {
            FileManager.default.createFile(atPath: "/tmp/mcanlink_uninstall_go", contents: nil)
            link.send("app_uninstall", ["packages": [target]])
            let deadline = Date().addingTimeInterval(60)
            while Date() < deadline, !r.events.contains("app_uninstall_result") {
                link.send("ping", ["sent_at_ms": 0]); try await Task.sleep(nanoseconds: 1_000_000_000)
            }
            e2eLog("UNINSTALL:", r.body("app_uninstall_result") ?? [:])
            #expect(r.body("app_uninstall_result")?["ok"] as? Bool == true)
        }
        link.stop()
    }

    @Test func phoneCopyReachesMac() async throws {
        guard let phoneId = ProcessInfo.processInfo.environment["MCANLINK_PHONE_ID"],
              ProcessInfo.processInfo.environment["MCANLINK_CLIPBOARD_TEST"] != nil else { return }
        let link = PhoneLink(endpoint: .hostPort(host: "127.0.0.1", port: 47124), identity: MacIdentity.load(), expectedPhoneId: phoneId)
        let r = Recorder()
        link.onEvent = { event in
            if case .authenticated = event { r.add("authenticated") }
            if case .message(let type, let body, _) = event { r.add(type, body) }
        }
        link.start()
        #expect(r.wait(for: "authenticated", timeout: 20))
        FileManager.default.createFile(atPath: "/tmp/mcanlink_copy_go", contents: nil)
        let deadline = Date().addingTimeInterval(45)
        while Date() < deadline, !r.events.contains("clipboard_set") {
            link.send("ping", ["sent_at_ms": 0])
            try await Task.sleep(nanoseconds: 1_000_000_000)
        }
        e2eLog("CLIPBOARD FROM PHONE:", r.body("clipboard_set") ?? [:])
        #expect((r.body("clipboard_set")?["text"] as? String)?.contains("mcanlinkcopy") == true)
        link.stop()
    }

    /// Files dropped on the Photos and Files views land in the gallery and the
    /// shown folder; files dragged out arrive as "drag" transfers.
    @Test func dropAndDragTransfers() async throws {
        guard let phoneId = ProcessInfo.processInfo.environment["MCANLINK_PHONE_ID"],
              ProcessInfo.processInfo.environment["MCANLINK_DRAG_TEST"] != nil else { return }
        let link = PhoneLink(endpoint: .hostPort(host: "127.0.0.1", port: 47124), identity: MacIdentity.load(), expectedPhoneId: phoneId)
        let r = Recorder()
        link.onEvent = { event in
            if case .authenticated = event { r.add("authenticated") }
            if case .message(let type, let body, _) = event { r.add(type, body) }
        }
        link.start()
        #expect(r.wait(for: "authenticated", timeout: 20))

        func push(_ name: String, _ data: Data, _ extra: [String: Any]) -> [String: Any]? {
            let id = UUID().uuidString
            var offer: [String: Any] = ["transfer_id": id, "name": name, "size": data.count, "mime_type": name.hasSuffix(".png") ? "image/png" : "text/plain"]
            extra.forEach { offer[$0.key] = $0.value }
            r.clear()
            link.send("file_offer", offer)
            _ = r.wait(for: "file_accept", timeout: 10)
            link.send("file_chunk", ["transfer_id": id, "data": data.base64EncodedString(), "last": true])
            _ = r.wait(for: "file_done", timeout: 15)
            return r.body("file_done")
        }
        // A 2x2 PNG for the gallery.
        let png = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVR4nGP4z8DAwMDAxMDAwMAAAAwAAf+0AgcAAAAASUVORK5CYII=")!
        let photoDone = push("dropped-photo.png", png, ["dest": "photos"])
        e2eLog("PHOTO DROP:", photoDone ?? [:])
        #expect((photoDone?["saved_to"] as? String)?.contains("Pictures") == true)

        let folderDone = push("dropped-note.txt", Data("hello from the mac".utf8), ["dest": "folder", "dest_dir": "Documents"])
        e2eLog("FOLDER DROP:", folderDone ?? [:])
        #expect(folderDone?["saved_to"] as? String == "Documents")

        r.clear()
        link.send("files_list_request", ["path": "Documents"])
        _ = r.wait(for: "files_list", timeout: 10)
        let names = (r.body("files_list")?["items"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String }
        e2eLog("DOCUMENTS:", names)
        #expect(names.contains("dropped-note.txt"))

        r.clear()
        link.send("phone_file_fetch", ["path": "Documents/dropped-note.txt", "purpose": "drag", "request_id": "drag-1"])
        _ = r.wait(for: "file_offer", timeout: 10)
        let offer = r.body("file_offer")
        e2eLog("DRAG OFFER:", offer ?? [:])
        #expect(offer?["purpose"] as? String == "drag")
        #expect(offer?["request_id"] as? String == "drag-1")
        link.stop()
    }
}
