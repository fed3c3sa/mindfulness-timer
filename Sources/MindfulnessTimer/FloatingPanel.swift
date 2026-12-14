import AppKit
import SwiftUI

/// A small always-on-top window that can be dragged anywhere and remembers its place.
final class FloatingPanel: NSPanel {
    static let size = NSSize(width: 184, height: 60)
    static let cornerRadius: CGFloat = 20
    private static let frameName = "MindfulnessTimerWidget"

    init<Content: View>(rootView: Content, menuProvider: @escaping @MainActor () -> NSMenu) {
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        allowsToolTipsWhenApplicationIsInactive = true

        let hosting = WidgetHostingView(rootView: rootView)
        hosting.menuProvider = menuProvider
        hosting.sizingOptions = []
        contentView = Self.makeBackground(around: hosting)
        restorePosition()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    private static func makeBackground(around content: NSView) -> NSView {
        let bounds = NSRect(origin: .zero, size: size)
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView(frame: bounds)
            glass.cornerRadius = cornerRadius
            content.frame = bounds
            glass.contentView = content
            return glass
        }
        let effect = NSVisualEffectView(frame: bounds)
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = cornerRadius
        effect.layer?.cornerCurve = .continuous
        effect.layer?.masksToBounds = true
        content.frame = bounds
        content.autoresizingMask = [.width, .height]
        effect.addSubview(content)
        return effect
    }

    /// Back where you left it, or top right on the main screen the first time.
    private func restorePosition() {
        let restored = setFrameUsingName(Self.frameName)
        setContentSize(Self.size)
        if !restored || !isMostlyOnScreen {
            moveToDefaultPosition()
        }
        setFrameAutosaveName(Self.frameName)
    }

    /// A display was unplugged or rearranged: bring the widget back if it got lost.
    @objc private func screensChanged() {
        if !isMostlyOnScreen {
            moveToDefaultPosition()
        }
    }

    private var isMostlyOnScreen: Bool {
        NSScreen.screens.contains { screen in
            let visible = screen.frame.intersection(frame)
            return visible.width * visible.height >= frame.width * frame.height / 2
        }
    }

    private func moveToDefaultPosition() {
        guard let visible = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame else { return }
        setFrameOrigin(NSPoint(x: visible.maxX - frame.width - 16, y: visible.maxY - frame.height - 16))
    }
}

/// Drags the window on click and shows the app menu on right click.
final class WidgetHostingView<Content: View>: NSHostingView<Content> {
    var menuProvider: (@MainActor () -> NSMenu)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) {
            showMenu(for: event)
        } else {
            window?.performDrag(with: event)
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        showMenu(for: event)
    }

    private func showMenu(for event: NSEvent) {
        guard let menu = menuProvider?() else { return }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }
}
