import AppKit
import CoreBluetooth
import CryptoKit
import Foundation
import UserNotifications

// MARK: - Shell helper

@discardableResult
func runTool(_ path: String, _ args: [String], timeout: TimeInterval = 20) -> (status: Int32, output: String) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = args
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = pipe
    do { try process.run() } catch { return (-1, "\(error)") }
    let deadline = Date().addingTimeInterval(timeout)
    while process.isRunning && Date() < deadline { Thread.sleep(forTimeInterval: 0.05) }
    // terminationStatus throws while the process still runs, so wait for it to go.
    if process.isRunning { process.terminate(); process.waitUntilExit() }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    return (process.terminationStatus, String(decoding: data, as: UTF8.self))
}

/// Runs blocking work (such as `runTool`) on a GCD thread and awaits it, so a
/// slow adb call never holds one of the few threads Swift tasks share.
func offThePool<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
    await withCheckedContinuation { c in
        DispatchQueue.global(qos: .utility).async { c.resume(returning: work()) }
    }
}

/// Finds a Homebrew or system tool by name.
func findTool(_ name: String) -> String? {
    ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/usr/sbin",
     NSHomeDirectory() + "/Library/Android/sdk/platform-tools"]
        .map { "\($0)/\(name)" }
        .first { FileManager.default.isExecutableFile(atPath: $0) }
}

// MARK: - Mac notifications

/// Mirrors phone notifications into Notification Center with reply and
/// dismiss, plus calls, continued pages and finished transfers.
final class MacNotifications: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = MacNotifications()
    private var center: UNUserNotificationCenter? { Bundle.main.bundleIdentifier == nil ? nil : UNUserNotificationCenter.current() }

    var onReply: ((String, Int, String) -> Void)?
    var onDismiss: ((String) -> Void)?
    var onAction: ((String, Int) -> Void)?
    var onOpenURL: ((URL) -> Void)?
    var onCall: ((Bool) -> Void)?
    var onOpenApp: (() -> Void)?
    var onCopyCode: ((String) -> Void)?
    /// A click on the "Update available" notification: true for its Update Now button.
    var onUpdate: ((Bool) -> Void)?

    func setUp() {
        guard let center else { return }
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] _, error in
            if let error { self?.authError = error.localizedDescription }
            self?.checkSettings()
        }
        let reply = UNTextInputNotificationAction(identifier: "reply", title: "Reply", options: [], textInputButtonTitle: "Send", textInputPlaceholder: "Message")
        let answer = UNNotificationAction(identifier: "answer", title: "Answer", options: [])
        let decline = UNNotificationAction(identifier: "decline", title: "Decline", options: [.destructive])
        let open = UNNotificationAction(identifier: "open", title: "Open", options: [.foreground])
        let copy = UNNotificationAction(identifier: "copy_code", title: "Copy code", options: [])
        // One action per phone notification so macOS shows it as a button on
        // the banner (two or more go behind "Options"). Closing the banner with
        // its ✕ dismisses it on the phone too (customDismissAction).
        let closes: UNNotificationCategoryOptions = [.customDismissAction]
        center.setNotificationCategories([
            UNNotificationCategory(identifier: "phone.reply", actions: [reply], intentIdentifiers: [], options: closes),
            UNNotificationCategory(identifier: "phone.basic", actions: [], intentIdentifiers: [], options: closes),
            UNNotificationCategory(identifier: "phone.code", actions: [copy], intentIdentifiers: [], options: closes),
            UNNotificationCategory(identifier: "phone.call", actions: [answer, decline], intentIdentifiers: []),
            UNNotificationCategory(identifier: "phone.link", actions: [open], intentIdentifiers: []),
            UNNotificationCategory(identifier: "app.update",
                                   actions: [UNNotificationAction(identifier: "update_now", title: "Update Now", options: [.foreground]),
                                             UNNotificationAction(identifier: "later", title: "Later", options: [])],
                                   intentIdentifiers: []),
        ])
    }

    /// The authorization error macOS gave, if any.
    private var authError: String?
    /// Called with a sentence when macOS won't show our notifications, or nil.
    var onProblem: ((String?) -> Void)?

    /// Reads this app's notification settings and reports anything that hides
    /// phone notifications (refused permission, banners and the list both off).
    func checkSettings() {
        guard let center else { onProblem?("Notifications need the installed McAnLink app."); return }
        center.getNotificationSettings { [weak self] s in
            let problem: String?
            switch s.authorizationStatus {
            case .denied:
                problem = "macOS is blocking McAnLink's notifications. Turn on Allow notifications in System Settings."
            case .notDetermined:
                problem = self?.authError.map { "macOS refused notifications: \($0)" } ?? "McAnLink hasn't been allowed to show notifications yet."
            default:
                if s.alertStyle == .none && s.notificationCenterSetting != .enabled {
                    problem = "Phone notifications reach this Mac but are hidden: banners and Notification Center are both off for McAnLink."
                } else if s.alertStyle == .none {
                    problem = "Banners are off for McAnLink, so phone notifications only appear in Notification Center."
                } else {
                    problem = nil
                }
            }
            self?.onProblem?(problem)
        }
    }

    /// System Settings › Notifications › McAnLink.
    static let settingsURL = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=dev.mcanlink.mac")!

    func post(_ n: MirroredNotification) {
        guard let center else { return }
        let content = UNMutableNotificationContent()
        content.title = n.title.isEmpty ? n.appLabel : n.title
        content.subtitle = n.title.isEmpty ? "" : n.appLabel
        content.body = n.sensitiveRedacted ? "Sensitive content stays on the phone" : n.text
        content.threadIdentifier = n.packageName
        let replyAction = n.actions.first { $0.acceptsText }
        var info: [String: Any] = ["key": n.id, "reply_index": replyAction?.index ?? -1, "kind": "notification"]
        if let code = n.code {
            content.categoryIdentifier = "phone.code"
            content.subtitle = content.subtitle.isEmpty ? "Code \(code)" : "\(content.subtitle) · Code \(code)"
            info["code"] = code
        } else {
            content.categoryIdentifier = replyAction != nil ? "phone.reply" : "phone.basic"
        }
        content.userInfo = info
        content.sound = nil
        center.add(UNNotificationRequest(identifier: "n:" + n.id, content: content, trigger: nil))
    }

    func remove(key: String) {
        center?.removeDeliveredNotifications(withIdentifiers: ["n:" + key])
    }

    func simple(id: String, title: String, body: String, url: URL? = nil, category: String? = nil, sound: Bool = false) {
        guard let center else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        if let url { content.userInfo = ["url": url.absoluteString, "kind": "link"]; content.categoryIdentifier = "phone.link" }
        if let category { content.categoryIdentifier = category }
        if sound { content.sound = .default }
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }

    func call(number: String, name: String) {
        guard let center else { return }
        let content = UNMutableNotificationContent()
        content.title = "Incoming call"
        content.body = name.isEmpty ? number : "\(name) · \(number)"
        content.categoryIdentifier = "phone.call"
        content.userInfo = ["kind": "call"]
        content.sound = .default
        center.add(UNNotificationRequest(identifier: "call", content: content, trigger: nil))
    }

    /// "Update available", like the phone's: Update Now installs, a click shows the notes.
    func updateAvailable(version: String, notes: String) {
        guard let center else { return }
        let content = UNMutableNotificationContent()
        content.title = "Update available"
        content.subtitle = "McAnLink \(version)"
        content.body = notes.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " #*-")) }
            .first { !$0.isEmpty && !$0.lowercased().hasPrefix("mcanlink ") } ?? "A new version of McAnLink is ready to install."
        content.categoryIdentifier = "app.update"
        content.userInfo = ["kind": "update"]
        content.sound = .default
        center.add(UNNotificationRequest(identifier: "update", content: content, trigger: nil))
    }

    func clearUpdate() { center?.removeDeliveredNotifications(withIdentifiers: ["update"]) }

    func clearCall() { center?.removeDeliveredNotifications(withIdentifiers: ["call"]) }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        let kind = info["kind"] as? String
        let key = info["key"] as? String ?? ""
        switch (kind, response.actionIdentifier) {
        case ("notification", "reply"):
            if let text = (response as? UNTextInputNotificationResponse)?.userText, let index = info["reply_index"] as? Int, index >= 0 {
                onReply?(key, index, text)
            }
        case ("notification", UNNotificationDismissActionIdentifier):
            onDismiss?(key)
        case ("notification", "copy_code"):
            if let code = info["code"] as? String { onCopyCode?(code) }
        case ("call", "answer"): onCall?(true)
        case ("call", "decline"): onCall?(false)
        case ("update", "update_now"): onUpdate?(true)
        case ("update", UNNotificationDefaultActionIdentifier): onUpdate?(false)
        case ("update", _): break
        case ("link", _):
            if let s = info["url"] as? String, let url = URL(string: s) { onOpenURL?(url) }
        default:
            if response.actionIdentifier == UNNotificationDefaultActionIdentifier {
                if let s = info["url"] as? String, let url = URL(string: s) { onOpenURL?(url) } else { onOpenApp?() }
            }
        }
    }
}

// MARK: - Browser tab for "continue on phone"

enum BrowserTab {
    struct Tab { let url: String; let title: String; let app: String }

    /// The front tab of the frontmost (or any running) browser, via Apple Events.
    static func current() -> Tab? {
        let scripts: [(bundle: String, name: String, script: String)] = [
            ("com.apple.Safari", "Safari", "tell application \"Safari\" to return (URL of front document) & \"\\n\" & (name of front document)"),
            ("com.google.Chrome", "Chrome", "tell application \"Google Chrome\" to return (URL of active tab of front window) & \"\\n\" & (title of active tab of front window)"),
            ("company.thebrowser.Browser", "Arc", "tell application \"Arc\" to return (URL of active tab of front window) & \"\\n\" & (title of active tab of front window)"),
            ("com.microsoft.edgemac", "Edge", "tell application \"Microsoft Edge\" to return (URL of active tab of front window) & \"\\n\" & (title of active tab of front window)"),
            ("com.brave.Browser", "Brave", "tell application \"Brave Browser\" to return (URL of active tab of front window) & \"\\n\" & (title of active tab of front window)"),
        ]
        let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        let ordered = scripts.sorted { ($0.bundle == front ? 0 : 1) < ($1.bundle == front ? 0 : 1) }
        for s in ordered where running.contains(s.bundle) {
            var error: NSDictionary?
            guard let result = NSAppleScript(source: s.script)?.executeAndReturnError(&error).stringValue else { continue }
            let parts = result.split(separator: "\n", maxSplits: 1).map(String.init)
            if let url = parts.first, url.hasPrefix("http") {
                return Tab(url: url, title: parts.count > 1 ? parts[1] : url, app: s.name)
            }
        }
        return nil
    }
}

// MARK: - Hotspot

enum Hotspot {
    static func wifiDevice() -> String {
        let out = runTool("/usr/sbin/networksetup", ["-listallhardwareports"]).output
        let lines = out.components(separatedBy: "\n")
        for (i, line) in lines.enumerated() where line.contains("Wi-Fi") || line.contains("AirPort") {
            if i + 1 < lines.count, lines[i + 1].hasPrefix("Device: ") { return String(lines[i + 1].dropFirst(8)) }
        }
        return "en0"
    }

    /// Joins the phone's hotspot. Returns nil on success, or the error text.
    static func join(ssid: String, password: String) -> String? {
        let result = runTool("/usr/sbin/networksetup", ["-setairportnetwork", wifiDevice(), ssid, password], timeout: 30)
        let text = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
        return result.status == 0 && text.isEmpty ? nil : (text.isEmpty ? "Couldn't join \(ssid)" : text)
    }
}

// MARK: - Focus via Shortcuts

enum FocusShortcuts {
    static let onName = "McAnLink Focus On"
    static let offName = "McAnLink Focus Off"

    static func available() -> Bool {
        let list = runTool("/usr/bin/shortcuts", ["list"]).output
        return list.contains(onName) && list.contains(offName)
    }

    static func set(_ on: Bool) {
        DispatchQueue.global().async { runTool("/usr/bin/shortcuts", ["run", on ? onName : offName]) }
    }
}

// MARK: - Bluetooth presence

/// Recognises the paired phone's rotating Bluetooth token and estimates
/// whether it is near. Used for auto-connect and lock-when-away; never to
/// release a secret on its own.
final class PresenceMonitor: NSObject, CBCentralManagerDelegate, @unchecked Sendable {
    static var serviceUUID: CBUUID { CBUUID(string: "8F3A6C1E-7B2D-4E5F-9A10-6D61636E6472") }
    static let epoch: TimeInterval = 300

    private var central: CBCentralManager?
    private var keys: [String: SymmetricKey] = [:]      // phone id -> adv key
    private var rssi: Double = -100
    private var lastSeen = Date.distantPast
    private var timer: Timer?
    private(set) var isNear = false
    var onChange: ((_ phoneId: String?, _ near: Bool, _ rssi: Int) -> Void)?
    private var lastPhone: String?

    /// First 8 bytes of HMAC-SHA256(advKey, epoch as big-endian Int64); same as the phone.
    static func token(key: SymmetricKey, epoch: Int64) -> Data {
        var be = epoch.bigEndian
        return Data(HMAC<SHA256>.authenticationCode(for: Data(bytes: &be, count: 8), using: key)).prefix(8)
    }

    func start(phones: [PairedPhone]) {
        keys = Dictionary(uniqueKeysWithValues: phones.compactMap { p in
            Data(base64Encoded: p.advKey).map { (p.id, SymmetricKey(data: $0)) }
        })
        guard !keys.isEmpty else { stop(); return }
        if central == nil { central = CBCentralManager(delegate: self, queue: .main) }
        else if central?.state == .poweredOn { scan() }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.tick() }
    }

    func stop() {
        central?.stopScan()
        timer?.invalidate()
        timer = nil
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn { scan() }
    }

    private func scan() {
        central?.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard let serviceData = advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data],
              let token = serviceData[Self.serviceUUID], token.count == 8 else { return }
        let now = Date().timeIntervalSince1970
        let epoch = Int64(now / Self.epoch)
        for (id, key) in keys {
            for e in [epoch, epoch - 1, epoch + 1] {
                if Self.token(key: key, epoch: e) == token {
                    let value = RSSI.doubleValue
                    if value < 0 { rssi = rssi <= -99 ? value : rssi * 0.7 + value * 0.3 }
                    lastSeen = Date()
                    lastPhone = id
                    evaluate()
                    return
                }
            }
        }
    }

    private func tick() { evaluate() }

    private func evaluate() {
        let stale = Date().timeIntervalSince(lastSeen) > 30
        let near: Bool
        if stale { near = false }
        else if isNear { near = rssi > -90 }       // hysteresis: leave below -90
        else { near = rssi > -75 }                 // arrive above -75
        if near != isNear {
            isNear = near
            onChange?(lastPhone, near, Int(rssi))
        }
    }
}

// MARK: - Locking the Mac

enum ScreenLock {
    /// Sleeps the display, which locks when "Require password immediately" is set.
    static func lockNow() {
        runTool("/usr/bin/pmset", ["displaysleepnow"])
    }
}
