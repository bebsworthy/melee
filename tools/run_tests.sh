#!/usr/bin/env bash
# Headless test wrapper. Godot often exits 0 even when scripts fail to parse,
# so this script does not trust exit codes alone:
#   1. imports the project (needed on a fresh clone / after new assets)
#   2. smoke-loads each scene in SMOKE_SCENES and expects a SMOKE_OK line
#   3. runs gdUnit4 on tests/
#   4. fails on any SCRIPT ERROR / Parse Error / ERROR line in any log
#   5. fails if gdUnit4 ran fewer test cases than `func test_` definitions in tests/
# Usage: tools/run_tests.sh            (GODOT env var overrides the binary)
#        tools/run_tests.sh --no-private   (as a fresh public clone: every
#                                            assets/_private/ file counts as missing)
set -uo pipefail
NO_PRIVATE=""
if [[ "${1:-}" == "--no-private" ]]; then
  export MELEE_NO_PRIVATE=1
  NO_PRIVATE=", no private assets"
fi
cd "$(dirname "$0")/.."

GODOT="${GODOT:-$(command -v godot)}"
TIMEOUT="${TIMEOUT:-300}"
LOGS=".test-logs"
SMOKE_SCENES=(
  "res://scenes/debug/controller_test.tscn"
  "res://scenes/debug/anim_viewer.tscn"
  "res://scenes/debug/crossfade_spike.tscn"
  "res://scenes/debug/mocap_viewer.tscn"
  "res://scenes/arena/arena.tscn"
)
ERROR_PATTERN='SCRIPT ERROR|Parse Error|^ERROR:|^\s*ERROR:'

rm -rf "$LOGS" && mkdir -p "$LOGS"
fail=0
red() { printf '\033[31m%s\033[0m\n' "$*"; }
green() { printf '\033[32m%s\033[0m\n' "$*"; }

# Run a command with a timeout (macOS has no `timeout` by default).
with_timeout() { perl -e 'alarm shift; exec @ARGV' "$TIMEOUT" "$@"; }

check_log() { # $1 = log file, $2 = label
  if grep -E "$ERROR_PATTERN" "$1" >/dev/null; then
    red "✗ $2: errors in log ($1):"
    grep -E "$ERROR_PATTERN" "$1" | head -20
    fail=1
  fi
}

echo "== import"
with_timeout "$GODOT" --headless --path . --import >"$LOGS/import.log" 2>&1
rc=$?; [ $rc -ne 0 ] && { red "✗ import exit $rc"; fail=1; }
check_log "$LOGS/import.log" import

echo "== smoke"
for scene in "${SMOKE_SCENES[@]}"; do
  name=$(basename "$scene" .tscn)
  with_timeout "$GODOT" --headless --path . "$scene" -- --smoke >"$LOGS/smoke_$name.log" 2>&1
  if grep -q "^SMOKE_OK" "$LOGS/smoke_$name.log"; then
    green "✓ $name: $(grep '^SMOKE_OK' "$LOGS/smoke_$name.log")"
  else
    red "✗ $name: no SMOKE_OK line"; tail -20 "$LOGS/smoke_$name.log"; fail=1
  fi
  check_log "$LOGS/smoke_$name.log" "smoke $name"
done

echo "== unit tests"
# No -d: without the debugger flag Godot can't drop into its interactive `debug>` loop on parse errors.
with_timeout "$GODOT" --headless --path . -s \
  res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests --ignoreHeadlessMode -c \
  >"$LOGS/unit.log" 2>&1
unit_rc=$?
# strip ANSI colours for parsing
sed -E 's/\x1b\[[0-9;]*m//g' "$LOGS/unit.log" >"$LOGS/unit.plain.log"
check_log "$LOGS/unit.plain.log" "unit tests"

expected=$(grep -rhoE '^func test_[A-Za-z0-9_]+' tests --include='*.gd' | wc -l | tr -d ' ')
ran=$(grep -oE '[0-9]+ test cases?' "$LOGS/unit.plain.log" | tail -1 | grep -oE '^[0-9]+')
ran=${ran:-0}
summary=$(grep -E 'Overall Summary|test cases' "$LOGS/unit.plain.log" | tail -1)
echo "   gdUnit4 exit $unit_rc | $summary"
if [ "$unit_rc" -ne 0 ]; then red "✗ gdUnit4 reported failures (exit $unit_rc)"; fail=1; fi
if [ "$ran" -lt "$expected" ]; then
  red "✗ ran $ran test cases but tests/ defines $expected (a suite probably failed to load)"; fail=1
fi

echo
if [ $fail -eq 0 ]; then
  green "ALL CHECKS PASSED ($ran/$expected test cases, ${#SMOKE_SCENES[@]} smoke scene(s)$NO_PRIVATE)"
else
  red "CHECKS FAILED — logs in $LOGS/"
fi
exit $fail
