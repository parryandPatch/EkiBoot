import Foundation

struct CommandResult {
    let status: Int32
    let output: String

    var succeeded: Bool { status == 0 }

    var trimmedOutput: String {
        output.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum Shell {

    static func run(_ launchPath: String, _ args: [String] = []) -> CommandResult {
        let process = Process()
        process.launchPath = launchPath
        process.arguments = args

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        do {
            try process.run()
        } catch {
            return CommandResult(status: -1, output: error.localizedDescription)
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let text = String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
        return CommandResult(status: process.terminationStatus, output: text)
    }

    static func runAsync(
        _ launchPath: String,
        _ args: [String] = [],
        progress: @escaping (String) -> Void,
        completion: @escaping (CommandResult) -> Void
    ) {
        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process()
            process.launchPath = launchPath
            process.arguments = args

            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe

            let handle = pipe.fileHandleForReading
            let lock = NSLock()
            let flushIntervalNanoseconds: UInt64 = 150_000_000
            var accumulated = ""
            var pending = ""
            var lastFlush = DispatchTime.now()

            func flushPending(force: Bool = false) {
                lock.lock()
                let now = DispatchTime.now()
                let elapsed = now.uptimeNanoseconds - lastFlush.uptimeNanoseconds
                guard force || elapsed >= flushIntervalNanoseconds, !pending.isEmpty else {
                    lock.unlock()
                    return
                }
                let chunk = pending
                pending = ""
                lastFlush = now
                lock.unlock()
                DispatchQueue.main.async { progress(chunk) }
            }

            handle.readabilityHandler = { fileHandle in
                let data = fileHandle.availableData
                guard !data.isEmpty else { return }
                let text = String(decoding: data, as: UTF8.self)
                AppLog.writeOutput(text)
                lock.lock()
                accumulated += text
                pending += text
                lock.unlock()
                flushPending()
            }

            do {
                try process.run()
            } catch {
                handle.readabilityHandler = nil
                AppLog.write("Process launch failed: \(error.localizedDescription)", level: "ERROR")
                DispatchQueue.main.async {
                    completion(CommandResult(status: -1, output: error.localizedDescription))
                }
                return
            }

            process.waitUntilExit()
            handle.readabilityHandler = nil

            let remainder = handle.readDataToEndOfFile()
            if !remainder.isEmpty {
                let text = String(decoding: remainder, as: UTF8.self)
                AppLog.writeOutput(text)
                lock.lock()
                accumulated += text
                pending += text
                lock.unlock()
            }

            flushPending(force: true)

            let allOutput = {
                lock.lock()
                defer { lock.unlock() }
                return accumulated
            }()
            let status = process.terminationStatus
            AppLog.write("Command finished with status \(status)", level: status == 0 ? "INFO" : "ERROR")
            DispatchQueue.main.async {
                completion(CommandResult(status: status, output: allOutput))
            }
        }
    }

    static func quote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    static func appleScriptLiteral(_ value: String) -> String {
        let escaped = value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }

    static func runWithAdmin(_ launchPath: String, _ args: [String] = []) -> CommandResult {
        let command = ([launchPath] + args).map(quote).joined(separator: " ")
        let script = "do shell script \(appleScriptLiteral(command)) with administrator privileges"
        return run("/usr/bin/osascript", ["-e", script])
    }

    static func openInTerminal(_ command: String) -> CommandResult {
        let script = """
        tell application "Terminal"
            activate
            do script \(appleScriptLiteral(command))
        end tell
        """
        return run("/usr/bin/osascript", ["-e", script])
    }

    static func firstExisting(_ paths: [String]) -> String? {
        paths.first { FileManager.default.fileExists(atPath: $0) }
    }

    static func which(_ tool: String) -> String? {
        let result = run("/usr/bin/which", [tool])
        guard result.succeeded else { return nil }
        let path = result.trimmedOutput.components(separatedBy: .newlines).first ?? ""
        return path.isEmpty ? nil : path
    }

    static func toolPath(for tool: String, commonPaths: [String]) -> String? {
        if let found = firstExisting(commonPaths) { return found }
        return which(tool)
    }
}
