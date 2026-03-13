import Foundation

/// Calculates token totals within rolling time windows.
struct RollingWindowCalculator: Sendable {

    /// Quota tokens used in the last `hours` hours.
    func quotaTokensInWindow(entries: [TokenEntry], hours: Int) -> Int {
        let cutoff = Date().addingTimeInterval(-Double(hours) * 3600)
        return entries
            .filter { $0.timestamp >= cutoff }
            .reduce(0) { $0 + $1.quotaTokens }
    }

    /// Quota tokens used since Monday 00:00 UTC of the current week.
    func quotaTokensThisWeek(entries: [TokenEntry]) -> Int {
        let weekStart = Self.currentWeekStart()
        return entries
            .filter { $0.timestamp >= weekStart }
            .reduce(0) { $0 + $1.quotaTokens }
    }

    /// Find when the 5-hour window resets (first message in window + 5 hours).
    func fiveHourResetTime(entries: [TokenEntry]) -> Date? {
        let cutoff = Date().addingTimeInterval(-5 * 3600)
        guard let first = entries.first(where: { $0.timestamp >= cutoff }) else {
            return nil
        }
        return first.timestamp.addingTimeInterval(5 * 3600)
    }

    // MARK: - Private

    private static func currentWeekStart() -> Date {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date())
        return calendar.date(from: components) ?? Date().addingTimeInterval(-7 * 24 * 3600)
    }
}
