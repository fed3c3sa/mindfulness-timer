// Composes the Mac App Store screenshots (2880 x 1800) from the --snapshot renders.
// Usage: swift scripts/make-screenshots.swift <render dir> <output dir> <en|it>
import AppKit

let args = CommandLine.arguments
guard args.count == 4 else { fatalError("usage: make-screenshots.swift <render dir> <output dir> <en|it>") }
let renders = URL(fileURLWithPath: args[1])
let output = URL(fileURLWithPath: args[2])
let lang = args[3]
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

let copy: [String: [(String, String)]] = [
    "en": [
        ("Breaks that start themselves", "A session starts at your first keystroke. When it's over, you get a gentle nudge."),
        ("Three settings. Nothing else.", "Session length, break length, and how much idle time counts as a break."),
    ],
    "it": [
        ("Le pause, da sole", "La sessione parte al primo tasto. Quando finisce, ti avvisa con garbo."),
        ("Tre impostazioni. Niente altro.", "Durata della sessione, della pausa e quanta inattività vale come pausa."),
    ],
]
let windowTitle = lang == "it" ? "Impostazioni" : "Settings"
let size = NSSize(width: 2880, height: 1800)

func image(_ name: String) -> NSImage {
    guard let image = NSImage(contentsOf: renders.appendingPathComponent(name)) else { fatalError("missing \(name)") }
    // Pixel size, not point size.
    let rep = image.representations[0]
    image.size = NSSize(width: rep.pixelsWide, height: rep.pixelsHigh)
    return image
}

func canvas(_ draw: () -> Void) -> Data {
    // Opaque RGB with no alpha channel, as the store wants.
    let context = CGContext(
        data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    NSGradient(
        starting: NSColor(srgbRed: 0.10, green: 0.36, blue: 0.35, alpha: 1),
        ending: NSColor(srgbRed: 0.03, green: 0.11, blue: 0.13, alpha: 1)
    )!.draw(in: NSRect(origin: .zero, size: size), angle: -90)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
}

func headline(_ title: String, _ subtitle: String) {
    let center = NSMutableParagraphStyle()
    center.alignment = .center
    let titleAttributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 124, weight: .bold),
        .foregroundColor: NSColor.white,
        .paragraphStyle: center,
    ]
    let subtitleAttributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 54, weight: .regular),
        .foregroundColor: NSColor.white.withAlphaComponent(0.72),
        .paragraphStyle: center,
    ]
    title.draw(in: NSRect(x: 0, y: 1430, width: size.width, height: 170), withAttributes: titleAttributes)
    subtitle.draw(in: NSRect(x: 240, y: 1320, width: size.width - 480, height: 90), withAttributes: subtitleAttributes)
}

func shadowed(_ draw: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.45)
    shadow.shadowBlurRadius = 60
    shadow.shadowOffset = NSSize(width: 0, height: -24)
    shadow.set()
    draw()
    NSGraphicsContext.restoreGraphicsState()
}

let texts = copy[lang]!

// 1: the widget in its three states.
let first = canvas {
    headline(texts[0].0, texts[0].1)
    let names = ["widget-session.png", "widget-overdue.png", "widget-break.png"]
    let scale: CGFloat = 2.0
    let widgets = names.map(image)
    let widths = widgets.map { $0.size.width * scale }
    let gap: CGFloat = 80
    var x = (size.width - widths.reduce(0, +) - gap * CGFloat(widgets.count - 1)) / 2
    for widget in widgets {
        let rect = NSRect(x: x, y: 640, width: widget.size.width * scale, height: widget.size.height * scale)
        shadowed { widget.draw(in: rect) }
        x += rect.width + gap
    }
}
try first.write(to: output.appendingPathComponent("1-widget.png"))

// 2: the settings window.
let second = canvas {
    headline(texts[1].0, texts[1].1)
    let settings = image("settings.png")
    let scale: CGFloat = 1.38
    let content = NSSize(width: settings.size.width * scale, height: settings.size.height * scale)
    let titleBar: CGFloat = 84
    let frame = NSRect(x: (size.width - content.width) / 2, y: 70, width: content.width, height: content.height + titleBar)
    let window = NSBezierPath(roundedRect: frame, xRadius: 32, yRadius: 32)
    shadowed {
        NSColor(srgbRed: 0.16, green: 0.16, blue: 0.17, alpha: 1).setFill()
        window.fill()
    }
    NSGraphicsContext.saveGraphicsState()
    window.addClip()
    settings.draw(in: NSRect(x: frame.minX, y: frame.minY, width: content.width, height: content.height))
    NSGraphicsContext.restoreGraphicsState()
    let lights: [NSColor] = [
        NSColor(srgbRed: 1.00, green: 0.37, blue: 0.34, alpha: 1),
        NSColor(srgbRed: 1.00, green: 0.74, blue: 0.18, alpha: 1),
        NSColor(srgbRed: 0.16, green: 0.79, blue: 0.25, alpha: 1),
    ]
    for (i, color) in lights.enumerated() {
        color.setFill()
        NSBezierPath(ovalIn: NSRect(x: frame.minX + 34 + CGFloat(i) * 46, y: frame.maxY - titleBar / 2 - 14, width: 28, height: 28)).fill()
    }
    let center = NSMutableParagraphStyle()
    center.alignment = .center
    windowTitle.draw(
        in: NSRect(x: frame.minX, y: frame.maxY - titleBar / 2 - 24, width: frame.width, height: 48),
        withAttributes: [.font: NSFont.systemFont(ofSize: 34, weight: .semibold), .foregroundColor: NSColor.white.withAlphaComponent(0.85), .paragraphStyle: center]
    )
}
try second.write(to: output.appendingPathComponent("2-settings.png"))
print("Wrote screenshots to \(output.path)")
