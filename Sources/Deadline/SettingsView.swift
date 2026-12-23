import ServiceManagement
import SwiftUI

struct SettingsView: View {
    let store: TimerStore
    let onBack: () -> Void

    @AppStorage(Speaker.enabledKey) private var voice = true
    @AppStorage(TimerStore.syncKey) private var syncs = true
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Settings")
                    .font(.title3.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: onBack) { Label("Back", systemImage: "chevron.left") }
                    .buttonStyle(PillButton(isProminent: false))
                    .keyboardShortcut(.cancelAction)
            }
            VStack(spacing: 0) {
                row("Open at login", "Start Deadline when you sign in to your Mac", "macwindow",
                    isOn: Binding(get: { opensAtLogin }, set: setLogin))
                Divider().padding(.leading, 54)
                row("Voice", "Speak reminders and finished tasks", "speaker.wave.2.fill", isOn: $voice)
                Divider().padding(.leading, 54)
                row("iCloud", "Keep tasks the same on all your Macs", "icloud.fill", isOn: $syncs)
            }
            .card()
            if let message = loginError ?? store.syncError {
                Text(message).font(.caption).foregroundStyle(.red)
            }
        }
        .padding(16)
        .onAppear { opensAtLogin = SMAppService.mainApp.status == .enabled }
        .onChange(of: syncs) { store.startSync() }
    }

    private func row(_ title: String, _ detail: String, _ symbol: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 30, height: 30)
                .background(Color.accentColor.opacity(0.16), in: RoundedRectangle(cornerRadius: 8))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).fontWeight(.medium)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Toggle(title, isOn: isOn)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
        }
        .padding(12)
    }

    private func setLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginError = nil
        } catch {
            loginError = "Open at login could not be changed. Check Login Items in System Settings."
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }
}
