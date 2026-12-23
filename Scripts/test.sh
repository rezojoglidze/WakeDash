#!/bin/bash
# Runs every unit test on a simulator. Add --ui for the end-to-end tests, which need about two minutes.
# Usage: Scripts/test.sh <simulator-udid> [--ui]
set -euo pipefail
cd "$(dirname "$0")/.."
SCHEME=WakeDash; [ "${2:-}" = "--ui" ] && SCHEME=WakeDashUITests
xcodebuild test -project WakeDash.xcodeproj -scheme "$SCHEME" -destination "id=$1" \
  | grep -E "error:|warning: [^M]|Test run with|Test Case.*(passed|failed|skipped)|\*\* TEST"
