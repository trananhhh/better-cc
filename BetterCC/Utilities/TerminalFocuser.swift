import AppKit

enum TerminalFocuser {
    private static let knownTerminals: [(bundleId: String, name: String)] = [
        ("com.googlecode.iterm2", "iTerm2"),
        ("com.apple.Terminal", "Terminal"),
        ("com.mitchellh.ghostty", "Ghostty"),
        ("dev.warp.Warp-Stable", "Warp"),
        ("io.alacritty", "Alacritty"),
        ("com.todesktop.230313mzl4w4u92", "Cursor")
    ]

    /// Focus the terminal window running the given PID.
    static func focus(pid: Int32) {
        guard let appName = detectTerminalApp(for: pid) else { return }
        activateApp(named: appName)
    }

    /// Walk up PPID chain to find a known terminal app name.
    private static func detectTerminalApp(for pid: Int32) -> String? {
        var current = pid
        var visited = Set<Int32>()

        while !visited.contains(current) {
            visited.insert(current)

            if let match = terminalMatch(for: current) {
                return match
            }

            guard let parent = parentPID(of: current), parent > 1 else { break }
            current = parent
        }

        return nil
    }

    /// Check if the process with the given PID is a known terminal.
    private static func terminalMatch(for pid: Int32) -> String? {
        guard let appName = appName(for: pid) else { return nil }

        for terminal in knownTerminals {
            if appName.lowercased().contains(terminal.name.lowercased()) {
                return terminal.name
            }
        }
        return nil
    }

    /// Get the parent PID of a process using `ps`.
    private static func parentPID(of pid: Int32) -> Int32? {
        guard let output = try? ShellExecutor.runSync("ps -o ppid= -p \(pid)"),
              let ppid = Int32(output.trimmingCharacters(in: .whitespaces)),
              ppid > 0 else {
            return nil
        }
        return ppid
    }

    /// Get the process name for a given PID using `ps`.
    private static func appName(for pid: Int32) -> String? {
        try? ShellExecutor.runSync("ps -o comm= -p \(pid)")
    }

    /// Activate a running app by matching its name against known terminals.
    private static func activateApp(named appName: String) {
        let workspace = NSWorkspace.shared

        // Try bundle ID first for exact match
        for terminal in knownTerminals where terminal.name == appName {
            if let app = workspace.runningApplications.first(where: {
                $0.bundleIdentifier == terminal.bundleId
            }) {
                app.activate()
                return
            }
        }

        // Fall back to name match
        if let app = workspace.runningApplications.first(where: {
            $0.localizedName?.lowercased() == appName.lowercased()
        }) {
            app.activate()
        }
    }
}
