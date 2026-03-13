import SwiftUI

@MainActor
@Observable
final class AppState {
    let processMonitor = ProcessMonitor()

    var isRefreshing = false
    var lastRefresh: Date?
    var refreshInterval: TimeInterval = Constants.defaultRefreshInterval
    var launchAtLogin = false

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
