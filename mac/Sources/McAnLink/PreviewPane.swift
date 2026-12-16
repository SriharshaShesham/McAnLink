import AppKit
import AVKit
import Quartz
import SwiftUI

// MARK: - What the pane shows

/// One photo, video or file shown in the preview pane on the right of
/// Photos and Files.
struct PreviewItem: Equatable {
    enum Kind { case image, video, other }
    /// Cache key: "photo:<id>" or "file:<path>".
    let key: String
    let name: String
    let size: Int64
    let date: Date
    let kind: Kind
    var thumb: NSImage? = nil
    var duration: TimeInterval? = nil

    /// Bigger files wait for a click instead of copying over straight away.
    static let autoLoadLimit: Int64 = 500 * 1024 * 1024
    var loadsByItself: Bool { size <= Self.autoLoadLimit }

    static func kind(forName name: String) -> Kind {
        switch (name as NSString).pathExtension.lowercased() {
        case "jpg", "jpeg", "png", "heic", "heif", "gif", "webp", "bmp", "tif", "tiff", "dng": .image
        case "mp4", "mov", "m4v", "3gp", "3gpp": .video
        default: .other
        }
    }

    static func == (a: PreviewItem, b: PreviewItem) -> Bool { a.key == b.key && a.size == b.size }
}

// MARK: - Cache

/// Files copied from the phone for previewing, kept while the app runs in a
/// private temporary folder that's emptied at launch and at quit.
@MainActor
final class PreviewCache: ObservableObject {
    enum State: Equatable { case loading(Double), ready(URL), failed }
    /// Set directly only by tests.
    @Published var states: [String: State] = [:]

    nonisolated static let folder: URL = FileManager.default.temporaryDirectory.appendingPathComponent("McAnLink-preview", isDirectory: true)

    init() {
        Self.clear()
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { _ in
            PreviewCache.clear()
        }
    }

    nonisolated static func clear() { try? FileManager.default.removeItem(at: folder) }

    func state(_ key: String) -> State? { states[key] }

    /// Copies the item over once; later calls reuse the copy.
    func load(_ key: String, name: String, fetch: @escaping (@escaping @MainActor (Double) -> Void) async -> URL?) {
        if case .ready(let url) = states[key], FileManager.default.fileExists(atPath: url.path) { return }
        if case .loading = states[key] { return }
        states[key] = .loading(0)
        Task {
            let source = await fetch { [weak self] fraction in
                guard let self, case .loading = self.states[key] else { return }
                self.states[key] = .loading(fraction)
            }
            guard let source else { states[key] = .failed; return }
            let dir = Self.folder.appendingPathComponent(UUID().uuidString, isDirectory: true)
            let target = dir.appendingPathComponent(name.replacingOccurrences(of: "/", with: "_"))
            do {
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                try FileManager.default.moveItem(at: source, to: target)
                states[key] = .ready(target)
            } catch {
                states[key] = .failed
            }
        }
    }

    /// Drops a deleted item's copy.
    func forget(_ key: String) {
        if case .ready(let url) = states[key] { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        states[key] = nil
    }
}

// MARK: - The pane

struct PreviewPane: View {
    let item: PreviewItem
    @ObservedObject var cache: PreviewCache
    let load: () -> Void
    let onDownload: () -> Void
    let onDelete: (() -> Void)?
    let onClose: () -> Void
    var onPrevious: (() -> Void)? = nil
    var onNext: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon).foregroundStyle(Peacock.goldLight)
                Text(item.name).font(PFont.headline).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 4)
                if onPrevious != nil || onNext != nil {
                    navButton("chevron.left", "Previous (←)", onPrevious)
                    navButton("chevron.right", "Next (→)", onNext)
                }
                Button(action: onClose) { Image(systemName: "xmark.circle.fill").font(PFont.title3) }
                    .buttonStyle(.plain).foregroundStyle(Peacock.muted).help("Close the preview")
            }
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 14).fill(Peacock.midnight.opacity(0.6)))
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Peacock.gold.opacity(0.35)))
            details
            HStack(spacing: 10) {
                Button(action: onDownload) { Label("Download", systemImage: "arrow.down.circle") }
                    .buttonStyle(PeacockPrimaryButtonStyle())
                    .help("Save to Downloads › McAnLink")
                if let onDelete {
                    Button(role: .destructive, action: onDelete) { Label("Delete", systemImage: "trash") }
                        .buttonStyle(PeacockSecondaryButtonStyle())
                        .foregroundStyle(Peacock.orangeText)
                        .help("Delete from the phone")
                }
                Spacer()
            }
        }
        .padding(14)
        .background(
            ZStack {
                Peacock.ground
                RadialGradient(colors: [Peacock.teal.opacity(0.25), .clear], center: .topTrailing, startRadius: 0, endRadius: 320)
            }
        )
        .onAppear { if item.loadsByItself { load() } }
        .onChange(of: item.key) { _, _ in if item.loadsByItself { load() } }
    }

    private var icon: String {
        switch item.kind { case .image: "photo"; case .video: "film"; case .other: "doc" }
    }

    private func navButton(_ symbol: String, _ help: String, _ action: (() -> Void)?) -> some View {
        Button { action?() } label: { Image(systemName: symbol).frame(width: 22, height: 22) }
            .buttonStyle(.plain).foregroundStyle(action == nil ? Peacock.muted.opacity(0.4) : Peacock.goldLight)
            .disabled(action == nil).help(help)
    }

    @ViewBuilder private var content: some View {
        switch cache.state(item.key) {
        case .ready(let url):
            switch item.kind {
            case .image: LocalImage(url: url, placeholder: item.thumb)
            case .video: VideoPlayerView(url: url)
            case .other: QuickLookView(url: url)
            }
        case .loading(let fraction):
            waiting {
                Text(fraction > 0 ? "Copying from the phone… \(Int(fraction * 100))%" : "Copying from the phone…")
                    .font(PFont.caption.monospacedDigit()).foregroundStyle(Peacock.ivory)
                ProgressView(value: fraction).tint(Peacock.orange).frame(maxWidth: 220)
            }
        case .failed:
            waiting {
                Text("Couldn't get it from the phone").font(PFont.callout).foregroundStyle(Peacock.orangeText)
                Button("Try again", action: load).buttonStyle(PeacockSecondaryButtonStyle())
            }
        case nil:
            waiting {
                Text("\(ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file)) is large to copy over Wi-Fi.")
                    .font(PFont.caption).foregroundStyle(Peacock.muted).multilineTextAlignment(.center)
                Button(item.kind == .video ? "Load video" : "Load preview", action: load).buttonStyle(PeacockPrimaryButtonStyle())
            }
        }
    }

    /// The thumbnail (or an icon) dimmed behind a status.
    private func waiting<C: View>(@ViewBuilder _ status: () -> C) -> some View {
        ZStack {
            if let t = item.thumb {
                Image(nsImage: t).resizable().scaledToFit().opacity(0.35).blur(radius: 2)
            } else {
                Image(nsImage: NSWorkspace.shared.icon(for: .init(filenameExtension: (item.name as NSString).pathExtension) ?? .data))
                    .resizable().scaledToFit().frame(maxWidth: 96, maxHeight: 96).opacity(0.6)
            }
            VStack(spacing: 10) { status() }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 12).fill(Peacock.midnight.opacity(0.75)))
        }
        .padding(12)
    }

    private var details: some View {
        HStack(spacing: 14) {
            detail("calendar", item.date.formatted(date: .abbreviated, time: .shortened))
            detail("internaldrive", ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file))
            if let d = item.duration { detail("timer", Self.duration(d)) }
        }
        .font(PFont.caption.monospacedDigit()).foregroundStyle(Peacock.muted)
    }

    private func detail(_ symbol: String, _ text: String) -> some View {
        Label(text, systemImage: symbol).labelStyle(.titleAndIcon).lineLimit(1)
    }

    static func duration(_ t: TimeInterval) -> String {
        let s = Int(t.rounded())
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
}

// MARK: - Content views

/// A picture from disk, decoded once per file.
struct LocalImage: View {
    let url: URL
    var placeholder: NSImage?
    @State private var image: NSImage?
    @State private var loadedURL: URL?

    var body: some View {
        Group {
            if let image = image ?? placeholder { Image(nsImage: image).resizable().scaledToFit() }
            else { ProgressView() }
        }
        .padding(6)
        .task(id: url) {
            guard loadedURL != url else { return }
            let u = url
            let decoded = await Task.detached { NSImage(contentsOf: u) }.value
            image = decoded
            loadedURL = u
        }
    }
}

/// AVKit's player: play, pause, seeking, volume and full screen.
struct VideoPlayerView: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> AVPlayerView {
        let view = AVPlayerView()
        view.controlsStyle = .inline
        view.showsFullScreenToggleButton = true
        view.player = AVPlayer(url: url)
        return view
    }

    func updateNSView(_ view: AVPlayerView, context: Context) {
        if (view.player?.currentItem?.asset as? AVURLAsset)?.url != url {
            view.player?.pause()
            view.player = AVPlayer(url: url)
        }
    }

    static func dismantleNSView(_ view: AVPlayerView, coordinator: ()) {
        view.player?.pause()
        view.player = nil
    }
}

/// Quick Look for documents, audio and anything else macOS can show.
struct QuickLookView: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> QLPreviewView {
        let view = QLPreviewView(frame: .zero, style: .normal) ?? QLPreviewView()
        view.autostarts = true
        view.previewItem = url as NSURL
        return view
    }

    func updateNSView(_ view: QLPreviewView, context: Context) {
        if (view.previewItem as? NSURL) as URL? != url { view.previewItem = url as NSURL }
    }

    static func dismantleNSView(_ view: QLPreviewView, coordinator: ()) { view.close() }
}

// MARK: - Resizable side pane

/// The main content with a side pane on the right whose width follows a drag
/// handle, remembered per screen under [widthKey].
struct ResizableSidePane<Main: View, Side: View>: View {
    let showSide: Bool
    @ViewBuilder let main: () -> Main
    @ViewBuilder let side: () -> Side
    @AppStorage private var width: Double
    @State private var dragStart: Double?
    @State private var hovering = false
    private let minWidth: Double = 280

    init(widthKey: String, defaultWidth: Double = 380, showSide: Bool,
         @ViewBuilder main: @escaping () -> Main, @ViewBuilder side: @escaping () -> Side) {
        self.showSide = showSide
        self.main = main
        self.side = side
        _width = AppStorage(wrappedValue: defaultWidth, widthKey)
    }

    var body: some View {
        GeometryReader { geo in
            let maxWidth = max(minWidth, geo.size.width * 2 / 3)
            let w = min(max(width, minWidth), maxWidth)
            HStack(spacing: 0) {
                main().frame(maxWidth: .infinity, maxHeight: .infinity)
                if showSide {
                    handle
                        .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                            .onChanged { v in
                                let start = dragStart ?? w
                                dragStart = start
                                width = min(max(start - v.translation.width, minWidth), maxWidth)
                            }
                            .onEnded { _ in dragStart = nil })
                    side().frame(width: w).frame(maxHeight: .infinity)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
        }
    }

    private var handle: some View {
        ZStack {
            Rectangle().fill(Peacock.gold.opacity(hovering || dragStart != nil ? 0.7 : 0.3)).frame(width: 1)
            Capsule().fill(hovering || dragStart != nil ? Peacock.orange : Peacock.gold.opacity(0.6))
                .frame(width: 4, height: 36)
        }
        .frame(width: 10)
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .onHover { inside in
            hovering = inside
            if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
        }
        .help("Drag to resize")
    }
}
