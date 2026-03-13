import Foundation

/// Thread-safe box for passing data across DispatchQueue boundaries.
private final class LockedBox: @unchecked Sendable {
    private let lock = NSLock()
    private var _value = Data()
    var value: Data {
        get { lock.withLock { _value } }
        set { lock.withLock { _value = newValue } }
    }
}

enum ShellError: Error, LocalizedError {
    case executionFailed(code: Int32, stderr: String)
    case timeout

    var errorDescription: String? {
        switch self {
        case .executionFailed(let code, let stderr):
            "Shell command failed (exit \(code)): \(stderr)"
        case .timeout:
            "Shell command timed out"
        }
    }
}

enum ShellExecutor {
    /// Run a shell command off the main thread and return stdout.
    /// Reads pipes concurrently to avoid deadlock on large output.
    static func run(_ command: String, timeout: TimeInterval = 10) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let result = try runSync(command, timeout: timeout)
                    continuation.resume(returning: result)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    /// Synchronous variant — only call from background threads.
    @discardableResult
    static func runSync(_ command: String, timeout: TimeInterval = 10) throws -> String {
        let process = Process()
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()

        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-c", command]
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe
        // Minimal environment — no secret leaking
        process.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin:/usr/local/bin"]

        // Read pipes on separate threads to prevent 64KB buffer deadlock
        let stdoutHandle = stdoutPipe.fileHandleForReading
        let stderrHandle = stderrPipe.fileHandleForReading

        let stdoutReadGroup = DispatchGroup()
        let stderrReadGroup = DispatchGroup()

        // Use NSLock-protected boxes to satisfy Sendable
        let stdoutBox = LockedBox()
        let stderrBox = LockedBox()

        stdoutReadGroup.enter()
        DispatchQueue.global().async {
            stdoutBox.value = stdoutHandle.readDataToEndOfFile()
            stdoutReadGroup.leave()
        }

        stderrReadGroup.enter()
        DispatchQueue.global().async {
            stderrBox.value = stderrHandle.readDataToEndOfFile()
            stderrReadGroup.leave()
        }

        try process.run()

        // Wait with timeout
        let deadline = DispatchTime.now() + timeout
        let waitResult = DispatchGroup()
        waitResult.enter()
        DispatchQueue.global().async {
            process.waitUntilExit()
            waitResult.leave()
        }

        if waitResult.wait(timeout: deadline) == .timedOut {
            process.terminate()
            throw ShellError.timeout
        }

        stdoutReadGroup.wait()
        stderrReadGroup.wait()

        let stdout = String(data: stdoutBox.value, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let stderr = String(data: stderrBox.value, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard process.terminationStatus == 0 else {
            throw ShellError.executionFailed(code: process.terminationStatus, stderr: stderr)
        }

        return stdout
    }
}
