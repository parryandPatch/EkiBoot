EkiBoot: Windows Bootable USB Maker for macOS
=============================================

[![License](https://img.shields.io/badge/license-MIT-blue.svg?style=flat-square)](LICENSE)
[![Build](https://img.shields.io/badge/build-swiftc-blue.svg?style=flat-square)](#compilation)

EkiBoot is a small macOS app that creates a Windows 10 or Windows 11 bootable USB drive by following a step-by-step guide.

Screenshot
--------
![Step 1 Page](/Images/ekiboot_screen.png)


Features
--------

* Walks the guide in order, unlocking each step after the previous one finishes
* Lists external whole disks only, with typed confirmation before erasing
* Formats the USB as FAT32 with a Master Boot Record
* Copies the ISO contents, excluding `install.wim`
* Uses Homebrew and wimlib to split `install.wim` into `.swm` parts
* Shows real byte-based copy and split progress
* Writes a timestamped log to `~/Library/Logs/EkiBoot/EkiBoot.log`
* Verifies the split files and ejects the drive
* Native SwiftUI, about 1 MB, no installer required

Compilation
-----------

Requires macOS 12 or later and Swift, from Xcode or the Command Line Tools.

```bash
./build.sh
```

The app is written to `dist/EkiBoot.app`.

Tests
-----

```bash
./test.sh
```

Releases
--------

Ready-made universal builds for Apple Silicon and Intel Macs are attached to the GitHub Releases page of this repository. Download the DMG to open EkiBoot directly or drag it to Applications. A zip is also available. Users do not need to build the app.

Additional information
----------------------

* [Contributing](CONTRIBUTING.md)
* [Releasing](RELEASING.md)
* [License](LICENSE)
* Logs: `~/Library/Logs/EkiBoot/EkiBoot.log`

Enhancements/Bugs
-----------------

Please use the GitHub issue tracker for this repository to report problems or suggest features. Include the log from `~/Library/Logs/EkiBoot/EkiBoot.log` when reporting a failure.
