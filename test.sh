#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BINARY="${TMPDIR:-/tmp}/ekiboot_tests"

swiftc "$ROOT/Tests/main.swift" \
    "$ROOT/Sources/Models.swift" \
    "$ROOT/Sources/Shell.swift" \
    "$ROOT/Sources/Operations.swift" \
    "$ROOT/Sources/Log.swift" \
    -o "$BINARY"

"$BINARY" "$@"
