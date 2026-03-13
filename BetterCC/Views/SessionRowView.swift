import SwiftUI

struct SessionRowView: View {
    @Environment(AppState.self) private var appState
    let instance: ClaudeInstance
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            mainRow
            if isExpanded && !instance.mcpServers.isEmpty {
                mcpServerList
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(instance.isOrphaned
                    ? Color.red.opacity(0.08)
                    : Color.primary.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(instance.isOrphaned
                    ? Color.red.opacity(0.2)
                    : Color.clear, lineWidth: 1)
        )
    }

    // MARK: - Main Row

    private var mainRow: some View {
        HStack(spacing: 10) {
            // Type icon
            Image(systemName: instance.process.type.icon)
                .font(.title3)
                .foregroundStyle(instance.process.type.color)
                .frame(width: 24)

            // Info
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(instance.process.type.rawValue)
                        .font(.subheadline)
                        .fontWeight(.medium)

                    if instance.isOrphaned {
                        Text("ORPHANED")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(.red))
                    }
                }

                Text("PID \(instance.id) · \(instance.mcpCount) MCP")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Stats
            VStack(alignment: .trailing, spacing: 2) {
                Text(instance.totalMemoryDisplay)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(memoryColor)

                Text(String(format: "%.1f%% CPU", instance.process.cpuPercent))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Actions
            actionButtons
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.2)) {
                isExpanded.toggle()
            }
        }
    }

    // MARK: - MCP Server List

    private var mcpServerList: some View {
        VStack(spacing: 0) {
            Divider().padding(.horizontal, 10)

            ForEach(instance.mcpServers) { mcp in
                HStack(spacing: 8) {
                    Image(systemName: "server.rack")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(width: 16)

                    Text(mcp.name)
                        .font(.caption)
                        .lineLimit(1)

                    Spacer()

                    Text(mcp.memoryDisplay)
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    Button {
                        appState.processMonitor.killMCPServer(mcp)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Kill MCP server")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
            }
        }
        .padding(.bottom, 6)
    }

    // MARK: - Helpers

    private var actionButtons: some View {
        Button {
            appState.processMonitor.killInstance(instance)
        } label: {
            Image(systemName: "xmark.circle.fill")
                .font(.body)
                .foregroundStyle(.red.opacity(0.7))
        }
        .buttonStyle(.plain)
        .help("Kill instance and all MCP servers")
    }

    private var memoryColor: Color {
        if instance.totalMemoryMB > 500 { return .red }
        if instance.totalMemoryMB > 200 { return .orange }
        return .primary
    }
}
