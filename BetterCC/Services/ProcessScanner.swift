import Foundation

struct ProcessScanner: Sendable {
    /// Scan all running processes using `ps` command.
    /// Returns raw ClaudeProcess array with type set to .unknown.
    /// Safe to call from background thread (uses runSync).
    func scanAll() -> [ClaudeProcess] {
        guard let output = try? ShellExecutor.runSync(
            "ps -eo pid,ppid,pcpu,rss,command"
        ) else { return [] }

        return parseOutput(output)
    }

    private func parseOutput(_ output: String) -> [ClaudeProcess] {
        let lines = output.components(separatedBy: "\n")
        return lines.dropFirst().compactMap { parseLine($0) }
    }

    private func parseLine(_ line: String) -> ClaudeProcess? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }

        // Split: PID PPID %CPU RSS COMMAND...
        let parts = trimmed.split(
            separator: " ",
            maxSplits: 4,
            omittingEmptySubsequences: true
        )
        guard parts.count >= 5 else { return nil }

        guard let pid = Int32(parts[0]),
              let ppid = Int32(parts[1]),
              let cpu = Double(parts[2]),
              let rssKB = Double(parts[3]) else {
            return nil
        }

        let command = String(parts[4])
        let name = extractName(from: command)

        return ClaudeProcess(
            id: pid,
            parentId: ppid,
            name: name,
            command: command,
            cpuPercent: cpu,
            memoryMB: rssKB / 1024.0,
            type: .unknown
        )
    }

    private func extractName(from command: String) -> String {
        let cmd = command.split(separator: " ").first.map(String.init) ?? command
        if let lastComponent = cmd.split(separator: "/").last {
            return String(lastComponent)
        }
        return cmd
    }
}
