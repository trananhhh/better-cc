import Foundation

struct MCPServerConfig: Identifiable, Sendable {
    var id: String { name }
    let name: String
    let transport: TransportType
    let command: String?
    let args: [String]?
    let url: String?
    let env: [String: String]?

    enum TransportType: String, Sendable, CaseIterable {
        case stdio
        case http
        case sse

        var icon: String {
            switch self {
            case .stdio: return "terminal"
            case .http: return "network"
            case .sse: return "antenna.radiowaves.left.and.right"
            }
        }
    }

    /// Returns env dict with secret-looking values masked.
    var maskedEnv: [String: String]? {
        guard let env else { return nil }
        let secretKeywords = ["key", "token", "secret", "password", "credential", "auth"]
        return env.mapValues { value in
            let lower = value.lowercased()
            let looksLikeSecret = secretKeywords.contains { lower.contains($0) }
                || value.count > 20  // long values are likely secrets
            return looksLikeSecret ? "••••••••" : value
        }
    }

    /// Display string for the command + args.
    var commandDisplay: String {
        var parts: [String] = []
        if let cmd = command { parts.append(cmd) }
        if let args { parts.append(contentsOf: args) }
        return parts.joined(separator: " ")
    }
}
