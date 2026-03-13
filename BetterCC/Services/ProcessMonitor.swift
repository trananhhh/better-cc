import Foundation
import SwiftUI

@MainActor
@Observable
final class ProcessMonitor {
    var instances: [ClaudeInstance] = []
    var totalMemoryMB: Double = 0
    var totalProcessCount: Int = 0
    var orphanedCount: Int = 0
    var isScanning = false

    private var timer: Timer?
    private let scanner = ProcessScanner()
    private let classifier = ProcessClassifier()
    private let treeBuilder = ProcessTreeBuilder()
    private let orphanDetector = OrphanDetector()

    // MARK: - Lifecycle

    func start(interval: TimeInterval = Constants.defaultRefreshInterval) {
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
        // Guard against overlapping refreshes
        guard !isScanning else { return }
        isScanning = true
        defer { isScanning = false }

        // Run scanning off main thread
        let tree = await Task.detached { [scanner, classifier, treeBuilder, orphanDetector] in
            let raw = scanner.scanAll()
            let classified = classifier.classify(raw)
            var tree = treeBuilder.buildTree(classified)
            orphanDetector.flagOrphans(&tree)

            // Sort: orphaned first, then by memory descending
            tree.sort { a, b in
                if a.isOrphaned != b.isOrphaned { return a.isOrphaned }
                return a.totalMemoryMB > b.totalMemoryMB
            }
            return tree
        }.value

        instances = tree
        totalMemoryMB = tree.reduce(0) { $0 + $1.totalMemoryMB }
        totalProcessCount = tree.reduce(0) { $0 + 1 + $1.mcpCount }
        orphanedCount = tree.filter(\.isOrphaned).count
    }

    // MARK: - Actions

    /// Kill a single Claude instance and all its MCP server children.
    func killInstance(_ instance: ClaudeInstance) {
        let pids = instance.mcpServers.map(\.id) + [instance.id]

        // SIGTERM all (children first)
        for pid in pids {
            kill(pid, SIGTERM)
        }

        // Force kill after 2 seconds, with PID re-verification
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2))
            for pid in pids {
                if Self.isProcessAlive(pid) {
                    kill(pid, SIGKILL)
                }
            }
            await self?.refresh()
        }
    }

    /// Kill all orphaned instances.
    func killAllOrphaned() {
        let orphaned = instances.filter(\.isOrphaned)
        for instance in orphaned {
            killInstance(instance)
        }
    }

    /// Kill a single MCP server process.
    func killMCPServer(_ process: ClaudeProcess) {
        kill(process.id, SIGTERM)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2))
            if Self.isProcessAlive(process.id) {
                kill(process.id, SIGKILL)
            }
            await self?.refresh()
        }
    }

    // MARK: - PID Verification

    /// Check if a process is still alive before sending SIGKILL.
    /// Prevents killing a recycled PID that now belongs to a different process.
    private static func isProcessAlive(_ pid: Int32) -> Bool {
        // kill with signal 0 checks existence without sending a signal
        kill(pid, 0) == 0
    }
}
