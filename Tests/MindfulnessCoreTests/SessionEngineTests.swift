import Foundation
import Testing
@testable import MindfulnessCore

/// Drives the engine one second at a time, like the app's timer.
struct Simulation {
    var engine: SessionEngine
    var now = Date(timeIntervalSinceReferenceDate: 0)
    var lastInput = Date.distantPast
    var events: [EngineEvent] = []

    init(_ settings: TimerSettings) {
        engine = SessionEngine(settings: settings)
    }

    /// Advances \`seconds\` seconds. \`typing\` puts an input in every second.
    mutating func run(_ seconds: Int, typing: Bool, away: Bool = false) {
        for _ in 0..<seconds {
            now += 1
            if typing { lastInput = now }
            events += engine.update(now: now, idle: now.timeIntervalSince(lastInput), away: away)
        }
    }

    /// Jumps ahead with no updates, as when the Mac sleeps, then delivers one update.
    mutating func sleep(_ seconds: TimeInterval, wakeWithInput: Bool) {
        now += seconds
        if wakeWithInput { lastInput = now }
        events += engine.update(now: now, idle: now.timeIntervalSince(lastInput))
    }

    mutating func take() -> [EngineEvent] {
        defer { events = [] }
        return events
    }
}

private let standard = TimerSettings(sessionLength: 600, breakLength: 180, idleThreshold: 60, reminderInterval: 60)

@Test func staysReadyUntilFirstInput() {
    var sim = Simulation(standard)
    sim.run(30, typing: false)
    #expect(sim.engine.phase == .ready)
    #expect(sim.take().isEmpty)
    sim.run(1, typing: true)
    #expect(sim.engine.phase == .working)
    #expect(sim.take() == [.sessionStarted])
}

@Test func alertsAtSessionEndThenEveryMinuteWhileWorking() {
    var sim = Simulation(standard)
    sim.run(1, typing: true)
    sim.run(599, typing: true)
    #expect(sim.take() == [.sessionStarted])
    #expect(!sim.engine.isOverdue)
    sim.run(1, typing: true)
    #expect(sim.take() == [.breakDue(isReminder: false)])
    #expect(sim.engine.isOverdue)
    sim.run(59, typing: true)
    #expect(sim.take().isEmpty)
    sim.run(1, typing: true)
    #expect(sim.take() == [.breakDue(isReminder: true)])
    sim.run(60, typing: true)
    #expect(sim.take() == [.breakDue(isReminder: true)])
}

@Test func remindsOnlyIfYouKeptWorking() {
    let settings = TimerSettings(sessionLength: 60, breakLength: 300, idleThreshold: 120, reminderInterval: 60)
    var sim = Simulation(settings)
    sim.run(61, typing: true)
    #expect(sim.take() == [.sessionStarted, .breakDue(isReminder: false)])
    sim.run(90, typing: false)
    #expect(sim.take().isEmpty)
    #expect(sim.engine.phase == .working)
    sim.run(1, typing: true)
    #expect(sim.take() == [.breakDue(isReminder: true)])
}

@Test func idleMidSessionIsPauseAndShortPauseResumes() {
    var sim = Simulation(standard)
    sim.run(300, typing: true)
    #expect(sim.engine.workTime == 299)
    sim.run(59, typing: false)
    #expect(sim.engine.phase == .working)
    sim.run(1, typing: false)
    #expect(sim.take() == [.sessionStarted, .breakStarted])
    #expect(sim.engine.workTime == 299)
    #expect(sim.engine.phase == .onBreak(since: Date(timeIntervalSinceReferenceDate: 300)))
    sim.run(30, typing: false)
    sim.run(1, typing: true)
    #expect(sim.take() == [.sessionResumed])
    #expect(sim.engine.phase == .working)
    #expect(sim.engine.workTime == 299)
}

@Test func fullBreakResetsTheSession() {
    var sim = Simulation(standard)
    sim.run(120, typing: true)
    sim.run(179, typing: false)
    #expect(sim.take() == [.sessionStarted, .breakStarted])
    sim.run(1, typing: false)
    #expect(sim.take() == [.breakCompleted(wasDue: false)])
    #expect(sim.engine.phase == .ready)
    #expect(sim.engine.workTime == 0)
    sim.run(1, typing: true)
    #expect(sim.take() == [.sessionStarted])
}

@Test func breakAfterTheAlertIsReportedAsDue() {
    let settings = TimerSettings(sessionLength: 60, breakLength: 120, idleThreshold: 30, reminderInterval: 60)
    var sim = Simulation(settings)
    sim.run(61, typing: true)
    sim.run(120, typing: false)
    #expect(sim.take() == [.sessionStarted, .breakDue(isReminder: false), .breakStarted, .breakCompleted(wasDue: true)])
}

@Test func breakShorterThanIdleThresholdCompletesAtOnce() {
    let settings = TimerSettings(sessionLength: 600, breakLength: 30, idleThreshold: 60, reminderInterval: 60)
    var sim = Simulation(settings)
    sim.run(10, typing: true)
    sim.run(60, typing: false)
    #expect(sim.take() == [.sessionStarted, .breakStarted, .breakCompleted(wasDue: false)])
    #expect(sim.engine.phase == .ready)
}

@Test func lockingTheScreenIsPauseAndInputWhileAwayIsIgnored() {
    var sim = Simulation(standard)
    sim.run(100, typing: true)
    sim.run(1, typing: false, away: true)
    #expect(sim.take() == [.sessionStarted, .breakStarted])
    sim.run(10, typing: true, away: true)
    #expect(sim.take().isEmpty)
    sim.run(1, typing: true)
    #expect(sim.take() == [.sessionResumed])
}

@Test func longSleepIsAFullBreak() {
    var sim = Simulation(standard)
    sim.run(100, typing: true)
    sim.sleep(3600, wakeWithInput: true)
    #expect(sim.take() == [.sessionStarted, .breakStarted, .breakCompleted(wasDue: false), .sessionStarted])
    #expect(sim.engine.workTime == 0)
}

@Test func shortSleepResumesTheSession() {
    var sim = Simulation(standard)
    sim.run(100, typing: true)
    sim.sleep(60, wakeWithInput: true)
    #expect(sim.take() == [.sessionStarted, .breakStarted, .sessionResumed])
    #expect(sim.engine.workTime == 99)
}

@Test func comingBackEarlyWhileOverdueRemindsAgain() {
    let settings = TimerSettings(sessionLength: 60, breakLength: 300, idleThreshold: 60, reminderInterval: 60)
    var sim = Simulation(settings)
    sim.run(61, typing: true)
    sim.run(70, typing: false)
    #expect(sim.take() == [.sessionStarted, .breakDue(isReminder: false), .breakStarted])
    sim.run(1, typing: true)
    #expect(sim.take() == [.sessionResumed, .breakDue(isReminder: true)])
}

@Test func noAlertIntoAnIdleStretch() {
    var sim = Simulation(standard)
    sim.run(570, typing: true)
    sim.run(60, typing: false)        // the session ends while you are idle
    #expect(sim.take() == [.sessionStarted, .breakStarted])
    #expect(sim.engine.workTime == 569)
    sim.run(1, typing: true)
    sim.run(30, typing: true)
    #expect(sim.take() == [.sessionResumed])
    sim.run(1, typing: true)
    #expect(sim.take() == [.breakDue(isReminder: false)])
}

@Test func alertWaitsForTheNextInput() {
    let settings = TimerSettings(sessionLength: 60, breakLength: 300, idleThreshold: 120, reminderInterval: 60)
    var sim = Simulation(settings)
    sim.run(50, typing: true)
    sim.run(30, typing: false)        // crosses 60 s of work while reading
    #expect(sim.take() == [.sessionStarted])
    #expect(sim.engine.isOverdue)
    sim.run(1, typing: true)
    #expect(sim.take() == [.breakDue(isReminder: false)])
}

@Test func longerSessionInSettingsClearsTheAlert() {
    var sim = Simulation(standard)
    sim.run(601, typing: true)
    #expect(sim.take() == [.sessionStarted, .breakDue(isReminder: false)])
    sim.engine.settings.sessionLength = 1200
    sim.run(1, typing: true)
    #expect(sim.engine.lastBreakAlert == nil)
    #expect(!sim.engine.isOverdue)
    sim.run(599, typing: true)
    #expect(sim.take() == [.breakDue(isReminder: false)])
}

@Test func resetDropsTheSession() {
    var sim = Simulation(standard)
    sim.run(700, typing: true)
    sim.engine.reset()
    #expect(sim.engine.phase == .ready)
    #expect(sim.engine.workTime == 0)
    #expect(sim.engine.lastBreakAlert == nil)
}
