import Foundation
import MindfulnessCore
import ServiceManagement

enum Preferences {
    static let sessionMinutesKey = "sessionMinutes"
    static let breakMinutesKey = "breakMinutes"
    static let idleSecondsKey = "idleSeconds"
    static let showWidgetKey = "showWidget"
    static let loginItemConfiguredKey = "loginItemConfigured"

    static let defaultSessionMinutes = 25
    static let defaultBreakMinutes = 5
    static let defaultIdleSeconds = 60

    static func register() {
        UserDefaults.standard.register(defaults: [
            sessionMinutesKey: defaultSessionMinutes,
            breakMinutesKey: defaultBreakMinutes,
            idleSecondsKey: defaultIdleSeconds,
            showWidgetKey: true,
        ])
    }

    static var timerSettings: TimerSettings {
        let defaults = UserDefaults.standard
        return TimerSettings(
            sessionLength: TimeInterval(max(1, defaults.integer(forKey: sessionMinutesKey)) * 60),
            breakLength: TimeInterval(max(1, defaults.integer(forKey: breakMinutesKey)) * 60),
            idleThreshold: TimeInterval(max(5, defaults.integer(forKey: idleSecondsKey)))
        )
    }

    static var showWidget: Bool {
        get { UserDefaults.standard.bool(forKey: showWidgetKey) }
        set { UserDefaults.standard.set(newValue, forKey: showWidgetKey) }
    }
}

enum LoginItem {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    /// Returns whether the login item ended up in the requested state.
    @discardableResult
    static func set(_ enabled: Bool) -> Bool {
        let service = SMAppService.mainApp
        do {
            if enabled {
                try service.register()
            } else {
                try service.unregister()
            }
        } catch {
            logger.error("Login item change failed: \(error.localizedDescription, privacy: .public)")
        }
        if enabled, service.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
        return isEnabled == enabled
    }
}
