import SwiftUI

/// Usage tab showing 5-hour window, weekly usage, burn rate, and reset countdown.
struct UsageTabView: View {
    @State private var monitor = UsageMonitor()

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                tierPicker
                fiveHourSection
                weeklySection
                burnRateSection
                footerSection
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .task { await monitor.refresh() }
    }

    // MARK: - Tier Picker

    private var tierPicker: some View {
        HStack {
            Text("Plan").font(.caption).foregroundStyle(.secondary)
            Picker("", selection: $monitor.tier) {
                ForEach(UsageTier.allCases, id: \.self) { tier in
                    Text(tier.rawValue).tag(tier)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: monitor.tier) {
                Task { await monitor.refresh() }
            }
        }
    }

    // MARK: - 5-Hour Window

    private var fiveHourSection: some View {
        usageCard {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("5-Hour Window")
                        .font(.caption).fontWeight(.medium)
                    percentBar(
                        pct: monitor.snapshot.fiveHourPercent,
                        color: monitor.snapshot.fiveHourColor
                    )
                    Text(tokenLabel(monitor.snapshot.fiveHourTokens, monitor.snapshot.fiveHourLimit))
                        .font(.system(size: 10)).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(Int(monitor.snapshot.fiveHourPercent * 100))%")
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .foregroundStyle(monitor.snapshot.fiveHourColor)
                    if let mins = monitor.snapshot.minutesUntilReset {
                        Text("Resets in \(formatReset(mins))")
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                    }
                }
            }
        }
    }

    // MARK: - Weekly

    private var weeklySection: some View {
        usageCard {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Weekly")
                        .font(.caption).fontWeight(.medium)
                    percentBar(
                        pct: monitor.snapshot.weeklyPercent,
                        color: monitor.snapshot.weeklyColor
                    )
                    Text(tokenLabel(monitor.snapshot.weeklyTokens, monitor.snapshot.weeklyLimit))
                        .font(.system(size: 10)).foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(Int(monitor.snapshot.weeklyPercent * 100))%")
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(monitor.snapshot.weeklyColor)
            }
        }
    }

    // MARK: - Burn Rate

    @ViewBuilder
    private var burnRateSection: some View {
        if monitor.snapshot.burnRatePerHour > 0 {
            usageCard {
                HStack {
                    Label(formatTokens(Int(monitor.snapshot.burnRatePerHour)) + "/hr",
                          systemImage: "flame")
                        .foregroundStyle(.orange)
                    Spacer()
                    if let eta = monitor.snapshot.estimatedMinutesToLimit {
                        Label(formatReset(eta) + " until limit",
                              systemImage: "hourglass")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.caption)
            }
        }
    }

    // MARK: - Footer

    private var footerSection: some View {
        HStack {
            if monitor.isLoading {
                ProgressView().controlSize(.small)
            } else {
                Button {
                    Task { await monitor.refresh() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise").font(.caption2)
                }
                .buttonStyle(.plain).foregroundStyle(.secondary)
            }
            Spacer()
            Text("Local JSONL data · limits are approximate")
                .font(.system(size: 9)).foregroundStyle(.quaternary)
        }
    }

    // MARK: - Helpers

    private func usageCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.04)))
    }

    private func percentBar(pct: Double, color: Color) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3).fill(color.opacity(0.15))
                RoundedRectangle(cornerRadius: 3)
                    .fill(color)
                    .frame(width: max(0, geo.size.width * min(pct, 1.0)))
            }
        }
        .frame(height: 6)
    }

    private func tokenLabel(_ used: Int, _ limit: Int) -> String {
        "\(formatTokens(used)) / \(formatTokens(limit)) tokens"
    }

    private func formatTokens(_ count: Int) -> String {
        if count >= 1_000_000 { return String(format: "%.1fM", Double(count) / 1_000_000) }
        if count >= 1_000 { return String(format: "%.1fK", Double(count) / 1_000) }
        return "\(count)"
    }

    private func formatReset(_ minutes: Int) -> String {
        if minutes >= 60 { return "\(minutes / 60)h \(minutes % 60)m" }
        return "\(minutes)m"
    }
}
