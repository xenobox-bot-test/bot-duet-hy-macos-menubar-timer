#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build --product ReadText
read_text="$(swift build --show-bin-path)/ReadText"

capture() {
    screencapture -x "build/$1.png"
    echo "--- $1"
    "$read_text" "build/$1.png" | tee "build/$1.txt"
}

press() {
    echo "--- $1"
    perl -e 'alarm 15; exec @ARGV' osascript -e "$2" || echo "input unavailable"
}

open build/PomodoroBar.app
sleep 3
pid="$(pgrep -x PomodoroBar)"
trap 'kill "$pid"' EXIT

capture idle
press "Control-Option-Command-P" \
    'tell application "System Events" to keystroke "p" using {control down, option down, command down}'
sleep 3
capture running
press "Menu bar item" \
    'tell application "System Events" to tell process "PomodoroBar" to click menu bar item 1 of menu bar 2'
sleep 2
capture popover

kill -0 "$pid"
grep -q '25:00' build/idle.txt
