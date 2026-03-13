import SwiftUI

// MARK: - Step 1: Install mcp-proxy

struct StepInstallView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            stepTitle(
                icon: "arrow.down.circle",
                title: "Install mcp-proxy",
                description: "Install the mcp-proxy tool using npm. This wraps your stdio MCP servers behind a single HTTP endpoint."
            )

            WizardCommandRow(
                label: "Install globally (recommended)",
                command: "npm install -g @tbxark/mcp-proxy"
            )

            WizardCommandRow(
                label: "Or use npx (no install needed)",
                command: "npx @tbxark/mcp-proxy --help"
            )

            infoNote("mcp-proxy exposes stdio MCP servers over HTTP, reducing memory from N×servers to 1 shared set.")
        }
    }
}

// MARK: - Step 2: View Current Config

struct StepViewConfigView: View {
    let configs: [MCPServerConfig]

    private var stdioServers: [MCPServerConfig] {
        configs.filter { $0.transport == .stdio }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            stepTitle(
                icon: "doc.text",
                title: "Your Current MCP Config",
                description: "These stdio servers from ~/.claude.json will be shared via the proxy."
            )

            if stdioServers.isEmpty {
                Text("No stdio servers found in ~/.claude.json")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(8)
                    .frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.04)))
            } else {
                VStack(spacing: 4) {
                    ForEach(stdioServers) { server in
                        HStack(spacing: 6) {
                            Image(systemName: "terminal")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                            Text(server.name)
                                .font(.caption)
                                .fontWeight(.medium)
                            Spacer()
                            Text(server.commandDisplay)
                                .font(.system(size: 10))
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 4).fill(Color.primary.opacity(0.04)))
                    }
                }
            }
        }
    }
}

// MARK: - Step 3: Generated Proxy Config

struct StepGenerateConfigView: View {
    let configs: [MCPServerConfig]

    private var generatedJSON: String {
        ProxyConfigGenerator.generate(from: configs)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            stepTitle(
                icon: "gearshape.2",
                title: "Proxy Config",
                description: "Save this as proxy-config.json in your home directory or a convenient location."
            )

            WizardCommandRow(
                label: "proxy-config.json",
                command: generatedJSON
            )

            infoNote("Env vars containing secrets are referenced as ${VAR_NAME} — set them in your shell environment.")
        }
    }
}

// MARK: - Step 4: Start Proxy

struct StepStartProxyView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            stepTitle(
                icon: "play.circle",
                title: "Start mcp-proxy",
                description: "Run the proxy server. It will listen on port 8080 and serve all configured MCP servers."
            )

            WizardCommandRow(
                label: "Start proxy (from directory with proxy-config.json)",
                command: "mcp-proxy --config ./proxy-config.json --port 8080"
            )

            WizardCommandRow(
                label: "Or with npx",
                command: "npx @tbxark/mcp-proxy --config ./proxy-config.json --port 8080"
            )

            infoNote("Keep this running in a terminal. The proxy will appear in the MCP dashboard when active.")
        }
    }
}

// MARK: - Step 5: Configure Claude

struct StepConfigureClaudeView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            stepTitle(
                icon: "checkmark.circle",
                title: "Configure Claude Code",
                description: "Point Claude Code at the proxy instead of individual stdio servers."
            )

            WizardCommandRow(
                label: "Add proxy as HTTP MCP server (user scope)",
                command: "claude mcp add --transport http mcp-proxy http://localhost:8080/mcp --scope user"
            )

            WizardCommandRow(
                label: "Verify configuration",
                command: "claude mcp list"
            )

            infoNote("After adding the proxy, you can remove the individual stdio entries to save memory. Each new Claude session will use the shared proxy.")
        }
    }
}

// MARK: - Shared Helpers

private func stepTitle(icon: String, title: String, description: String) -> some View {
    HStack(alignment: .top, spacing: 10) {
        Image(systemName: icon)
            .font(.title3)
            .foregroundStyle(.blue)
            .frame(width: 24)
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.subheadline)
                .fontWeight(.semibold)
            Text(description)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private func infoNote(_ text: String) -> some View {
    HStack(alignment: .top, spacing: 6) {
        Image(systemName: "info.circle")
            .font(.caption)
            .foregroundStyle(.blue)
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
    .padding(8)
    .background(
        RoundedRectangle(cornerRadius: 6)
            .fill(Color.blue.opacity(0.06))
    )
}

// MARK: - Proxy Config Generator

enum ProxyConfigGenerator {
    /// Generate mcp-proxy JSON config from existing stdio MCPServerConfig entries.
    static func generate(from configs: [MCPServerConfig]) -> String {
        let stdioServers = configs.filter { $0.transport == .stdio }

        var serversDict: [String: Any] = [:]
        for server in stdioServers {
            var entry: [String: Any] = [:]
            if let cmd = server.command { entry["command"] = cmd }
            if let args = server.args, !args.isEmpty { entry["args"] = args }
            if let env = server.env, !env.isEmpty {
                // Reference secrets as env var placeholders
                let safeEnv = env.mapValues { value in
                    value.count > 20 ? "${\(value)}" : value
                }
                entry["env"] = safeEnv
            }
            serversDict[server.name] = entry
        }

        let root: [String: Any] = ["mcpServers": serversDict]
        guard
            let data = try? JSONSerialization.data(
                withJSONObject: root,
                options: [.prettyPrinted, .sortedKeys]
            ),
            let json = String(data: data, encoding: .utf8)
        else {
            return "{ \"mcpServers\": {} }"
        }
        return json
    }
}
