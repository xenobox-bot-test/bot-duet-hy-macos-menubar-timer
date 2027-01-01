#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build --product ReadText
swift build --product AppWindowCheck
read_text="$(swift build --show-bin-path)/ReadText"
window_check="$(swift build --show-bin-path)/AppWindowCheck"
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
files="$(mktemp -d /tmp/pomodoro.XXXXXX)"
cleanup() {
    quit
    rm -rf "$files"
    rm -f "$records" "$(dirname "$records")"/before-restore-*.json
    for key in menuBarContent showsFloatingTimer showsLargeFloatingTimer pausesWhenLocked keepsScreenOn coversScreenOnBreaks playsFocusSound focusSoundLevel focusStartShortcut timerShortcut taskShortcut "NSWindow Frame FloatingTimer" "NSWindow Frame TimerWindow"; do
        defaults delete "$bundle_id" "$key" 2>/dev/null || true
    done
    shrink_screens
}

shrink_screens() {
    local image
    for image in build/*.png; do
        [ -s "$image" ] || continue
        sips -s format jpeg -s formatOptions 70 "$image" --out "${image%.png}.jpg" >/dev/null \
            || echo "could not shrink $image"
    done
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
    "$read_text" "build/$1.png" > "build/$1.txt"
}

show() {
    echo "--- $1"
    cat "build/$1.txt"
}

has_in_menu_bar() {
    local name="$1" text
    shift
    for text in "$@"; do
        grep -q "y[0-3]% .*$text" "build/$name.txt" || return 1
    done
}

launch_and_expect() {
    local name="$1" deadline=$((SECONDS + 10))
    shift
    open build/PomodoroBar.app
    until capture "$name" && has_in_menu_bar "$name" "$@"; do
        if [ "$SECONDS" -ge "$deadline" ]; then
            show "$name"
            echo "not in the menu bar: $*"
            exit 1
        fi
        sleep 0.2
    done
    show "$name"
    pgrep -x PomodoroBar
    quit
}

launch_and_expect first-launch 25:00

state='{"configuration":{"focusDuration":1500,"shortBreakDuration":300,"longBreakDuration":900,"focusesPerLongBreak":4},"phase":"focus","status":{"paused":{"remaining":754}},"completedFocusesInCycle":1,"startedDuration":1500}'
defaults write "$bundle_id" timerState -data "$(printf '%s' "$state" | xxd -p | tr -d '\n')"
defaults write "$bundle_id" menuBarContent task
mkdir -p "$(dirname "$records")"
recent=$(($(date +%s) - 978307200 - 3600))
task=8B1C2E0A-5D0F-4C3E-9C55-0D2A7F1B6E11
printf '{"tasks":[{"id":"%s","title":"Write report","isDone":false,"completedFocuses":1}],"activeTaskID":"%s","sessions":[{"phase":"focus","duration":1500,"endedAt":810000000,"taskID":"%s","timeZoneIdentifier":"Asia/Seoul"},{"phase":"focus","duration":1500,"endedAt":%s,"taskID":"%s"}]}' "$task" "$task" "$task" "$recent" "$task" > "$records"
launch_and_expect relaunch-with-paused-session 12:34 "Write report"

open build/PomodoroBar.app
check_windows() {
    "$window_check" "$@" && return
    capture window-check-failed
    show window-check-failed
    log show --last 2m --style compact --predicate 'subsystem == "PomodoroBar"' | tail -20
    exit 1
}
check_windows open-settings
capture settings-window
show settings-window
check_windows close-settings
check_windows shortcut
check_windows change-shortcut
check_windows chart
check_windows period
check_windows window
check_windows small-timer
check_windows lock
check_windows paste
check_windows drag
check_windows files "$files"
check_windows end-time
check_windows quick-entry
check_windows links
check_windows service
check_windows break-screen
check_windows sound
quit
defaults write "$bundle_id" focusStartShortcut "No Such Shortcut"
open build/PomodoroBar.app
check_windows run-shortcut
quit
