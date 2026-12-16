import Foundation
import Testing
@testable import McAnLink

/// The in-window screen over adb against a real phone or the emulator.
/// Skipped unless MCANLINK_SCRCPY_TEST=1 and exactly the target phone is on adb.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["MCANLINK_SCRCPY_TEST"] == "1"))
struct ScrcpyStreamTests {
    final class Counter: @unchecked Sendable {
        let lock = NSLock()
        var frames = 0, sizes: [CGSize] = [], ended: String?
    }

    @Test func appOnItsOwnDisplay() throws {
        let adb = try #require(findTool("adb"))
        let scrcpy = try #require(findTool("scrcpy"))
        let server = try #require(PowerMode.scrcpyServer(scrcpy: scrcpy))
        let serial = try #require(ProcessInfo.processInfo.environment["MCANLINK_ADB_SERIAL"] ?? runTool(adb, ["devices"]).output.split(separator: "\n").dropFirst()
            .first { $0.hasSuffix("\tdevice") }.map { String($0.split(separator: "\t")[0]) })
        let s = ScrcpyStream(.init(adb: adb, serial: serial, server: server.path, version: server.version,
                                   display: PowerMode.phoneDisplay, startApp: "com.android.settings"))
        let c = Counter()
        s.onFrame = { _ in c.lock.withLock { c.frames += 1 } }
        s.onSize = { size in c.lock.withLock { c.sizes.append(size) } }
        s.onEnd = { reason in c.lock.withLock { c.ended = reason } }
        s.start()
        Thread.sleep(forTimeInterval: 4)
        // Scroll down, tap, Back: these must not end the stream.
        s.send(.scroll(x: 0.5, y: 0.5, h: 0, v: -0.6))
        s.send(.touch(action: 0, x: 0.5, y: 0.3)); s.send(.touch(action: 1, x: 0.5, y: 0.3))
        Thread.sleep(forTimeInterval: 1)
        s.send(.button(1))
        Thread.sleep(forTimeInterval: 1)
        let top = runTool(adb, ["-s", serial, "shell", "dumpsys activity activities | grep -E 'displayId=|ResumedActivity' | head -8"]).output
        s.stop()
        let (frames, sizes, ended) = c.lock.withLock { (c.frames, c.sizes, c.ended) }
        e2eLog("scrcpy frames", frames, "sizes", sizes, "ended", ended ?? "-", "\n", top)
        #expect(sizes.first == CGSize(width: 1080, height: 2160))
        #expect(frames > 20)
        #expect(ended == nil)
    }

    @Test func cameraCapture() throws {
        let adb = try #require(findTool("adb"))
        let scrcpy = try #require(findTool("scrcpy"))
        let server = try #require(PowerMode.scrcpyServer(scrcpy: scrcpy))
        let serial = try #require(ProcessInfo.processInfo.environment["MCANLINK_ADB_SERIAL"])
        let renderer = H264Renderer()
        let s = ScrcpyStream(.init(adb: adb, serial: serial, server: server.path, version: server.version, display: nil, camera: true))
        let c = Counter()
        s.onFrame = { renderer.feed($0); c.lock.withLock { c.frames += 1 } }
        s.onSize = { size in c.lock.withLock { c.sizes.append(size) } }
        s.onEnd = { reason in c.lock.withLock { c.ended = reason } }
        s.start()
        Thread.sleep(forTimeInterval: 5)
        let image = renderer.snapshot()
        s.stop()
        let (frames, sizes, ended) = c.lock.withLock { (c.frames, c.sizes, c.ended) }
        e2eLog("camera frames", frames, "sizes", sizes, "ended", ended ?? "-", "image", image.map { "\($0.width)x\($0.height)" } ?? "nil")
        #expect(frames > 10)
        #expect(image != nil)
    }
}
