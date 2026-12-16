import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Dragging a phone file or photo out to Finder (or any app that takes file
/// promises). The file only exists on the phone, so the drag carries a file
/// promise; when it's dropped, the Mac fetches the file and writes it there.

/// What a promise needs, carried in the provider's userInfo so the writer
/// (called on a background queue) never touches main-actor state.
final class PhoneFilePromise: @unchecked Sendable {
    let name: String
    let fetch: @Sendable () async -> URL?
    init(name: String, fetch: @escaping @Sendable () async -> URL?) { self.name = name; self.fetch = fetch }
}

/// One shared delegate: NSFilePromiseProvider holds its delegate weakly, and a
/// row's view may scroll away mid-drag. Immutable apart from its queue.
final class PhoneFilePromiseWriter: NSObject, NSFilePromiseProviderDelegate, @unchecked Sendable {
    static let shared = PhoneFilePromiseWriter()
    private let queue: OperationQueue = {
        let q = OperationQueue()
        q.qualityOfService = .userInitiated
        q.maxConcurrentOperationCount = 4
        return q
    }()

    func filePromiseProvider(_ provider: NSFilePromiseProvider, fileNameForType fileType: String) -> String {
        (provider.userInfo as? PhoneFilePromise)?.name ?? "File"
    }

    func operationQueue(for provider: NSFilePromiseProvider) -> OperationQueue { queue }

    func filePromiseProvider(_ provider: NSFilePromiseProvider, writePromiseTo url: URL, completionHandler: @escaping (Error?) -> Void) {
        guard let promise = provider.userInfo as? PhoneFilePromise else {
            completionHandler(CocoaError(.fileNoSuchFile)); return
        }
        // Called on our operation queue; block it until the phone has sent the file.
        let done = DispatchSemaphore(value: 0)
        nonisolated(unsafe) var result: Error? = CocoaError(.fileReadUnknown)
        Task.detached {
            if let source = await promise.fetch() {
                do {
                    try? FileManager.default.removeItem(at: url)
                    try FileManager.default.moveItem(at: source, to: url)
                    result = nil
                } catch { result = error }
            }
            done.signal()
        }
        done.wait()
        completionHandler(result)
    }
}

/// An invisible layer over a phone row or tile: a click runs [onClick], a drag
/// starts a file-promise drag of [name].
struct PhoneDragSource: NSViewRepresentable {
    let name: String
    var image: NSImage? = nil
    var tooltip: String? = nil
    let fetch: @Sendable () async -> URL?
    let onClick: () -> Void
    /// When set, a second click within the double-click interval runs this too.
    var onDoubleClick: (() -> Void)? = nil

    func makeNSView(context: Context) -> PromiseDragView { PromiseDragView() }

    func updateNSView(_ view: PromiseDragView, context: Context) {
        view.name = name
        view.image = image
        view.fetch = fetch
        view.onClick = onClick
        view.onDoubleClick = onDoubleClick
        view.toolTip = tooltip
    }
}

final class PromiseDragView: NSView, NSDraggingSource {
    var name = ""
    var image: NSImage?
    var fetch: (@Sendable () async -> URL?)?
    var onClick: (() -> Void)?
    var onDoubleClick: (() -> Void)?
    private var downAt: NSPoint?
    private var dragging = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        downAt = convert(event.locationInWindow, from: nil)
        dragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = downAt, !dragging, let fetch else { return }
        let p = convert(event.locationInWindow, from: nil)
        guard hypot(p.x - start.x, p.y - start.y) > 4 else { return }
        dragging = true
        let ext = (name as NSString).pathExtension
        let type = UTType(filenameExtension: ext) ?? .data
        let provider = NSFilePromiseProvider(fileType: type.identifier, delegate: PhoneFilePromiseWriter.shared)
        provider.userInfo = PhoneFilePromise(name: name, fetch: fetch)
        let item = NSDraggingItem(pasteboardWriter: provider)
        let picture = image ?? NSWorkspace.shared.icon(for: type)
        let side: CGFloat = image == nil ? 48 : 96
        item.setDraggingFrame(NSRect(x: start.x - side / 2, y: start.y - side / 2, width: side, height: side), contents: picture)
        beginDraggingSession(with: [item], event: event, source: self)
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        // A finished drag is never also a click.
        downAt = nil
    }

    override func mouseUp(with event: NSEvent) {
        if !dragging, downAt != nil {
            if event.clickCount == 2, let onDoubleClick { onDoubleClick() } else { onClick?() }
        }
        downAt = nil
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? .copy : []
    }
}
