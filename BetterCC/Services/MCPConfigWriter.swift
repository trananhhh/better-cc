import Foundation

struct MCPConfigWriter: Sendable {

    private let configURL: URL = {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude.json")
    }()

    // MARK: - Read raw JSON

    private func readRawJSON() -> [String: Any]? {
        guard
            let data = try? Data(contentsOf: configURL),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return json
    }

    private func writeRawJSON(_ json: [String: Any]) -> Bool {
        guard let data = try? JSONSerialization.data(
            withJSONObject: json,
            options: [.prettyPrinted, .sortedKeys]
        ) else { return false }
        do {
            try data.write(to: configURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    // MARK: - Public API

    /// Remove an MCP server by name from ~/.claude.json.
    /// Preserves all other fields in the JSON.
    @discardableResult
    func removeServer(name: String) -> Bool {
        guard var json = readRawJSON() else { return false }
        var servers = json["mcpServers"] as? [String: Any] ?? [:]
        servers.removeValue(forKey: name)
        // Also check disabled key
        servers.removeValue(forKey: "_\(name)")
        json["mcpServers"] = servers
        return writeRawJSON(json)
    }

    /// Add or update an MCP server in ~/.claude.json.
    @discardableResult
    func addServer(name: String, config: [String: Any]) -> Bool {
        var json = readRawJSON() ?? [:]
        var servers = json["mcpServers"] as? [String: Any] ?? [:]
        servers[name] = config
        json["mcpServers"] = servers
        return writeRawJSON(json)
    }

    /// Toggle server enabled/disabled using _ prefix convention.
    /// Disabled servers are stored with a leading underscore in their key.
    @discardableResult
    func toggleServer(name: String, enabled: Bool) -> Bool {
        guard var json = readRawJSON() else { return false }
        var servers = json["mcpServers"] as? [String: Any] ?? [:]

        let activeKey = name
        let disabledKey = "_\(name)"

        if enabled {
            // Move from disabled key to active key
            if let config = servers[disabledKey] {
                servers[activeKey] = config
                servers.removeValue(forKey: disabledKey)
            }
        } else {
            // Move from active key to disabled key
            if let config = servers[activeKey] {
                servers[disabledKey] = config
                servers.removeValue(forKey: activeKey)
            }
        }

        json["mcpServers"] = servers
        return writeRawJSON(json)
    }

    /// Backup ~/.claude.json to ~/.claude.json.bak, returns success.
    @discardableResult
    func backupConfig() -> Bool {
        let backupURL = configURL.deletingPathExtension()
            .appendingPathExtension("json.bak")
        do {
            if FileManager.default.fileExists(atPath: backupURL.path) {
                try FileManager.default.removeItem(at: backupURL)
            }
            try FileManager.default.copyItem(at: configURL, to: backupURL)
            return true
        } catch {
            return false
        }
    }
}
