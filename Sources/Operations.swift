import Foundation

enum OperationError: LocalizedError {
    case message(String)

    var errorDescription: String? {
        switch self {
        case .message(let text): return text
        }
    }
}

enum Operations {

    static func externalDisks() -> [DiskInfo] {
        let list = Shell.run("/usr/sbin/diskutil", ["list", "-plist"])
        guard list.succeeded,
              let data = list.output.data(using: .utf8),
              let plist = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any],
              let entries = plist["AllDisksAndPartitions"] as? [[String: Any]]
        else { return [] }

        var result: [DiskInfo] = []
        for entry in entries {
            guard let identifier = entry["DeviceIdentifier"] as? String,
                  isWholeDiskIdentifier(identifier)
            else { continue }

            let info = Shell.run("/usr/sbin/diskutil", ["info", "-plist", "/dev/\(identifier)"])
            guard info.succeeded,
                  let infoData = info.output.data(using: .utf8),
                  let details = (try? PropertyListSerialization.propertyList(from: infoData, options: [], format: nil)) as? [String: Any],
                  let internalDisk = details["Internal"] as? Bool,
                  !internalDisk
            else { continue }

            let virtual = details["Virtual"] as? Bool ?? false
            if virtual { continue }

            let name = details["MediaName"] as? String ?? "USB drive"
            let size = details["TotalSize"] as? Int64 ?? 0
            let content = details["Content"] as? String ?? (entry["Content"] as? String ?? "")
            let mountPoint = details["MountPoint"] as? String ?? ""

            result.append(DiskInfo(
                id: identifier,
                name: name,
                size: size,
                content: content,
                mountPoint: mountPoint.isEmpty ? nil : mountPoint
            ))
        }
        return result.sorted { $0.id < $1.id }
    }

    private static func isWholeDiskIdentifier(_ identifier: String) -> Bool {
        guard identifier.hasPrefix("disk") else { return false }
        let suffix = identifier.dropFirst("disk".count)
        return !suffix.isEmpty && suffix.allSatisfy { $0.isNumber }
    }

    static func mountISO(_ url: URL) throws -> URL {
        let result = Shell.run("/usr/bin/hdiutil", ["attach", "-nobrowse", "-plist", url.path])
        guard result.succeeded else {
            throw OperationError.message("Could not mount the ISO image:\n\(result.trimmedOutput)")
        }

        guard let data = result.output.data(using: .utf8),
              let plist = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any],
              let entities = plist["system-entities"] as? [[String: Any]]
        else {
            throw OperationError.message("Could not read the mount information returned by hdiutil.")
        }

        for entity in entities {
            if let mountPoint = entity["mount-point"] as? String, !mountPoint.isEmpty {
                return URL(fileURLWithPath: mountPoint)
            }
        }

        throw OperationError.message("The ISO mounted but no mount point was found.")
    }

    private struct CopyEntry {
        let source: URL
        let relativePath: String
        let size: Int64
    }

    static func copyItems(
        _ items: [URL],
        to destination: URL,
        progress: @escaping (Double, String, Int64, Int64) -> Void,
        completion: @escaping (Error?) -> Void
    ) {
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let fileManager = FileManager.default
                try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)

                var plan: [CopyEntry] = []
                for item in items {
                    plan.append(contentsOf: try copyPlan(for: item))
                }
                let totalBytes = plan.reduce(Int64(0)) { $0 + $1.size }
                var copiedBytes: Int64 = 0
                var lastUpdate = DispatchTime.now()

                for entry in plan {
                    let target = destination.appendingPathComponent(entry.relativePath)
                    try fileManager.createDirectory(
                        at: target.deletingLastPathComponent(),
                        withIntermediateDirectories: true
                    )
                    if fileManager.fileExists(atPath: target.path) {
                        try fileManager.removeItem(at: target)
                    }

                    try copyFile(from: entry.source, to: target) { bytes in
                        copiedBytes += bytes
                        let now = DispatchTime.now()
                        let elapsed = now.uptimeNanoseconds - lastUpdate.uptimeNanoseconds
                        if elapsed >= 150_000_000 || copiedBytes == totalBytes {
                            lastUpdate = now
                            let copied = copiedBytes
                            let fraction = totalBytes > 0 ? Double(copied) / Double(totalBytes) : 1
                            DispatchQueue.main.async {
                                progress(fraction, entry.source.lastPathComponent, copied, totalBytes)
                            }
                        }
                    }
                }

                DispatchQueue.main.async {
                    progress(1.0, "Done", totalBytes, totalBytes)
                    completion(nil)
                }
            } catch {
                AppLog.write("Copy failed: \(error.localizedDescription)", level: "ERROR")
                DispatchQueue.main.async { completion(error) }
            }
        }
    }

    private static func copyPlan(for item: URL, prefix: String = "") throws -> [CopyEntry] {
        let fileManager = FileManager.default
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: item.path, isDirectory: &isDirectory) else { return [] }

        if isDirectory.boolValue {
            let children = try fileManager.contentsOfDirectory(
                at: item,
                includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey],
                options: [.skipsHiddenFiles]
            ).sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }

            let nestedPrefix = prefix.isEmpty ? item.lastPathComponent : "\(prefix)/\(item.lastPathComponent)"
            var result: [CopyEntry] = []
            for child in children {
                result.append(contentsOf: try copyPlan(for: child, prefix: nestedPrefix))
            }
            return result
        }

        let size = Int64(try item.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0)
        let relativePath = prefix.isEmpty ? item.lastPathComponent : "\(prefix)/\(item.lastPathComponent)"
        return [CopyEntry(source: item, relativePath: relativePath, size: size)]
    }

    private static func copyFile(from source: URL, to destination: URL, chunk: (Int64) -> Void) throws {
        let input = try FileHandle(forReadingFrom: source)
        defer { try? input.close() }

        FileManager.default.createFile(atPath: destination.path, contents: nil)
        let output = try FileHandle(forWritingTo: destination)
        defer { try? output.close() }

        while true {
            let data = try input.read(upToCount: 1024 * 1024) ?? Data()
            if data.isEmpty { break }
            try output.write(contentsOf: data)
            chunk(Int64(data.count))
        }
    }

    static func topLevelItems(in directory: URL, excluding excludedNames: Set<String>) throws -> [URL] {
        let fileManager = FileManager.default
        let contents = try fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )
        return contents
            .filter { !excludedNames.contains($0.lastPathComponent.lowercased()) }
            .sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
    }

    static func fileNames(in directory: URL) -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
    }
}
