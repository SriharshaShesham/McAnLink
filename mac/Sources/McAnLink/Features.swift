import os
import AppKit
import ApplicationServices
import CryptoKit
import Foundation
import Security

// MARK: - File transfer

/// Where a file sent to the phone lands.
enum PhoneDestination: Sendable, Equatable {
    case downloads           // Download/McAnLink
    case photos              // the gallery: Pictures/McAnLink or Movies/McAnLink
    case folder(String)      // a folder in shared storage, relative path (needs All files access)
}

/// Files in both directions over the control channel: an offer, then base64
/// chunks. Received files land in ~/Downloads/McAnLink.
@MainActor
final class TransferManager: ObservableObject {
    struct Item: Identifiable {
        let id: String
        let name: String
        let size: Int64
        var done: Int64 = 0
        let incoming: Bool
        var finished = false
        var url: URL?
        var error: String?
        var progress: Double { size > 0 ? min(1, Double(done) / Double(size)) : (finished ? 1 : 0) }
    }

    weak var model: AppModel?
    @Published var items: [Item] = []
    private var handles: [String: (FileHandle, URL, String)] = [:]   // id -> (handle, url, purpose)
    private var accepts: [String: CheckedContinuation<Bool, Never>] = [:]
    /// Files dragged out of the phone views: request id -> waiting drop, and transfer id -> request id.
    private var pulls: [String: CheckedContinuation<URL?, Never>] = [:]
    private var pullIds: [String: String] = [:]
    /// Progress for pulls that asked for it: request id -> handler, transfer id -> bytes.
    private var pullProgress: [String: @MainActor (Double) -> Void] = [:]
    private var pullBytes: [String: (done: Int64, size: Int64)] = [:]
    /// Phones before 0.2.4 ignore the drag request id and reply with the path or
    /// media id as `request_id`; this maps that back to the waiting drag.
    private var pullFallbacks: [String: String] = [:]
    private var destinations: [String: PhoneDestination] = [:]   // outgoing transfer id -> where it goes
    static let chunk = 192 * 1024

    static var folder: URL {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first!
        let f = downloads.appendingPathComponent("McAnLink", isDirectory: true)
        try? FileManager.default.createDirectory(at: f, withIntermediateDirectories: true)
        return f
    }

    private func uniqueURL(for name: String) -> URL {
        let safe = name.replacingOccurrences(of: "/", with: "_")
        var url = Self.folder.appendingPathComponent(safe)
        var n = 2
        let base = (safe as NSString).deletingPathExtension, ext = (safe as NSString).pathExtension
        while FileManager.default.fileExists(atPath: url.path) {
            url = Self.folder.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
            n += 1
        }
        return url
    }

    func handle(_ type: String, _ b: [String: Any]) {
        let id = b["transfer_id"] as? String ?? ""
        switch type {
        case "file_offer":
            let name = b["name"] as? String ?? "File"
            let replyId = b["request_id"] as? String ?? ""
            let rid = pulls[replyId] != nil ? replyId : pullFallbacks[replyId]
            if let rid, pulls[rid] != nil {
                pullFallbacks = pullFallbacks.filter { $0.value != rid }
                // Dragged to Finder: write to a private temp folder; the drop moves it into place.
                let dir = FileManager.default.temporaryDirectory.appendingPathComponent("McAnLink-drag/\(UUID().uuidString)", isDirectory: true)
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                let url = dir.appendingPathComponent(name.replacingOccurrences(of: "/", with: "_"))
                FileManager.default.createFile(atPath: url.path, contents: nil)
                guard let h = try? FileHandle(forWritingTo: url) else { pulls.removeValue(forKey: rid)?.resume(returning: nil); return }
                handles[id] = (h, url, "drag")
                pullIds[id] = rid
                pullBytes[id] = (0, (b["size"] as? NSNumber)?.int64Value ?? -1)
                return
            }
            let url = uniqueURL(for: name)
            FileManager.default.createFile(atPath: url.path, contents: nil)
            guard let h = try? FileHandle(forWritingTo: url) else { return }
            handles[id] = (h, url, b["purpose"] as? String ?? "share")
            items.insert(Item(id: id, name: url.lastPathComponent, size: (b["size"] as? NSNumber)?.int64Value ?? -1, incoming: true, url: url), at: 0)
        case "file_chunk":
            guard let (h, url, purpose) = handles[id] else { return }
            if let s = b["data"] as? String, let data = Data(base64Encoded: s) {
                h.write(data)
                update(id) { $0.done += Int64(data.count) }
                if var bytes = pullBytes[id] {
                    bytes.done += Int64(data.count)
                    pullBytes[id] = bytes
                    if bytes.size > 0, let rid = pullIds[id] { pullProgress[rid]?(min(1, Double(bytes.done) / Double(bytes.size))) }
                }
            }
            if b["last"] as? Bool == true {
                try? h.close()
                handles[id] = nil
                if purpose == "drag" {
                    pullBytes[id] = nil
                    if let rid = pullIds.removeValue(forKey: id) {
                        pullProgress[rid] = nil
                        pulls.removeValue(forKey: rid)?.resume(returning: url)
                    }
                    return
                }
                update(id) { $0.finished = true }
                completed(url: url, purpose: purpose)
            }
        case "file_accept":
            accepts.removeValue(forKey: id)?.resume(returning: b["accept"] as? Bool ?? false)
        case "file_done":
            update(id) { $0.finished = true; $0.done = $0.size }
            if let dest = destinations.removeValue(forKey: id) { model?.sentToPhone(dest) }
        case "file_error":
            accepts.removeValue(forKey: id)?.resume(returning: false)
            update(id) { $0.error = b["message"] as? String ?? "Failed" }
        default: break
        }
    }

    private func update(_ id: String, _ change: (inout Item) -> Void) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        change(&items[i])
    }

    private func completed(url: URL, purpose: String) {
        switch purpose {
        case "photo":
            NSWorkspace.shared.open(url)
        case "insert":
            let pb = NSPasteboard.general
            pb.clearContents()
            var objects: [NSPasteboardWriting] = [url as NSURL]
            if let image = NSImage(contentsOf: url) { objects.insert(image, at: 0) }
            pb.writeObjects(objects)
            model?.flash("Ready to paste: \(url.lastPathComponent)")
            MacNotifications.shared.simple(id: "insert", title: "Ready to paste", body: "\(url.lastPathComponent) from your phone is on the clipboard", sound: true)
        default:
            MacNotifications.shared.simple(id: "file:\(url.lastPathComponent)", title: "Received from \(model?.phone?.name ?? "phone")",
                                           body: url.lastPathComponent, url: url)
        }
    }

    /// Fetches a phone file for a drag to Finder. [request] sends the fetch with
    /// the given request id; the result is a temp file, or nil if none came.
    func pull(fallbackKey: String, timeout: TimeInterval = 600, progress: (@MainActor (Double) -> Void)? = nil,
              _ request: (String) -> Void) async -> URL? {
        let rid = UUID().uuidString
        return await withCheckedContinuation { (c: CheckedContinuation<URL?, Never>) in
            pulls[rid] = c
            pullFallbacks[fallbackKey] = rid
            if let progress { pullProgress[rid] = progress }
            request(rid)
            DispatchQueue.main.asyncAfter(deadline: .now() + timeout) { [weak self] in
                self?.pullProgress[rid] = nil
                self?.pulls.removeValue(forKey: rid)?.resume(returning: nil)
                self?.pullFallbacks = self?.pullFallbacks.filter { $0.value != rid } ?? [:]
            }
        }
    }

    /// Copies a file already on this Mac (a preview) into Downloads › McAnLink.
    func saveCopy(of source: URL, name: String) -> URL? {
        let url = uniqueURL(for: name)
        do { try FileManager.default.copyItem(at: source, to: url); return url } catch { return nil }
    }

    /// Sends files to the phone: Download/McAnLink by default, the gallery,
    /// or a folder picked in the phone browser. Folders are skipped.
    func send(_ urls: [URL], to dest: PhoneDestination = .downloads) {
        Task {
            for url in urls { await sendOne(url, dest) }
        }
    }

    private func sendOne(_ url: URL, _ dest: PhoneDestination) async {
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            model?.flash("Folders can't be sent yet. Drop the files inside it.")
            return
        }
        guard let link = model?.activeLink, let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return }
        let id = UUID().uuidString
        items.insert(Item(id: id, name: url.lastPathComponent, size: Int64(data.count), incoming: false), at: 0)
        destinations[id] = dest
        var offer: [String: Any] = ["transfer_id": id, "name": url.lastPathComponent, "size": data.count, "mime_type": mime(for: url)]
        switch dest {
        case .downloads: break
        case .photos: offer["dest"] = "photos"
        case .folder(let path): offer["dest"] = "folder"; offer["dest_dir"] = path
        }
        link.send("file_offer", offer)
        let accepted = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            accepts[id] = c
            DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in
                self?.accepts.removeValue(forKey: id)?.resume(returning: false)
            }
        }
        guard accepted else { update(id) { $0.error = "The phone didn't accept the file" }; return }
        var offset = 0
        repeat {
            let end = min(offset + Self.chunk, data.count)
            let piece = data.subdata(in: offset..<end)
            let last = end >= data.count
            // Wait for each chunk to be handed to the network before the next.
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
                link.send("file_chunk", ["transfer_id": id, "data": piece.base64EncodedString(), "last": last]) { c.resume() }
            }
            offset = end
            update(id) { $0.done = Int64(end) }
        } while offset < data.count
    }

    private func mime(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "jpg", "jpeg": "image/jpeg"
        case "png": "image/png"
        case "heic": "image/heic"
        case "gif": "image/gif"
        case "webp": "image/webp"
        case "pdf": "application/pdf"
        case "mp4": "video/mp4"
        case "mov": "video/quicktime"
        case "m4v": "video/x-m4v"
        case "txt": "text/plain"
        case "zip": "application/zip"
        default: "application/octet-stream"
        }
    }
}

// MARK: - Power mode (adb + scrcpy)

enum ForwardResult { case success(Int), failure(String) }

/// Full control, app windows, camera and USB linking through Android's
/// debugging bridge. Uses Homebrew's `adb` and `scrcpy` (Apache-2.0) when
/// installed; nothing here is required for the normal link.
/// A wireless debugging attempt: the address on success, else why it failed.
struct WirelessAttempt: Sendable { let address: String?; let problem: String? }

@MainActor
final class PowerMode: ObservableObject {
    @Published var adbPath = findTool("adb")
    @Published var scrcpyPath = findTool("scrcpy")
    @Published var devices: [String] = []
    @Published var message: String?

    nonisolated static let usbLocalPort = 47124

    func refresh() {
        adbPath = findTool("adb")
        scrcpyPath = findTool("scrcpy")
        guard let adb = adbPath else { devices = []; return }
        let (list, names) = Self.scan(adb: adb, known: serialNumbers)
        devices = list; serialNumbers = names
    }

    /// Same as `refresh()`, with the adb calls off the main thread (for views appearing).
    func refreshInBackground() {
        adbPath = findTool("adb")
        scrcpyPath = findTool("scrcpy")
        guard let adb = adbPath else { devices = []; return }
        let known = serialNumbers
        Task.detached { [weak self] in
            let (list, names) = await offThePool { Self.scan(adb: adb, known: known) }
            await self?.apply(list, names)
        }
    }

    private func apply(_ list: [String], _ names: [String: String]) { devices = list; serialNumbers = names }

    /// Connected phones, one entry each (a phone shows up on USB, by its mDNS
    /// name and as ip:port), USB first.
    nonisolated static func scan(adb: String, known: [String: String]) -> ([String], [String: String]) {
        var names = known
        let all = runTool(adb, ["devices"]).output.split(separator: "\n").dropFirst()
            .compactMap { line -> String? in
                let parts = line.split(separator: "\t")
                return parts.count == 2 && parts[1] == "device" ? String(parts[0]) : nil
            }
        var seen = Set<String>()
        let list = all.sorted { rank($0) < rank($1) }.filter { serial in
            if names[serial] == nil {
                names[serial] = runTool(adb, ["-s", serial, "shell", "getprop", "ro.serialno"], timeout: 3)
                    .output.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            let key = names[serial].flatMap { $0.isEmpty ? nil : $0 } ?? serial
            return seen.insert(key).inserted
        }
        return (list, names)
    }

    /// adb serial → the phone's own serial number, to merge duplicates.
    private var serialNumbers: [String: String] = [:]

    nonisolated static func isUSB(_ serial: String) -> Bool { !serial.contains(":") && !serial.contains("._tcp") }
    nonisolated private static func rank(_ serial: String) -> Int { isUSB(serial) ? 0 : serial.contains("._tcp") ? 1 : 2 }

    /// Finds the phone's wireless debugging and connects (TLS; this Mac's adb
    /// key is already allowed). Returns "ip:port", or nil.
    nonisolated static func connectWireless(adb: String, serial: String?) -> String? {
        tryWireless(adb: adb, serial: serial).address
    }

    /// Like `connectWireless`, saying why it failed.
    nonisolated static func tryWireless(adb: String, serial: String?) -> WirelessAttempt {
        guard let address = wirelessAddress(adb: adb, serial: serial) else {
            return WirelessAttempt(address: nil, problem: "The phone's wireless debugging didn't show up on this network. "
                                   + "Check it's on (Developer options) and both are on the same Wi-Fi.")
        }
        var out = runTool(adb, ["connect", address], timeout: 8).output
        if out.contains("connected to") { return WirelessAttempt(address: address, problem: nil) }
        // An adb server that has run for a long time can lose Local Network
        // access (say, the app that started it was removed): it then gets "No
        // route to host" although this Mac reaches the phone. Restart it once,
        // from McAnLink, and try again.
        if out.contains("No route to host") || out.contains("not permitted"), restartServerOnce(adb) {
            out = runTool(adb, ["connect", address], timeout: 8).output
            if out.contains("connected to") { return WirelessAttempt(address: address, problem: nil) }
        }
        let why = out.trimmingCharacters(in: .whitespacesAndNewlines)
        return WirelessAttempt(address: nil, problem: "adb couldn't connect to \(address)" + (why.isEmpty ? "" : ": \(why)"))
    }

    /// "ip:port" of the phone's wireless debugging: from adb's own mDNS, or,
    /// when that lists nothing (it can miss phones macOS sees), from Bonjour.
    nonisolated static func wirelessAddress(adb: String, serial: String?) -> String? {
        let lines = runTool(adb, ["mdns", "services"], timeout: 5).output.split(separator: "\n")
            .filter { $0.contains("_adb-tls-connect._tcp") }
        if let match = lines.first(where: { line in serial.map { line.contains("adb-\($0)-") } ?? (lines.count == 1) }),
           let address = match.split(whereSeparator: { $0 == "\t" || $0 == " " }).last.map(String.init) {
            return address
        }
        return bonjourAddress(serial: serial)
    }

    /// Browses and resolves `_adb-tls-connect._tcp` with dns-sd (it runs until
    /// stopped, so each call is cut off after two seconds).
    nonisolated static func bonjourAddress(serial: String?) -> String? {
        let type = "_adb-tls-connect._tcp"
        let names = runTool("/usr/bin/dns-sd", ["-B", type, "local"], timeout: 2).output.split(separator: "\n")
            .compactMap { line -> String? in
                guard line.contains(" Add "), let r = line.range(of: type + ". ") else { return nil }
                return String(line[r.upperBound...]).trimmingCharacters(in: .whitespaces)
            }
        let unique = Array(Set(names))
        guard let name = unique.first(where: { n in serial.map { n.contains("adb-\($0)-") } ?? (unique.count == 1) }) else { return nil }
        let resolved = runTool("/usr/bin/dns-sd", ["-L", name, type, "local"], timeout: 2).output
        guard let r = resolved.range(of: #"can be reached at (\S+):(\d+)"#, options: .regularExpression) else { return nil }
        let hostPort = resolved[r].replacingOccurrences(of: "can be reached at ", with: "")
        guard let colon = hostPort.lastIndex(of: ":") else { return nil }
        let host = String(hostPort[..<colon]).trimmingCharacters(in: CharacterSet(charactersIn: "."))
        let port = hostPort[hostPort.index(after: colon)...]
        return ipv4(of: host).map { "\($0):\(port)" }
    }

    nonisolated static func ipv4(of host: String) -> String? {
        var hints = addrinfo()
        hints.ai_family = AF_INET
        hints.ai_socktype = SOCK_STREAM
        var res: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, nil, &hints, &res) == 0, let first = res else { return nil }
        defer { freeaddrinfo(res) }
        var buf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
        first.pointee.ai_addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { sin in
            var a = sin.pointee.sin_addr
            _ = inet_ntop(AF_INET, &a, &buf, socklen_t(INET_ADDRSTRLEN))
        }
        return String(cString: buf)
    }

    /// Restarts the adb server at most once per run (it drops other adb sessions).
    nonisolated static func restartServerOnce(_ adb: String) -> Bool {
        let first = serverRestarted.withLock { done in defer { done = true }; return !done }
        guard first else { return false }
        runTool(adb, ["kill-server"], timeout: 10)
        return runTool(adb, ["start-server"], timeout: 20).status == 0
    }
    nonisolated private static let serverRestarted = OSAllocatedUnfairLock(initialState: false)

    nonisolated func forwardLinkPort() async -> ForwardResult {
        guard let adb = await MainActor.run(body: { findTool("adb") }) else {
            return .failure("Install Android platform tools first: brew install --cask android-platform-tools")
        }
        let list = runTool(adb, ["devices"]).output
        guard list.split(separator: "\n").dropFirst().contains(where: { $0.hasSuffix("\tdevice") }) else {
            return .failure("No phone on USB. Plug it in and allow USB debugging.")
        }
        let r = runTool(adb, ["forward", "tcp:\(Self.usbLocalPort)", "tcp:47123"])
        return r.status == 0 ? .success(Self.usbLocalPort) : .failure("adb forward failed: \(r.output)")
    }

    nonisolated static let directPackage = "dev.mcanlink.app.direct"

    /// Grants the direct phone app log access and "display over other apps"
    /// over adb, so it can send every copy (keyboard included) to the Mac.
    nonisolated func enableAutoClipboard() async -> String {
        guard let adb = await MainActor.run(body: { findTool("adb") }) else {
            return "Install Android platform tools first: brew install --cask android-platform-tools"
        }
        let serials = runTool(adb, ["devices"]).output.split(separator: "\n").dropFirst()
            .compactMap { line -> String? in
                let parts = line.split(separator: "\t")
                return parts.count == 2 && parts[1] == "device" ? String(parts[0]) : nil
            }
        guard !serials.isEmpty else {
            return "No phone over USB or wireless debugging. Connect one (Phone screen › Power mode), then try again."
        }
        var done = 0
        for s in serials where runTool(adb, ["-s", s, "shell", "pm", "path", Self.directPackage]).output.contains("package:") {
            let grant = runTool(adb, ["-s", s, "shell", "pm", "grant", Self.directPackage, "android.permission.READ_LOGS"])
            _ = runTool(adb, ["-s", s, "shell", "appops", "set", Self.directPackage, "SYSTEM_ALERT_WINDOW", "allow"])
            // Android 15+ hides one-time codes from notification listeners without this.
            _ = runTool(adb, ["-s", s, "shell", "appops", "set", Self.directPackage, "RECEIVE_SENSITIVE_NOTIFICATIONS", "allow"])
            // Least-used apps and sizes in the Apps manager.
            _ = runTool(adb, ["-s", s, "shell", "appops", "set", Self.directPackage, "GET_USAGE_STATS", "allow"])
            _ = runTool(adb, ["-s", s, "shell", "am", "start", "-n", "\(Self.directPackage)/dev.mcanlink.app.MainActivity"])
            if grant.status == 0 { done += 1 }
        }
        return done > 0
            ? "Done. Codes will show in new notifications. On the phone, tap Allow if it asks about device logs."
            : "Couldn't find the direct McAnLink app on the connected phone."
    }

    func connectWireless(host: String, pairPort: String?, code: String?, connectPort: String) {
        guard let adb = adbPath else { message = "Install Android platform tools: brew install --cask android-platform-tools"; return }
        Task.detached {
            var text = ""
            if let pairPort, let code, !pairPort.isEmpty, !code.isEmpty {
                text += runTool(adb, ["pair", "\(host):\(pairPort)", code]).output
            }
            text += runTool(adb, ["connect", "\(host):\(connectPort)"]).output
            await MainActor.run {
                self.message = text.trimmingCharacters(in: .whitespacesAndNewlines)
                self.refresh()
            }
        }
    }

    private func launch(_ args: [String]) {
        guard let scrcpy = scrcpyPath else { message = "Install scrcpy for Power mode: brew install scrcpy"; return }
        refresh()
        guard let serial = devices.first else { message = "No phone found over USB or wireless debugging"; return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: scrcpy)
        p.arguments = ["-s", serial, "--window-title", "McAnLink", "--stay-awake"] + args
        var env = ProcessInfo.processInfo.environment
        if let adb = adbPath { env["ADB"] = adb }
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + (env["PATH"] ?? "/usr/bin")
        p.environment = env
        do { try p.run(); message = nil } catch { message = "Couldn't start scrcpy: \(error.localizedDescription)" }
    }

    /// Full mirroring with mouse, keyboard and automatic clipboard sync.
    func fullControl() { launch(["--turn-screen-off"]) }
    /// One app in its own Mac window, on a separate virtual display.
    /// `fullSize`: a landscape display as big as this Mac's screen, shown 1:1
    /// at a monitor density, so the app (and Samsung's taskbar) is readable.
    /// Otherwise a phone-shaped display.
    func openApp(_ package: String, label: String, fullSize: Bool = true) {
        var w = 1080, h = 2160, dpi = 420
        if fullSize, let screen = NSScreen.main {
            let scale = screen.backingScaleFactor
            let area = screen.visibleFrame.size
            // Leave room for the window's title bar; multiples of 8 for the encoder.
            w = Int(area.width * scale) / 8 * 8
            h = Int((area.height - 32) * scale) / 8 * 8
            // ~1.2x Android's baseline per Mac point: like a laptop display, not a phone held close.
            dpi = Int(190 * scale)
        }
        // Samsung draws a taskbar along the bottom of extra displays, and apps
        // won't start on one without system decorations. So the display is a
        // taskbar taller and the window crops that strip away: just the app.
        let bar = (Self.taskbarDp * dpi / 160 + 7) / 8 * 8
        launch(["--new-display=\(w)x\(h + bar)/\(dpi)", "--crop=\(w):\(h):0:0",
                "--start-app=\(package)", "--window-title", label, "--no-vd-destroy-content"])
    }

    /// Height of Samsung's taskbar on an extra display, in dp.
    nonisolated static let taskbarDp = 48

    /// A phone-shaped virtual display for one app inside the McAnLink window.
    nonisolated static let phoneDisplay = ScrcpyStream.Display(
        width: 1080, height: 2160, dpi: 420, cropBottom: (taskbarDp * 420 / 160 + 7) / 8 * 8)

    /// scrcpy's phone-side server and its version, from the Homebrew install.
    nonisolated static func scrcpyServer(scrcpy: String) -> (path: String, version: String)? {
        let prefix = URL(fileURLWithPath: scrcpy).resolvingSymlinksInPath().deletingLastPathComponent().deletingLastPathComponent()
        let candidates: [String?] = [ProcessInfo.processInfo.environment["SCRCPY_SERVER_PATH"],
                          prefix.appendingPathComponent("share/scrcpy/scrcpy-server").path,
                          "/opt/homebrew/share/scrcpy/scrcpy-server", "/usr/local/share/scrcpy/scrcpy-server"]
        guard let path = candidates.compactMap({ $0 }).first(where: { FileManager.default.fileExists(atPath: $0) }),
              let line = runTool(scrcpy, ["--version"]).output.split(separator: "\n").first,
              line.hasPrefix("scrcpy ") else { return nil }
        let parts = line.split(separator: " ")
        return parts.count > 1 ? (path, String(parts[1])) : nil
    }

    /// The phone camera in a Mac window.
    func camera(front: Bool) { launch(["--video-source=camera", "--camera-facing=\(front ? "front" : "back")", "--no-audio"]) }
}

// MARK: - Unlock with phone (experimental, opt-in)

/// When the screen locks, asks the phone for a fingerprint-approved signature
/// over a fresh challenge; only a valid one types the stored login password.
@MainActor
final class UnlockService: ObservableObject {
    weak var model: AppModel?
    @Published var lastResult: String?
    @Published var hasPassword = false
    private var pendingNonce: Data?
    private var pendingExpiry: Int64 = 0
    private var locked = false
    private let service = "dev.mcanlink.unlock"

    var trusted: Bool { AXIsProcessTrusted() }

    func start() {
        hasPassword = readPassword() != nil
        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.screenLocked() }
        }
        dnc.addObserver(forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.locked = false; self?.pendingNonce = nil }
        }
    }

    func requestAccessibility() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    private func keyDefault(_ phoneId: String) -> String { "unlockKey." + phoneId }
    func phoneKey(for phoneId: String) -> String? { UserDefaults.standard.string(forKey: keyDefault(phoneId)) }

    func register() {
        guard model?.has("UNLOCK") == true else { lastResult = "Turn on Unlock Mac in the phone's Settings first"; return }
        model?.send("unlock_register_request")
    }

    func handle(_ type: String, _ b: [String: Any]) {
        guard let model, let phoneId = model.phone?.deviceId else { return }
        if type == "unlock_key" {
            if let key = b["public_key"] as? String {
                UserDefaults.standard.set(key, forKey: keyDefault(phoneId))
                lastResult = "Phone registered for unlocking"
                objectWillChange.send()
            } else {
                lastResult = b["error"] as? String ?? "The phone couldn't create its unlock key"
            }
            return
        }
        // unlock_response
        guard let nonceB64 = b["nonce"] as? String, let nonce = Data(base64Encoded: nonceB64), nonce == pendingNonce else { return }
        pendingNonce = nil
        guard b["approved"] as? Bool == true,
              let sigB64 = b["signature"] as? String, let sigData = Data(base64Encoded: sigB64),
              let keyB64 = phoneKey(for: phoneId), let keyData = Data(base64Encoded: keyB64),
              let key = try? P256.Signing.PublicKey(derRepresentation: keyData),
              let signature = try? P256.Signing.ECDSASignature(derRepresentation: sigData),
              Int64(Date().timeIntervalSince1970 * 1000) < pendingExpiry else {
            lastResult = "Unlock was declined or didn't verify"
            return
        }
        var expiry = pendingExpiry.bigEndian
        let message = Data("mcanlink-unlock-v1".utf8) + nonce + Data("SCREEN_UNLOCK".utf8) + Data(bytes: &expiry, count: 8)
        guard key.isValidSignature(signature, for: message) else { lastResult = "Signature check failed"; return }
        guard locked, let password = readPassword() else { return }
        typePassword(password)
        lastResult = "Unlocked with your phone"
    }

    private func screenLocked() {
        locked = true
        guard let model, model.settings.unlockWithPhone, model.has("UNLOCK"), hasPassword,
              let phoneId = model.phone?.deviceId, phoneKey(for: phoneId) != nil else { return }
        var nonce = Data(count: 32)
        _ = nonce.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 32, $0.baseAddress!) }
        pendingNonce = nonce
        pendingExpiry = Int64(Date().timeIntervalSince1970 * 1000) + 45_000
        model.send("unlock_challenge", [
            "nonce": nonce.base64EncodedString(), "purpose": "SCREEN_UNLOCK",
            "detail": "Unlock \(model.identity.displayName)", "expires_at_ms": pendingExpiry,
        ])
    }

    private func typePassword(_ password: String) {
        let source = CGEventSource(stateID: .hidSystemState)
        for scalar in password.utf16 {
            var c = scalar
            for down in [true, false] {
                let e = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down)
                e?.keyboardSetUnicodeString(stringLength: 1, unicodeString: &c)
                e?.post(tap: .cghidEventTap)
            }
            usleep(8_000)
        }
        for down in [true, false] { CGEvent(keyboardEventSource: source, virtualKey: 36, keyDown: down)?.post(tap: .cghidEventTap) }
    }

    /// Checks the password with Directory Services before saving it in the Keychain.
    func savePassword(_ password: String) -> Bool {
        let user = NSUserName()
        let check = runTool("/usr/bin/dscl", ["/Local/Default", "-authonly", user, password])
        guard check.status == 0 else { lastResult = "That isn't this Mac's login password"; return false }
        deletePassword()
        let item: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: user,
            kSecValueData as String: Data(password.utf8), kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        let ok = SecItemAdd(item as CFDictionary, nil) == errSecSuccess
        hasPassword = ok
        lastResult = ok ? "Password saved in your Keychain" : "Couldn't save to the Keychain"
        return ok
    }

    func deletePassword() {
        SecItemDelete([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service] as CFDictionary)
        hasPassword = false
    }

    private func readPassword() -> String? {
        var result: AnyObject?
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                    kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
