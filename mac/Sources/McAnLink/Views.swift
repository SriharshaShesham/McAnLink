import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Shared bits

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text.uppercased()).font(PFont.caption2.weight(.semibold)).kerning(1.2).foregroundStyle(Peacock.goldLight)
    }
}

struct Pill: View {
    let text: String
    var color: Color = Peacock.goldLight
    var body: some View {
        Text(text).font(PFont.caption2.weight(.semibold)).foregroundStyle(color)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .overlay(Capsule().strokeBorder(color.opacity(0.5)))
    }
}

struct PeacockSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Styled(configuration: configuration) }

    private struct Styled: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var enabled
        var body: some View {
            configuration.label
                .font(PFont.body.weight(.semibold))
                .foregroundStyle(Peacock.ivory)
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(Peacock.gold.opacity(configuration.isPressed ? 0.18 : 0.08), in: Capsule())
                .overlay(Capsule().strokeBorder(Peacock.gold.opacity(0.5)))
                .opacity(enabled ? 1 : 0.4)
        }
    }
}

struct Tile: View {
    let title: String
    let symbol: String
    var on = false
    var enabled = true
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 16, weight: .semibold))
                Text(title).font(PFont.caption2).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 58)
            .foregroundStyle(on ? Peacock.onOrange : Peacock.ivory)
            .background {
                if on { RoundedRectangle(cornerRadius: 12).fill(Peacock.action) }
                else { RoundedRectangle(cornerRadius: 12).fill(Peacock.ivory.opacity(0.06)) }
            }
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(on ? .clear : Peacock.ivory.opacity(0.12)))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
    }
}

struct BatteryRing: View {
    let percent: Int
    let charging: Bool
    var body: some View {
        ZStack {
            Circle().stroke(Peacock.ivory.opacity(0.12), lineWidth: 4)
            Circle().trim(from: 0, to: CGFloat(max(0, percent)) / 100)
                .stroke(LinearGradient(colors: [Peacock.teal, Peacock.gold], startPoint: .topLeading, endPoint: .bottomTrailing),
                        style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(percent >= 0 ? "\(percent)" : "–").font(PFont.caption.weight(.bold).monospacedDigit()).foregroundStyle(Peacock.goldLight)
                if charging { Image(systemName: "bolt.fill").font(.system(size: 7)).foregroundStyle(Peacock.goldLight) }
            }
        }
        .frame(width: 44, height: 44)
    }
}

struct NotificationRow: View {
    @EnvironmentObject private var model: AppModel
    let notification: MirroredNotification
    var compact = false
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if let icon = notification.icon {
                Image(nsImage: icon).resizable().frame(width: 26, height: 26).clipShape(RoundedRectangle(cornerRadius: 7))
            } else {
                RoundedRectangle(cornerRadius: 7).fill(Peacock.hero).frame(width: 26, height: 26)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(notification.appLabel).font(PFont.caption.weight(.semibold)).foregroundStyle(Peacock.goldLight)
                    Spacer()
                    Text(notification.postedAt, style: .time).font(PFont.caption).foregroundStyle(Peacock.muted)
                }
                if !notification.title.isEmpty {
                    Text(notification.title).font(PFont.callout.weight(.medium)).foregroundStyle(Peacock.ivory).lineLimit(1)
                }
                Text(notification.sensitiveRedacted ? "Android hid this code. Set up once to show codes on the Mac." : notification.text)
                    .font(PFont.callout).italic(notification.sensitiveRedacted)
                    .foregroundStyle(notification.sensitiveRedacted ? Peacock.muted : Peacock.ivory.opacity(0.9))
                    .lineLimit(compact ? 2 : 6)
                if let code = notification.code {
                    Button { model.copyCode(code) } label: {
                        Label("Copy \(code)", systemImage: "doc.on.doc")
                            .font((compact ? Font.caption : Font.callout).weight(.semibold).monospacedDigit())
                    }
                    .buttonStyle(PeacockPrimaryButtonStyle())
                    .help("Copy the one-time code to the Mac clipboard")
                    .padding(.top, 2)
                }
            }
        }
    }
}

// MARK: - Menu bar panel

struct MenuBarPanel: View {
    @EnvironmentObject private var model: AppModel
    @State private var address = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            UpdateBanner(updater: model.updater)
            if model.phone == nil { disconnected } else { connected }
            if let toast = model.toast {
                Text(toast).font(PFont.caption).foregroundStyle(Peacock.onOrange)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Peacock.action, in: Capsule())
            }
            footer
        }
        .padding(16)
        .foregroundStyle(Peacock.ivory)
        .background(
            ZStack {
                Peacock.ground
                RadialGradient(colors: [Peacock.teal.opacity(0.35), .clear], center: .topTrailing, startRadius: 0, endRadius: 240)
            }
        )
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Peacock.gold.opacity(0.4)))
        .font(PFont.body)
        .tint(Peacock.orange)
    }

    private var header: some View {
        HStack(spacing: 10) {
            if model.phone != nil { BatteryRing(percent: model.phoneStatus.battery, charging: model.phoneStatus.charging) }
            else { Peacock.FeatherEye().frame(height: 34) }
            VStack(alignment: .leading, spacing: 2) {
                Text(model.phone?.name ?? "No phone linked")
                    .font(.system(.title3, design: .serif).weight(.semibold))
                Text(model.phone == nil ? model.status : statusLine).font(PFont.caption).foregroundStyle(Peacock.muted).lineLimit(2)
            }
            Spacer()
            if let ms = model.lastRoundTripMs, model.phone != nil {
                Text("\(ms) ms").font(PFont.caption.monospacedDigit()).foregroundStyle(Peacock.goldLight)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .overlay(Capsule().strokeBorder(Peacock.gold.opacity(0.4)))
            }
        }
    }

    private var statusLine: String { model.statusLine }

    @ViewBuilder private var disconnected: some View {
        if model.pairing != nil {
            PairingCodeCard(compact: true)
        }
        PhoneLinkOffCard(compact: true)
        if !model.store.phones.isEmpty {
            SectionTitle(text: "Last connected")
            ForEach(model.store.recent.prefix(3)) { SavedPhoneRow(phone: $0, compact: true) }
        }
        let newPhones = model.discovered.filter { model.store.phone(id: $0.id) == nil }
        if newPhones.isEmpty {
            if model.store.phones.isEmpty {
                Text("Open McAnLink on your phone and tap Start link. The phone and Mac need the same Wi-Fi, or a USB cable.")
                    .font(PFont.callout).foregroundStyle(Peacock.muted)
            }
        } else {
            SectionTitle(text: model.store.phones.isEmpty ? "Phones nearby" : "Other phones nearby")
            ForEach(newPhones) { phone in
                Button { model.connect(to: phone) } label: {
                    Label(phone.name + (model.store.phone(id: phone.id) != nil ? "" : " · new"), systemImage: "antenna.radiowaves.left.and.right")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(PeacockPrimaryButtonStyle())
            }
        }
        HStack(spacing: 8) {
            TextField("Phone address, e.g. 192.168.1.24", text: $address)
                .textFieldStyle(.roundedBorder)
                .onSubmit(connectAddress)
            Button("Connect", action: connectAddress).buttonStyle(PeacockSecondaryButtonStyle())
        }
        Button { model.connectOverUSB() } label: { Label("Connect over USB", systemImage: "cable.connector") }
            .buttonStyle(PeacockSecondaryButtonStyle())
    }

    private func connectAddress() {
        let parts = address.split(separator: ":")
        guard let host = parts.first, !host.isEmpty else { return }
        let port = parts.count > 1 ? Int(parts[1]) ?? 47123 : 47123
        model.connect(host: String(host), port: port)
    }

    @ViewBuilder private var connected: some View {
        QuickTiles(compact: true)
        if model.callState != nil { CallCard() }
        LiveUpdateCards(limit: 2)
        MediaCard()
        HandoffCard()

        SectionTitle(text: "Recent on phone")
        if model.notifications.isEmpty {
            Text(model.has("NOTIFICATIONS") ? "Nothing yet" : "Allow notification access on the phone to see them here")
                .font(PFont.callout).foregroundStyle(Peacock.muted)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(model.notifications.prefix(3)) { NotificationRow(notification: $0, compact: true) }
            }
            .peacockCard()
        }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Rectangle().fill(Peacock.gold.opacity(0.25)).frame(height: 1)
            HStack(spacing: 8) {
                Button("Open McAnLink") { AppDelegate.shared?.showMainWindow() }
                    .buttonStyle(PeacockPrimaryButtonStyle())
                if model.phone != nil {
                    Menu {
                        Button("Take a photo") { model.insertFromPhone("photo") }
                        Button("Scan a document") { model.insertFromPhone("document") }
                        Button("Add a sketch") { model.insertFromPhone("sketch") }
                        Divider()
                        Button("Send Mac clipboard to phone") { model.pasteMacClipboardToPhone() }
                        Picker("Share the clipboard", selection: Binding(get: { model.settings.clipboardMode }, set: { model.setClipboardMode($0) })) {
                            ForEach(ClipboardMode.allCases) { Label($0.label, systemImage: $0.symbol).tag($0) }
                        }
                        Button("Show phone screen") { AppDelegate.shared?.showMainWindow(section: .screen) }
                    } label: { Image(systemName: "plus.circle") }
                        .menuStyle(.borderlessButton).fixedSize()
                        .help("Insert from phone")
                }
                Spacer()
                if model.phone != nil {
                    Button("Disconnect") { model.disconnect() }.buttonStyle(.borderless).foregroundStyle(Peacock.goldLight)
                }
                Button { AppDelegate.shared?.showSettingsWindow() } label: { Image(systemName: "gearshape") }
                    .buttonStyle(.borderless).foregroundStyle(Peacock.goldLight).help("Settings").accessibilityLabel("Settings")
                Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }
                    .buttonStyle(.borderless).foregroundStyle(Peacock.goldLight).help("Quit McAnLink").accessibilityLabel("Quit McAnLink")
            }
        }
    }
}


// MARK: - Phone controls shared by the menu bar panel and the Home pane

extension AppModel {
    var statusLine: String {
        var parts: [String] = []
        let s = phoneStatus
        if s.charging { parts.append("Charging") }
        if !s.network.isEmpty { parts.append(s.network) }
        if s.signal >= 0 { parts.append("\(s.signal) of 4 bars") }
        if s.doNotDisturb { parts.append("Do Not Disturb") }
        else if s.ringer != "normal" { parts.append(s.ringer.capitalized) }
        return parts.isEmpty ? "Connected" : parts.joined(separator: " · ")
    }
}

struct QuickTiles: View {
    @EnvironmentObject private var model: AppModel
    let compact: Bool
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: compact ? 8 : 12), count: 4), spacing: 8) {
            Tile(title: model.phoneStatus.doNotDisturb ? "Silenced" : "Silence", symbol: "moon.fill",
                 on: model.phoneStatus.doNotDisturb, enabled: model.has("FOCUS_SYNC")) {
                model.setPhoneDND(!model.phoneStatus.doNotDisturb)
            }
            Tile(title: "Hotspot", symbol: "personalhotspot", enabled: model.hotspot != nil) { model.joinHotspot() }
            Tile(title: "Ring phone", symbol: "bell.and.waves.left.and.right") { model.ringPhone() }
            Tile(title: "Send tab", symbol: "arrow.up.forward.app", enabled: model.has("HANDOFF")) { model.sendCurrentTabToPhone() }
        }
    }
}

struct CallCard: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        if let call = model.callState {
            HStack(spacing: 10) {
                Image(systemName: call.state == "ringing" ? "phone.arrow.down.left" : "phone.fill").foregroundStyle(Peacock.goldLight)
                VStack(alignment: .leading) {
                    Text(call.state == "ringing" ? "Incoming call" : "On a call").font(PFont.caption).foregroundStyle(Peacock.muted)
                    Text(call.name.isEmpty ? call.number : call.name).font(PFont.callout.weight(.semibold))
                }
                Spacer()
                if call.state == "ringing" { Button("Answer") { model.answerCall() }.buttonStyle(PeacockPrimaryButtonStyle()) }
                Button("End") { model.endCall() }.buttonStyle(PeacockSecondaryButtonStyle())
            }
            .peacockCard()
        }
    }
}

struct LiveUpdateCards: View {
    @EnvironmentObject private var model: AppModel
    var limit = 10
    var body: some View {
        ForEach(model.liveUpdates.prefix(limit)) { u in
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(u.title.isEmpty ? u.app : u.title).font(.system(.callout, design: .serif).weight(.semibold))
                    Spacer()
                    if !u.short.isEmpty { Text(u.short).font(PFont.caption.weight(.semibold)).foregroundStyle(Peacock.orangeText) }
                }
                if u.progress >= 0 {
                    ProgressView(value: Double(u.progress), total: 100).tint(Peacock.orange)
                }
                if !u.text.isEmpty { Text(u.text).font(PFont.caption).foregroundStyle(Peacock.muted).lineLimit(2) }
            }
            .peacockCard()
        }
    }
}

struct MediaCard: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        if let media = model.phoneStatus.media {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 8).fill(Peacock.hero).frame(width: 38, height: 38)
                    .overlay(Peacock.FeatherEye().frame(height: 24))
                VStack(alignment: .leading, spacing: 1) {
                    Text(media.title).font(PFont.callout.weight(.semibold)).lineLimit(1)
                    Text([media.artist, media.app].filter { !$0.isEmpty }.joined(separator: " · ")).font(PFont.caption).foregroundStyle(Peacock.muted).lineLimit(1)
                }
                Spacer()
                Button { model.media("previous") } label: { Image(systemName: "backward.fill") }.buttonStyle(.borderless)
                Button { model.media("play_pause") } label: {
                    Image(systemName: media.playing ? "pause.fill" : "play.fill").foregroundStyle(Peacock.onOrange)
                        .frame(width: 28, height: 28).background(Peacock.action, in: Circle())
                }.buttonStyle(.plain)
                Button { model.media("next") } label: { Image(systemName: "forward.fill") }.buttonStyle(.borderless)
            }
            .peacockCard()
        }
    }
}

struct HandoffCard: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        if let h = model.lastHandoff {
            Button { NSWorkspace.shared.open(h.url) } label: {
                HStack {
                    Image(systemName: "arrow.right.circle.fill").foregroundStyle(Peacock.goldLight)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Continue from phone").font(PFont.caption).foregroundStyle(Peacock.muted)
                        Text(h.title).font(PFont.callout).lineLimit(1)
                    }
                    Spacer()
                }
            }
            .buttonStyle(.plain)
            .peacockCard()
        }
    }
}

// MARK: - Main window

enum Section: String, CaseIterable, Identifiable {
    case home = "Home"
    case notifications = "Notifications"
    case messages = "Messages"
    case contacts = "Contacts"
    case calls = "Calls"
    case photos = "Photos"
    case files = "Files"
    case clipboard = "Clipboard"
    case screen = "Phone screen"
    case apps = "Apps"
    case settings = "Settings"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .notifications: "bell"
        case .messages: "message"
        case .contacts: "person.crop.circle"
        case .calls: "phone"
        case .photos: "photo.on.rectangle"
        case .files: "folder"
        case .clipboard: "doc.on.clipboard"
        case .screen: "iphone.gen3"
        case .apps: "square.grid.2x2"
        case .home: "house"
        case .settings: "gearshape"
        }
    }
}

final class Navigation: ObservableObject {
    @Published var selection: Section? = .home
    /// A number to start a new message to (from Contacts).
    @Published var composeTo: String?
}

struct MainWindow: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        NavigationSplitView {
            SidebarColumn()
        } detail: {
            DetailColumn()
        }
        .navigationTitle("McAnLink")
        .foregroundStyle(Peacock.ivory)
        .tint(Peacock.orange)
        .font(PFont.body)
    }
}

/// The sidebar: phone header, sections, Settings at the bottom.
struct SidebarColumn: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var nav: Navigation

    var body: some View {
        // Custom rows instead of a List so the selection uses the peacock
        // highlight rather than the system's blue accent.
        // The header and Settings sit in a plain VStack around the ScrollView,
        // not in its safeAreaInsets: a ScrollView that starts under the
        // transparent title bar had its top inset applied twice when drawn, so
        // the rows appeared ~160 pt below where hover and clicks hit them.
        VStack(spacing: 0) {
            PhoneHeader().padding(12)
            ScrollView {
                VStack(spacing: 3) {
                    ForEach(Section.allCases.filter { $0 != .settings }) { section in
                        SidebarRow(section: section, selected: (nav.selection ?? .home) == section,
                                   badge: section == .notifications ? model.notifications.count : 0) {
                            nav.selection = section
                        }
                    }
                }
                .padding(.horizontal, 10)
            }
            SidebarRow(section: .settings, selected: nav.selection == .settings, badge: 0) { nav.selection = .settings }
                .padding(.horizontal, 10).padding(.bottom, 12)
        }
        .background(Peacock.sidebar)
        .navigationSplitViewColumnWidth(min: 230, ideal: 248)
    }
}

/// The selected pane with the window's backdrop, call card and toasts.
struct DetailColumn: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var nav: Navigation

    var body: some View {
        Group {
            if nav.selection == .settings {
                VStack(spacing: 0) {
                    PaneHeader(title: "Settings") { EmptyView() }
                    SettingsView(embedded: true)
                }
            } else if model.phone == nil {
                ConnectPane()
            } else {
            switch nav.selection ?? .home {
            case .home: HomePane()
            case .settings: EmptyView()
            case .notifications: NotificationsPane()
            case .messages: MessagesPane()
            case .contacts: ContactsPane()
            case .calls: CallsPane()
            case .photos: PhotosPane()
            case .files: FilesPane()
            case .clipboard: ClipboardPane()
            case .screen: ScreenPane()
            case .apps: AppsPane()
            }
            }
        }
        // minWidth/minHeight 0: no pane may set the window's minimum. The window
        // can't grow to fit (sizingOptions = []), so a pane's large minimum made
        // the split view clip the whole layout, sidebar included.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
        .background(
            ZStack {
                Peacock.midnight
                RadialGradient(colors: [Peacock.teal.opacity(0.28), .clear], center: .topTrailing, startRadius: 0, endRadius: 520)
                RadialGradient(colors: [Peacock.orange.opacity(0.12), .clear], center: .bottomLeading, startRadius: 0, endRadius: 460)
            }
            .ignoresSafeArea()
        )
        .overlay(alignment: .top) {
            if model.callState != nil, nav.selection != .home {
                CallCard().frame(maxWidth: 520).padding(.top, 12)
            }
        }
        .overlay(alignment: .bottom) {
            if let toast = model.toast {
                Text(toast).font(PFont.callout.weight(.semibold)).foregroundStyle(Peacock.onOrange)
                    .padding(.horizontal, 14).padding(.vertical, 8).background(Peacock.action, in: Capsule())
                    .padding(.bottom, 16)
            }
        }
        
    }
}

struct SidebarRow: View {
    let section: Section
    let selected: Bool
    let badge: Int
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: section.symbol).frame(width: 18)
                    .foregroundStyle(selected ? Peacock.orangeText : Peacock.muted)
                Text(section.rawValue).font(PFont.body.weight(selected ? .semibold : .regular))
                Spacer()
                if badge > 0 {
                    Text("\(badge)").font(PFont.caption2.weight(.bold)).foregroundStyle(Peacock.onOrange)
                        .padding(.horizontal, 6).padding(.vertical, 1).background(Peacock.orange, in: Capsule())
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 40)
            .contentShape(Rectangle())
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 9)
                        .fill(LinearGradient(colors: [Peacock.orange.opacity(0.26), Peacock.orange.opacity(0.05)], startPoint: .leading, endPoint: .trailing))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Peacock.orange.opacity(0.45)))
                } else if hovering {
                    RoundedRectangle(cornerRadius: 9).fill(Peacock.ivory.opacity(0.05))
                }
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Peacock.ivory)
        .onHover { hovering = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct PhoneHeader: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        HStack(spacing: 10) {
            if model.phone != nil { BatteryRing(percent: model.phoneStatus.battery, charging: model.phoneStatus.charging) }
            else { Peacock.FeatherEye().frame(height: 28) }
            VStack(alignment: .leading, spacing: 2) {
                Text(model.phone?.name ?? "No phone").font(.system(.headline, design: .serif))
                Text(model.status).font(PFont.caption).foregroundStyle(Peacock.muted).lineLimit(2)
            }
            Spacer()
        }
        .padding(10)
        .background(LinearGradient(colors: [Peacock.teal.opacity(0.3), Peacock.blue.opacity(0.2)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Peacock.gold.opacity(0.4)))
    }
}

/// Shown in panes that need a connected phone or a feature switch.
struct Unavailable: View {
    let title: String
    let symbol: String
    let message: String
    var body: some View {
        ContentUnavailableView(title, systemImage: symbol, description: Text(message))
    }
}

struct PaneHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: Trailing
    var body: some View {
        HStack {
            Text(title).font(.system(size: 26, weight: .semibold, design: .serif))
            Spacer()
            trailing
        }
        .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 8)
    }
}

// MARK: Notifications

struct NotificationsPane: View {
    @EnvironmentObject private var model: AppModel
    @State private var replies: [String: String] = [:]

    var body: some View {
        if model.phone == nil {
            Unavailable(title: "Connect a phone", symbol: "bell", message: "Pick your phone in the main window or the menu bar.")
        } else if model.notifications.isEmpty {
            Unavailable(title: "No notifications", symbol: "bell",
                        message: model.has("NOTIFICATIONS") ? "Notifications from the phone appear here as they arrive." : "Allow notification access on the phone: McAnLink › Settings › Permissions.")
        } else {
            VStack(spacing: 0) {
                PaneHeader(title: "Notifications") { EmptyView() }
                if model.notifications.contains(where: \.sensitiveRedacted) {
                    HStack(spacing: 12) {
                        Image(systemName: "lock.shield").font(PFont.title2).foregroundStyle(Peacock.goldLight)
                        Text("Android 15 and later hide one-time codes from companion apps. Connect the phone over USB or wireless debugging and set it up once to see codes here.")
                            .font(PFont.caption).foregroundStyle(Peacock.ivory.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        Button("Show codes") { model.setUpAutoClipboard() }.buttonStyle(PeacockPrimaryButtonStyle())
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Peacock.blue.opacity(0.45)))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Peacock.gold.opacity(0.4)))
                    .padding(.horizontal, 20).padding(.bottom, 8)
                }
                List(model.notifications) { n in
                    VStack(alignment: .leading, spacing: 8) {
                        NotificationRow(notification: n)
                        HStack(spacing: 8) {
                            if n.actions.contains(where: { $0.acceptsText }) {
                                TextField("Reply", text: Binding(get: { replies[n.id] ?? "" }, set: { replies[n.id] = $0 }))
                                    .textFieldStyle(.roundedBorder)
                                    .onSubmit { sendReply(n) }
                                Button("Send") { sendReply(n) }.buttonStyle(PeacockPrimaryButtonStyle())
                            }
                            ForEach(n.actions.filter { !$0.acceptsText }, id: \.self) { a in
                                Button(a.label) { model.perform(n, action: a) }.buttonStyle(PeacockSecondaryButtonStyle())
                            }
                            Spacer()
                            Button("Dismiss") { model.dismiss(n) }.buttonStyle(.borderless).foregroundStyle(Peacock.goldLight)
                        }
                    }
                    .padding(.vertical, 6)
                    .listRowBackground(Color.clear)
                }
                .scrollContentBackground(.hidden)
            }
        }
    }

    private func sendReply(_ n: MirroredNotification) {
        guard let text = replies[n.id], !text.isEmpty else { return }
        model.reply(n, text: text)
        replies[n.id] = ""
        model.flash("Reply sent")
    }
}

// MARK: Messages

struct MessagesPane: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var nav: Navigation
    @State private var selected: Int64?
    @State private var draft = ""
    @State private var newNumber = ""
    @State private var search = ""

    var body: some View {
        if model.phone == nil {
            Unavailable(title: "Connect a phone", symbol: "message", message: "Pick your phone in the main window or the menu bar.")
        } else if !model.has("SMS") {
            Unavailable(title: "Messages are off", symbol: "message", message: "Turn on Messages in the phone's Settings. It needs the direct build of McAnLink.")
        } else if !model.smsPermission {
            Unavailable(title: "Allow SMS on the phone", symbol: "message", message: "McAnLink › Settings › Permissions › SMS and MMS.")
        } else {
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    PaneHeader(title: "Messages") {
                        Button { selected = -1 } label: { Image(systemName: "square.and.pencil") }.buttonStyle(.borderless).help("New message")
                    }
                    TextField("Search", text: $search).textFieldStyle(.roundedBorder).padding(.horizontal, 16).padding(.bottom, 8)
                    List(filtered, selection: $selected) { c in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(c.name).font(PFont.callout.weight(c.unread > 0 ? .bold : .semibold)).lineLimit(1)
                                Spacer()
                                Text(c.updated, style: .relative).font(PFont.caption2).foregroundStyle(Peacock.muted)
                            }
                            Text(c.snippet).font(PFont.caption).foregroundStyle(Peacock.muted).lineLimit(2)
                        }
                        .padding(.vertical, 3)
                        .tag(c.id)
                    }
                    .scrollContentBackground(.hidden)
                }
                .frame(width: 300)
                .background(Peacock.surface.opacity(0.6))
                Rectangle().fill(Peacock.gold.opacity(0.2)).frame(width: 1)
                // Always fill the rest, so the list stays on the left whether or not a thread is open.
                thread.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .onAppear {
                model.requestConversations()
                if let n = nav.composeTo, !n.isEmpty {
                    nav.composeTo = nil
                    let digits = n.filter(\.isNumber).suffix(9)
                    if let c = model.conversations.first(where: { $0.addresses.contains { $0.filter(\.isNumber).hasSuffix(digits) } }) {
                        selected = c.id
                    } else { newNumber = n; selected = -1 }
                }
            }
            .onChange(of: selected) { _, id in if let id, id > 0 { model.requestThread(id) } }
        }
    }

    private var filtered: [Conversation] {
        search.isEmpty ? model.conversations : model.conversations.filter {
            $0.name.localizedCaseInsensitiveContains(search) || $0.snippet.localizedCaseInsensitiveContains(search)
        }
    }

    @ViewBuilder private var thread: some View {
        if let id = selected {
            let convo = model.conversations.first { $0.id == id }
            VStack(spacing: 0) {
                HStack {
                    if id == -1 {
                        TextField("To: phone number", text: $newNumber).textFieldStyle(.roundedBorder)
                    } else {
                        Text(convo?.name ?? "").font(.system(.title3, design: .serif).weight(.semibold))
                        Spacer()
                        if let number = convo?.addresses.first, model.has("CALLS") {
                            Button { model.dial(number) } label: { Label("Call", systemImage: "phone") }.buttonStyle(PeacockSecondaryButtonStyle())
                        }
                    }
                }
                .padding(14)
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(model.threads[id] ?? []) { m in
                                HStack {
                                    if m.outgoing { Spacer(minLength: 60) }
                                    Text(m.body).textSelection(.enabled)
                                        .foregroundStyle(m.outgoing ? Peacock.onHero : Peacock.ivory)
                                        .padding(.horizontal, 12).padding(.vertical, 8)
                                        .background {
                                            if m.outgoing { RoundedRectangle(cornerRadius: 16).fill(Peacock.hero) }
                                            else { RoundedRectangle(cornerRadius: 16).fill(Peacock.surfaceHigh) }
                                        }
                                        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(m.outgoing ? Peacock.gold.opacity(0.45) : .clear))
                                        .help(m.date.formatted())
                                    if !m.outgoing { Spacer(minLength: 60) }
                                }
                                .id(m.id)
                            }
                        }
                        .padding(14)
                    }
                    .onChange(of: model.threads[id]?.count) { _, _ in
                        if let last = model.threads[id]?.last { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
                if let error = model.smsError { Text(error).font(PFont.caption).foregroundStyle(Peacock.orangeText) }
                HStack(spacing: 8) {
                    TextField("Message (SMS)", text: $draft, axis: .vertical).textFieldStyle(.roundedBorder).lineLimit(1...4)
                        .onSubmit(send)
                    Button("Send", action: send).buttonStyle(PeacockPrimaryButtonStyle()).keyboardShortcut(.return, modifiers: .command)
                }
                .padding(14)
            }
        } else {
            Unavailable(title: "Choose a conversation", symbol: "message", message: "Or start a new one with the pencil button.")
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let id = selected else { return }
        let to = id == -1 ? [newNumber] : (model.conversations.first { $0.id == id }?.addresses ?? [])
        guard !to.isEmpty, !(to.first ?? "").isEmpty else { return }
        model.sendSMS(to: to, body: text)
        draft = ""
        if id > 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { model.requestThread(id) } }
    }
}

// MARK: Calls

struct CallsPane: View {
    @EnvironmentObject private var model: AppModel
    @State private var number = ""

    var body: some View {
        if model.phone == nil {
            Unavailable(title: "Connect a phone", symbol: "phone", message: "Pick your phone in the main window or the menu bar.")
        } else if !model.has("CALLS") {
            Unavailable(title: "Calls are off", symbol: "phone", message: "Turn on Calls in the phone's Settings and allow Phone and call log.")
        } else {
            VStack(alignment: .leading, spacing: 12) {
                PaneHeader(title: "Calls") { EmptyView() }
                if let call = model.callState {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(call.state == "ringing" ? "Incoming call" : "On a call").foregroundStyle(Peacock.muted)
                            Text(call.name.isEmpty ? call.number : call.name).font(.system(.title2, design: .serif).weight(.semibold))
                        }
                        Spacer()
                        if call.state == "ringing" { Button("Answer") { model.answerCall() }.buttonStyle(PeacockPrimaryButtonStyle()) }
                        Button("End call") { model.endCall() }.buttonStyle(PeacockSecondaryButtonStyle())
                    }
                    .peacockCard().padding(.horizontal, 20)
                    Text("The call's audio stays on the phone. Pair the phone with this Mac over Bluetooth to hear it here.")
                        .font(PFont.caption).foregroundStyle(Peacock.muted).padding(.horizontal, 20)
                }
                HStack(spacing: 8) {
                    TextField("Number to call", text: $number).textFieldStyle(.roundedBorder).onSubmit { model.dial(number) }
                    Button { model.dial(number) } label: { Label("Call", systemImage: "phone.fill") }.buttonStyle(PeacockPrimaryButtonStyle())
                }
                .padding(.horizontal, 20)
                SectionTitle(text: "Recent calls").padding(.horizontal, 20)
                List(model.callLog) { c in
                    HStack {
                        Image(systemName: c.type == "missed" ? "phone.down" : c.type == "outgoing" ? "phone.arrow.up.right" : "phone.arrow.down.left")
                            .foregroundStyle(c.type == "missed" ? Peacock.orangeText : Peacock.goldLight)
                        VStack(alignment: .leading) {
                            Text(c.name.isEmpty ? c.number : c.name).font(PFont.callout.weight(.semibold))
                            Text("\(c.type.capitalized) · \(c.date.formatted(date: .abbreviated, time: .shortened))").font(PFont.caption).foregroundStyle(Peacock.muted)
                        }
                        Spacer()
                        Button { model.dial(c.number) } label: { Image(systemName: "phone") }.buttonStyle(.borderless).help("Call back")
                    }
                    .listRowBackground(Color.clear)
                }
                .scrollContentBackground(.hidden)
            }
            .onAppear { model.requestCallLog() }
        }
    }
}

// MARK: Photos

/// Shown over a phone view while files are dragged onto it.
struct DropHint: View {
    let text: String
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16).fill(Peacock.blue.opacity(0.55))
            RoundedRectangle(cornerRadius: 16).strokeBorder(Peacock.orange, style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
            Label(text, systemImage: "arrow.down.to.line.circle.fill")
                .font(PFont.title3.weight(.semibold)).foregroundStyle(Peacock.ivory)
                .padding(.horizontal, 18).padding(.vertical, 10)
                .background(Capsule().fill(Peacock.midnight.opacity(0.85)))
                .overlay(Capsule().strokeBorder(Peacock.gold.opacity(0.6)))
        }
        .padding(8)
        .allowsHitTesting(false)
    }
}

// MARK: Files

struct FilesPane: View {
    @EnvironmentObject private var model: AppModel
    @State private var targeted = false
    @State private var selection: Set<String>
    @State private var previewPath: String?
    @State private var confirmDelete: [String]?

    init(selection: Set<String> = [], preview: String? = nil) {
        _selection = State(initialValue: selection)
        _previewPath = State(initialValue: preview)
    }

    private var previewFile: PhoneFile? {
        previewPath.flatMap { p in model.phoneFiles.first { $0.path == p && !$0.isDirectory } }
    }

    var body: some View {
        if model.phone == nil {
            Unavailable(title: "Connect a phone", symbol: "folder", message: "Pick your phone in the main window or the menu bar.")
        } else {
            VStack(spacing: 0) {
                PaneHeader(title: "Files") {
                    Button("Open Downloads › McAnLink") { NSWorkspace.shared.open(TransferManager.folder) }.buttonStyle(PeacockSecondaryButtonStyle())
                }
                // The right column is the preview while a file is open, the
                // send area otherwise; its width follows the drag handle.
                ResizableSidePane(widthKey: "filesSideWidth", defaultWidth: 360, showSide: true) {
                    PhoneBrowser(selection: $selection, previewPath: $previewPath, confirmDelete: $confirmDelete)
                        .frame(minWidth: 340, maxWidth: .infinity, maxHeight: .infinity)
                        .padding(.trailing, 6)
                } side: {
                    Group {
                        if let f = previewFile {
                            PreviewPane(
                                item: model.previewItem(f), cache: model.previews,
                                load: { model.loadPreview(f) },
                                onDownload: { model.download(model.previewItem(f)) { model.fetchPhoneFile(f) } },
                                onDelete: model.canDelete ? { confirmDelete = [f.path] } : nil,
                                onClose: { previewPath = nil })
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Peacock.gold.opacity(0.35)))
                        } else {
                            sendColumn
                        }
                    }
                    .padding(.leading, 6)
                }
                .padding(.horizontal, 20).padding(.bottom, 16)
            }
            .onChange(of: model.phoneFolder) { _, _ in selection = []; previewPath = nil }
            .alert(deleteTitle, isPresented: Binding(get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } })) {
                Button("Delete", role: .destructive) {
                    if let paths = confirmDelete {
                        model.deletePhoneFiles(paths)
                        selection.subtract(paths)
                        if let p = previewPath, paths.contains(p) { previewPath = nil }
                    }
                    confirmDelete = nil
                }
                Button("Cancel", role: .cancel) { confirmDelete = nil }
            } message: {
                Text(deleteMessage)
            }
        }
    }

    private var deleteTitle: String {
        let paths = confirmDelete ?? []
        if paths.count == 1, let name = paths.first?.split(separator: "/").last { return "Delete \u{201C}\(name)\u{201D} from the phone?" }
        return "Delete \(paths.count) items from the phone?"
    }

    private var deleteMessage: String {
        let folders = (confirmDelete ?? []).filter { p in model.phoneFiles.first { $0.path == p }?.isDirectory == true }.count
        return (folders > 0 ? "Folders are deleted with everything in them. " : "") + "This can't be undone."
    }

    private var sendColumn: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 10) {
                Image(systemName: "tray.and.arrow.up").font(.system(size: 28)).foregroundStyle(Peacock.goldLight)
                Text("Drop files to send to the phone").font(PFont.headline).multilineTextAlignment(.center)
                Text("Here they go to Download › McAnLink. Drop on the phone's folder list to put them in that folder, and drag files from it to Finder.")
                    .font(PFont.caption).foregroundStyle(Peacock.muted).multilineTextAlignment(.center)
                Button("Choose files…", action: choose).buttonStyle(PeacockPrimaryButtonStyle())
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 170)
            .background(RoundedRectangle(cornerRadius: 16).fill(Peacock.gold.opacity(targeted ? 0.14 : 0.05)))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Peacock.gold.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
            .onDrop(of: [.fileURL], isTargeted: $targeted) { model.dropToPhone($0, to: .downloads) }
            SectionTitle(text: "Transfers")
            if model.transfers.items.isEmpty {
                Text("Files you download from the phone land in Downloads › McAnLink.").font(PFont.caption).foregroundStyle(Peacock.muted)
            }
            List(model.transfers.items) { t in
                HStack {
                    Image(systemName: t.incoming ? "arrow.down.circle" : "arrow.up.circle").foregroundStyle(Peacock.goldLight)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(t.name).font(PFont.callout).lineLimit(1)
                        if let e = t.error { Text(e).font(PFont.caption).foregroundStyle(Peacock.orangeText) }
                        else if !t.finished { ProgressView(value: t.progress).tint(Peacock.orange) }
                        else { Text(t.incoming ? "Received" : "Sent").font(PFont.caption).foregroundStyle(Peacock.muted) }
                    }
                    Spacer()
                    if t.incoming, t.finished, let url = t.url {
                        Button("Show") { NSWorkspace.shared.activateFileViewerSelecting([url]) }.buttonStyle(.borderless)
                    }
                }
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
        }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK { model.sendFiles(panel.urls) }
    }
}

/// Folders and files on the phone's shared storage; click a folder to open it,
/// a file to download it to Downloads › McAnLink.
struct PhoneBrowser: View {
    @EnvironmentObject private var model: AppModel
    @Binding var selection: Set<String>
    @Binding var previewPath: String?
    @Binding var confirmDelete: [String]?
    @State private var loaded = false
    @State private var targeted = false
    @State private var targetedRow: String?
    /// Where a ⇧-click range starts.
    @State private var anchor: String?

    private var canBrowse: Bool { model.has("BROWSE_FILES") && model.phoneFilesError == nil }
    private var folderName: String { model.phoneFolder.split(separator: "/").last.map(String.init) ?? "Phone storage" }

    private var crumbs: [(name: String, path: String)] {
        var out: [(String, String)] = [("Phone", "")]
        var acc = ""
        for part in model.phoneFolder.split(separator: "/") {
            acc = acc.isEmpty ? String(part) : acc + "/" + part
            out.append((String(part), acc))
        }
        return out
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 4) {
                ForEach(Array(crumbs.enumerated()), id: \.offset) { i, c in
                    if i > 0 { Image(systemName: "chevron.right").font(PFont.caption2).foregroundStyle(Peacock.muted) }
                    Button(c.name) { model.openPhoneFolder(c.path) }
                        .buttonStyle(.plain)
                        .font(PFont.callout.weight(i == crumbs.count - 1 ? .semibold : .regular))
                        .foregroundStyle(i == crumbs.count - 1 ? Peacock.ivory : Peacock.goldLight)
                }
                Spacer()
                if model.phoneFilesLoading { ProgressView().controlSize(.small) }
                Button { model.openPhoneFolder(model.phoneFolder) } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.borderless).foregroundStyle(Peacock.goldLight).help("Refresh")
            }
            .padding(.horizontal, 12).padding(.top, 10)

            Group {
                if !model.has("BROWSE_FILES") {
                    note("folder.badge.questionmark", "Browsing isn't available",
                         "Turn on Photos and files in the phone's Settings. Browsing the phone needs the direct build of the phone app.")
                } else if model.phoneFilesError == "no_access" {
                    VStack(spacing: 12) {
                        note("lock.doc", "Allow All files access on the phone",
                             "Android lets an app browse your storage only with All files access. It's in the phone's Settings › Permissions.")
                        Button("Set up on phone") { model.openFilesSetupOnPhone() }.buttonStyle(PeacockPrimaryButtonStyle())
                        Button("Try again") { model.openPhoneFolder(model.phoneFolder) }.buttonStyle(PeacockSecondaryButtonStyle())
                    }
                } else if model.phoneFiles.isEmpty && !model.phoneFilesLoading {
                    note("folder", model.phoneFilesError == "not_found" ? "Folder not found" : "Empty folder", "")
                } else {
                    List(model.phoneFiles) { f in
                        HStack(spacing: 10) {
                            Image(systemName: f.isDirectory ? "folder.fill" : icon(for: f.name))
                                .foregroundStyle(f.isDirectory ? Peacock.goldLight : Peacock.tealText).frame(width: 20)
                            Text(f.name).lineLimit(1)
                            Spacer()
                            Text(f.isDirectory ? "\(f.size) items" : ByteCountFormatter.string(fromByteCount: f.size, countStyle: .file))
                                .font(PFont.caption.monospacedDigit()).foregroundStyle(Peacock.muted)
                            Text(f.modified.formatted(date: .abbreviated, time: .omitted))
                                .font(PFont.caption).foregroundStyle(Peacock.muted).frame(width: 90, alignment: .trailing)
                            Image(systemName: f.isDirectory ? "chevron.right" : "eye")
                                .foregroundStyle(f.isDirectory ? Peacock.muted : Peacock.tealText)
                        }
                        .padding(.vertical, 2).padding(.horizontal, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(rowFill(f)))
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(previewPath == f.path ? Peacock.tealText.opacity(0.8) : .clear))
                        .contentShape(Rectangle())
                        .overlay {
                            if f.isDirectory {
                                Color.clear.contentShape(Rectangle())
                                    .gesture(TapGesture(count: 2).onEnded { model.openPhoneFolder(f.path) }
                                        .exclusively(before: TapGesture().onEnded { click(f) }))
                                    .help("Double-click to open, click to select, or drop files on it")
                                    .onDrop(of: [.fileURL], isTargeted: Binding(
                                        get: { targetedRow == f.path },
                                        set: { targetedRow = $0 ? f.path : (targetedRow == f.path ? nil : targetedRow) })
                                    ) { model.dropToPhone($0, to: .folder(f.path)) }
                            } else {
                                PhoneDragSource(
                                    name: f.name,
                                    tooltip: "Click to preview, ⌘-click or ⇧-click to select several, drag to Finder",
                                    fetch: { [model] in await model.pullPhoneFile(f.path) },
                                    onClick: { click(f) })
                            }
                        }
                        .listRowBackground(Color.clear)
                    }
                    .scrollContentBackground(.hidden)
                    .onDeleteCommand { if model.canDelete, !selection.isEmpty { confirmDelete = Array(selection) } }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if !selection.isEmpty { selectionBar }
        }
        .background(RoundedRectangle(cornerRadius: 16).fill(LinearGradient(colors: [Peacock.teal.opacity(0.18), Peacock.blue.opacity(0.14)], startPoint: .topLeading, endPoint: .bottomTrailing)))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Peacock.gold.opacity(0.35)))
        .overlay { if targeted && targetedRow == nil { DropHint(text: canBrowse ? "Put in \(folderName)" : "Send to Download › McAnLink") } }
        .onDrop(of: [.fileURL], isTargeted: $targeted) {
            model.dropToPhone($0, to: canBrowse ? .folder(model.phoneFolder) : .downloads)
        }
        .onAppear { if !loaded { loaded = true; model.openPhoneFolder(model.phoneFolder) } }
    }

    private func note(_ symbol: String, _ title: String, _ message: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 30)).foregroundStyle(Peacock.goldLight)
            Text(title).font(PFont.headline)
            if !message.isEmpty { Text(message).font(PFont.caption).foregroundStyle(Peacock.muted).multilineTextAlignment(.center).frame(maxWidth: 340) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(20)
    }

    private func rowFill(_ f: PhoneFile) -> Color {
        if targetedRow == f.path { return Peacock.orange.opacity(0.25) }
        return selection.contains(f.path) ? Peacock.teal.opacity(0.45) : .clear
    }

    /// A click selects and previews; ⌘-click adds or removes; ⇧-click selects a range.
    private func click(_ f: PhoneFile) {
        let flags = NSEvent.modifierFlags
        if flags.contains(.shift), let a = anchor,
           let i = model.phoneFiles.firstIndex(where: { $0.path == a }),
           let j = model.phoneFiles.firstIndex(where: { $0.path == f.path }) {
            selection = Set(model.phoneFiles[min(i, j)...max(i, j)].map(\.path))
        } else if flags.contains(.command) {
            if selection.contains(f.path) { selection.remove(f.path) } else { selection.insert(f.path) }
            anchor = f.path
        } else {
            selection = [f.path]
            anchor = f.path
            if !f.isDirectory { previewPath = f.path }
        }
    }

    private var selectionBar: some View {
        let picked = model.phoneFiles.filter { selection.contains($0.path) }
        let files = picked.filter { !$0.isDirectory }
        let bytes = files.reduce(Int64(0)) { $0 + $1.size }
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text("\(picked.count) selected").font(PFont.headline)
                if bytes > 0 {
                    Text(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)).font(PFont.caption.monospacedDigit()).foregroundStyle(Peacock.onHero.opacity(0.8))
                }
            }
            Spacer(minLength: 6)
            Button("Clear") { selection = [] }.buttonStyle(PeacockSecondaryButtonStyle())
            if model.canDelete {
                Button(role: .destructive) { confirmDelete = picked.map(\.path) } label: { Label("Delete", systemImage: "trash") }
                    .buttonStyle(PeacockSecondaryButtonStyle()).help("Delete from the phone (⌫)")
            }
            if !files.isEmpty {
                Button { files.forEach { model.fetchPhoneFile($0) } } label: { Label("Download", systemImage: "arrow.down.circle") }
                    .buttonStyle(PeacockPrimaryButtonStyle()).help("Save to Downloads › McAnLink")
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(LinearGradient(colors: [Peacock.teal.opacity(0.96), Peacock.blue.opacity(0.97)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Peacock.gold.opacity(0.6)))
        .foregroundStyle(Peacock.onHero)
        .padding(.horizontal, 10).padding(.bottom, 10)
    }

    private func icon(for name: String) -> String {
        switch (name as NSString).pathExtension.lowercased() {
        case "jpg", "jpeg", "png", "heic", "gif", "webp": "photo"
        case "mp4", "mov", "mkv", "3gp": "film"
        case "mp3", "m4a", "wav", "ogg", "aac", "flac": "music.note"
        case "pdf": "doc.richtext"
        case "zip", "rar", "7z", "apk": "archivebox"
        case "txt", "md", "doc", "docx", "rtf": "doc.text"
        default: "doc"
        }
    }
}

// MARK: Phone screen

/// Shown under the phone screen while the phone's accessibility service is off.
struct ControlOffBanner: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "hand.tap").font(PFont.title2).foregroundStyle(Peacock.orangeText)
            VStack(alignment: .leading, spacing: 3) {
                Text("Control is off on the phone").font(PFont.headline)
                Text("Viewing works. To tap and type from this Mac, turn on McAnLink control on the phone (Accessibility). Phones that block it need App info › ⋮ › Allow restricted settings first.")
                    .font(PFont.caption).foregroundStyle(Peacock.muted).lineLimit(4)
            }
            Spacer(minLength: 8)
            Button("Set up on phone") { model.openControlSetupOnPhone() }.buttonStyle(PeacockPrimaryButtonStyle())
        }
        .peacockCard()
        .frame(maxWidth: 520)
    }
}

/// The live phone screen with its controls; used by Phone screen and Apps.
/// Only one is on screen at a time, since they share the renderer's layer.
struct LivePhoneScreen: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        VStack(spacing: 10) {
            // Sized from the space it is given, never from the phone's shape:
            // an aspect-fit view here once demanded ~1,750 pt and grew the
            // window past the display, hiding the sidebar and Stop button.
            GeometryReader { geo in
                let fitted = Self.fit(model.screenSize, in: geo.size)
                    PhoneScreenView(renderer: model.renderer, videoSize: model.screenSize, onInput: { model.sendInput($0) },
                                    onEscape: { model.stopScreen() })
                        .frame(width: fitted.width, height: fitted.height)
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Peacock.gold.opacity(0.5)))
                        .overlay {
                            if let paused = model.screenPausedMessage, !model.screenActive {
                                VStack(spacing: 10) {
                                    Image(systemName: "lock.fill").font(PFont.title).foregroundStyle(Peacock.goldLight)
                                    Text("Sharing paused").font(PFont.headline)
                                    Text(paused).font(PFont.callout).multilineTextAlignment(.center).foregroundStyle(Peacock.muted)
                                    HStack(spacing: 10) {
                                        Button("Wake phone") { model.wakePhone() }.buttonStyle(PeacockSecondaryButtonStyle())
                                        Button("Resume sharing") { model.startScreen() }.buttonStyle(PeacockPrimaryButtonStyle())
                                    }
                                }
                                .foregroundStyle(Peacock.ivory)
                                .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).background(Peacock.midnight.opacity(0.85))
                            } else if !model.screenActive {
                                VStack(spacing: 10) {
                                    ProgressView()
                                    if model.screenViaAdb {
                                        Text("Connecting over adb…").font(PFont.callout).foregroundStyle(Peacock.ivory)
                                    } else {
                                        Text("Tap Start on the phone to share its screen").font(PFont.callout).foregroundStyle(Peacock.ivory)
                                        Button("Ask the phone again") { model.startScreen() }.buttonStyle(PeacockSecondaryButtonStyle())
                                    }
                                }
                            } else if !model.screenDisplayOn {
                                Button { model.wakePhone() } label: {
                                    VStack(spacing: 10) {
                                        Image(systemName: "moon.zzz.fill").font(PFont.title).foregroundStyle(Peacock.goldLight)
                                        Text("The phone's screen is off").font(PFont.headline)
                                        Text("Sharing is still on. Click to wake the phone.").font(PFont.callout).foregroundStyle(Peacock.muted)
                                    }
                                    .foregroundStyle(Peacock.ivory)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .background(Peacock.midnight.opacity(0.8))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(minWidth: 160, minHeight: 200)
                    if model.cameraOpen {
                        HStack(spacing: 10) {
                            Button { model.capturePhoto() } label: { Label("Capture", systemImage: "camera.shutter.button") }
                                .buttonStyle(PeacockPrimaryButtonStyle()).keyboardShortcut(.space, modifiers: [])
                            stopButton
                        }
                        Text("Point the phone, then Capture (or press Space). The photo is copied and saved to Downloads/McAnLink.")
                            .font(PFont.caption).foregroundStyle(Peacock.muted).multilineTextAlignment(.center)
                    } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) { navRow; stopButton }
                        VStack(spacing: 8) { HStack(spacing: 8) { navRow }; stopButton }
                    }
                    }
                    if model.cameraOpen {
                        EmptyView()
                    } else if model.has("INPUT") || model.screenViaAdb {
                        Text("Click to tap, drag to swipe, scroll to scroll, type to enter text. Right-click is Back; Esc closes.")
                            .font(PFont.caption).foregroundStyle(Peacock.muted).lineLimit(2)
                    } else {
                        ControlOffBanner()
                    }
        }
        // Takes the space it is given and never sets a minimum of its own.
        // Measured at zero width its text wrapped a word per line into a
        // ~2,700 pt minimum height; the split view then centred that in the
        // window and clipped the sidebar and controls out of sight.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
    }

    @ViewBuilder private var navRow: some View {
        navButton("chevron.backward", "Back", 1)
        navButton("circle", "Home", 2)
        navButton("square", "Recent apps", 3)
        navButton("bell", "Notification shade", 4)
        navButton("power", "Wake phone", 6)
    }

    private var stopButton: some View {
        Button(model.screenViaAdb ? "Close" : "Stop sharing") { model.stopScreen() }
            .buttonStyle(PeacockSecondaryButtonStyle()).fixedSize()
            .keyboardShortcut(.cancelAction).help("Close the phone screen (Esc)")
    }

    /// The largest rectangle with the phone's shape that fits in `space`.
    static func fit(_ video: CGSize, in space: CGSize) -> CGSize {
        guard video.width > 0, video.height > 0, space.width > 0, space.height > 0 else { return .zero }
        let scale = min(space.width / video.width, space.height / video.height)
        return CGSize(width: video.width * scale, height: video.height * scale)
    }

    private func navButton(_ symbol: String, _ label: String, _ code: Int) -> some View {
        Button { model.sendInput(.button(code)) } label: { Image(systemName: symbol).frame(width: 30, height: 22) }
            .buttonStyle(PeacockSecondaryButtonStyle()).help(label).accessibilityLabel(label)
    }
}

struct ScreenPane: View {
    @EnvironmentObject private var model: AppModel
    @State private var host = ""
    @State private var pairPort = ""
    @State private var code = ""
    @State private var connectPort = ""

    var body: some View {
        if model.phone == nil {
            Unavailable(title: "Connect a phone", symbol: "iphone.gen3", message: "Pick your phone in the main window or the menu bar.")
        } else {
            HStack(spacing: 0) {
                VStack(spacing: 10) {
                    if model.screenWanted {
                        LivePhoneScreen()
                    } else {
                        Spacer()
                        Image(systemName: "iphone.gen3").font(.system(size: 54)).foregroundStyle(Peacock.goldLight)
                        Text("Phone screen").font(.system(size: 26, weight: .semibold, design: .serif))
                        Text("See and control your phone from this Mac. Over USB or wireless debugging it opens straight away; otherwise the phone asks to allow sharing when you click below.")
                            .multilineTextAlignment(.center).foregroundStyle(Peacock.muted).frame(maxWidth: 360)
                        Button("Show phone screen") { model.startScreen() }.buttonStyle(PeacockPrimaryButtonStyle()).disabled(!model.has("SCREEN"))
                        if !model.has("SCREEN") { Text("Turn on Phone screen and control in the phone's Settings.").font(PFont.caption).foregroundStyle(Peacock.muted) }
                        Text("To tap and type, also allow Control from the Mac in the phone's Settings › Permissions.")
                            .font(PFont.caption).foregroundStyle(Peacock.muted)
                        Spacer()
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity)

                Rectangle().fill(Peacock.gold.opacity(0.2)).frame(width: 1)
                powerMode.frame(width: 300)
            }
            .onAppear { model.power.refreshInBackground() }
        }
    }

    private var powerMode: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Power mode").font(.system(.title3, design: .serif).weight(.semibold))
                Text("Full control, app windows, the phone camera and automatic clipboard, using Android's debugging bridge and scrcpy.")
                    .font(PFont.caption).foregroundStyle(Peacock.muted)
                HStack {
                    Pill(text: model.power.adbPath == nil ? "adb missing" : "adb ready", color: model.power.adbPath == nil ? Peacock.orangeText : Peacock.tealText)
                    Pill(text: model.power.scrcpyPath == nil ? "scrcpy missing" : "scrcpy ready", color: model.power.scrcpyPath == nil ? Peacock.orangeText : Peacock.tealText)
                }
                if model.power.scrcpyPath == nil || model.power.adbPath == nil {
                    Text("Install once in Terminal:").font(PFont.caption)
                    Text("brew install scrcpy && brew install --cask android-platform-tools").font(PFont.caption.monospaced()).textSelection(.enabled)
                        .padding(8).background(Peacock.surfaceHigh, in: RoundedRectangle(cornerRadius: 8))
                }
                Text(model.power.devices.isEmpty ? "No phone on USB or wireless debugging" : "Ready: \(model.power.devices.joined(separator: ", "))")
                    .font(PFont.caption).foregroundStyle(model.power.devices.isEmpty ? Peacock.muted : Peacock.tealText)
                Button("Full control window") { model.power.fullControl() }.buttonStyle(PeacockPrimaryButtonStyle())
                HStack {
                    Button("Back camera") { model.power.camera(front: false) }.buttonStyle(PeacockSecondaryButtonStyle())
                    Button("Front camera") { model.power.camera(front: true) }.buttonStyle(PeacockSecondaryButtonStyle())
                }
                Button("Link over USB instead of Wi-Fi") { model.connectOverUSB() }.buttonStyle(.borderless).foregroundStyle(Peacock.goldLight)

                SectionTitle(text: "Wireless debugging")
                Text("On the phone: Developer options › Wireless debugging › Pair device with pairing code.").font(PFont.caption).foregroundStyle(Peacock.muted)
                TextField("Phone IP address", text: $host).textFieldStyle(.roundedBorder)
                HStack {
                    TextField("Pairing port", text: $pairPort).textFieldStyle(.roundedBorder)
                    TextField("Code", text: $code).textFieldStyle(.roundedBorder)
                }
                TextField("Connect port (shown under IP address & port)", text: $connectPort).textFieldStyle(.roundedBorder)
                Button("Pair and connect") {
                    model.power.connectWireless(host: host, pairPort: pairPort, code: code, connectPort: connectPort.isEmpty ? "5555" : connectPort)
                }.buttonStyle(PeacockSecondaryButtonStyle())
                if let m = model.power.message { Text(m).font(PFont.caption).foregroundStyle(Peacock.goldLight).textSelection(.enabled) }
                Button("Refresh devices") { model.power.refresh() }.buttonStyle(.borderless).foregroundStyle(Peacock.goldLight)
            }
            .padding(16)
        }
        .background(Peacock.surface.opacity(0.5))
    }
}

// MARK: Apps

struct AppsPane: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var nav: Navigation
    @State private var query = ""
    @State private var filter = AppFilter.all
    @State private var sort = AppSort.name
    @State private var selected: Set<String> = []
    @State private var confirming = false

    enum AppFilter: String, CaseIterable { case all = "All", unused = "Unused 30 days", mine = "Installed by you", system = "System" }
    enum AppSort: String, CaseIterable { case name = "Name", leastUsed = "Least used", lastUsed = "Last opened", size = "Size", installed = "Installed" }

    private var shown: [PhoneApp] {
        var list = model.apps
        switch filter {
        case .all: break
        case .unused: list = list.filter(\.unused30d)
        case .mine: list = list.filter { !$0.system }
        case .system: list = list.filter(\.system)
        }
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        if !q.isEmpty { list = list.filter { $0.label.lowercased().contains(q) || $0.package.lowercased().contains(q) } }
        switch sort {
        case .name: return list
        case .leastUsed: return list.sorted { ($0.foreground30d ?? 0, $0.lastUsed ?? .distantPast) < ($1.foreground30d ?? 0, $1.lastUsed ?? .distantPast) }
        case .lastUsed: return list.sorted { ($0.lastUsed ?? .distantPast) > ($1.lastUsed ?? .distantPast) }
        case .size: return list.sorted { ($0.sizeBytes ?? 0) > ($1.sizeBytes ?? 0) }
        case .installed: return list.sorted { ($0.installedAt ?? .distantPast) > ($1.installedAt ?? .distantPast) }
        }
    }

    private var selectedApps: [PhoneApp] { model.apps.filter { selected.contains($0.package) && $0.canUninstall } }

    var body: some View {
        if model.phone == nil {
            Unavailable(title: "Connect a phone", symbol: "square.grid.2x2", message: "Pick your phone in the main window or the menu bar.")
        } else {
            HStack(spacing: 0) {
            VStack(spacing: 0) {
                PaneHeader(title: "Apps") {
                    HStack(spacing: 10) {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass").foregroundStyle(Peacock.muted)
                            TextField("Search apps", text: $query).textFieldStyle(.plain).frame(width: 140)
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Peacock.surface, in: Capsule())
                        .overlay(Capsule().strokeBorder(Peacock.gold.opacity(0.35)))
                        Menu {
                            Picker("Sort by", selection: $sort) { ForEach(AppSort.allCases, id: \.self) { Text($0.rawValue) } }
                        } label: { Label("Sort: \(sort.rawValue)", systemImage: "arrow.up.arrow.down") }
                        .menuStyle(.borderlessButton).fixedSize()
                        Button { model.requestApps() } label: { Label("Refresh", systemImage: "arrow.clockwise") }
                            .buttonStyle(PeacockSecondaryButtonStyle()).fixedSize()
                    }
                }
                AppInsights(onSelectUnused: selectUnused, onShowLeast: { sort = .leastUsed; filter = .mine })
                    .padding(.horizontal, 20).padding(.bottom, 10)
                HStack {
                    Picker("", selection: $filter) { ForEach(AppFilter.allCases, id: \.self) { Text($0.rawValue) } }
                        .pickerStyle(.segmented).labelsHidden().frame(maxWidth: 460)
                    Spacer()
                    Text("Double-click an app to open it here. Right-click for its own window.")
                        .font(PFont.caption).foregroundStyle(Peacock.muted)
                }
                .padding(.horizontal, 20).padding(.bottom, 8)
                AppColumnHeader(sort: $sort, usage: model.appUsageAccess, compact: model.screenWanted, allSelected: !shown.isEmpty && shown.filter(\.canUninstall).allSatisfy { selected.contains($0.package) }) {
                    let ids = shown.filter(\.canUninstall).map(\.package)
                    if ids.allSatisfy(selected.contains) { selected.subtract(ids) } else { selected.formUnion(ids) }
                }
                Divider().overlay(Peacock.gold.opacity(0.3))
                if model.apps.isEmpty {
                    VStack(spacing: 10) {
                        Spacer()
                        if model.appsLoading { ProgressView(); Text("Reading the phone's apps…").foregroundStyle(Peacock.muted) }
                        else { Text("No apps yet").foregroundStyle(Peacock.muted); Button("Load apps") { model.requestApps() }.buttonStyle(PeacockPrimaryButtonStyle()) }
                        Spacer()
                    }.frame(maxWidth: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(shown) { app in
                                AppRow(app: app, icon: model.appIcons[app.package], usage: model.appUsageAccess, compact: model.screenWanted,
                                       selected: selected.contains(app.package), busy: model.uninstalling.contains(app.package))
                                    .contentShape(Rectangle())
                                    .onTapGesture(count: 2) { model.showAppHere(app) }
                                    .onTapGesture { toggle(app) }
                                    .contextMenu {
                                        Button("Open here") { model.showAppHere(app) }
                                        Button("Open in its own window") { model.openAppWindow(app, phoneSized: false) }
                                        Button("Open in a phone-sized window") { model.openAppWindow(app, phoneSized: true) }
                                        if app.canUninstall { Button("Uninstall \(app.label)…") { selected = [app.package]; confirming = true } }
                                        Button("Copy package name") {
                                            NSPasteboard.general.clearContents(); NSPasteboard.general.setString(app.package, forType: .string)
                                        }
                                    }
                            }
                        }
                        .padding(.horizontal, 12).padding(.vertical, 6)
                    }
                }
                if !selected.isEmpty {
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Peacock.goldLight)
                        Text("\(selected.count) selected").font(PFont.headline)
                        Button("Clear") { selected = [] }.buttonStyle(PeacockSecondaryButtonStyle())
                        Spacer()
                        Button { confirming = true } label: { Label("Uninstall \(selectedApps.count) app\(selectedApps.count == 1 ? "" : "s")", systemImage: "trash") }
                            .buttonStyle(PeacockPrimaryButtonStyle()).disabled(selectedApps.isEmpty)
                    }
                    .padding(.horizontal, 20).padding(.vertical, 12)
                    .background(LinearGradient(colors: [Peacock.surfaceHigh, Peacock.blue.opacity(0.9)], startPoint: .top, endPoint: .bottom))
                    .overlay(alignment: .top) { Rectangle().fill(Peacock.gold.opacity(0.5)).frame(height: 1) }
                }
                if let m = model.power.message { Text(m).font(PFont.caption).foregroundStyle(Peacock.goldLight).padding(8) }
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
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipped()
            .onAppear { if model.apps.isEmpty { model.requestApps() }; model.power.refreshInBackground() }
            .onChange(of: model.apps) { _, apps in selected.formIntersection(apps.map(\.package)) }
            .alert("Uninstall \(selectedApps.count == 1 ? selectedApps[0].label : "\(selectedApps.count) apps")?", isPresented: $confirming) {
                Button("Uninstall", role: .destructive) {
                    model.uninstallApps(selectedApps.map(\.package))
                    selected = []
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(selectedApps.map(\.label).joined(separator: ", ") + "\n\n" +
                     (model.power.devices.count == 1 ? "They are removed from the phone with their data." : "The phone asks you to confirm each one."))
            }
        }
    }

    private func toggle(_ app: PhoneApp) {
        guard app.canUninstall else { return }
        if selected.contains(app.package) { selected.remove(app.package) } else { selected.insert(app.package) }
    }

    private func selectUnused() {
        filter = .unused
        selected = Set(model.apps.filter { $0.unused30d && $0.canUninstall && !$0.system }.map(\.package))
    }
}

/// Totals and the least-used apps, or how to turn usage on.
struct AppInsights: View {
    @EnvironmentObject private var model: AppModel
    let onSelectUnused: () -> Void
    let onShowLeast: () -> Void

    var body: some View {
        let mine = model.apps.filter { !$0.system }
        let unused = model.apps.filter { $0.unused30d && !$0.system }
        let total = model.apps.compactMap(\.sizeBytes).reduce(0, +)
        HStack(alignment: .top, spacing: 12) {
            tile("Installed", "\(model.apps.count)", "\(mine.count) yours · \(model.apps.count - mine.count) system", "square.grid.2x2")
            if model.appUsageAccess {
                VStack(alignment: .leading, spacing: 6) {
                    tileHeader("Not opened in 30 days", "moon.zzz")
                    Text("\(unused.count)").font(.system(size: 26, weight: .semibold, design: .serif)).foregroundStyle(Peacock.ivory)
                    Button("Select them", action: onSelectUnused).buttonStyle(PeacockSecondaryButtonStyle()).disabled(unused.isEmpty)
                }
                .frame(maxWidth: .infinity, alignment: .leading).peacockCard()
                tile("App storage", total > 0 ? ByteCountFormatter.string(fromByteCount: total, countStyle: .file) : "—", "apps, data and cache", "internaldrive")
                VStack(alignment: .leading, spacing: 6) {
                    tileHeader("Least used (30 days)", "chart.bar.xaxis")
                    let least = mine.sorted { ($0.foreground30d ?? 0) < ($1.foreground30d ?? 0) }.prefix(4)
                    ForEach(Array(least)) { app in
                        HStack(spacing: 6) {
                            AppIcon(image: model.appIcons[app.package], size: 18)
                            Text(app.label).font(PFont.caption).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(formatUsage(app.foreground30d)).font(PFont.caption.monospacedDigit()).foregroundStyle(Peacock.muted)
                        }
                    }
                    Button("Show all", action: onShowLeast).buttonStyle(.link).font(PFont.caption).foregroundStyle(Peacock.goldLight)
                }
                .frame(maxWidth: .infinity, alignment: .leading).peacockCard()
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    tileHeader("See your least-used apps", "chart.bar.xaxis")
                    Text("Turn on Usage access for McAnLink on the phone to see when each app was last opened, time used and storage.")
                        // No vertical fixedSize: measured at the window's narrowest
                        // width it wrapped a word a line and grew the window off screen.
                        .font(PFont.caption).foregroundStyle(Peacock.muted).lineLimit(4)
                    Button("Turn on usage access") { model.openUsageSetup() }.buttonStyle(PeacockPrimaryButtonStyle())
                }
                .frame(minWidth: 240, maxWidth: .infinity, alignment: .leading).peacockCard()
            }
        }
    }

    private func tileHeader(_ title: String, _ symbol: String) -> some View {
        Label(title, systemImage: symbol).font(PFont.caption.weight(.semibold)).foregroundStyle(Peacock.goldLight)
    }

    private func tile(_ title: String, _ value: String, _ detail: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            tileHeader(title, symbol)
            Text(value).font(.system(size: 26, weight: .semibold, design: .serif)).foregroundStyle(Peacock.ivory)
            Text(detail).font(PFont.caption).foregroundStyle(Peacock.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading).peacockCard()
    }
}

struct AppIcon: View {
    let image: NSImage?
    var size: CGFloat = 36
    var body: some View {
        if let image { Image(nsImage: image).resizable().interpolation(.high).frame(width: size, height: size) }
        else { RoundedRectangle(cornerRadius: size / 4).fill(Peacock.hero).frame(width: size, height: size) }
    }
}

private enum AppColumns {
    static let used: CGFloat = 110, time: CGFloat = 90, size: CGFloat = 90, installed: CGFloat = 100
}

struct AppColumnHeader: View {
    @Binding var sort: AppsPane.AppSort
    let usage: Bool
    var compact = false
    let allSelected: Bool
    let toggleAll: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            Button(action: toggleAll) { Image(systemName: allSelected ? "checkmark.square.fill" : "square") }
                .buttonStyle(.plain).foregroundStyle(allSelected ? Peacock.orange : Peacock.muted).help("Select all shown")
            column("App", .name).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 44)
            if usage { column("Last opened", .lastUsed).frame(width: AppColumns.used, alignment: .trailing) }
            if usage && !compact {
                column("Use, 30 days", .leastUsed).frame(width: AppColumns.time, alignment: .trailing)
                column("Size", .size).frame(width: AppColumns.size, alignment: .trailing)
            }
            if !compact { column("Installed", .installed).frame(width: AppColumns.installed, alignment: .trailing) }
        }
        .font(PFont.caption.weight(.semibold)).foregroundStyle(Peacock.muted)
        .padding(.horizontal, 22).padding(.vertical, 6)
    }

    private func column(_ title: String, _ key: AppsPane.AppSort) -> some View {
        Button { sort = key } label: {
            HStack(spacing: 3) {
                Text(title)
                if sort == key { Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold)) }
            }
            .foregroundStyle(sort == key ? Peacock.goldLight : Peacock.muted)
        }
        .buttonStyle(.plain)
    }
}

struct AppRow: View {
    let app: PhoneApp
    let icon: NSImage?
    let usage: Bool
    var compact = false
    let selected: Bool
    let busy: Bool
    @State private var hover = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: selected ? "checkmark.square.fill" : "square")
                .foregroundStyle(selected ? Peacock.orange : Peacock.muted.opacity(app.canUninstall ? 1 : 0.3))
            AppIcon(image: icon)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(app.label).font(PFont.body.weight(.medium)).foregroundStyle(Peacock.ivory).lineLimit(1)
                    if app.system { badge("System", Peacock.teal) }
                    if app.unused30d && !app.system { badge("Unused", Peacock.gold) }
                    if busy { ProgressView().controlSize(.small) }
                }
                Text(app.version.isEmpty ? app.package : "\(app.package) · \(app.version)")
                    .font(PFont.caption).foregroundStyle(Peacock.muted).lineLimit(1).truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if usage { Text(app.lastUsed.map(lastOpened) ?? "—").frame(width: AppColumns.used, alignment: .trailing) }
            if usage && !compact {
                Text(formatUsage(app.foreground30d)).monospacedDigit().frame(width: AppColumns.time, alignment: .trailing)
                Text(app.sizeBytes.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) } ?? "—")
                    .monospacedDigit().frame(width: AppColumns.size, alignment: .trailing)
            }
            if !compact {
                Text(app.installedAt.map { $0.formatted(date: .abbreviated, time: .omitted) } ?? "—")
                    .frame(width: AppColumns.installed, alignment: .trailing)
            }
        }
        .font(PFont.callout).foregroundStyle(Peacock.ivory.opacity(0.9))
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 10).fill(selected ? Peacock.teal.opacity(0.35) : (hover ? Peacock.surfaceHigh : .clear))
        )
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(selected ? Peacock.gold.opacity(0.55) : .clear))
        .opacity(busy ? 0.55 : 1)
        .onHover { hover = $0 }
    }

    private func badge(_ text: String, _ color: Color) -> some View {
        Text(text).font(PFont.caption2.weight(.semibold)).padding(.horizontal, 6).padding(.vertical, 1)
            .background(color.opacity(0.25), in: Capsule()).overlay(Capsule().strokeBorder(color.opacity(0.6))).foregroundStyle(Peacock.ivory)
    }

    private func lastOpened(_ d: Date) -> String {
        if d == .distantPast || d.timeIntervalSince1970 < 86_400 { return "Not recently" }
        if Date().timeIntervalSince(d) < 60 { return "Just now" }
        return RelativeDateTimeFormatter().localizedString(for: d, relativeTo: Date())
    }
}

func formatUsage(_ seconds: TimeInterval?) -> String {
    guard let s = seconds else { return "—" }
    if s < 60 { return s < 1 ? "None" : "< 1 min" }
    let m = Int(s / 60)
    return m < 60 ? "\(m) min" : "\(m / 60) h \(m % 60) min"
}

// MARK: - Pairing window

struct PairingView: View {
    var body: some View {
        PairingCodeCard(compact: false)
            .padding(28)
            .frame(width: 440)
            .foregroundStyle(Peacock.ivory)
            .background(Peacock.midnight)
            .font(PFont.body)
    }
}

/// The 6-digit code with confirm and cancel; shown in the pairing window, the
/// main window and the menu bar panel so the person can confirm from any of them.
struct PairingCodeCard: View {
    @EnvironmentObject private var model: AppModel
    let compact: Bool

    var body: some View {
        VStack(spacing: compact ? 10 : 18) {
            if !compact { Peacock.FeatherEye().frame(height: 48) }
            Text("Link \(model.pairing?.phoneName ?? "your phone")?")
                .font(.system(size: compact ? 18 : 24, weight: .semibold, design: .serif))
            Text("Check that the phone shows the same numbers, then confirm on both.")
                .font(compact ? .caption : .body).foregroundStyle(Peacock.muted).multilineTextAlignment(.center)
            Text(PairingCodeCard.formatted(model.pairing?.code ?? "······"))
                .font(.system(size: compact ? 30 : 44, weight: .medium, design: .monospaced))
                .foregroundStyle(Color(hex: 0xF2D594))
                .padding(.horizontal, compact ? 18 : 26).padding(.vertical, compact ? 8 : 14)
                .background(RoundedRectangle(cornerRadius: 18).fill(Peacock.surface))
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Peacock.gold.opacity(0.5)))
            HStack(spacing: 12) {
                Button("They're different") { model.cancelPairing(); AppDelegate.shared?.closePairingWindow() }
                    .buttonStyle(PeacockSecondaryButtonStyle())
                Button("They match, link") { model.confirmPairing() }
                    .buttonStyle(PeacockPrimaryButtonStyle()).keyboardShortcut(.defaultAction)
            }
            Text("After you confirm here, tap \"Yes, they match\" on the phone.").font(PFont.caption).foregroundStyle(Peacock.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(compact ? 12 : 0)
        .background {
            if compact {
                RoundedRectangle(cornerRadius: 14).fill(Peacock.surface.opacity(0.6))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Peacock.gold.opacity(0.4)))
            }
        }
    }

    static func formatted(_ code: String) -> String {
        stride(from: 0, to: code.count, by: 2).map { i -> String in
            let start = code.index(code.startIndex, offsetBy: i)
            return String(code[start..<code.index(start, offsetBy: min(2, code.count - i))])
        }.joined(separator: " ")
    }
}


// MARK: - Last connected phones

struct SavedPhoneRow: View {
    @EnvironmentObject private var model: AppModel
    let phone: PairedPhone
    let compact: Bool

    private static let relative: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter(); f.unitsStyle = .full; return f
    }()

    private var detail: String {
        var parts: [String] = []
        parts.append(model.isNearby(phone) ? "On this network" : "Not seen nearby")
        if let d = phone.lastConnected { parts.append("connected " + Self.relative.localizedString(for: d, relativeTo: Date())) }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: compact ? 10 : 14) {
            ZStack(alignment: .bottomTrailing) {
                Image(systemName: "iphone.gen3").font(compact ? .body : .title2).foregroundStyle(Peacock.goldLight)
                Circle().fill(model.isNearby(phone) ? Peacock.okText : Peacock.muted.opacity(0.6))
                    .frame(width: 8, height: 8).offset(x: 4, y: 2)
            }
            .frame(width: compact ? 22 : 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(phone.name).font(compact ? .callout.weight(.semibold) : .headline).lineLimit(1)
                Text(detail).font(PFont.caption).foregroundStyle(Peacock.muted).lineLimit(1)
            }
            Spacer(minLength: 6)
            if model.connecting { ProgressView().controlSize(.small) }
            Button("Connect") { model.connect(saved: phone) }
                .buttonStyle(PeacockPrimaryButtonStyle())
            Menu {
                Button("Connect over USB") { model.connectOverUSB() }
                Divider()
                Button("Forget This Phone", role: .destructive) { model.forget(phoneId: phone.id) }
            } label: { Image(systemName: "ellipsis.circle") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .foregroundStyle(Peacock.goldLight)
        }
        .padding(compact ? 10 : 14)
        .background(RoundedRectangle(cornerRadius: compact ? 12 : 14).fill(LinearGradient(colors: [Peacock.teal.opacity(0.28), Peacock.blue.opacity(0.22)], startPoint: .topLeading, endPoint: .bottomTrailing)))
        .overlay(RoundedRectangle(cornerRadius: compact ? 12 : 14).strokeBorder(Peacock.gold.opacity(0.4)))
    }
}

// MARK: - Connect (main window, no phone linked)

struct ConnectPane: View {
    @EnvironmentObject private var model: AppModel
    @State private var address = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                Peacock.FeatherEye().frame(height: 64).padding(.top, 36)
                Text("Link your phone").font(.system(size: 34, weight: .semibold, design: .serif))
                Text(model.status).foregroundStyle(Peacock.muted)

                PhoneLinkOffCard()

                if model.pairing != nil {
                    PairingCodeCard(compact: false)
                        .padding(24)
                        .background(RoundedRectangle(cornerRadius: 20).fill(Peacock.surface.opacity(0.55)))
                        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Peacock.gold.opacity(0.45)))
                        .frame(maxWidth: 520)
                }

                VStack(alignment: .leading, spacing: 10) {
                    if !model.store.phones.isEmpty {
                        SectionTitle(text: "Last connected")
                        ForEach(model.store.recent) { SavedPhoneRow(phone: $0, compact: false) }
                    }
                    let newPhones = model.discovered.filter { model.store.phone(id: $0.id) == nil }
                    SectionTitle(text: model.store.phones.isEmpty ? "Phones nearby" : "Other phones nearby").padding(.top, model.store.phones.isEmpty ? 0 : 8)
                    if newPhones.isEmpty {
                        Text(model.store.phones.isEmpty
                             ? "Open McAnLink on your phone and tap Start link. The phone and Mac need the same Wi-Fi, or a USB cable."
                             : "To link another phone, open McAnLink on it and tap Start link.")
                            .foregroundStyle(Peacock.muted)
                    }
                    ForEach(newPhones) { phone in
                        let known = false
                        HStack(spacing: 14) {
                            Image(systemName: "iphone.gen3").font(PFont.title2).foregroundStyle(Peacock.goldLight).frame(width: 30)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(phone.name).font(PFont.headline)
                                Text(known ? "Linked before" : "New, you'll confirm a 6-digit code").font(PFont.caption).foregroundStyle(Peacock.muted)
                            }
                            Spacer()
                            if model.connecting { ProgressView().controlSize(.small) }
                            Button(known ? "Connect" : "Link") { model.connect(to: phone) }
                                .buttonStyle(PeacockPrimaryButtonStyle())
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 14).fill(LinearGradient(colors: [Peacock.teal.opacity(0.28), Peacock.blue.opacity(0.22)], startPoint: .topLeading, endPoint: .bottomTrailing)))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Peacock.gold.opacity(0.4)))
                    }

                    Button { AppDelegate.shared?.showSetupGuide() } label: {
                        Label("First time? Open the setup guide", systemImage: "list.number")
                    }
                    .buttonStyle(.borderless).foregroundStyle(Peacock.goldLight)

                    SectionTitle(text: "Other ways").padding(.top, 8)
                    HStack(spacing: 8) {
                        TextField("Phone address, e.g. 192.168.1.24", text: $address)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit(connectAddress)
                        Button("Connect", action: connectAddress).buttonStyle(PeacockSecondaryButtonStyle())
                        Button { model.connectOverUSB() } label: { Label("USB", systemImage: "cable.connector") }
                            .buttonStyle(PeacockSecondaryButtonStyle())
                    }
                }
                .frame(maxWidth: 560)
            }
            .padding(.horizontal, 24).padding(.bottom, 32)
            .frame(maxWidth: .infinity)
        }
    }

    private func connectAddress() {
        let parts = address.split(separator: ":")
        guard let host = parts.first, !host.isEmpty else { return }
        let port = parts.count > 1 ? Int(parts[1]) ?? 47123 : 47123
        model.connect(host: String(host), port: port)
    }
}

// MARK: - Settings

/// Same grouping as the phone's `securityCode` so the two screens match.
func securityCode(_ deviceId: String) -> String {
    var groups: [String] = []
    var rest = Substring(deviceId.prefix(16))
    while !rest.isEmpty {
        groups.append(String(rest.prefix(4)))
        rest = rest.dropFirst(4)
    }
    return groups.joined(separator: " · ")
}


/// Phone → Mac clipboard: automatic once the phone app has log access, which
/// the Mac grants over adb in one click.
struct ClipboardSyncStatus: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        if model.phone == nil {
            EmptyView()
        } else if model.has("CLIPBOARD_AUTO") {
            Label("Everything you copy on the phone appears here too.", systemImage: "checkmark.circle.fill")
                .font(PFont.caption).foregroundStyle(Peacock.tealText)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text(model.has("INPUT")
                     ? "Phone to Mac: each Copy you tap comes over. To include keyboard copies too, set it up once over USB or wireless debugging."
                     : "Phone to Mac needs a one-time setup over USB or wireless debugging (or Control from the Mac turned on).")
                    .font(PFont.caption).foregroundStyle(Peacock.muted).fixedSize(horizontal: false, vertical: true)
                Button { model.setUpAutoClipboard() } label: { Label("Set up clipboard and codes", systemImage: "arrow.left.arrow.right") }
                    .buttonStyle(PeacockPrimaryButtonStyle())
            }
        }
    }
}


/// Shown on Home while a newer Mac app is waiting.
struct UpdateBanner: View {
    @ObservedObject var updater: Updater
    var body: some View {
        if let r = updater.available {
            HStack(spacing: 12) {
                Image(systemName: "arrow.down.circle.fill").font(PFont.title2).foregroundStyle(Peacock.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text("McAnLink \(r.version) is available").font(PFont.headline)
                    Text(r.notes.components(separatedBy: .newlines).first ?? "").font(PFont.caption).foregroundStyle(Peacock.muted).lineLimit(1)
                }
                Spacer()
                Button(updater.installing ? "Updating…" : "Update Now") { Task { await updater.install() } }
                    .buttonStyle(PeacockPrimaryButtonStyle()).disabled(updater.installing)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 12).fill(Peacock.blue.opacity(0.5)))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Peacock.gold.opacity(0.5)))
        }
    }
}
