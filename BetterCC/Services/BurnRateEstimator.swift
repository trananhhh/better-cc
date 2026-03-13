import Foundation

/// Estimates token consumption rate and time remaining before hitting quota limits.
struct BurnRateEstimator: Sendable {

    /// Tokens per hour based on activity in the last `windowHours` hours.
    /// Returns 0 if no entries exist in the window.
    func tokensPerHour(entries: [TokenEntry], windowHours: Int = 1) -> Double {
        guard windowHours > 0 else { return 0 }
        let cutoff = Date().addingTimeInterval(-Double(windowHours) * 3600)
        let windowEntries = entries.filter { $0.timestamp >= cutoff }
        guard !windowEntries.isEmpty else { return 0 }

        let totalTokens = windowEntries.reduce(0) { $0 + $1.quotaTokens }
        return Double(totalTokens) / Double(windowHours)
    }

    /// Minutes until `limit` is reached at `ratePerHour` tokens/hour.
    /// Returns nil if rate is zero or limit already exceeded.
    func minutesToLimit(currentTokens: Int, limit: Int, ratePerHour: Double) -> Int? {
        guard ratePerHour > 0, currentTokens < limit else { return nil }
        let remaining = limit - currentTokens
        let hours = Double(remaining) / ratePerHour
        let minutes = Int(hours * 60)
        return minutes > 0 ? minutes : nil
    }
}
