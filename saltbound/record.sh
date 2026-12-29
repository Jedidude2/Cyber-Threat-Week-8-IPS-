#!/bin/bash
# Record the self-playing tour with sound. Usage: ./record.sh <out.mp4> [width height frames-a-second]
cd "$(dirname "$0")/game"
G=${GODOT:-godot}; w=${2:-960}; h=${3:-540}; f=${4:-30}
d=$(mktemp -d)
timeout ${LIMIT:-590} xvfb-run -a -s "-screen 0 ${w}x${h}x24" "$G" --path . --rendering-method forward_plus --resolution ${w}x${h} --windowed \
  --write-movie "$d/tour.avi" --fixed-fps $f --script res://workshop/tests/run.gd -- demo > "$d/log" 2>&1
grep -E 'SCRIPT ERROR|demo:' "$d/log"
ffmpeg -loglevel error -y -i "$d/tour.avi" -c:v libx264 -crf 21 -preset veryfast -pix_fmt yuv420p -c:a aac -b:a 160k -movflags +faststart "$1"
rm -r "$d"
