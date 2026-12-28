import AppKit
import SwiftUI

/// The first-launch window: what to do on the phone, then plug in, link and set
/// up. Steps tick themselves where the Mac can tell (over adb or the link).
struct SetupGuideView: View {
    @EnvironmentObject private var model: AppModel
    /// What adb sees on the cable.
    enum Cable: Equatable { case noTools, none, unauthorized, ready(appInstalled: Bool) }

    @State private var cable: Cable
    /// Fixed state for renders; nil polls adb.
    private let fixed: Cable?

    init(cable: Cable? = nil) {
        fixed = cable
        _cable = State(initialValue: cable ?? .none)
    }

    private var linked: Bool { model.phone != nil || !model.store.phones.isEmpty }
    private var plugged: Bool { if case .ready = cable { true } else { false } }
    private var installed: Bool { linked || cable == .ready(appInstalled: true) }
    private var wirelessDone: Bool {
        model.adbOverWifi || model.adbWifi.on
            || (!model.wirelessSteps.isEmpty && model.wirelessSteps.allSatisfy { $0.state == .done })
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 12) {
                    if cable == .noTools { toolsCard }
                    step(1, "Samsung Galaxy: turn off Auto Blocker", done: plugged || linked, tag: "Samsung only") {
                        detail("Auto Blocker stops apps from outside the stores and can block USB debugging. On the phone: **Settings › Security and privacy › Auto Blocker**, switch it off. You can switch it back on after setup.")
                    }
                    step(2, "Install McAnLink on the phone", done: installed) {
                        detail("Download the file ending in **android-direct.apk** on the phone, open it, and allow your browser to install it. Then open McAnLink and tap **Start link**.")
                        Button("Open the download page") { NSWorkspace.shared.open(Self.releases) }
                            .buttonStyle(PeacockSecondaryButtonStyle())
                    }
                    step(3, "Turn on Developer options and USB debugging", done: plugged) {
                        detail("**Settings › About phone** (on Samsung: **› Software information**), tap **Build number** seven times and enter your PIN. Then **Settings › Developer options**, switch on **USB debugging**.")
                    }
                    step(4, "Plug the phone into this Mac", done: plugged) {
                        detail("Use a USB cable that carries data. On the phone, tick **Always allow from this computer** and tap **Allow**.")
                        cableStatus
                    }
                    step(5, "Link and compare the code", done: linked) { linking }
                    step(6, "View and control your phone", done: wirelessDone) { wireless }
                }
                .padding(.horizontal, 28).padding(.vertical, 18)
            }
            footer
        }
        .foregroundStyle(Peacock.ivory)
        .background(Peacock.ground)
        .font(PFont.body)
        .task { await watchCable() }
    }

    static let releases = URL(string: "https://github.com/SriharshaShesham/McAnLink/releases/latest")!
    private static let toolsCommand = "brew install scrcpy && brew install --cask android-platform-tools"

    private var header: some View {
        HStack(spacing: 16) {
            Peacock.FeatherEye().frame(height: 58)
            VStack(alignment: .leading, spacing: 4) {
                Text("SET UP YOUR PHONE").font(PFont.eyebrow).tracking(1.6).foregroundStyle(Color(hex: 0xE9C77E))
                Text("Bring your Android to your Mac").font(PFont.display(28)).foregroundStyle(Peacock.onHero)
                Text("Six steps, once. Keep the phone in your hand.").font(PFont.callout).foregroundStyle(Peacock.heroMuted)
            }
            Spacer()
        }
        .padding(.horizontal, 28).padding(.top, 34).padding(.bottom, 20)
        .background(Peacock.heroDeep)
        .overlay(alignment: .bottom) { Rectangle().fill(Color(hex: 0xD9A441).opacity(0.6)).frame(height: 1) }
    }

    private var footer: some View {
        HStack {
            Text("Open this again from Phone › Setup Guide.").font(PFont.caption).foregroundStyle(Peacock.muted)
            Spacer()
            Button(linked ? "Done" : "Skip for now") { AppDelegate.shared?.closeSetupGuide() }
                .buttonStyle(PeacockSecondaryButtonStyle())
                .keyboardShortcut(.cancelAction)
        }
        .padding(.horizontal, 28).padding(.vertical, 14)
        .background(Peacock.surface)
        .overlay(alignment: .top) { Rectangle().fill(Peacock.gold.opacity(0.35)).frame(height: 1) }
    }

    private var toolsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("First, install Android's tools on this Mac", systemImage: "terminal")
                .font(PFont.headline).foregroundStyle(Peacock.orangeText)
            detail("The cable steps need them. Paste this into Terminal (it needs Homebrew):")
            Text(Self.toolsCommand).font(.system(size: 13, design: .monospaced)).textSelection(.enabled)
            Button("Copy command") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(Self.toolsCommand, forType: .string)
            }
            .buttonStyle(PeacockSecondaryButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16).fill(Peacock.orange.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Peacock.orange.opacity(0.5)))
    }

    @ViewBuilder private var cableStatus: some View {
        switch cable {
        case .noTools: Chip(text: "Android tools missing on this Mac", symbol: "exclamationmark.triangle", tint: Peacock.orangeText)
        case .none: Chip(text: "Waiting for your phone…", symbol: "cable.connector", tint: Peacock.orangeText)
        case .unauthorized: Chip(text: "Found it: tap Allow on the phone", symbol: "hand.tap", tint: Peacock.orangeText)
        case .ready: Chip(text: "Phone connected", symbol: "checkmark.circle.fill", tint: Peacock.okText)
        }
    }

    @ViewBuilder private var linking: some View {
        if model.pairing != nil {
            PairingCodeCard(compact: true)
        } else if let phone = model.phone {
            detail("Linked to **\(phone.name)**.")
        } else {
            detail("Click **Link**, check that both screens show the same six digits, and confirm on both.")
            ForEach(model.discovered) { found in
                HStack {
                    Label(found.name, systemImage: "iphone.gen3").font(PFont.callout.weight(.semibold))
                    Spacer()
                    Button(model.store.phone(id: found.id) == nil ? "Link" : "Connect") { model.connect(to: found) }
                        .buttonStyle(PeacockPrimaryButtonStyle()).disabled(model.connecting)
                }
            }
            HStack(spacing: 10) {
                Button { model.connectOverUSB() } label: { Label("Link over USB", systemImage: "cable.connector") }
                    .buttonStyle(PeacockSecondaryButtonStyle()).disabled(!plugged)
                Text(model.status).font(PFont.caption).foregroundStyle(Peacock.muted).lineLimit(2)
            }
        }
    }

    @ViewBuilder private var wireless: some View {
        detail("With the cable still in, this sets up wireless debugging so the screen, apps and camera open over Wi-Fi without share prompts.")
        ForEach(model.wirelessSteps) { s in
            HStack(alignment: .top, spacing: 8) {
                switch s.state {
                case .waiting: Image(systemName: "circle").foregroundStyle(Peacock.muted)
                case .running: ProgressView().controlSize(.small)
                case .done: Image(systemName: "checkmark.circle.fill").foregroundStyle(Peacock.okText)
                case .failed: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Peacock.orangeText)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.title).font(PFont.callout)
                    if let d = s.detail { Text(d).font(PFont.caption).foregroundStyle(Peacock.muted).textSelection(.enabled) }
                }
            }
        }
        Button(wirelessDone ? "Set up again" : "Set up now") { model.setUpWirelessDebugging() }
            .buttonStyle(PeacockPrimaryButtonStyle())
            .disabled(!plugged || !installed || model.wirelessSteps.contains { $0.state == .running })
    }

    private func detail(_ text: LocalizedStringKey) -> some View {
        Text(text).font(PFont.callout).foregroundStyle(Peacock.soft).fixedSize(horizontal: false, vertical: true)
    }

    private func step<Content: View>(_ n: Int, _ title: String, done: Bool, tag: String? = nil,
                                     @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                if done {
                    Circle().fill(Peacock.feather)
                    Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                } else {
                    Circle().fill(Peacock.action)
                    Text("\(n)").font(PFont.callout.weight(.bold)).foregroundStyle(Peacock.onOrange)
                }
            }
            .frame(width: 28, height: 28)
            .accessibilityLabel(done ? "Step \(n), done" : "Step \(n)")
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(title).font(PFont.headline)
                    if let tag { Chip(text: tag, symbol: "info.circle", tint: Peacock.goldLight) }
                }
                content()
            }
            Spacer(minLength: 0)
        }
        .peacockCard()
    }

    /// Looks at the cable every two seconds while the window is open.
    private func watchCable() async {
        guard fixed == nil else { return }
        while !Task.isCancelled {
            // A closed window is only ordered out, so check before running adb.
            if AppDelegate.shared?.setupGuideVisible ?? true {
                cable = await offThePool { Self.probe() }
                model.power.refreshInBackground()
            }
            try? await Task.sleep(nanoseconds: 2_000_000_000)
        }
    }

    nonisolated static func probe() -> Cable {
        guard let adb = findTool("adb") else { return .noTools }
        let states = runTool(adb, ["devices"], timeout: 8).output.split(separator: "\n").dropFirst()
            .compactMap { line -> (serial: String, state: String)? in
                let parts = line.split(separator: "\t")
                return parts.count == 2 ? (String(parts[0]), String(parts[1])) : nil
            }
            .filter { PowerMode.isUSB($0.serial) }
        if let phone = states.first(where: { $0.state == "device" }) {
            return .ready(appInstalled: AppModel.installedPackage(adb: adb, serial: phone.serial) != nil)
        }
        return states.contains { $0.state == "unauthorized" } ? .unauthorized : .none
    }
}
