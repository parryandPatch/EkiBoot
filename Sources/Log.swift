import AppKit
import Foundation

enum AppLog {
    static let directory = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Logs/EkiBoot", isDirectory: true)
    static let fileURL = directory.appendingPathComponent("EkiBoot.log", isDirectory: false)

    private static let maxFileSize = 5 * 1024 * 1024
    private static let queue = DispatchQueue(label: "dev.ekiboot.log", qos: .utility)
    private static var handle: FileHandle?

    private static let timestampLock = NSLock()

    static func bootstrap() {
        queue.async {
            ensureReady()
            append("\n===== EkiBoot launched \(stamp()) =====\n")
        }
    }

    static func write(_ message: String, level: String = "INFO", file: String = #file, line: Int = #line) {
        let source = (file as NSString).lastPathComponent
        let entry = "\(stamp()) [\(level)] \(source):\(line) \(message)\n"
        queue.async { append(entry) }
    }

    static func writeOutput(_ text: String) {
        guard !text.isEmpty else { return }
        let prefix = stamp() + "  "
        let stamped = text.components(separatedBy: "\n").map { prefix + $0 }.joined(separator: "\n")
        queue.async { append(stamped) }
    }

    static func readTail(maxBytes: Int = 64 * 1024) -> String {
        queue.sync {
            ensureReady()
            guard let data = try? Data(contentsOf: fileURL) else { return "" }
            let tail = data.suffix(maxBytes)
            return String(data: tail, encoding: .utf8) ?? ""
        }
    }

    static func revealInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([fileURL])
    }

    private static func stamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        timestampLock.lock()
        defer { timestampLock.unlock() }
        return formatter.string(from: Date())
    }

    private static func ensureReady() {
        let fileManager = FileManager.default
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

        if fileManager.fileExists(atPath: fileURL.path) {
            let size = (try? fileManager.attributesOfItem(atPath: fileURL.path)[.size] as? Int64) ?? 0
            if size > maxFileSize {
                let previous = directory.appendingPathComponent("EkiBoot.previous.log")
                try? fileManager.removeItem(at: previous)
                try? fileManager.moveItem(at: fileURL, to: previous)
                handle = nil
            }
        }

        if handle == nil {
            if !fileManager.fileExists(atPath: fileURL.path) {
                fileManager.createFile(atPath: fileURL.path, contents: nil)
            }
            do {
                let opened = try FileHandle(forWritingTo: fileURL)
                try opened.seekToEnd()
                handle = opened
            } catch {
                handle = nil
            }
        }
    }

    private static func append(_ text: String) {
        guard let data = text.data(using: .utf8) else { return }
        ensureReady()
        do {
            try handle?.write(contentsOf: data)
        } catch {
            handle = nil
        }
    }
}
