#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build --product ReadText
read_text="$(swift build --show-bin-path)/ReadText"

open build/PomodoroBar.app
sleep 3
pid="$(pgrep -x PomodoroBar)"
trap 'kill "$pid"' EXIT

for attempt in {1..10}; do
    screencapture -x build/screen.png && break
    echo "screen not available, attempt $attempt"
    sleep 2
done
if [ ! -s build/screen.png ]; then
    system_profiler SPDisplaysDataType
    exit 1
fi
"$read_text" build/screen.png | tee build/screen.txt
grep -q 'y[0-3]% .*25:00' build/screen.txt
