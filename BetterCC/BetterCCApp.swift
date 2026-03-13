import SwiftUI

@main
struct BetterCCApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        MenuBarExtra {
            MainPopoverView()
                .environment(appState)
                .frame(width: 420, height: 520)
        } label: {
            Label("BetterCC", systemImage: "terminal.fill")
        }
        .menuBarExtraStyle(.window)
    }
}
