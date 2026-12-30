#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build --build-tests
bin="$(swift build --show-bin-path)"
work="$(mktemp -d /tmp/pomodoro-tests.XXXXXX)"
trap 'rm -rf "$work"' EXIT

swift test list --skip-build | grep -E '^[A-Za-z]+\.[A-Za-z]+/test' > "$work/all"
grep '^PomodoroCoreTests\.' "$work/all" > "$work/core.tests"
grep '^PomodoroUITests\.AccessibilityTests/' "$work/all" | awk -v work="$work" '{ print > (work "/read" (NR % 3 + 1) ".tests") }'
grep '^PomodoroUITests\.' "$work/all" | grep -v '\.AccessibilityTests/' > "$work/screens.tests"

bundle_of() {
    local bundle="$bin/$1.xctest"
    [ -d "$bundle" ] || bundle="$bin/PomodoroBarPackageTests.xctest"
    echo "$bundle"
}

run() {
    xcrun xctest -XCTest "$(paste -sd, "$work/$1.tests")" "$(bundle_of "$2")" > "$work/$1.out.log" 2> "$work/$1.log"
}

run core PomodoroCoreTests &
jobs="core:$!"
for part in read1 read2 read3 screens; do
    run "$part" PomodoroUITests &
    jobs="$jobs $part:$!"
done

status=0
for job in $jobs; do
    result=0
    wait "${job#*:}" || result=$?
    echo "--- ${job%%:*}, exit code $result"
    cat "$work/${job%%:*}.out.log" "$work/${job%%:*}.log"
    [ "$result" -eq 0 ] || status=1
done

listed=$(wc -l < "$work/all" | tr -d ' ')
passed=$(cat "$work"/*.log | LC_ALL=C grep -aoE "Test Case '[^']*' passed" | wc -l | tr -d ' ')
echo "$passed of $listed tests passed"
[ "$passed" -eq "$listed" ] || status=1
exit "$status"
