#!/bin/bash
# Rebuild the scenes. Usage: build.sh [settings] [import]
cd "$(dirname "$0")/game"
G=${GODOT:-godot}
for step in "$@"; do
  case $step in
    settings) timeout 60 "$G" --headless --path . --script res://workshop/setup_project.gd 2>&1 | grep -E 'ERROR|saved' ;;
    import) timeout 280 "$G" --headless --path . --import 2>&1 | grep -E 'ERROR' ;;
  esac
done
timeout 100 xvfb-run -a -s "-screen 0 64x64x24" "$G" --path . --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --script res://workshop/build_scenes.gd 2>&1 | grep -vE '^\s*$|Godot Engine|OpenGL|note|sandbox'
