import Foundation

struct OrphanDetector: Sendable {
    /// Flag orphaned Claude instances.
    /// A process is orphaned if its PPID is 1 (adopted by launchd after parent died).
    func flagOrphans(_ instances: inout [ClaudeInstance]) {
        for i in instances.indices {
            let isOrphaned = checkOrphaned(instances[i])
            instances[i].process.isOrphaned = isOrphaned

            // Also flag MCP servers of orphaned instances
            if isOrphaned {
                for j in instances[i].mcpServers.indices {
                    instances[i].mcpServers[j].isOrphaned = true
                }
            }
        }
    }

    private func checkOrphaned(_ instance: ClaudeInstance) -> Bool {
        let ppid = instance.process.parentId

        // PPID = 1 means parent died → adopted by launchd
        if ppid == 1 {
            return true
        }

        // ReactGrab standalone servers with PPID=1 are also orphaned
        if instance.process.type == .reactGrab && ppid == 1 {
            return true
        }

        return false
    }
}
