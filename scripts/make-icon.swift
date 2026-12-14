// Draws the app icon and writes Resources/AppIcon.icns (and a 1024 px PNG preview).
// Usage: swift scripts/make-icon.swift [AppIcon.icns] [preview.png]
import AppKit

let arguments = CommandLine.arguments
let icnsPath = arguments.count > 1 ? arguments[1] : "Resources/AppIcon.icns"
let previewPath = arguments.count > 2 ? arguments[2] : nil
let iconset = URL(fileURLWithPath: "build/AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func render(_ pixels: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    rep.size = NSSize(width: pixels, height: pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(pixels) / 1024

    // Rounded square on the standard macOS icon grid.
    let body = NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
    let shape = NSBezierPath(roundedRect: body, xRadius: 185 * s, yRadius: 185 * s)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
    shadow.shadowBlurRadius = 24 * s
    shadow.shadowOffset = NSSize(width: 0, height: -10 * s)
    shadow.set()
    NSColor.black.setFill()
    shape.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(
        starting: NSColor(srgbRed: 0.45, green: 0.88, blue: 0.78, alpha: 1),
        ending: NSColor(srgbRed: 0.09, green: 0.58, blue: 0.55, alpha: 1)
    )!.draw(in: shape, angle: -90)

    // Timer ring, three quarters full.
    let center = NSPoint(x: 512 * s, y: 512 * s)
    let radius = 268 * s
    let track = NSBezierPath()
    track.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
    track.lineWidth = 46 * s
    NSColor.white.withAlphaComponent(0.28).setStroke()
    track.stroke()
    let arc = NSBezierPath()
    arc.appendArc(withCenter: center, radius: radius, startAngle: 90, endAngle: -180, clockwise: true)
    arc.lineWidth = 46 * s
    arc.lineCapStyle = .round
    NSColor.white.setStroke()
    arc.stroke()

    // Leaf in the middle.
    let config = NSImage.SymbolConfiguration(pointSize: 220 * s, weight: .semibold)
        .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
    if let leaf = NSImage(systemSymbolName: "leaf.fill", accessibilityDescription: nil)?.withSymbolConfiguration(config) {
        let size = leaf.size
        leaf.draw(in: NSRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height))
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let sizes: [(String, Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32),
    ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256),
    ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]
for (name, pixels) in sizes {
    try render(pixels).write(to: iconset.appendingPathComponent("\(name).png"))
}
if let previewPath {
    try render(1024).write(to: URL(fileURLWithPath: previewPath))
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", icnsPath]
try iconutil.run()
iconutil.waitUntilExit()
print("Wrote \(icnsPath)")
