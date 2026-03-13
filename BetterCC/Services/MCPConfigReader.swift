import Foundation

struct MCPConfigReader: Sendable {

    // MARK: - Public API

    /// Read MCP server configs from ~/.claude.json (global config).
    func readGlobalConfig() -> [MCPServerConfig] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let configURL = home.appendingPathComponent(".claude.json")
        return parseConfigFile(at: configURL)
    }

    /// Read MCP server configs from {projectPath}/.mcp.json (project config).
    func readProjectConfig(at projectPath: String) -> [MCPServerConfig] {
        let configURL = URL(fileURLWithPath: projectPath)
            .appendingPathComponent(".mcp.json")
        return parseConfigFile(at: configURL)
    }

    // MARK: - Parsing

    private func parseConfigFile(at url: URL) -> [MCPServerConfig] {
        guard
            let data = try? Data(contentsOf: url),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return [] }

        // ~/.claude.json stores servers under "mcpServers"
        // .mcp.json may use "mcpServers" as well (Claude Code project format)
        let servers = json["mcpServers"] as? [String: Any] ?? [:]
        return servers.compactMap { name, value in
            parseServer(name: name, value: value)
        }
        .sorted { $0.name < $1.name }
    }

    private func parseServer(name: String, value: Any) -> MCPServerConfig? {
        guard let config = value as? [String: Any] else { return nil }

        // Transport: "type" key, defaults to "stdio"
        let transportRaw = (config["type"] as? String) ?? "stdio"
        let transport = MCPServerConfig.TransportType(rawValue: transportRaw) ?? .stdio

        let env = config["env"] as? [String: String]

        return MCPServerConfig(
            name: name,
            transport: transport,
            command: config["command"] as? String,
            args: config["args"] as? [String],
            url: config["url"] as? String,
            env: env
        )
    }
}
