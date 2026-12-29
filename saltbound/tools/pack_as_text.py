"""Turn the .pck file Godot writes for the browser into text: game.json, which lists the parts, and the parts themselves.

Some web hosts only pass on kinds of file they know, and .pck is not one of them. Everyone serves JSON. Many also refuse
big files, so it is squeezed with gzip and cut into parts. fetchData in game/workshop/web_page.html turns it all back.

Usage: python3 pack_as_text.py index.pck output_folder
"""
import base64
import glob
import gzip
import hashlib
import json
import os
import sys

ROW = 3_000_000  # must divide by 3, so that every row stands on its own
PART = 6 * ROW  # 24 MB once it is text

source, out = sys.argv[1:]
data = open(source, "rb").read()
small = gzip.compress(data, 9, mtime=0)
for old in glob.glob(os.path.join(out, "part_*.json")):
    os.remove(old)
parts, letters = [], 0
for start in range(0, len(small), PART):
    piece = small[start:start + PART]
    # Each part is named after what is in it, so a page that is loading never gets half of an old game and half of a new one.
    name = "part_%d_%s.json" % (len(parts) + 1, hashlib.sha256(piece).hexdigest()[:10])
    with open(os.path.join(out, name), "w") as f:
        f.write("[" + ",\n".join(json.dumps(base64.b64encode(piece[i:i + ROW]).decode()) for i in range(0, len(piece), ROW)) + "]\n")
    parts.append(name)
    letters += os.path.getsize(os.path.join(out, name))
with open(os.path.join(out, "game.json"), "w") as f:
    json.dump({"parts": parts, "letters": letters, "bytes": len(data)}, f)
back = b"".join(base64.b64decode(row) for name in parts for row in json.load(open(os.path.join(out, name))))
if gzip.decompress(back) != data:
    sys.exit("the parts do not hold the same data as the .pck file")
