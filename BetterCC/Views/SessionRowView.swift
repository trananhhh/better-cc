import SwiftUI

struct SessionRowView: View {
    @Environment(AppState.self) private var appState
    let instance: ClaudeInstance
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            mainRow
            if isExpanded && hasLastChat {
                lastChatSection
            }
        }
        .background(rowBackground)
        .overlay(rowBorder)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .animation(nil, value: instance.process.cpuPercent)
        .animation(nil, value: instance.process.memoryMB)
    }

    private var hasLastChat: Bool {
        instance.process.lastUserMessage != nil
            || instance.process.lastAssistantMessage != nil
    }

    // MARK: - Main Row

    private var mainRow: some View {
        HStack(spacing: 10) {
            // Left: project info
            VStack(alignment: .leading, spacing: 3) {
                // Project name (bold) or fallback to type
                Text(instance.process.projectName ?? "PID \(instance.id)")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(1)

                // Metadata row
                HStack(spacing: 6) {
                    // Uptime (process creation time)
                    Label("Created \(instance.process.uptimeDisplay)", systemImage: "clock")

                    // MCP count
                    if instance.mcpCount > 0 {
                        Label("\(instance.mcpCount) MCP", systemImage: "server.rack")
                    }

                    // Idle badge
                    if instance.process.isIdle {
                        Text("IDLE")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(.orange.opacity(0.7)))
                            .animation(nil, value: instance.process.isIdle)
                    }

                    // Orphaned badge
                    if instance.isOrphaned {
                        Text("ORPHANED")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(.red))
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)

                // Last activity
                if let lastActivity = instance.process.lastActivity {
                    Label(
                        "Last chat \(TimeFormatter.relativeShort(from: lastActivity))",
                        systemImage: "message"
                    )
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                }
            }

            Spacer()

            // Right: stats + kill
            VStack(alignment: .trailing, spacing: 3) {
                Text(instance.totalMemoryDisplay)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(memoryColor)

                Text(String(format: "%.1f%% CPU", instance.process.cpuPercent))
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Text("PID \(instance.id)")
                    .font(.system(size: 9))
                    .foregroundStyle(.quaternary)
            }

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
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.2)) {
                isExpanded.toggle()
            }
        }
    }

    // MARK: - Last Chat Section

    private var lastChatSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider().padding(.horizontal, 10)

            if let userMsg = instance.process.lastUserMessage {
                chatBubble(
                    role: "You",
                    icon: "person.fill",
                    message: userMsg,
                    color: .blue
                )
            }

            if let assistantMsg = instance.process.lastAssistantMessage {
                chatBubble(
                    role: "Claude",
                    icon: "sparkles",
                    message: assistantMsg,
                    color: .purple
                )
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .padding(.top, 4)
    }

    private func chatBubble(
        role: String,
        icon: String,
        message: ChatMessage,
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 9))
                    .foregroundStyle(color)
                Text(role)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(color)
                Text("· \(TimeFormatter.relativeShort(from: message.timestamp))")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }

            Text(message.displayText)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Styling

    private var rowBackground: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(instance.isOrphaned
                ? Color.red.opacity(0.08)
                : Color.primary.opacity(0.04))
    }

    private var rowBorder: some View {
        RoundedRectangle(cornerRadius: 8)
            .stroke(instance.isOrphaned
                ? Color.red.opacity(0.2)
                : Color.clear, lineWidth: 1)
    }

    private var memoryColor: Color {
        if instance.totalMemoryMB > 500 { return .red }
        if instance.totalMemoryMB > 200 { return .orange }
        return .primary
    }
}
