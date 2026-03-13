import Foundation

struct ProcessClassifier: Sendable {
    // MARK: - Claude Instance Patterns

    /// Patterns for Claude Code native binary (Cursor/Antigravity extensions)
    private let cursorPattern = ".cursor/extensions/anthropic.claude-code"
    private let antigravityPattern = ".antigravity/extensions/anthropic.claude-code"
    private let chromeHostFlag = "--chrome-native-host"
    private let chromeMCPFlag = "--claude-in-chrome-mcp"

    /// Patterns for Claude CLI binary
    private let cliPatterns: [String] = [
        ".local/share/claude/versions/",   // installed CLI binary
        "/bin/claude",                       // symlinked CLI
    ]

    /// CLI command that starts with "claude " (bare command)
    private let cliBarePattern = "claude "

    // MARK: - MCP Server Patterns

    private let mcpPatterns: [String] = [
        "context7-mcp", "@upstash/context7",
        "sequential-thinking", "@modelcontextprotocol/server-sequential-thinking",
        "react-grab", "@react-grab/mcp",
        "mcp-google-sheets",
        "next-devtools-mcp",
        "shadcn", "shadcn mcp",
        "mcp-proxy",
        "server-github", "server-filesystem", "server-brave-search",
        "server-puppeteer", "server-memory",
        "neon-mcp-server",
    ]

    /// React Grab server specifically (runs as standalone)
    private let reactGrabServerPattern = "@react-grab/claude-code"

    // MARK: - Public API

    /// Filter all processes to only Claude-related ones and classify them.
    func classify(_ processes: [ClaudeProcess]) -> [ClaudeProcess] {
        processes.compactMap { process in
            guard let type = detectType(process) else { return nil }
            var p = process
            p.type = type
            return p
        }
    }

    // MARK: - Detection

    private func detectType(_ p: ClaudeProcess) -> ProcessType? {
        let cmd = p.command

        // Cursor extension binary
        if cmd.contains(cursorPattern) {
            if cmd.contains(chromeMCPFlag) { return .chromeMCP }
            return .cursor
        }

        // Antigravity extension binary
        if cmd.contains(antigravityPattern) {
            return .antigravity
        }

        // Chrome native host (standalone CLI binary)
        if cmd.contains(chromeHostFlag) {
            return .chromeHost
        }

        // React Grab standalone server (orphaned MCP)
        if cmd.contains(reactGrabServerPattern) {
            return .reactGrab
        }

        // MCP server processes
        if isMCPServer(cmd) {
            return .mcpServer
        }

        // CLI binary (installed or bare command)
        if isClaudeCLI(cmd) {
            return .cli
        }

        return nil
    }

    private func isClaudeCLI(_ cmd: String) -> Bool {
        // Installed binary path
        for pattern in cliPatterns where cmd.contains(pattern) {
            // Exclude chrome native host which also uses installed binary
            if cmd.contains(chromeHostFlag) { return false }
            return true
        }

        // Bare "claude" command (e.g., "claude --dangerously-skip-permissions")
        let trimmed = cmd.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("claude ") || trimmed == "claude" {
            return true
        }

        return false
    }

    private func isMCPServer(_ cmd: String) -> Bool {
        let lower = cmd.lowercased()
        return mcpPatterns.contains { lower.contains($0.lowercased()) }
    }
}
