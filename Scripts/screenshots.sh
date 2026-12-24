#!/bin/bash
# Builds, installs and captures every screen in light and dark mode, using the DEBUG launch arguments.
# Usage: Scripts/screenshots.sh <simulator-udid> <output-dir> [content-size, e.g. accessibility-large] [language: en or ka]
#
# This replaces the app and erases its data on that simulator.
set -euo pipefail
SIM=$1; mkdir -p "$2"; OUT=$(cd "$2" && pwd); SIZE=${3:-large}; LANGUAGE=${4:-en}
BUNDLE_ID=com.joglika.wakedash
cd "$(dirname "$0")/.."

# Outside ~/Desktop: see "Toolchain" in CLAUDE.md.
DERIVED="${TMPDIR:-/tmp}/wakedash-screenshots"
# One build at a time, so that several simulators can be captured at once.
lockf -k "$DERIVED.lock" xcodebuild build -project WakeDash.xcodeproj -scheme WakeDash -destination "id=$SIM" \
  -derivedDataPath "$DERIVED" CODE_SIGNING_ALLOWED=NO -quiet
xcrun simctl bootstatus "$SIM" -b >/dev/null
xcrun simctl uninstall "$SIM" "$BUNDLE_ID" 2>/dev/null || true
xcrun simctl install "$SIM" "$DERIVED/Build/Products/Debug-iphonesimulator/WakeDash.app"
xcrun simctl ui "$SIM" content_size "$SIZE"

shot() { # name appearance args...
  local name=$1 mode=$2; shift 2
  xcrun simctl terminate "$SIM" "$BUNDLE_ID" 2>/dev/null || true
  xcrun simctl ui "$SIM" appearance "$mode"
  xcrun simctl launch "$SIM" "$BUNDLE_ID" ${DEMO:--demoAlarms} -demoCamera -AppleLanguages "($LANGUAGE)" "$@" >/dev/null
  sleep 3
  xcrun simctl io "$SIM" screenshot "$OUT/$name-$mode.png" >/dev/null 2>&1
}
ready=(-hasOnboarded YES -seedDemoData)
for mode in light dark; do
  shot first-launch $mode -hasOnboarded NO
  shot home $mode "${ready[@]}"
  shot home-skipped $mode "${ready[@]}" -sea skipped
  shot editor $mode "${ready[@]}" -screen editor
  shot raft $mode "${ready[@]}" -place raft
  shot settings $mode "${ready[@]}" -place settings
done
DEMO="-demoAlarms denied" shot home-frozen light "${ready[@]}"
shot home-empty light -hasOnboarded YES
shot home-off light "${ready[@]}" -sea calm
shot home-check light "${ready[@]}" -sea check
for screen in stack:math pearls:memory dive:barcode rehearsal:preview goodmorning:goodmorning; do
  shot "${screen%%:*}" light "${ready[@]}" -screen "${screen##*:}"
done
xcrun simctl ui "$SIM" content_size large
xcrun simctl ui "$SIM" appearance light
echo "Saved to $OUT"
