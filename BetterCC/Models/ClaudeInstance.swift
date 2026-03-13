import Foundation

struct ClaudeInstance: Identifiable, Sendable {
    let id: Int32  // main process PID
    var process: ClaudeProcess
    var mcpServers: [ClaudeProcess]

    var totalMemoryMB: Double {
        process.memoryMB + mcpServers.reduce(0) { $0 + $1.memoryMB }
    }

    var mcpCount: Int { mcpServers.count }
    var isOrphaned: Bool { process.isOrphaned }

    /// Display name based on process type and command
    var displayName: String {
        "\(process.type.rawValue) (\(process.id))"
    }

    /// Total memory including all children
    var totalMemoryDisplay: String {
        let total = totalMemoryMB
        if total >= 1024 {
            return String(format: "%.1f GB", total / 1024)
        }
        return String(format: "%.0f MB", total)
    }
}
