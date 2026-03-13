import SwiftUI

struct MainPopoverView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState

        VStack(spacing: 0) {
            HeaderView()
            Divider()
            customTabBar
            Divider()
            tabContent
            Divider()
            FooterView()
        }
        .padding(.vertical, 8)
        .onAppear {
            appState.startMonitoring()
        }
    }

    // MARK: - Custom Tab Bar

    private var customTabBar: some View {
        HStack(spacing: 0) {
            tabButton("Sessions", icon: "terminal", tab: .sessions)
            tabButton("MCP", icon: "server.rack", tab: .mcp)
            tabButton("Usage", icon: "chart.bar", tab: .usage)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    private func tabButton(_ label: String, icon: String, tab: AppTab) -> some View {
        Button {
            appState.selectedTab = tab
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.caption2)
                Text(label).font(.caption)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(appState.selectedTab == tab
                        ? Color.primary.opacity(0.1)
                        : Color.clear)
            )
            .foregroundStyle(appState.selectedTab == tab ? .primary : .secondary)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Tab Content

    @ViewBuilder
    private var tabContent: some View {
        switch appState.selectedTab {
        case .sessions:
            if !appState.processMonitor.hasLoadedOnce {
                VStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Scanning processes…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if appState.processMonitor.instances.isEmpty {
                EmptyStateView(
                    icon: "terminal",
                    title: "No Active Sessions",
                    subtitle: "Claude Code sessions will appear here"
                )
            } else {
                SessionListView()
            }
        case .mcp:
            MCPDashboardView()
        case .usage:
            UsageTabView()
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
