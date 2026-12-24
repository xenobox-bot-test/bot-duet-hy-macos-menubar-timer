#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build --product LanguageCheck
app="build/LanguageCheck.app"

rm -rf "$app"
cp -R build/PomodoroBar.app "$app"
rm "$app/Contents/MacOS/PomodoroBar"
plutil -replace CFBundleExecutable -string LanguageCheck "$app/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string dev.xenobox.duet-hy.LanguageCheck "$app/Contents/Info.plist"
cp "$(swift build --show-bin-path)/LanguageCheck" "$app/Contents/MacOS/LanguageCheck"
codesign --force --sign - "$app"

expect() {
    shown="$("$app/Contents/MacOS/LanguageCheck" -AppleLanguages "($1)")"
    echo "[language] system $1: $shown"
    [ "$shown" = "$2" ]
}

english="en | Focus session done | Time for a short break."
korean="ko | 집중 시간이 끝났어요 | 짧게 쉴 시간이에요."
expect ko-KR "$korean"
expect en-US "$english"
expect fr-FR "$english"
