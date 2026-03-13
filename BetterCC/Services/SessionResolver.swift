import Foundation

/// Enriches ClaudeProcess instances with project context:
/// working directory, project name, session ID, last activity.
struct SessionResolver: Sendable {
    func resolve(_ instances: inout [ClaudeInstance]) {
        for i in instances.indices {
            resolveInstance(&instances[i])
        }
    }

    private func resolveInstance(_ instance: inout ClaudeInstance) {
        let pid = instance.id

        // 1. Get working directory via lsof
        instance.process.workingDirectory = getWorkingDirectory(pid: pid)

        // 2. Derive project name from working directory
        if let cwd = instance.process.workingDirectory {
            instance.process.projectName = extractProjectName(from: cwd)
        }

        // 3. Extract session ID from --resume flag
        instance.process.sessionId = instance.process.resumeSessionId

        // 4. Find last activity + last messages from session files
        if let cwd = instance.process.workingDirectory {
            let sessionFile = findSessionFile(
                projectPath: cwd,
                sessionId: instance.process.sessionId
            )
            if let file = sessionFile {
                instance.process.lastActivity = fileModificationDate(file)
                let (userMsg, assistantMsg) = extractLastMessages(from: file)
                instance.process.lastUserMessage = userMsg
                instance.process.lastAssistantMessage = assistantMsg
            }
        }
    }

    // MARK: - Working Directory

    private func getWorkingDirectory(pid: Int32) -> String? {
        guard let output = try? ShellExecutor.runSync(
            "lsof -d cwd -a -p \(pid) -Fn 2>/dev/null | grep '^n' | head -1"
        ), !output.isEmpty else { return nil }

        let path = output.hasPrefix("n") ? String(output.dropFirst()) : output
        return path.isEmpty ? nil : path
    }

    // MARK: - Project Name

    /// Extract just the meaningful folder name from path.
    /// "/Users/x/Coding/__trananhpremium/trananhpremium" → "trananhpremium"
    /// "/Users/x/Coding/ss-ai-review/review-employees" → "review-employees"
    /// "/Users/x/Coding/better-cc" → "better-cc"
    private func extractProjectName(from path: String) -> String {
        // Just take the last path component — it's the most meaningful
        let components = path.split(separator: "/")
        guard let last = components.last else { return path }
        return String(last)
    }

    // MARK: - Session File

    /// Find the session JSONL file path for a project.
    private func findSessionFile(projectPath: String, sessionId: String?) -> String? {
        let claudeDir = Constants.claudeProjectsDir
        let encodedPath = projectPath
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: "_", with: "-")
        let projectDir = "\(claudeDir)/\(encodedPath)"
        let fm = FileManager.default

        guard fm.fileExists(atPath: projectDir) else { return nil }

        if let sid = sessionId {
            let path = "\(projectDir)/\(sid).jsonl"
            if fm.fileExists(atPath: path) { return path }
        }

        // Fallback: most recently modified .jsonl
        guard let files = try? fm.contentsOfDirectory(atPath: projectDir) else {
            return nil
        }

        return files
            .filter { $0.hasSuffix(".jsonl") && !$0.contains("wakatime") }
            .compactMap { filename -> (String, Date)? in
                let path = "\(projectDir)/\(filename)"
                let attrs = try? fm.attributesOfItem(atPath: path)
                guard let mod = attrs?[.modificationDate] as? Date else { return nil }
                return (path, mod)
            }
            .max(by: { $0.1 < $1.1 })?.0
    }

    private func fileModificationDate(_ path: String) -> Date? {
        let attrs = try? FileManager.default.attributesOfItem(atPath: path)
        return attrs?[.modificationDate] as? Date
    }

    // MARK: - Last Messages

    /// Read tail of JSONL and extract last user + assistant text messages.
    private func extractLastMessages(from path: String) -> (ChatMessage?, ChatMessage?) {
        // Only read last ~32KB for performance (JSONL files can be many MB)
        guard let handle = FileHandle(forReadingAtPath: path) else { return (nil, nil) }
        defer { handle.closeFile() }

        let fileSize = handle.seekToEndOfFile()
        let readSize: UInt64 = min(fileSize, 32_768)
        handle.seek(toFileOffset: fileSize - readSize)
        let tailData = handle.readDataToEndOfFile()

        guard let content = String(data: tailData, encoding: .utf8) else {
            return (nil, nil)
        }

        let lines = content.components(separatedBy: "\n")

        var lastUser: ChatMessage?
        var lastAssistant: ChatMessage?
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        for line in lines {
            guard let lineData = line.data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                  let ts = json["timestamp"] as? String,
                  let date = iso.date(from: ts) else { continue }

            let type = json["type"] as? String ?? ""
            guard let message = json["message"] as? [String: Any],
                  let contentArr = message["content"] as? [[String: Any]] else { continue }

            let text = contentArr
                .filter { ($0["type"] as? String) == "text" }
                .compactMap { $0["text"] as? String }
                .joined(separator: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)

            guard text.count > 3 else { continue }

            let msg = ChatMessage(text: text, timestamp: date)
            if type == "user" { lastUser = msg }
            else if type == "assistant" { lastAssistant = msg }
        }

        return (lastUser, lastAssistant)
    }
}
