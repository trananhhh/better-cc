import SwiftUI

/// Current usage state across quota windows.
struct UsageSnapshot: Sendable {
    // 5-hour rolling window
    let fiveHourTokens: Int
    let fiveHourLimit: Int
    let fiveHourResetAt: Date?       // when the window expires

    // Weekly
    let weeklyTokens: Int
    let weeklyLimit: Int

    // Burn rate
    let burnRatePerHour: Double
    let estimatedMinutesToLimit: Int?

    let lastUpdated: Date

    // MARK: - Computed

    var fiveHourPercent: Double {
        guard fiveHourLimit > 0 else { return 0 }
        return min(Double(fiveHourTokens) / Double(fiveHourLimit), 1.0)
    }

    var weeklyPercent: Double {
        guard weeklyLimit > 0 else { return 0 }
        return min(Double(weeklyTokens) / Double(weeklyLimit), 1.0)
    }

    var fiveHourColor: Color { colorFor(fiveHourPercent) }
    var weeklyColor: Color { colorFor(weeklyPercent) }

    /// Minutes until 5-hour window resets (nil if no active window)
    var minutesUntilReset: Int? {
        guard let reset = fiveHourResetAt else { return nil }
        let seconds = reset.timeIntervalSinceNow
        guard seconds > 0 else { return nil }
        return Int(seconds / 60)
    }

    static let empty = UsageSnapshot(
        fiveHourTokens: 0, fiveHourLimit: 88_000,
        fiveHourResetAt: nil,
        weeklyTokens: 0, weeklyLimit: 2_000_000,
        burnRatePerHour: 0, estimatedMinutesToLimit: nil,
        lastUpdated: .distantPast
    )

    private func colorFor(_ pct: Double) -> Color {
        if pct < 0.5 { return .green }
        if pct < 0.8 { return .yellow }
        return .red
    }
}
