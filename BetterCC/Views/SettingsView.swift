import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @State private var patchStatus: PatchStatus?
    @State private var isPatching = false
    @State private var patchMessage: String?

    private let refreshOptions: [(label: String, value: TimeInterval)] = [
        ("2 seconds", 2),
        ("5 seconds", 5),
        ("10 seconds", 10)
    ]

    var body: some View {
        @Bindable var state = appState

        Form {
            Section("Monitoring") {
                Picker("Refresh interval", selection: $state.refreshInterval) {
                    ForEach(refreshOptions, id: \.value) { option in
                        Text(option.label).tag(option.value)
                    }
                }
                .pickerStyle(.menu)
            }

            vietnameseInputSection

            Section("System") {
                Toggle("Launch at Login", isOn: $state.launchAtLogin)
                    .onChange(of: appState.launchAtLogin) { _, enabled in
                        setLaunchAtLogin(enabled)
                    }
            }

            Section("About") {
                LabeledContent("Version", value: appVersion)
                LabeledContent("App", value: Constants.appName)
            }
        }
        .formStyle(.grouped)
        .onAppear {
            syncLaunchAtLoginState()
            checkVietnamesePatch()
        }
    }

    // MARK: - Vietnamese Input Section

    @ViewBuilder
    private var vietnameseInputSection: some View {
        Section {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Vietnamese IME Fix")
                    Text(patchStatusLabel)
                        .font(.caption)
                        .foregroundStyle(patchStatusColor)
                }

                Spacer()

                if isPatching {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    patchActionButton
                }
            }

            if let message = patchMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Vietnamese Input")
        } footer: {
            Text("Fix Vietnamese typing (OpenKey, EVKey, Unikey) in Claude Code terminal.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }

    @ViewBuilder
    private var patchActionButton: some View {
        switch patchStatus {
        case .notPatched:
            Button("Fix Now") { applyVietnamesePatch() }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        case .patched:
            Button("Restore") { restoreVietnamesePatch() }
                .controlSize(.small)
        case .cliNotFound:
            Button("Retry") { checkVietnamesePatch() }
                .controlSize(.small)
        case .error:
            Button("Retry") { checkVietnamesePatch() }
                .controlSize(.small)
        case nil:
            ProgressView()
                .controlSize(.small)
        }
    }

    private var patchStatusLabel: String {
        switch patchStatus {
        case .patched: "Patched"
        case .notPatched: "Not patched"
        case .cliNotFound: "Claude Code not found"
        case .error(let msg): "Error: \(msg)"
        case nil: "Checking..."
        }
    }

    private var patchStatusColor: Color {
        switch patchStatus {
        case .patched: .green
        case .notPatched: .orange
        case .cliNotFound, .error: .red
        case nil: .secondary
        }
    }

    // MARK: - Patch Actions

    private func checkVietnamesePatch() {
        Task {
            patchStatus = await VietnameseInputPatcher.checkStatus()
        }
    }

    private func applyVietnamesePatch() {
        isPatching = true
        patchMessage = nil
        Task {
            let result = await VietnameseInputPatcher.applyPatch()
            isPatching = false
            switch result {
            case .success(let msg):
                patchStatus = .patched
                patchMessage = msg
            case .failure(let error):
                patchStatus = .error(error.localizedDescription)
                patchMessage = error.localizedDescription
            }
        }
    }

    private func restoreVietnamesePatch() {
        isPatching = true
        patchMessage = nil
        Task {
            let result = await VietnameseInputPatcher.restore()
            isPatching = false
            switch result {
            case .success(let msg):
                patchStatus = .notPatched
                patchMessage = msg
            case .failure(let error):
                patchStatus = .error(error.localizedDescription)
                patchMessage = error.localizedDescription
            }
        }
    }

    // MARK: - Other

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            appState.launchAtLogin = !enabled
        }
    }

    private func syncLaunchAtLoginState() {
        appState.launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}

#Preview {
    SettingsView()
        .environment(AppState())
}
