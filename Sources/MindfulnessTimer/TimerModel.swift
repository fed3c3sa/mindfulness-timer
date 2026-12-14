import AppKit
import CoreGraphics
import MindfulnessCore
import Observation
import os
import SwiftUI

let logger = Logger(subsystem: "io.github.fed3c3sa.MindfulnessTimer", category: "timer")

/// Ticks once a second, feeds the engine with the system idle time and turns
/// its events into notifications.
@MainActor
@Observable
final class TimerModel {
    private(set) var engine = SessionEngine(settings: Preferences.timerSettings)
    private(set) var now = TimerModel.monotonicNow()

    @ObservationIgnored var onTick: (() -> Void)?
    @ObservationIgnored private let notifier: Notifier
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var activity: NSObjectProtocol?
    @ObservationIgnored private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    @ObservationIgnored private var awayReasons: Set<AwayReason> = []

    enum AwayReason: Hashable {
        case sleep, display, locked, otherUser
    }

    init(notifier: Notifier) {
        self.notifier = notifier
    }

    func start() {
        // Keep the one-second timer precise: no App Nap for a background app.
        activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep,
            reason: "Counts work sessions and pauses"
        )
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tick()
            }
        }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        observeSystem()
        logger.notice("Started, idle for \(Self.secondsSinceLastInput(), privacy: .public) s")
        tick()
    }

    func resetSession() {
        engine.reset()
        notifier.clearBreakAlerts()
        tick()
    }

    private func tick() {
        now = Self.monotonicNow()
        engine.settings = Preferences.timerSettings
        let events = engine.update(now: now, idle: Self.secondsSinceLastInput(), away: !awayReasons.isEmpty)
        for event in events {
            handle(event)
        }
        onTick?()
    }

    private func handle(_ event: EngineEvent) {
        logger.notice("\(String(describing: event), privacy: .public)")
        switch event {
        case .breakDue(let isReminder):
            notifier.breakDue(isReminder: isReminder, settings: engine.settings, overdueBy: engine.overdueBy)
        case .breakStarted:
            notifier.clearBreakAlerts()
        case .breakCompleted(let wasDue):
            if wasDue {
                notifier.breakOver(settings: engine.settings)
            }
        case .sessionStarted, .sessionResumed:
            break
        }
    }

    /// A clock that never jumps with time zone or clock changes and keeps counting during sleep.
    private static func monotonicNow() -> Date {
        Date(timeIntervalSinceReferenceDate: TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC)) / 1_000_000_000)
    }

    /// Seconds since the last keyboard, mouse or trackpad event. Reads no event
    /// content, so it needs no Accessibility or Input Monitoring permission.
    private static func secondsSinceLastInput() -> TimeInterval {
        CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: CGEventType(rawValue: ~0)!)
    }

    // MARK: Sleep, lock and user switching count as pause

    private func setAway(_ reason: AwayReason, _ isAway: Bool) {
        if isAway {
            awayReasons.insert(reason)
        } else {
            awayReasons.remove(reason)
        }
        tick()
    }

    private func observeSystem() {
        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, NSWorkspace.willSleepNotification) { $0.setAway(.sleep, true) }
        observe(workspace, NSWorkspace.didWakeNotification) { $0.setAway(.sleep, false) }
        observe(workspace, NSWorkspace.screensDidSleepNotification) { $0.setAway(.display, true) }
        observe(workspace, NSWorkspace.screensDidWakeNotification) { $0.setAway(.display, false) }
        observe(workspace, NSWorkspace.sessionDidResignActiveNotification) { $0.setAway(.otherUser, true) }
        observe(workspace, NSWorkspace.sessionDidBecomeActiveNotification) { $0.setAway(.otherUser, false) }
        let distributed = DistributedNotificationCenter.default()
        observe(distributed, Notification.Name("com.apple.screenIsLocked")) { $0.setAway(.locked, true) }
        observe(distributed, Notification.Name("com.apple.screenIsUnlocked")) { $0.setAway(.locked, false) }
    }

    private func observe(
        _ center: NotificationCenter,
        _ name: Notification.Name,
        _ handler: @escaping @MainActor @Sendable (TimerModel) -> Void
    ) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                handler(self)
            }
        }
        observers.append((center, token))
    }
}

/// What the widget and the menu show.
struct WidgetDisplay: Equatable {
    var caption: String
    var time: String
    var progress: Double
    var tint: Color
    var symbol: String
    var isAlert: Bool
    var countsDown: Bool
    var summary: String
}

extension TimerModel {
    var display: WidgetDisplay { WidgetDisplay(engine: engine, now: now) }
}

extension WidgetDisplay {
    init(engine: SessionEngine, now: Date) {
        let settings = engine.settings
        switch engine.phase {
        case .ready:
            self = WidgetDisplay(
                caption: String(localized: "Ready"),
                time: Self.clock(settings.sessionLength, roundingUp: true),
                progress: 0,
                tint: .gray,
                symbol: "leaf",
                isAlert: false,
                countsDown: true,
                summary: String(localized: "Ready: the session starts when you type or click")
            )
        case .working where engine.isOverdue:
            let late = Self.clock(engine.overdueBy, roundingUp: false)
            self = WidgetDisplay(
                caption: String(localized: "Take a break"),
                time: "+" + late,
                progress: 1,
                tint: .orange,
                symbol: "cup.and.saucer.fill",
                isAlert: true,
                countsDown: false,
                summary: String(localized: "Session ended \(late) ago: take a break")
            )
        case .working:
            let left = Self.clock(engine.remainingWork, roundingUp: true)
            self = WidgetDisplay(
                caption: String(localized: "Session"),
                time: left,
                progress: engine.workTime / max(settings.sessionLength, 1),
                tint: .accentColor,
                symbol: "timer",
                isAlert: false,
                countsDown: true,
                summary: String(localized: "Session running: break in \(left)")
            )
        case .onBreak:
            let left = Self.clock(engine.breakRemaining(at: now), roundingUp: true)
            self = WidgetDisplay(
                caption: String(localized: "On a break"),
                time: left,
                progress: engine.breakElapsed(at: now) / max(settings.breakLength, 1),
                tint: .mint,
                symbol: "figure.mind.and.body",
                isAlert: false,
                countsDown: true,
                summary: String(localized: "On a break: \(left) to go")
            )
        }
    }

    static func clock(_ seconds: TimeInterval, roundingUp: Bool) -> String {
        let total = max(0, Int(roundingUp ? seconds.rounded(.up) : seconds.rounded(.down)))
        let hours = total / 3600
        let minutes = total % 3600 / 60
        let secs = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, secs)
            : String(format: "%d:%02d", minutes, secs)
    }
}
