#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --product PomodoroBar
binary="$(swift build -c release --show-bin-path)/PomodoroBar"
app="build/PomodoroBar.app"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp "$binary" "$app/Contents/MacOS/PomodoroBar"
cp -R Resources/*.lproj "$app/Contents/Resources/"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "$app"
