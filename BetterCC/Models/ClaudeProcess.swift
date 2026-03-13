import Foundation

struct ClaudeProcess: Identifiable, Hashable, Sendable {
    let id: Int32          // PID
    let parentId: Int32    // PPID
    let name: String       // short process name
    let command: String    // full command line
    var cpuPercent: Double
    var memoryMB: Double   // RSS in megabytes
    var type: ProcessType
    var isOrphaned: Bool = false

    /// Human-readable memory string
    var memoryDisplay: String {
        if memoryMB >= 1024 {
            return String(format: "%.1f GB", memoryMB / 1024)
        }
        return String(format: "%.0f MB", memoryMB)
    }

    /// Extract short label from command for display
    var shortLabel: String {
        if command.contains("--resume") {
            let parts = command.split(separator: " ")
            if let idx = parts.firstIndex(of: "--resume"),
               idx + 1 < parts.count {
                let sessionId = String(parts[idx + 1])
                return String(sessionId.prefix(8))
            }
        }
        return name
    }
}
