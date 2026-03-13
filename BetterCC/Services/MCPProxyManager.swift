import Foundation

@MainActor
@Observable
final class MCPProxyManager {
    var isRunning = false
    var pid: Int32?
    var port: Int = 8080
    var error: String?

    private let checker = ProxyStatusChecker()
    private let reader = MCPConfigReader()
    private let writer = MCPConfigWriter()
    private var proxyProcess: Process?

    private var configPath: String {
        "\(Constants.claudeConfigDir)/mcp-proxy-config.json"
    }

    // MARK: - Installation Check

    func isInstalled() -> Bool {
        let result = try? ShellExecutor.runSync(
            "which mcp-proxy 2>/dev/null || npx --yes @tbxark/mcp-proxy --version 2>/dev/null",
            timeout: 10
        )
        return !(result?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    // MARK: - Config Generation

    func generateConfig() -> String {
        let configs = reader.readGlobalConfig()
        return ProxyConfigGenerator.generate(from: configs)
    }

    // MARK: - Start / Stop

    func start() async {
        error = nil

        // Write config file
        let configJSON = generateConfig()
        guard let data = configJSON.data(using: .utf8) else {
            error = "Failed to encode proxy config"
            return
        }

        let configURL = URL(fileURLWithPath: configPath)
        do {
            try FileManager.default.createDirectory(
                atPath: Constants.claudeConfigDir,
                withIntermediateDirectories: true
            )
            try data.write(to: configURL, options: .atomic)
        } catch {
            self.error = "Failed to write proxy config: \(error.localizedDescription)"
            return
        }

        // Spawn mcp-proxy process
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = [
            "-c",
            "mcp-proxy --config \(configPath) --port \(port) 2>&1"
        ]
        process.environment = ProcessInfo.processInfo.environment

        do {
            try process.run()
            proxyProcess = process
            pid = process.processIdentifier
            isRunning = true

            // Monitor termination
            process.terminationHandler = { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.isRunning = false
                    self?.pid = nil
                    self?.proxyProcess = nil
                }
            }
        } catch {
            self.error = "Failed to start mcp-proxy: \(error.localizedDescription)"
        }
    }

    func stop() {
        if let process = proxyProcess, process.isRunning {
            process.terminate()
        } else if let pid {
            kill(pid, SIGTERM)
        }
        proxyProcess = nil
        isRunning = false
        pid = nil
    }

    // MARK: - Status Refresh

    func refreshStatus() {
        let status = checker.check()
        isRunning = status.isRunning
        pid = status.pid
        if let p = status.port { port = p }
    }

    // MARK: - Auto-configure Claude for Proxy

    /// Backs up config, then replaces stdio servers with a single HTTP entry pointing to proxy.
    @discardableResult
    func configureClaudeForProxy() -> Bool {
        writer.backupConfig()

        let configs = reader.readGlobalConfig()
        let stdioServers = configs.filter { $0.transport == .stdio }
        guard !stdioServers.isEmpty else { return false }

        // Remove all stdio servers
        for server in stdioServers {
            writer.removeServer(name: server.name)
        }

        // Add single HTTP proxy entry
        let proxyConfig: [String: Any] = [
            "type": "http",
            "url": "http://localhost:\(port)/mcp"
        ]
        return writer.addServer(name: "mcp-proxy", config: proxyConfig)
    }

    // MARK: - Computed

    var stdioServerCount: Int {
        reader.readGlobalConfig().filter { $0.transport == .stdio }.count
    }
}
