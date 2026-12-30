#!/bin/bash
# Run every automatic test, as many at the same time as the computer has cores. Usage: ./test.sh [name ...]
# Needs GODOT set to the Godot program, or "godot" on the path. LIMIT is the most seconds for one test (600, or 3000 for hitch), AT_ONCE how many at a time.
cd "$(dirname "$0")/game"
G=${GODOT:-godot}
names=${@:-$(ls workshop/tests/test_*.gd | sed 's/.*test_//; s/\.gd$//' | grep -v '^kit$')} # and "horizon" and "hitch", which draw the picture and take longer
out=$(mktemp -d)
for n in $names; do
  how="--headless --fixed-fps 60 --script res://workshop/tests/run.gd -- $n"; with=""; screen=()
  [ $n = slow ] && how="${how/--fixed-fps 60/--fixed-fps 2}"
  if [ $n = horizon ]; then # this one needs a real picture
    how="--resolution 480x270 --windowed --audio-driver Dummy --fixed-fps 12 --script res://workshop/tests/horizon.gd"; with="xvfb-run -a"
  fi
  if [ $n = hitch ]; then # and so does this, in the browser's way of drawing
    how="--audio-driver Dummy --rendering-method gl_compatibility --rendering-driver opengl3 --script res://workshop/tests/run.gd -- hitch"; mkdir "$out/paint" # the driver leaves a file here for every kind of paint it makes ready
    with="env MESA_SHADER_CAPTURE_PATH=$out/paint MESA_SHADER_CACHE_DISABLE=true xvfb-run -a" # without the cache, or it would only be slow the first time you run this
    screen=(-s "-screen 0 320x180x24") # the smaller the picture, the more a pause stands out
  fi
  while [ $(jobs -rp | wc -l) -ge ${AT_ONCE:-$(nproc)} ]; do wait -n; done
  # each test gets its own settings folder, so it can't change yours
  ( s=$(date +%s); XDG_DATA_HOME="$out/settings_$n" timeout ${LIMIT:-$([ $n = hitch ] && echo 3000 || echo 600)} $with "${screen[@]}" "$G" --path . $how > "$out/$n" 2>&1; r=$?
    echo "  $n took $(( $(date +%s) - s )) s, exit code $r" >> "$out/$n" ) &
done
wait
for n in $names; do
  grep -vE '^\s*$|leaked at exit|still in use at exit|Godot Engine|^\s+at: |GDScript backtrace|^\s+\[[0-9]+\]' "$out/$n" | awk '!seen[$0]++' | head -200
done
bad=0
for n in $names; do
  grep -qE 'FAIL|SCRIPT ERROR' "$out/$n" && bad=1
  grep -qE '[1-9][0-9]* passed, 0 failed' "$out/$n" || bad=1
done
rm -r "$out"
[ $bad = 0 ] && echo "ALL TESTS PASS" || echo "SOMETHING FAILED"
exit $bad
