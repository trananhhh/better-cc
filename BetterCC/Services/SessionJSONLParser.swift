import Foundation

/// Parses Claude session JSONL files under ~/.claude/projects/ to extract token usage.
/// Each JSONL line with type "assistant" and a message.usage object yields one TokenEntry.
struct SessionJSONLParser: Sendable {

    // ISO8601DateFormatter is not Sendable — create per-call on the same thread.
    private func makeISO8601() -> ISO8601DateFormatter {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }

    // MARK: - Public API

    /// Parse all JSONL files under ~/.claude/projects/ modified since `since`.
    func parseEntries(since: Date) -> [TokenEntry] {
        let projectsDir = Constants.claudeProjectsDir
        let fm = FileManager.default

        guard let projectDirs = try? fm.contentsOfDirectory(atPath: projectsDir) else {
            return []
        }

        var entries: [TokenEntry] = []

        for dir in projectDirs {
            let dirPath = "\(projectsDir)/\(dir)"
            var isDirectory: ObjCBool = false
            guard fm.fileExists(atPath: dirPath, isDirectory: &isDirectory),
                  isDirectory.boolValue else { continue }

            guard let files = try? fm.contentsOfDirectory(atPath: dirPath) else { continue }

            for file in files where file.hasSuffix(".jsonl") {
                let filePath = "\(dirPath)/\(file)"
                let attrs = try? fm.attributesOfItem(atPath: filePath)
                guard let modDate = attrs?[.modificationDate] as? Date,
                      modDate >= since else { continue }
                entries.append(contentsOf: parseFile(filePath, since: since))
            }
        }

        return entries.sorted { $0.timestamp < $1.timestamp }
    }

    // MARK: - Private

    private func parseFile(_ path: String, since: Date) -> [TokenEntry] {
        guard let handle = FileHandle(forReadingAtPath: path) else { return [] }
        defer { handle.closeFile() }

        guard let content = String(data: handle.readDataToEndOfFile(), encoding: .utf8) else {
            return []
        }

        var entries: [TokenEntry] = []

        for line in content.components(separatedBy: "\n") {
            guard !line.isEmpty,
                  let entry = parseLine(line, since: since) else { continue }
            entries.append(entry)
        }

        return entries
    }

    private func parseLine(_ line: String, since: Date) -> TokenEntry? {
        guard let data = line.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        // Only process assistant messages
        guard (json["type"] as? String) == "assistant" else { return nil }

        // Parse timestamp — formatter created locally (not Sendable safe as static)
        let iso = makeISO8601()
        guard let tsString = json["timestamp"] as? String,
              let timestamp = iso.date(from: tsString),
              timestamp >= since else { return nil }

        // Extract message object
        guard let message = json["message"] as? [String: Any],
              let usage = message["usage"] as? [String: Any] else { return nil }

        let model = (message["model"] as? String) ?? "unknown"
        let sessionId = (json["sessionId"] as? String) ?? ""

        let inputTokens = usage["input_tokens"] as? Int ?? 0
        let outputTokens = usage["output_tokens"] as? Int ?? 0
        let cacheCreation = usage["cache_creation_input_tokens"] as? Int ?? 0
        let cacheRead = usage["cache_read_input_tokens"] as? Int ?? 0

        // Skip empty entries (e.g. streaming duplicates with 0 output)
        guard inputTokens + outputTokens + cacheCreation > 0 else { return nil }

        return TokenEntry(
            timestamp: timestamp,
            sessionId: sessionId,
            model: model,
            inputTokens: inputTokens,
            outputTokens: outputTokens,
            cacheCreationTokens: cacheCreation,
            cacheReadTokens: cacheRead
        )
    }
}
