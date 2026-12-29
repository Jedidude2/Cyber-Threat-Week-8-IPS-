"""Cut down the scans used for plants, stones and things adrift. prep_scans.py does the work, this only lists more of them.

Runs inside Blender:
  blender -b --python prep_nature.py -- <folder of downloaded models> <output folder> name [name ...]
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Matrix
import prep_scans as P

# out name: (source model, only the part ending in, target triangles, smooth angle, origin)
SCANS = {
    "stone_a": ("rock_09", None, 200, 40, "base"),
    "stone_b": ("stone_01", None, 260, 40, "base"),
    "stone_c": ("rock_07", None, 340, 40, "base"),
}
SIZE = {"stone_a": 1.0, "stone_b": 1.35, "stone_c": 1.0}   # how much bigger than life

P.SCANS.clear()
P.SCANS.update(SCANS)


def resize(path, by):
    """Makes a saved mesh bigger or smaller."""
    out = []
    for line in open(path):
        if line.startswith("v "):
            w = line.split()
            line = "v " + " ".join("%.5f" % (float(x) * by) for x in w[1:4]) + "\n"
        out.append(line)
    open(path, "w").writelines(out)


if __name__ == "__main__":
    src, out, *names = sys.argv[sys.argv.index("--") + 1:]
    for n in names or SCANS:
        P.prep(n, src, out)
        if SIZE.get(n, 1.0) != 1.0:
            resize(os.path.join(out, n + ".obj"), SIZE[n])
