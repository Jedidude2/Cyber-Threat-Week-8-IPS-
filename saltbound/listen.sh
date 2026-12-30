#!/bin/bash
# Record what a player hears in a few places and measure how loud it is. Usage: ./listen.sh [folder to keep the recordings in]
# Needs GODOT, and Python with numpy. Runs at normal speed, two places at the same time.
here="$(cd "$(dirname "$0")" && pwd)"; G=${GODOT:-godot}; keep="${1:-$(mktemp -d)}"; mkdir -p "$keep"; keep="$(cd "$keep" && pwd)"; cd "$here/game"
for two in "raft island" "town storm"; do
  for part in $two; do
    HOME="$keep/$part" XDG_DATA_HOME="$keep/$part" timeout 110 "$G" --headless --audio-driver Dummy --path . --script res://workshop/tests/run.gd -- listen "$part" 2>&1 | grep -E 'FAIL|SCRIPT ERROR|recorded' &
  done; wait
  for part in $two; do find "$keep/$part" -name '*.wav' -exec mv {} "$keep/" \;; done
done
${PYTHON:-python3} "$here/tools/check_loudness.py" "$keep"
