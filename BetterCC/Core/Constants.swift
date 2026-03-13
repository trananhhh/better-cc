import Foundation

enum Constants {
    static let appName = "BetterCC"
    static let bundleId = "com.bettercc.app"

    // Refresh
    static let defaultRefreshInterval: TimeInterval = 2.0
    static let minRefreshInterval: TimeInterval = 1.0
    static let maxRefreshInterval: TimeInterval = 10.0

    // UI
    static let popoverWidth: CGFloat = 420
    static let popoverHeight: CGFloat = 520
    static let menuBarIcon = "terminal.fill"

    // Paths
    static let claudeConfigDir: String = {
        let home = FileManager.default.homeDirectoryForCurrentUser.path()
        return "\(home)/.claude"
    }()

    static let claudeProjectsDir: String = {
        "\(claudeConfigDir)/projects"
    }()
}
