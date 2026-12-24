#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build --product ReadText
read_text="$(swift build --show-bin-path)/ReadText"

open build/PomodoroBar.app
sleep 3
pid="$(pgrep -x PomodoroBar)"
trap 'kill "$pid"' EXIT

screencapture -x build/screen.png
"$read_text" build/screen.png | tee build/screen.txt
grep -q 'y[0-3]% .*25:00' build/screen.txt
