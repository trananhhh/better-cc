import Foundation

struct ClaudeProcess: Identifiable, Hashable, Sendable {
    let id: Int32          // PID
    let parentId: Int32    // PPID
    let name: String       // short process name
    let command: String    // full command line
    var cpuPercent: Double
    var memoryMB: Double   // RSS in megabytes
    var uptime: String = "" // from ps etime (e.g. "02-16:43:00")
    var type: ProcessType
    var isOrphaned: Bool = false

    // Enriched context (set by SessionResolver)
    var workingDirectory: String?
    var projectName: String?
    var sessionId: String?
    var lastActivity: Date?
    var lastUserMessage: ChatMessage?
    var lastAssistantMessage: ChatMessage?

    /// Human-readable memory string
    var memoryDisplay: String {
        if memoryMB >= 1024 {
            return String(format: "%.1f GB", memoryMB / 1024)
        }
        return String(format: "%.0f MB", memoryMB)
    }

    /// Parse uptime string into human-friendly format
    var uptimeDisplay: String {
        formatEtime(uptime)
    }

    /// Whether this process appears idle (low CPU)
    var isIdle: Bool { cpuPercent < 1.0 }

    /// Extract session ID from --resume flag if present
    var resumeSessionId: String? {
        guard command.contains("--resume") else { return nil }
        let parts = command.split(separator: " ")
        guard let idx = parts.firstIndex(of: "--resume"),
              idx + 1 < parts.count else { return nil }
        return String(parts[idx + 1])
    }
}

/// Parse `ps` etime format: "DD-HH:MM:SS" or "HH:MM:SS" or "MM:SS"
private func formatEtime(_ etime: String) -> String {
    let trimmed = etime.trimmingCharacters(in: .whitespaces)
    guard !trimmed.isEmpty else { return "unknown" }

    // Format: "DD-HH:MM:SS" or "HH:MM:SS" or "MM:SS"
    if trimmed.contains("-") {
        let parts = trimmed.split(separator: "-")
        if let days = Int(parts[0]) {
            if days > 0 { return "\(days)d" }
        }
    }

    let timeParts = trimmed.replacingOccurrences(
        of: "^\\d+-", with: "", options: .regularExpression
    ).split(separator: ":")

    switch timeParts.count {
    case 3:
        if let h = Int(timeParts[0]), h > 0 { return "\(h)h \(timeParts[1])m" }
        return "\(timeParts[1])m"
    case 2:
        return "\(timeParts[0])m"
    default:
        return trimmed
    }
}
