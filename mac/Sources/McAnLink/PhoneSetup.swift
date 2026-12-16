import AppKit
import Foundation

struct PhoneContact: Identifiable, Hashable {
    let id: Int64
    let name: String
    let starred: Bool
    let numbers: [(number: String, label: String)]
    let emails: [String]

    init(json o: [String: Any]) {
        id = (o["id"] as? NSNumber)?.int64Value ?? 0
        name = o["name"] as? String ?? ""
        starred = o["starred"] as? Bool ?? false
        numbers = (o["numbers"] as? [[String: Any]] ?? []).map { ($0["number"] as? String ?? "", $0["label"] as? String ?? "") }
        emails = o["emails"] as? [String] ?? []
    }
    var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        return parts.compactMap { $0.first.map(String.init) }.joined().uppercased()
    }
    static func == (a: Self, b: Self) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

/// One phone permission as the Mac shows it: allow it on the phone, or skip it.
struct PhonePermission: Identifiable, Hashable {
    let kind: String
    let title: String
    let purpose: String
    let granted: Bool
    var id: String { kind }
}

struct AdbWifiState: Equatable { var manageable = false; var on = false; var keepOn = true }

/// A step of the one-time "View and control your phone" setup (wireless debugging).
struct SetupStep: Identifiable, Equatable {
    enum State { case waiting, running, done, failed }
    let id: Int
    let title: String
    var state: State = .waiting
    var detail: String?
}

extension AppModel {
    // MARK: Messages

    func handleSetupMessage(_ type: String, _ b: [String: Any]) -> Bool {
        switch type {
        case "contacts":
            contactsPermission = b["permission"] as? Bool ?? false
            contacts = (b["contacts"] as? [[String: Any]] ?? []).map(PhoneContact.init(json:)).filter { !$0.name.isEmpty }
            contactsLoading = false
        case "contact_photos":
            for (id, data) in b["photos"] as? [String: Any] ?? [:] {
                if let s = data as? String, let d = Data(base64Encoded: s), let img = NSImage(data: d), let key = Int64(id) { contactPhotos[key] = img }
            }
        case "permissions":
            phonePermissions = (b["items"] as? [[String: Any]] ?? []).map {
                PhonePermission(kind: $0["kind"] as? String ?? "", title: $0["title"] as? String ?? "",
                                purpose: $0["purpose"] as? String ?? "", granted: $0["granted"] as? Bool ?? false)
            }
            if phonePermissions.first(where: { $0.kind == "CONTACTS" })?.granted == true, contactsPermission == false { requestContacts() }
        case "adb_wifi_state":
            let wasOn = adbWifi.on
            adbWifi = AdbWifiState(manageable: b["manageable"] as? Bool ?? false, on: b["on"] as? Bool ?? false, keepOn: b["keep_on"] as? Bool ?? true)
            // Only when it has just come on, and without asking the phone again:
            // the phone answers every adb_wifi_request with this message, so
            // asking here looped forever while the Mac couldn't connect.
            if adbWifi.on && !wasOn { connectWirelessDebugging(quiet: true, askPhone: false) }
        default:
            return false
        }
        return true
    }

    func requestContacts() { contactsLoading = true; send("contacts_request") }

    // MARK: Optional permissions

    var skippedPermissions: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: "skippedPermissions") ?? []) }
        set { UserDefaults.standard.set(Array(newValue), forKey: "skippedPermissions"); objectWillChange.send() }
    }

    func allowPermission(_ kind: String) {
        skippedPermissions.remove(kind)
        send("permission_prompt", ["kind": kind])
        flash("Choose Allow on your phone")
    }

    func skipPermission(_ kind: String) { skippedPermissions.insert(kind) }

    /// Permissions still to decide: not granted and not skipped.
    var pendingPermissions: [PhonePermission] {
        let skipped = skippedPermissions
        return phonePermissions.filter { !$0.granted && !skipped.contains($0.kind) }
    }

    // MARK: Wireless debugging

    /// True when the phone can be reached over adb (USB or wireless debugging).
    var adbReady: Bool { power.adbPath != nil && !power.devices.isEmpty }
    var adbOverWifi: Bool { power.devices.contains { !PowerMode.isUSB($0) } }

    /// One click, phone on USB: let the phone keep wireless debugging on, stop
    /// Android forgetting this Mac after 7 days, switch it on and connect.
    func setUpWirelessDebugging() {
        power.refresh()
        guard let adb = power.adbPath else {
            flash("Install Android platform tools first: brew install --cask android-platform-tools"); return
        }
        // USB, or wireless debugging when that's already connected: both carry these steps.
        guard let usb = power.devices.first(where: PowerMode.isUSB) ?? power.devices.first else {
            beginWirelessSetup(); return
        }
        wirelessSteps = [
            SetupStep(id: 0, title: "Let McAnLink on the phone switch wireless debugging on"),
            SetupStep(id: 1, title: "Keep this Mac allowed (no 7-day timeout)"),
            SetupStep(id: 2, title: "Turn on wireless debugging"),
            SetupStep(id: 3, title: "Connect over Wi-Fi"),
        ]
        let pkg = PowerMode.directPackage
        Task.detached { [weak self] in
            func step(_ i: Int, _ state: SetupStep.State, _ detail: String? = nil) async {
                await self?.setStep(i, state, detail)
            }
            await step(0, .running)
            let grant = runTool(adb, ["-s", usb, "shell", "pm", "grant", pkg, "android.permission.WRITE_SECURE_SETTINGS"])
            await step(0, grant.status == 0 ? .done : .failed, grant.status == 0 ? nil : grant.output.trimmingCharacters(in: .whitespacesAndNewlines))
            await step(1, .running)
            let timeout = runTool(adb, ["-s", usb, "shell", "settings", "put", "global", "adb_allowed_connection_time", "0"])
            await step(1, timeout.status == 0 ? .done : .failed)
            await step(2, .running)
            let on = runTool(adb, ["-s", usb, "shell", "settings", "put", "global", "adb_wifi_enabled", "1"])
            let serial = runTool(adb, ["-s", usb, "shell", "getprop", "ro.serialno"]).output.trimmingCharacters(in: .whitespacesAndNewlines)
            await step(2, on.status == 0 ? .done : .failed)
            if !serial.isEmpty { UserDefaults.standard.set(serial, forKey: "adbSerial") }
            await self?.send("adb_wifi_keep", ["on": true])
            await step(3, .running)
            var attempt = WirelessAttempt(address: nil, problem: nil)
            for _ in 0..<20 {
                attempt = await offThePool { PowerMode.tryWireless(adb: adb, serial: serial) }
                if attempt.address != nil { break }
                try? await Task.sleep(nanoseconds: 700_000_000)
            }
            let address = attempt.address
            await step(3, address != nil ? .done : .failed, address ?? attempt.problem ?? "The phone didn't appear on Wi-Fi. Is it on the same network as this Mac?")
            await self?.wirelessSetupFinished(ok: address != nil)
        }
    }

    /// "Set up now": runs straight away with a phone on adb; otherwise shows how
    /// to connect one and starts by itself when it appears (for up to 5 minutes).
    func beginWirelessSetup() {
        power.refresh()
        if !power.devices.isEmpty { setUpWirelessDebugging(); return }
        guard !wirelessSetupWaiting else { return }
        wirelessSetupWaiting = true
        Task { [weak self] in
            for _ in 0..<150 {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard let self, self.wirelessSetupWaiting else { return }
                self.power.refreshInBackground()
                if !self.power.devices.isEmpty {
                    self.wirelessSetupWaiting = false
                    self.setUpWirelessDebugging()
                    return
                }
            }
            self?.wirelessSetupWaiting = false
        }
    }

    func cancelWirelessSetupWait() { wirelessSetupWaiting = false }

    private func setStep(_ i: Int, _ state: SetupStep.State, _ detail: String?) {
        guard wirelessSteps.indices.contains(i) else { return }
        wirelessSteps[i].state = state
        wirelessSteps[i].detail = detail
    }

    private func wirelessSetupFinished(ok: Bool) {
        power.refresh()
        if ok { flash("Done. Unplug the cable: the phone screen and apps open over Wi-Fi now") }
    }

    /// Joins the phone's wireless debugging when it's on and not yet connected.
    /// One attempt runs at a time; later callers wait for its result.
    /// `askPhone`: ask the phone to switch it on first (it does when Android turned it off).
    func connectWirelessDebugging(quiet: Bool, askPhone: Bool = true, then: (@MainActor (Bool) -> Void)? = nil) {
        guard let adb = power.adbPath ?? findTool("adb") else { then?(false); return }
        let serial = UserDefaults.standard.string(forKey: "adbSerial")
        if adbOverWifi || (serial == nil && !power.devices.isEmpty) { then?(true); return }
        if wirelessWaiters != nil {
            if let then { wirelessWaiters?.append(then) }
            return
        }
        wirelessWaiters = then.map { [$0] } ?? []
        if askPhone { send("adb_wifi_request") }
        Task.detached { [weak self] in
            // adb blocks while it waits, so it runs on a GCD thread, not Swift's small task pool.
            let address = await offThePool {
                for attempt in 0..<4 {
                    if attempt > 0 { Thread.sleep(forTimeInterval: 0.8) }
                    if let a = PowerMode.connectWireless(adb: adb, serial: serial) { return Optional(a) }
                }
                return nil
            }
            await self?.wirelessConnectFinished(ok: address != nil, quiet: quiet)
        }
    }

    private func wirelessConnectFinished(ok: Bool, quiet: Bool) {
        let waiters = wirelessWaiters ?? []
        wirelessWaiters = nil
        power.refreshInBackground()
        if !ok && !quiet { flash("Couldn't reach the phone's wireless debugging") }
        waiters.forEach { $0(ok) }
    }

    // MARK: Camera

    /// The phone's back camera in the side panel (over adb, no prompt).
    func openCamera() {
        guard startAdbScreen(app: nil, camera: true) else {
            flash("The camera needs the phone on USB or wireless debugging"); return
        }
    }

    /// Saves the camera picture to ~/Downloads/McAnLink and copies it.
    func capturePhoto() {
        guard let image = renderer.snapshot() else { flash("No picture yet"); return }
        let rep = NSBitmapImageRep(cgImage: image)
        guard let data = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.92]) else { return }
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads/McAnLink", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let url = dir.appendingPathComponent("Photo \(f.string(from: Date())).jpg")
        try? data.write(to: url)
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([NSImage(cgImage: image, size: .zero)])
        flash("Photo copied and saved to Downloads/McAnLink")
    }

    // MARK: Link switched off on the phone

    /// The phone apps the Mac may find, direct build first.
    nonisolated static let phonePackages = [PowerMode.directPackage, "dev.mcanlink.app"]

    /// While no phone is linked: is a phone on adb whose McAnLink link is off?
    func checkPhoneLink() {
        guard phone == nil, let adb = power.adbPath else { phoneLinkOff = nil; return }
        Task.detached { [weak self] in
            let (devices, _) = PowerMode.scan(adb: adb, known: [:])
            var off: String?
            for serial in devices {
                guard let pkg = Self.installedPackage(adb: adb, serial: serial) else { continue }
                let svc = runTool(adb, ["-s", serial, "shell", "dumpsys", "activity", "services", "\(pkg)/dev.mcanlink.app.service.CompanionService"], timeout: 5)
                if !svc.output.contains("ServiceRecord") { off = serial; break }
            }
            await self?.setPhoneLinkOff(off)
        }
    }

    private func setPhoneLinkOff(_ serial: String?) { phoneLinkOff = phone == nil ? serial : nil }

    nonisolated static func installedPackage(adb: String, serial: String) -> String? {
        phonePackages.first { runTool(adb, ["-s", serial, "shell", "pm", "path", $0], timeout: 5).output.contains("package:") }
    }

    /// Turns the phone's link back on over adb, then connects.
    func turnOnPhoneLink() {
        guard let serial = phoneLinkOff, let adb = power.adbPath else { return }
        turningLinkOn = true
        Task.detached { [weak self] in
            var ok = false
            if let pkg = Self.installedPackage(adb: adb, serial: serial) {
                let r = runTool(adb, ["-s", serial, "shell", "am", "broadcast", "-f", "0x10000000",
                                      "-n", "\(pkg)/dev.mcanlink.app.service.StartLinkReceiver"], timeout: 8)
                ok = r.status == 0 && !r.output.contains("Error")
            }
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            await self?.phoneLinkTurnedOn(ok, usb: PowerMode.isUSB(serial))
        }
    }

    private func phoneLinkTurnedOn(_ ok: Bool, usb: Bool) {
        turningLinkOn = false
        guard ok else { flash("Couldn't turn the link on. Open McAnLink on the phone and tap Start link."); return }
        phoneLinkOff = nil
        flash("Link turned on. Connecting…")
        // Over USB connect through the cable; on Wi-Fi, Bonjour finds the phone again.
        if usb { connectOverUSB() } else { checkPhoneLink() }
    }
}
