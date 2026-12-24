#!/bin/bash
# Draws the app icon and the launch image from the same outlines the app draws Pebble with.
# Usage: Scripts/generate_icon.sh
set -euo pipefail
cd "$(dirname "$0")/.."
PEBBLE=Packages/WakeDashDesignSystem/Sources/WakeDashDesignSystem/Pebble
BUILD=$(mktemp -d)
xcrun --sdk macosx swiftc -O -o "$BUILD/icon" Scripts/icon/main.swift \
  $PEBBLE/OutlinePath.swift $PEBBLE/PebbleArt.swift $PEBBLE/PebblePainter.swift
"$BUILD/icon" WakeDashApp/Resources/Assets.xcassets
