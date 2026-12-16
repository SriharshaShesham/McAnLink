// Draws the app icon (a peacock feather eye on a midnight squircle) to a PNG.
// Usage: swift Scripts/make-icon.swift out.png   (Scripts/make-icon.sh builds the .icns)
import AppKit

let size: CGFloat = 1024
let image = NSImage(size: NSSize(width: size, height: size))
func c(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}
image.lockFocus()
let inset: CGFloat = 100
let tile = NSRect(x: inset, y: inset, width: size - 2 * inset, height: size - 2 * inset)
let squircle = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)

// Shadow and layered gradient ground.
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow(); shadow.shadowColor = c(0x000000, 0.45); shadow.shadowBlurRadius = 28; shadow.shadowOffset = NSSize(width: 0, height: -12)
shadow.set()
NSGradient(colors: [c(0x0B3D63), c(0x071A2B)])!.draw(in: squircle, angle: -90)
NSGraphicsContext.restoreGraphicsState()
NSGraphicsContext.saveGraphicsState()
squircle.addClip()
NSGradient(colors: [c(0x0E7C86, 0.55), c(0x0E7C86, 0)])!.draw(in: NSRect(x: tile.minX - 200, y: tile.midY - 200, width: tile.width + 400, height: tile.width + 400), relativeCenterPosition: NSPoint(x: 0, y: 0.35))

// Feather barbs: fine gold-green strokes fanning from the quill.
let center = NSPoint(x: tile.midX, y: tile.midY + 40)
for i in 0..<44 {
    let t = CGFloat(i) / 43
    let angle = (-.pi * 0.95) + t * .pi * 1.9 + .pi / 2
    let barb = NSBezierPath()
    barb.move(to: NSPoint(x: tile.midX, y: tile.minY + 40))
    barb.curve(to: NSPoint(x: center.x + cos(angle) * 360, y: center.y + sin(angle) * 360),
               controlPoint1: NSPoint(x: tile.midX, y: center.y - 80),
               controlPoint2: NSPoint(x: center.x + cos(angle) * 220, y: center.y + sin(angle) * 220))
    barb.lineWidth = 3
    c(i % 2 == 0 ? 0x138A6B : 0xD9A441, 0.32).setStroke()
    barb.stroke()
}
// Quill.
let quill = NSBezierPath()
quill.move(to: NSPoint(x: tile.midX, y: tile.minY - 10))
quill.line(to: center)
quill.lineWidth = 10
c(0xD9A441, 0.9).setStroke(); quill.stroke()

// The eye: nested ellipses green, gold, teal, deep blue.
func eye(_ w: CGFloat, _ h: CGFloat, _ dy: CGFloat, _ color: NSColor) {
    color.setFill()
    NSBezierPath(ovalIn: NSRect(x: center.x - w / 2, y: center.y - h / 2 + dy, width: w, height: h)).fill()
}
eye(470, 560, 0, c(0x138A6B))
eye(380, 450, 8, c(0xD9A441))
eye(300, 350, 16, c(0x0E7C86))
eye(200, 230, 26, c(0x0B3D63))
eye(120, 140, 34, c(0x071A2B))
// Saffron glint.
c(0xF07F2E).setFill()
NSBezierPath(ovalIn: NSRect(x: center.x - 22, y: center.y + 60, width: 44, height: 44)).fill()
NSGraphicsContext.restoreGraphicsState()

// Gold hairline rim.
c(0xD9A441, 0.85).setStroke()
let rim = NSBezierPath(roundedRect: tile.insetBy(dx: 6, dy: 6), xRadius: 180, yRadius: 180)
rim.lineWidth = 6; rim.stroke()
image.unlockFocus()

let rep = NSBitmapImageRep(data: image.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
