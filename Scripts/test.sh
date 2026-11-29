#!/usr/bin/env bash
# Run the core test suite. The core is pure Swift with no UI, so it runs on macOS
# in milliseconds, without a simulator runtime.
set -euo pipefail

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

cd "$ROOT/Core"
exec swift test "$@"
