#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build --product ReadText
swift build --product SettingsWindowCheck
read_text="$(swift build --show-bin-path)/ReadText"
settings_window_check="$(swift build --show-bin-path)/SettingsWindowCheck"
bundle_id="$(plutil -extract CFBundleIdentifier raw Resources/Info.plist)"

records="$HOME/Library/Application Support/PomodoroBar/tracker.json"
if [ -e "$records" ]; then
    echo "$records already exists, not running on a Mac that uses the app"
    exit 1
fi

quit() {
    pkill -x PomodoroBar || true
    while pgrep -x PomodoroBar >/dev/null; do sleep 0.2; done
}
cleanup() {
    quit
    rm -f "$records"
    defaults delete "$bundle_id" menuBarContent 2>/dev/null || true
}
trap cleanup EXIT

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
defaults write "$bundle_id" menuBarContent task
mkdir -p "$(dirname "$records")"
task=8B1C2E0A-5D0F-4C3E-9C55-0D2A7F1B6E11
printf '{"tasks":[{"id":"%s","title":"Write report","isDone":false,"completedFocuses":0}],"activeTaskID":"%s","sessions":[]}' "$task" "$task" > "$records"
launch_and_expect relaunch-with-paused-session 12:34
grep -q "y[0-3]% .*Write report" build/relaunch-with-paused-session.txt

open build/PomodoroBar.app
sleep 3
"$settings_window_check" open || { capture settings-window-failed; exit 1; }
capture settings-window
"$settings_window_check" close
quit
