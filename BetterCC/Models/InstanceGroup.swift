import Foundation

struct InstanceGroup: Identifiable {
    let type: ProcessType
    let instances: [ClaudeInstance]
    let totalMemoryMB: Double

    var id: String { type.rawValue }
    var count: Int { instances.count }
    var orphanedCount: Int { instances.filter(\.isOrphaned).count }

    var totalMemoryDisplay: String {
        if totalMemoryMB >= 1024 {
            return String(format: "%.1f GB", totalMemoryMB / 1024)
        }
        return String(format: "%.0f MB", totalMemoryMB)
    }
}
