import SwiftUI

struct MainPopoverView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(spacing: 0) {
            HeaderView()

            Divider()

            if appState.processMonitor.instances.isEmpty {
                EmptyStateView(
                    icon: "terminal",
                    title: "No Active Sessions",
                    subtitle: "Claude Code sessions will appear here"
                )
            } else {
                SessionListView()
            }

            Divider()

            FooterView()
        }
        .padding(.vertical, 8)
        .onAppear {
            appState.startMonitoring()
        }
    }
}

struct FooterView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        HStack {
            Text(appState.statusText)
                .font(.caption2)
                .foregroundStyle(.secondary)

            Spacer()

            if appState.processMonitor.orphanedCount > 0 {
                Button("Kill Orphans (\(appState.processMonitor.orphanedCount))") {
                    appState.processMonitor.killAllOrphaned()
                }
                .font(.caption)
                .buttonStyle(.plain)
                .foregroundStyle(.red)
            }

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .font(.caption)
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }
}

#Preview {
    MainPopoverView()
        .environment(AppState())
        .frame(width: 420, height: 520)
}
