#!/bin/bash
# Builds, installs and captures every screen in light and dark mode, using the DEBUG launch arguments.
# Usage: Scripts/screenshots.sh <simulator-udid> <output-dir> [content-size, e.g. accessibility-large]
#
# This replaces the app and erases its data on that simulator.
set -euo pipefail
SIM=$1; mkdir -p "$2"; OUT=$(cd "$2" && pwd); SIZE=${3:-large}
BUNDLE_ID=com.joglika.wakedash
cd "$(dirname "$0")/.."

# Outside ~/Desktop: see "Toolchain" in CLAUDE.md.
DERIVED="${TMPDIR:-/tmp}/wakedash-screenshots"
xcodebuild build -project WakeDash.xcodeproj -scheme WakeDash -destination "id=$SIM" \
  -derivedDataPath "$DERIVED" CODE_SIGNING_ALLOWED=NO -quiet
xcrun simctl bootstatus "$SIM" -b >/dev/null
xcrun simctl uninstall "$SIM" "$BUNDLE_ID" 2>/dev/null || true
xcrun simctl install "$SIM" "$DERIVED/Build/Products/Debug-iphonesimulator/WakeDash.app"
xcrun simctl ui "$SIM" content_size "$SIZE"

shot() { # name appearance args...
  local name=$1 mode=$2; shift 2
  xcrun simctl terminate "$SIM" "$BUNDLE_ID" 2>/dev/null || true
  xcrun simctl ui "$SIM" appearance "$mode"
  xcrun simctl launch "$SIM" "$BUNDLE_ID" -demoAlarms -demoCamera "$@" >/dev/null
  sleep 4
  xcrun simctl io "$SIM" screenshot "$OUT/$name-$mode.png" >/dev/null 2>&1
}
ready=(-hasOnboarded YES -seedDemoData)
for step in try solved alarm; do shot "onboarding-$step" light -hasOnboarded NO -onboardingStep $step; done
for mode in light dark; do
  shot alarms $mode "${ready[@]}"
  shot editor $mode "${ready[@]}" -screen editor
  shot insights $mode "${ready[@]}" -startTab insights
  shot settings $mode "${ready[@]}" -startTab settings
done
for screen in math memory barcode preview; do shot $screen light "${ready[@]}" -screen $screen; done
shot goodmorning light "${ready[@]}" -screen goodmorning
xcrun simctl ui "$SIM" content_size large
xcrun simctl ui "$SIM" appearance light
echo "Saved to $OUT"
