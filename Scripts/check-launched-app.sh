#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build --product ReadText
read_text="$(swift build --show-bin-path)/ReadText"
bundle_id="$(plutil -extract CFBundleIdentifier raw Resources/Info.plist)"

quit() {
    pkill -x PomodoroBar || true
    while pgrep -x PomodoroBar >/dev/null; do sleep 0.2; done
}
trap quit EXIT

capture() {
    for attempt in {1..10}; do
        screencapture -x "build/$1.png" && break
        echo "screen not available, attempt $attempt"
        sleep 2
    done
    if [ ! -s "build/$1.png" ]; then
        system_profiler SPDisplaysDataType
        exit 1
    fi
    echo "--- $1"
    "$read_text" "build/$1.png" | tee "build/$1.txt"
}

launch_and_expect() {
    open build/PomodoroBar.app
    sleep 3
    pgrep -x PomodoroBar
    capture "$1"
    grep -q "y[0-3]% .*$2" "build/$1.txt"
    quit
}

launch_and_expect first-launch 25:00

state='{"configuration":{"focusDuration":1500,"shortBreakDuration":300,"longBreakDuration":900,"focusesPerLongBreak":4},"phase":"focus","status":{"paused":{"remaining":754}},"completedFocusesInCycle":1,"startedDuration":1500}'
defaults write "$bundle_id" timerState -data "$(printf '%s' "$state" | xxd -p | tr -d '\n')"
launch_and_expect relaunch-with-paused-session 12:34
