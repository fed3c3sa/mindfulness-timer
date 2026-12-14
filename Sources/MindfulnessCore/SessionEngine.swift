import Foundation

/// The user's durations, in seconds.
public struct TimerSettings: Equatable, Sendable {
    /// How long a work session lasts before the first break alert.
    public var sessionLength: TimeInterval
    /// How long a pause must last to count as a full break.
    public var breakLength: TimeInterval
    /// Seconds without any input after which the time counts as pause.
    public var idleThreshold: TimeInterval
    /// How often the alert repeats while you keep working past the session.
    public var reminderInterval: TimeInterval

    public init(
        sessionLength: TimeInterval = 25 * 60,
        breakLength: TimeInterval = 5 * 60,
        idleThreshold: TimeInterval = 60,
        reminderInterval: TimeInterval = 60
    ) {
        self.sessionLength = sessionLength
        self.breakLength = breakLength
        self.idleThreshold = idleThreshold
        self.reminderInterval = reminderInterval
    }
}

public enum Phase: Equatable, Sendable {
    /// Waiting for the first keystroke or click.
    case ready
    /// A session is running.
    case working
    /// Paused since \`since\`, the last input before the pause.
    case onBreak(since: Date)
}

public enum EngineEvent: Equatable, Sendable {
    /// A new session started from zero.
    case sessionStarted
    /// Input came back before the pause became a full break: the session goes on.
    case sessionResumed
    /// The session is over: time for a break. \`isReminder\` is false for the first alert.
    case breakDue(isReminder: Bool)
    /// No input for the idle threshold, or the Mac went away: the pause began.
    case breakStarted
    /// The pause reached the break length. \`wasDue\` tells whether the session had already ended.
    case breakCompleted(wasDue: Bool)
}

/// The rules of the timer, free of AppKit so they can be tested.
///
/// Call \`update(now:idle:away:)\` about once a second with the seconds since the last
/// keyboard, mouse or trackpad input. The engine never sees what was typed.
public struct SessionEngine: Sendable {
    /// Input younger than this counts as "the user just did something".
    public static let freshInputWindow: TimeInterval = 2
    /// The most work time one update can add (protects against stalled timers).
    public static let maxStep: TimeInterval = 5
    /// A gap between updates this long means the Mac slept, and nobody types on a sleeping Mac.
    public static let sleepGap: TimeInterval = 30

    public var settings: TimerSettings
    public private(set) var phase: Phase = .ready
    /// Work counted in the current session.
    public private(set) var workTime: TimeInterval = 0
    /// When the last break alert fired in this session.
    public private(set) var lastBreakAlert: Date?

    private var lastUpdate: Date?
    private var lastSeenInput: Date?

    public init(settings: TimerSettings = TimerSettings()) {
        self.settings = settings
    }

    public var isOverdue: Bool { phase == .working && workTime >= settings.sessionLength }
    public var remainingWork: TimeInterval { max(0, settings.sessionLength - workTime) }
    public var overdueBy: TimeInterval { max(0, workTime - settings.sessionLength) }

    public func breakElapsed(at now: Date) -> TimeInterval {
        guard case .onBreak(let since) = phase else { return 0 }
        return max(0, now.timeIntervalSince(since))
    }

    public func breakRemaining(at now: Date) -> TimeInterval {
        max(0, settings.breakLength - breakElapsed(at: now))
    }

    /// Drops the current session; the next input starts a new one.
    public mutating func reset() {
        phase = .ready
        workTime = 0
        lastBreakAlert = nil
    }

    /// Advances the timer.
    /// - Parameters:
    ///   - now: the current time, from a monotonic clock that keeps counting during sleep.
    ///   - idle: seconds since the last keyboard, mouse or trackpad input.
    ///   - away: the Mac is asleep, locked or showing another user's session.
    @discardableResult
    public mutating func update(now: Date, idle: TimeInterval, away: Bool = false) -> [EngineEvent] {
        let idle = max(0, idle)
        let lastInput = now.addingTimeInterval(-idle)
        let freshInput = !away && idle < Self.freshInputWindow
        let gap = lastUpdate.map { max(0, now.timeIntervalSince($0)) } ?? 0
        let step = min(gap, Self.maxStep)
        var events: [EngineEvent] = []

        if phase == .working, gap >= Self.sleepGap, let previous = lastUpdate {
            // Updates stopped (the Mac slept): the pause began at the last input
            // seen before the gap.
            let since = min(lastSeenInput ?? previous, previous)
            workTime = max(0, workTime - previous.timeIntervalSince(since))
            phase = .onBreak(since: since)
            events.append(.breakStarted)
        }
        lastUpdate = now
        lastSeenInput = lastInput

        switch phase {
        case .ready:
            if freshInput {
                startSession()
                events.append(.sessionStarted)
            }

        case .working:
            if away || idle >= settings.idleThreshold {
                // The seconds since the last input were pause, not work.
                workTime = max(0, workTime + step - idle)
                phase = .onBreak(since: lastInput)
                events.append(.breakStarted)
                if breakElapsed(at: now) >= settings.breakLength {
                    events.append(completeBreak())
                }
            } else {
                workTime += step
                events += checkBreakDue(now: now, idle: idle)
            }

        case .onBreak(let since):
            let end = freshInput ? lastInput : now
            if end.timeIntervalSince(since) >= settings.breakLength {
                events.append(completeBreak())
                if freshInput {
                    startSession()
                    events.append(.sessionStarted)
                }
            } else if freshInput {
                phase = .working
                events.append(.sessionResumed)
                events += checkBreakDue(now: now, idle: idle)
            }
        }
        return events
    }

    private mutating func checkBreakDue(now: Date, idle: TimeInterval) -> [EngineEvent] {
        guard workTime >= settings.sessionLength else {
            lastBreakAlert = nil // the session was made longer in Settings
            return []
        }
        // Alert only while you are actually working, never into an idle stretch
        // that may still turn into a pause.
        guard idle < Self.freshInputWindow else { return [] }
        guard let last = lastBreakAlert else {
            lastBreakAlert = now
            return [.breakDue(isReminder: false)]
        }
        guard now.timeIntervalSince(last) >= settings.reminderInterval else { return [] }
        lastBreakAlert = now
        return [.breakDue(isReminder: true)]
    }

    private mutating func completeBreak() -> EngineEvent {
        let wasDue = lastBreakAlert != nil
        reset()
        return .breakCompleted(wasDue: wasDue)
    }

    private mutating func startSession() {
        phase = .working
        workTime = 0
        lastBreakAlert = nil
    }
}
