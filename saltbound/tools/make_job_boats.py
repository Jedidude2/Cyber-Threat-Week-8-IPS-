"""Build the boats you meet on a job: the supply barge, the fishing boat with the dead motor, a skiff, the raiders' launch, and
what people in trouble float about on.

Usage:  python make_job_boats.py <models folder> [supply] [workboat] [skiff] [launch] [upturned] [bits]

One file for each paint on each boat. game/workshop/build/job_boats.gd puts them together. The water is at height 0, the bow
points to -z, and everything is in metres. The small helpers are the ones that made the traders' boats.
"""
import math
import os
import sys
import numpy as np
from make_boats import (Boat, INKY, NET_GREEN, FLOAT, ball, beam, blob, boards_between, cord, face, lashing, lathe,
                        pole, quad, ring_of, tone, tyre, wall, board_v, paint_v)
from meshkit import Mesh, rot, unit

HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.path.join(HERE, "..", "game", "assets", "models")


def read_obj(name):
    """One of our own models as a Mesh, to build into something bigger."""
    m, v, c, t = Mesh(), [], [], []
    faces, uvs = [], []
    for line in open(os.path.join(MODELS, name + ".obj")):
        p = line.split()
        if not p:
            continue
        if p[0] == "v":
            n = [float(x) for x in p[1:]]
            v.append(n[:3])
            c.append(tuple(n[3:6]) if len(n) >= 6 else (1, 1, 1))
        elif p[0] == "vt":
            t.append((float(p[1]), float(p[2])))
        elif p[0] == "f":
            k = [q.split("/") for q in p[1:]]
            faces.append(tuple(int(q[0]) - 1 for q in k))
            uvs.append(tuple(t[int(q[1]) - 1] for q in k))
    m.add(v, faces, uvs, c)
    return m


def plate(b, paint, a, c, d, e, uv=1.0, color=(1, 1, 1)):
    """A flat piece of steel. Its picture is laid on by where it is, so that plates beside each other match."""
    pts = [np.asarray(p, float) for p in (a, c, d, e)]
    n = np.abs(np.cross(pts[1] - pts[0], pts[2] - pts[0]))
    i, j = {0: (2, 1), 1: (0, 2), 2: (0, 1)}[int(np.argmax(n))]
    quad(b[paint], *pts, tuple((p[i] * uv, p[j] * uv) for p in pts), color)


def fold(b, **into):
    """Every paint on a boat is drawn by itself, so small things in rope or cloth go in with something bigger. rope=("scuffed", colour)
    puts the rope in with the scuffed paint, in that colour."""
    for name, (to, color) in into.items():
        if name not in b.parts:
            continue
        old = b.parts.pop(name)
        old.c = [tuple(x * y for x, y in zip(c, color)) for c in old.c]
        b[to].merge(old)
    return b


ROPE, CLOTH, BARE = (0.74, 0.60, 0.40), (0.86, 0.84, 0.80), (0.52, 0.44, 0.36)

# ---------------------------------------------------------------- the supply barge

DECK = 1.35
W = 3.70      # half its width
STERN, BOW = 11.0, -11.4
HOLD = (-2.20, 2.20, -3.20, 4.60)     # x from and to, z from and to
FLOOR = 0.05  # of the hold
RIM = DECK + 0.85


def supply():
    b = Boat("supply")
    rng = b.rng
    brown, wet, red = (1.30, 1.12, 1.0), (0.60, 0.66, 0.56), (0.98, 0.94, 0.90)
    zs = [11.0, 8.8, 6.6, 4.4, 2.2, 0.0, -2.2, -4.4, -6.6, -8.8, -10.4]
    # its two sides: weed below, rust at the water, red paint above
    for s in (1, -1):
        def put(m, a, c, d, e, uv, col):
            quad(m, *((a, c, d, e) if s > 0 else (e, d, c, a)), uv if s > 0 else tuple(reversed(uv)), col)
        for z, q in zip(zs, zs[1:]):
            end = q < -10
            q1, q2 = (-10.75, -11.4) if end else (q, q)
            put(b["steel"], (s * W, 0.0, z), (s * W, 0.0, q), (s * W, 0.50, q1), (s * W, 0.50, z), ((-z / 3, 0), (-q / 3, 0), (-q / 3, 0.17), (-z / 3, 0.17)), tone(rng, brown, 0.12))
            put(b["red"], (s * W, 0.50, z), (s * W, 0.50, q1), (s * W, DECK, q2), (s * W, DECK, z), ((-z / 2.2, 0.05), (-q / 2.2, 0.05), (-q2 / 2.2, 0.42), (-z / 2.2, 0.42)), tone(rng, red, 0.10))
            if not end:   # a rib of steel at every joint
                b["iron"].box((0.05, DECK - 0.05, 0.09), (s * (W + 0.02), (DECK + 0.05) / 2, q), uv=1.0, color=(0.70, 0.52, 0.44))
        put(b["steel"], (s * W, -0.90, 9.6), (s * W, -0.90, -9.0), (s * W, 0.0, -10.4), (s * W, 0.0, 11.0), ((0, 0), (6, 0), (6.4, 0.3), (-0.2, 0.3)), wet)
        pole(b, [(s * (W + 0.03), DECK - 0.03, 11.0), (s * (W + 0.03), DECK - 0.03, -11.38)], 0.075, 6, "iron", (0.70, 0.55, 0.48))
        pole(b, [(s * (W + 0.03), 0.50, 11.0), (s * (W + 0.03), 0.50, -10.7)], 0.05, 5, "iron", (0.62, 0.46, 0.40))
        for z in (9.4, 5.6, 1.4, -2.9, -6.7, -9.6):   # tyres to lie against
            if s > 0 and z == 1.4:
                continue   # that one is gone. Only its rope is left
            tyre(b, (s * (W + 0.13), 0.55, z), "x", 0.42, rng.uniform(-4, 4), 11)
            cord(b, (s * (W + 0.12), 0.95, z), (s * (W - 0.05), DECK + 0.05, z), r=0.02)
        cord(b, (s * (W + 0.05), 0.35, 1.5), (s * (W - 0.05), DECK + 0.05, 1.4), r=0.02)
        for z in (10.2, 4.9, -5.2, -10.2):   # posts to make a rope fast to
            for dz in (-0.16, 0.16):
                pole(b, [(s * (W - 0.32), DECK, z + dz), (s * (W - 0.32), DECK + 0.34, z + dz)], 0.085, 8, "iron", (0.62, 0.50, 0.44))
            b["iron"].box((0.10, 0.06, 0.62), (s * (W - 0.32), DECK + 0.20, z), uv=1.4, color=(0.6, 0.5, 0.45))
        # a handrail that has seen a lot, with a piece out of it
        posts = [z for z in np.arange(-10.8, 11.0, 1.8) if not (s > 0 and 0.4 < z < 3.0)]
        for z in posts:
            lean = rng.uniform(-0.05, 0.05) if s < 0 or z < 3 else rng.uniform(0.0, 0.14)
            pole(b, [(s * (W - 0.09), DECK, z), (s * (W - 0.09 + lean), DECK + 0.92, z + rng.uniform(-0.03, 0.03))], 0.022, 5, "iron", (0.85, 0.72, 0.60))
        for z, q in zip(posts, posts[1:]):
            if q - z < 2.0:
                cord(b, (s * (W - 0.09), DECK + 0.90, z), (s * (W - 0.09), DECK + 0.90, q), rng.uniform(0.02, 0.12), 0.011, 4, "iron", (0.9, 0.8, 0.7))
                cord(b, (s * (W - 0.09), DECK + 0.48, z), (s * (W - 0.09), DECK + 0.48, q), rng.uniform(0.01, 0.08), 0.011, 4, "iron", (0.9, 0.8, 0.7))
    # both ends slope up out of the water
    for prof, flip in (([(11.0, DECK), (11.0, 0.5), (11.0, 0.0), (9.6, -0.90)], False), ([(-11.4, DECK), (-10.75, 0.5), (-10.4, 0.0), (-9.0, -0.90)], True)):
        for (z0, y0), (z1, y1), paint, c in zip(prof, prof[1:], ("red", "steel", "steel"), (red, brown, wet)):
            p = [(-W, y1, z1), (W, y1, z1), (W, y0, z0), (-W, y0, z0)]
            uv = ((0, y1 * 0.45), (3.2, y1 * 0.45), (3.2, y0 * 0.45), (0, y0 * 0.45))
            quad(b[paint], *(reversed(p) if flip else p), tuple(reversed(uv)) if flip else uv, c)
        z = prof[0][0]
        pole(b, [(-W, DECK - 0.03, z), (W, DECK - 0.03, z)], 0.075, 6, "iron", (0.70, 0.55, 0.48))
    quad(b["steel"], (-W, -0.90, -9.0), (W, -0.90, -9.0), (W, -0.90, 9.6), (-W, -0.90, 9.6), ((0, 0), (3, 0), (3, 6), (0, 6)), wet)
    # the deck, in plates that have all sunk a little, with the hold cut out of it
    xs = [-W, -HOLD[1], -0.74, 0.74, HOLD[1], W]
    cuts = [BOW, -9.6, -7.8, -6.0, -4.6, HOLD[2], -1.6, 0.0, 1.6, 3.1, HOLD[3], 6.2, 7.8, 9.4, STERN]
    for z, q in zip(cuts, cuts[1:]):
        for x, p in zip(xs, xs[1:]):
            if x >= HOLD[0] and p <= HOLD[1] and z >= HOLD[2] and q <= HOLD[3]:
                continue
            y = [DECK + rng.uniform(-0.012, 0.010) for _ in range(4)]
            quad(b["iron"], (x, y[0], q), (p, y[1], q), (p, y[2], z), (x, y[3], z), ((x * 0.38, q * 0.38), (p * 0.38, q * 0.38), (p * 0.38, z * 0.38), (x * 0.38, z * 0.38)), tone(rng, (0.62, 0.56, 0.53), 0.18))
    # the hold: a high rim, dark walls with ribs, and a floor of boards
    x0, x1, z0, z1 = HOLD
    t = 0.10
    dark = (0.80, 0.66, 0.58)
    for a, c, out in (((x0, z0), (x0, z1), (-1, 0)), ((x1, z1), (x1, z0), (1, 0)), ((x1, z0), (x0, z0), (0, -1)), ((x0, z1), (x1, z1), (0, 1))):
        a, c, o = np.array([a[0], 0, a[1]]), np.array([c[0], 0, c[1]]), np.array([out[0], 0, out[1]], float)

        def up(p, y, d=0.0):
            return p + o * d + np.array([0, y, 0])
        steps = 4 if abs((c - a)[2]) > 5 else 2
        for i in range(steps):
            p, q = a + (c - a) * i / steps, a + (c - a) * (i + 1) / steps
            plate(b, "steel", up(q, FLOOR), up(p, FLOOR), up(p, RIM), up(q, RIM), 0.35, tone(rng, dark, 0.15))                       # inside
            plate(b, "red", up(p, DECK, t), up(q, DECK, t), up(q, RIM, t), up(p, RIM, t), 0.45, tone(rng, (0.9, 0.86, 0.82), 0.1))   # outside
            b["iron"].box((0.10 if out[0] else 0.08, RIM - FLOOR - 0.06, 0.08 if out[0] else 0.10), p - o * 0.05 + np.array([0, (RIM + FLOOR) / 2, 0]), uv=1.0, color=(0.52, 0.40, 0.35))
        beam(b, up(a, RIM, t / 2) - unit(c - a) * t, up(c, RIM, t / 2) + unit(c - a) * t, 0.20, 0.07, paint="iron", color=(0.62, 0.52, 0.46))
    boards_between(b, [(x0 + 0.02, FLOOR, z1), (x0 + 0.02, FLOOR, z0)], [(x1 - 0.02, FLOOR, z1), (x1 - 0.02, FLOOR, z0)], 9, color=(0.62, 0.58, 0.54))
    # its covers. Three lie where they should, the last one has been thrown back and leans on them
    for i, (z, q, y, turn) in enumerate(((-3.28, -1.32, RIM + 0.05, 0.4), (-1.28, 0.70, RIM + 0.05, -0.6), (0.74, 2.62, RIM + 0.07, 1.2))):
        c = np.array([0.03 * (i - 1), y + 0.05, (z + q) / 2])
        m = rot("y", turn)
        b["teal"].box((4.78, 0.10, q - z), c, m, 0.42, tone(rng, (0.80, 0.78, 0.74), 0.12))
        for x in (-1.6, 0.0, 1.6):
            b["iron"].box((0.08, 0.05, q - z - 0.1), c + m @ np.array([x, 0.07, 0]), m, 1.0, (0.66, 0.54, 0.46))
    m = rot("z", 3) @ rot("x", 24)
    c = np.array([-0.35, RIM + 0.58, 1.95])
    b["teal"].box((4.70, 0.09, 1.86), c, m, 0.42, (0.74, 0.72, 0.68))
    for x in (-1.6, 0.0, 1.6):
        b["iron"].box((0.08, 0.05, 1.8), c + m @ np.array([x, 0.065, 0]), m, 1.0, (0.66, 0.54, 0.46))
    # a ladder down into it
    for x in (-0.24, 0.24):
        pole(b, [(x, FLOOR, z1 - 0.10), (x, RIM + 0.02, z1 - 0.10)], 0.022, 5, "iron", (0.9, 0.75, 0.55))
    for y in np.arange(FLOOR + 0.28, RIM, 0.28):
        pole(b, [(-0.24, y, z1 - 0.10), (0.24, y, z1 - 0.10)], 0.016, 5, "iron", (0.9, 0.75, 0.55))
    # what is left of the cargo: crates, sacks and drums
    for x, y, z, sx, sy, sz, a, c in ((-1.45, 0, -2.40, 1.15, 0.95, 1.10, 4, (0.9, 0.86, 0.78)), (-1.42, 0.95, -2.44, 0.95, 0.62, 0.90, -9, (0.82, 0.76, 0.66)), (-0.20, 0, -2.48, 0.95, 0.70, 0.95, -3, (0.86, 0.80, 0.70)),
                                      (1.55, 0, 3.72, 0.98, 0.92, 1.10, 2, (0.88, 0.82, 0.72)), (-1.55, 0, 0.60, 0.95, 0.72, 1.30, 7, (0.78, 0.72, 0.64))):
        wooden_box(b, (x, FLOOR + y, z), (sx, sy, sz), a, c)
    for x, z in ((1.62, -0.6), (1.30, -1.25), (1.72, 0.25)):
        lathe(b["red"], [(0.29, 0), (0.29, 0.30), (0.305, 0.31), (0.29, 0.32), (0.29, 0.60), (0.305, 0.61), (0.29, 0.62), (0.29, 0.90), (0.27, 0.90), (0.01, 0.88)], 12, (x, FLOOR, z), rot("y", rng.uniform(0, 90)), tone(rng, (0.9, 0.85, 0.8), 0.1), 0.5, caps=False)
    for x, z, a in ((-1.55, 2.3, 10), (-1.0, 2.5, 60), (-1.4, 1.95, 100), (-1.25, 2.3, 30)):
        blob(b["fabric"], (x, FLOOR + (0.16 if a != 30 else 0.40), z), (0.36, 0.17, 0.24), (0.76, 0.66, 0.48), rng, 8, 5, 0.07, rot("y", a))
    # containers on the deck. One has broken loose and hangs out over the side
    box = read_obj("container")
    for paint, at, m, tint in (("teal", (-2.42, DECK, 7.95), rot("y", 90), (0.95, 0.95, 0.95)), ("yellow", (-1.05, DECK + 0.02, -5.18), rot("y", 7), (0.95, 0.90, 0.86))):
        part = Mesh().merge(box)
        part.c = [tuple(q ** (1 / 2.2) * f for q, f in zip(x, tint)) for x in part.c]
        b[paint].merge(part, m, at)
    for z in (5.6, 10.1):   # what used to hold it
        cord(b, (-1.16, DECK + 2.45, z), (-0.55, DECK + 0.03, z + 0.4), -0.02, 0.018, 3, "iron", (0.8, 0.7, 0.6))
    cord(b, (1.9, DECK + 0.4, -4.1), (2.9, DECK + 0.03, -3.2), 0.05, 0.02, 4)
    wheelhouse(b)
    ramp(b)
    # rubbish on the deck
    blob(b["fabric"], (2.75, DECK + 0.10, 5.9), (0.55, 0.12, 0.75), (0.24, 0.36, 0.40), rng, 9, 4, 0.12)
    wooden_box(b, (2.75, DECK, 8.3), (0.72, 0.52, 0.95), -12, (0.86, 0.80, 0.70))
    wooden_box(b, (2.95, DECK, 7.0), (0.62, 0.44, 0.62), 21, (0.74, 0.68, 0.60))
    for i in range(5):
        b["rope"].tube(ring_of((2.75, DECK + 0.03 + i * 0.035, -5.9), (0, 1, 0), 0.36 - i * 0.02, 12), 0.024, 4, 5.0, loop=True)
    return fold(b, rope=("scuffed", ROPE), fabric=("scuffed", CLOTH))


def wooden_box(b, at, size, turned=0.0, color=(1, 1, 1)):
    """A packing case: boards all round between corner posts, and a lid."""
    m, at = rot("y", turned), np.asarray(at, float)
    w, h, l = size
    b["wood"].box((w - 0.05, h - 0.05, l - 0.05), at + (0, h / 2, 0), m, 0.385, tone(b.rng, tuple(c * 0.82 for c in color), 0.05))
    for x in (-1, 1):
        for z in (-1, 1):
            p = at + m @ np.array([x * (w / 2 - 0.035), 0, z * (l / 2 - 0.035)])
            beam(b, p, p + (0, h, 0), 0.09, 0.09, m @ np.array([0, 0, 1.0]), "wood", color)
        for y in (0.045, h - 0.045):
            p = at + m @ np.array([x * (w / 2 - 0.015), y, -l / 2 + 0.05])
            q = at + m @ np.array([x * (w / 2 - 0.015), y, l / 2 - 0.05])
            beam(b, p, q, 0.05, 0.09, (0, 1, 0), "wood", color)
    for z in (-1, 1):
        for y in (0.045, h - 0.045):
            p = at + m @ np.array([-w / 2 + 0.05, y, z * (l / 2 - 0.015)])
            q = at + m @ np.array([w / 2 - 0.05, y, z * (l / 2 - 0.015)])
            beam(b, p, q, 0.05, 0.09, (0, 1, 0), "wood", color)


def wheelhouse(b):
    """Forward, on the right side of the deck. Nobody has steered from it for a while."""
    x0, x1, z0, z1, y0, y1 = -1.30, 1.70, -10.55, -7.75, DECK, DECK + 2.42
    cream, band = (0.90, 0.87, 0.78), (0.62, 0.30, 0.20)
    s = b["scuffed"]

    def panel(p, q, lo, hi, c, out):
        """One piece of wall, seen from both sides. out: which way is outside."""
        p, q, o = np.array([p[0], 0, p[1]], float), np.array([q[0], 0, q[1]], float), np.array(out, float) * 0.05
        w = np.linalg.norm(q - p) * 0.7

        def up(a, y):
            return a + np.array([0, y, 0])
        quad(s, up(p, lo) + o, up(q, lo) + o, up(q, hi) + o, up(p, hi) + o, ((0, lo * 0.7), (w, lo * 0.7), (w, hi * 0.7), (0, hi * 0.7)), c)
        quad(s, up(q, lo) - o, up(p, lo) - o, up(p, hi) - o, up(q, hi) - o, ((0, lo * 0.7), (w, lo * 0.7), (w, hi * 0.7), (0, hi * 0.7)), tuple(x * 0.72 for x in c))

    sill, top = y0 + 1.05, y0 + 1.95
    for p, q, out, holes in (((x1, z1), (x1, z0), (1, 0, 0), 2), ((x0, z0), (x0, z1), (-1, 0, 0), 2), ((x1, z0), (x0, z0), (0, 0, -1), 3)):
        panel(p, q, y0, y0 + 0.42, band, out)
        panel(p, q, y0 + 0.42, sill, cream, out)
        panel(p, q, top, y1, cream, out)
        a, c = np.array(p, float), np.array(q, float)
        d = (c - a) / np.linalg.norm(c - a)
        for i in range(holes + 1):   # the wall between the windows
            m = a + (c - a) * i / holes
            panel(m - d * (0 if i == 0 else (0.16 if i == holes else 0.08)), m + d * (0 if i == holes else (0.16 if i == 0 else 0.08)), sill, top, cream, out)
        for i in range(holes):   # frames, and a bit of glass left in some of them
            lo, hi = a + (c - a) * (i + 0.09) / holes, a + (c - a) * (i + 0.91) / holes
            for y in (sill, top):
                beam(b, (lo[0], y, lo[1]), (hi[0], y, hi[1]), 0.13, 0.05, (0, 1, 0), "iron", (0.72, 0.62, 0.55))
            if (i + holes) % 2:
                g = [lo + (hi - lo) * u for u in (0.0, 0.55, 0.2)]
                s.add([(g[0][0], sill, g[0][1]), (g[1][0], sill, g[1][1]), (g[2][0], sill + 0.45, g[2][1]), (g[0][0], sill + 0.75, g[0][1])], [(0, 1, 2, 3), (3, 2, 1, 0)], [((0, 0), (1, 0), (1, 1), (0, 1))] * 2, (0.55, 0.72, 0.72))
    # the back wall with the doorway, and the door that swings
    d0, d1 = -0.20, 0.70
    for p, q in (((x0, z1), (d0, z1)), ((d1, z1), (x1, z1))):
        panel(p, q, y0, y0 + 0.42, band, (0, 0, 1))
        panel(p, q, y0 + 0.42, y1, cream, (0, 0, 1))
    panel((d0, z1), (d1, z1), y0 + 2.02, y1, cream, (0, 0, 1))
    for x in (d0, d1):
        beam(b, (x, y0, z1), (x, y0 + 2.04, z1), 0.14, 0.06, (1, 0, 0), "iron", (0.7, 0.6, 0.52))
    m = rot("y", 118)
    s.box((0.86, 1.92, 0.045), np.array([d1, y0 + 1.0, z1 + 0.05]) + m @ np.array([-0.43, 0, 0]), m, 0.8, (0.62, 0.30, 0.20))
    # floor, roof and what is on it
    boards_between(b, [(x0, y0 + 0.012, z1), (x0, y0 + 0.012, z0)], [(x1, y0 + 0.012, z1), (x1, y0 + 0.012, z0)], 9, color=(0.70, 0.64, 0.58))
    s.box((x1 - x0 + 0.42, 0.10, z1 - z0 + 0.46), ((x0 + x1) / 2, y1 + 0.05, (z0 + z1) / 2), rot("z", -0.6), 0.6, (0.46, 0.27, 0.20))
    pole(b, [(1.2, y1, -8.2), (1.2, y1 + 2.4, -8.2), (1.22, y1 + 3.0, -8.2)], [0.05, 0.04, 0.02], 6, "iron", (0.8, 0.7, 0.6))
    beam(b, (0.7, y1 + 1.9, -8.2), (1.7, y1 + 1.9, -8.2), 0.05, 0.05, (0, 1, 0), "iron", (0.8, 0.7, 0.6))
    cord(b, (1.2, y1 + 2.4, -8.2), (3.5, DECK + 0.9, -10.6), 0.1, 0.012, 5, "iron")
    cord(b, (1.2, y1 + 2.4, -8.2), (0.9, RIM + 0.4, -3.1), 0.35, 0.012, 7, "iron")
    lathe(b["iron"], [(0.05, 0), (0.05, 0.06), (0.20, 0.22), (0.21, 0.24)], 9, (0.2, y1 + 0.32, -8.3), rot("x", 90), (0.75, 0.6, 0.5), 1.4)
    # inside: a bench with a wheel, a dead radio and a fan heater
    b["wood"].box((2.5, 0.10, 0.55), (0.2, y0 + 0.92, z0 + 0.36), uv=0.385, color=(0.62, 0.54, 0.48))
    s.box((2.4, 0.88, 0.42), (0.2, y0 + 0.44, z0 + 0.33), uv=0.7, color=(0.42, 0.46, 0.44))
    b["wood"].tube(ring_of((0.2, y0 + 1.12, z0 + 0.74), (0, 0.25, 1), 0.36, 14), 0.022, 6, 1 / 2.6, (0.2, 0.3), (0.72, 0.52, 0.42), loop=True)
    for a in range(6):
        d = rot("x", 14) @ rot("z", a * 60) @ np.array([0, 0.47, 0])
        pole(b, [(0.2, y0 + 1.12, z0 + 0.74), np.array([0.2, y0 + 1.12, z0 + 0.74]) + d], 0.013, 4, "wood", (0.72, 0.52, 0.42))
    pole(b, [(0.2, y0 + 1.12, z0 + 0.60), (0.2, y0 + 1.12, z0 + 0.80)], 0.05, 7, "iron")
    b["iron"].box((0.44, 0.26, 0.28), (-0.62, y0 + 1.10, z0 + 0.34), rot("y", 12), 1.2, (0.5, 0.5, 0.5))
    b["iron"].box((0.34, 0.20, 0.24), (1.05, y0 + 1.07, z0 + 0.36), rot("y", -8), 1.2, (0.6, 0.5, 0.42))
    for x, z, r in ((-0.72, 0.50, 0.03), (-0.55, 0.50, 0.022)):
        lathe(s, [(r, 0), (r, 0.025)], 7, (x, y0 + 1.12, z0 + z), rot("x", 90), (0.8, 0.3, 0.2))


def ramp(b):
    """The loading ramp at the stern hangs down into the water, so you can walk up it out of the sea."""
    y0, y1, z0, z1 = DECK + 0.01, -0.62, STERN + 0.02, STERN + 2.75
    for i in range(6):
        x, p = -0.4 + i * 0.52, -0.4 + (i + 1) * 0.52
        for k in range(2):
            f, g = k / 2, (k + 1) / 2
            a, c = (y0 + (y1 - y0) * f, z0 + (z1 - z0) * f), (y0 + (y1 - y0) * g, z0 + (z1 - z0) * g)
            top = [(x, c[0], c[1]), (p, c[0], c[1]), (p, a[0], a[1]), (x, a[0], a[1])]
            uv = ((x * 0.4, g), (p * 0.4, g), (p * 0.4, f), (x * 0.4, f))
            quad(b["iron"], *top, uv, tone(b.rng, (0.70, 0.62, 0.56), 0.14))
            quad(b["iron"], *(np.array(q) - (0, 0.10, 0) for q in reversed(top)), tuple(reversed(uv)), (0.4, 0.34, 0.3))
    for k in range(9):   # bars to walk on
        f = (k + 0.5) / 9
        p = np.array([0, y0 + (y1 - y0) * f + 0.02, z0 + (z1 - z0) * f])
        beam(b, p + (-0.38, 0, 0), p + (2.70, 0, 0), 0.05, 0.05, (0, 1, 0), "iron", (0.8, 0.66, 0.55))
    for x in (-0.42, 2.74):
        beam(b, (x, y0, z0), (x, y1, z1), 0.10, 0.20, (0, 1, 0), "red", (0.9, 0.85, 0.8))
        cord(b, (x, y1 + 0.35, z1 - 0.4), (x, DECK + 1.25, STERN - 0.3), 0.06, 0.02, 5, "iron", (0.8, 0.66, 0.55))
        pole(b, [(x, DECK, STERN - 0.3), (x, DECK + 1.3, STERN - 0.3)], 0.06, 7, "iron", (0.7, 0.58, 0.5))


# ---------------------------------------------------------------- open boats

class Shell:
    """The shape of an open boat. t runs from 0 at the stern to 1 at the bow."""

    def __init__(self, long, wide, rail, sheer, deep, count=11, full=0.36, stern=0.82, rake=0.40, vee=0.6):
        self.long, self.half, self.low_rail, self.sheer, self.deep, self.full, self.stern, self.rake, self.vee = long, wide / 2, rail, sheer, deep, full, stern, rake, vee
        self.t = [1 - (1 - i / (count - 1)) ** 1.25 for i in range(count)]

    def wide(self, t):
        if t < self.full:
            return self.half * (self.stern + (1 - self.stern) * math.sin(t / self.full * math.pi / 2))
        return self.half * (0.035 + 0.965 * (1 - ((t - self.full) / (1 - self.full)) ** 2.3))

    def rail(self, t):
        return self.low_rail + self.sheer * max(0.0, (t - 0.32) / 0.68) ** 1.8 + 0.05 * max(0.0, 0.2 - t) / 0.2

    def keel(self, t):
        return -self.deep * float(np.interp(t, [0, 0.15, 0.55, 0.85, 1.0], [0.75, 0.95, 1.0, 0.72, -0.10]))

    def at(self, t, y, side=1, inside=0.0):
        lo, hi = self.keel(t), self.rail(t)
        v = min(max((y - lo) / (hi - lo), 0.0), 1.0)
        round_ = min(v / 0.50, 1.0) ** 0.50 * (0.90 + 0.10 * v)
        sharp = v ** 0.80
        k = min(max((t - self.vee) / (1 - self.vee), 0.0), 1.0) ** 1.4
        x = self.wide(t) * (round_ * (1 - k) + sharp * k) - inside
        z = self.long / 2 - t * self.long - self.rake * max(0.0, (t - 0.62) / 0.38) ** 1.6 * v + (0.10 * v if t == 0 else 0.0)
        return np.array([side * max(x, 0.0), y, z])

    def level(self, t, k, n):
        """How high the top of plank k is, out of n, from the keel up."""
        lo, hi = self.keel(t), self.rail(t)
        return lo + (hi - lo) * (k / n) ** 1.25


def planks(b, h, n, above, below=(0.44, 0.20, 0.16), cream_top=True, thick=0.045, floor=0.1, paint="paint", inside=(0.80, 0.80, 0.78)):
    """The skin of a boat, outside and inside, plank by plank. above: colour over the paint."""
    rng, ts = b.rng, h.t
    starts = [rng.random() * 4 for _ in range(n)]
    shade = [rng.uniform(0.84, 1.08) for _ in range(n)]
    for side in (1, -1):
        def put(m, pts, uv, col):
            quad(m, *(pts if side > 0 else pts[::-1]), uv if side > 0 else uv[::-1], col)
        for i in range(len(ts) - 1):
            t, u = ts[i], ts[i + 1]
            for k in range(n):
                y = [h.level(t, k, n), h.level(u, k, n), h.level(u, k + 1, n), h.level(t, k + 1, n)]
                pts = [h.at(t, y[0], side), h.at(u, y[1], side), h.at(u, y[2], side), h.at(t, y[3], side)]
                u0, u1 = starts[k] + t * h.long / 1.6, starts[k] + u * h.long / 1.6
                if max(y) < 0.10:
                    put(b["scuffed"], pts, ((u0, k * 0.3), (u1, k * 0.3), (u1, k * 0.3 + 0.28), (u0, k * 0.3 + 0.28)), tone(rng, below, 0.10))
                else:
                    v0, v1 = paint_v(k, cream_top and k == n - 1)
                    wet = (0.62, 0.68, 0.58) if min(y) < 0.10 else (1, 1, 1)
                    put(b[paint], pts, ((u0, v1), (u1, v1), (u1, v0), (u0, v0)), tuple(shade[k] * w * a for w, a in zip(wet, above)))
                if max(y) > floor - 0.02:   # and the same from inside
                    lo = floor - 0.06
                    pts = [h.at(t, max(y[0], lo), side, thick), h.at(u, max(y[1], lo), side, thick), h.at(u, max(y[2], lo), side, thick), h.at(t, max(y[3], lo), side, thick)]
                    v0, v1 = board_v(k * 3 + 1)
                    put(b["wood"], pts[::-1], ((u0, v0), (u1, v0), (u1, v1), (u0, v1))[::-1], tone(rng, inside, 0.10))
    # the flat stern
    for k in range(n):
        y0, y1 = h.level(0, k, n), h.level(0, k + 1, n)
        v0, v1 = paint_v(k, cream_top and k == n - 1)
        a = [h.at(0, y0, -1), h.at(0, y0, 1), h.at(0, y1, 1), h.at(0, y1, -1)]
        if y1 < 0.10:
            quad(b["scuffed"], *a, color=tone(rng, below, 0.08))
        else:
            quad(b[paint], *a, ((0, v1), (1.3, v1), (1.3, v0), (0, v0)), tuple(shade[k] * c for c in above))
        if y1 > floor:
            y0 = max(y0, floor - 0.06)
            a = [h.at(0, y, s, thick) - np.array([0, 0, thick]) for y, s in ((y0, 1), (y0, -1), (y1, -1), (y1, 1))]
            v0, v1 = board_v(k * 3)
            quad(b["wood"], *a, ((0, v0), (0.6, v0), (0.6, v1), (0, v1)), tone(rng, inside, 0.08))


def rails(b, h, color, wide=0.10, high=0.05, paint="wood"):
    for side in (1, -1):
        for t, u in zip(h.t, h.t[1:]):
            a, c = h.at(t, h.rail(t), side, 0.022), h.at(u, h.rail(u), side, 0.022)
            beam(b, a + (0, high / 2, 0), c + (0, high / 2, 0), wide, high, color=color, plank=3, paint=paint)
    beam(b, h.at(0, h.rail(0), -1) + (0, high / 2, -0.03), h.at(0, h.rail(0), 1) + (0, high / 2, -0.03), wide, high, color=color, plank=3, paint=paint)
    stem = [h.at(1.0, y) * (0, 1, 1) + (0, 0, -0.02) for y in np.linspace(h.keel(1.0), h.rail(1.0) + 0.06, 5)]
    b["wood"].tube(stem, 0.055, 6, 1 / 2.6, board_v(4), tuple(c * 0.8 for c in color))


def floor_boards(b, h, y, z0, z1, count, color=(1, 1, 1), inside=0.05):
    ts = [t for t in np.linspace(0, 1, 15) if z1 <= h.long / 2 - t * h.long <= z0]
    boards_between(b, [h.at(t, y, -1, inside) for t in ts], [h.at(t, y, 1, inside) for t in ts], count, color=color)


def water_in(name, h, low, high, z0, z1, inside=0.05):
    """The water that has come in, flat, as wide as the boat is half way up."""
    b = Boat(name)
    y = (low + high) / 2
    ts = [t for t in np.linspace(0, 1, 13) if z1 <= h.long / 2 - t * h.long <= z0]
    for t, u in zip(ts, ts[1:]):
        a = [h.at(t, y, -1, inside), h.at(t, y, 1, inside), h.at(u, y, 1, inside), h.at(u, y, -1, inside)]
        quad(b["water"], *(p * (1, 0, 1) for p in a), tuple((p[0] * 0.6, p[2] * 0.6) for p in a))
    return b


def lid(name, h, y):
    """A lid over an open boat that only the sea can feel, so that the waves don't show inside it."""
    b = Boat(name)
    ts = np.linspace(0, 1, 13)
    for t, u in zip(ts, ts[1:]):
        quad(b["lid"], h.at(t, h.rail(t) - y, -1, 0.02), h.at(t, h.rail(t) - y, 1, 0.02), h.at(u, h.rail(u) - y, 1, 0.02), h.at(u, h.rail(u) - y, -1, 0.02))
    return b


WORK = Shell(6.6, 2.45, 0.78, 0.55, 0.45)


def workboat():
    """A fishing boat that has been out too long: paint coming off in sheets, a cabin with a broken window, nets, and a dead motor."""
    b, h = Boat("workboat"), WORK
    rng = b.rng
    planks(b, h, 8, (1.0, 1.0, 1.0), floor=0.16)
    rails(b, h, (0.80, 0.52, 0.40), 0.13, 0.055)
    floor_boards(b, h, 0.16, 3.15, -0.6, 11, (0.80, 0.74, 0.68))
    for t in (0.06, 0.16, 0.27, 0.38, 0.49):   # ribs
        for side in (1, -1):
            b["wood"].tube([h.at(t, y, side, 0.06) for y in np.linspace(0.14, h.rail(t) - 0.02, 4)], 0.028, 4, 1 / 2.6, board_v(2), (0.66, 0.60, 0.54))
    # the deck over the bow
    ts = [t for t in np.linspace(0, 1, 17) if t >= 0.56]
    boards_between(b, [h.at(t, h.rail(t) - 0.10, -1, 0.03) for t in ts], [h.at(t, h.rail(t) - 0.10, 1, 0.03) for t in ts], 9, color=(0.90, 0.84, 0.78))
    # a cabin you have to stoop in
    x, z0, z1, y0, y1 = 0.80, -1.98, -0.52, 0.16, 1.86
    tall = y1 - y0
    faded = (0.95, 0.93, 0.88)
    wall(b, (-x, y0, z1), (-0.32, y0, z1), tall, 9, True, faded)
    wall(b, (0.32, y0, z1), (x, y0, z1), tall, 9, True, faded)
    wall(b, (-0.32, y1 - 0.24, z1), (0.32, y1 - 0.24, z1), 0.24, 1, True, faded)
    wall(b, (x, y0, z1), (x, y0, z0), tall, 9, True, faded)
    wall(b, (-x, y0, z0), (-x, y0, z1), tall, 9, True, faded)
    wall(b, (x, y0, z0), (-x, y0, z0), tall, 9, True, faded)
    b["scuffed"].box((2 * x - 0.02, tall - 0.02, 0.02), (0, (y0 + y1) / 2, z1 - 0.62), uv=0.7, color=(0.12, 0.13, 0.14))   # dark inside
    rust = (0.50, 0.24, 0.17)
    for sx in (-1, 1):
        for z in (z0, z1):
            beam(b, (sx * x, y0, z), (sx * x, y1, z), 0.08, 0.08, (0, 0, 1), "scuffed", rust)
        beam(b, (sx * 0.34, y0, z1 + 0.02), (sx * 0.34, y1 - 0.24, z1 + 0.02), 0.07, 0.07, (0, 0, 1), "scuffed", rust)
    for c, r, w in (((0.38, 1.46, z0 - 0.01), (-1, 0, 0), 0.46), ((-0.38, 1.46, z0 - 0.01), (-1, 0, 0), 0.46), ((x + 0.01, 1.46, -1.25), (0, 0, -1), 0.62), ((-x - 0.01, 1.46, -1.25), (0, 0, 1), 0.62)):
        c, r = np.array(c), np.array(r, float)
        out = np.cross(r, (0, 1, 0))
        face(b["scuffed"], c + out * 0.004, r, (0, 1, 0), w, 0.38, color=(0.10, 0.13, 0.15))
        for s in (-1, 1):
            beam(b, c + r * s * (w / 2 + 0.02) - (0, 0.21, 0), c + r * s * (w / 2 + 0.02) + (0, 0.21, 0), 0.045, 0.045, out, "scuffed", rust)
            beam(b, c + (0, s * 0.21, 0) - r * w / 2, c + (0, s * 0.21, 0) + r * w / 2, 0.045, 0.045, out, "scuffed", rust)
    c = np.array([0.38, 1.46, z0 - 0.03])   # boards nailed over one of them
    for a, dy in ((12, 0.08), (-9, -0.09)):
        d = rot("z", a) @ np.array([0.34, 0, 0])
        beam(b, c - d + (0, dy, 0), c + d + (0, dy, 0), 0.02, 0.11, (0, 1, 0), "wood", (0.9, 0.85, 0.8))
    b["scuffed"].box((2 * x + 0.34, 0.07, z1 - z0 + 0.42), (0, y1 + 0.03, (z0 + z1) / 2 + 0.03), rot("z", 1.5), 0.7, (0.58, 0.27, 0.18))
    # on the roof: a bent chimney, a tyre and an aerial held up with string
    pole(b, [(-0.45, y1, -1.6), (-0.45, y1 + 0.38, -1.6), (-0.34, y1 + 0.58, -1.58)], 0.05, 7, "iron", (0.6, 0.5, 0.45))
    tyre(b, (0.30, y1 + 0.13, -1.35), "y", 0.30, 0, 11)
    pole(b, [(0.62, y1, -0.75), (0.66, y1 + 1.35, -0.72), (0.80, y1 + 1.9, -0.66)], [0.016, 0.012, 0.008], 4, "iron")
    cord(b, (0.66, y1 + 1.3, -0.72), (-0.7, y1 + 0.08, -0.6), 0.05, 0.007, 3)
    # the post on the bow that every rope goes to
    p = np.array([0, h.rail(0.84) - 0.12, -2.32])
    beam(b, p, p + (0, 0.52, 0), 0.13, 0.13, (0, 0, 1), "wood", (0.78, 0.68, 0.58))
    pole(b, [p + (-0.17, 0.38, 0), p + (0.17, 0.38, 0)], 0.022, 6, "iron", (0.8, 0.7, 0.6))
    lashing(b, p + (0, 0.16, 0), (0, 1, 0), 0.092, 4, 0.016)
    # a heap of nets at the back, with floats, some of it over the side
    for x_, z, sx, sy, sz in ((-0.45, 2.35, 0.55, 0.30, 0.62), (0.05, 2.62, 0.62, 0.24, 0.42), (-0.62, 1.75, 0.34, 0.20, 0.45)):
        blob(b["fabric"], (x_, 0.16 + sy * 0.6, z), (sx, sy, sz), NET_GREEN, rng, 10, 5, 0.18)
    drape = [[np.array([-1.02 - 0.05 * j - (0.10 if j else 0), (0.84, 0.86, 0.52, 0.12)[j] + rng.uniform(-0.03, 0.03), 1.45 + 0.24 * i + rng.uniform(-0.04, 0.04)]) for i in range(6)] for j in range(4)]
    for j in range(3):
        for i in range(5):
            a = (drape[j][i], drape[j][i + 1], drape[j + 1][i + 1], drape[j + 1][i])
            uv = ((i * 0.3, j * 0.3), (i * 0.3 + 0.3, j * 0.3), (i * 0.3 + 0.3, j * 0.3 + 0.3), (i * 0.3, j * 0.3 + 0.3))
            c = tone(rng, NET_GREEN, 0.3)
            quad(b["fabric"], *a, uv, c)
            quad(b["fabric"], *a[::-1], uv[::-1], c)
    for i in range(8):
        a = i * 1.1
        ball(b["scuffed"], (-0.35 + 0.62 * math.cos(a), 0.44 + 0.09 * math.sin(a * 2.3), 2.28 + 0.5 * math.sin(a)), 0.062, FLOAT, 6, 4)
    for i in range(3):
        ball(b["scuffed"], (-1.20 - 0.03 * i, 0.40 - 0.16 * i, 1.6 + 0.42 * i), 0.062, FLOAT, 6, 4)
    # fish boxes with nothing in them
    for at, a, c in (((0.72, 0.16, 0.35), 4, (0.24, 0.42, 0.62)), ((0.70, 0.44, 0.33), -5, (0.80, 0.30, 0.18))):
        m = rot("y", a)
        for dx, dz, sx, sz in ((-0.25, 0, 0.03, 0.72), (0.25, 0, 0.03, 0.72), (0, -0.345, 0.5, 0.03), (0, 0.345, 0.5, 0.03)):
            b["scuffed"].box((sx, 0.26, sz), np.array(at) + m @ np.array([dx, 0.14, dz]), m, 1.0, c)
        b["scuffed"].box((0.5, 0.03, 0.7), np.array(at) + (0, 0.02, 0), m, 1.0, tuple(q * 0.7 for q in c))
    # the motor: tipped up on the stern with its cover off and its insides hanging out
    z = 3.36
    b["wood"].box((0.52, 0.42, 0.07), (0.42, 0.66, z + 0.02), uv=0.385, color=(0.62, 0.52, 0.45))
    m = rot("x", -38)
    at = np.array([0.42, 0.98, z + 0.16])

    def put(*q):
        return at + m @ np.array(q, float)
    b["iron"].box((0.10, 0.34, 0.14), put(0, -0.12, 0), m, 1.4, (0.75, 0.66, 0.60))
    b["iron"].box((0.30, 0.20, 0.36), put(0, 0.10, 0), m, 1.4, (0.50, 0.44, 0.42))
    for i in range(4):
        b["iron"].box((0.34, 0.018, 0.20), put(0, 0.03 + 0.045 * i, 0.05), m, 1.4, (0.85, 0.74, 0.66))
    lathe(b["iron"], [(0.10, 0), (0.12, 0.02), (0.12, 0.05), (0.05, 0.07)], 10, put(0, 0.20, -0.04), m, (0.8, 0.7, 0.62), 1.4)
    b["iron"].tube([put(0, -0.28, 0), put(0, -0.80, 0.02), put(0, -1.02, 0.05)], [0.055, 0.045, 0.06], 7, 1.4, color=(0.62, 0.60, 0.58))
    b["scuffed"].box((0.02, 0.10, 0.36), put(0, -0.86, 0.06), m, 1.0, (0.36, 0.40, 0.42))
    for a in range(3):
        d = m @ rot("z", a * 120) @ np.array([0, 0.13, 0])
        b["iron"].tube([put(0, -1.02, 0.17), put(0, -1.02, 0.19) + d], [0.022, 0.05], 4, 1.4, color=(1.0, 0.8, 0.5))
    pole(b, [put(0, 0.05, -0.20), put(0.02, 0.10, -0.75)], 0.02, 6, "iron", (0.4, 0.4, 0.4))
    for i, c in enumerate(((0.8, 0.2, 0.12), (0.15, 0.2, 0.5), (0.85, 0.7, 0.2))):   # wires
        cord(b, put(0.06 * (i - 1), 0.16, 0.1), put(0.22 + 0.07 * i, -0.20 - 0.1 * i, -0.1), 0.12, 0.007, 5, "scuffed", c)
    m = rot("y", 32) @ rot("z", 78)
    b["scuffed"].box((0.34, 0.24, 0.46), (0.02, 0.33, 1.62), m, 1.0, (0.62, 0.64, 0.62))   # its cover, on the floor
    b["scuffed"].box((0.345, 0.05, 0.465), (0.02, 0.33, 1.62), m, 1.0, (0.70, 0.24, 0.16))
    # a tyre each side, and a broken oar
    for s in (1, -1):
        tyre(b, (s * 1.32, 0.40, 0.35), "x", 0.29, 0, 11)
        cord(b, (s * 1.30, 0.68, 0.35), (s * 1.20, 0.86, 0.35), r=0.014)
    pole(b, [(0.98, 0.52, 2.7), (1.02, 0.84, 1.0)], 0.026, 6, "wood", (0.9, 0.82, 0.72))
    # a rag of a flag on a stick at the stern
    pole(b, [(-0.78, 0.7, 3.2), (-0.86, 2.3, 3.36)], [0.022, 0.014], 5, "wood", (0.8, 0.72, 0.64))
    rag(b, ((-0.85, 2.26, 3.36), (-0.36, 2.16, 3.44), (-0.44, 1.98, 3.48), (-0.30, 1.86, 3.50), (-0.84, 1.88, 3.34)), (0.72, 0.22, 0.14))
    pump = hand_pump()   # its pipe stands in the boat for good. Only the bar moves
    b["iron"].merge(pump["iron"], rot("y", 180), (-0.78, 0.16, 0.55))
    return fold(b, rope=("scuffed", ROPE), fabric=("scuffed", CLOTH))


def rag(b, points, color):
    f = [np.array(q, float) for q in points]
    for order in (list(range(len(f))), list(reversed(range(len(f))))):
        b["fabric"].add([f[i] for i in order], [tuple(range(len(f)))], [tuple((f[i][0] + f[i][2], f[i][1]) for i in order)], color)


SKIFF = Shell(4.1, 1.55, 0.46, 0.30, 0.26, 10, rake=0.28)


def skiff():
    """A small wooden rowing boat, looked after."""
    b, h = Boat("skiff"), SKIFF
    planks(b, h, 6, (0.92, 1.05, 0.88), (0.86, 0.80, 0.66), floor=0.08, inside=(0.95, 0.88, 0.78))
    rails(b, h, (0.95, 0.80, 0.62), 0.09, 0.04)
    floor_boards(b, h, 0.08, 1.95, -1.55, 7, (0.92, 0.85, 0.76))
    for z, y in ((0.95, 0.34), (-0.15, 0.34), (-1.05, 0.38)):   # what you sit on
        x = h.at(0.5 - z / h.long, y, 1, 0.05)[0]
        beam(b, (-x, y, z), (x, y, z), 0.26, 0.035, (0, 1, 0), "wood", (0.95, 0.86, 0.72))
    for s in (1, -1):   # oars, laid along the sides, and what holds them
        p = h.at(0.42, h.rail(0.42), s)
        pole(b, [p + (0, 0.02, -0.05), p + (0, 0.13, -0.05)], 0.014, 5, "iron")
        a, c = np.array([s * 0.50, 0.44, 1.55]), np.array([s * 0.46, 0.50, -0.75])
        pole(b, [a, c], 0.022, 6, "wood", (1.0, 0.9, 0.75))
        beam(b, c, c + (c - a) * 0.22, 0.13, 0.016, (0, 1, 0.05), "wood", (1.0, 0.9, 0.75))
    for y, r in ((0.11, 0.15), (0.135, 0.13)):
        b["rope"].tube(ring_of((0.18, y, 1.35), (0, 1, 0), r, 11), 0.016, 4, 6.0, loop=True)
    return fold(b, rope=("scuffed", ROPE), iron=("scuffed", BARE))


def upturned():
    """The same skiff the wrong way up. Somebody is sitting on it."""
    b, h = Boat("upturned"), SKIFF
    planks(b, h, 6, (0.95, 0.90, 0.95), (0.62, 0.34, 0.24), floor=0.08, inside=(0.55, 0.50, 0.45))
    rails(b, h, (0.72, 0.60, 0.50), 0.09, 0.04)
    beam(b, (0, h.keel(0.5) - 0.03, 1.9), (0, h.keel(0.5) - 0.02, -1.3), 0.06, 0.07, (0, 1, 0), "wood", (0.62, 0.52, 0.44))   # the keel, for holding on to
    m = rot("z", 180)
    for mesh in b.parts.values():
        mesh.v = [m @ p + np.array([0, 0.18, 0]) for p in mesh.v]
    return b


FAST = Shell(5.4, 1.95, 0.62, 0.42, 0.30, 11, full=0.30, stern=0.92, rake=0.62)


def launch():
    """The raiders' boat: fast, black, and put together out of other people's."""
    b, h = Boat("launch"), FAST
    rng = b.rng
    planks(b, h, 6, (0.30, 0.31, 0.34), (0.36, 0.14, 0.11), cream_top=False, floor=0.12, inside=(0.50, 0.46, 0.42))
    rails(b, h, (0.42, 0.34, 0.30), 0.11, 0.05)
    floor_boards(b, h, 0.12, 2.6, -1.9, 9, (0.55, 0.50, 0.46))
    for z in (1.15, -0.20):
        x = h.at(0.5 - z / h.long, 0.42, 1, 0.05)[0]
        beam(b, (-x, 0.42, z), (x, 0.42, z), 0.30, 0.045, (0, 1, 0), "wood", (0.62, 0.54, 0.46))
    for s in (1, -1):   # sheets of tin bolted on along the bow, with teeth painted on them
        ts = (0.62, 0.74, 0.86, 0.97)
        for t, u in zip(ts, ts[1:]):
            lo, hi = 0.22, 0.98
            p = [h.at(t, h.rail(t) * lo, s) + (s * 0.025, 0, 0), h.at(u, h.rail(u) * lo, s) + (s * 0.025, 0, 0), h.at(u, h.rail(u) * hi, s) + (s * 0.03, 0, 0), h.at(t, h.rail(t) * hi, s) + (s * 0.03, 0, 0)]
            uv = ((t * 4, 0), (u * 4, 0), (u * 4, 0.6), (t * 4, 0.6))
            quad(b["iron"], *(p if s > 0 else p[::-1]), uv if s > 0 else uv[::-1], tone(rng, (0.80, 0.70, 0.62), 0.14))
            q = [a + (s * 0.012, 0, 0) for a in p]
            for i in range(2):
                f, g = i / 2, (i + 1) / 2
                a, c = q[0] + (q[1] - q[0]) * f, q[0] + (q[1] - q[0]) * g
                a2, c2 = q[3] + (q[2] - q[3]) * f, q[3] + (q[2] - q[3]) * g
                top0, top1, low = a + (a2 - a) * 0.70, c + (c2 - c) * 0.70, (a + c) / 2 + ((a2 + c2) - (a + c)) / 2 * 0.24
                b["scuffed"].add((top0, low, top1) if s > 0 else (top1, low, top0), [(0, 1, 2)], [((0, 0), (0.5, 1), (1, 0))], (0.92, 0.88, 0.78))
        for z in (1.9, 0.7):
            t = 0.5 - z / h.long
            tyre(b, h.at(t, 0.34, s) + (s * 0.08, 0, 0), "x", 0.27, 0, 11)
            cord(b, h.at(t, 0.60, s) + (s * 0.06, 0, 0), h.at(t, h.rail(t), s), r=0.013)
    # a big motor with pipes that never had anything to keep them quiet
    z = 2.86
    b["wood"].box((0.5, 0.34, 0.08), (0, 0.62, z - 0.12), uv=0.385, color=(0.5, 0.44, 0.4))
    b["scuffed"].box((0.36, 0.42, 0.52), (0, 0.98, z + 0.10), rot("x", -4), 1.0, (0.20, 0.20, 0.22))
    b["scuffed"].box((0.365, 0.07, 0.53), (0, 0.98, z + 0.10), rot("x", -4), 1.0, (0.78, 0.20, 0.12))
    b["iron"].box((0.16, 0.72, 0.22), (0, 0.46, z + 0.10), uv=1.4, color=(0.55, 0.50, 0.48))
    b["iron"].tube([(0, 0.12, z + 0.10), (0, -0.42, z + 0.12)], [0.07, 0.06], 7, 1.4, color=(0.6, 0.58, 0.56))
    b["iron"].box((0.02, 0.06, 0.42), (0, -0.18, z + 0.16), uv=1.4, color=(0.5, 0.5, 0.5))
    for x in (-0.23, 0.23):
        b["iron"].tube([(x, 1.02, z + 0.05), (x * 1.15, 1.12, z + 0.30), (x * 1.2, 1.42, z + 0.42)], 0.035, 6, 1.4, color=(1.0, 0.8, 0.6))
    pole(b, [(0, 0.92, z - 0.12), (0.05, 0.98, z - 0.85)], 0.022, 6, "iron", (0.4, 0.4, 0.4))
    # fuel cans, a net, a boat hook along the side, a black flag with a hole in it
    for x, zz, a in ((0.42, 2.25, 6), (0.16, 2.30, -4)):
        b["scuffed"].box((0.20, 0.36, 0.30), (x, 0.31, zz), rot("y", a), 1.0, (0.66, 0.20, 0.13))
        pole(b, [(x - 0.07, 0.52, zz), (x + 0.07, 0.52, zz)], 0.016, 5, "iron", (0.5, 0.5, 0.5))
    blob(b["fabric"], (0.0, 0.26, -1.45), (0.46, 0.17, 0.40), (0.30, 0.28, 0.25), rng, 9, 5, 0.14)
    pole(b, [(-0.72, 0.66, 1.7), (-0.70, 0.76, -1.1)], 0.018, 5, "wood", (0.85, 0.76, 0.66))
    b["iron"].tube([(-0.70, 0.76, -1.1), (-0.70, 0.77, -1.28), (-0.62, 0.80, -1.30), (-0.60, 0.80, -1.22)], 0.013, 5, 1.4)
    pole(b, [(0.62, 0.5, 2.45), (0.68, 2.15, 2.62)], [0.024, 0.016], 5, "wood", (0.6, 0.52, 0.46))
    rag(b, ((0.68, 2.12, 2.62), (0.72, 2.04, 3.22), (0.70, 1.82, 3.06), (0.73, 1.66, 3.26), (0.66, 1.68, 2.60)), (0.16, 0.16, 0.18))
    return fold(b, rope=("scuffed", ROPE), fabric=("scuffed", CLOTH))


# ---------------------------------------------------------------- small things

def hand_pump():
    """A pump that stands in a boat: a pipe with a spout. Its handle goes up and down by itself, see boat_pump.gd."""
    b = Boat("boat_pump")
    lathe(b["iron"], [(0.10, 0.0), (0.10, 0.03), (0.055, 0.04), (0.055, 0.62), (0.075, 0.63), (0.075, 0.70), (0.03, 0.71)], 10, color=(0.95, 0.72, 0.50), uv=1.4)
    b["iron"].tube([(0, 0.52, 0), (0.16, 0.56, 0), (0.24, 0.52, 0), (0.27, 0.44, 0)], [0.035, 0.034, 0.034, 0.038], 7, 1.4, color=(0.95, 0.72, 0.50))
    return b


def hand_pump_bar():
    b = Boat("boat_pump_bar")
    b["scuffed"].tube([(0, -0.30, 0), (0, 0.10, 0)], 0.013, 6, 1.4, color=(0.50, 0.48, 0.46))
    b["scuffed"].tube([(-0.17, 0.10, 0), (0.17, 0.10, 0)], 0.020, 7, 1.4, color=(0.58, 0.38, 0.22))
    return b


def cleat():
    """The end of a line made fast: a few turns round a peg on the edge of the raft."""
    b = Boat("line_fast")
    b["wood"].box((0.30, 0.045, 0.07), (0, 0.075, 0), uv=0.385, color=(0.8, 0.7, 0.6))
    b["wood"].box((0.10, 0.06, 0.08), (0, 0.03, 0), uv=0.385, color=(0.7, 0.62, 0.54))
    for i in range(4):
        b["rope"].tube(ring_of((0.028 * (i - 1.5), 0.066 + 0.012 * (i % 2), 0), (1, 0.35 * (-1) ** i, 0), 0.055, 9), 0.014, 5, 6.0, loop=True)
    return fold(b, wood=("rope", (0.8, 0.62, 0.48)))


def line_end():
    """The end you carry across: a loop and a few turns in your arms."""
    b = Boat("line_end")
    for i in range(4):
        b["rope"].tube([p * (1.0, 1.0, 1.25) for p in ring_of((0, 0.02 * i - 0.03, 0.01 * i), (0.10 * (i - 1.5), 1, 0.06 * i), 0.17 - 0.012 * i, 12)], 0.017, 5, 6.0, loop=True)
    b["rope"].tube([(0.12, 0.02, 0.16), (0.10, 0.03, 0.30), (0.0, 0.03, 0.36), (-0.08, 0.02, 0.28), (0.02, 0.02, 0.18)], 0.017, 5, 6.0)
    return b


def raft_of_drums():
    """What holds a door on top of two drums."""
    b = Boat("drum_raft")
    for z in (-0.62, 0.62):
        for x in (-0.24, 0.24):
            pts = [(x, min(0.20 + 0.32 * math.sin(a), 0.37), z + 0.32 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 9, endpoint=False)]
            b["rope"].tube(pts, 0.014, 4, 6.0, loop=True)
    for x in (-0.36, 0.36):
        beam(b, (x, 0.36, -0.98), (x, 0.36, 0.98), 0.09, 0.06, (0, 1, 0), "wood", (0.8, 0.7, 0.6))
    return b


def seat_box():
    """An old fish box, the right height to sit on."""
    b = Boat("seat_box")
    wooden_box(b, (0, 0, 0), (0.56, 0.40, 0.40), 0, (0.92, 0.84, 0.72))
    return b


def sketch_board():
    """A drawing on a board: an island, a boat, and a gull that is too big."""
    b = Boat("sketch_board")
    s = b["scuffed"]
    s.box((0.46, 0.014, 0.34), (0, 0, 0), uv=1.0, color=(0.46, 0.33, 0.22))
    s.box((0.40, 0.006, 0.28), (0, 0.010, 0), uv=1.0, color=(0.94, 0.91, 0.82))
    ink = (0.16, 0.18, 0.24)
    for (x, z), (u, w) in (((-0.17, 0.04), (0.17, 0.05)), ((-0.12, 0.04), (-0.05, -0.04)), ((-0.05, -0.04), (0.03, 0.04)), ((0.08, 0.04), (0.15, 0.04)), ((0.11, 0.04), (0.11, -0.05)), ((0.11, -0.05), (0.15, 0.02)),
                           ((-0.02, -0.09), (0.02, -0.07)), ((0.02, -0.07), (0.06, -0.10)), ((-0.15, 0.09), (0.02, 0.09)), ((0.03, 0.10), (0.16, 0.10))):
        beam(b, (x, 0.0145, z), (u, 0.0145, w), 0.007, 0.003, (0, 1, 0), "scuffed", ink)
    return b


def lost_board():
    """A surfboard the wrong way up. Only its fin shows above the water, and from a small boat that is enough."""
    b = Boat("lost_board")
    s = b["scuffed"]
    n = 12
    top, low = [], []
    for i in range(n + 1):
        t = i / n
        w = 0.27 * (math.sin(math.pi * min(t * 0.93 + 0.05, 1.0)) ** 0.55)
        top.append((np.array([-w, -0.10, 0.95 - 1.9 * t]), np.array([w, -0.10, 0.95 - 1.9 * t])))
        low.append((np.array([-w * 0.8, -0.16, 0.95 - 1.9 * t]), np.array([w * 0.8, -0.16, 0.95 - 1.9 * t])))
    for i in range(n):
        c = (0.86, 0.80, 0.66) if i not in (3, 4) else (0.78, 0.30, 0.20)
        quad(s, top[i][0], top[i][1], top[i + 1][1], top[i + 1][0], color=c)
        quad(s, low[i][1], low[i][0], low[i + 1][0], low[i + 1][1], color=c)
        for k in (0, 1):
            a = (low[i][k], low[i + 1][k], top[i + 1][k], top[i][k])
            quad(s, *(a if k == 0 else a[::-1]), color=(0.70, 0.64, 0.52))
    dark = (0.30, 0.33, 0.36)
    fin = [(0.62, -0.10), (0.24, -0.10), (0.44, 0.14), (0.60, 0.26), (0.66, 0.27), (0.60, 0.10)]   # z and y
    for x, order in ((0.012, range(6)), (-0.012, reversed(range(6)))):
        k = list(order)
        s.add([(x, fin[i][1], fin[i][0]) for i in k], [tuple(range(6))], [tuple((fin[i][0], fin[i][1]) for i in k)], dark)
    for i in range(6):
        a, c = fin[i], fin[(i + 1) % 6]
        quad(s, (0.012, a[1], a[0]), (0.012, c[1], c[0]), (-0.012, c[1], c[0]), (-0.012, a[1], a[0]), color=dark)
        quad(s, (-0.012, a[1], a[0]), (-0.012, c[1], c[0]), (0.012, c[1], c[0]), (0.012, a[1], a[0]), color=dark)
    return b


def flare_stick():
    b = Boat("flare_stick")
    b["scuffed"].tube([(0, 0, 0.10), (0, 0, -0.10)], 0.018, 8, 1.0, color=(0.80, 0.18, 0.10))
    b["scuffed"].tube([(0, 0, -0.10), (0, 0, -0.13)], 0.012, 6, 1.0, color=(0.9, 0.85, 0.7))
    return b


ALL = {
    "supply": [supply], "workboat": [workboat, lambda: water_in("workboat_in", WORK, 0.05, 0.62, 3.2, -0.55), lambda: lid("workboat_lid", WORK, 0.06)],
    "skiff": [skiff, lambda: lid("skiff_lid", SKIFF, 0.05)], "launch": [launch, lambda: lid("launch_lid", FAST, 0.05)], "upturned": [upturned],
    "bits": [hand_pump, hand_pump_bar, cleat, line_end, raft_of_drums, seat_box, sketch_board, lost_board, flare_stick],
}

if __name__ == "__main__":
    folder, *names = sys.argv[1:]
    for name in names or ALL:
        for make in ALL[name]:
            make().save(folder)
