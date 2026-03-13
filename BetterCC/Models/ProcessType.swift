import SwiftUI

enum ProcessType: String, CaseIterable, Sendable {
    case cli = "CLI"
    case cursor = "Cursor"
    case antigravity = "Antigravity"
    case chromeHost = "Chrome"
    case chromeMCP = "Chrome MCP"
    case reactGrab = "React Grab"
    case mcpServer = "MCP Server"
    case unknown = "Unknown"

    var icon: String {
        switch self {
        case .cli: "terminal"
        case .cursor: "cursorarrow.rays"
        case .antigravity: "globe"
        case .chromeHost: "network"
        case .chromeMCP: "server.rack"
        case .reactGrab: "hand.tap"
        case .mcpServer: "server.rack"
        case .unknown: "questionmark.circle"
        }
    }

    var color: Color {
        switch self {
        case .cli: .blue
        case .cursor: .purple
        case .antigravity: .orange
        case .chromeHost: .green
        case .chromeMCP: .green
        case .reactGrab: .pink
        case .mcpServer: .gray
        case .unknown: .secondary
        }
    }

    /// Whether this type represents a Claude Code main instance (not MCP child)
    var isClaudeInstance: Bool {
        switch self {
        case .cli, .cursor, .antigravity:
            return true
        case .chromeHost, .chromeMCP, .mcpServer, .reactGrab, .unknown:
            return false
        }
    }
}
