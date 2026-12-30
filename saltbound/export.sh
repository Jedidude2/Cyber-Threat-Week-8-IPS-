#!/bin/bash
# Make the playable builds. Usage: ./export.sh [output folder]
# Needs GODOT set to the Godot program (or "godot" on the path) and its export templates installed.
here="$(cd "$(dirname "$0")" && pwd)"; out="${1:-$here/builds}"; G=${GODOT:-godot}
mkdir -p "$out/windows" "$out/browser"; out="$(cd "$out" && pwd)"; cd "$here/game"
timeout 200 "$G" --headless --path . --export-release Windows "$out/windows/Saltbound.exe" 2>&1 | grep -E 'ERROR|WARNING'
timeout 200 "$G" --headless --path . --export-release Browser "$out/browser/index.html" 2>&1 | grep -E 'ERROR|WARNING'
cp workshop/title.jpg assets/fonts/marker.woff2 assets/fonts/label.woff2 "$out/browser/"
python3 ../tools/pack_as_text.py "$out/browser/index.pck" "$out/browser" && rm -f "$out/browser/index.pck" "$out/browser/index.png"
# One file to hand to a mate, with the licences that have to travel with it.
python3 - "$out" "$here" <<'END'
import sys, zipfile
out, here = sys.argv[1:]
with zipfile.ZipFile(out + "/Saltbound-Windows.zip", "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    z.write(out + "/windows/Saltbound.exe", "Saltbound/Saltbound.exe")
    for source, name in (("windows/Read-me-first.txt", "Read-me-first.txt"), ("windows/Godot-licence.txt", "Licences/Godot.txt"),
                         ("game/assets/fonts/label-licence.txt", "Licences/Barlow-Condensed.txt"),
                         ("game/assets/fonts/marker-licence.txt", "Licences/Permanent-Marker.txt"),
                         ("game/assets/fonts/hand_nan-licence.txt", "Licences/Patrick-Hand.txt"), ("game/assets/fonts/hand_pip-licence.txt", "Licences/Caveat.txt"),
                         ("game/assets/fonts/hand_marrow-licence.txt", "Licences/Homemade-Apple.txt"), ("game/assets/fonts/hand_cutter-licence.txt", "Licences/Reenie-Beanie.txt"),
                         ("CREDITS.md", "Credits.txt")):
        text = open(here + "/" + source, encoding="utf-8").read().replace("\r\n", "\n").replace("\n", "\r\n")
        z.writestr("Saltbound/" + name, text.encode("utf-8"))
END
( cd "$out" && sha256sum Saltbound-Windows.zip )
ls -la "$out/windows" "$out/browser" | awk 'NF > 8 && $9 !~ /^\.+$/ {printf "%10d  %s\n", $5, $9}'
# What is stored in the scenes has to arrive in the build. It takes about 20 seconds.
GODOT="$G" python3 "$here/tools/same_in_the_build.py" "$here/game" "$out/windows/Saltbound.exe" || exit 1
