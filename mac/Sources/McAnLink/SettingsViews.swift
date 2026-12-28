import AppKit
import SwiftUI

// MARK: - Settings (design canvas: "Mac app refresh", Settings)

/// A settings card: icon tile, serif title, subtitle, then hairline-separated rows.
struct SettingsCard<Content: View>: View {
    let symbol: String
    let title: String
    let subtitle: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 14) {
                Image(systemName: symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(Peacock.onHero)
                    .frame(width: 40, height: 40)
                    .background(Peacock.hero, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Peacock.gold.opacity(0.6)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(PFont.display(21))
                    Text(subtitle).font(PFont.subheadline).foregroundStyle(Peacock.muted)
                }
            }
            .padding(.bottom, 6)
            content
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(Peacock.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Peacock.gold.opacity(0.35)))
        .shadow(color: Color(hex: 0x0B2A44).opacity(0.10), radius: 13, y: 5)
    }
}

/// One row: label and description on the left, control on the right, hairline above.
struct SettingRow<Control: View>: View {
    let title: String
    var detail: String? = nil
    @ViewBuilder var control: Control

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Peacock.gold.opacity(0.2)).frame(height: 1)
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(PFont.body)
                    if let detail { Text(detail).font(PFont.subheadline).foregroundStyle(Peacock.muted).fixedSize(horizontal: false, vertical: true) }
                }
                Spacer(minLength: 8)
                control
            }
            .padding(.vertical, 12)
        }
    }
}

extension SettingRow where Control == EmptyView {
    init(title: String, detail: String? = nil) { self.init(title: title, detail: detail) { EmptyView() } }
}

/// 46×28 capsule switch, teal to green when on.
struct PeacockToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                Capsule()
                    .fill(configuration.isOn
                          ? AnyShapeStyle(LinearGradient(colors: [Peacock.teal, Peacock.feather], startPoint: .leading, endPoint: .trailing))
                          : AnyShapeStyle(Peacock.track))
                    .overlay(Capsule().strokeBorder(Peacock.gold.opacity(configuration.isOn ? 0.5 : 0.3)))
                Circle().fill(Color.white).frame(width: 22, height: 22).padding(3)
                    .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
            }
            .frame(width: 46, height: 28)
            .animation(.easeInOut(duration: 0.15), value: configuration.isOn)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

/// Toggle row with the peacock switch.
struct ToggleRow: View {
    let title: String
    var detail: String? = nil
    @Binding var isOn: Bool
    var body: some View {
        SettingRow(title: title, detail: detail) {
            Toggle(title, isOn: $isOn).labelsHidden().toggleStyle(PeacockToggleStyle())
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var password = ""
    var embedded = false

    var body: some View {
        ScrollView {
            HStack(alignment: .top, spacing: 20) {
                VStack(spacing: 20) { appearance; phoneScreen; permissions; updates }.frame(maxWidth: .infinity)
                VStack(spacing: 20) { connection; thisMac; unlock }.frame(maxWidth: .infinity)
            }
            .frame(maxWidth: 1180, alignment: .leading)
            .padding(.horizontal, 32).padding(.vertical, embedded ? 8 : 28)
            .frame(maxWidth: .infinity)
        }
        .background(embedded ? AnyShapeStyle(Color.clear) : AnyShapeStyle(Peacock.ground))
        .foregroundStyle(Peacock.ivory)
        .tint(Peacock.orange)
        .font(PFont.body)
        .frame(minWidth: embedded ? 0 : 560, minHeight: embedded ? 0 : 560)
    }

    // MARK: Cards

    private var appearance: some View {
        SettingsCard(symbol: "paintpalette", title: "Appearance", subtitle: "Peacock light, peacock dark, or follow macOS.") {
            SettingRow(title: "Theme") {
                HStack(spacing: 0) {
                    ForEach([("Light", "light"), ("Dark", "dark"), ("System", "system")], id: \.1) { label, value in
                        let on = model.settings.appearance == value
                        Button { model.settings.appearance = value } label: {
                            Text(label).font(PFont.callout.weight(.semibold))
                                .foregroundStyle(on ? Peacock.onHero : Peacock.ivory)
                                .frame(width: 84, height: 32)
                                .background {
                                    if on { Capsule().fill(Peacock.hero).overlay(Capsule().strokeBorder(Peacock.gold.opacity(0.6))) }
                                }
                                .contentShape(Capsule())
                        }.buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(Peacock.chip, in: Capsule())
                .overlay(Capsule().strokeBorder(Peacock.gold.opacity(0.3)))
            }
            HStack(spacing: 12) {
                swatch("light", ground: [Color(hex: 0xF7F3EA), Color(hex: 0xEFE8DA)], card: Color(hex: 0xFFFDF8))
                swatch("dark", ground: [Color(hex: 0x0C2A44), Color(hex: 0x071A2B)], card: Color(hex: 0x12304A))
                swatch("system", ground: [Color(hex: 0xF7F3EA), Color(hex: 0x071A2B)], card: Color(hex: 0x0E7C86))
                Spacer()
            }
            .padding(.top, 4)
        }
    }

    private func swatch(_ value: String, ground: [Color], card: Color) -> some View {
        let on = model.settings.appearance == value
        return Button { model.settings.appearance = value } label: {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: ground, startPoint: .topLeading, endPoint: .bottomTrailing)
                RoundedRectangle(cornerRadius: 4).fill(card).frame(width: 34, height: 18).padding(7)
                Capsule().fill(Peacock.action).frame(width: 14, height: 6).padding(.leading, 46).padding(.bottom, 9)
            }
            .frame(width: 74, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(on ? Peacock.orange : Peacock.gold.opacity(0.35), lineWidth: on ? 2 : 1))
        }
        .buttonStyle(.plain)
        .help(value.capitalized)
    }

    private var connection: some View {
        SettingsCard(symbol: "link", title: "Connection", subtitle: "Linked phones, and the cable-free link for the screen and apps.") {
            let phones = model.sampleConnection?.phones ?? model.store.phones
            if phones.isEmpty {
                SettingRow(title: "No phones yet", detail: "Pick a phone under Home to link it.")
            }
            ForEach(phones) { p in
                SettingRow(title: p.name, detail: "Security code \(securityCode(p.id))") {
                    HStack(spacing: 10) {
                        if model.phone?.deviceId == p.id { Chip(text: "Connected", symbol: "checkmark.circle.fill", tint: Peacock.okText) }
                        Button("Forget") { model.forget(phoneId: p.id) }.buttonStyle(.borderless).foregroundStyle(Peacock.orangeText)
                    }
                }
            }
            ToggleRow(title: "Connect automatically", detail: "Join the phone whenever it's on this network.", isOn: $model.settings.autoConnect)
            SettingRow(title: "Wireless debugging",
                       detail: model.adbOverWifi ? "Connected over Wi-Fi: the screen, apps and camera open with no prompts."
                       : model.adbWifi.manageable ? "Set up. It connects whenever the phone links to this Mac."
                       : "Not set up. Use \"View and control your phone\" on Home with the phone on USB once.") {
                Chip(text: model.adbOverWifi ? "Connected" : model.adbWifi.on ? "On" : "Off", symbol: "wifi",
                     tint: model.adbOverWifi ? Peacock.okText : Peacock.muted)
            }
            if model.adbWifi.manageable {
                ToggleRow(title: "Keep wireless debugging on",
                          detail: "The phone switches it back on after a restart or Wi-Fi change, while linked to this Mac.",
                          isOn: Binding(get: { model.adbWifi.keepOn }, set: { on in
                              model.adbWifi.keepOn = on; model.send("adb_wifi_keep", ["on": on])
                          }))
            }
            SettingRow(title: "This Mac", detail: model.sampleConnection?.thisMac
                       ?? "\(model.identity.displayName) · code \(securityCode(model.identity.deviceId))")
        }
    }

    private var phoneScreen: some View {
        SettingsCard(symbol: "iphone.gen3", title: "Phone screen", subtitle: "How the phone's screen and apps reach this Mac.") {
            ToggleRow(title: "Show over USB or wireless debugging",
                      detail: "Uses scrcpy, so the phone never asks to share its screen. Without it, the phone asks each time.",
                      isOn: $model.settings.screenOverAdb)
            SettingRow(title: "Tools", detail: model.power.scrcpyPath == nil ? "Install scrcpy: brew install scrcpy" : "scrcpy and adb found.") {
                Image(systemName: model.power.scrcpyPath == nil ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(model.power.scrcpyPath == nil ? Peacock.orangeText : Peacock.okText)
            }
        }
    }

    private var thisMac: some View {
        SettingsCard(symbol: "laptopcomputer", title: "This Mac", subtitle: "Notifications, clipboard, pages and presence.") {
            ToggleRow(title: "Phone notifications in Notification Center", isOn: $model.settings.showMacNotifications)
            if model.settings.showMacNotifications, let problem = model.macNotificationProblem {
                SettingRow(title: "macOS is hiding them", detail: problem) {
                    Button("Open Notification settings") { NSWorkspace.shared.open(MacNotifications.settingsURL) }
                        .buttonStyle(PeacockPrimaryButtonStyle())
                }
                .foregroundStyle(Peacock.orangeText)
            }
            SettingRow(title: "Share the clipboard", detail: model.settings.clipboardMode.detail) {
                Picker("Share the clipboard", selection: Binding(get: { model.settings.clipboardMode }, set: { model.setClipboardMode($0) })) {
                    ForEach(ClipboardMode.allCases) { Text($0.label).tag($0) }
                }
                .labelsHidden().pickerStyle(.menu).fixedSize().tint(Peacock.orange)
            }
            ClipboardSyncStatus().padding(.bottom, 6)
            ToggleRow(title: "Open pages from the phone straight away", isOn: $model.settings.openLinksAutomatically)
            ToggleRow(title: "Lock this Mac when the phone walks away",
                      detail: model.phoneNear ? "Phone is near (Bluetooth)." : "Phone not seen over Bluetooth. Turn on \"Let your Mac know when I'm near\" on the phone.",
                      isOn: $model.settings.lockWhenAway)
            ToggleRow(title: "Follow the phone's Do Not Disturb with Focus",
                      detail: !model.settings.focusShortcuts ? nil : FocusShortcuts.available()
                      ? "Using the shortcuts \"\(FocusShortcuts.onName)\" and \"\(FocusShortcuts.offName)\"."
                      : "Create two shortcuts named \"\(FocusShortcuts.onName)\" and \"\(FocusShortcuts.offName)\", each with a Set Focus action.",
                      isOn: $model.settings.focusShortcuts)
        }
    }

    private var permissions: some View {
        SettingsCard(symbol: "checkmark.shield", title: "Permissions on the phone",
                     subtitle: "Allow only what you use. Skipped ones stay off until you allow them.") {
            if model.phone == nil {
                SettingRow(title: "Connect a phone to see its permissions")
            } else {
                PermissionRows()
                    .onAppear { model.send("permissions_request") }
            }
        }
    }

    private var unlock: some View {
        SettingsCard(symbol: "touchid", title: "Unlock with your phone", subtitle: "Experimental: a fingerprint on the phone unlocks this Mac.") {
            ToggleRow(title: "Unlock this Mac with the phone", isOn: $model.settings.unlockWithPhone)
            if model.settings.unlockWithPhone {
                SettingRow(title: "Login password", detail: "Stays in your Keychain; typed only after a valid fingerprint signature.") {
                    HStack {
                        SecureField(model.unlock.hasPassword ? "Saved" : "Password", text: $password).textFieldStyle(.roundedBorder).frame(width: 150)
                        Button("Save") { if model.unlock.savePassword(password) { password = "" } }.buttonStyle(PeacockSecondaryButtonStyle())
                    }
                }
                SettingRow(title: "Phone", detail: model.unlock.lastResult) {
                    HStack(spacing: 8) {
                        if let id = model.phone?.deviceId, model.unlock.phoneKey(for: id) != nil { Chip(text: "Registered", tint: Peacock.okText) }
                        Button("Register") { model.unlock.register() }.buttonStyle(PeacockSecondaryButtonStyle())
                        if !model.unlock.trusted { Button("Allow Accessibility") { model.unlock.requestAccessibility() }.buttonStyle(PeacockSecondaryButtonStyle()) }
                    }
                }
            }
        }
    }

    private var updates: some View { UpdatesCard(updater: model.updater) }
}

struct UpdatesCard: View {
    @ObservedObject var updater: Updater
    var body: some View {
        SettingsCard(symbol: "arrow.down.circle", title: "Updates", subtitle: "This app is \(updater.versionLabel).") {
            ToggleRow(title: "Nightly builds",
                      detail: updater.nightly ? "Offers every new build, not only releases." : "Only releases. Turn on to get every new build.",
                      isOn: $updater.nightly)
            SettingRow(title: "Check for updates", detail: updater.status) {
                HStack(spacing: 8) {
                    if let r = updater.available {
                        Button(updater.installing ? "Updating…" : "Update to \(r.version)") { Task { await updater.install() } }
                            .buttonStyle(PeacockPrimaryButtonStyle()).disabled(updater.installing)
                    }
                    Button("Check now") { Task { await updater.check(userInitiated: true) } }.buttonStyle(PeacockSecondaryButtonStyle())
                }
            }
        }
    }
}

/// Shown while no phone is linked but one is on adb with its McAnLink link
/// switched off (for example after "Turn off link" on the phone).
struct PhoneLinkOffCard: View {
    @EnvironmentObject private var model: AppModel
    var compact = false

    var body: some View {
        Group {
            if model.phoneLinkOff != nil {
                VStack(alignment: .leading, spacing: compact ? 8 : 12) {
                    HStack(spacing: 10) {
                        Image(systemName: "link.badge.plus").foregroundStyle(Peacock.orangeText)
                        Text("The link is off on your phone").font(compact ? PFont.headline : PFont.display(22))
                    }
                    Text("Your phone is connected over \(PowerMode.isUSB(model.phoneLinkOff ?? "") ? "USB" : "wireless debugging"), but McAnLink on it isn't sharing, so notifications, messages and calls don't reach this Mac.")
                        .font(compact ? PFont.caption : PFont.body).foregroundStyle(Peacock.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        Button { model.turnOnPhoneLink() } label: {
                            Label("Turn it on", systemImage: "power").frame(maxWidth: compact ? .infinity : nil)
                        }
                        .buttonStyle(PeacockPrimaryButtonStyle())
                        .disabled(model.turningLinkOn)
                        if model.turningLinkOn { ProgressView().controlSize(.small) }
                    }
                }
                .padding(compact ? 12 : 20)
                .frame(maxWidth: compact ? .infinity : 520, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 16).fill(Peacock.surface.opacity(0.7)))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Peacock.orangeText.opacity(0.55)))
            }
        }
        .task(id: model.phone == nil) {
            // Re-check every 10 s while nothing is linked.
            while !Task.isCancelled && model.phone == nil {
                model.checkPhoneLink()
                try? await Task.sleep(nanoseconds: 10_000_000_000)
            }
            model.phoneLinkOff = nil
        }
    }
}
