import SwiftUI

struct DownloadISOView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        SectionCard(title: "Download from Microsoft", systemImage: "globe") {
            Text("Use Microsoft’s official download page for your edition. Pick the language, confirm, and save the ISO somewhere you can find it again.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                Button {
                    state.openDownloadPage(.win11)
                } label: {
                    Label("Windows 11 ISO page", systemImage: "safari")
                }
                .buttonStyle(.bordered)

                Button {
                    state.openDownloadPage(.win10)
                } label: {
                    Label("Windows 10 ISO page", systemImage: "safari")
                }
                .buttonStyle(.bordered)
            }

            Divider()

            HStack {
                Button {
                    state.chooseISO()
                } label: {
                    Label(state.isoURL == nil ? "Choose ISO…" : "Choose a different ISO…", systemImage: "folder")
                }
                .buttonStyle(.borderedProminent)
                Spacer()
                if state.isoURL != nil {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text("ISO selected")
                        .font(.subheadline)
                        .foregroundStyle(.green)
                }
            }

            if state.isoURL != nil {
                Divider()
                PathRow(label: "File", value: state.isoURL?.lastPathComponent ?? "")
                PathRow(label: "Location", value: state.isoURL?.path ?? "")
                PathRow(label: "Size", value: state.isoSizeText)
                PathRow(label: "Detected", value: state.edition.displayName)
            }
        }

        NoteBanner(
            text: "A Windows 10 ISO needs at least a 5 GB USB drive; Windows 11 needs at least 8 GB. The guide’s example uses a 64 GB drive.",
            systemImage: "info.circle"
        )
    }
}

struct FormatUSBView: View {
    @EnvironmentObject private var state: AppState
    @State private var acknowledged = false
    @State private var typedDevice = ""

    private var confirmationMatches: Bool {
        !typedDevice.trimmingCharacters(in: .whitespaces).isEmpty
            && typedDevice.trimmingCharacters(in: .whitespaces) == state.selectedDiskID
    }

    var body: some View {
        NoteBanner(
            text: "Important: this erases the USB drive. Formatting removes all data on it. Back up anything important before continuing.",
            systemImage: "exclamationmark.triangle.fill",
            color: .red
        )

        SectionCard(title: "External disks", systemImage: "externaldrive") {
            HStack {
                Text("Only physical external disks are shown. Internal disks and APFS containers are hidden.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Refresh Disks") { state.refreshDisks() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }

            if state.disks.isEmpty {
                Text("No external disks found. Insert the USB drive, then click Refresh Disks.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 60)
            } else {
                VStack(spacing: 6) {
                    ForEach(state.disks) { disk in
                        DiskRow(disk: disk, isSelected: state.selectedDiskID == disk.id) {
                            state.selectDisk(disk)
                            typedDevice = ""
                        }
                    }
                }
            }
        }

        SectionCard(title: "Erase settings", systemImage: "slider.horizontal.3") {
            PathRow(label: "Format", value: "MS-DOS (FAT) / FAT32")
            PathRow(label: "Scheme", value: "Master Boot Record")
            PathRow(label: "Device", value: state.selectedDisk?.deviceNode ?? "—")

            HStack {
                Text("Volume name")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(width: 92, alignment: .leading)
                Picker("", selection: Binding(
                    get: { state.edition },
                    set: { newEdition in
                        state.edition = newEdition
                        state.volumeName = newEdition.rawValue
                    }
                )) {
                    Text("WIN10").tag(WindowsEdition.win10)
                    Text("WIN11").tag(WindowsEdition.win11)
                }
                .pickerStyle(.segmented)
                .frame(width: 180)

                TextField("Name", text: $state.volumeName)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 120)
            }

            if !state.isValidVolumeName {
                Text("Use 1–11 letters, numbers or underscores (FAT32 label limit).")
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Divider()

            Toggle("I have backed up this drive and want to erase it", isOn: $acknowledged)
                .font(.subheadline)

            HStack {
                Text("Type \(state.selectedDiskID ?? "the device id") to confirm")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(state.selectedDiskID ?? "disk#", text: $typedDevice)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 110)
            }

            Button(role: .destructive) {
                state.eraseUSB()
                typedDevice = ""
                acknowledged = false
            } label: {
                Label("Erase & Format as FAT32 / MBR", systemImage: "trash")
            }
            .buttonStyle(.borderedProminent)
            .disabled(state.isBusy || !acknowledged || !confirmationMatches || !state.isValidVolumeName || state.selectedDisk == nil)
            .help("Confirm with the device identifier to enable erasing")
        }
    }
}

private struct DiskRow: View {
    let disk: DiskInfo
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(disk.name)
                        .font(.subheadline.weight(.medium))
                    Text("\(disk.deviceNode)  •  \(disk.sizeText)  •  \(disk.content)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let mount = disk.mountPoint {
                        Text("Mounted at \(mount)")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                Spacer()
            }
            .padding(10)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.accentColor.opacity(0.10) : Color.clear)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 8).stroke(isSelected ? Color.accentColor.opacity(0.5) : Color.secondary.opacity(0.25))
            }
        }
        .buttonStyle(.plain)
    }
}

struct CopyRootView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        SectionCard(title: "Copy everything except sources", systemImage: "folder.badge.arrow.down") {
            PathRow(label: "ISO mounted at", value: state.isoMountPoint?.path ?? "Will mount automatically")
            PathRow(label: "USB volume", value: state.volumeURL?.path ?? "Format the USB in step 2")

            Divider()

            Button {
                state.copyRootFiles()
            } label: {
                Label("Copy ISO files to USB", systemImage: "arrow.right.circle")
            }
            .buttonStyle(.borderedProminent)
            .disabled(state.isBusy || state.isoURL == nil || state.volumeURL == nil)

            if state.isBusy {
                ProgressView(value: state.progress)
                Text(state.progressLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            LogConsole(text: state.output)
        }

        NoteBanner(
            text: "In Finder this is the step where you select everything in the mounted ISO except the sources folder and drag it to the USB drive. EkiBoot does the copy for you.",
            systemImage: "info.circle"
        )
    }
}

struct CopySourcesView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        NoteBanner(
            text: "install.wim can be larger than FAT32’s 4 GB single-file limit, so it is copied separately after splitting. Leave it out here.",
            systemImage: "exclamationmark.circle",
            color: .orange
        )

        SectionCard(title: "Copy sources except install.wim", systemImage: "folder.badge.gearshape") {
            PathRow(label: "ISO sources", value: state.isoMountPoint.map { $0.appendingPathComponent("sources").path } ?? "")
            PathRow(label: "USB sources", value: state.volumeURL.map { $0.appendingPathComponent("sources").path } ?? "")

            if !state.hasInstallWim {
                Text("No install.wim was found in this ISO. If it contains install.esd instead, it usually does not need splitting.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Divider()

            Button {
                state.copySourcesFiles()
            } label: {
                Label("Copy sources (skip install.wim)", systemImage: "arrow.right.circle")
            }
            .buttonStyle(.borderedProminent)
            .disabled(state.isBusy || state.isoURL == nil || state.volumeURL == nil)

            if state.isBusy {
                ProgressView(value: state.progress)
                Text(state.progressLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            LogConsole(text: state.output)
        }
    }
}

struct InstallToolsView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        SectionCard(title: "Required tools", systemImage: "terminal") {
            StatusBadge(installed: state.brewInstalled, label: "Homebrew")
            StatusBadge(installed: state.wimlibInstalled, label: "wimlib (wimlib-imagex)")
            if !state.wimlibPath.isEmpty {
                PathRow(label: "wimlib path", value: state.wimlibPath)
            }

            Divider()

            HStack(spacing: 12) {
                Button {
                    state.installHomebrew()
                } label: {
                    Label("Install Homebrew", systemImage: "terminal")
                }
                .buttonStyle(.bordered)

                Button {
                    state.installWimlib()
                } label: {
                    Label("Install wimlib", systemImage: "terminal")
                }
                .buttonStyle(.bordered)

                Button("Open brew.sh") { state.openHomebrewSite() }
                    .buttonStyle(.bordered)

                Spacer()

                Button("Recheck") { state.refreshTools() }
                    .buttonStyle(.borderedProminent)
            }
        }

        NoteBanner(
            text: "The official Homebrew command opens in Terminal: /bin/bash -c \"$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\". Press Return there if asked, enter your administrator password, then run brew install wimlib and click Recheck.",
            systemImage: "info.circle"
        )

        SectionCard(title: "Output", systemImage: "doc.text") {
            LogConsole(text: state.output)
        }
    }
}

struct SplitWimView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        SectionCard(title: "Split settings", systemImage: "scissors") {
            PathRow(label: "Source", value: state.splitSourcePath)
            PathRow(label: "Destination", value: state.splitDestinationPath)
            PathRow(label: "Split size", value: "4000 MB per part")

            Divider()

            Text("Command")
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(state.splitCommand.isEmpty ? "Choose the ISO and USB volume in earlier steps." : state.splitCommand)
                .font(.system(.footnote, design: .monospaced))
                .textSelection(.enabled)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            HStack(spacing: 12) {
                Button("Copy Command") { state.copySplitCommand() }
                    .buttonStyle(.bordered)

                Button {
                    state.runSplitInTerminal()
                } label: {
                    Label("Run in Terminal", systemImage: "terminal")
                }
                .buttonStyle(.bordered)
                .disabled(!state.wimlibInstalled || state.splitCommand.isEmpty)

                Button {
                    state.runSplitHere()
                } label: {
                    Label("Run in EkiBoot", systemImage: "play.circle")
                }
                .buttonStyle(.borderedProminent)
                .disabled(state.isBusy || !state.wimlibInstalled || state.splitCommand.isEmpty)

                Button("View Log") { state.openLog() }
                    .buttonStyle(.bordered)
            }

            if state.isBusy {
                ProgressView(value: state.progress)
                Text(state.progressLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }

        NoteBanner(
            text: "The guide’s command is: wimlib-imagex split /path/to/install.wim /path/to/USB/sources/install.swm 4000. Dragging files into Terminal inserts their paths automatically. EkiBoot has filled in the paths and split size for you.",
            systemImage: "info.circle"
        )

        SectionCard(title: "Output", systemImage: "doc.text") {
            LogConsole(text: state.output)
        }
    }
}

struct VerifyEjectView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        SectionCard(title: "Check the split files", systemImage: "checkmark.circle") {
            PathRow(label: "USB sources", value: state.volumeURL.map { $0.appendingPathComponent("sources").path } ?? "")

            Button {
                state.verifySplitFiles()
            } label: {
                Label("Verify Split Files", systemImage: "magnifyingglass")
            }
            .buttonStyle(.borderedProminent)
            .disabled(state.volumeURL == nil)

            if !state.swmFiles.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Found split files:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ForEach(state.swmFiles, id: \.self) { file in
                        HStack(spacing: 8) {
                            Image(systemName: "doc.fill")
                                .foregroundStyle(.green)
                            Text(file)
                                .font(.system(.footnote, design: .monospaced))
                        }
                    }
                }
            }
        }

        if let success = state.successMessage {
            NoteBanner(text: success, systemImage: "checkmark.circle.fill", color: .green)
        }

        SectionCard(title: "Eject safely", systemImage: "eject") {
            Button {
                state.ejectUSB()
            } label: {
                Label("Eject USB Drive", systemImage: "eject")
            }
            .buttonStyle(.bordered)
            .disabled(state.ejected)

            if state.ejected {
                Label("Drive ejected. Insert it into the target PC and use its boot menu to boot from USB.", systemImage: "checkmark.circle.fill")
                    .font(.subheadline)
                    .foregroundStyle(.green)
            }
        }

        SectionCard(title: "Output", systemImage: "doc.text") {
            LogConsole(text: state.output)
        }

        NoteBanner(
            text: "Troubleshooting: if the PC will not boot, check that the USB was formatted with Master Boot Record and FAT32, then select the USB device from the PC’s boot menu.",
            systemImage: "wrench"
        )
    }
}
