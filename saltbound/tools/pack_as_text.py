"""Turn the .pck file Godot writes for the browser into game.json, a list of rows of text.

Some web hosts only pass on kinds of file they know, and .pck is not one of them. Everyone serves JSON.
fetchData in game/workshop/web_page.html turns it back.

Usage: python3 pack_as_text.py index.pck game.json
"""
import base64
import json
import sys

ROW = 3_000_000  # must divide by 3, so that every row stands on its own

data = open(sys.argv[1], "rb").read()
rows = [base64.b64encode(data[i:i + ROW]).decode() for i in range(0, len(data), ROW)]
with open(sys.argv[2], "w") as f:
    f.write("[" + ",\n".join(json.dumps(r) for r in rows) + "]\n")
back = b"".join(base64.b64decode(r) for r in json.load(open(sys.argv[2])))
if back != data:
    sys.exit("game.json does not hold the same data as the .pck file")
