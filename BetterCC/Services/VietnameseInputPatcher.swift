import Foundation

enum PatchStatus: Equatable {
    case notPatched
    case patched
    case cliNotFound
    case error(String)
}

enum VietnameseInputPatcher {
    private static let patchMarker = "/* Vietnamese IME fix */"
    private static let delChar = "\u{7f}"

    // MARK: - Public API

    static func checkStatus() async -> PatchStatus {
        guard let cliPath = await findCliJS() else { return .cliNotFound }
        return checkPatchStatus(at: cliPath)
    }

    static func applyPatch() async -> Result<String, PatchError> {
        guard let cliPath = await findCliJS() else {
            return .failure(.cliNotFound)
        }

        let status = checkPatchStatus(at: cliPath)
        if status == .patched {
            return .success("Already patched")
        }

        do {
            let content = try String(contentsOfFile: cliPath, encoding: .utf8)
            let patched = try applyVietnameseFix(to: content)

            let backupPath = cliPath + ".backup-\(backupTimestamp())"
            try FileManager.default.copyItem(atPath: cliPath, toPath: backupPath)

            let currentContent = try String(contentsOfFile: cliPath, encoding: .utf8)
            guard currentContent == content else {
                return .failure(.unexpected("cli.js was modified during patching"))
            }

            try patched.write(toFile: cliPath, atomically: true, encoding: .utf8)

            let verify = try String(contentsOfFile: cliPath, encoding: .utf8)
            guard verify.contains(patchMarker) else {
                return .failure(.verificationFailed)
            }

            return .success("Patched successfully. Backup: \(backupPath)")
        } catch let error as PatchError {
            return .failure(error)
        } catch {
            return .failure(.unexpected(error.localizedDescription))
        }
    }

    static func restore() async -> Result<String, PatchError> {
        guard let cliPath = await findCliJS() else {
            return .failure(.cliNotFound)
        }
        guard let backupPath = findLatestBackup(for: cliPath) else {
            return .failure(.noBackupFound)
        }
        do {
            let tempPath = cliPath + ".restoring"
            try FileManager.default.moveItem(atPath: cliPath, toPath: tempPath)
            do {
                try FileManager.default.moveItem(atPath: backupPath, toPath: cliPath)
                try? FileManager.default.removeItem(atPath: tempPath)
            } catch {
                try? FileManager.default.moveItem(atPath: tempPath, toPath: cliPath)
                throw error
            }
            return .success("Restored from backup")
        } catch {
            return .failure(.unexpected(error.localizedDescription))
        }
    }

    // MARK: - Patch Logic

    private static func applyVietnameseFix(to content: String) throws -> String {
        // Bug: Vietnamese IME sends DEL (0x7F) + replacement chars.
        // The key parser VmA only handles exact single-char DEL (A==="\x7f").
        // Multi-char input like "\x7f"+"á" falls through to default insert,
        // inserting the literal DEL byte as text.
        //
        // Fix: Patch VmA's backspace check to also handle compound IME input.
        // We add an early-return check: if input contains DEL mixed with text,
        // emit a special "vn_ime" event that the input handler can process
        // as backspace + insert atomically.
        //
        // We also patch the default insert handler to recognize this event.

        var patched = content

        // --- Patch 1: VmA key parser ---
        // Find: else if(A==="\x7f"||A==="\x1B\x7f")Q.name="backspace",...
        // Add before it: a check for A.indexOf("\x7f")>-1 && A.length>1
        let vmaTarget = "else if(A===\"\(delChar)\"||A===\"\\x1B\(delChar)\")Q.name=\"backspace\",Q.meta=A.charAt(0)===\"\\x1B\""
        guard let vmaRange = patched.range(of: vmaTarget) else {
            throw PatchError.bugPatternNotFound
        }

        // Insert our check BEFORE the existing backspace check.
        // When Vietnamese IME sends "\x7f"+"á", A will be "\x7fá" (length>1).
        // We set a custom name "vn_ime" and store the clean text in raw.
        let vmaFix = """
        \(patchMarker)\
        else if(A.length>1&&A.indexOf("\(delChar)")>-1){\
        Q.name="vn_ime";\
        Q._delCount=(A.match(/\(delChar)/g)||[]).length;\
        Q._text=A.replace(/\(delChar)/g,"");\
        }
        """
        patched.replaceSubrange(vmaRange, with: vmaFix + vmaTarget)

        // --- Patch 2: Input action handler (bA function) ---
        // Find the default insert handler and add a case for "vn_ime"
        // before the backspace case.
        // Pattern: case k1.backspace:return k1.meta?...
        let baCaseTarget = "case k1.backspace:return k1.meta?"
        guard let baRange = patched.range(of: baCaseTarget) else {
            throw PatchError.bugPatternNotFound
        }

        // Extract the state variable name from the backspace handler
        // Pattern: ()=>STATE.backspace() or ()=>STATE.deleteWordBefore()
        let afterBa = String(patched[baRange.upperBound...].prefix(200))
        guard let stateMatch = afterBa.range(of: #"()=>\w+\.backspace\(\)"#, options: .regularExpression) else {
            throw PatchError.bugPatternNotFound
        }
        let stateExpr = String(afterBa[stateMatch])
        // Extract state var name: "()=>L.backspace()" -> "L"
        guard let dotRange = stateExpr.range(of: ".backspace") else {
            throw PatchError.bugPatternNotFound
        }
        let stateVar = String(stateExpr[stateExpr.index(stateExpr.startIndex, offsetBy: 4)..<dotRange.lowerBound])

        // Add vn_ime handler before backspace case
        let vnCase = """
        case k1.name==="vn_ime":return()=>{\
        var _r=\(stateVar);\
        for(var _i=0;_i<k1._delCount;_i++)_r=_r.backspace();\
        if(k1._text)for(var _c of k1._text)_r=_r.insert(_c);\
        return _r;}();
        """
        patched.replaceSubrange(baRange, with: vnCase + baCaseTarget)

        return patched
    }

    // MARK: - Find cli.js

    private static func findCliJS() async -> String? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path()
        let fm = FileManager.default

        let directPaths = [
            "\(home)/.nvm/versions/node",
            "/opt/homebrew/lib/node_modules",
            "/usr/local/lib/node_modules",
            "\(home)/.npm/_npx",
        ]

        for base in directPaths {
            if let found = searchForCliJS(in: base, fm: fm) {
                return found
            }
        }

        let binPaths = [
            "/opt/homebrew/bin/claude",
            "/usr/local/bin/claude",
            "\(home)/.nvm/current/bin/claude",
        ]
        for binPath in binPaths {
            guard fm.fileExists(atPath: binPath) else { continue }
            let resolved = (try? fm.destinationOfSymbolicLink(atPath: binPath)) ?? binPath
            let dir = (resolved as NSString).deletingLastPathComponent
            let packageDir = (dir as NSString).deletingLastPathComponent
            let candidate = "\(packageDir)/cli.js"
            if fm.fileExists(atPath: candidate) { return candidate }
        }

        return nil
    }

    private static func searchForCliJS(in basePath: String, fm: FileManager) -> String? {
        let target = "@anthropic-ai/claude-code/cli.js"
        guard fm.fileExists(atPath: basePath) else { return nil }

        guard let enumerator = fm.enumerator(
            at: URL(fileURLWithPath: basePath),
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { return nil }

        while let url = enumerator.nextObject() as? URL {
            if url.path().hasSuffix(target) {
                return url.path()
            }
        }
        return nil
    }

    // MARK: - Patch Status

    private static func checkPatchStatus(at path: String) -> PatchStatus {
        guard let content = try? String(contentsOfFile: path, encoding: .utf8) else {
            return .error("Cannot read cli.js")
        }
        return content.contains(patchMarker) ? .patched : .notPatched
    }

    // MARK: - Backup Helpers

    private static let backupFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyyMMdd-HHmmss"
        return fmt
    }()

    private static func backupTimestamp() -> String {
        backupFormatter.string(from: Date())
    }

    private static func findLatestBackup(for cliPath: String) -> String? {
        let dir = (cliPath as NSString).deletingLastPathComponent
        let filename = (cliPath as NSString).lastPathComponent
        let fm = FileManager.default

        guard let files = try? fm.contentsOfDirectory(atPath: dir) else { return nil }

        return files
            .filter { $0.hasPrefix("\(filename).backup-") }
            .sorted()
            .last
            .map { "\(dir)/\($0)" }
    }
}

// MARK: - Supporting Types

enum PatchError: Error, LocalizedError {
    case cliNotFound
    case bugPatternNotFound
    case variableExtractionFailed
    case verificationFailed
    case noBackupFound
    case unexpected(String)

    var errorDescription: String? {
        switch self {
        case .cliNotFound:
            "Claude Code cli.js not found"
        case .bugPatternNotFound:
            "Bug pattern not found — Claude Code may already be fixed or version changed"
        case .variableExtractionFailed:
            "Could not extract variable names from minified code"
        case .verificationFailed:
            "Patch verification failed"
        case .noBackupFound:
            "No backup file found to restore"
        case .unexpected(let msg):
            msg
        }
    }
}
