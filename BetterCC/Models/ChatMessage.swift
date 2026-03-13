import Foundation

struct ChatMessage: Hashable, Sendable {
    let text: String
    let timestamp: Date

    /// Truncated to ~100 chars for display
    var displayText: String {
        if text.count <= 100 { return text }
        return String(text.prefix(100)) + "…"
    }
}
