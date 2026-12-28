import AppKit
import Combine
import CryptoKit
import Foundation
import Network
import UniformTypeIdentifiers

// MARK: - Data the phone sends

struct DiscoveredPhone: Identifiable, Hashable {
    let id: String
    let name: String
    let endpoint: NWEndpoint
}

struct ConnectedPhone {
    let deviceId: String
    let name: String
    var features: Set<String>
}

struct PhoneStatus {
    var battery = -1
    var charging = false
    var network = ""
    var signal = -1
    var doNotDisturb = false
    var dndAccess = false
    var ringer = "normal"
    var media: MediaInfo?
    var storageTotal: Int64 = 0
    var storageFree: Int64 = 0
    var model = ""
    var android = ""
    var appsCount = 0
}

struct MediaInfo: Equatable { var title: String; var artist: String; var app: String; var playing: Bool }

struct NotificationAction: Hashable { let index: Int; let label: String; let acceptsText: Bool }

struct MirroredNotification: Identifiable {
    let id: String
    let packageName: String
    let appLabel: String
    let title: String
    let text: String
    let postedAt: Date
    let sensitiveRedacted: Bool
    let actions: [NotificationAction]
    let icon: NSImage?
    /// A one-time code in the notification, offered as "Copy code".
    var code: String? { sensitiveRedacted ? nil : OneTimeCode.find(in: title + "\n" + text) }
}

struct LiveUpdate: Identifiable { let id: String; let app: String; let title: String; let text: String; let progress: Int; let short: String; let icon: NSImage? }
struct Conversation: Identifiable, Hashable { let id: Int64; let name: String; let addresses: [String]; let snippet: String; let updated: Date; let unread: Int }
struct SmsMessage: Identifiable, Hashable { let id: Int64; let body: String; let date: Date; let outgoing: Bool; let failed: Bool }
struct CallEntry: Identifiable, Hashable { let id = UUID(); let number: String; let name: String; let type: String; let date: Date; let duration: Int }
struct CallState: Equatable { let state: String; let number: String; let name: String }
struct PhotoItem: Identifiable {
    let id: Int64; let name: String; let date: Date; let thumb: NSImage?; var size: Int64 = 0
    var isVideo = false
    var duration: TimeInterval?
}
/// One entry in a phone folder; `path` is relative to the phone's shared storage.
struct PhoneFile: Identifiable, Hashable {
    var id: String { path }
    let name: String
    let path: String
    let isDirectory: Bool
    let size: Int64
    let modified: Date
}
struct PhoneApp: Identifiable, Hashable {
    var id: String { package }
    let package: String
    let label: String
    var version = ""
    var installedAt: Date?
    var updatedAt: Date?
    var system = false
    var canUninstall = true
    /// Usage fields are nil when the phone hasn't got Usage access.
    var lastUsed: Date?
    var foreground30d: TimeInterval?
    var sizeBytes: Int64?

    init(package: String, label: String) { self.package = package; self.label = label }

    init(json o: [String: Any]) {
        func date(_ k: String) -> Date? {
            guard let ms = (o[k] as? NSNumber)?.doubleValue, ms > 0 else { return nil }
            return Date(timeIntervalSince1970: ms / 1000)
        }
        package = o["package_name"] as? String ?? ""
        label = o["label"] as? String ?? package
        version = o["version"] as? String ?? ""
        installedAt = date("installed_at")
        updatedAt = date("updated_at")
        system = o["system"] as? Bool ?? false
        canUninstall = o["can_uninstall"] as? Bool ?? !system
        if o["last_used"] != nil { lastUsed = date("last_used") ?? .distantPast }
        foreground30d = (o["foreground_ms_30d"] as? NSNumber).map { $0.doubleValue / 1000 }
        sizeBytes = (o["size_bytes"] as? NSNumber)?.int64Value
    }

    /// Not opened in the last 30 days (only known with Usage access).
    var unused30d: Bool { guard let lastUsed else { return false }; return lastUsed < Date().addingTimeInterval(-30 * 86_400) }
}
struct Handoff: Equatable { let url: URL; let title: String; let source: String }
struct PairingPrompt: Equatable { let code: String; let phoneName: String }

func image(fromBase64 s: Any?) -> NSImage? {
    guard let s = s as? String, !s.isEmpty, let data = Data(base64Encoded: s) else { return nil }
    return NSImage(data: data)
}

/// Which way copies travel between the Mac and the phone.
enum ClipboardMode: String, CaseIterable, Identifiable {
    case both, toMac, toPhone, off
    var id: String { rawValue }
    var toPhone: Bool { self == .both || self == .toPhone }
    var toMac: Bool { self == .both || self == .toMac }
    var label: String {
        switch self { case .both: "Both ways"; case .toMac: "Phone → Mac"; case .toPhone: "Mac → phone"; case .off: "Off" }
    }
    var symbol: String {
        switch self { case .both: "arrow.left.arrow.right"; case .toMac: "arrow.down.left"; case .toPhone: "arrow.up.right"; case .off: "nosign" }
    }
    var detail: String {
        switch self {
        case .both: "What you copy on either device can be pasted on the other."
        case .toMac: "Copies on the phone come to this Mac; Mac copies stay here."
        case .toPhone: "Copies on this Mac go to the phone; phone copies stay there."
        case .off: "Nothing is shared. Each device keeps its own clipboard."
        }
    }
}

/// A copy that went between the devices; kept in memory only, never saved.
struct Clip: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let fromPhone: Bool
    let date = Date()
}

/// User settings stored in UserDefaults.
final class MacSettings: ObservableObject {
    private let d = UserDefaults.standard
    @Published var showMacNotifications: Bool { didSet { d.set(showMacNotifications, forKey: "showMacNotifications") } }
    @Published var clipboardMode: ClipboardMode { didSet { d.set(clipboardMode.rawValue, forKey: "clipboardMode") } }
    @Published var autoConnect: Bool { didSet { d.set(autoConnect, forKey: "autoConnect") } }
    @Published var openLinksAutomatically: Bool { didSet { d.set(openLinksAutomatically, forKey: "openLinksAutomatically") } }
    @Published var lockWhenAway: Bool { didSet { d.set(lockWhenAway, forKey: "lockWhenAway") } }
    @Published var focusShortcuts: Bool { didSet { d.set(focusShortcuts, forKey: "focusShortcuts") } }
    @Published var unlockWithPhone: Bool { didSet { d.set(unlockWithPhone, forKey: "unlockWithPhone") } }
    /// Show the phone's screen over USB or wireless debugging (scrcpy) when possible, so the phone doesn't ask to share.
    @Published var screenOverAdb: Bool { didSet { d.set(screenOverAdb, forKey: "screenOverAdb") } }
    /// "system", "light" or "dark".
    @Published var appearance: String { didSet { d.set(appearance, forKey: "appearance"); Self.apply(appearance) } }

    static func apply(_ appearance: String) {
        NSApp?.appearance = appearance == "light" ? NSAppearance(named: .aqua)
            : appearance == "dark" ? NSAppearance(named: .darkAqua) : nil
    }

    init() {
        d.register(defaults: ["showMacNotifications": true, "syncClipboard": true, "autoConnect": true, "screenOverAdb": true, "appearance": "dark"])
        showMacNotifications = d.bool(forKey: "showMacNotifications")
        // Before 1.0.4 there was one switch for Mac → phone; phone → Mac was always on.
        clipboardMode = ClipboardMode(rawValue: d.string(forKey: "clipboardMode") ?? "")
            ?? (d.bool(forKey: "syncClipboard") ? .both : .toMac)
        autoConnect = d.bool(forKey: "autoConnect")
        openLinksAutomatically = d.bool(forKey: "openLinksAutomatically")
        lockWhenAway = d.bool(forKey: "lockWhenAway")
        focusShortcuts = d.bool(forKey: "focusShortcuts")
        unlockWithPhone = d.bool(forKey: "unlockWithPhone")
        screenOverAdb = d.bool(forKey: "screenOverAdb")
        appearance = d.string(forKey: "appearance") ?? "dark"
    }
}

// MARK: - The model

@MainActor
final class AppModel: ObservableObject {
    // Connection
    @Published var discovered: [DiscoveredPhone] = []
    @Published var phone: ConnectedPhone?
    @Published var status: String = "Looking for phones on this network"
    @Published var connecting = false
    @Published var lastRoundTripMs: Int?
    @Published var pairing: PairingPrompt?

    // Phone data
    @Published var phoneStatus = PhoneStatus()
    @Published var notifications: [MirroredNotification] = []
    @Published var liveUpdates: [LiveUpdate] = []
    @Published var conversations: [Conversation] = []
    @Published var smsPermission = true
    @Published var threads: [Int64: [SmsMessage]] = [:]
    @Published var smsError: String?
    @Published var callLog: [CallEntry] = []
    @Published var callState: CallState?
    @Published var photos: [PhotoItem] = []
    @Published var photosLoaded = false
    /// Phone file browser: current folder ("" = storage root), its entries, and an error key.
    @Published var phoneFolder = ""
    @Published var phoneFiles: [PhoneFile] = []
    /// Photos and videos the phone is deleting (or waiting to confirm).
    @Published var deletingPhotos: Set<Int64> = []
    /// The last 20 copies between the devices, newest first (memory only).
    @Published var recentClips: [Clip] = []
    let previews = PreviewCache()
    @Published var phoneFilesError: String?
    @Published var phoneFilesLoading = false
    @Published var apps: [PhoneApp] = []
    @Published var appIcons: [String: NSImage] = [:]
    @Published var appsLoading = false
    @Published var appUsageAccess = false
    /// Packages waiting for the phone (or adb) to finish uninstalling.
    @Published var uninstalling: Set<String> = []
    @Published var hotspot: (ssid: String, password: String)?
    @Published var lastHandoff: Handoff?
    @Published var toast: String?

    // Screen
    @Published var screenActive = false
    /// The phone's display is off (sharing continues; a click wakes it).
    @Published var screenDisplayOn = true
    /// Android paused sharing at lock; the phone asks again on unlock.
    @Published var screenPausedMessage: String?
    @Published var screenWanted = false
    /// Photos being saved to a Mac folder ("Download to…" in Photos).
    @Published var photoDownload: PhotoDownload?
    var photoDownloadTask: Task<Void, Never>?
    @Published var screenSize = CGSize(width: 1080, height: 2400)
    /// The screen comes over adb (scrcpy's server), not MediaProjection: no prompts on the phone.
    @Published var screenViaAdb = false
    let renderer = H264Renderer()
    private var adbStream: ScrcpyStream?
    @Published var cameraOpen = false
    @Published var contacts: [PhoneContact] = []
    @Published var contactPhotos: [Int64: NSImage] = [:]
    @Published var contactsLoading = false
    /// nil until the phone answers; false when Contacts isn't allowed.
    @Published var contactsPermission: Bool?
    @Published var phonePermissions: [PhonePermission] = []
    @Published var adbWifi = AdbWifiState()
    /// Callers waiting on the one wireless-debugging connect in flight; nil when none runs.
    var wirelessWaiters: [@MainActor (Bool) -> Void]?
    @Published var wirelessSteps: [SetupStep] = []
    /// "Set up now" was clicked with no phone on adb: the card shows how to connect one.
    @Published var wirelessSetupWaiting = false
    /// adb serial of a phone whose McAnLink link is switched off (it can be turned on from here).
    @Published var phoneLinkOff: String?
    @Published var turningLinkOn = false
    /// Why phone notifications won't show in Notification Center, or nil when they will.
    @Published var macNotificationProblem: String?
    private var scrcpyServer: (path: String, version: String)?

    let identity = MacIdentity.load()
    let store = PairedPhoneStore()
    /// Set only by the README screenshots, so Settings never shows this Mac's real name, phones or codes.
    var sampleConnection: (phones: [PairedPhone], thisMac: String)?
    var settings = MacSettings()
    let transfers = TransferManager()
    let power = PowerMode()
    let updater = Updater()
    let unlock = UnlockService()
    let presence = PresenceMonitor()

    private let discovery = Discovery()
    private var link: PhoneLink?
    private var screenLink: PhoneLink?
    private var pingTimer: Timer?
    private var clipboardTimer: Timer?
    private var lastChangeCount = NSPasteboard.general.changeCount
    private var reconnectAttempts = 0
    private var userDisconnected = false
    private var connectingViaBonjour = false
    private var cancellables: Set<AnyCancellable> = []

    init() {
        discovery.onUpdate = { [weak self] phones in
            Task { @MainActor in self?.discoveryChanged(phones) }
        }
        discovery.start()
        transfers.model = self
        unlock.model = self
        setUpNotifications()
        startClipboardWatch()
        presence.onChange = { [weak self] id, near, rssi in
            Task { @MainActor in self?.presenceChanged(phoneId: id, near: near, rssi: rssi) }
        }
        presence.start(phones: store.phones)
        settings.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }.store(in: &cancellables)
        power.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }.store(in: &cancellables)
        transfers.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }.store(in: &cancellables)
        store.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }.store(in: &cancellables)
        unlock.start()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.reconnectToKnown() }
    }

    func has(_ feature: String) -> Bool { phone?.features.contains(feature) == true }

    // MARK: Connecting

    private func discoveryChanged(_ phones: [DiscoveredPhone]) {
        discovered = phones
        // A saved address can go stale (the phone's IPv6 changes): when Bonjour
        // finds the phone, use that instead of waiting on the old address.
        if phone == nil && connecting && !connectingViaBonjour && settings.autoConnect && !userDisconnected,
           let known = phones.first(where: { store.phone(id: $0.id) != nil }) {
            connect(to: known)
            return
        }
        if phone == nil && !connecting {
            status = phones.isEmpty ? "Looking for phones on this network" : "\(phones.count) phone\(phones.count == 1 ? "" : "s") found"
            if settings.autoConnect && !userDisconnected, let known = phones.first(where: { store.phone(id: $0.id) != nil }) {
                connect(to: known)
            }
        }
    }

    func connect(to discoveredPhone: DiscoveredPhone) {
        let pinned = store.phone(id: discoveredPhone.id) != nil ? discoveredPhone.id : nil
        open(endpoint: discoveredPhone.endpoint, expectedId: pinned, label: discoveredPhone.name)
        connectingViaBonjour = true
    }

    /// A phone linked before: on this network through Bonjour, else its last address.
    func connect(saved p: PairedPhone) {
        if let d = discovered.first(where: { $0.id == p.id }) { connect(to: d); return }
        if let host = p.lastHost, let port = p.lastPort, !(host.lowercased().hasPrefix("fe80") && !host.contains("%")) {
            connect(host: host, port: port, expectedId: p.id)
        } else {
            status = "\(p.name) isn't on this network. Open McAnLink on the phone and tap Start link, or use USB."
        }
    }

    func isNearby(_ p: PairedPhone) -> Bool { discovered.contains { $0.id == p.id } }

    /// Connect to "host:port" typed by the person (or 127.0.0.1 for USB).
    func connect(host: String, port: Int, expectedId: String? = nil) {
        guard let p = NWEndpoint.Port(rawValue: UInt16(clamping: port)) else { return }
        open(endpoint: .hostPort(host: NWEndpoint.Host(host), port: p), expectedId: expectedId, label: host)
    }

    /// USB: forward a local port to the phone with adb, then connect through it.
    func connectOverUSB() {
        Task.detached { [weak self] in
            guard let self else { return }
            let result = await self.power.forwardLinkPort()
            await MainActor.run {
                switch result {
                case .success(let port):
                    let expected = self.store.recent.first?.id
                    self.connect(host: "127.0.0.1", port: port, expectedId: expected)
                case .failure(let message):
                    self.status = message
                }
            }
        }
    }

    private func open(endpoint: NWEndpoint, expectedId: String?, label: String) {
        link?.stop()
        userDisconnected = false
        connecting = true
        status = "Connecting to \(label)"
        let l = PhoneLink(endpoint: endpoint, identity: identity, expectedPhoneId: expectedId)
        l.onEvent = { [weak self, weak l] event in
            Task { @MainActor in
                guard let self, let l, self.link === l else { return }
                self.handle(event, from: l)
            }
        }
        link = l
        connectingViaBonjour = false
        l.start()
        // A dead address can hang for over a minute: give up after 10 s and retry.
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self, weak l] in
            guard let self, let l, self.link === l, self.connecting, self.phone == nil, self.pairing == nil else { return }
            l.stop()
        }
    }

    func disconnect() {
        userDisconnected = true
        closeScreen()
        link?.stop()
        link = nil
        linkClosed(reason: "Disconnected")
    }

    func forget(phoneId: String) {
        store.remove(id: phoneId)
        presence.start(phones: store.phones)
        if phone?.deviceId == phoneId { disconnect() }
    }

    func confirmPairing() { link?.confirmPairing() }
    func cancelPairing() { link?.cancelPairing(); pairing = nil }

    private func reconnectToKnown() {
        guard phone == nil, !connecting, settings.autoConnect, !userDisconnected else { return }
        if let d = discovered.first(where: { store.phone(id: $0.id) != nil }) { connect(to: d); return }
        // Older builds saved link-local IPv6 without its zone; those fail with
        // "Network is down", so wait for Bonjour instead.
        if let p = store.phones.first, let host = p.lastHost, let port = p.lastPort,
           !(host.lowercased().hasPrefix("fe80") && !host.contains("%")) {
            connect(host: host, port: port, expectedId: p.id)
        }
    }

    private func linkClosed(reason: String?) {
        let wasConnected = phone != nil
        phone = nil
        connecting = false
        pairing = nil
        pingTimer?.invalidate()
        // Keep wanting the screen so it resumes when the link comes back.
        closeScreen(keepWanted: !userDisconnected)
        if !screenViaAdb { screenActive = false }
        callState = nil
        // The phone re-sends it on the next link; a stale "on" would hide the off-to-on change.
        adbWifi = AdbWifiState()
        status = reason ?? "Disconnected"
        if wasConnected || reconnectAttempts < 6, !userDisconnected, settings.autoConnect {
            reconnectAttempts += 1
            let delay = min(30.0, 2.0 * Double(reconnectAttempts))
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.reconnectToKnown() }
        }
    }

    // MARK: Events

    private func handle(_ event: PhoneLink.Event, from l: PhoneLink) {
        switch event {
        case .pairingCode(let code, let name, _):
            pairing = PairingPrompt(code: code, phoneName: name)
            status = "Confirm the code on both devices"
            AppDelegate.shared?.showPairing()
        case .paired(let id, let name, let advKey):
            pairing = nil
            store.upsert(PairedPhone(id: id, name: name, advKey: advKey, lastHost: l.remoteAddress?.0, lastPort: l.remoteAddress?.1, pairedAt: Date()))
            presence.start(phones: store.phones)
            AppDelegate.shared?.closePairingWindow()
        case .authenticated(let id, let name, _):
            connecting = false
            reconnectAttempts = 0
            if store.phone(id: id) == nil {
                // The phone remembers this Mac but this Mac lost its record: re-add it.
                store.upsert(PairedPhone(id: id, name: name, advKey: "", lastHost: nil, lastPort: nil, pairedAt: Date()))
            }
            if let (host, port) = l.remoteAddress, host != "127.0.0.1" { store.updateAddress(id: id, host: host, port: port) }
            store.markConnected(id: id)
            phone = ConnectedPhone(deviceId: id, name: name, features: [])
            status = "Connected to \(name)"
            notifications = []
            liveUpdates = []
            startPing()
            sendClipboardMode()
            // Rejoin a share that is still running; never raise a new prompt on the phone.
            if screenWanted && !screenViaAdb { renderer.reset(); send("screen_start", ["max_size": 1600, "bitrate_kbps": 8000, "resume_only": true]) }
        case .message(let type, let body, _):
            handleMessage(type, body)
        case .packet: break
        case .closed(let reason):
            link = nil
            linkClosed(reason: reason)
        }
    }

    private func handleMessage(_ type: String, _ b: [String: Any]) {
        switch type {
        case _ where handleSetupMessage(type, b):
            break
        case "capabilities":
            phone?.features = Set(b["features"] as? [String] ?? [])
            if has("PHOTOS") && !photosLoaded { requestPhotos() }
        case "phone_status":
            var s = PhoneStatus()
            s.battery = (b["battery_percent"] as? NSNumber)?.intValue ?? -1
            s.charging = b["charging"] as? Bool ?? false
            s.network = b["network_type"] as? String ?? ""
            s.signal = (b["signal_bars"] as? NSNumber)?.intValue ?? -1
            s.doNotDisturb = b["do_not_disturb"] as? Bool ?? false
            s.dndAccess = b["dnd_access"] as? Bool ?? false
            s.ringer = b["ringer_mode"] as? String ?? "normal"
            if let m = b["media"] as? [String: Any] {
                s.media = MediaInfo(title: m["title"] as? String ?? "", artist: m["artist"] as? String ?? "", app: m["app"] as? String ?? "", playing: m["playing"] as? Bool ?? false)
            }
            s.storageTotal = (b["storage_total"] as? NSNumber)?.int64Value ?? 0
            s.storageFree = (b["storage_free"] as? NSNumber)?.int64Value ?? 0
            s.model = b["model"] as? String ?? ""
            s.android = b["android"] as? String ?? ""
            s.appsCount = (b["apps_count"] as? NSNumber)?.intValue ?? 0
            if settings.focusShortcuts, s.doNotDisturb != phoneStatus.doNotDisturb, phoneStatus.battery >= 0 {
                FocusShortcuts.set(s.doNotDisturb)
            }
            phoneStatus = s
        case "pong":
            if let sent = (b["sent_at_ms"] as? NSNumber)?.int64Value {
                lastRoundTripMs = Int(Int64(Date().timeIntervalSince1970 * 1000) - sent)
            }
        case "notification_posted":
            let n = MirroredNotification(
                id: b["key"] as? String ?? UUID().uuidString,
                packageName: b["package_name"] as? String ?? "",
                appLabel: b["app_label"] as? String ?? "",
                title: b["title"] as? String ?? "",
                text: b["text"] as? String ?? "",
                postedAt: Date(timeIntervalSince1970: ((b["posted_at_ms"] as? NSNumber)?.doubleValue ?? Date().timeIntervalSince1970 * 1000) / 1000),
                sensitiveRedacted: b["sensitive_redacted"] as? Bool ?? false,
                actions: (b["actions"] as? [[String: Any]] ?? []).map {
                    NotificationAction(index: ($0["index"] as? NSNumber)?.intValue ?? 0, label: $0["label"] as? String ?? "", acceptsText: $0["accepts_text"] as? Bool ?? false)
                },
                icon: image(fromBase64: b["icon_png"])
            )
            let isNew = !notifications.contains { $0.id == n.id }
            notifications.removeAll { $0.id == n.id }
            notifications.insert(n, at: 0)
            if notifications.count > 300 { notifications.removeLast() }
            if isNew, settings.showMacNotifications, Date().timeIntervalSince(n.postedAt) < 120 { MacNotifications.shared.post(n) }
        case "notification_removed":
            if let key = b["key"] as? String {
                notifications.removeAll { $0.id == key }
                MacNotifications.shared.remove(key: key)
            }
        case "live_update":
            let u = LiveUpdate(id: b["key"] as? String ?? "", app: b["app_label"] as? String ?? "", title: b["title"] as? String ?? "",
                               text: b["text"] as? String ?? "", progress: (b["progress_percent"] as? NSNumber)?.intValue ?? -1,
                               short: b["short_critical_text"] as? String ?? "", icon: image(fromBase64: b["icon_png"]))
            liveUpdates.removeAll { $0.id == u.id }
            liveUpdates.insert(u, at: 0)
        case "live_update_ended":
            liveUpdates.removeAll { $0.id == b["key"] as? String }
        case "clipboard_set":
            if settings.clipboardMode.toMac, let text = b["text"] as? String, !text.isEmpty {
                remember(text, fromPhone: true)
                let pb = NSPasteboard.general
                pb.clearContents()
                pb.setString(text, forType: .string)
                lastChangeCount = pb.changeCount
                flash("Copied from phone")
            }
        case "file_offer", "file_chunk", "file_accept", "file_done", "file_error":
            transfers.handle(type, b)
        case "files_list":
            phoneFilesLoading = false
            let folder = b["path"] as? String ?? ""
            phoneFolder = folder
            phoneFilesError = b["error"] as? String
            phoneFiles = (b["items"] as? [[String: Any]] ?? []).map {
                let name = $0["name"] as? String ?? ""
                return PhoneFile(name: name, path: folder.isEmpty ? name : folder + "/" + name,
                                 isDirectory: $0["dir"] as? Bool ?? false,
                                 size: ($0["size"] as? NSNumber)?.int64Value ?? 0,
                                 modified: Date(timeIntervalSince1970: (($0["modified_ms"] as? NSNumber)?.doubleValue ?? 0) / 1000))
            }
        case "photos_list":
            photosLoaded = true
            // The phone sends large lists in batches; later ones have "append".
            let batch: [PhotoItem] = (b["items"] as? [[String: Any]] ?? []).map {
                PhotoItem(id: ($0["media_id"] as? NSNumber)?.int64Value ?? 0, name: $0["name"] as? String ?? "",
                          date: Date(timeIntervalSince1970: (($0["date_ms"] as? NSNumber)?.doubleValue ?? 0) / 1000),
                          thumb: image(fromBase64: $0["thumb_jpeg"]), size: ($0["size"] as? NSNumber)?.int64Value ?? 0,
                          isVideo: $0["kind"] as? String == "video",
                          duration: ($0["duration_ms"] as? NSNumber).map { $0.doubleValue / 1000 })
            }
            photos = (b["append"] as? Bool == true) ? photos + batch : batch
        case "photos_deleted":
            let ids = { (k: String) in ((b[k] as? [Any]) ?? []).compactMap { ($0 as? NSNumber)?.int64Value } }
            let deleted = Set(ids("deleted")), failed = ids("failed"), pending = ids("pending")
            photos.removeAll { deleted.contains($0.id) }
            deleted.forEach { previews.forget("photo:\($0)") }
            deletingPhotos.subtract(deleted)
            deletingPhotos.subtract(failed)
            if !pending.isEmpty {
                flash("Confirm on the phone to delete \(pending.count == 1 ? "it" : "\(pending.count) items")")
            } else if b["cancelled"] as? Bool == true {
                flash("Not deleted: cancelled on the phone")
            } else if !failed.isEmpty {
                flash("\(failed.count) couldn't be deleted")
            } else if !deleted.isEmpty {
                flash(deleted.count == 1 ? "Deleted" : "Deleted \(deleted.count) items")
            }
        case "files_deleted":
            let deleted = Set((b["deleted"] as? [String]) ?? []), failed = (b["failed"] as? [String]) ?? []
            phoneFiles.removeAll { deleted.contains($0.path) }
            deleted.forEach { previews.forget("file:\($0)") }
            if !failed.isEmpty { flash("\(failed.count) couldn't be deleted. Check All files access on the phone.") }
            else if !deleted.isEmpty { flash(deleted.count == 1 ? "Deleted" : "Deleted \(deleted.count) items") }
            openPhoneFolder(phoneFolder)
        case "handoff_activity":
            guard let s = b["url"] as? String, let url = URL(string: s) else { return }
            let h = Handoff(url: url, title: b["title"] as? String ?? s, source: b["source_app"] as? String ?? "phone")
            lastHandoff = h
            if settings.openLinksAutomatically { NSWorkspace.shared.open(url) }
            else { MacNotifications.shared.simple(id: "handoff", title: "Continue from \(phone?.name ?? "phone")", body: h.title, url: url) }
        case "sms_conversations":
            smsPermission = b["permission"] as? Bool ?? true
            conversations = (b["conversations"] as? [[String: Any]] ?? []).map {
                Conversation(id: ($0["thread_id"] as? NSNumber)?.int64Value ?? 0, name: $0["display_name"] as? String ?? "",
                             addresses: $0["addresses"] as? [String] ?? [], snippet: $0["snippet"] as? String ?? "",
                             updated: Date(timeIntervalSince1970: (($0["updated_at_ms"] as? NSNumber)?.doubleValue ?? 0) / 1000),
                             unread: ($0["unread"] as? NSNumber)?.intValue ?? 0)
            }
        case "sms_thread":
            let thread = (b["thread_id"] as? NSNumber)?.int64Value ?? 0
            threads[thread] = (b["messages"] as? [[String: Any]] ?? []).map {
                SmsMessage(id: ($0["id"] as? NSNumber)?.int64Value ?? 0, body: $0["body"] as? String ?? "",
                           date: Date(timeIntervalSince1970: (($0["date_ms"] as? NSNumber)?.doubleValue ?? 0) / 1000),
                           outgoing: $0["outgoing"] as? Bool ?? false, failed: $0["failed"] as? Bool ?? false)
            }
        case "sms_sent":
            smsError = (b["ok"] as? Bool ?? false) ? nil : (b["error"] as? String ?? "Sending failed")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.requestConversations() }
        case "sms_changed":
            requestConversations()
            for thread in threads.keys { requestThread(thread) }
        case "call_log":
            callLog = (b["entries"] as? [[String: Any]] ?? []).map {
                CallEntry(number: $0["number"] as? String ?? "", name: $0["name"] as? String ?? "", type: $0["type"] as? String ?? "",
                          date: Date(timeIntervalSince1970: (($0["date_ms"] as? NSNumber)?.doubleValue ?? 0) / 1000),
                          duration: ($0["duration_s"] as? NSNumber)?.intValue ?? 0)
            }
        case "call_state":
            let state = b["state"] as? String ?? "idle"
            if state == "idle" {
                callState = nil
                MacNotifications.shared.clearCall()
                requestCallLog()
            } else {
                let c = CallState(state: state, number: b["number"] as? String ?? "", name: b["name"] as? String ?? "")
                if state == "ringing" && callState?.state != "ringing" { MacNotifications.shared.call(number: c.number, name: c.name) }
                if state == "active" { MacNotifications.shared.clearCall() }
                callState = c
            }
        case "hotspot_offer":
            if let ssid = b["ssid"] as? String, !ssid.isEmpty { hotspot = (ssid, b["passphrase"] as? String ?? "") }
        case "insert_result":
            if b["cancelled"] as? Bool == true { flash("Cancelled on the phone") }
        case "screen_state":
            if screenViaAdb { break }
            let active = b["active"] as? Bool ?? false
            screenActive = active
            screenDisplayOn = b["display_on"] as? Bool ?? true
            screenPausedMessage = (b["paused"] as? Bool == true) ? (b["message"] as? String ?? "Sharing paused on the phone") : nil
            if let w = (b["width"] as? NSNumber)?.doubleValue, let h = (b["height"] as? NSNumber)?.doubleValue, w > 0, h > 0 {
                screenSize = CGSize(width: w, height: h)
            }
            if active && screenWanted && screenLink == nil { openScreenChannel() }
            if active, let pkg = pendingLaunch { pendingLaunch = nil; send("app_launch", ["package_name": pkg]) }
            if !active { closeScreen(keepWanted: true) }
        case "apps_list":
            apps = (b["apps"] as? [[String: Any]] ?? []).map(PhoneApp.init(json:)).filter { !$0.package.isEmpty }
            appUsageAccess = b["usage_access"] as? Bool ?? false
            appsLoading = false
        case "apps_icons":
            for (pkg, data) in b["icons"] as? [String: Any] ?? [:] {
                if let img = image(fromBase64: data) { appIcons[pkg] = img }
            }
        case "app_uninstall_result":
            let pkg = b["package_name"] as? String ?? ""
            uninstalling.remove(pkg)
            if b["ok"] as? Bool == true {
                let name = apps.first { $0.package == pkg }?.label ?? pkg
                apps.removeAll { $0.package == pkg }
                flash("Uninstalled \(name)")
            } else {
                flash("Not uninstalled: \(apps.first { $0.package == pkg }?.label ?? pkg)")
            }
        case "unlock_key", "unlock_response":
            unlock.handle(type, b)
        case "error":
            if let m = b["message"] as? String { flash(m) }
        default: break
        }
    }

    func flash(_ message: String) {
        toast = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in if self?.toast == message { self?.toast = nil } }
    }

    // MARK: Sending

    func send(_ type: String, _ body: [String: Any] = [:]) { link?.send(type, body) }
    var activeLink: PhoneLink? { link }

    private func startPing() {
        pingTimer?.invalidate()
        pingTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.send("ping", ["sent_at_ms": Int64(Date().timeIntervalSince1970 * 1000)]) }
        }
        send("ping", ["sent_at_ms": Int64(Date().timeIntervalSince1970 * 1000)])
    }

    // Notifications
    func dismiss(_ n: MirroredNotification) { send("notification_action", ["key": n.id, "dismiss": true]); notifications.removeAll { $0.id == n.id } }
    func reply(_ n: MirroredNotification, text: String) {
        guard let action = n.actions.first(where: { $0.acceptsText }) else { return }
        send("notification_action", ["key": n.id, "action_index": action.index, "reply_text": text])
    }
    func perform(_ n: MirroredNotification, action: NotificationAction) { send("notification_action", ["key": n.id, "action_index": action.index]) }

    // Status
    func media(_ action: String) { send("media_control", ["action": action]) }
    func ringPhone() { send("find_phone", ["ring": true]); flash("Ringing your phone") }
    func setPhoneDND(_ on: Bool) { send("set_dnd", ["on": on]) }
    func wakePhone() { send("input_event", ["system_button": 6]) }
    func openControlSetupOnPhone() { send("open_control_setup"); flash("Check your phone") }

    // Messages
    func requestConversations() { send("sms_conversations_request") }
    func requestThread(_ id: Int64) { send("sms_thread_request", ["thread_id": id]) }
    func sendSMS(to addresses: [String], body: String) {
        send("sms_send", ["addresses": addresses, "body": body, "client_ref": UUID().uuidString])
    }

    // Calls
    func requestCallLog() { send("call_log_request") }
    func dial(_ number: String) { send("call_dial", ["number": number]) }
    func answerCall() { send("call_answer") }
    func endCall() { send("call_end") }

    // Photos and files
    func requestPhotos() { send("photos_list_request", ["limit": 300]) }
    func openPhoneFolder(_ path: String) {
        phoneFilesLoading = true
        send("files_list_request", ["path": path])
    }
    func fetchPhoneFile(_ f: PhoneFile) { send("phone_file_fetch", ["path": f.path]); flash("Downloading \(f.name)") }
    func openFilesSetupOnPhone() { send("open_files_setup"); flash("Check your phone") }
    func fetchPhoto(_ p: PhotoItem) { send("photo_fetch", ["media_id": p.id]); flash("Downloading \(p.name)") }
    func sendFiles(_ urls: [URL], to dest: PhoneDestination = .downloads) { transfers.send(urls, to: dest) }

    /// Accepts Finder files dropped on a phone view and sends them to [dest].
    func dropToPhone(_ providers: [NSItemProvider], to dest: PhoneDestination) -> Bool {
        let files = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !files.isEmpty, phone != nil else { return false }
        for provider in files {
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url { Task { @MainActor in self.sendFiles([url], to: dest) } }
            }
        }
        return true
    }

    private var refreshAfterSend: DispatchWorkItem?
    /// A file reached the phone: refresh the view it was dropped on.
    func sentToPhone(_ dest: PhoneDestination) {
        refreshAfterSend?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                switch dest {
                case .photos: self.requestPhotos()
                case .folder(let path): if self.phoneFolder == path { self.openPhoneFolder(path) }
                case .downloads: if self.phoneFolder == "Download/McAnLink" { self.openPhoneFolder(self.phoneFolder) }
                }
            }
        }
        refreshAfterSend = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }

    /// Downloads a phone file to a temp location for a drag to Finder.
    func pullPhoneFile(_ path: String, purpose: String = "drag", progress: (@MainActor (Double) -> Void)? = nil) async -> URL? {
        await transfers.pull(fallbackKey: path, progress: progress) { rid in
            send("phone_file_fetch", ["path": path, "purpose": purpose, "request_id": rid])
        }
    }

    func pullPhoto(_ id: Int64, timeout: TimeInterval = 600, purpose: String = "drag", progress: (@MainActor (Double) -> Void)? = nil) async -> URL? {
        await transfers.pull(fallbackKey: String(id), timeout: timeout, progress: progress) { rid in
            send("photo_fetch", ["media_id": id, "purpose": purpose, "request_id": rid])
        }
    }

    // MARK: Preview and delete

    func previewItem(_ p: PhotoItem) -> PreviewItem {
        PreviewItem(key: "photo:\(p.id)", name: p.name, size: p.size, date: p.date,
                    kind: p.isVideo ? .video : .image, thumb: p.thumb, duration: p.duration)
    }

    func previewItem(_ f: PhoneFile) -> PreviewItem {
        PreviewItem(key: "file:\(f.path)", name: f.name, size: f.size, date: f.modified, kind: PreviewItem.kind(forName: f.name))
    }

    func loadPreview(_ p: PhotoItem) {
        previews.load("photo:\(p.id)", name: p.name) { [weak self] progress in
            await self?.pullPhoto(p.id, timeout: 1800, purpose: "preview", progress: progress)
        }
    }

    func loadPreview(_ f: PhoneFile) {
        previews.load("file:\(f.path)", name: f.name) { [weak self] progress in
            await self?.pullPhoneFile(f.path, purpose: "preview", progress: progress)
        }
    }

    /// Saves to Downloads › McAnLink: from the preview copy when there is one, else from the phone.
    func download(_ item: PreviewItem, orFetch fetch: () -> Void) {
        if case .ready(let url) = previews.state(item.key), let saved = transfers.saveCopy(of: url, name: item.name) {
            flash("Saved to Downloads › McAnLink")
            NSWorkspace.shared.activateFileViewerSelecting([saved])
        } else {
            fetch()
        }
    }

    var canDelete: Bool { has("DELETE") }

    func deletePhotos(_ ids: [Int64]) {
        guard !ids.isEmpty else { return }
        deletingPhotos.formUnion(ids)
        send("photos_delete", ["media_ids": ids.map { NSNumber(value: $0) }])
    }

    func deletePhoneFiles(_ paths: [String]) {
        guard !paths.isEmpty else { return }
        send("files_delete", ["paths": paths])
    }

    func copyCode(_ code: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(code, forType: .string)
        flash("Copied \(code)")
    }

    func setUpAutoClipboard() {
        flash("Setting up the phone over adb…")
        Task {
            let message = await power.enableAutoClipboard()
            flash(message)
        }
    }

    // Continuity
    func sendCurrentTabToPhone() {
        guard let tab = BrowserTab.current() else { flash("Open a page in Safari or Chrome first"); return }
        send("handoff_activity", ["url": tab.url, "title": tab.title, "source_app": tab.app, "created_at_ms": Int64(Date().timeIntervalSince1970 * 1000)])
        flash("Sent \"\(tab.title)\" to your phone")
    }

    func insertFromPhone(_ kind: String) {
        send("insert_request", ["request_id": UUID().uuidString, "kind": kind])
        flash(kind == "document" ? "Scan the document on your phone" : kind == "sketch" ? "Draw on your phone" : "Take the photo on your phone")
    }

    func joinHotspot() {
        guard let h = hotspot else { return }
        send("hotspot_enable_request")
        flash("Turn on the hotspot on your phone; joining \(h.ssid)…")
        Task.detached {
            var error: String?
            for attempt in 0..<4 {
                if attempt > 0 { try? await Task.sleep(nanoseconds: 6_000_000_000) }
                error = Hotspot.join(ssid: h.ssid, password: h.password)
                if error == nil { break }
            }
            await MainActor.run { [error] in self.flash(error == nil ? "Joined \(h.ssid)" : "Couldn't join: \(error!)") }
        }
    }

    func requestApps() { appsLoading = true; send("apps_list_request") }

    /// A package to open on the phone once screen sharing starts.
    private var pendingLaunch: String?

    /// Opens an app on the phone and shows the phone's screen in this window.
    /// If sharing is off, the phone asks once; the app opens after that.
    func showAppHere(_ app: PhoneApp) {
        if let s = adbStream, s.isVirtualDisplay {
            s.startApp(app.package)
        } else if screenViaAdb {
            stopAdbScreen()
            screenWanted = true
            _ = startAdbScreen(app: app.package)
        } else if startAdbScreen(app: app.package) {
            return
        } else if !(screenActive && screenWanted) && canTryWireless {
            connectWirelessDebugging(quiet: true) { [weak self] ok in
                guard let self else { return }
                if ok && self.startAdbScreen(app: app.package) { return }
                self.pendingLaunch = app.package
                self.startPhoneShare()
            }
        } else if screenActive && screenWanted {
            send("app_launch", ["package_name": app.package])
        } else {
            pendingLaunch = app.package
            startScreen()
        }
    }

    /// Opens an app in its own Mac window through scrcpy (needs Power mode).
    func openAppWindow(_ app: PhoneApp, phoneSized: Bool) {
        power.refresh()
        guard power.scrcpyPath != nil, !power.devices.isEmpty else {
            flash("Separate windows need Power mode: connect the phone over USB or wireless debugging")
            return
        }
        power.openApp(app.package, label: app.label, fullSize: !phoneSized)
    }

    /// Uninstalls over adb in one go when exactly one phone is on USB or
    /// wireless debugging (no phone prompts); otherwise the phone confirms each.
    func uninstallApps(_ packages: [String]) {
        let targets = packages.filter { p in apps.first { $0.package == p }?.canUninstall ?? false }
        guard !targets.isEmpty else { return }
        uninstalling.formUnion(targets)
        power.refresh()
        if let adb = power.adbPath, power.devices.count == 1 {
            let serial = power.devices[0]
            Task.detached { [weak self] in
                for pkg in targets {
                    let ok = runTool(adb, ["-s", serial, "shell", "pm", "uninstall", pkg]).output.contains("Success")
                    await MainActor.run { self?.handleMessage("app_uninstall_result", ["package_name": pkg, "ok": ok]) }
                }
            }
        } else {
            send("app_uninstall", ["packages": targets])
            flash(targets.count == 1 ? "Confirm the uninstall on the phone" : "Confirm each uninstall on the phone (\(targets.count) apps)")
        }
    }

    func openUsageSetup() {
        power.refresh()
        if let adb = power.adbPath, !power.devices.isEmpty {
            let serials = power.devices
            Task.detached { [weak self] in
                for s in serials {
                    _ = runTool(adb, ["-s", s, "shell", "appops", "set", PowerMode.directPackage, "GET_USAGE_STATS", "allow"])
                }
                await MainActor.run { self?.requestApps() }
            }
        } else {
            send("open_usage_setup")
            flash("On the phone, turn on Usage access for McAnLink")
        }
    }

    // Screen
    func startScreen() {
        screenWanted = true
        renderer.reset()
        if startAdbScreen(app: nil) { return }
        if canTryWireless {
            connectWirelessDebugging(quiet: true) { [weak self] ok in
                guard let self else { return }
                if ok && self.startAdbScreen(app: nil) { return }
                self.startPhoneShare()
            }
            return
        }
        startPhoneShare()
    }

    /// Wireless debugging was set up (or is on): worth trying before the share prompt.
    var canTryWireless: Bool {
        settings.screenOverAdb && power.adbPath != nil && (adbWifi.on || UserDefaults.standard.string(forKey: "adbSerial") != nil)
    }

    /// Android's own screen sharing: the phone asks each time.
    private func startPhoneShare() {
        screenWanted = true
        renderer.reset()
        send("screen_start", ["max_size": 1600, "bitrate_kbps": 8000])
        if screenActive { openScreenChannel() }
    }

    func stopScreen() {
        screenWanted = false
        pendingLaunch = nil
        if screenViaAdb { stopAdbScreen(); screenActive = false; return }
        send("screen_stop")
        closeScreen()
    }

    /// Shows the screen through scrcpy's server when a phone is on USB or
    /// wireless debugging. `app`: open it alone on a phone-shaped display;
    /// nil mirrors the phone's own screen. False when adb or scrcpy is missing.
    func startAdbScreen(app: String?, camera: Bool = false) -> Bool {
        guard settings.screenOverAdb else { return false }
        power.refresh()
        guard let adb = power.adbPath, let scrcpy = power.scrcpyPath, let serial = power.devices.first else { return false }
        if scrcpyServer == nil { scrcpyServer = PowerMode.scrcpyServer(scrcpy: scrcpy) }
        guard let server = scrcpyServer else { return false }
        adbStream?.stop()
        renderer.reset()
        let display = app == nil || camera ? nil : PowerMode.phoneDisplay
        let s = ScrcpyStream(.init(adb: adb, serial: serial, server: server.path, version: server.version,
                                   display: display, startApp: app, camera: camera))
        let renderer = self.renderer
        s.onFrame = { renderer.feed($0) }
        s.onSize = { [weak self] size in
            Task { @MainActor in
                guard let self, self.adbStream === s else { return }
                self.screenSize = size
                self.screenActive = true
                self.screenDisplayOn = true
            }
        }
        s.onEnd = { [weak self] reason in
            Task { @MainActor in
                guard let self, self.adbStream === s else { return }
                self.adbStream = nil
                self.screenViaAdb = false
                self.cameraOpen = false
                self.screenActive = false
                self.screenWanted = false
                self.flash(reason)
            }
        }
        if let display { screenSize = CGSize(width: display.width, height: display.height) }
        adbStream = s
        cameraOpen = camera
        screenViaAdb = true
        screenWanted = true
        screenActive = false
        screenPausedMessage = nil
        s.start()
        return true
    }

    private func stopAdbScreen() {
        adbStream?.stop()
        adbStream = nil
        cameraOpen = false
        screenViaAdb = false
    }

    private func openScreenChannel() {
        guard let main = link, let phone else { return }
        screenLink?.stop()
        let s = PhoneLink(endpoint: main.endpoint, identity: identity, expectedPhoneId: phone.deviceId, channel: "screen")
        s.onEvent = { [weak self] event in
            switch event {
            case .packet(let kind, let payload):
                if kind == 1 || kind == 2 { self?.renderer.feed(payload) }
                if kind == 3, let o = try? JSONSerialization.jsonObject(with: payload) as? [String: Any],
                   let w = (o["width"] as? NSNumber)?.doubleValue, let h = (o["height"] as? NSNumber)?.doubleValue, w > 0 {
                    Task { @MainActor in self?.screenSize = CGSize(width: w, height: h) }
                }
            case .closed:
                Task { @MainActor in
                    guard let self, self.screenLink === s else { return }
                    self.screenLink = nil
                    // Dropped while still sharing (Wi-Fi napping with the screen off): reopen.
                    if self.screenWanted && self.screenActive && self.phone != nil {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                            guard let self, self.screenWanted, self.screenActive, self.screenLink == nil else { return }
                            self.renderer.reset()
                            self.openScreenChannel()
                        }
                    }
                }
            default: break
            }
        }
        screenLink = s
        s.start()
    }

    private func closeScreen(keepWanted: Bool = false) {
        screenLink?.stop()
        screenLink = nil
        if !keepWanted { screenWanted = false }
        screenActive = keepWanted ? screenActive : false
    }

    func sendInput(_ input: ScreenInput) {
        if let s = adbStream { s.send(input); return }
        switch input {
        case .touch(let action, let x, let y): send("input_event", ["touch": ["pointer_id": 0, "action": action, "x": x, "y": y]])
        case .scroll(let x, let y, let h, let v): send("input_event", ["scroll": ["x": x, "y": y, "h": h, "v": v]])
        case .text(let t): send("input_event", ["text": ["text": t]])
        case .key(let code): send("input_event", ["key": ["action": 0, "keycode": code]])
        case .button(let b): send("input_event", ["system_button": b])
        }
    }

    // MARK: Clipboard (Mac -> phone)

    private func startClipboardWatch() {
        clipboardTimer = Timer.scheduledTimer(withTimeInterval: 0.8, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkClipboard() }
        }
    }

    private func checkClipboard() {
        let pb = NSPasteboard.general
        guard pb.changeCount != lastChangeCount else { return }
        lastChangeCount = pb.changeCount
        guard settings.clipboardMode.toPhone, has("CLIPBOARD_TO_PHONE"),
              let text = pb.string(forType: .string), !text.isEmpty, text.count < 200_000 else { return }
        send("clipboard_set", ["text": text])
        remember(text, fromPhone: false)
    }

    func setClipboardMode(_ mode: ClipboardMode) {
        settings.clipboardMode = mode
        objectWillChange.send()
        sendClipboardMode()
    }

    /// Tells the phone which way to share, so it stops sending (or ignores) the other way.
    private func sendClipboardMode() {
        let m = settings.clipboardMode
        send("clipboard_mode", ["to_phone": m.toPhone, "to_mac": m.toMac])
    }

    private func remember(_ text: String, fromPhone: Bool) {
        if recentClips.first?.text == text { return }
        recentClips.insert(Clip(text: text, fromPhone: fromPhone), at: 0)
        if recentClips.count > 20 { recentClips.removeLast(recentClips.count - 20) }
    }

    /// Puts a recent clip back on this Mac's clipboard (not sent on to the phone).
    func copyToMac(_ clip: Clip) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(clip.text, forType: .string)
        lastChangeCount = pb.changeCount
        flash("Copied")
    }

    func sendToPhone(_ clip: Clip) {
        send("clipboard_set", ["text": clip.text])
        flash("Sent to the phone's clipboard")
    }

    func pasteMacClipboardToPhone() {
        guard let text = NSPasteboard.general.string(forType: .string) else { flash("The Mac clipboard has no text"); return }
        send("clipboard_set", ["text": text])
        remember(text, fromPhone: false)
        flash("Sent the clipboard to your phone")
    }

    // MARK: Notifications wiring

    private func setUpNotifications() {
        let n = MacNotifications.shared
        n.setUp()
        n.onReply = { [weak self] key, index, text in
            Task { @MainActor in self?.send("notification_action", ["key": key, "action_index": index, "reply_text": text]) }
        }
        n.onDismiss = { [weak self] key in Task { @MainActor in self?.send("notification_action", ["key": key, "dismiss": true]) } }
        n.onOpenURL = { url in NSWorkspace.shared.open(url) }
        n.onCall = { [weak self] answer in Task { @MainActor in answer ? self?.answerCall() : self?.endCall() } }
        n.onOpenApp = { Task { @MainActor in AppDelegate.shared?.showMainWindow() } }
        n.onCopyCode = { [weak self] code in Task { @MainActor in self?.copyCode(code) } }
        n.onUpdate = { [weak self] now in
            Task { @MainActor in
                guard let updater = self?.updater, let r = updater.available else { return }
                if now { await updater.install() } else { updater.prompt(r) }
            }
        }
        n.onProblem = { [weak self] problem in Task { @MainActor in self?.macNotificationProblem = problem } }
        // The person may change the setting in System Settings and come back.
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            MacNotifications.shared.checkSettings()
        }
    }

    // MARK: Presence

    @Published var phoneNear = false

    private func presenceChanged(phoneId: String?, near: Bool, rssi: Int) {
        phoneNear = near
        if near, phone == nil, settings.autoConnect, !userDisconnected { reconnectToKnown() }
        if !near, settings.lockWhenAway {
            ScreenLock.lockNow()
        }
    }
}
