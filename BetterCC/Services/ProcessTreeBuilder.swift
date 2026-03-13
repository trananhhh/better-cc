import Foundation

struct ProcessTreeBuilder: Sendable {
    /// Build a tree of Claude instances with their MCP server children.
    /// Groups MCP servers under the Claude instance that spawned them (via PPID chain).
    func buildTree(_ processes: [ClaudeProcess]) -> [ClaudeInstance] {
        let claudeProcesses = processes.filter { $0.type.isClaudeInstance }
        let mcpProcesses = processes.filter { !$0.type.isClaudeInstance }
        let claudePIDs = Set(claudeProcesses.map(\.id))

        // Build PID → ClaudeProcess lookup for all classified processes
        let pidLookup = Dictionary(
            processes.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        return claudeProcesses.map { claude in
            // Find MCP servers that are direct children
            var children = mcpProcesses.filter { $0.parentId == claude.id }

            // Also find grandchildren: MCP servers whose parent is a direct child
            // (e.g., npm exec → node actual-mcp-server)
            let directChildPIDs = Set(children.map(\.id))
            let grandchildren = mcpProcesses.filter { mcp in
                !directChildPIDs.contains(mcp.id)
                    && isDescendant(mcp, of: claude.id, pidLookup: pidLookup, claudePIDs: claudePIDs)
            }
            children.append(contentsOf: grandchildren)

            // Deduplicate by PID
            let unique = Dictionary(
                children.map { ($0.id, $0) },
                uniquingKeysWith: { first, _ in first }
            )

            return ClaudeInstance(
                id: claude.id,
                process: claude,
                mcpServers: Array(unique.values).sorted { $0.id < $1.id }
            )
        }
    }

    /// Walk up the PPID chain to check if `process` is a descendant of `ancestorPID`.
    /// Stops if we hit PID 1 (launchd) or another Claude instance.
    private func isDescendant(
        _ process: ClaudeProcess,
        of ancestorPID: Int32,
        pidLookup: [Int32: ClaudeProcess],
        claudePIDs: Set<Int32>,
        maxDepth: Int = 5
    ) -> Bool {
        var currentPPID = process.parentId
        var depth = 0

        while depth < maxDepth && currentPPID > 1 {
            if currentPPID == ancestorPID { return true }
            // Stop if we hit another Claude instance (not our ancestor)
            if claudePIDs.contains(currentPPID) && currentPPID != ancestorPID {
                return false
            }
            guard let parent = pidLookup[currentPPID] else { return false }
            currentPPID = parent.parentId
            depth += 1
        }

        return false
    }
}
