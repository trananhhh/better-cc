import SwiftUI

struct SessionListView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(appState.processMonitor.groupedInstances) { group in
                    GroupSectionView(group: group)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }
}

// MARK: - Group Section

struct GroupSectionView: View {
    @Environment(AppState.self) private var appState
    let group: InstanceGroup
    @State private var isExpanded = true

    var body: some View {
        VStack(spacing: 4) {
            // Group header
            HStack(spacing: 8) {
                Image(systemName: group.type.icon)
                    .font(.caption)
                    .foregroundStyle(group.type.color)

                Text(group.type.rawValue)
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Text("\(group.count)")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(group.type.color.opacity(0.7)))

                if group.orphanedCount > 0 {
                    Text("\(group.orphanedCount) orphaned")
                        .font(.caption2)
                        .foregroundStyle(.red)
                }

                Spacer()

                Text(group.totalMemoryDisplay)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button {
                    appState.processMonitor.killGroup(group)
                } label: {
                    Text("Kill All")
                        .font(.caption2)
                        .fontWeight(.medium)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.red.opacity(0.8))
                .help("Kill all \(group.type.rawValue) instances")

                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isExpanded.toggle()
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)

            if isExpanded {
                ForEach(group.instances) { instance in
                    SessionRowView(instance: instance)
                }
            }
        }
    }
}
