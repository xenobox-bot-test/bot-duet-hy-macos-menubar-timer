#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build --product LoginItemCheck
app="build/LoginItemCheck.app"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp Resources/Info.plist "$app/Contents/Info.plist"
plutil -replace CFBundleExecutable -string LoginItemCheck "$app/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string dev.xenobox.duet-hy.LoginItemCheck "$app/Contents/Info.plist"
cp "$(swift build --show-bin-path)/LoginItemCheck" "$app/Contents/MacOS/LoginItemCheck"
codesign --force --sign - "$app"
"$app/Contents/MacOS/LoginItemCheck"
