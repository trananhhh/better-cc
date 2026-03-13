import SwiftUI

struct MCPDashboardView: View {
    @Environment(AppState.self) private var appState
    @State private var configs: [MCPServerConfig] = []
    @State private var showProxyWizard = false
    @State private var confirmingRemove: String?
    @State private var confirmingAutoConfigure = false

    private let reader = MCPConfigReader()
    private let writer = MCPConfigWriter()

    private var proxyManager: MCPProxyManager { appState.mcpProxyManager }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showProxyWizard {
                proxyWizardPanel
            } else {
                proxyStatusBanner
                if confirmingAutoConfigure { autoConfigureConfirm }
                Divider()
                configList
                Divider()
                footer
            }
        }
        .task {
            proxyManager.refreshStatus()
            configs = reader.readGlobalConfig()
        }
    }

    // MARK: - Proxy Status Banner

    private var proxyStatusBanner: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(proxyManager.isRunning ? Color.green : Color.secondary.opacity(0.5))
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 1) {
                if proxyManager.isRunning {
                    Text("mcp-proxy running").font(.caption).fontWeight(.medium)
                    HStack(spacing: 4) {
                        Text("port \(proxyManager.port)")
                        if let pid = proxyManager.pid { Text("· PID \(pid)") }
                    }
                    .font(.system(size: 10)).foregroundStyle(.tertiary)
                } else {
                    Text("mcp-proxy not running").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            proxyControls
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(proxyManager.isRunning ? Color.green.opacity(0.08) : Color.clear)
    }

    private var proxyControls: some View {
        HStack(spacing: 6) {
            if proxyManager.isRunning {
                Button("Stop") { proxyManager.stop() }
                    .font(.caption2).buttonStyle(.borderedProminent)
                    .controlSize(.mini).tint(.red)
                Button("Configure") { confirmingAutoConfigure = true }
                    .font(.caption2).buttonStyle(.bordered).controlSize(.mini)
            } else {
                Button("Start") { Task { await proxyManager.start() } }
                    .font(.caption2).buttonStyle(.borderedProminent)
                    .controlSize(.mini).tint(.green)
            }
            Button {
                proxyManager.refreshStatus()
                configs = reader.readGlobalConfig()
            } label: {
                Image(systemName: "arrow.clockwise").font(.caption2)
            }
            .buttonStyle(.plain).foregroundStyle(.secondary)
        }
    }

    // MARK: - Inline Confirmations

    private var autoConfigureConfirm: some View {
        inlineConfirm(
            message: "Replace stdio servers with HTTP proxy? A backup will be created.",
            onConfirm: {
                proxyManager.configureClaudeForProxy()
                configs = reader.readGlobalConfig()
                confirmingAutoConfigure = false
            },
            onCancel: { confirmingAutoConfigure = false }
        )
    }

    // MARK: - Config List

    private var configList: some View {
        Group {
            if configs.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "server.rack").font(.title2).foregroundStyle(.tertiary)
                    Text("No MCP servers configured").font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(configs) { config in
                            VStack(spacing: 0) {
                                MCPConfigRowView(
                                    config: config,
                                    onRemove: { confirmingRemove = config.name },
                                    onToggle: { enabled in toggleServer(config, enabled: enabled) }
                                )
                                if confirmingRemove == config.name {
                                    inlineConfirm(
                                        message: "Remove \"\(config.name)\"?",
                                        onConfirm: { removeServer(config) },
                                        onCancel: { confirmingRemove = nil }
                                    )
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 10).padding(.vertical, 6)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            Text("\(configs.count) server\(configs.count == 1 ? "" : "s")")
                .font(.caption2).foregroundStyle(.tertiary)
            Spacer()
            Button("Setup Sharing") { showProxyWizard = true }
                .font(.caption).buttonStyle(.borderedProminent).controlSize(.small)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
    }

    // MARK: - Proxy Wizard (inline panel)

    private var proxyWizardPanel: some View {
        VStack(spacing: 0) {
            HStack {
                Button { showProxyWizard = false } label: {
                    Image(systemName: "chevron.left").font(.caption)
                }
                .buttonStyle(.plain)
                Text("MCP Proxy Setup").font(.subheadline).fontWeight(.medium)
                Spacer()
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            Divider()
            ProxySetupWizardView()
        }
    }

    // MARK: - Reusable Inline Confirm

    private func inlineConfirm(
        message: String,
        onConfirm: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 8) {
            Text(message).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
            Spacer()
            Button("Cancel") { onCancel() }
                .font(.caption2).buttonStyle(.bordered).controlSize(.mini)
            Button("OK") { onConfirm() }
                .font(.caption2).buttonStyle(.borderedProminent).controlSize(.mini).tint(.red)
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(Color.red.opacity(0.06))
    }

    // MARK: - Actions

    private func removeServer(_ config: MCPServerConfig) {
        writer.removeServer(name: config.name)
        configs = reader.readGlobalConfig()
        confirmingRemove = nil
    }

    private func toggleServer(_ config: MCPServerConfig, enabled: Bool) {
        writer.toggleServer(name: config.name, enabled: enabled)
        configs = reader.readGlobalConfig()
    }
}
