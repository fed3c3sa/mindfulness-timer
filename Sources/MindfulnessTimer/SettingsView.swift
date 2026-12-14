import AppKit
import SwiftUI

struct SettingsView: View {
    @AppStorage(Preferences.sessionMinutesKey) private var sessionMinutes = Preferences.defaultSessionMinutes
    @AppStorage(Preferences.breakMinutesKey) private var breakMinutes = Preferences.defaultBreakMinutes
    @AppStorage(Preferences.idleSecondsKey) private var idleSeconds = Preferences.defaultIdleSeconds
    @State private var launchAtLogin = LoginItem.isEnabled

    var body: some View {
        Form {
            Section {
                stepperRow("Session", value: $sessionMinutes, range: 1...240, step: 1, unit: "min")
                stepperRow("Break", value: $breakMinutes, range: 1...60, step: 1, unit: "min")
            } header: {
                Text("Duration")
            } footer: {
                footnote("The session starts at the first keystroke or click. When it ends you get an alert, repeated every minute while you keep working.")
            }

            Section {
                stepperRow("Pause after", value: $idleSeconds, range: 10...900, step: 10, unit: "s")
            } header: {
                Text("Idle")
            } footer: {
                footnote("After this many seconds without keyboard, mouse or trackpad, the time counts as a break, even mid-session. If the break reaches its length, the next session starts from zero; if you come back sooner, it picks up where it left off.")
            }

            Section {
                Toggle("Open at login", isOn: Binding(
                    get: { launchAtLogin },
                    set: { enabled in
                        LoginItem.set(enabled)
                        launchAtLogin = LoginItem.isEnabled
                    }
                ))
                .toggleStyle(.switch)
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 415)
        // The window is reused: re-read the login item, it can change in System Settings.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            launchAtLogin = LoginItem.isEnabled
        }
    }

    private func footnote(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
    }

    private func stepperRow(_ title: LocalizedStringKey, value: Binding<Int>, range: ClosedRange<Int>, step: Int, unit: String) -> some View {
        LabeledContent(title) {
            HStack(spacing: 10) {
                Text(verbatim: "\(value.wrappedValue) \(unit)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Stepper(title, value: value, in: range, step: step)
                    .labelsHidden()
            }
        }
    }
}
