import SwiftUI

enum AppTab: String, CaseIterable {
    case sessions = "Sessions"
    case mcp = "MCP"
    case usage = "Usage"
}

@MainActor
@Observable
final class AppState {
    let processMonitor = ProcessMonitor()
    let usageMonitor = UsageMonitor()
    let mcpProxyManager = MCPProxyManager()

    var isRefreshing = false
    var lastRefresh: Date?
    var refreshInterval: TimeInterval = Constants.defaultRefreshInterval
    var launchAtLogin = false
    var selectedTab: AppTab = .sessions
    var showSettings = false

    var statusText: String {
        let count = processMonitor.totalProcessCount
        let mem = processMonitor.totalMemoryMB
        if count == 0 { return "No Claude processes" }
        let memStr = mem >= 1024
            ? String(format: "%.1f GB", mem / 1024)
            : String(format: "%.0f MB", mem)
        return "\(count) processes · \(memStr)"
    }

    func startMonitoring() {
        processMonitor.start(interval: refreshInterval)
        lastRefresh = .now
        Task { await usageMonitor.refresh() }
    }

    func refresh() {
        Task {
            isRefreshing = true
            await processMonitor.refresh()
            lastRefresh = .now
            isRefreshing = false
        }
    }
}
