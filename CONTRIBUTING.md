Contributing to EkiBoot
=======================

Thanks for wanting to help. EkiBoot is a small native macOS app, so most changes are a single Swift file plus a test.

Getting started
---------------

```bash
git clone <your-fork-url>
cd EkiBoot
./build.sh
./test.sh
```

`./build.sh` writes `dist/EkiBoot.app`. `./test.sh` compiles and runs the helper tests. Both need macOS 12 or later and Swift (Xcode or Command Line Tools).

Project layout
--------------

| Path | Purpose |
| --- | --- |
| `Sources/EkiBootApp.swift` | App entry point |
| `Sources/AppState.swift` | Step state machine and all user actions |
| `Sources/Models.swift` | Steps, Windows editions, disk model |
| `Sources/Shell.swift` | `Process`, admin auth, Terminal helpers |
| `Sources/Operations.swift` | `diskutil`, `hdiutil`, file operations |
| `Sources/Log.swift` | Timestamped log file |
| `Sources/Views/` | SwiftUI views |
| `Tests/main.swift` | Helper tests |
| `build.sh`, `test.sh` | Build and test scripts |

Making changes
--------------

* Keep the seven guide steps in order. New steps belong in the `Step` enum, and a step should only unlock after the previous one is complete.
* Never weaken the erase safety checks: only list external whole disks and keep the typed device-name confirmation.
* Log anything that changes disk contents or runs a command through `AppState.log` or `AppLog`.
* Add or update a test in `Tests/main.swift` for changes to shell quoting, disk filtering, or copying.
* Prefer self-explanatory names over comments. Keep comments only when the reason for code is not obvious.
* Run `./test.sh` and `./build.sh` before opening a pull request.

Reporting bugs
--------------

Open an issue with:

* macOS version and Mac model
* Windows ISO (10 or 11) and roughly its size
* USB drive size and the step where it failed
* the log from `~/Library/Logs/EkiBoot/EkiBoot.log`

The log is the fastest way to see which command or copy failed.

Commits and pull requests
-------------------------

* Use a short, descriptive commit message.
* Keep one change per pull request.
* Describe what you changed and how you tested it.

Releases
--------

See [RELEASING.md](RELEASING.md) for how ready-made builds are published.

License
-------

By contributing you agree that your work is licensed under the [MIT License](LICENSE).
