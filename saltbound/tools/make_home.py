"""Build the meshes for houses: walls, doors, floors, stairs, and the things that make a home.

Usage:  python make_home.py <models folder> [name ...]

One file for each material a piece is made of. game/workshop/build/house.gd puts them together.
A wall stands on the edge of a floor piece. It runs along x, is 1.5 m wide, and its outside is -z. Posts at both ends are
put there by the game, one for every corner of the house, so walls only fill the space between them.
Roofs are not made here. The game shapes them itself, see game/scripts/roof_shape.gd.
"""
import math
import os
import random
import sys
import numpy as np
from meshkit import Mesh, rot, unit
from make_meshes import TILE, plank
from make_things import WOOD, STRIP, lash, lathe, pole, ring

STAND = np.array([[0, 0, 1], [1, 0, 0], [0, 1, 0]], float)   # a board that stands: long way up, wide way across, thin way out
LIE = rot("x", 90)                                           # a board on its edge along x: wide way up
HIGH = 2.45      # a wall
ACROSS = 0.70    # half of what a wall fills between its two posts
DOOR = (0.47, 2.06)
HOLE = (0.38, 0.95, 1.72)   # a window: half its width, its bottom and its top


def board(m, long, wide, thick, matrix, at, rng, tilt=0.0, axis="x", chipped=0.010, twist=0.0022, tint=None):
    part = Mesh()
    plank(part, long, wide, thick, (0, 0, 0), 0, rng, chipped, twist)
    if tint is not None:
        part.c = [tuple(a * b for a, b in zip(c, tint)) for c in part.c]
    m.merge(part, rot(axis, tilt) @ matrix, at)


def stud(m, x, low, high, rng, wide=0.075, z=0.022, thick=0.062):
    board(m, high - low, wide, thick, STAND, (x, (low + high) / 2, z), rng, rng.uniform(-0.4, 0.4), "z")


def rail(m, y, from_x, to_x, rng, wide=0.08, z=0.022, thick=0.062):
    board(m, to_x - from_x, wide, thick, LIE, ((from_x + to_x) / 2, y, z), rng, rng.uniform(-0.3, 0.3), "z")


def siding(m, rng, low, high, holes=(), rows=0.235):
    """Boards laid one over the next on the outside. holes: (from x, to x, from y, to y) to leave open."""
    y = low
    while y < high - 0.03:
        wide = min(rng.uniform(rows - 0.03, rows + 0.03), high - y)
        if high - (y + wide) < 0.07:
            wide = high - y
        spans = [(-ACROSS, ACROSS)]
        for a, b, c, d in holes:
            if y + wide > c + 0.03 and y < d - 0.03:
                spans = [s for f, t in spans for s in ((f, min(t, a)), (max(f, b), t)) if s[1] - s[0] > 0.03]
        if len(spans) == 1 and rng.random() < 0.34:   # two short boards that meet on a stud
            cut = rng.choice((-0.02, 0.0, 0.02))
            spans = [(-ACROSS, cut - 0.003), (cut + 0.003, ACROSS)]
        for f, t in spans:
            board(m, t - f + rng.uniform(-0.004, 0.012), wide + 0.022, 0.024, LIE, ((f + t) / 2, y + wide / 2 - 0.006, -0.030 + rng.uniform(-0.003, 0.003)),
                  rng, 3.2 + rng.uniform(-0.6, 0.6), "x", 0.012, 0.003)
        y += wide


def frame(m, rng, high=HIGH, middle=True):
    rail(m, high - 0.040, -ACROSS, ACROSS, rng)
    rail(m, 0.036, -ACROSS, ACROSS, rng)
    if middle:
        stud(m, rng.uniform(-0.03, 0.03), 0.07, high - 0.08, rng)


def wall(seed):
    rng = random.Random(100 + seed)
    m = Mesh()
    frame(m, rng)
    siding(m, rng, -0.045, HIGH - 0.01)
    if seed == 1:   # a brace across the inside
        board(m, 1.62, 0.085, 0.030, LIE, (-0.02, 1.02, 0.062), rng, 52, "z")
    if seed == 2:   # a patch over a hole
        board(m, 0.62, 0.21, 0.022, LIE, (0.24, 1.16, -0.056), rng, 7, "z")
        board(m, 0.50, 0.17, 0.022, LIE, (-0.34, 1.86, -0.054), rng, -4, "z")
    return m, 28


def half_wall():
    rng = random.Random(121)
    m = Mesh()
    rail(m, 0.036, -ACROSS, ACROSS, rng)
    stud(m, 0.0, 0.07, 0.98, rng)
    siding(m, rng, -0.045, 1.00)
    board(m, 1.46, 0.17, 0.040, np.eye(3), (0, 1.03, 0.0), rng)
    return m, 28


def around(m, rng, half, low, high, sill=True, thick=0.10):
    """A frame round a hole: two sides, the top, and a sill."""
    for s in (-1, 1):
        board(m, high - low + 0.02, 0.055, thick, STAND, (s * (half + 0.018), (low + high) / 2, -0.004), rng)
    board(m, half * 2 + 0.15, 0.060, thick + 0.012, LIE, (0, high + 0.022, -0.006), rng)
    if sill:
        board(m, half * 2 + 0.20, 0.17, 0.035, np.eye(3), (0, low - 0.012, -0.030), rng)


def window(seed):
    """An opening with a shutter: one that is propped up from below, or two that fold back against the wall."""
    rng = random.Random(140 + seed)
    m = Mesh()
    half, low, high = HOLE
    frame(m, rng, middle=False)
    for s in (-1, 1):
        stud(m, s * (half + 0.055), 0.07, HIGH - 0.08, rng)
    siding(m, rng, -0.045, HIGH - 0.01, [(-half - 0.02, half + 0.02, low, high)])
    around(m, rng, half, low, high)
    if seed == 0:
        tilt = 52
        turn = rot("x", tilt)
        hinge = np.array([0, high + 0.035, -0.075])
        for i in range(3):   # hangs from the top edge and is pushed out
            x = (i - 1) * 0.262
            part = Mesh()
            plank(part, 0.74, 0.255, 0.022, (0, 0, 0), 0, rng, 0.012, 0.002)
            m.merge(part, turn @ STAND, hinge + turn @ np.array([x, -0.37, 0]))
        for y in (-0.13, -0.58):
            part = Mesh()
            plank(part, 0.74, 0.07, 0.022, (0, 0, 0), 0, rng, 0.006, 0.001)
            m.merge(part, turn @ LIE, hinge + turn @ np.array([0, y, 0.024]))
        tip = hinge + turn @ np.array([0.30, -0.66, 0.02])
        pole(m, [(0.33, low + 0.01, -0.06), tuple(tip)], 0.011, 5)
    else:
        for s in (-1, 1):
            out = rot("y", s * 7)
            for i in range(2):
                x = s * (half + 0.03 + 0.088 + i * 0.176)
                part = Mesh()
                plank(part, 0.77, 0.170, 0.020, (0, 0, 0), 0, rng, 0.010, 0.002)
                m.merge(part, out @ STAND, (x, (low + high) / 2, -0.083 - abs(x) * 0.02))
            for y in (low + 0.13, high - 0.13):
                board(m, 0.34, 0.06, 0.018, LIE, (s * (half + 0.20), y, -0.108), rng, 0)
    return m, 28


def doorway():
    rng = random.Random(150)
    m = Mesh()
    half, top = DOOR
    rail(m, HIGH - 0.040, -ACROSS, ACROSS, rng)
    siding(m, rng, -0.045, HIGH - 0.01, [(-half - 0.03, half + 0.03, -1.0, top + 0.01)])
    for s in (-1, 1):
        stud(m, s * (half + 0.05), 0.0, HIGH - 0.08, rng, 0.10)
        stud(m, s * 0.665, 0.0, HIGH - 0.08, rng, 0.06)
        board(m, top + 0.05, 0.075, 0.115, STAND, (s * (half + 0.028), top / 2 - 0.01, -0.004), rng)
    board(m, half * 2 + 0.24, 0.10, 0.125, LIE, (0, top + 0.045, -0.006), rng)
    board(m, half * 2 + 0.02, 0.13, 0.030, np.eye(3), (0, 0.004, 0.0), rng)
    return m, 28


def door():
    """The door itself. Its hinges are at x = 0 and it is shut along +x."""
    rng = random.Random(160)
    m = Mesh()
    wide = 0.90 / 5
    for i in range(5):
        board(m, 2.00 + rng.uniform(-0.02, 0.02), wide - 0.006, 0.030, STAND, (wide * (i + 0.5), 1.025, rng.uniform(-0.003, 0.003)), rng)
    for y in (0.36, 1.70):
        board(m, 0.84, 0.115, 0.026, LIE, (0.45, y, 0.028), rng)
    board(m, 1.50, 0.105, 0.024, LIE, (0.45, 1.03, 0.027), rng, 60.5, "z")
    for z in (0.060, -0.040):   # a handle on each side
        board(m, 0.20, 0.035, 0.030, STAND, (0.80, 1.06, z), rng)
    return m, 28


def door_iron():
    m = Mesh()
    for y in (0.36, 1.70):   # strap hinges on the outside
        m.box((0.46, 0.045, 0.008), (0.235, y, -0.020), uv=1.4)
        m.tube([(0.0, y - 0.05, -0.012), (0.0, y + 0.05, -0.012)], 0.014, 7, 1.4)
        for x in (0.10, 0.24, 0.40):
            m.tube([(x, y, -0.022), (x, y, -0.030)], [0.011, 0.007], 6, 1.4)
    return m, 40


def fence():
    """Two rails and a row of slats that nobody measured."""
    rng = random.Random(170)
    m = Mesh()
    for y in (0.24, 0.80):
        board(m, 1.46, 0.085, 0.040, LIE, (0, y, 0.022), rng, rng.uniform(-0.6, 0.6), "z")
    for i in range(7):
        x = -0.60 + i * 0.20 + rng.uniform(-0.012, 0.012)
        high = 0.94 + rng.uniform(-0.05, 0.07)
        board(m, high - 0.05, rng.uniform(0.095, 0.130), 0.022, STAND, (x, 0.05 + (high - 0.05) / 2, -0.012), rng, rng.uniform(-1.6, 1.6), "z", 0.02)
    return m, 28


def joint(high, seed):
    """The post where walls meet."""
    rng = random.Random(180 + seed)
    m = Mesh()
    board(m, high + 0.045, 0.135, 0.135, STAND, (0, high / 2 - 0.022, 0), rng, 0, "x", 0.004, 0.003)
    return m, 28


def joint_low():
    m, a = joint(1.10, 3)
    rng = random.Random(9)
    board(m, 0.165, 0.165, 0.030, np.eye(3), (0, 1.112, 0), rng, 0, "x", 0.004, 0.002)
    return m, a


def pillar_wood():
    m = Mesh()
    rng = random.Random(190)
    pole(m, [(0.006 * math.sin(y * 2.2), y, 0.006 * math.cos(y * 1.7)) for y in np.linspace(-0.03, HIGH, 7)], list(np.linspace(0.088, 0.074, 7)), 9)
    board(m, 0.30, 0.30, 0.05, np.eye(3), (0, 0.022, 0), rng)
    for a in range(4):   # braces under the ceiling
        turn = rot("y", 90 * a)
        part = Mesh()
        plank(part, 0.50, 0.07, 0.05, (0, 0, 0), 0, rng, 0.008, 0.002)
        m.merge(part, turn @ rot("z", 45), turn @ np.array([0.20, HIGH - 0.21, 0]))
    board(m, 0.34, 0.15, 0.05, np.eye(3), (0, HIGH - 0.026, 0), rng)
    return m, 34


def pillar_rope():
    m = Mesh()
    lash(m, (0, 1.99, 0), (0, 1, 0), 0.078, 7, 0.011, 5)
    lash(m, (0, 0.13, 0), (0, 1, 0), 0.089, 5, 0.011, 5)
    return m, 100


# ---------------------------------------------------------------- sheet metal

WAVE = 1.5 / 18      # one ridge of the sheet
RUST, DARK, OLD_PAINT = np.array((1.02, 0.52, 0.30)), np.array((0.62, 0.34, 0.24)), np.array((0.72, 0.92, 0.98))


def sheet(m, rng, from_x, to_x, low, high, z, rust=0.5, paint=None, dents=2, holes=(), matrix=None, at=(0, 0, 0), rows=7):
    """Corrugated iron from one x to another, ridges upright. It is a skin with two sides, wavy, dented and rusty."""
    n = max(2, int(round((to_x - from_x) / WAVE * 4)))
    xs = np.linspace(from_x, to_x, n + 1)
    ys = np.linspace(low, high, rows + 1)
    bumps = [(rng.uniform(from_x, to_x), rng.uniform(low, high), rng.uniform(0.09, 0.20), rng.uniform(-0.020, 0.016)) for _ in range(dents)]
    spots = [(rng.uniform(from_x, to_x), rng.uniform(low, high), rng.uniform(0.15, 0.45), rng.uniform(0.4, 1.0) * rust) for _ in range(5)]
    base = np.array((1.0, 1.0, 1.0)) if paint is None else np.array(paint)
    shade = rng.uniform(0.88, 1.06)
    ragged = [rng.uniform(-0.012, 0.012) for _ in xs]
    pts, cols = [], []
    for j, y in enumerate(ys):
        for i, x in enumerate(xs):
            off = 0.0105 * math.sin(2 * math.pi * x / WAVE)
            for bx, by, br, bd in bumps:
                off += bd * math.exp(-((x - bx) ** 2 + (y - by) ** 2) / (br * br))
            edge = ragged[i] if j in (0, rows) else 0
            pts.append(np.array([x, y + edge, z + off]))
            r = rust * 0.55 * math.exp(-(y - low) / 0.22)   # it rusts from the bottom, and round old holes
            for sx, sy, sr, sd in spots:
                r += sd * math.exp(-((x - sx) ** 2 * 3 + (y - sy) ** 2) / (sr * sr))
            r = min(r, 1.0)
            c = base * (1 - r) + (RUST * (1 - 0.4 * r) + DARK * 0.4 * r) * r
            cols.append(tuple(np.clip(c * shade * (0.94 + 0.06 * math.cos(2 * math.pi * x / WAVE)), 0, 1.2)))
    faces, uvs = [], []
    for j in range(rows):
        for i in range(n):
            mid = ((xs[i] + xs[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2)
            if any(a < mid[0] < b and c < mid[1] < d for a, b, c, d in holes):
                continue
            q = [j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i]
            st = [(pts[k][0] / 1.5 + 0.03, -pts[k][1] / 1.5) for k in q]
            faces.append(tuple(q)); uvs.append(tuple(st))
    back = len(pts)
    both = pts + [p + np.array([0, 0, -0.003]) for p in pts]
    faces2 = [tuple(reversed([k + back for k in f])) for f in faces]
    uvs2 = [tuple(reversed(u)) for u in uvs]
    if matrix is not None:
        both = [matrix @ p + np.asarray(at, float) for p in both]
    m.add(both, faces + faces2, uvs + uvs2, cols + cols)


def wall_tin(seed):
    """What covers it. The frame is wood, see wall_tin_wood."""
    rng = random.Random(200 + seed)
    m = Mesh()
    paint = (None, tuple(OLD_PAINT), None)[seed]
    cut = rng.uniform(-0.14, 0.14)
    sheet(m, rng, -ACROSS, cut + 0.05, -0.045, HIGH - 0.015, -0.026, (0.55, 0.45, 0.9)[seed], paint, 3)
    sheet(m, rng, cut - 0.04, ACROSS, -0.03, HIGH - 0.02 - rng.uniform(0, 0.02), -0.040, (0.5, 0.95, 0.5)[seed], None if seed != 2 else (0.95, 0.78, 0.62), 3)
    if seed == 2:   # a patch
        sheet(m, rng, -0.42, 0.02, 0.92, 1.48, -0.060, 1.0, None, 1, rows=3)
    return m, 50


def wall_tin_wood():
    rng = random.Random(210)
    m = Mesh()
    frame(m, rng)
    rail(m, 1.20, -ACROSS, ACROSS, rng, 0.07, 0.026, 0.050)
    board(m, 1.46, 0.075, 0.026, LIE, (0, HIGH - 0.10, -0.062), rng, 0.5, "z")
    return m, 28


def half_wall_tin():
    rng = random.Random(214)
    m = Mesh()
    sheet(m, rng, -ACROSS, 0.09, -0.045, 1.00, -0.026, 0.6, None, 2, rows=4)
    sheet(m, rng, -0.02, ACROSS, -0.035, 0.99, -0.040, 0.95, None, 2, rows=4)
    return m, 50


def half_wall_tin_wood():
    rng = random.Random(215)
    m = Mesh()
    rail(m, 0.036, -ACROSS, ACROSS, rng)
    stud(m, 0.0, 0.07, 0.98, rng)
    rail(m, 0.93, -ACROSS, ACROSS, rng, 0.07)
    board(m, 1.46, 0.17, 0.040, np.eye(3), (0, 1.03, 0.0), rng)
    return m, 28


def window_tin():
    rng = random.Random(220)
    m = Mesh()
    half, low, high = HOLE
    rows = 10
    hole = [(-half - 0.01, half + 0.01, low - 0.02, high + 0.02)]
    m2 = Mesh()
    sheet(m2, rng, -ACROSS, ACROSS, -0.045, low + 0.01, -0.030, 0.7, None, 2, rows=4)
    sheet(m2, rng, -ACROSS, ACROSS, high - 0.01, HIGH - 0.015, -0.038, 0.45, None, 1, rows=3)
    sheet(m2, rng, -ACROSS, -half, low - 0.05, high + 0.05, -0.026, 0.5, None, 0, rows=3)
    sheet(m2, rng, half, ACROSS, low - 0.05, high + 0.05, -0.026, 0.9, None, 0, rows=3)
    m.merge(m2)
    return m, 50


def window_tin_wood():
    rng = random.Random(221)
    m = Mesh()
    half, low, high = HOLE
    frame(m, rng, middle=False)
    for s in (-1, 1):
        stud(m, s * (half + 0.055), 0.07, HIGH - 0.08, rng)
    around(m, rng, half, low, high)
    board(m, high - low, 0.030, 0.036, STAND, (0, (low + high) / 2, -0.004), rng)   # the bars of the window
    board(m, half * 2, 0.030, 0.034, LIE, (0, (low + high) / 2 + 0.04, -0.004), rng)
    return m, 28


def window_glass():
    m = Mesh()
    half, low, high = HOLE
    m.box((half * 2, high - low, 0.006), (0, (low + high) / 2, 0.004))
    return m, 20


def doorway_tin():
    rng = random.Random(230)
    m = Mesh()
    half, top = DOOR
    sheet(m, rng, -ACROSS, -half - 0.02, -0.045, HIGH - 0.015, -0.026, 0.6, None, 0)
    sheet(m, rng, half + 0.02, ACROSS, -0.045, HIGH - 0.015, -0.026, 0.9, None, 0)
    sheet(m, rng, -ACROSS + 0.05, ACROSS - 0.03, top + 0.06, HIGH - 0.02, -0.040, 0.5, tuple(OLD_PAINT), 1, rows=2)
    return m, 50


def doorway_tin_wood():
    rng = random.Random(231)
    m = Mesh()
    half, top = DOOR
    rail(m, HIGH - 0.040, -ACROSS, ACROSS, rng)
    for s in (-1, 1):
        stud(m, s * (half + 0.05), 0.0, HIGH - 0.08, rng, 0.10)
        board(m, top + 0.05, 0.075, 0.115, STAND, (s * (half + 0.028), top / 2 - 0.01, -0.004), rng)
    board(m, half * 2 + 0.24, 0.10, 0.125, LIE, (0, top + 0.045, -0.006), rng)
    board(m, half * 2 + 0.02, 0.13, 0.030, np.eye(3), (0, 0.004, 0.0), rng)
    return m, 28


def door_tin():
    rng = random.Random(232)
    m = Mesh()
    sheet(m, rng, 0.02, 0.88, 0.04, 2.00, -0.012, 0.7, tuple(OLD_PAINT), 3)
    return m, 50


def door_tin_wood():
    rng = random.Random(233)
    m = Mesh()
    for x in (0.045, 0.855):
        board(m, 2.00, 0.080, 0.034, STAND, (x, 1.025, 0.018), rng)
    for y in (0.08, 1.02, 1.97):
        board(m, 0.88, 0.085, 0.030, LIE, (0.45, y, 0.020), rng)
    board(m, 1.18, 0.070, 0.024, LIE, (0.45, 0.55, 0.022), rng, 46, "z")
    for z in (0.060, -0.050):
        board(m, 0.20, 0.035, 0.030, STAND, (0.80, 1.06, z), rng)
    return m, 28


# ---------------------------------------------------------------- floors and ways up

def foundation_frame():
    """Beams round the edge of a floor on land, under the boards. The posts go in at the corners."""
    rng = random.Random(240)
    m = Mesh()
    for s in (-1, 1):
        board(m, 1.50, 0.13, 0.055, LIE, (0, -0.115, s * 0.700), rng, 0, "x", 0.004)
        board(m, 1.44, 0.12, 0.050, rot("y", 90) @ LIE, (s * 0.702, -0.112, 0), rng, 0, "x", 0.004)
    return m, 28


def post(seed):
    """A post in the ground, or in the shallows. It is long, and as much of it shows as there is room for."""
    rng = random.Random(245 + seed)
    m = Mesh()
    ys = [0.0, -0.35, -0.8, -1.4, -2.2, -3.2, -4.3]
    lean = rng.uniform(0, 6.3)
    path = [(0.010 * math.sin(y * 2.1 + lean), y - 0.052, 0.010 * math.cos(y * 1.6 + lean)) for y in ys]
    pole(m, path, [0.082, 0.080, 0.084, 0.086, 0.090, 0.094, 0.098], 8)
    m.c = [tuple(np.array(c) * (1.0 - 0.32 * min(max(-p[1] - 0.25, 0) / 0.7, 1))) for c, p in zip(m.c, m.v)]   # damp further down
    return m, 50


def upper(seed):
    """A floor over your head. Its boards are on top, and below are the beams you see from the room."""
    rng = random.Random(250 + seed)
    m = Mesh()
    n, pitch = 7, TILE / 7
    for i in range(n):
        z = (i + 0.5) * pitch - TILE / 2
        plank(m, TILE + rng.uniform(-0.012, 0.012), pitch - rng.uniform(0.005, 0.012), 0.040, (0, -0.020 + rng.uniform(-0.002, 0.002), z), rng.uniform(-0.25, 0.25), rng, 0.006, 0.0015)
    for x in (-0.50, 0.0, 0.50):
        board(m, 1.40, 0.11, 0.075, rot("y", 90) @ LIE, (x, -0.095, 0), rng, 0, "x", 0.004)
    return m, 28


def stairs():
    """Two floor pieces long. The bottom is at z = 0.75, the top at z = -2.25, one storey up."""
    rng = random.Random(260)
    m = Mesh()
    n, up, run = 13, 2.5 / 13, 3.0 / 13
    slope = math.degrees(math.atan2(2.5, 3.0))
    for k in range(n):
        board(m, 1.18 + rng.uniform(-0.01, 0.02), run + 0.030, 0.036, np.eye(3), (rng.uniform(-0.006, 0.006), (k + 0.5) * up - 0.018, 0.75 - (k + 0.5) * run), rng, rng.uniform(-0.6, 0.6), "z")
    for s in (-1, 1):
        board(m, 3.86, 0.23, 0.050, rot("x", slope) @ rot("y", 90) @ LIE, (s * 0.575, 1.25 - 0.115, -0.75 - 0.03), rng, 0, "x", 0.004)
        for z, y in ((-1.42, 1.62), (-2.12, 2.22)):   # legs under the high end
            board(m, y, 0.075, 0.065, STAND, (s * 0.52, y / 2, z), rng)
    board(m, 1.10, 0.08, 0.040, LIE, (0, 0.62, -2.12), rng)
    return m, 28


def steps():
    """Down from the edge of a floor to the ground. They carry on under the sand, so they fit whatever height it is."""
    rng = random.Random(265)
    m = Mesh()
    n, up, run = 9, 0.19, 0.27
    slope = math.degrees(math.atan2(up, run))
    for k in range(n):
        board(m, 1.16 + rng.uniform(-0.02, 0.02), run + 0.020, 0.042, np.eye(3), (rng.uniform(-0.008, 0.008), -(k + 0.5) * up - 0.021, -0.75 - (k + 0.5) * run), rng, rng.uniform(-0.8, 0.8), "z")
    for s in (-1, 1):
        board(m, 2.95, 0.20, 0.050, rot("x", -slope) @ rot("y", 90) @ LIE, (s * 0.52, -0.93, -0.75 - 1.20), rng, 0, "x", 0.004)
    return m, 28


def ladder_wood():
    m = Mesh()
    top, foot = (2.98, -0.705), (0.0, -0.52)
    at = lambda y: foot[1] + (top[1] - foot[1]) * y / top[0]
    for s in (-1, 1):
        pole(m, [(s * 0.225, y, at(y) + 0.004 * math.sin(y * 3 + s)) for y in np.linspace(-0.02, top[0], 6)], list(np.linspace(0.033, 0.027, 6)), 7)
    for k in range(9):
        y = 0.28 + k * 0.285
        pole(m, [(-0.275, y, at(y) + 0.028), (0.275, y + 0.008 * math.sin(k * 2.0), at(y) + 0.028)], 0.019, 6)
    return m, 50


def ladder_rope():
    m = Mesh()
    top, foot = (2.98, -0.705), (0.0, -0.52)
    for k in range(9):
        y = 0.28 + k * 0.285
        z = foot[1] + (top[1] - foot[1]) * y / top[0]
        for s in (-1, 1):
            m.tube(ring((s * 0.225, y, z + 0.012), (0.75 * s, 0.7, 0.0), 0.040, 8, 1.15), 0.0085, 4, 6.0, loop=True)
            m.tube(ring((s * 0.225, y, z + 0.012), (-0.75 * s, 0.7, 0.0), 0.040, 8, 1.15), 0.0085, 4, 6.0, loop=True)
    return m, 100


# ---------------------------------------------------------------- what makes it a home

def table_wood():
    rng = random.Random(300)
    m = Mesh()
    for i in range(5):
        board(m, 1.26 + rng.uniform(-0.03, 0.02), 0.158, 0.036, np.eye(3), (0, 0.732, -0.33 + i * 0.165), rng)
    for x in (-0.50, 0.50):
        for z in (-0.28, 0.28):
            pole(m, [(x * 1.06, 0.0, z * 1.08), (x, 0.70, z)], [0.036, 0.032], 7)
        board(m, 0.72, 0.075, 0.034, rot("y", 90) @ LIE, (x, 0.672, 0), rng)
        pole(m, [(x * 1.04, 0.20, -0.31), (x * 1.04, 0.20, 0.31)], 0.020, 6)
    pole(m, [(-0.52, 0.20, 0.0), (0.52, 0.20, 0.0)], 0.021, 6)
    return m, 34


def stool_wood():
    m = Mesh()
    lathe(m, [(0.02, 0.400), (0.165, 0.402), (0.178, 0.418), (0.178, 0.442), (0.168, 0.456), (0.0, 0.460)], 14, uv=0.385, caps=False)
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.5
        pole(m, [(0.175 * math.cos(a), 0.0, 0.175 * math.sin(a)), (0.105 * math.cos(a), 0.41, 0.105 * math.sin(a))], [0.024, 0.021], 7)
    return m, 40


def rug():
    """Woven from rags: stripes of whatever there was, and a fringe at both ends."""
    rng = random.Random(310)
    m = Mesh()
    stripes = [((0.60, 0.16, 0.10), 3), ((0.86, 0.74, 0.48), 1), ((0.12, 0.34, 0.38), 3), ((0.86, 0.74, 0.48), 1), ((0.80, 0.46, 0.12), 2), ((0.60, 0.16, 0.10), 1), ((0.86, 0.74, 0.48), 2),
               ((0.12, 0.34, 0.38), 1), ((0.80, 0.46, 0.12), 2), ((0.86, 0.74, 0.48), 1), ((0.12, 0.34, 0.38), 3), ((0.86, 0.74, 0.48), 1), ((0.60, 0.16, 0.10), 3)]
    total = sum(n for _, n in stripes)
    long, half = 1.24, 0.43
    x = -long / 2
    across = 7
    for colour, n in stripes:
        w = long * n / total
        shade = rng.uniform(0.90, 1.05)
        c = tuple(k * shade for k in colour)
        z = [-half + 2 * half * j / across for j in range(across + 1)]
        wob = lambda px, pz: 0.010 + 0.004 * math.sin(px * 9 + pz * 5) + (0.012 if abs(pz) > half - 0.02 and math.sin(px * 5) > 0.7 else 0)
        for j in range(across):
            pts = [np.array([px, wob(px, pz), pz + 0.012 * math.sin(px * 7)]) for px, pz in ((x, z[j]), (x + w, z[j]), (x + w, z[j + 1]), (x, z[j + 1]))]
            m.add(pts, [(3, 2, 1, 0)], [[(p[0] * 2.2, p[2] * 2.2) for p in reversed(pts)]], c)
        x += w
    for s in (-1, 1):
        for j in range(22):
            pz = -half + 0.02 + (2 * half - 0.04) * j / 21
            a = np.array([s * long / 2, 0.011, pz + 0.012 * math.sin(s * long / 2 * 7)])
            b = a + np.array([s * rng.uniform(0.05, 0.075), -0.007, rng.uniform(-0.012, 0.012)])
            q = [a + (0, 0, -0.008), b + (0, 0, -0.006), b + (0, 0, 0.006), a + (0, 0, 0.008)]
            m.add(q, [(3, 2, 1, 0) if s > 0 else (0, 1, 2, 3)], [[(0, 0), (0.1, 0), (0.1, 0.03), (0, 0.03)]], (0.84, 0.72, 0.48))
    return m, 50


def sign_wood():
    rng = random.Random(320)
    m = Mesh()
    pole(m, [(0, -0.02, 0), (0.004, 0.7, 0.003), (0, 1.36, 0)], [0.036, 0.034, 0.031], 8)
    for i in range(3):
        board(m, 0.66 + rng.uniform(-0.03, 0.03), 0.148, 0.026, LIE, (0, 0.92 + i * 0.152, 0.042), rng, rng.uniform(-1.2, 1.2), "z")
    return m, 34


def flat_shape(m, points, z=0.0, color=(1, 1, 1), thick=0.006):
    """A painted mark: the outline of a shape, a hair proud of the board."""
    pts = [np.array([x, y, z + thick]) for x, y in points]
    mid = np.mean(pts, axis=0)
    n = len(pts)
    faces = [(n, i, (i + 1) % n) for i in range(n)]
    area = sum(points[i][0] * points[(i + 1) % n][1] - points[(i + 1) % n][0] * points[i][1] for i in range(n))
    if area < 0:
        faces = [(a, c, b) for a, b, c in faces]
    m.add(pts + [mid], faces, [[((pts + [mid])[k][0], (pts + [mid])[k][1]) for k in f] for f in faces], color)


PAINT = (0.93, 0.90, 0.80)


def sign_fish():
    m = Mesh()
    body = [(-0.20 + 0.40 * t, 0.085 * math.sin(math.pi * t) ** 0.7) for t in np.linspace(0, 1, 9)]
    flat_shape(m, body + [(x, -y) for x, y in reversed(body[1:-1])], 0.055, PAINT)
    flat_shape(m, [(0.16, 0.0), (0.27, 0.085), (0.235, 0.0), (0.27, -0.085)], 0.055, PAINT)
    flat_shape(m, [(-0.115 + 0.013 * math.cos(a), 0.022 + 0.013 * math.sin(a)) for a in np.linspace(0, 6.28, 8, endpoint=False)], 0.057, (0.10, 0.10, 0.12))
    return m, 20


def sign_arrow():
    m = Mesh()
    flat_shape(m, [(-0.24, 0.035), (0.06, 0.035), (0.06, -0.035), (-0.24, -0.035)], 0.055, PAINT)
    flat_shape(m, [(0.05, 0.105), (0.25, 0.0), (0.05, -0.105)], 0.055, PAINT)
    return m, 20


def sign_sun():
    m = Mesh()
    flat_shape(m, [(0.075 * math.cos(a), 0.075 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 14, endpoint=False)], 0.055, (0.98, 0.72, 0.26))
    for k in range(8):
        a = math.pi / 4 * k + 0.2
        c, s = math.cos(a), math.sin(a)
        flat_shape(m, [(0.095 * c - 0.020 * s, 0.095 * s + 0.020 * c), (0.150 * c, 0.150 * s), (0.095 * c + 0.020 * s, 0.095 * s - 0.020 * c)], 0.055, (0.98, 0.72, 0.26))
    return m, 20


def sign_anchor():
    m = Mesh()
    flat_shape(m, [(-0.014, 0.10), (0.014, 0.10), (0.014, -0.13), (-0.014, -0.13)], 0.055, PAINT)
    flat_shape(m, [(-0.075, 0.065), (0.075, 0.065), (0.075, 0.040), (-0.075, 0.040)], 0.055, PAINT)
    outer = [(0.125 * math.cos(a), -0.02 + 0.125 * math.sin(a)) for a in np.linspace(math.radians(205), math.radians(335), 9)]
    inner = [(0.095 * math.cos(a), -0.02 + 0.095 * math.sin(a)) for a in np.linspace(math.radians(335), math.radians(205), 9)]
    for i in range(8):
        flat_shape(m, [outer[i], outer[i + 1], inner[7 - i], inner[8 - i]], 0.055, PAINT)
    for s in (-1, 1):
        flat_shape(m, [(s * 0.140, -0.115), (s * 0.128, -0.035), (s * 0.075, -0.085)], 0.0555, PAINT)
    flat_shape(m, [(0.030 * math.cos(a), 0.122 + 0.030 * math.sin(a)) for a in np.linspace(0, 6.28, 10, endpoint=False)], 0.055, PAINT)
    return m, 20


def torch_wood():
    m = Mesh()
    rng = random.Random(330)
    pole(m, [(0, -0.02, 0), (0.006, 0.8, 0.004), (0, 1.52, 0)], [0.032, 0.029, 0.026], 7)
    for k in range(3):   # held up by three stakes
        a = 2 * math.pi * k / 3
        pole(m, [(0.17 * math.cos(a), 0.0, 0.17 * math.sin(a)), (0.02 * math.cos(a), 0.34, 0.02 * math.sin(a))], [0.018, 0.015], 6)
    return m, 40


def torch_rope():
    m = Mesh()
    lash(m, (0, 0.30, 0), (0, 1, 0), 0.036, 5, 0.010, 5)
    lash(m, (0, 1.36, 0), (0, 1, 0), 0.030, 4, 0.009, 5)
    return m, 100


def torch_cloth():
    """Rag wound round the end and soaked in tar."""
    m = Mesh()
    lathe(m, [(0.028, 1.40), (0.050, 1.42), (0.058, 1.48), (0.055, 1.55), (0.038, 1.60), (0.0, 1.61)], 9, (0.24, 0.17, 0.11), 3.0, False)
    for i in range(4):
        m.tube(ring((0, 1.435 + i * 0.038, 0), (0.12, 1, 0.09 * (-1) ** i), 0.059 - 0.002 * i, 10), 0.012, 5, 4.0, color=(0.34, 0.25, 0.16), loop=True)
    return m, 60


def flame():
    """A flame, 1 m high to be scaled. Vertex red is how far up it a point is, and green is how near the edge."""
    m = Mesh()
    for turn in range(3):
        a = math.pi * turn / 3
        w = [0.10, 0.22, 0.27, 0.24, 0.17, 0.09, 0.0]
        n = len(w)
        verts, cols = [], []
        for i in range(n):
            t = i / (n - 1)
            for s in (-1, 0, 1):
                verts.append((s * w[i] * math.cos(a), t, s * w[i] * math.sin(a)))
                cols.append((t, abs(s), 0))
        faces, uvs = [], []
        for i in range(n - 1):
            for j in range(2):
                q = (i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3)
                faces.append(q); uvs.append([(cols[k][1] * (1 if k % 3 == 2 else -1) * 0.5 + 0.5, cols[k][0]) for k in q])
        m.add(verts, faces, uvs, cols)
    return m, 180


def flagpole_wood():
    m = Mesh()
    rng = random.Random(340)
    pole(m, [(0.008 * math.sin(y * 2), y, 0.006 * math.cos(y * 2.3)) for y in np.linspace(-0.02, 2.9, 8)], list(np.linspace(0.036, 0.024, 8)), 8)
    board(m, 0.42, 0.10, 0.05, np.eye(3), (0, 0.026, 0), rng)
    board(m, 0.42, 0.10, 0.05, rot("y", 90), (0, 0.028, 0), rng)
    lathe(m, [(0.0, 2.90), (0.030, 2.905), (0.036, 2.93), (0.030, 2.955), (0.0, 2.965)], 9, uv=0.4, caps=False)
    return m, 40


def shelf_wood():
    rng = random.Random(350)
    m = Mesh()
    for x in (-0.60, 0.60):
        board(m, 1.66, 0.27, 0.034, rot("y", 90) @ STAND, (x, 0.83, -0.565), rng)
    for y in (0.16, 0.62, 1.08, 1.54):
        board(m, 1.17, 0.26, 0.030, np.eye(3), (0, y, -0.565), rng)
    board(m, 1.78, 0.075, 0.018, LIE, (0, 0.86, -0.690), rng, 38, "z")
    return m, 28


def shelf_things():
    """What people put on a shelf: a book or two, a coil of rope, a folded blanket, shells and a tin mug."""
    rng = random.Random(351)
    m = Mesh()
    x = -0.50
    for w, h, c in ((0.045, 0.21, (0.46, 0.12, 0.09)), (0.035, 0.19, (0.13, 0.30, 0.34)), (0.055, 0.23, (0.72, 0.55, 0.24)), (0.030, 0.18, (0.24, 0.30, 0.16)), (0.050, 0.20, (0.35, 0.20, 0.13))):
        m.box((w - 0.004, h, 0.15), (x + w / 2, 1.555 + h / 2, -0.55), rot("z", rng.uniform(-2, 2)), 2.0, c)
        x += w
    m.box((0.04, 0.20, 0.15), (x + 0.045, 1.655, -0.55), rot("z", 17), 2.0, (0.55, 0.52, 0.46))
    for i, c in enumerate(((0.62, 0.20, 0.13), (0.80, 0.68, 0.44), (0.16, 0.36, 0.40))):   # blankets
        m.box((0.36, 0.055, 0.20), (-0.34, 0.205 + i * 0.057, -0.555), rot("y", rng.uniform(-3, 3)), 2.2, c)
    lathe(m, [(0.040, 1.095), (0.044, 1.10), (0.044, 1.18), (0.047, 1.185), (0.040, 1.185), (0.038, 1.11), (0.0, 1.105)], 12, (0.62, 0.70, 0.70), 2.0, False)
    m.v = [p if not (1.09 <= p[1] <= 1.19 and abs(p[0]) < 0.06 and abs(p[2]) < 0.06) else p + np.array([0.42, 0, -0.52]) for p in m.v]
    for s in (0.0, 0.12):   # shells
        lathe_at = np.array([-0.10 + s, 0.645, -0.52 + s * 0.3])
        part = Mesh()
        lathe(part, [(0.0, 0.0), (0.040, 0.008), (0.046, 0.022), (0.026, 0.046), (0.0, 0.062)], 9, (0.90, 0.72, 0.62) if s == 0 else (0.93, 0.88, 0.78), 2.0, False)
        m.merge(part, rot("z", 20 - s * 200), lathe_at)
    return m, 40


def seat_wood():
    """A seat for two under the window: half a log on four legs."""
    rng = random.Random(360)
    m = Mesh()
    board(m, 1.28, 0.30, 0.062, np.eye(3), (0, 0.425, 0), rng, 0, "x", 0.02, 0.004)
    for x in (-0.50, 0.50):
        for z in (-0.10, 0.10):
            pole(m, [(x * 1.10, 0, z * 1.5), (x, 0.40, z)], [0.032, 0.027], 7)
    return m, 34


def outboard():
    """The motor on the back of the raiders' dinghy: a cowling, a leg, a clamp and a handle to steer with."""
    rng = random.Random(267)
    m = Mesh()
    board(m, 0.26, 0.40, 0.30, np.eye(3), (0, 0.24, 0.05), rng)
    board(m, 0.20, 0.30, 0.10, np.eye(3), (0, 0.43, 0.05), rng)
    board(m, 0.09, 0.16, 0.86, np.eye(3), (0, -0.30, 0.05), rng)
    board(m, 0.18, 0.30, 0.05, np.eye(3), (0, -0.56, 0.08), rng)
    board(m, 0.20, 0.14, 0.24, np.eye(3), (0, 0.02, -0.14), rng)
    board(m, 0.05, 0.52, 0.05, rot("x", 12), (0, 0.20, -0.36), rng)
    return m, 28


THINGS = {
    "outboard": outboard,
    "wall_a": lambda: wall(0), "wall_b": lambda: wall(1), "wall_c": lambda: wall(2), "half_wall": half_wall, "window_a": lambda: window(0), "window_b": lambda: window(1),
    "doorway": doorway, "door": door, "door_iron": door_iron, "fence": fence, "joint_tall": lambda: joint(HIGH, 1), "joint_low": joint_low, "pillar_wood": pillar_wood, "pillar_rope": pillar_rope,
    "wall_tin_a": lambda: wall_tin(0), "wall_tin_b": lambda: wall_tin(1), "wall_tin_c": lambda: wall_tin(2), "wall_tin_wood": wall_tin_wood, "half_wall_tin": half_wall_tin, "half_wall_tin_wood": half_wall_tin_wood,
    "window_tin": window_tin, "window_tin_wood": window_tin_wood, "window_glass": window_glass, "doorway_tin": doorway_tin, "doorway_tin_wood": doorway_tin_wood, "door_tin": door_tin, "door_tin_wood": door_tin_wood,
    "foundation_frame": foundation_frame, "post_a": lambda: post(0), "post_b": lambda: post(1), "upper_a": lambda: upper(0), "upper_b": lambda: upper(1),
    "stairs": stairs, "steps": steps, "ladder_wood": ladder_wood, "ladder_rope": ladder_rope,
    "table_wood": table_wood, "stool_wood": stool_wood, "seat_wood": seat_wood, "rug": rug, "sign_wood": sign_wood, "sign_fish": sign_fish, "sign_arrow": sign_arrow, "sign_sun": sign_sun, "sign_anchor": sign_anchor,
    "torch_wood": torch_wood, "torch_rope": torch_rope, "torch_cloth": torch_cloth, "flame": flame, "flagpole_wood": flagpole_wood, "shelf_wood": shelf_wood, "shelf_things": shelf_things,
}

def icon_post():
    m, _ = post(0)
    m.v = [np.array([p[0], max(p[1], -0.95 + 0.0 * p[1]), p[2]]) for p in m.v]
    return m, 50


def icon_steps():
    """Four of the steps and a bit of the floor they hang on."""
    rng = random.Random(266)
    m = Mesh()
    for k in range(4):
        board(m, 1.16, 0.28, 0.045, np.eye(3), (0, -(k + 0.5) * 0.19 - 0.02, -(k + 0.5) * 0.27), rng)
    for s in (-1, 1):
        board(m, 1.30, 0.20, 0.050, rot("x", -35.1) @ rot("y", 90) @ LIE, (s * 0.52, -0.46, -0.50), rng, 0, "x", 0.004)
    for i in range(2):
        board(m, 1.40, 0.24, 0.045, np.eye(3), (0, -0.02, 0.12 + i * 0.25), rng)
    return m, 28


ICONS = {"icon_post": icon_post, "icon_steps": icon_steps}   # only the icons need these. They go in game/workshop/models

if __name__ == "__main__":
    out, *names = sys.argv[1:]
    for name in names or [*THINGS, *ICONS]:
        mesh, smooth = {**THINGS, **ICONS}[name]()
        out = os.path.join(sys.argv[1], "../../workshop/models") if name in ICONS else sys.argv[1]
        print("%-20s %5d triangles" % (name, mesh.save(os.path.join(out, name + ".obj"), smooth)))
