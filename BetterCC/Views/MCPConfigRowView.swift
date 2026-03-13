import SwiftUI

struct MCPConfigRowView: View {
    let config: MCPServerConfig
    let onRemove: () -> Void
    let onToggle: (Bool) -> Void

    private var isDisabled: Bool { config.name.hasPrefix("_") }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: config.transport.icon)
                .font(.caption)
                .foregroundStyle(isDisabled ? .tertiary : .secondary)
                .frame(width: 14)

            VStack(alignment: .leading, spacing: 2) {
                Text(isDisabled ? String(config.name.dropFirst()) : config.name)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundStyle(isDisabled ? .secondary : .primary)

                if !config.commandDisplay.isEmpty {
                    Text(config.commandDisplay)
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                } else if let url = config.url {
                    Text(url)
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Text(config.transport.rawValue)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(Capsule().fill(transportColor(config.transport).opacity(isDisabled ? 0.4 : 1)))

            rowActions
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.primary.opacity(isDisabled ? 0.02 : 0.04))
        )
    }

    private var rowActions: some View {
        HStack(spacing: 4) {
            // Enable/disable toggle
            Button {
                onToggle(isDisabled)
            } label: {
                Image(systemName: isDisabled ? "circle.slash" : "checkmark.circle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(isDisabled ? AnyShapeStyle(.tertiary) : AnyShapeStyle(Color.green))
            }
            .buttonStyle(.plain)
            .help(isDisabled ? "Enable server" : "Disable server")

            // Remove button
            Button {
                onRemove()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.red.opacity(0.7))
            }
            .buttonStyle(.plain)
            .help("Remove server from ~/.claude.json")
        }
    }

    private func transportColor(_ transport: MCPServerConfig.TransportType) -> Color {
        switch transport {
        case .stdio: return .blue.opacity(0.7)
        case .http:  return .green.opacity(0.7)
        case .sse:   return .orange.opacity(0.7)
        }
    }
}
