import CoreGraphics
import Darwin
import Foundation

/// The phone's screen through scrcpy's server over adb (USB or wireless
/// debugging), drawn in our own window. It needs no MediaProjection, so the
/// phone never asks to share its screen.
///
/// Wire format (scrcpy 3.x+, `tunnel_forward=true`), checked against 5.0.1:
/// one forwarded port takes the video socket, then the control socket. Video
/// starts with a dummy byte, a 64-byte device name and a 4-byte codec id
/// (`h264`); then 12-byte headers. A header with the top bit set is a session
/// (u32 flags, u32 width, u32 height, no body); otherwise u64 pts+flags
/// (bit 62 config, bit 61 key frame) and a u32 length, then Annex B data.
///
/// `@unchecked Sendable`: `lock` guards every mutable field; one reader thread
/// owns the video socket's reads and `writes` serializes control writes.
final class ScrcpyStream: @unchecked Sendable {
    struct Display: Sendable { var width: Int, height: Int, dpi: Int, cropBottom: Int }
    struct Options: Sendable {
        var adb: String
        var serial: String
        var server: String
        var version: String
        /// A separate virtual display (an app on its own); nil mirrors the phone's screen.
        var display: Display?
        var maxSize = 1600
        var startApp: String?
        /// The phone's back camera instead of its screen (no control).
        var camera = false
    }

    var onFrame: (@Sendable (Data) -> Void)?
    var onSize: (@Sendable (CGSize) -> Void)?
    /// Called once when the stream ends by itself, with the reason.
    var onEnd: (@Sendable (String) -> Void)?

    let options: Options
    private let scid = String(format: "%08x", UInt32.random(in: 1...0x7fff_ffff))
    private let lock = NSLock()
    private let writes = DispatchQueue(label: "dev.mcanlink.scrcpy.control")
    private var video: Int32 = -1
    private var control: Int32 = -1
    private var process: Process?
    private var port = 0
    private var stopped = false
    private var ended = false
    private var size = CGSize(width: 1080, height: 2160)
    private var log = Data()

    init(_ options: Options) { self.options = options }

    var isVirtualDisplay: Bool { options.display != nil }
    var isCamera: Bool { options.camera }

    func start() {
        let t = Thread { [self] in run() }
        t.name = "scrcpy video"
        t.start()
    }

    func stop() {
        let (v, c, p, fwd) = lock.withLock { () -> (Int32, Int32, Process?, Int) in
            stopped = true
            return (video, control, process, port)
        }
        if v >= 0 { shutdown(v, SHUT_RDWR) }
        if c >= 0 { shutdown(c, SHUT_RDWR) }
        p?.terminate()
        if fwd > 0 {
            let adb = options.adb, serial = options.serial
            DispatchQueue.global().async { runTool(adb, ["-s", serial, "forward", "--remove", "tcp:\(fwd)"]) }
        }
    }

    // MARK: Video

    private func run() {
        let adb = options.adb, serial = options.serial
        let push = runTool(adb, ["-s", serial, "push", options.server, "/data/local/tmp/scrcpy-server.jar"])
        guard push.status == 0 else { return end("Couldn't copy scrcpy's server to the phone. \(push.output)") }
        let fwd = runTool(adb, ["-s", serial, "forward", "tcp:0", "localabstract:scrcpy_\(scid)"])
        guard fwd.status == 0, let localPort = Int(fwd.output.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return end("adb couldn't forward a port. \(fwd.output)")
        }
        lock.withLock { port = localPort }
        guard launchServer() else { return end("Couldn't start scrcpy's server on the phone") }

        // The forward accepts at once and drops us until the server listens:
        // the server's dummy byte says it is really there.
        var v: Int32 = -1
        for _ in 0..<100 {
            if lock.withLock({ stopped }) { return }
            let fd = connectLocal(localPort)
            if fd >= 0 {
                var tv = timeval(tv_sec: 2, tv_usec: 0)
                setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
                var byte: UInt8 = 0
                if recv(fd, &byte, 1, 0) == 1 { v = fd; break }
                close(fd)
            }
            usleep(100_000)
        }
        guard v >= 0 else { return end("scrcpy's server didn't answer. \(serverLog())") }
        var none = timeval(tv_sec: 0, tv_usec: 0)
        setsockopt(v, SOL_SOCKET, SO_RCVTIMEO, &none, socklen_t(MemoryLayout<timeval>.size))
        let c = options.camera ? -1 : connectLocal(localPort)
        let cancelled = lock.withLock { () -> Bool in
            video = v; control = c
            return stopped
        }
        defer { close(v); if c >= 0 { close(c) } }
        if cancelled { return }

        guard readExact(v, 64) != nil, let codec = readExact(v, 4) else { return end("scrcpy closed before sending video. \(serverLog())") }
        guard codec == Data("h264".utf8) else { return end("scrcpy sent an unexpected codec") }
        if let app = options.startApp { startApp(app) }

        while let header = readExact(v, 12) {
            let b = [UInt8](header)
            if b[0] & 0x80 != 0 {
                let w = Int(be32(b, 4)), h = Int(be32(b, 8))
                guard w > 0, h > 0 else { continue }
                let s = CGSize(width: w, height: h)
                lock.withLock { size = s }
                onSize?(s)
                continue
            }
            let length = Int(be32(b, 8))
            guard length > 0, length < 16 << 20, let body = readExact(v, length) else { break }
            onFrame?(body)
        }
        end("The phone's screen stream ended. \(serverLog())")
    }

    private func launchServer() -> Bool {
        var args = ["-s", options.serial, "shell", "CLASSPATH=/data/local/tmp/scrcpy-server.jar",
                    "app_process", "/", "com.genymobile.scrcpy.Server", options.version,
                    "scid=\(scid)", "log_level=info", "audio=false", "tunnel_forward=true",
                    "stay_awake=true", "clipboard_autosync=false", "video_bit_rate=8000000"]
        if options.camera {
            args += ["video_source=camera", "camera_facing=back", "max_size=\(options.maxSize)", "control=false"]
        } else if let d = options.display {
            // Samsung only starts apps on displays with system decorations, so
            // the display is taller by its taskbar and the crop removes that strip.
            args += ["new_display=\(d.width)x\(d.height + d.cropBottom)/\(d.dpi)",
                     "crop=\(d.width):\(d.height):0:0", "vd_destroy_content=false"]
        } else {
            args.append("max_size=\(options.maxSize)")
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: options.adb)
        p.arguments = args
        p.standardInput = FileHandle.nullDevice
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        pipe.fileHandleForReading.readabilityHandler = { [weak self] h in
            let d = h.availableData
            guard let self, !d.isEmpty else { return }
            self.lock.withLock { self.log.append(d); if self.log.count > 8192 { self.log.removeFirst(self.log.count - 8192) } }
        }
        p.terminationHandler = { [weak self] _ in
            pipe.fileHandleForReading.readabilityHandler = nil
            guard let self else { return }
            let (v, c) = self.lock.withLock { (self.video, self.control) }
            if v >= 0 { shutdown(v, SHUT_RDWR) }
            if c >= 0 { shutdown(c, SHUT_RDWR) }
        }
        do { try p.run() } catch { return false }
        lock.withLock { process = p }
        return true
    }

    private func end(_ reason: String) {
        let notify = lock.withLock { () -> Bool in
            defer { ended = true }
            return !ended && !stopped
        }
        stop()
        if notify { onEnd?(reason) }
    }

    private func serverLog() -> String {
        let text = lock.withLock { String(decoding: log, as: UTF8.self) }
        return text.split(separator: "\n").filter { $0.contains("ERROR") || $0.contains("Exception") }.prefix(3).joined(separator: " ")
    }

    // MARK: Control

    /// Opens an app on the stream's display.
    func startApp(_ package: String) {
        let name = Array(package.utf8.prefix(255))
        write(Data([16, UInt8(name.count)] + name))
    }

    func send(_ input: ScreenInput) {
        let s = lock.withLock { size }
        let w = Int(s.width), h = Int(s.height)
        var d = Data()
        func u8(_ v: Int) { d.append(UInt8(truncatingIfNeeded: v)) }
        func be<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.bigEndian) { d.append(contentsOf: $0) } }
        func position(_ x: Double, _ y: Double) {
            be(Int32(min(max(x, 0), 1) * Double(w))); be(Int32(min(max(y, 0), 1) * Double(h)))
            be(UInt16(clamping: w)); be(UInt16(clamping: h))
        }
        func fixed(_ f: Double) -> Int16 { Int16(clamping: Int(min(max(f, -1), 1) * 32768)) }
        func key(_ code: Int) {
            for action in [0, 1] { u8(0); u8(action); be(Int32(code)); be(Int32(0)); be(Int32(0)) }
        }
        switch input {
        case .touch(let action, let x, let y):
            // Pointer -2 is a finger, so apps see touches rather than a mouse.
            u8(2); u8(action); be(Int64(-2)); position(x, y)
            be(UInt16(action == 1 ? 0 : 0xFFFF)); be(UInt32(0)); be(UInt32(0))
        case .scroll(let x, let y, let hs, let vs):
            // Values are wheel notches divided by 16.
            u8(3); position(x, y); be(fixed(-hs * 6 / 16)); be(fixed(vs * 6 / 16)); be(Int32(0))
        case .text(let t):
            let bytes = Array(t.utf8.prefix(300))
            u8(1); be(UInt32(bytes.count)); d.append(contentsOf: bytes)
        case .key(let code):
            key(code)
        case .button(let b):
            switch b {
            case 1: key(4)              // Back
            case 2: key(3)              // Home
            case 3: key(187)            // Recent apps
            case 4: u8(5)               // Notification shade
            case 6: key(224)            // Wake
            default: return
            }
        }
        write(d)
    }

    private func write(_ data: Data) {
        writes.async { [self] in
            let fd = lock.withLock { control }
            guard fd >= 0 else { return }
            data.withUnsafeBytes { raw in
                var sent = 0
                while sent < raw.count {
                    let n = Darwin.send(fd, raw.baseAddress! + sent, raw.count - sent, 0)
                    if n <= 0 { return }
                    sent += n
                }
            }
        }
    }

    // MARK: Sockets

    private func connectLocal(_ port: Int) -> Int32 {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return -1 }
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &on, socklen_t(MemoryLayout<Int32>.size))
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = in_port_t(UInt16(port).bigEndian)
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        let ok = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        if ok != 0 { close(fd); return -1 }
        return fd
    }

    private func readExact(_ fd: Int32, _ count: Int) -> Data? {
        var data = Data(count: count)
        var got = 0
        let ok = data.withUnsafeMutableBytes { raw -> Bool in
            while got < count {
                let n = recv(fd, raw.baseAddress! + got, count - got, 0)
                if n <= 0 { return false }
                got += n
            }
            return true
        }
        return ok ? data : nil
    }

    private func be32(_ b: [UInt8], _ i: Int) -> UInt32 {
        UInt32(b[i]) << 24 | UInt32(b[i + 1]) << 16 | UInt32(b[i + 2]) << 8 | UInt32(b[i + 3])
    }
}
