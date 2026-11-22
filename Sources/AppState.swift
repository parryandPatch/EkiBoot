import AppKit
import Foundation

@MainActor
final class AppState: ObservableObject {

    @Published var currentStep: Step = .downloadISO
    @Published var completed: Set<Step> = []

    @Published var isoURL: URL? {
        didSet { if oldValue != isoURL { invalidate(from: .copyRoot) } }
    }
    @Published var isoMountPoint: URL?
    @Published var edition: WindowsEdition = .win11

    @Published var disks: [DiskInfo] = []
    @Published var selectedDiskID: String? {
        didSet { if oldValue != selectedDiskID { invalidate(from: .formatUSB) } }
    }
    @Published var volumeName: String = "WIN11"
    @Published var volumeURL: URL?

    @Published var brewInstalled = false
    @Published var wimlibInstalled = false
    @Published var wimlibPath = ""

    @Published var isBusy = false
    @Published var busyMessage = ""
    @Published var progress: Double = 0
    @Published var progressLabel = ""
    @Published var output = ""
    @Published var errorMessage: String?
    @Published var successMessage: String?

    @Published var swmFiles: [String] = []
    @Published var ejected = false
    @Published var isLogPresented = false

    private var splitMonitor: DispatchSourceTimer?
    private var lastCopyMilestone = -1

    func log(_ message: String, level: String = "INFO", file: String = #file, line: Int = #line) {
        AppLog.write(message, level: level, file: file, line: line)
        appendToOutput(message)
    }

    func logRaw(_ text: String) {
        guard !text.isEmpty else { return }
        AppLog.writeOutput(text)
        appendToOutput(text)
    }

    func appendConsole(_ text: String) {
        appendToOutput(text)
    }

    private func appendToOutput(_ text: String) {
        output += text
        if output.count > 40_000 {
            output = String(output.suffix(40_000))
        }
    }

    func openLog() {
        AppLog.write("Opened log viewer", level: "DEBUG")
        isLogPresented = true
    }

    private func logCopyMilestone(_ fraction: Double, name: String, copied: Int64, total: Int64) {
        let milestone = Int(fraction * 10)
        guard milestone > lastCopyMilestone else { return }
        lastCopyMilestone = milestone
        let percent = Int((fraction * 100).rounded())
        let copiedText = ByteCountFormatter.string(fromByteCount: copied, countStyle: .file)
        let totalText = ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
        log("Copy \(percent)% — \(name) — \(copiedText) of \(totalText)", level: "PROGRESS")
    }

    var selectedDisk: DiskInfo? {
        disks.first { $0.id == selectedDiskID }
    }

    var maxUnlockedStep: Step {
        var unlocked = Step.downloadISO
        for step in Step.allCases {
            if completed.contains(step), let next = step.next {
                unlocked = next
            } else {
                break
            }
        }
        return unlocked
    }

    func canOpen(_ step: Step) -> Bool {
        step.rawValue <= maxUnlockedStep.rawValue
    }

    var isoName: String { isoURL?.lastPathComponent ?? "No ISO selected" }

    var isoSizeText: String {
        guard let isoURL,
              let size = try? FileManager.default.attributesOfItem(atPath: isoURL.path)[.size] as? Int64
        else { return "—" }
        return ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    var isValidVolumeName: Bool {
        let name = volumeName
        guard !name.isEmpty, name.count <= 11 else { return false }
        let allowed = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_")
        return name.allSatisfy { allowed.contains($0) }
    }

    var hasInstallWim: Bool {
        guard let isoMountPoint else { return false }
        return FileManager.default.fileExists(
            atPath: isoMountPoint.appendingPathComponent("sources/install.wim").path
        )
    }

    var hasInstallEsd: Bool {
        guard let isoMountPoint else { return false }
        return FileManager.default.fileExists(
            atPath: isoMountPoint.appendingPathComponent("sources/install.esd").path
        )
    }

    var splitSourcePath: String {
        isoMountPoint?.appendingPathComponent("sources/install.wim").path ?? ""
    }

    var splitDestinationPath: String {
        volumeURL?.appendingPathComponent("sources/install.swm").path ?? ""
    }

    var splitCommand: String {
        let tool = wimlibPath.isEmpty ? "wimlib-imagex" : wimlibPath
        guard !splitSourcePath.isEmpty, !splitDestinationPath.isEmpty else { return "" }
        return "\(Shell.quote(tool)) split \(Shell.quote(splitSourcePath)) \(Shell.quote(splitDestinationPath)) 4000"
    }

    func goNext() {
        guard let next = currentStep.next, canOpen(next) else { return }
        successMessage = nil
        currentStep = next
    }

    func goBack() {
        guard let previous = Step(rawValue: currentStep.rawValue - 1) else { return }
        successMessage = nil
        currentStep = previous
    }

    private func markComplete(_ step: Step) {
        completed.insert(step)
        if let next = step.next, canOpen(next) { currentStep = next }
    }

    private func invalidate(from step: Step) {
        for candidate in Step.allCases where candidate.rawValue >= step.rawValue {
            completed.remove(candidate)
        }
        switch step {
        case .downloadISO:
            isoMountPoint = nil
            disks = []
            selectedDiskID = nil
            volumeURL = nil
            swmFiles = []
            ejected = false
        case .formatUSB:
            volumeURL = nil
            swmFiles = []
            ejected = false
        case .copyRoot:
            isoMountPoint = nil
            swmFiles = []
            ejected = false
        case .copySources, .installTools, .splitWim, .verifyEject:
            swmFiles = []
            ejected = false
        }
    }

    func resetAll() {
        stopSplitMonitor()
        log("Resetting EkiBoot state", level: "WARNING")
        isoURL = nil
        isoMountPoint = nil
        edition = .win11
        volumeName = "WIN11"
        selectedDiskID = nil
        volumeURL = nil
        completed = []
        currentStep = .downloadISO
        output = ""
        progress = 0
        progressLabel = ""
        busyMessage = ""
        swmFiles = []
        ejected = false
        successMessage = nil
        errorMessage = nil
        refreshDisks()
        refreshTools()
    }

    func openDownloadPage(_ target: WindowsEdition) {
        NSWorkspace.shared.open(target.downloadURL)
    }

    func chooseISO() {
        let panel = NSOpenPanel()
        panel.title = "Choose a Windows ISO"
        panel.message = "Select the Windows 10 or Windows 11 ISO you downloaded from Microsoft."
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor in
                guard let self else { return }
                guard ["iso", "img"].contains(url.pathExtension.lowercased()) else {
                    self.errorMessage = "Please choose a Windows .iso (or .img) file."
                    return
                }
                self.isoURL = url
                self.edition = WindowsEdition.detect(from: url.lastPathComponent)
                self.volumeName = self.edition.rawValue
                self.log("Selected ISO: \(url.path)")
                self.log("Edition set to \(self.edition.displayName); USB label \(self.volumeName)")
                self.markComplete(.downloadISO)
            }
        }
    }

    func refreshDisks() {
        disks = Operations.externalDisks()
        if selectedDiskID == nil, let first = disks.first { selectedDiskID = first.id }
        log("Disk scan found \(disks.count) external whole disk(s): \(disks.map(\.id).joined(separator: ", "))")
        if disks.isEmpty {
            log("No external whole disks detected. Insert the USB drive and click Refresh Disks.", level: "WARNING")
        }
    }

    func selectDisk(_ disk: DiskInfo) {
        selectedDiskID = disk.id
        refreshTools()
    }

    func eraseUSB() {
        guard let disk = selectedDisk, isValidVolumeName else {
            errorMessage = "Choose a USB disk and enter a valid volume name (1–11 letters, numbers or underscore)."
            return
        }

        let name = volumeName
        isBusy = true
        busyMessage = "Erasing \(disk.deviceNode) as \(name)…"
        log("$ diskutil eraseDisk MS-DOS \(name) MBR \(disk.deviceNode)")

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = Shell.runWithAdmin(
                "/usr/sbin/diskutil",
                ["eraseDisk", "MS-DOS", name, "MBR", disk.deviceNode]
            )

            let volume = URL(fileURLWithPath: "/Volumes/\(name)")
            var exists = false
            if result.succeeded {
                var attempts = 0
                while attempts < 20 {
                    exists = FileManager.default.fileExists(atPath: volume.path)
                    if exists { break }
                    Thread.sleep(forTimeInterval: 0.25)
                    attempts += 1
                }
                exists = FileManager.default.fileExists(atPath: volume.path)
            }

            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.isBusy = false
                self.logRaw(result.output + (result.output.hasSuffix("\n") ? "" : "\n"))

                guard result.succeeded else {
                    self.log("Erase failed: \(result.trimmedOutput)", level: "ERROR")
                    self.errorMessage = "The erase failed.\n\n\(result.trimmedOutput)"
                    return
                }
                guard exists else {
                    self.errorMessage = "The disk was erased, but /Volumes/\(name) was not found. Rescan and try again."
                    return
                }

                self.volumeURL = volume
                self.successMessage = "\(disk.deviceNode) is now FAT32 with a Master Boot Record, mounted at \(volume.path)."
                self.markComplete(.formatUSB)
            }
        }
    }

    @discardableResult
    func mountISOIfNeeded() -> URL? {
        if let mounted = isoMountPoint,
           FileManager.default.fileExists(atPath: mounted.path) {
            return mounted
        }
        guard let isoURL else {
            errorMessage = "Choose the Windows ISO in step 1 first."
            return nil
        }
        isBusy = true
        busyMessage = "Mounting the ISO image…"
        do {
            let mounted = try Operations.mountISO(isoURL)
            isoMountPoint = mounted
            isBusy = false
            log("Mounted ISO at \(mounted.path)")
            return mounted
        } catch {
            isBusy = false
            log("ISO mount failed: \(error.localizedDescription)", level: "ERROR")
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func copyRootFiles() {
        guard let isoMount = mountISOIfNeeded(), let volume = volumeURL else {
            if volumeURL == nil { errorMessage = "Format the USB drive in step 2 first." }
            return
        }

        do {
            let items = try Operations.topLevelItems(in: isoMount, excluding: ["sources"])
            guard !items.isEmpty else {
                errorMessage = "No files were found in the mounted ISO."
                return
            }

            isBusy = true
            progress = 0
            progressLabel = "Preparing…"
            lastCopyMilestone = -1
            log("Copy started: \(items.count) top-level items → \(volume.path) (sources excluded)")

            Operations.copyItems(items, to: volume, progress: { [weak self] fraction, name, copied, total in
                guard let self else { return }
                self.progress = fraction
                self.progressLabel = "\(name)  —  \(ByteCountFormatter.string(fromByteCount: copied, countStyle: .file)) of \(ByteCountFormatter.string(fromByteCount: total, countStyle: .file))"
                self.logCopyMilestone(fraction, name: name, copied: copied, total: total)
            }, completion: { [weak self] error in
                guard let self else { return }
                self.isBusy = false
                if let error {
                    self.log("Root copy failed: \(error.localizedDescription)", level: "ERROR")
                    self.errorMessage = "Copy failed: \(error.localizedDescription)"
                    return
                }
                self.progress = 1
                self.progressLabel = "Done"
                self.log("Root copy finished: all files except sources")
                self.markComplete(.copyRoot)
            })
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func copySourcesFiles() {
        guard let isoMount = mountISOIfNeeded(), let volume = volumeURL else {
            if volumeURL == nil { errorMessage = "Format the USB drive in step 2 first." }
            return
        }

        let isoSources = isoMount.appendingPathComponent("sources")
        let usbSources = volume.appendingPathComponent("sources")

        do {
            let items = try Operations.topLevelItems(in: isoSources, excluding: ["install.wim"])
            guard !items.isEmpty else {
                errorMessage = "No files were found in the ISO’s sources folder."
                return
            }

            isBusy = true
            progress = 0
            progressLabel = "Preparing…"
            lastCopyMilestone = -1
            log("Copy started: \(items.count) files in sources → \(usbSources.path) (install.wim excluded)")

            Operations.copyItems(items, to: usbSources, progress: { [weak self] fraction, name, copied, total in
                guard let self else { return }
                self.progress = fraction
                self.progressLabel = "\(name)  —  \(ByteCountFormatter.string(fromByteCount: copied, countStyle: .file)) of \(ByteCountFormatter.string(fromByteCount: total, countStyle: .file))"
                self.logCopyMilestone(fraction, name: name, copied: copied, total: total)
            }, completion: { [weak self] error in
                guard let self else { return }
                self.isBusy = false
                if let error {
                    self.log("Sources copy failed: \(error.localizedDescription)", level: "ERROR")
                    self.errorMessage = "Copy failed: \(error.localizedDescription)"
                    return
                }
                self.progress = 1
                self.progressLabel = "Done"
                self.log("Sources copy finished: install.wim was skipped")
                self.markComplete(.copySources)
            })
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refreshTools() {
        let brew = Shell.toolPath(
            for: "brew",
            commonPaths: ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"]
        )
        brewInstalled = brew != nil

        let wim = Shell.toolPath(
            for: "wimlib-imagex",
            commonPaths: ["/opt/homebrew/bin/wimlib-imagex", "/usr/local/bin/wimlib-imagex"]
        )
        wimlibPath = wim ?? ""
        wimlibInstalled = wim.map { Shell.run($0, ["--version"]).succeeded } ?? false

        log("Tools check: brew=\(brewInstalled ? "installed" : "missing"), wimlib=\(wimlibInstalled ? "installed" : "missing")\(wimlibPath.isEmpty ? "" : " at \(wimlibPath)")", level: "DEBUG")
        if brewInstalled && wimlibInstalled { completed.insert(.installTools) }
    }

    func installHomebrew() {
        let command = "/bin/bash -c \"$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\""
        let result = Shell.openInTerminal(command)
        if result.succeeded {
            log("Opened Terminal with the official Homebrew installer: \(command)")
        } else {
            log("Could not open Terminal: \(result.trimmedOutput)", level: "ERROR")
            errorMessage = "Could not open Terminal:\n\(result.trimmedOutput)"
        }
    }

    func installWimlib() {
        let brew = Shell.toolPath(for: "brew", commonPaths: ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"]) ?? "brew"
        let result = Shell.openInTerminal("\(Shell.quote(brew)) install wimlib")
        if result.succeeded {
            log("Opened Terminal with: brew install wimlib")
        } else {
            log("Could not open Terminal: \(result.trimmedOutput)", level: "ERROR")
            errorMessage = "Could not open Terminal:\n\(result.trimmedOutput)"
        }
    }

    func openHomebrewSite() {
        NSWorkspace.shared.open(URL(string: "https://brew.sh")!)
    }

    func copySplitCommand() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(splitCommand, forType: .string)
        log("Copied split command to clipboard")
    }

    func runSplitInTerminal() {
        guard !splitCommand.isEmpty else { return }
        let result = Shell.openInTerminal(splitCommand)
        if result.succeeded {
            log("Opened Terminal with split command: \(splitCommand)")
        } else {
            log("Could not open Terminal: \(result.trimmedOutput)", level: "ERROR")
            errorMessage = "Could not open Terminal:\n\(result.trimmedOutput)"
        }
    }

    func runSplitHere() {
        guard !splitSourcePath.isEmpty, !splitDestinationPath.isEmpty else {
            errorMessage = "The ISO and USB drive must be available before splitting."
            return
        }
        guard wimlibInstalled, !wimlibPath.isEmpty else {
            errorMessage = "wimlib is not installed yet. Finish step 5 first."
            return
        }

        let sourceSize = (try? FileManager.default.attributesOfItem(atPath: splitSourcePath)[.size] as? Int64) ?? 0
        let destinationDirectory = volumeURL!.appendingPathComponent("sources")
        let command = splitCommand

        isBusy = true
        progress = 0
        progressLabel = "Splitting…"
        log("$ \(command)")
        log("Split started: source \(ByteCountFormatter.string(fromByteCount: sourceSize, countStyle: .file)), split size 4000 MB")
        startSplitMonitor(sourceSize: sourceSize, directory: destinationDirectory)

        Shell.runAsync(wimlibPath, ["split", splitSourcePath, splitDestinationPath, "4000"], progress: { [weak self] text in
            self?.appendConsole(text)
        }, completion: { [weak self] result in
            guard let self else { return }
            self.stopSplitMonitor()
            self.isBusy = false
            self.appendConsole(result.output + (result.output.hasSuffix("\n") ? "" : "\n"))

            if result.succeeded {
                self.progress = 1
                self.progressLabel = "Split complete"
                self.log("Split finished successfully (status \(result.status)). Verify the .swm files in step 7.")
                self.markComplete(.splitWim)
            } else {
                self.log("Split failed (status \(result.status)): \(result.trimmedOutput)", level: "ERROR")
                self.errorMessage = "wimlib-imagex split failed (exit \(result.status)).\n\n\(result.trimmedOutput)"
            }
        })
    }

    private func startSplitMonitor(sourceSize: Int64, directory: URL) {
        stopSplitMonitor()

        let monitor = DispatchSource.makeTimerSource(queue: DispatchQueue.global(qos: .utility))
        monitor.schedule(deadline: .now() + 1, repeating: 1.0)
        monitor.setEventHandler { [weak self] in
            let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
            let writtenBytes = names
                .filter {
                    let lower = $0.lowercased()
                    return lower.hasPrefix("install") && lower.hasSuffix(".swm")
                }
                .reduce(Int64(0)) { total, name in
                    let path = directory.appendingPathComponent(name).path
                    let size = (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? Int64) ?? 0
                    return total + size
                }

            let written = ByteCountFormatter.string(fromByteCount: writtenBytes, countStyle: .file)
            let expected = ByteCountFormatter.string(fromByteCount: sourceSize, countStyle: .file)
            let fraction = sourceSize > 0 ? min(Double(writtenBytes) / Double(sourceSize), 0.99) : 0
            AppLog.write("Split progress: \(written) of \(expected) written", level: "PROGRESS")

            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.progress = fraction
                self.progressLabel = "Splitting… \(written) of \(expected)"
            }
        }
        monitor.resume()
        splitMonitor = monitor
    }

    private func stopSplitMonitor() {
        splitMonitor?.cancel()
        splitMonitor = nil
    }

    func verifySplitFiles() {
        guard let volume = volumeURL else {
            errorMessage = "The USB volume is not available. Reformat the drive in step 2."
            return
        }

        let names = Operations.fileNames(in: volume.appendingPathComponent("sources"))
        let splits = names
            .filter { name in
                let lower = name.lowercased()
                return lower.hasPrefix("install") && lower.hasSuffix(".swm")
            }
            .sorted()

        swmFiles = splits
        log("USB/sources contents: \(names.sorted().joined(separator: ", "))")

        let originalPresent = names.contains { $0.lowercased() == "install.wim" }
        let esdPresent = names.contains { $0.lowercased() == "install.esd" }
        if !splits.isEmpty && !originalPresent {
            successMessage = "Verified \(splits.count) split file(s): \(splits.joined(separator: ", "))."
            log(successMessage ?? "")
            completed.insert(.verifyEject)
        } else if originalPresent {
            log("Verification failed: install.wim is still on the USB drive", level: "ERROR")
            errorMessage = "install.wim is still on the USB drive. Run the split in step 6 and remove the original if needed."
        } else if esdPresent {
            successMessage = "This ISO uses install.esd, which is under FAT32’s 4 GB limit, so no split was needed. install.esd is present on the USB drive."
            log(successMessage ?? "")
            completed.insert(.verifyEject)
        } else {
            log("Verification failed: no install*.swm files found", level: "ERROR")
            errorMessage = "No install*.swm files were found. Finish the split in step 6 first."
        }
    }

    func ejectUSB() {
        let target = volumeURL?.path ?? (selectedDiskID.map { "/dev/\($0)" } ?? "")
        guard !target.isEmpty else {
            errorMessage = "No USB drive to eject."
            return
        }
        let result = Shell.run("/usr/sbin/diskutil", ["eject", target])
        log("$ diskutil eject \(target)")
        logRaw(result.output + (result.output.hasSuffix("\n") ? "" : "\n"))
        if result.succeeded {
            ejected = true
            successMessage = "USB drive ejected safely. Insert it into the target PC and boot from USB."
            log(successMessage ?? "")
        } else {
            log("Eject failed: \(result.trimmedOutput)", level: "ERROR")
            errorMessage = "Could not eject the drive:\n\(result.trimmedOutput)"
        }
    }
}
