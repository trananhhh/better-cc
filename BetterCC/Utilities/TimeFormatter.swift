import Foundation

/// Static time formatting — no auto-updating, minutes granularity minimum.
enum TimeFormatter {
    /// "2m ago", "1h ago", "3d ago" — no seconds, no layout shift
    static func relativeShort(from date: Date) -> String {
        let seconds = Int(-date.timeIntervalSinceNow)
        if seconds < 60 { return "just now" }

        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes)m ago" }

        let hours = minutes / 60
        if hours < 24 { return "\(hours)h ago" }

        let days = hours / 24
        return "\(days)d ago"
    }
}
