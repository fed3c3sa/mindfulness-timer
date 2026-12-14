import AppKit

@main
@MainActor
enum MindfulnessTimerMain {
    static func main() {
        if Snapshot.runIfRequested() { return }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
}
