import Foundation
import MindfulnessCore
import UserNotifications

@MainActor
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    private var breakAlertIDs: [String] = []

    /// Nil when running outside an app bundle (e.g. \`swift run\`), where the API would crash.
    private var center: UNUserNotificationCenter? {
        Bundle.main.bundleIdentifier == nil ? nil : UNUserNotificationCenter.current()
    }

    func setUp() {
        guard let center else { return }
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound]) { granted, error in
            if let error {
                logger.error("Notification permission error: \(error.localizedDescription, privacy: .public)")
            }
            logger.info("Notifications allowed: \(granted)")
        }
    }

    func breakDue(isReminder: Bool, settings: TimerSettings, overdueBy: TimeInterval) {
        let breakMinutes = Self.minutes(settings.breakLength)
        if isReminder {
            let late = max(1, Self.minutes(overdueBy))
            post(
                title: String(localized: "Still working?"),
                body: String(localized: "The session ended \(late) min ago. Take a \(breakMinutes)-minute break."),
                isBreakAlert: true
            )
        } else {
            post(
                title: String(localized: "Time for a break"),
                body: String(localized: "You've worked for \(Self.minutes(settings.sessionLength)) minutes. Step away for \(breakMinutes) minutes: stand up, breathe, look into the distance."),
                isBreakAlert: true
            )
        }
    }

    func breakOver(settings: TimerSettings) {
        post(
            title: String(localized: "Break complete"),
            body: String(localized: "A new \(Self.minutes(settings.sessionLength))-minute session starts when you get back."),
            isBreakAlert: false
        )
    }

    /// Removes the break alerts from Notification Center once you are on a break.
    func clearBreakAlerts() {
        guard !breakAlertIDs.isEmpty else { return }
        center?.removeDeliveredNotifications(withIdentifiers: breakAlertIDs)
        breakAlertIDs.removeAll()
    }

    private func post(title: String, body: String, isBreakAlert: Bool) {
        guard let center else { return }
        if isBreakAlert {
            clearBreakAlerts() // keep only the latest alert in Notification Center
        }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let id = (isBreakAlert ? "break-due-" : "break-over-") + UUID().uuidString
        if isBreakAlert {
            breakAlertIDs.append(id)
        }
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil)) { error in
            if let error {
                logger.error("Notification failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private static func minutes(_ seconds: TimeInterval) -> Int {
        Int((seconds / 60).rounded())
    }

    // Show banners even though the app counts as active.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
