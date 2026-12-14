import AppKit
import MindfulnessCore
import SwiftUI

/// Development aid: \`MindfulnessTimer --snapshot <dir>\` renders the settings window and
/// the widget in each state to PNG files, then quits. Used to check layouts and for the README.
@MainActor
enum Snapshot {
    static func runIfRequested() -> Bool {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--snapshot"), index + 1 < arguments.count else { return false }
        let directory = URL(fileURLWithPath: arguments[index + 1])
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        Preferences.register()

        render(SettingsView(), to: directory.appendingPathComponent("settings.png"))
        for (name, display) in sampleDisplays() {
            let card = WidgetContent(display: display)
                .background(.background, in: RoundedRectangle(cornerRadius: FloatingPanel.cornerRadius, style: .continuous))
                .padding(12)
            render(card, to: directory.appendingPathComponent("widget-\(name).png"))
        }
        return true
    }

    /// Real engine states, reached by simulating input second by second.
    private static func sampleDisplays() -> [(String, WidgetDisplay)] {
        let settings = Preferences.timerSettings
        var now = Date()
        var lastInput = now
        var engine = SessionEngine(settings: settings)

        func run(_ seconds: Int, typing: Bool) {
            for _ in 0..<seconds {
                now += 1
                if typing { lastInput = now }
                engine.update(now: now, idle: now.timeIntervalSince(lastInput))
            }
        }

        var samples: [(String, WidgetDisplay)] = [("ready", WidgetDisplay(engine: engine, now: now))]
        run(Int(settings.sessionLength * 0.4), typing: true)
        samples.append(("session", WidgetDisplay(engine: engine, now: now)))
        run(Int(settings.sessionLength * 0.6) + 185, typing: true)
        samples.append(("overdue", WidgetDisplay(engine: engine, now: now)))
        run(Int(settings.idleThreshold + settings.breakLength * 0.3), typing: false)
        samples.append(("break", WidgetDisplay(engine: engine, now: now)))
        return samples
    }

    private static func render<V: View>(_ view: V, to url: URL) {
        let hosting = NSHostingView(rootView: view)
        let size = hosting.fittingSize
        let window = NSWindow(
            contentRect: NSRect(x: -10_000, y: -10_000, width: size.width, height: size.height),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.contentView = hosting
        window.orderFrontRegardless()
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        if let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) {
            hosting.cacheDisplay(in: hosting.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: url)
            print("Wrote \(url.path)")
        }
        window.orderOut(nil)
    }
}
