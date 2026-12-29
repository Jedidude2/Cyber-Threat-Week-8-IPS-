#!/bin/bash
# Record what a player hears in a few places and measure how loud it is. Usage: ./listen.sh [folder to keep the recordings in]
# Needs GODOT, and Python with numpy. Runs at normal speed, two halves at the same time.
here="$(cd "$(dirname "$0")" && pwd)"; G=${GODOT:-godot}; keep="${1:-$(mktemp -d)}"; mkdir -p "$keep"; keep="$(cd "$keep" && pwd)"; cd "$here/game"
for part in raft island; do
  HOME="$keep/$part" XDG_DATA_HOME="$keep/$part" timeout 110 "$G" --headless --audio-driver Dummy --path . --script res://workshop/tests/run.gd -- listen "$part" 2>&1 | grep -E 'FAIL|SCRIPT ERROR|recorded' &
done; wait
find "$keep/raft" "$keep/island" -name '*.wav' -exec mv {} "$keep/" \;
${PYTHON:-python3} "$here/tools/check_loudness.py" "$keep"
