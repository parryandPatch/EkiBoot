#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP="$ROOT/dist/EkiBoot.app"
SOURCES=("$ROOT"/Sources/*.swift "$ROOT"/Sources/Views/*.swift)

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

if [[ "${1:-}" == "--universal" ]]; then
    WORK="$(mktemp -d)"
    trap 'rm -rf "$WORK"' EXIT
    echo "Building universal EkiBoot (arm64 + x86_64, macOS 12+)…"
    swiftc -O -target arm64-apple-macosx12.0 "${SOURCES[@]}" -o "$WORK/EkiBoot-arm64"
    swiftc -O -target x86_64-apple-macosx12.0 "${SOURCES[@]}" -o "$WORK/EkiBoot-x86_64"
    lipo -create -output "$APP/Contents/MacOS/EkiBoot" "$WORK/EkiBoot-arm64" "$WORK/EkiBoot-x86_64"
else
    ARCH="$(uname -m)"
    echo "Building EkiBoot for $ARCH (macOS 12+)…"
    swiftc -O -target "$ARCH-apple-macosx12.0" "${SOURCES[@]}" -o "$APP/Contents/MacOS/EkiBoot"
fi

cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"

if [ -f "$ROOT/Resources/AppIcon.icns" ]; then
    cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

codesign --force --deep -s - "$APP" >/dev/null 2>&1 || true

echo "Built: $APP"
