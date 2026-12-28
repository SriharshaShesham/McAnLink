import AppKit
import SwiftUI

// MARK: - Home dashboard (design canvas: "Mac app refresh", Home)

/// Gold small-caps label above a card's title.
struct Eyebrow: View {
    let text: String
    var color: Color = Peacock.goldLight
    var body: some View {
        Text(text.uppercased()).font(PFont.eyebrow).kerning(1.4).foregroundStyle(color)
    }
}

/// A rounded card with a gold hairline, a serif title and optional trailing content.
struct DashCard<Content: View, Trailing: View>: View {
    var eyebrow: String? = nil
    var title: String? = nil
    var subtitle: String? = nil
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if eyebrow != nil || title != nil {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let eyebrow { Eyebrow(text: eyebrow) }
                        if let title { Text(title).font(PFont.display(21)) }
                        if let subtitle { Text(subtitle).font(PFont.subheadline).foregroundStyle(Peacock.muted) }
                    }
                    Spacer(minLength: 8)
                    trailing
                }
            }
            content
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(Peacock.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Peacock.gold.opacity(0.35)))
        .shadow(color: Color(hex: 0x0B2A44).opacity(0.10), radius: 13, y: 5)
    }
}

extension DashCard where Trailing == EmptyView {
    init(eyebrow: String? = nil, title: String? = nil, subtitle: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(eyebrow: eyebrow, title: title, subtitle: subtitle, trailing: { EmptyView() }, content: content)
    }
}

/// A small status capsule.
struct Chip: View {
    let text: String
    var symbol: String? = nil
    var tint: Color = Peacock.ivory
    var onHero = false
    var body: some View {
        HStack(spacing: 6) {
            if let symbol { Image(systemName: symbol).font(.system(size: 12, weight: .semibold)) }
            Text(text).font(PFont.caption.weight(.semibold)).lineLimit(1)
        }
        .foregroundStyle(onHero ? Peacock.onHero : tint)
        .padding(.horizontal, 11).frame(height: 30)
        .background(onHero ? Color.white.opacity(0.10) : Peacock.chip, in: Capsule())
        .overlay(Capsule().strokeBorder(onHero ? Peacock.onHero.opacity(0.18) : Peacock.gold.opacity(0.25)))
    }
}

struct HomePane: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var nav: Navigation

    var body: some View {
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    UpdateBanner(updater: model.updater)
                    CallCard()
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 16) {
                            PhoneHero().frame(maxWidth: .infinity)
                            NowPlayingCard().frame(width: 330)
                        }
                        VStack(spacing: 16) { PhoneHero(); NowPlayingCard() }
                    }
                    LiveUpdateCards(limit: 3)
                    HandoffCard()
                    StatTiles()
                    QuickTiles(compact: false)
                    HStack(alignment: .top, spacing: 16) {
                        WirelessSetupCard().frame(maxWidth: .infinity)
                        PermissionsCard().frame(maxWidth: .infinity)
                    }
                    InsertCard()
                }
                .frame(maxWidth: 1180, alignment: .leading)
                .padding(.horizontal, 32).padding(.vertical, 28)
                .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            if model.screenWanted {
                Rectangle().fill(Peacock.gold.opacity(0.35)).frame(width: 1)
                LivePhoneScreen()
                    .padding(16)
                    .frame(width: 420)
                    .background(Peacock.midnight.opacity(0.55))
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: model.screenWanted)
        .onAppear {
            model.power.refreshInBackground()
            if model.has("PHOTOS") && !model.photosLoaded { model.requestPhotos() }
            if model.has("SMS") && model.conversations.isEmpty { model.requestConversations() }
            if model.has("CALLS") && model.callLog.isEmpty { model.requestCallLog() }
            if model.apps.isEmpty { model.requestApps() }
            if model.phonePermissions.isEmpty { model.send("permissions_request") }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text(greeting).font(PFont.display(32))
                Text("Everything on your \(model.phoneStatus.model.isEmpty ? "phone" : model.phoneStatus.model), at a glance.")
                    .font(PFont.body).foregroundStyle(Peacock.muted)
            }
            Spacer()
            if let ms = model.lastRoundTripMs { Chip(text: "\(ms) ms link", symbol: "bolt.horizontal", tint: Peacock.goldLight) }
            Button("Disconnect") { model.disconnect() }.buttonStyle(PeacockSecondaryButtonStyle())
        }
    }

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        return h < 12 ? "Good morning" : h < 17 ? "Good afternoon" : "Good evening"
    }
}

/// The phone at a glance: always on the dark hero gradient, in both themes.
struct PhoneHero: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        let s = model.phoneStatus
        HStack(spacing: 26) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.14), lineWidth: 12)
                Circle().trim(from: 0, to: CGFloat(max(0, s.battery)) / 100)
                    .stroke(LinearGradient(colors: [Color(hex: 0xE9C77E), Color(hex: 0xD9A441)], startPoint: .top, endPoint: .bottom),
                            style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 2) {
                    Text(s.battery >= 0 ? "\(s.battery)%" : "–").font(PFont.display(30)).monospacedDigit()
                    HStack(spacing: 3) {
                        if s.charging { Image(systemName: "bolt.fill") }
                        Text(s.charging ? "Charging" : "Battery")
                    }
                    .font(PFont.caption).foregroundStyle(Peacock.heroMuted)
                }
            }
            .frame(width: 132, height: 132)

            VStack(alignment: .leading, spacing: 10) {
                Eyebrow(text: "Your phone", color: Color(hex: 0xE9C77E))
                Text(model.phone?.name ?? "Phone").font(PFont.display(34)).lineLimit(1).minimumScaleFactor(0.6)
                Text(details).font(PFont.body).foregroundStyle(Peacock.heroMuted).lineLimit(2)
                FlowChips(chips: chips)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Peacock.onHero)
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 190, alignment: .leading)
        .background(Peacock.heroDeep, in: RoundedRectangle(cornerRadius: 20))
        .overlay(alignment: .topTrailing) {
            Peacock.FeatherEye().frame(height: 150).opacity(0.2).padding(.trailing, 18).padding(.top, -10).allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Peacock.gold.opacity(0.6)))
        .shadow(color: Peacock.teal.opacity(0.25), radius: 18, y: 6)
    }

    private var details: String {
        let s = model.phoneStatus
        var parts: [String] = []
        if !s.model.isEmpty { parts.append(s.model) }
        if !s.android.isEmpty { parts.append("Android \(s.android)") }
        if s.storageTotal > 0 { parts.append("\(bytes(s.storageTotal - s.storageFree)) of \(bytes(s.storageTotal)) used") }
        return parts.isEmpty ? model.statusLine : parts.joined(separator: " · ")
    }

    private var chips: [(String, String)] {
        let s = model.phoneStatus
        var c: [(String, String)] = []
        if !s.network.isEmpty { c.append((s.network, s.network == "Wi-Fi" ? "wifi" : "antenna.radiowaves.left.and.right")) }
        if s.signal >= 0 { c.append(("Signal \(s.signal)/4", "cellularbars")) }
        c.append((s.ringer == "silent" ? "Silent" : s.ringer == "vibrate" ? "Vibrate" : "Ringer on",
                  s.ringer == "silent" ? "bell.slash" : s.ringer == "vibrate" ? "iphone.radiowaves.left.and.right" : "bell"))
        if s.doNotDisturb { c.append(("Do Not Disturb", "moon.fill")) }
        return c
    }
}

struct FlowChips: View {
    let chips: [(String, String)]
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { ForEach(chips, id: \.0) { Chip(text: $0.0, symbol: $0.1, onHero: true) } }
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) { ForEach(chips.prefix(2), id: \.0) { Chip(text: $0.0, symbol: $0.1, onHero: true) } }
                HStack(spacing: 8) { ForEach(chips.dropFirst(2), id: \.0) { Chip(text: $0.0, symbol: $0.1, onHero: true) } }
            }
        }
    }
}

struct NowPlayingCard: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        DashCard(eyebrow: "Now playing") {
            if let m = model.phoneStatus.media {
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 14).fill(Peacock.hero).frame(width: 76, height: 76)
                        .overlay(Peacock.FeatherEye().frame(height: 46))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Peacock.gold.opacity(0.5)))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(m.title.isEmpty ? "Unknown title" : m.title).font(PFont.headline).lineLimit(2)
                        Text(m.artist).font(PFont.subheadline).foregroundStyle(Peacock.muted).lineLimit(1)
                        if !m.app.isEmpty { Text(m.app).font(PFont.caption).foregroundStyle(Peacock.goldLight).lineLimit(1) }
                    }
                }
                HStack(spacing: 18) {
                    Spacer()
                    roundButton("backward.fill") { model.media("previous") }
                    Button { model.media("play_pause") } label: {
                        Image(systemName: m.playing ? "pause.fill" : "play.fill").font(.system(size: 20, weight: .bold))
                            .foregroundStyle(Peacock.onOrange).frame(width: 54, height: 54)
                            .background(Peacock.action, in: Circle())
                            .shadow(color: Peacock.orange.opacity(0.4), radius: 8, y: 3)
                    }.buttonStyle(.plain).help(m.playing ? "Pause" : "Play")
                    roundButton("forward.fill") { model.media("next") }
                    Spacer()
                }
            } else {
                HStack(spacing: 14) {
                    Peacock.FeatherEye().frame(height: 46).opacity(0.7)
                    Text("Nothing playing on the phone. Start music or a podcast and it shows here with controls.")
                        .font(PFont.subheadline).foregroundStyle(Peacock.muted)
                }
                .frame(maxHeight: .infinity)
            }
        }
        .frame(minHeight: 190)
    }

    private func roundButton(_ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 15, weight: .semibold)).frame(width: 44, height: 44)
                .background(Peacock.chip, in: Circle()).overlay(Circle().strokeBorder(Peacock.gold.opacity(0.4)))
        }.buttonStyle(.plain)
    }
}

// MARK: Stat tiles

struct StatTiles: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var nav: Navigation

    var body: some View {
        let s = model.phoneStatus
        let unused = model.apps.filter(\.unused30d).count
        let unread = model.conversations.reduce(0) { $0 + $1.unread }
        let missed = model.callLog.filter { $0.type == "missed" && $0.date > Date().addingTimeInterval(-7 * 86400) }.count
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 5), spacing: 14) {
            StatTile(symbol: "square.grid.2x2", label: "Apps", value: count(s.appsCount > 0 ? s.appsCount : model.apps.count),
                     caption: model.appUsageAccess ? "\(unused) unused in 30 days" : "Installed apps") { nav.selection = .apps }
            StatTile(symbol: "internaldrive", label: "Storage",
                     value: s.storageTotal > 0 ? bytes(s.storageTotal - s.storageFree) : "–",
                     caption: s.storageTotal > 0 ? "of \(bytes(s.storageTotal)) · \(bytes(s.storageFree)) free" : "Unknown",
                     progress: s.storageTotal > 0 ? Double(s.storageTotal - s.storageFree) / Double(s.storageTotal) : nil) { nav.selection = .files }
            StatTile(symbol: "photo.on.rectangle", label: "Photos", value: model.has("PHOTOS") ? count(model.photos.count) : "Off",
                     caption: model.has("PHOTOS") ? "Recent, ready to drag" : "Turn on Photos on the phone") { nav.selection = .photos }
            StatTile(symbol: "message", label: "Messages", value: model.has("SMS") ? count(unread) : "Off",
                     caption: model.has("SMS") ? (unread == 1 ? "Unread conversation" : "Unread") : "Needs SMS permission") { nav.selection = .messages }
            StatTile(symbol: "phone", label: "Calls", value: model.has("CALLS") ? count(missed) : "Off",
                     caption: model.has("CALLS") ? "Missed this week" : "Needs Call log permission") { nav.selection = .calls }
        }
    }

    private func count(_ n: Int) -> String { n.formatted() }
}

struct StatTile: View {
    let symbol: String
    let label: String
    let value: String
    let caption: String
    var progress: Double? = nil
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(Peacock.onHero)
                        .frame(width: 30, height: 30).background(Peacock.hero, in: RoundedRectangle(cornerRadius: 9))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Peacock.gold.opacity(0.5)))
                    Text(label).font(PFont.subheadline.weight(.semibold)).foregroundStyle(Peacock.muted)
                }
                Text(value).font(PFont.display(30)).lineLimit(1).minimumScaleFactor(0.6)
                if let progress {
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Peacock.track)
                            Capsule().fill(LinearGradient(colors: [Peacock.teal, Peacock.gold], startPoint: .leading, endPoint: .trailing))
                                .frame(width: g.size.width * min(max(progress, 0), 1))
                        }
                    }.frame(height: 6)
                }
                Text(caption).font(PFont.caption).foregroundStyle(Peacock.muted).lineLimit(2)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
            .background(Peacock.surface, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Peacock.gold.opacity(hovering ? 0.65 : 0.35)))
            .shadow(color: Color(hex: 0x0B2A44).opacity(0.08), radius: 10, y: 4)
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

// MARK: View and control your phone (wireless debugging setup)

struct WirelessSetupCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        DashCard(eyebrow: "One-time setup", title: "View and control your phone",
                 subtitle: "Plug in USB once. After that, see your phone's screen, control it, open its apps and use its camera from this Mac over Wi-Fi.") {
            Label("Without this, the phone asks you to accept screen sharing every time you open its screen.", systemImage: "exclamationmark.circle")
                .font(PFont.callout).foregroundStyle(Peacock.orangeText)
                .fixedSize(horizontal: false, vertical: true)
            // One row when it fits, else two or three, so no label is cut off.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { usbChip; wifiChip; macChip }
                VStack(alignment: .leading, spacing: 8) { usbChip; HStack(spacing: 8) { wifiChip; macChip } }
                VStack(alignment: .leading, spacing: 8) { usbChip; wifiChip; macChip }
            }
            if model.wirelessSteps.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    step(1, "Allow McAnLink to switch wireless debugging on",
                         "A one-time permission granted over USB, so the phone can turn it back on after a restart or Wi-Fi change.")
                    step(2, "Keep this Mac trusted",
                         "Turns off Android's 7-day timeout for this Mac's debugging approval.")
                    step(3, "Turn on wireless debugging",
                         "Only computers you already allowed (this Mac) can connect, encrypted with TLS.")
                    step(4, "Reconnect by itself",
                         "When the phone links to this Mac on Wi-Fi, the Mac joins its wireless debugging automatically.")
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(model.wirelessSteps) { s in
                        HStack(alignment: .top, spacing: 10) {
                            Group {
                                switch s.state {
                                case .waiting: Image(systemName: "circle").foregroundStyle(Peacock.muted)
                                case .running: ProgressView().controlSize(.small)
                                case .done: Image(systemName: "checkmark.circle.fill").foregroundStyle(Peacock.okText)
                                case .failed: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Peacock.orangeText)
                                }
                            }.frame(width: 18)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.title).font(PFont.callout)
                                if let d = s.detail { Text(d).font(PFont.caption).foregroundStyle(Peacock.muted).textSelection(.enabled) }
                            }
                        }
                    }
                }
            }
            if model.wirelessSetupWaiting { connectChecklist }
            Button("Open the setup guide") { AppDelegate.shared?.showSetupGuide() }
                .buttonStyle(.borderless).foregroundStyle(Peacock.goldLight)
            HStack(spacing: 12) {
                Button(model.adbOverWifi ? "Set up again" : "Set up now") { model.beginWirelessSetup() }
                    .buttonStyle(PeacockPrimaryButtonStyle())
                    .disabled(model.wirelessSetupWaiting)
                    .help(model.power.devices.isEmpty ? "Shows how to connect the phone, then sets up as soon as it's connected" : "Sets up wireless debugging now")
                if model.power.devices.isEmpty && !model.wirelessSetupWaiting {
                    Text("Needs the phone on a USB cable once. Click to see how.")
                        .font(PFont.caption).foregroundStyle(Peacock.muted)
                } else if model.adbOverWifi && !usb {
                    Text("Connected over Wi-Fi.").font(PFont.caption).foregroundStyle(Peacock.muted)
                }
                Spacer()
                if model.adbWifi.manageable {
                    Toggle("Keep on", isOn: Binding(get: { model.adbWifi.keepOn }, set: { on in
                        model.adbWifi.keepOn = on; model.send("adb_wifi_keep", ["on": on])
                    }))
                    .toggleStyle(.switch).tint(Peacock.teal).font(PFont.caption)
                    .help("Let the phone switch wireless debugging back on while it's linked to this Mac")
                }
            }
        }
    }

    private var usb: Bool { model.power.devices.contains(where: PowerMode.isUSB) }

    private var usbChip: Chip {
        Chip(text: usb ? "USB connected" : "Phone not connected by USB", symbol: "cable.connector",
             tint: usb ? Peacock.okText : Peacock.orangeText)
    }
    private var wifiChip: Chip { Chip(text: wifiText, symbol: "wifi", tint: model.adbOverWifi ? Peacock.okText : Peacock.muted) }
    private var macChip: Chip { Chip(text: "Only this Mac", symbol: "lock.fill", tint: Peacock.goldLight) }

    /// Shown after "Set up now" while no phone is connected; setup starts by itself once it is.
    private var connectChecklist: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Waiting for your phone…").font(PFont.headline)
                Spacer()
                Button("Cancel") { model.cancelWirelessSetupWait() }.buttonStyle(.plain).foregroundStyle(Peacock.goldLight)
            }
            checklistStep(1, "Samsung Galaxy: turn off Auto Blocker (Settings › Security and privacy › Auto Blocker). It can block USB debugging.")
            checklistStep(2, "Turn on USB debugging on the phone: Settings › About phone › Software information, tap Build number seven times, then Settings › Developer options › USB debugging.")
            checklistStep(3, "Plug the phone into this Mac with a USB cable.")
            checklistStep(4, "On the phone, tap Allow on \u{201C}Allow USB debugging?\u{201D} (tick Always allow from this computer).")
            Text("Setup starts by itself as soon as the phone is connected.").font(PFont.caption).foregroundStyle(Peacock.muted)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Peacock.orange.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Peacock.orange.opacity(0.45)))
    }

    private func checklistStep(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("\(n)").font(PFont.caption.weight(.bold)).foregroundStyle(Peacock.onOrange)
                .frame(width: 20, height: 20).background(Circle().fill(Peacock.action))
            Text(text).font(PFont.callout).fixedSize(horizontal: false, vertical: true)
        }
    }
    private var wifiText: String {
        model.adbOverWifi ? "Wireless debugging: connected" : model.adbWifi.on ? "Wireless debugging: on" : "Wireless debugging: off"
    }

    private func step(_ n: Int, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)").font(PFont.caption.weight(.bold)).foregroundStyle(Peacock.onOrange)
                .frame(width: 24, height: 24).background(Peacock.action, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(PFont.callout.weight(.semibold))
                Text(detail).font(PFont.caption).foregroundStyle(Peacock.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: Optional permissions

struct PermissionsCard: View {
    @EnvironmentObject private var model: AppModel
    var showAll = false

    var body: some View {
        DashCard(eyebrow: "Your choice", title: "Optional permissions",
                 subtitle: "Each one turns on a part of McAnLink. Skip any you don't want; you can allow it later in Settings.") {
            PermissionRows(showAll: showAll)
        }
    }
}

struct PermissionRows: View {
    @EnvironmentObject private var model: AppModel
    var showAll = true

    var body: some View {
        let skipped = model.skippedPermissions
        let items = model.phonePermissions
        if items.isEmpty {
            Text("Waiting for the phone…").font(PFont.caption).foregroundStyle(Peacock.muted)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, p in
                    if i > 0 { Rectangle().fill(Peacock.gold.opacity(0.2)).frame(height: 1) }
                    HStack(spacing: 12) {
                        Image(systemName: symbol(p.kind)).font(.system(size: 14, weight: .semibold)).foregroundStyle(Peacock.onHero)
                            .frame(width: 32, height: 32).background(Peacock.hero, in: RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(p.title).font(PFont.callout.weight(.semibold))
                            Text(p.purpose).font(PFont.caption).foregroundStyle(Peacock.muted).lineLimit(2)
                        }
                        Spacer(minLength: 8)
                        if p.granted {
                            Label("Allowed", systemImage: "checkmark.circle.fill").font(PFont.caption.weight(.semibold))
                                .foregroundStyle(Peacock.okText)
                        } else if skipped.contains(p.kind) {
                            Text("Skipped").font(PFont.caption).foregroundStyle(Peacock.muted)
                            Button("Allow") { model.allowPermission(p.kind) }.buttonStyle(PeacockSecondaryButtonStyle())
                        } else {
                            Button("Skip") { model.skipPermission(p.kind) }.buttonStyle(.borderless).foregroundStyle(Peacock.muted)
                            Button("Allow") { model.allowPermission(p.kind) }.buttonStyle(PeacockPrimaryButtonStyle())
                        }
                    }
                    .padding(.vertical, 10)
                }
            }
        }
    }

    private func symbol(_ kind: String) -> String {
        switch kind {
        case "CONTACTS": "person.crop.circle"
        case "SMS": "message"
        case "PHONE": "phone"
        case "PHOTOS": "photo"
        case "NOTIFICATION_ACCESS": "bell.badge"
        case "POST_NOTIFICATIONS": "bell"
        case "NEARBY": "wifi"
        case "BLUETOOTH": "dot.radiowaves.left.and.right"
        case "CONTROL": "hand.tap"
        case "DND": "moon"
        case "BATTERY": "battery.100"
        case "ALL_FILES": "folder"
        default: "checkmark.shield"
        }
    }
}

// MARK: Insert from phone

struct InsertCard: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        DashCard(eyebrow: "From the phone", title: "Insert and clipboard") {
            HStack(spacing: 10) {
                // The camera opens in the side panel over USB or wireless debugging.
                if model.adbReady {
                    Button { model.openCamera() } label: { Label("Take a photo", systemImage: "camera") }
                        .buttonStyle(PeacockPrimaryButtonStyle())
                        .help("Opens the phone's camera on the right")
                }
                Group {
                    Button { model.insertFromPhone("document") } label: { Label("Scan a document", systemImage: "doc.viewfinder") }
                    Button { model.insertFromPhone("sketch") } label: { Label("Add a sketch", systemImage: "scribble") }
                }
                .buttonStyle(PeacockSecondaryButtonStyle())
                .disabled(!model.has("INSERT_FROM_PHONE"))
                Spacer()
                Button { model.pasteMacClipboardToPhone() } label: { Label("Send Mac clipboard to phone", systemImage: "doc.on.clipboard") }
                    .buttonStyle(PeacockSecondaryButtonStyle())
            }
            ClipboardSyncStatus()
        }
    }
}

func bytes(_ n: Int64) -> String { ByteCountFormatter.string(fromByteCount: n, countStyle: .file) }
