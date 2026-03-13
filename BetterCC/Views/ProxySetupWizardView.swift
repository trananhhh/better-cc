import SwiftUI

struct ProxySetupWizardView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var currentStep = 0
    @State private var configs: [MCPServerConfig] = []

    private let reader = MCPConfigReader()
    private let totalSteps = 5

    var body: some View {
        VStack(spacing: 0) {
            wizardHeader
            Divider()
            stepContent
            Divider()
            wizardFooter
        }
        .frame(width: 480, height: 400)
        .task {
            configs = reader.readGlobalConfig()
        }
    }

    // MARK: - Header

    private var wizardHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Setup MCP Proxy Sharing")
                    .font(.headline)
                Text("Step \(currentStep + 1) of \(totalSteps)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: - Step Content

    @ViewBuilder
    private var stepContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                switch currentStep {
                case 0: StepInstallView()
                case 1: StepViewConfigView(configs: configs)
                case 2: StepGenerateConfigView(configs: configs)
                case 3: StepStartProxyView()
                case 4: StepConfigureClaudeView()
                default: EmptyView()
                }
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Footer

    private var wizardFooter: some View {
        HStack {
            // Step dots
            HStack(spacing: 6) {
                ForEach(0..<totalSteps, id: \.self) { i in
                    Circle()
                        .fill(i == currentStep ? Color.accentColor : Color.secondary.opacity(0.3))
                        .frame(width: 6, height: 6)
                }
            }

            Spacer()

            if currentStep > 0 {
                Button("Back") { currentStep -= 1 }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if currentStep < totalSteps - 1 {
                Button("Next") { currentStep += 1 }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
            } else {
                Button("Done") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}

// MARK: - Command Copy Row

struct WizardCommandRow: View {
    let label: String
    let command: String
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                Text(command)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 4)

                Button(copied ? "Copied!" : "Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(command, forType: .string)
                    copied = true
                    Task {
                        try? await Task.sleep(for: .seconds(2))
                        copied = false
                    }
                }
                .font(.caption2)
                .controlSize(.mini)
                .buttonStyle(.bordered)
                .foregroundStyle(copied ? .green : .accentColor)
            }
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.primary.opacity(0.05))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                    )
            )
        }
    }
}
