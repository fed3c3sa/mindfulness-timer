import SwiftUI

struct SettingsView: View {
    @AppStorage(Preferences.sessionMinutesKey) private var sessionMinutes = Preferences.defaultSessionMinutes
    @AppStorage(Preferences.breakMinutesKey) private var breakMinutes = Preferences.defaultBreakMinutes
    @AppStorage(Preferences.idleSecondsKey) private var idleSeconds = Preferences.defaultIdleSeconds
    @State private var launchAtLogin = LoginItem.isEnabled

    var body: some View {
        Form {
            Section {
                stepperRow("Sessione", value: $sessionMinutes, range: 1...240, step: 1, unit: "min")
                stepperRow("Pausa", value: $breakMinutes, range: 1...60, step: 1, unit: "min")
            } header: {
                Text("Durata")
            } footer: {
                footnote("La sessione parte al primo tasto o clic. Quando finisce ricevi un avviso, ripetuto ogni minuto finché continui a lavorare.")
            }

            Section {
                stepperRow("Pausa dopo", value: $idleSeconds, range: 10...900, step: 10, unit: "s")
            } header: {
                Text("Inattività")
            } footer: {
                footnote("Dopo questi secondi senza tastiera, mouse o trackpad il tempo conta come pausa, anche a metà sessione. Se la pausa arriva alla durata impostata, la sessione successiva riparte da zero; se torni prima, riprende da dove era.")
            }

            Section {
                Toggle("Apri all'accesso", isOn: Binding(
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

    private func footnote(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
    }

    private func stepperRow(_ title: String, value: Binding<Int>, range: ClosedRange<Int>, step: Int, unit: String) -> some View {
        LabeledContent(title) {
            HStack(spacing: 10) {
                Text("\(value.wrappedValue) \(unit)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Stepper(title, value: value, in: range, step: step)
                    .labelsHidden()
            }
        }
    }
}
