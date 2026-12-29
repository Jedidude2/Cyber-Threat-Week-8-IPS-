#!/bin/bash
# Run every automatic test at the same time. Usage: ./test.sh [name ...]
# Needs GODOT set to the Godot program, or "godot" on the path.
cd "$(dirname "$0")/game"
G=${GODOT:-godot}
names=${@:-deck water island controller slow} # and "horizon", which draws the picture and takes longer
out=$(mktemp -d)
for n in $names; do
  how="--headless --fixed-fps 60 --script res://workshop/tests/run.gd -- $n"; with=""
  [ $n = slow ] && how="${how/--fixed-fps 60/--fixed-fps 2}"
  if [ $n = horizon ]; then # this one needs a real picture
    how="--resolution 480x270 --windowed --audio-driver Dummy --fixed-fps 12 --script res://workshop/tests/horizon.gd"; with="xvfb-run -a"
  fi
  # each test gets its own settings folder, so it can't change yours
  ( s=$(date +%s); XDG_DATA_HOME="$out/settings_$n" timeout ${LIMIT:-170} $with "$G" --path . $how > "$out/$n" 2>&1; r=$?
    echo "  $n took $(( $(date +%s) - s )) s, exit code $r" >> "$out/$n" ) &
done
wait
for n in $names; do
  grep -vE '^\s*$|leaked at exit|still in use at exit|Godot Engine|^\s+at: |GDScript backtrace|^\s+\[[0-9]+\]' "$out/$n" | awk '!seen[$0]++' | head -60
done
bad=0
for n in $names; do
  grep -qE 'FAIL|SCRIPT ERROR' "$out/$n" && bad=1
  grep -qE '[1-9][0-9]* passed, 0 failed' "$out/$n" || bad=1
done
rm -r "$out"
[ $bad = 0 ] && echo "ALL TESTS PASS" || echo "SOMETHING FAILED"
exit $bad
