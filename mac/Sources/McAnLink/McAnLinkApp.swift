import AppKit
import SwiftUI

@main
struct McAnLinkApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // The status item is the app's home. macOS 26 requires a visible
        // presence for anything that keeps running after its windows close.
        MenuBarExtra {
            MenuBarPanel()
                .environmentObject(appDelegate.model)
                .frame(width: 390)
        } label: {
            MenuBarIcon().environmentObject(appDelegate.model)
        }
        .menuBarExtraStyle(.window)
        .commands { AppCommands(model: appDelegate.model) }
    }
}

/// The app's menus: Settings (⌘,), the sections, and every phone action.
private struct AppCommands: Commands {
    @ObservedObject var model: AppModel

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button("Settings…") { AppDelegate.shared?.showMainWindow(section: .settings) }
                .keyboardShortcut(",")
        }
        CommandGroup(replacing: .newItem) {
            Button("McAnLink Window") { AppDelegate.shared?.showMainWindow() }
                .keyboardShortcut("0")
        }
        CommandMenu("Go") {
            // Settings has ⌘, in the app menu; the rest get ⌘1 to ⌘8.
            ForEach(Array(Section.allCases.filter { $0 != .settings }.enumerated()), id: \.element) { index, section in
                Button(section.rawValue) { AppDelegate.shared?.showMainWindow(section: section) }
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))))
            }
        }
        CommandMenu("Phone") {
            let linked = model.phone != nil
            Button(model.phoneStatus.doNotDisturb ? "Turn Off Silence" : "Silence Phone") { model.setPhoneDND(!model.phoneStatus.doNotDisturb) }
                .disabled(!linked || !model.has("FOCUS_SYNC"))
            Button("Ring Phone") { model.ringPhone() }.disabled(!linked)
            Button("Join Phone Hotspot") { model.joinHotspot() }.disabled(!linked || model.hotspot == nil)
            Button("Send Current Tab to Phone") { model.sendCurrentTabToPhone() }.disabled(!linked || !model.has("HANDOFF"))
            Button("Send Mac Clipboard to Phone") { model.pasteMacClipboardToPhone() }.disabled(!linked)
            Divider()
            Button("Take a Photo on Phone") { model.insertFromPhone("photo") }.disabled(!linked || !model.has("INSERT_FROM_PHONE"))
            Button("Scan a Document on Phone") { model.insertFromPhone("document") }.disabled(!linked || !model.has("INSERT_FROM_PHONE"))
            Button("Add a Sketch from Phone") { model.insertFromPhone("sketch") }.disabled(!linked || !model.has("INSERT_FROM_PHONE"))
            Divider()
            Button("Show Phone Screen") { AppDelegate.shared?.showMainWindow(section: .screen) }.disabled(!linked)
            Divider()
            if linked {
                Button("Disconnect") { model.disconnect() }
            } else {
                Button("Connect over USB") { model.connectOverUSB() }
                Button("Link a Phone…") { AppDelegate.shared?.showMainWindow(section: .home) }
            }
            Button("Setup Guide") { AppDelegate.shared?.showSetupGuide() }
        }
    }
}

/// Phone icon, plus a live update's short text (e.g. "3 min") while one is running.
private struct MenuBarIcon: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        if let live = model.liveUpdates.first, !live.short.isEmpty {
            Label(live.short, systemImage: "iphone.radiowaves.left.and.right")
        } else if model.callState?.state == "ringing" {
            Image(systemName: "phone.arrow.down.left.fill")
        } else {
            Image(systemName: model.phone == nil ? "iphone.slash" : "iphone")
        }
    }
}

/// Owns the model and the app's real windows.
///
/// McAnLink is a regular app (Dock icon and main window) that also keeps a
/// menu bar item while its windows are closed. SwiftUI's `openWindow` from
/// inside a MenuBarExtra panel either does nothing or opens the window behind
/// other apps, so windows are created here with AppKit and the app is
/// activated explicitly before showing them.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    let nav = Navigation()
    private var mainWindow: NSWindow?
    private var pairingWindow: NSWindow?
    private var setupWindow: NSWindow?

    /// The adaptor's instance. `NSApp.delegate` is SwiftUI's own proxy, never
    /// this class, so it can't be used to find us.
    private(set) static weak var shared: AppDelegate?

    override init() {
        super.init()
        AppDelegate.shared = self
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        MacSettings.apply(UserDefaults.standard.string(forKey: "appearance") ?? "dark")
        // Launched by clicking the app: show the window. `--background` (login
        // item) starts quietly in the menu bar.
        if !CommandLine.arguments.contains("--background") {
            showMainWindow()
            // First launch with nothing linked yet: walk through the setup.
            if !UserDefaults.standard.bool(forKey: "setupGuideShown") && model.store.phones.isEmpty { showSetupGuide() }
        }
        model.updater.start()
    }

    /// Clicking the Dock icon or opening the app again from Finder, Spotlight
    /// or `open` shows the window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func showMainWindow(section: Section? = nil) {
        if let section { nav.selection = section }
        let window = mainWindow ?? makeWindow(
            title: "McAnLink",
            size: NSSize(width: 1120, height: 740),
            minSize: NSSize(width: 920, height: 580),
            content: MainWindow().environmentObject(model).environmentObject(nav)
        )
        if mainWindow == nil, let screen = window.screen ?? NSScreen.main {
            // Open filling the screen (above the Dock, below the menu bar), like a
            // maximized window; the green button or a drag still resizes it.
            window.setFrame(screen.visibleFrame, display: true)
        }
        mainWindow = window
        bringToFront(window)
    }

    /// Settings live in the main window's sidebar.
    func showSettingsWindow() { showMainWindow(section: .settings) }

    func showPairingWindow() {
        let window = pairingWindow ?? makeWindow(
            title: "Link a phone",
            size: NSSize(width: 440, height: 400),
            minSize: NSSize(width: 440, height: 380),
            content: PairingView().environmentObject(model)
        )
        pairingWindow = window
        bringToFront(window)
    }

    func showSetupGuide() {
        let window = setupWindow ?? makeWindow(
            title: "Set up your phone",
            size: NSSize(width: 660, height: min(800, (NSScreen.main?.visibleFrame.height ?? 800) - 60)),
            minSize: NSSize(width: 600, height: 520),
            content: SetupGuideView().environmentObject(model)
        )
        setupWindow = window
        UserDefaults.standard.set(true, forKey: "setupGuideShown")
        bringToFront(window)
    }

    var setupGuideVisible: Bool { setupWindow?.isVisible ?? false }

    func closeSetupGuide() { setupWindow?.orderOut(nil) }

    /// The main window shows the code inline when it is open; otherwise the
    /// small pairing window does.
    func showPairing() {
        // The setup guide shows the code itself.
        if let guide = setupWindow, guide.isVisible { bringToFront(guide) }
        else if let main = mainWindow, main.isVisible { bringToFront(main) } else { showPairingWindow() }
    }

    func closePairingWindow() {
        pairingWindow?.orderOut(nil)
    }

    private func makeWindow<Content: View>(title: String, size: NSSize, minSize: NSSize, content: Content) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = title
        window.identifier = NSUserInterfaceItemIdentifier(title)
        window.contentMinSize = minSize
        window.titlebarAppearsTransparent = true
        window.backgroundColor = NSColor(Peacock.midnight)
        window.isReleasedWhenClosed = false
        let host = NSHostingController(rootView: content)
        // The window's size is ours (contentMinSize above), not the content's:
        // with SwiftUI's default sizing a tall view could grow the window past
        // the display, hiding its title bar and controls.
        host.sizingOptions = []
        window.contentViewController = host
        window.setContentSize(size)
        window.center()
        return window
    }

    private func bringToFront(_ window: NSWindow) {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }
}
