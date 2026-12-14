import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let notifier = Notifier()
    private lazy var model = TimerModel(notifier: notifier)
    private var panel: FloatingPanel?
    private var statusItem: StatusItemController?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Preferences.register()
        notifier.setUp()

        statusItem = StatusItemController(model: model) { [unowned self] in self.makeMenu() }
        let panel = FloatingPanel(rootView: WidgetView(model: model)) { [unowned self] in self.makeMenu() }
        self.panel = panel
        if Preferences.showWidget {
            panel.orderFrontRegardless()
        }

        model.onTick = { [weak self] in self?.statusItem?.refresh() }
        model.start()
        enableLaunchAtLoginOnFirstRun()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return false
    }

    /// The menu shown by the status bar icon and by a right click on the widget.
    func makeMenu() -> NSMenu {
        let menu = NSMenu()
        let status = NSMenuItem(title: model.display.summary, action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Restart session"), #selector(resetSession)))
        menu.addItem(item(Preferences.showWidget ? String(localized: "Hide widget") : String(localized: "Show widget"), #selector(toggleWidget)))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Settings…"), #selector(openSettings), key: ","))
        let quit = NSMenuItem(title: String(localized: "Quit Mindfulness Timer"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
        return menu
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func resetSession() {
        model.resetSession()
    }

    @objc private func toggleWidget() {
        Preferences.showWidget.toggle()
        if Preferences.showWidget {
            panel?.orderFrontRegardless()
        } else {
            panel?.orderOut(nil)
        }
    }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
            window.title = String(localized: "Settings")
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate()
        settingsWindow?.makeKeyAndOrderFront(nil)
        settingsWindow?.orderFrontRegardless()
    }

    private func enableLaunchAtLoginOnFirstRun() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: Preferences.loginItemConfiguredKey),
              Bundle.main.bundlePath.hasPrefix("/Applications/") else { return }
        if LoginItem.set(true) {
            defaults.set(true, forKey: Preferences.loginItemConfiguredKey)
        }
    }
}
