#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MASTER="$ROOT/Resources/AppIcon.png"
ICONSET="$(mktemp -d)/EkiBoot.iconset"

mkdir -p "$ICONSET"

swift "$ROOT/Scripts/make_icon.swift" "$MASTER" >/dev/null

sizes=(
  "16:16"
  "16@2x:32"
  "32:32"
  "32@2x:64"
  "128:128"
  "128@2x:256"
  "256:256"
  "256@2x:512"
  "512:512"
  "512@2x:1024"
)

for entry in "${sizes[@]}"; do
  name="${entry%%:*}"
  pixels="${entry##*:}"
  sips -z "$pixels" "$pixels" "$MASTER" --out "$ICONSET/icon_${name}.png" >/dev/null
done

iconutil -c icns "$ICONSET" -o "$ROOT/Resources/AppIcon.icns"
rm -rf "$(dirname "$ICONSET")"

echo "Wrote $ROOT/Resources/AppIcon.icns"
