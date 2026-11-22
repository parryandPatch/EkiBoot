import Foundation

enum Step: Int, CaseIterable, Identifiable {
    case downloadISO = 1
    case formatUSB = 2
    case copyRoot = 3
    case copySources = 4
    case installTools = 5
    case splitWim = 6
    case verifyEject = 7

    var id: Int { rawValue }

    var next: Step? { Step(rawValue: rawValue + 1) }

    var title: String {
        switch self {
        case .downloadISO: return "Download the Windows ISO"
        case .formatUSB:   return "Format the USB drive"
        case .copyRoot:    return "Copy the ISO files"
        case .copySources: return "Copy sources (except install.wim)"
        case .installTools: return "Install Homebrew & wimlib"
        case .splitWim:    return "Split install.wim"
        case .verifyEject: return "Verify & eject"
        }
    }

    var short: String {
        switch self {
        case .downloadISO: return "Get the official ISO"
        case .formatUSB:   return "FAT32 + MBR, erase USB"
        case .copyRoot:    return "Everything except sources"
        case .copySources: return "All but the big WIM"
        case .installTools: return "brew install wimlib"
        case .splitWim:    return "wimlib-imagex split"
        case .verifyEject: return "Check .swm files"
        }
    }

    var symbol: String {
        switch self {
        case .downloadISO: return "arrow.down.circle"
        case .formatUSB:   return "externaldrive.badge.typing"
        case .copyRoot:    return "folder.badge.arrow.down"
        case .copySources: return "folder.badge.gearshape"
        case .installTools: return "terminal"
        case .splitWim:    return "scissors"
        case .verifyEject: return "checkmark.circle"
        }
    }

    var detail: String {
        switch self {
        case .downloadISO:
            return "Search for “Windows 10 ISO” or “Windows 11 ISO”, open Microsoft’s official download page, pick the edition and language, then download the ISO file. Windows 10 needs a USB drive of at least 5 GB; Windows 11 needs at least 8 GB."
        case .formatUSB:
            return "Insert the USB drive. In Disk Utility choose View → Show All Devices, select the physical USB device (not just a volume) and erase it as MS-DOS (FAT) / Master Boot Record. EkiBoot does the same thing with diskutil, listing only external physical disks."
        case .copyRoot:
            return "Double-click the ISO in Finder to mount it. Copy everything except the sources folder to the USB drive. EkiBoot mounts the image and copies the top-level items for you."
        case .copySources:
            return "Open sources in the mounted ISO and copy every file except install.wim into the sources folder on the USB drive. install.wim is left out because FAT32 cannot store a single file larger than 4 GB."
        case .installTools:
            return "Homebrew and wimlib are used to split the oversized install.wim. Install Homebrew with its official command in Terminal, then run brew install wimlib. EkiBoot can open Terminal with each command ready to run and then check the result."
        case .splitWim:
            return "Run wimlib-imagex split with the original install.wim as input and install.swm on the USB as output. A split size of 4000 means roughly 4 GB per part, producing install.swm, install2.swm, and so on."
        case .verifyEject:
            return "Open the USB drive’s sources folder and confirm that install.wim has been replaced by split files such as install.swm and install2.swm. Then eject the drive safely, insert it into the target PC and boot from USB."
        }
    }
}

enum WindowsEdition: String {
    case win10 = "WIN10"
    case win11 = "WIN11"

    var displayName: String {
        switch self {
        case .win10: return "Windows 10"
        case .win11: return "Windows 11"
        }
    }

    var minimumGB: Int {
        switch self {
        case .win10: return 5
        case .win11: return 8
        }
    }

    var downloadURL: URL {
        switch self {
        case .win10: return URL(string: "https://www.microsoft.com/software-download/windows10")!
        case .win11: return URL(string: "https://www.microsoft.com/software-download/windows11")!
        }
    }

    static func detect(from fileName: String) -> WindowsEdition {
        let name = fileName.lowercased()
        if name.contains("win11") || name.contains("windows11") || name.contains("windows 11") {
            return .win11
        }
        if name.contains("win10") || name.contains("windows10") || name.contains("windows 10") {
            return .win10
        }
        return .win11
    }
}

struct DiskInfo: Identifiable, Hashable {
    let id: String
    let name: String
    let size: Int64
    let content: String
    let mountPoint: String?

    var deviceNode: String { "/dev/\(id)" }

    var sizeText: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}
