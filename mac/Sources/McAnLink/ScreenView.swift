import AppKit
import AVFoundation
import CoreImage
import CoreMedia
import VideoToolbox
import SwiftUI

/// Turns the phone's H.264 Annex B packets into frames on an
/// AVSampleBufferDisplayLayer (hardware decoded by the system).
final class H264Renderer: @unchecked Sendable {
    let layer = AVSampleBufferDisplayLayer()
    private var format: CMVideoFormatDescription?
    private var sps: Data?
    private var pps: Data?
    /// Samples since the last key frame, so `snapshot()` can decode the picture on screen.
    private var gop: [CMSampleBuffer] = []
    private let lock = NSLock()

    init() {
        layer.videoGravity = .resizeAspect
        layer.backgroundColor = NSColor.black.cgColor
    }

    func reset() {
        lock.lock(); defer { lock.unlock() }
        format = nil; sps = nil; pps = nil; gop = []
        DispatchQueue.main.async { self.layer.flushAndRemoveImage() }
    }

    /// Feed one packet (codec config or frame) in Annex B format.
    func feed(_ annexB: Data) {
        lock.lock(); defer { lock.unlock() }
        var frameNALs: [Data] = []
        var newSPS: Data?, newPPS: Data?
        for nal in Self.split(annexB) {
            guard let first = nal.first else { continue }
            switch first & 0x1F {
            case 7: newSPS = nal
            case 8: newPPS = nal
            case 9: continue          // access unit delimiter
            default: frameNALs.append(nal)
            }
        }
        if let s = newSPS, let p = newPPS, s != sps || p != pps {
            sps = s; pps = p
            format = Self.makeFormat(sps: s, pps: p)
        }
        guard let format, !frameNALs.isEmpty else { return }

        var avcc = Data()
        for nal in frameNALs {
            var length = UInt32(nal.count).bigEndian
            avcc.append(Data(bytes: &length, count: 4))
            avcc.append(nal)
        }
        guard let sample = Self.makeSample(avcc, format: format) else { return }
        if frameNALs.contains(where: { ($0.first ?? 0) & 0x1F == 5 }) { gop = [] }
        if gop.count < 600 { gop.append(sample) }
        DispatchQueue.main.async {
            if self.layer.status == .failed { self.layer.flush() }
            self.layer.enqueue(sample)
        }
    }

    /// The picture currently shown, decoded from the frames since the last key frame.
    func snapshot() -> CGImage? {
        let (samples, format) = lock.withLock { (gop, self.format) }
        guard let format, !samples.isEmpty else { return nil }
        var session: VTDecompressionSession?
        let attrs = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA] as CFDictionary
        guard VTDecompressionSessionCreate(allocator: nil, formatDescription: format, decoderSpecification: nil,
                                           imageBufferAttributes: attrs, outputCallback: nil,
                                           decompressionSessionOut: &session) == noErr, let session else { return nil }
        defer { VTDecompressionSessionInvalidate(session) }
        var last: CVImageBuffer?
        for sample in samples {
            VTDecompressionSessionDecodeFrame(session, sampleBuffer: sample, flags: [], infoFlagsOut: nil) { status, _, image, _, _ in
                if status == noErr, let image { last = image }
            }
        }
        VTDecompressionSessionWaitForAsynchronousFrames(session)
        guard let last else { return nil }
        let ci = CIImage(cvImageBuffer: last)
        return CIContext().createCGImage(ci, from: ci.extent)
    }

    private static func split(_ data: Data) -> [Data] {
        let bytes = [UInt8](data)
        var nals: [Data] = []
        var i = 0, start = -1
        while i + 2 < bytes.count {
            if bytes[i] == 0, bytes[i + 1] == 0, bytes[i + 2] == 1 {
                if start >= 0 {
                    var end = i
                    if end > start, bytes[end - 1] == 0 { end -= 1 }   // 4-byte start code
                    nals.append(Data(bytes[start..<end]))
                }
                i += 3; start = i
            } else {
                i += 1
            }
        }
        if start >= 0, start < bytes.count { nals.append(Data(bytes[start...])) }
        return nals
    }

    private static func makeFormat(sps: Data, pps: Data) -> CMVideoFormatDescription? {
        var format: CMVideoFormatDescription?
        let status: OSStatus = sps.withUnsafeBytes { spsBuf in
            pps.withUnsafeBytes { ppsBuf in
                let pointers: [UnsafePointer<UInt8>] = [
                    spsBuf.baseAddress!.assumingMemoryBound(to: UInt8.self),
                    ppsBuf.baseAddress!.assumingMemoryBound(to: UInt8.self),
                ]
                let sizes = [sps.count, pps.count]
                return CMVideoFormatDescriptionCreateFromH264ParameterSets(
                    allocator: kCFAllocatorDefault, parameterSetCount: 2,
                    parameterSetPointers: pointers, parameterSetSizes: sizes,
                    nalUnitHeaderLength: 4, formatDescriptionOut: &format)
            }
        }
        return status == noErr ? format : nil
    }

    private static func makeSample(_ avcc: Data, format: CMVideoFormatDescription) -> CMSampleBuffer? {
        var block: CMBlockBuffer?
        let length = avcc.count
        guard CMBlockBufferCreateWithMemoryBlock(allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: length,
                                                 blockAllocator: kCFAllocatorDefault, customBlockSource: nil, offsetToData: 0,
                                                 dataLength: length, flags: 0, blockBufferOut: &block) == noErr,
              let block else { return nil }
        let copied = avcc.withUnsafeBytes { CMBlockBufferReplaceDataBytes(with: $0.baseAddress!, blockBuffer: block, offsetIntoDestination: 0, dataLength: length) }
        guard copied == noErr else { return nil }
        var sample: CMSampleBuffer?
        var size = length
        guard CMSampleBufferCreateReady(allocator: kCFAllocatorDefault, dataBuffer: block, formatDescription: format,
                                        sampleCount: 1, sampleTimingEntryCount: 0, sampleTimingArray: nil,
                                        sampleSizeEntryCount: 1, sampleSizeArray: &size, sampleBufferOut: &sample) == noErr,
              let sample else { return nil }
        if let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true), CFArrayGetCount(attachments) > 0 {
            let dict = unsafeBitCast(CFArrayGetValueAtIndex(attachments, 0), to: CFMutableDictionary.self)
            CFDictionarySetValue(dict, Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(),
                                 Unmanaged.passUnretained(kCFBooleanTrue).toOpaque())
        }
        return sample
    }
}

/// What the screen view sends back to the model.
enum ScreenInput {
    case touch(action: Int, x: Double, y: Double)
    case scroll(x: Double, y: Double, h: Double, v: Double)
    case text(String)
    case key(Int)
    case button(Int)
}

/// Hosts the display layer and turns mouse and keyboard into phone input.
final class PhoneScreenNSView: NSView {
    var renderer: H264Renderer? { didSet { attachLayer() } }
    var videoSize = CGSize(width: 1080, height: 2400)
    var onInput: ((ScreenInput) -> Void)?
    /// Escape closes the phone screen (right-click and the Back button are Back).
    var onEscape: (() -> Void)?
    private var lastMove = Date.distantPast
    private var scrollAccumulator = CGSize.zero

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
    }
    required init?(coder: NSCoder) { fatalError() }

    private func attachLayer() {
        layer?.sublayers?.forEach { $0.removeFromSuperlayer() }
        guard let r = renderer else { return }
        r.layer.frame = bounds
        layer?.addSublayer(r.layer)
    }

    override func layout() {
        super.layout()
        renderer?.layer.frame = bounds
    }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// The aspect-fit rectangle the video occupies inside the view.
    private var videoRect: CGRect {
        guard videoSize.width > 0, videoSize.height > 0 else { return bounds }
        let scale = min(bounds.width / videoSize.width, bounds.height / videoSize.height)
        let w = videoSize.width * scale, h = videoSize.height * scale
        return CGRect(x: (bounds.width - w) / 2, y: (bounds.height - h) / 2, width: w, height: h)
    }

    private func normalized(_ event: NSEvent) -> (Double, Double)? {
        let p = convert(event.locationInWindow, from: nil)
        let r = videoRect
        guard r.contains(p) else { return nil }
        return (Double((p.x - r.minX) / r.width), Double(1 - (p.y - r.minY) / r.height))
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        guard let (x, y) = normalized(event) else { return }
        onInput?(.touch(action: 0, x: x, y: y))
    }
    override func mouseDragged(with event: NSEvent) {
        guard Date().timeIntervalSince(lastMove) > 0.016, let (x, y) = normalized(event) else { return }
        lastMove = Date()
        onInput?(.touch(action: 2, x: x, y: y))
    }
    override func mouseUp(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let r = videoRect
        let x = Double(min(max((p.x - r.minX) / r.width, 0), 1))
        let y = Double(min(max(1 - (p.y - r.minY) / r.height, 0), 1))
        onInput?(.touch(action: 1, x: x, y: y))
    }
    /// Right click is Back, as in Phone Link.
    override func rightMouseDown(with event: NSEvent) { onInput?(.button(1)) }

    override func scrollWheel(with event: NSEvent) {
        scrollAccumulator.width += event.scrollingDeltaX
        scrollAccumulator.height += event.scrollingDeltaY
        guard event.phase == .ended || event.momentumPhase == .ended || abs(scrollAccumulator.height) > 60 || abs(scrollAccumulator.width) > 60,
              let (x, y) = normalized(event) else { return }
        let v = Double(scrollAccumulator.height / max(bounds.height, 1)) * 3
        let h = Double(scrollAccumulator.width / max(bounds.width, 1)) * 3
        scrollAccumulator = .zero
        if abs(v) > 0.01 || abs(h) > 0.01 { onInput?(.scroll(x: x, y: y, h: h, v: v)) }
    }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 51: onInput?(.key(67))        // delete -> KEYCODE_DEL
        case 36, 76: onInput?(.key(66))    // return -> KEYCODE_ENTER
        case 53: onEscape?()                // escape -> close the screen
        default:
            if event.modifierFlags.contains(.command) { super.keyDown(with: event); return }
            if let chars = event.characters, !chars.isEmpty { onInput?(.text(chars)) }
        }
    }
}

struct PhoneScreenView: NSViewRepresentable {
    let renderer: H264Renderer
    let videoSize: CGSize
    let onInput: (ScreenInput) -> Void
    var onEscape: (() -> Void)? = nil

    func makeNSView(context: Context) -> PhoneScreenNSView {
        let view = PhoneScreenNSView()
        view.renderer = renderer
        view.onInput = onInput
        view.onEscape = onEscape
        view.videoSize = videoSize
        return view
    }

    func updateNSView(_ view: PhoneScreenNSView, context: Context) {
        if view.renderer !== renderer { view.renderer = renderer }
        view.videoSize = videoSize
        view.onInput = onInput
        view.onEscape = onEscape
    }
}
