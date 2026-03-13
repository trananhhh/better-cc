import Foundation

/// Orchestrates JSONL parsing and quota calculations.
@MainActor
@Observable
final class UsageMonitor {
    var snapshot: UsageSnapshot = .empty
    var isLoading = false

    // Configurable tier limits
    var tier: UsageTier = .max5x

    private let parser = SessionJSONLParser()
    private let calculator = RollingWindowCalculator()
    private let estimator = BurnRateEstimator()

    func refresh() async {
        isLoading = true
        defer { isLoading = false }

        let since = Date().addingTimeInterval(-7 * 24 * 3600)
        let capturedParser = parser

        let entries = await Task.detached(priority: .utility) {
            capturedParser.parseEntries(since: since)
        }.value

        let fiveHour = calculator.quotaTokensInWindow(entries: entries, hours: 5)
        let weekly = calculator.quotaTokensThisWeek(entries: entries)
        let resetAt = calculator.fiveHourResetTime(entries: entries)
        let rate = estimator.tokensPerHour(entries: entries, windowHours: 1)
        let eta = estimator.minutesToLimit(
            currentTokens: fiveHour,
            limit: tier.fiveHourLimit,
            ratePerHour: rate
        )

        snapshot = UsageSnapshot(
            fiveHourTokens: fiveHour,
            fiveHourLimit: tier.fiveHourLimit,
            fiveHourResetAt: resetAt,
            weeklyTokens: weekly,
            weeklyLimit: tier.weeklyLimit,
            burnRatePerHour: rate,
            estimatedMinutesToLimit: eta,
            lastUpdated: .now
        )
    }
}

// MARK: - Tier Config

enum UsageTier: String, CaseIterable, Sendable {
    case pro = "Pro"
    case max5x = "Max 5x"
    case max20x = "Max 20x"

    var fiveHourLimit: Int {
        switch self {
        case .pro: 44_000
        case .max5x: 88_000
        case .max20x: 220_000
        }
    }

    var weeklyLimit: Int {
        switch self {
        case .pro: 500_000
        case .max5x: 2_000_000
        case .max20x: 8_000_000
        }
    }
}
