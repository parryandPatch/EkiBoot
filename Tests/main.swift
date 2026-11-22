import Foundation

private var failures = 0

private func check(_ condition: Bool, _ message: String) {
    if condition {
        print("PASS  \(message)")
    } else {
        failures += 1
        print("FAIL  \(message)")
    }
}

let echo = Shell.run("/bin/echo", ["hello"])
check(echo.succeeded && echo.trimmedOutput == "hello", "Shell.run captures stdout")

let failed = Shell.run("/bin/sh", ["-c", "exit 7"])
check(!failed.succeeded && failed.status == 7, "Shell.run reports failure status")

let quoted = Shell.quote("it's a path")
check(quoted == "'it'\\''s a path'", "Shell.quote escapes single quotes")

let applescript = Shell.appleScriptLiteral("say \"hi\"\\ok")
check(applescript == "\"say \\\"hi\\\"\\\\ok\"", "AppleScript literal escaping")

let disks = Operations.externalDisks()
check(disks.allSatisfy { $0.id.hasPrefix("disk") && $0.id.dropFirst(4).allSatisfy(\.isNumber) },
      "externalDisks returns whole disks only")

let root = URL(fileURLWithPath: NSTemporaryDirectory())
    .appendingPathComponent("EkiBootTests-\(UUID().uuidString)")
let source = root.appendingPathComponent("source")
let sources = source.appendingPathComponent("sources")
let destination = root.appendingPathComponent("destination")

do {
    try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
    try "boot".write(to: source.appendingPathComponent("boot.txt"), atomically: true, encoding: .utf8)
    try "efi".write(to: source.appendingPathComponent("efi.txt"), atomically: true, encoding: .utf8)
    try "small".write(to: sources.appendingPathComponent("boot.wim"), atomically: true, encoding: .utf8)
    try "huge".write(to: sources.appendingPathComponent("install.wim"), atomically: true, encoding: .utf8)

    let rootItems = try Operations.topLevelItems(in: source, excluding: ["sources"])
    check(rootItems.map(\.lastPathComponent) == ["boot.txt", "efi.txt"], "topLevelItems excludes sources")

    let sourceItems = try Operations.topLevelItems(in: sources, excluding: ["install.wim"])
    check(sourceItems.map(\.lastPathComponent) == ["boot.wim"], "topLevelItems excludes install.wim")

    var copyError: Error?
    var completions = 0
    var progressUpdates = 0
    var lastFraction = 0.0
    Operations.copyItems(rootItems, to: destination, progress: { fraction, _, _, _ in
        progressUpdates += 1
        lastFraction = fraction
    }, completion: { error in
        if let error { copyError = error }
        completions += 1
    })
    Operations.copyItems(sourceItems, to: destination.appendingPathComponent("sources"), progress: { fraction, _, _, _ in
        progressUpdates += 1
        lastFraction = fraction
    }, completion: { error in
        if let error { copyError = error }
        completions += 1
    })
    let deadline = Date().addingTimeInterval(10)
    while completions < 2 && Date() < deadline {
        RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
    }
    check(completions == 2, "copyItems completes")
    check(copyError == nil, "copyItems reports no error")
    check(progressUpdates >= 2 && lastFraction == 1, "copyItems reports throttled byte progress ending at 100%")
    check(FileManager.default.fileExists(atPath: destination.appendingPathComponent("sources/boot.wim").path),
          "copyItems preserves subdirectory structure")
    check(!FileManager.default.fileExists(atPath: destination.appendingPathComponent("sources/install.wim").path),
          "copyItems skipped install.wim")

    if CommandLine.arguments.count > 1 {
        let iso = URL(fileURLWithPath: CommandLine.arguments[1])
        let mount = try Operations.mountISO(iso)
        check(FileManager.default.fileExists(atPath: mount.path), "mountISO returns a live mount point")
        _ = Shell.run("/usr/bin/hdiutil", ["detach", mount.path])
    }
} catch {
    failures += 1
    print("FAIL  exception: \(error)")
}

try? FileManager.default.removeItem(at: root)

print(failures == 0 ? "\nAll tests passed." : "\n\(failures) test(s) failed.")
exit(failures == 0 ? 0 : 1)
