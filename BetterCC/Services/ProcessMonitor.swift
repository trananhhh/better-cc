import Foundation
import SwiftUI

@MainActor
@Observable
final class ProcessMonitor {
    var instances: [ClaudeInstance] = []
    var groupedInstances: [InstanceGroup] = []
    var totalMemoryMB: Double = 0
    var totalProcessCount: Int = 0
    var orphanedCount: Int = 0
    var isScanning = false
    /// True after at least one successful scan has completed.
    var hasLoadedOnce = false

    private var timer: Timer?
    private let scanner = ProcessScanner()
    private let classifier = ProcessClassifier()
    private let treeBuilder = ProcessTreeBuilder()
    private let orphanDetector = OrphanDetector()
    private let sessionResolver = SessionResolver()

    // MARK: - Lifecycle

    func start(interval: TimeInterval = Constants.defaultRefreshInterval) {
        // Don't restart if already running — preserves cached data
        guard timer == nil else { return }
        Task { await refresh() }
        timer = Timer.scheduledTimer(
            withTimeInterval: interval, repeats: true
        ) { [weak self] _ in
            Task { @MainActor in
                await self?.refresh()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Refresh

    func refresh() async {
        guard !isScanning else { return }
        isScanning = true
        defer { isScanning = false }

        let tree = await Task.detached {
            [scanner, classifier, treeBuilder, orphanDetector, sessionResolver] in
            let raw = scanner.scanAll()
            let classified = classifier.classify(raw)
            var tree = treeBuilder.buildTree(classified)
            orphanDetector.flagOrphans(&tree)
            sessionResolver.resolve(&tree)

            tree.sort { a, b in
                if a.isOrphaned != b.isOrphaned { return a.isOrphaned }
                return a.totalMemoryMB > b.totalMemoryMB
            }
            return tree
        }.value

        instances = tree
        groupedInstances = buildGroups(from: tree)
        totalMemoryMB = tree.reduce(0) { $0 + $1.totalMemoryMB }
        totalProcessCount = tree.reduce(0) { $0 + 1 + $1.mcpCount }
        orphanedCount = tree.filter(\.isOrphaned).count
        hasLoadedOnce = true
    }

    // MARK: - Grouping

    private func buildGroups(from instances: [ClaudeInstance]) -> [InstanceGroup] {
        let grouped = Dictionary(grouping: instances) { $0.process.type }
        return grouped.map { type, items in
            InstanceGroup(
                type: type,
                instances: items,
                totalMemoryMB: items.reduce(0) { $0 + $1.totalMemoryMB }
            )
        }
        .sorted { $0.totalMemoryMB > $1.totalMemoryMB }
    }

    // MARK: - Actions

    func killInstance(_ instance: ClaudeInstance) {
        let pids = instance.mcpServers.map(\.id) + [instance.id]
        for pid in pids { kill(pid, SIGTERM) }

        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2))
            for pid in pids where Self.isProcessAlive(pid) {
                kill(pid, SIGKILL)
            }
            await self?.refresh()
        }
    }

    func killAllOrphaned() {
        instances.filter(\.isOrphaned).forEach { killInstance($0) }
    }

    func killGroup(_ group: InstanceGroup) {
        for instance in group.instances { killInstance(instance) }
    }

    func killMCPServer(_ process: ClaudeProcess) {
        kill(process.id, SIGTERM)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2))
            if Self.isProcessAlive(process.id) { kill(process.id, SIGKILL) }
            await self?.refresh()
        }
    }

    private static func isProcessAlive(_ pid: Int32) -> Bool {
        kill(pid, 0) == 0
    }
}
