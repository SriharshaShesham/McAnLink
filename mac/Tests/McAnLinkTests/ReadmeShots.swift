import AppKit
import SwiftUI
import Testing
@testable import McAnLink

/// Screenshots for the README, with made-up sample data (no real phone).
/// MCANLINK_SHOTS=<folder> Scripts/test.sh --filter ReadmeShots
@Suite(.enabled(if: ProcessInfo.processInfo.environment["MCANLINK_SHOTS"] != nil))
@MainActor
struct ReadmeShots {
    private var folder: URL { URL(fileURLWithPath: ProcessInfo.processInfo.environment["MCANLINK_SHOTS"]!) }

    private func thumb(_ a: UInt32, _ b: UInt32) -> NSImage {
        NSImage(size: NSSize(width: 160, height: 160), flipped: false) { r in
            NSGradient(starting: NSColor(hex: a), ending: NSColor(hex: b))?.draw(in: r, angle: 60)
            NSColor(white: 1, alpha: 0.18).setFill()
            NSBezierPath(ovalIn: NSRect(x: 70, y: 20, width: 120, height: 120)).fill()
            return true
        }
    }

    private func model() -> AppModel {
        let m = AppModel()
        let now = Date()
        m.phone = ConnectedPhone(deviceId: "Hd7sKq2NvB9mTx4RsampleId", name: "Pixel 9 Pro",
                                 features: ["NOTIFICATIONS", "SMS", "CALLS", "HANDOFF", "FOCUS_SYNC", "INSERT_FROM_PHONE", "SCREEN", "INPUT",
                                            "PHOTOS", "FILES", "BROWSE_FILES", "CONTACTS", "PERMISSIONS", "APPS", "APP_USAGE", "CLIPBOARD_AUTO", "LIVE_UPDATES"])
        m.status = "Connected to Pixel 9 Pro"
        m.lastRoundTripMs = 38
        m.phoneStatus = PhoneStatus(battery: 78, charging: true, network: "Wi-Fi", signal: 4, doNotDisturb: false, dndAccess: true, ringer: "normal",
                                    media: MediaInfo(title: "Monsoon Mixtape", artist: "Prateek Kuhad", app: "Spotify", playing: true),
                                    storageTotal: 256_000_000_000, storageFree: 74_000_000_000, model: "Google Pixel 9 Pro", android: "16", appsCount: 142)
        m.liveUpdates = [LiveUpdate(id: "1", app: "Uber", title: "Driver is 3 min away", text: "White hatchback · KA 05 MX 2214", progress: 68, short: "3 min", icon: nil)]
        m.notifications = [
            MirroredNotification(id: "a", packageName: "com.whatsapp", appLabel: "WhatsApp", title: "Priya Nair", text: "See you at 7? I'll bring the charger.",
                                 postedAt: now, sensitiveRedacted: false, actions: [NotificationAction(index: 0, label: "Reply", acceptsText: true)], icon: nil),
            MirroredNotification(id: "b", packageName: "com.google.android.calendar", appLabel: "Calendar", title: "Dentist", text: "Today at 4:30 PM · Indiranagar",
                                 postedAt: now.addingTimeInterval(-600), sensitiveRedacted: false, actions: [NotificationAction(index: 0, label: "Snooze", acceptsText: false)], icon: nil),
            MirroredNotification(id: "c", packageName: "com.google.android.gm", appLabel: "Gmail", title: "Weekend trip", text: "Tickets attached. Train leaves Saturday 6:10 AM.",
                                 postedAt: now.addingTimeInterval(-1800), sensitiveRedacted: false, actions: [NotificationAction(index: 0, label: "Archive", acceptsText: false)], icon: nil),
            MirroredNotification(id: "d", packageName: "bank", appLabel: "Bank", title: "Your code is 482913", text: "Valid for 10 minutes.",
                                 postedAt: now.addingTimeInterval(-2400), sensitiveRedacted: false, actions: [], icon: nil),
        ]
        m.conversations = [
            Conversation(id: 1, name: "Priya Nair", addresses: ["+1 555 0101"], snippet: "See you at 7? I'll bring the charger.", updated: now, unread: 1),
            Conversation(id: 2, name: "Aarav Mehta", addresses: ["+1 555 0100"], snippet: "Sent the photos from Sunday", updated: now.addingTimeInterval(-5400), unread: 0),
            Conversation(id: 3, name: "Bianca Lopez", addresses: ["+1 555 0142"], snippet: "Running 10 minutes late", updated: now.addingTimeInterval(-86400), unread: 0),
        ]
        m.threads[1] = [
            SmsMessage(id: 1, body: "Are we still on for dinner?", date: now.addingTimeInterval(-900), outgoing: true, failed: false),
            SmsMessage(id: 2, body: "Yes! Table for four at 7.", date: now.addingTimeInterval(-600), outgoing: false, failed: false),
            SmsMessage(id: 3, body: "Perfect, I'll pick up Aarav on the way.", date: now.addingTimeInterval(-300), outgoing: true, failed: false),
            SmsMessage(id: 4, body: "See you at 7? I'll bring the charger.", date: now, outgoing: false, failed: false),
        ]
        m.callLog = [
            CallEntry(number: "+1 555 0101", name: "Priya Nair", type: "incoming", date: now.addingTimeInterval(-3600), duration: 312),
            CallEntry(number: "+1 555 0177", name: "", type: "missed", date: now.addingTimeInterval(-7200), duration: 0),
            CallEntry(number: "+1 555 0100", name: "Aarav Mehta", type: "outgoing", date: now.addingTimeInterval(-90000), duration: 95),
        ]
        let colors: [(UInt32, UInt32)] = [(0x0E7C86, 0x0B3D63), (0xF07F2E, 0xD9A441), (0x138A6B, 0x0E7C86), (0xD9A441, 0x8A6414), (0x0B3D63, 0x071A2B), (0xF59A45, 0x0E7C86)]
        m.photos = (0..<18).map { i in
            let c = colors[i % colors.count]
            return PhotoItem(id: Int64(i), name: "IMG_20261201_\(1000 + i).jpg", date: now.addingTimeInterval(Double(-i) * 4000), thumb: thumb(c.0, c.1))
        }
        m.photosLoaded = true
        m.contactsPermission = true
        m.contacts = [
            PhoneContact(json: ["id": 1, "name": "Aarav Mehta", "starred": true, "numbers": [["number": "+1 555 0100", "label": "Mobile"]], "emails": ["aarav@example.com"]]),
            PhoneContact(json: ["id": 2, "name": "Bianca Lopez", "numbers": [["number": "+1 555 0142", "label": "Work"]]]),
            PhoneContact(json: ["id": 3, "name": "Chen Wei", "numbers": [["number": "+1 555 0163", "label": "Mobile"]]]),
            PhoneContact(json: ["id": 4, "name": "Priya Nair", "starred": true, "numbers": [["number": "+1 555 0101", "label": "Mobile"], ["number": "+1 555 0199", "label": "Home"]], "emails": ["priya@example.com"]]),
            PhoneContact(json: ["id": 5, "name": "Rahul Singh", "numbers": [["number": "+1 555 0120", "label": "Mobile"]]]),
        ]
        m.phonePermissions = [
            PhonePermission(kind: "CONTACTS", title: "Contacts", purpose: "Names in messages and calls", granted: true),
            PhonePermission(kind: "SMS", title: "SMS and MMS", purpose: "Read and send texts from the Mac", granted: true),
            PhonePermission(kind: "PHONE", title: "Phone and call log", purpose: "Calls and recent calls on the Mac", granted: true),
            PhonePermission(kind: "ALL_FILES", title: "All files access", purpose: "Browse the phone's storage from the Mac", granted: false),
            PhonePermission(kind: "BLUETOOTH", title: "Bluetooth nearby", purpose: "Let your Mac notice when this phone is near", granted: false),
        ]
        let day: TimeInterval = 86_400
        func app(_ label: String, _ pkg: String, used: Double, fg: Double, mb: Int64, installed: Double, system: Bool = false) -> PhoneApp {
            var a = PhoneApp(package: pkg, label: label)
            a.version = "4.2.1"; a.system = system; a.canUninstall = !system
            a.lastUsed = now.addingTimeInterval(-used * day); a.foreground30d = fg * 60
            a.sizeBytes = mb * 1_000_000; a.installedAt = now.addingTimeInterval(-installed * day)
            return a
        }
        m.apps = [
            app("Calculator", "com.google.android.calculator", used: 2, fg: 4, mb: 12, installed: 400, system: true),
            app("Duolingo", "com.duolingo", used: 64, fg: 0, mb: 310, installed: 220),
            app("Instagram", "com.instagram.android", used: 0.1, fg: 1260, mb: 890, installed: 500),
            app("Maps", "com.google.android.apps.maps", used: 1, fg: 95, mb: 420, installed: 600, system: true),
            app("Strava", "com.strava", used: 41, fg: 0, mb: 180, installed: 150),
            app("Uber", "com.ubercab", used: 6, fg: 22, mb: 260, installed: 300),
            app("WhatsApp", "com.whatsapp", used: 0.01, fg: 2400, mb: 2100, installed: 700),
            app("Zomato", "com.application.zomato", used: 95, fg: 0, mb: 140, installed: 90),
        ]
        m.appUsageAccess = true
        m.adbWifi = AdbWifiState(manageable: true, on: true, keepOn: true)
        m.sampleConnection = (
            phones: [PairedPhone(id: m.phone!.deviceId, name: "Pixel 9 Pro", advKey: "", pairedAt: now)],
            thisMac: "Priya\u{2019}s MacBook Air · code \(securityCode("Qm4tZr8KpLw2Xc6VsampleMac"))"
        )
        return m
    }

    private func shot(_ m: AppModel, _ nav: Navigation, _ section: McAnLink.Section, _ name: String, light: Bool = false,
                      size: CGSize = CGSize(width: 1440, height: 900)) throws {
        nav.selection = section
        let view = HStack(spacing: 0) {
            SidebarColumn().frame(width: 248)
            Rectangle().fill(Peacock.gold.opacity(0.3)).frame(width: 1)
            DetailColumn()
        }
        .foregroundStyle(Peacock.ivory).tint(Peacock.orange).font(PFont.body)
        .environmentObject(m).environmentObject(nav)
        try render(view, size: size, name: name, light: light)
    }

    private func render<V: View>(_ view: V, size: CGSize, name: String, light: Bool = false) throws {
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: light ? .aqua : .darkAqua)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(name))
    }

    @Test func readmeShots() throws {
        let m = model()
        let nav = Navigation()
        try shot(m, nav, .home, "mac_home_dark.png", size: CGSize(width: 1440, height: 1560))
        try shot(m, nav, .home, "mac_home_light.png", light: true, size: CGSize(width: 1440, height: 1560))
        try shot(m, nav, .notifications, "mac_notifications.png")
        nav.composeTo = "+1 555 0101"
        try shot(m, nav, .messages, "mac_messages.png")
        try shot(m, nav, .contacts, "mac_contacts_light.png", light: true)
        try shot(m, nav, .calls, "mac_calls.png")
        try shot(m, nav, .photos, "mac_photos.png")
        try shot(m, nav, .apps, "mac_apps.png")
        try shot(m, nav, .screen, "mac_phone_screen.png")
        try shot(m, nav, .settings, "mac_settings_dark.png", size: CGSize(width: 1440, height: 1100))
        try shot(m, nav, .settings, "mac_settings_light.png", light: true, size: CGSize(width: 1440, height: 1100))
        try render(MenuBarPanel().environmentObject(m), size: CGSize(width: 390, height: 760), name: "mac_menubar.png")
        m.pairing = PairingPrompt(code: "044226", phoneName: "Pixel 9 Pro")
        try render(PairingView().environmentObject(m), size: CGSize(width: 440, height: 400), name: "mac_pairing.png")
    }
}
