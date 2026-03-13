import Foundation

struct ProxyStatus: Sendable {
    let isRunning: Bool
    let pid: Int32?
    let port: Int?

    static let notRunning = ProxyStatus(isRunning: false, pid: nil, port: nil)
}

struct ProxyStatusChecker: Sendable {

    // MARK: - Public API

    func check() -> ProxyStatus {
        guard let output = try? ShellExecutor.runSync(
            "ps aux | grep mcp-proxy | grep -v grep",
            timeout: 5
        ), !output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return .notRunning
        }

        let pid = extractPID(from: output)
        let port = extractPort(from: output)
        return ProxyStatus(isRunning: true, pid: pid, port: port)
    }

    // MARK: - Parsing

    /// ps aux format: USER PID %CPU %MEM VSZ RSS TT STAT STARTED TIME COMMAND
    private func extractPID(from output: String) -> Int32? {
        let line = output.components(separatedBy: .newlines).first ?? output
        let parts = line.split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count > 1, let pid = Int32(parts[1]) else { return nil }
        return pid
    }

    /// Extract port from --port <N> flag in the command line.
    private func extractPort(from output: String) -> Int? {
        // Match "--port 8080" or "--port=8080"
        let pattern = #"--port[= ](\d+)"#
        guard
            let regex = try? NSRegularExpression(pattern: pattern),
            let match = regex.firstMatch(
                in: output,
                range: NSRange(output.startIndex..., in: output)
            ),
            let range = Range(match.range(at: 1), in: output)
        else {
            return nil
        }
        return Int(output[range])
    }
}
