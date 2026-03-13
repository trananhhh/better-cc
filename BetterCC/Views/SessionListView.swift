import SwiftUI

struct SessionListView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 6) {
                ForEach(appState.processMonitor.instances) { instance in
                    SessionRowView(instance: instance)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }
}

#Preview {
    let state = AppState()
    return SessionListView()
        .environment(state)
        .frame(width: 420, height: 400)
}
