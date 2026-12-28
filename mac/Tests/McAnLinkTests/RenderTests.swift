import AppKit
import SwiftUI
import Testing
@testable import McAnLink

/// Renders key screens to PNG with sample data for a visual check.
/// Enabled with MCANLINK_RENDER=<output folder>.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["MCANLINK_RENDER"] != nil))
@MainActor
struct RenderTests {
    private var folder: URL { URL(fileURLWithPath: ProcessInfo.processInfo.environment["MCANLINK_RENDER"]!) }

    private func sampleModel() -> AppModel {
        let m = AppModel()
        m.phone = ConnectedPhone(deviceId: "NLrmRdmlZL5VG2anbuY_Oh", name: "Pixel 9 Pro", features: ["NOTIFICATIONS", "SMS", "CALLS", "HANDOFF", "FOCUS_SYNC", "INSERT_FROM_PHONE", "SCREEN", "PHOTOS"])
        m.status = "Connected to Pixel 9 Pro"
        m.lastRoundTripMs = 42
        m.phoneStatus = PhoneStatus(battery: 72, charging: true, network: "Wi-Fi", signal: 4, doNotDisturb: false, dndAccess: true, ringer: "normal",
                                    media: MediaInfo(title: "Monsoon Mixtape", artist: "Prateek Kuhad", app: "Spotify", playing: true))
        m.liveUpdates = [LiveUpdate(id: "1", app: "Uber", title: "Driver is 3 min away", text: "White hatchback · KA 05 MX 2214", progress: 68, short: "3 min", icon: nil)]
        m.notifications = [
            MirroredNotification(id: "a", packageName: "com.whatsapp", appLabel: "WhatsApp", title: "Priya Nair", text: "See you at 7? I'll bring the charger.",
                                 postedAt: Date(), sensitiveRedacted: false, actions: [NotificationAction(index: 0, label: "Reply", acceptsText: true)], icon: nil),
            MirroredNotification(id: "b", packageName: "com.google.android.calendar", appLabel: "Calendar", title: "Dentist", text: "In 15 minutes",
                                 postedAt: Date().addingTimeInterval(-600), sensitiveRedacted: false, actions: [], icon: nil),
            MirroredNotification(id: "c", packageName: "bank", appLabel: "Bank", title: "One-time code", text: "",
                                 postedAt: Date().addingTimeInterval(-1200), sensitiveRedacted: true, actions: [], icon: nil),
        ]
        m.hotspot = ("Pixel hotspot", "secret")
        return m
    }

    private func render<V: View>(_ view: V, size: CGSize, name: String, light: Bool = false) throws {
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: light ? .aqua : .darkAqua)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(name))
    }

    @Test func renderRefresh() throws {
        let m = sampleModel()
        m.phone?.features.formUnion(["CONTACTS", "PERMISSIONS"])
        m.phoneStatus.storageTotal = 256_000_000_000; m.phoneStatus.storageFree = 74_000_000_000
        m.phoneStatus.model = "Samsung SM-S908U1"; m.phoneStatus.android = "16"; m.phoneStatus.appsCount = 228
        m.phonePermissions = [
            PhonePermission(kind: "CONTACTS", title: "Contacts", purpose: "Names in messages and calls", granted: false),
            PhonePermission(kind: "SMS", title: "SMS and MMS", purpose: "Read and send texts from the Mac", granted: true),
            PhonePermission(kind: "PHONE", title: "Phone and call log", purpose: "Calls and recent calls on the Mac", granted: true),
            PhonePermission(kind: "NOTIFICATION_ACCESS", title: "Notification access", purpose: "Mirror notifications and reply", granted: true),
        ]
        m.conversations = [Conversation(id: 1, name: "Priya Nair", addresses: ["+1 555 0101"], snippet: "See you at 7?", updated: Date(), unread: 2)]
        m.contactsPermission = true
        m.contacts = [
            PhoneContact(json: ["id": 1, "name": "Aarav Mehta", "starred": true, "numbers": [["number": "+1 555 0100", "label": "Mobile"]], "emails": ["aarav@example.com"]]),
            PhoneContact(json: ["id": 2, "name": "Bianca Lopez", "numbers": [["number": "+1 555 0142", "label": "Work"]]]),
            PhoneContact(json: ["id": 3, "name": "Priya Nair", "numbers": [["number": "+1 555 0101", "label": "Mobile"]]]),
        ]
        let nav = Navigation()
        for light in [false, true] {
            let t = light ? "light" : "dark"
            nav.selection = .home
            try render(MainWindow().environmentObject(m).environmentObject(nav), size: CGSize(width: 1440, height: 1100), name: "refresh_home_\(t).png", light: light)
            nav.selection = .settings
            try render(MainWindow().environmentObject(m).environmentObject(nav), size: CGSize(width: 1440, height: 1000), name: "refresh_settings_\(t).png", light: light)
            nav.selection = .contacts
            try render(MainWindow().environmentObject(m).environmentObject(nav), size: CGSize(width: 1280, height: 800), name: "refresh_contacts_\(t).png", light: light)
        }
    }

    @Test func renderSetupGuide() throws {
        let m = sampleModel()
        m.phone = nil
        for light in [false, true] {
            try render(SetupGuideView(cable: .unauthorized).environmentObject(m), size: CGSize(width: 660, height: 1100),
                       name: "mac_setup_\(light ? "light" : "dark").png", light: light)
        }
        try render(SetupGuideView(cable: .noTools).environmentObject(m), size: CGSize(width: 600, height: 520), name: "mac_setup_notools.png")
    }

    @Test func renderScreens() throws {
        let m = sampleModel()
        try render(MenuBarPanel().environmentObject(m), size: CGSize(width: 390, height: 760), name: "mac_menubar.png")
        let nav = Navigation()
        try render(MainWindow().environmentObject(m).environmentObject(nav), size: CGSize(width: 1120, height: 720), name: "mac_main_notifications.png")
        nav.selection = .screen
        try render(MainWindow().environmentObject(m).environmentObject(nav), size: CGSize(width: 1120, height: 720), name: "mac_main_screen.png")
        let day: TimeInterval = 86_400
        func app(_ label: String, _ pkg: String, used: Double, fg: Double, mb: Int64, installed: Double, system: Bool = false) -> PhoneApp {
            var a = PhoneApp(package: pkg, label: label)
            a.version = "4.2.1"; a.system = system; a.canUninstall = !system
            a.lastUsed = Date().addingTimeInterval(-used * day); a.foreground30d = fg * 60
            a.sizeBytes = mb * 1_000_000; a.installedAt = Date().addingTimeInterval(-installed * day)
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
        nav.selection = .apps
        try render(MainWindow().environmentObject(m).environmentObject(nav), size: CGSize(width: 1120, height: 720), name: "mac_main_apps.png")
        m.screenWanted = true; m.screenActive = true; m.screenSize = CGSize(width: 1080, height: 2340)
        try render(MainWindow().environmentObject(m).environmentObject(nav), size: CGSize(width: 1280, height: 800), name: "mac_main_apps_phone.png")
        m.screenWanted = false
        m.pairing = PairingPrompt(code: "044226", phoneName: "Pixel 9 Pro")
        try render(PairingView().environmentObject(m), size: CGSize(width: 440, height: 400), name: "mac_pairing.png")
        try render(SettingsView().environmentObject(m), size: CGSize(width: 580, height: 760), name: "mac_settings.png")
    }

    /// The main window can't grow to fit its content (sizingOptions = []), so a
    /// pane with a large minimum size made the split view centre and clip the
    /// whole layout: an empty sidebar and the phone screen's controls out of
    /// sight. No pane may ask for more than the window's own minimum.
    @Test func panesFitTheWindow() throws {
        let m = sampleModel()
        m.phone?.features.remove("INPUT")  // shows the "Control is off" banner
        m.conversations = [Conversation(id: 1, name: "Priya Nair", addresses: ["+1 555 0101"],
                                        snippet: String(repeating: "A long message that keeps going. ", count: 40), updated: Date(), unread: 2)]
        let nav = Navigation()
        let minimum = CGSize(width: 920, height: 580)  // AppDelegate.showMainWindow's contentMinSize
        func check(_ name: String) throws {
            let host = NSHostingController(rootView: DetailColumn().environmentObject(m).environmentObject(nav))
            let least = host.sizeThatFits(in: .zero)
            #expect(least.height <= minimum.height, "\(name) needs \(least.height) pt of height")
            #expect(least.width <= minimum.width, "\(name) needs \(least.width) pt of width")
            // As the app hosts it: a titled window that keeps its size.
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: CGSize(width: 1474, height: 830)),
                                  styleMask: [.titled, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: .darkAqua)
            window.titlebarAppearsTransparent = true
            let main = NSHostingController(rootView: MainWindow().environmentObject(m).environmentObject(nav))
            main.sizingOptions = []
            window.contentViewController = main
            window.setContentSize(CGSize(width: 1474, height: 830))
            window.orderFront(nil)
            RunLoop.main.run(until: Date().addingTimeInterval(0.6))
            if let v = window.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
                v.cacheDisplay(in: v.bounds, to: rep)
                try rep.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("fit_\(name).png"))
            }
            window.orderOut(nil)
        }
        nav.selection = .screen
        m.screenWanted = true; m.screenActive = false; m.screenSize = CGSize(width: 1080, height: 2340)
        m.screenPausedMessage = "The phone locked, so Android paused sharing. Unlock the phone, then click Resume sharing."
        try check("screen_paused")
        m.screenPausedMessage = nil
        try check("screen_waiting")
        m.screenActive = true
        try check("screen_live")
        nav.selection = .apps
        try check("apps_phone")
        m.screenWanted = false; m.screenActive = false
        nav.selection = .messages
        try check("messages")
    }

    /// The "link is off" card and the Settings warning for hidden notifications.
    @Test func renderLinkOff() async throws {
        let m = AppModel()
        m.phoneLinkOff = "EMU0000TEST1"
        m.macNotificationProblem = "Phone notifications reach this Mac but are hidden: banners and Notification Center are both off for McAnLink."
        let nav = Navigation()
        try render(ConnectPane().environmentObject(m).environmentObject(nav), size: CGSize(width: 900, height: 560), name: "link_off_connect.png")
        try render(MenuBarPanel().environmentObject(m).environmentObject(nav), size: CGSize(width: 380, height: 640), name: "link_off_menubar.png")
        try render(SettingsView(embedded: true).environmentObject(m).environmentObject(nav), size: CGSize(width: 1200, height: 1100), name: "settings_notif_warning.png")
    }

    /// Photos by day with selection, and the Download to… progress and done bars.
    @Test func renderPhotos() throws {
        let m = sampleModel()
        let colors: [NSColor] = [.systemOrange, .systemTeal, .systemGreen, .systemYellow, .systemBlue, .systemPurple, .systemRed, .systemMint]
        func thumb(_ i: Int) -> NSImage {
            NSImage(size: i % 2 == 0 ? NSSize(width: 160, height: 90) : NSSize(width: 72, height: 128), flipped: false) { r in
                NSGradient(starting: colors[i % colors.count], ending: colors[(i + 3) % colors.count].shadow(withLevel: 0.5)!)?.draw(in: r, angle: Double(30 + i * 17))
                return true
            }
        }
        let cal = Calendar.current
        let now = Date()
        var items: [PhotoItem] = []
        var n = 0
        for (daysAgo, count) in [(0, 5), (1, 9), (5, 6), (16, 4)] {
            let day = cal.date(byAdding: .day, value: -daysAgo, to: now)!
            for i in 0..<count {
                items.append(PhotoItem(id: Int64(n), name: "IMG_\(1000 + n).jpg", date: day.addingTimeInterval(Double(-i * 600)), thumb: thumb(n), size: 3_400_000 + Int64(i) * 250_000))
                n += 1
            }
        }
        m.photos = items
        m.photosLoaded = true
        m.phone?.features.insert("PHOTOS")
        let nav = Navigation()
        nav.selection = .photos
        let yesterday = Set(items.filter { cal.isDateInYesterday($0.date) }.map(\.id))
        try render(PhotosPane(selected: yesterday.union([15, 17])).environmentObject(m).environmentObject(nav), size: CGSize(width: 1040, height: 900), name: "photos_selected.png")
        try render(PhotosPane().environmentObject(m).environmentObject(nav), size: CGSize(width: 1040, height: 700), name: "photos_plain.png")
        let folder = URL(fileURLWithPath: NSHomeDirectory() + "/Pictures/Goa trip", isDirectory: true)
        var d = PhotoDownload(folder: folder, total: 11, totalBytes: 41_000_000)
        d.done = 6; d.doneBytes = 22_400_000; d.current = "IMG_1012.jpg"
        m.photoDownload = d
        try render(PhotosPane().environmentObject(m).environmentObject(nav), size: CGSize(width: 1040, height: 520), name: "photos_progress.png")
        d.done = 10; d.failed = [items[0]]; d.finished = true; d.current = ""
        m.photoDownload = d
        try render(PhotosPane().environmentObject(m).environmentObject(nav), size: CGSize(width: 1040, height: 520), name: "photos_done.png")
    }

    @Test func renderPreviews() throws {
        let m = sampleModel()
        m.phone?.features.formUnion(["PHOTOS", "BROWSE_FILES", "DELETE"])
        let colors: [NSColor] = [.systemOrange, .systemTeal, .systemGreen, .systemYellow, .systemBlue, .systemPurple]
        func picture(_ i: Int, _ size: NSSize) -> NSImage {
            NSImage(size: size, flipped: false) { r in
                NSGradient(starting: colors[i % colors.count], ending: colors[(i + 2) % colors.count].shadow(withLevel: 0.5)!)?.draw(in: r, angle: Double(30 + i * 23))
                return true
            }
        }
        let now = Date()
        m.photos = (0..<14).map { i in
            PhotoItem(id: Int64(i), name: i % 5 == 2 ? "VID_\(2000 + i).mp4" : "IMG_\(1000 + i).jpg", date: now.addingTimeInterval(Double(-i * 3600)),
                      thumb: picture(i, NSSize(width: 160, height: 120)), size: i % 5 == 2 ? 84_000_000 : 3_200_000,
                      isVideo: i % 5 == 2, duration: i % 5 == 2 ? 74 : nil)
        }
        m.photosLoaded = true
        // A ready full-size picture for photo 3, and a video half copied.
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("render-preview-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let big = picture(3, NSSize(width: 1200, height: 900))
        let png = dir.appendingPathComponent("IMG_1003.png")
        try NSBitmapImageRep(data: big.tiffRepresentation!)!.representation(using: .png, properties: [:])!.write(to: png)
        m.previews.states["photo:3"] = .ready(png)
        m.previews.states["photo:7"] = .loading(0.42)
        let nav = Navigation()
        nav.selection = .photos
        try render(PhotosPane(selected: [1, 4], preview: 3).environmentObject(m).environmentObject(nav), size: CGSize(width: 1180, height: 760), name: "preview_photo.png")
        try render(PhotosPane(preview: 7).environmentObject(m).environmentObject(nav), size: CGSize(width: 1180, height: 760), name: "preview_video_loading.png")

        nav.selection = .files
        m.phoneFolder = "Download"
        m.phoneFiles = [
            PhoneFile(name: "Receipts", path: "Download/Receipts", isDirectory: true, size: 12, modified: now),
            PhoneFile(name: "boarding-pass.pdf", path: "Download/boarding-pass.pdf", isDirectory: false, size: 412_000, modified: now),
            PhoneFile(name: "notes.txt", path: "Download/notes.txt", isDirectory: false, size: 2_100, modified: now),
            PhoneFile(name: "holiday.mp4", path: "Download/holiday.mp4", isDirectory: false, size: 1_900_000_000, modified: now),
            PhoneFile(name: "IMG_2044.jpg", path: "Download/IMG_2044.jpg", isDirectory: false, size: 3_100_000, modified: now),
        ]
        let txt = dir.appendingPathComponent("notes.txt")
        try "Pick up the charger\nBook the cab for 7 pm\nCall Priya".write(to: txt, atomically: true, encoding: .utf8)
        m.previews.states["file:Download/notes.txt"] = .ready(txt)
        try render(FilesPane(selection: ["Download/notes.txt", "Download/IMG_2044.jpg"], preview: "Download/notes.txt").environmentObject(m).environmentObject(nav),
                   size: CGSize(width: 1180, height: 640), name: "preview_files.png")
        try render(FilesPane(selection: ["Download/holiday.mp4"], preview: "Download/holiday.mp4").environmentObject(m).environmentObject(nav),
                   size: CGSize(width: 1180, height: 640), name: "preview_files_large_video.png")
    }

    @Test func renderClipboard() throws {
        let m = sampleModel()
        m.phone?.features.formUnion(["CLIPBOARD_TO_PHONE", "CLIPBOARD_FROM_PHONE"])
        m.setClipboardMode(.both)
        m.recentClips = [
            Clip(text: "https://maps.app.goo.gl/3kF9 Koramangala 5th Block, Bengaluru", fromPhone: true),
            Clip(text: "Your one-time code is 482 913", fromPhone: true),
            Clip(text: "Meeting moved to 4:30, same room. Bring the slides from Tuesday.", fromPhone: false),
        ]
        let nav = Navigation()
        nav.selection = .clipboard
        try render(MainWindow().environmentObject(m).environmentObject(nav), size: CGSize(width: 1320, height: 940), name: "clipboard.png")
        m.wirelessSetupWaiting = true
        try render(WirelessSetupCard().environmentObject(m).padding(20), size: CGSize(width: 680, height: 820), name: "setup_waiting.png")
        try render(HStack(spacing: 12) {
            Button("Enabled") {}.buttonStyle(PeacockPrimaryButtonStyle())
            Button("Disabled") {}.buttonStyle(PeacockPrimaryButtonStyle()).disabled(true)
            Button("Enabled") {}.buttonStyle(PeacockSecondaryButtonStyle())
            Button("Disabled") {}.buttonStyle(PeacockSecondaryButtonStyle()).disabled(true)
        }.padding(20).background(Peacock.ground), size: CGSize(width: 520, height: 90), name: "buttons_disabled.png")
    }
}
