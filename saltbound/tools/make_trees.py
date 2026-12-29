"""Build the meshes for felling trees: the axe, logs, splinters, chips, a cut palm leaf, a coconut and the saw bench.

Usage:  python make_trees.py <models folder> [name ...]

One file for each material a thing is made of. game/workshop/build/trees.gd puts them together.
Trunks, logs and splinters are painted by shaders/trunk.gdshader. There the green of the mesh says what a face is: 1 is bark, 0 is
fresh wood, and the shader draws the rings and the grain by itself.
"""
import json
import math
import os
import random
import sys
import numpy as np
from meshkit import Mesh, rot, unit
import make_nature
from make_meshes import trunk
from make_things import boards, lash, lathe, pole, ring

BARK, WOOD = (1.0, 1.0, 1.0), (1.0, 0.0, 0.0)
LOG = 1.45      # metres long
THICK = 0.12    # and half as wide as this is


# ---------------------------------------------------------------- the axe. The handle runs along z, the head is at -z and the edge looks down, -y

def axe_wood():
    """A handle cut from a plank: oval, a little bent, with a knob at the end so it can't slip out of your hand."""
    m = Mesh()
    rings, us = [], []
    for z, y, wide, tall in ((0.118, -0.016, 0.0130, 0.0170), (0.108, -0.017, 0.0185, 0.0270), (0.085, -0.012, 0.0190, 0.0280), (0.055, -0.004, 0.0155, 0.0205),
                             (0.0, 0.003, 0.0150, 0.0190), (-0.10, 0.007, 0.0145, 0.0185), (-0.22, 0.006, 0.0145, 0.0190), (-0.36, 0.002, 0.0150, 0.0205),
                             (-0.50, 0.0, 0.0155, 0.0225), (-0.655, 0.0, 0.0140, 0.0215)):
        rings.append([np.array([wide * math.cos(a), y + tall * math.sin(a), z]) for a in np.linspace(0, 2 * math.pi, 10, endpoint=False)])
        us.append(-z / 2.6)
    m.loft(rings, us, [0.555 + 0.012 * k for k in range(11)])
    return m, 45


def axe_iron():
    """A head cut and beaten out of scrap: a thick poll, cheeks round the handle, and a blade that flares."""
    m = Mesh()
    rings = []
    for y, thick, tall, mid in ((0.066, 0.0150, 0.030, -0.603), (0.058, 0.0185, 0.034, -0.603), (0.024, 0.0215, 0.033, -0.603), (-0.012, 0.0235, 0.032, -0.603),
                                (-0.045, 0.0165, 0.031, -0.604), (-0.078, 0.0105, 0.038, -0.605), (-0.108, 0.0068, 0.050, -0.607)):
        c = 0.72
        rings.append([np.array([x * thick, y, mid + z * tall]) for x, z in ((1, c), (c, 1), (-c, 1), (-1, c), (-1, -c), (-c, -1), (c, -1), (1, -c))])
    m.loft(rings, [0.05 + 0.055 * i for i in range(len(rings))], [0.15 + 0.03 * k for k in range(9)])
    return m, 32


def axe_edge():
    """The ground part of the blade, bright from the stone. Its edge is a shallow curve."""
    m = Mesh()
    rings = []
    for part, thick, tall in ((0.0, 0.0070, 0.0505), (0.45, 0.0052, 0.0555), (1.0, 0.0006, 0.0610)):
        row = []
        for z in np.linspace(-1, 1, 7):
            y = -0.1075 - part * (0.043 - 0.011 * z * z)
            row.append((z, y))
        up = [np.array([thick, y, -0.607 + z * tall]) for z, y in row]
        down = [np.array([-thick, y, -0.607 + z * tall]) for z, y in reversed(row)]
        rings.append(up + down)
    n = len(rings[0])
    m.loft(rings, [0.1, 0.2, 0.3], [0.3 + 0.02 * k for k in range(n + 1)], [(0.80, 0.80, 0.82)] * n + [(1.0, 1.0, 1.0)] * (n * 2))
    return m, 40


def axe_rope():
    m = Mesh()
    lash(m, (0, 0, -0.535), (0, 0, 1), 0.0205, 6, 0.0060)
    for s in (-1, 1):   # over the head and back, to hold it down
        m.tube([(s * 0.018, -0.012, -0.552), (s * 0.026, 0.012, -0.585), (s * 0.026, 0.020, -0.622), (s * 0.012, 0.016, -0.655), (-s * 0.012, 0.004, -0.655)], 0.0058, 5, 6.0)
    lash(m, (0, 0.001, 0.018), (0, 0, 1), 0.0180, 5, 0.0048)
    return m, 100


# ---------------------------------------------------------------- wood from the tree

def bark_rings(length, radius, rng, sides=12, lean=0.0, step=0.21):
    """The same stepped rings as the trunk of a palm (make_meshes.py), lying along z."""
    n = max(int(round(length / step)), 1)
    out = []
    for i in range(n):
        for s, k in ((0.0, 0.93), (0.86, 1.08)):
            z = -length / 2 + (i + s) * length / n
            out.append((z, radius * k))
    out.append((length / 2, radius * 0.95))
    return [(z, [r * rng.uniform(0.975, 1.025) for _ in range(sides)]) for z, r in out]


def log():
    """One length of trunk. The ends are cut at a slant from above, the way an axe leaves them."""
    m, rng, sides = Mesh(), random.Random(5), 12
    rows = bark_rings(LOG, THICK, rng, sides)
    slope = 0.42
    turn = [2 * math.pi * k / sides for k in range(sides)]
    rings, us = [], []
    for i, (z, rad) in enumerate(rows):
        r = []
        for a, q in zip(turn, rad):
            x, y = q * math.cos(a), q * math.sin(a)
            end = LOG / 2 - slope * (y + THICK) * 0.55      # the slanted plane at each end
            r.append(np.array([x, y, max(min(z, end), -end)]))
        rings.append(r)
        us.append((z + LOG / 2) / 1.2)
    m.loft(rings, us, [k / sides * 0.8 for k in range(sides + 1)], BARK, caps=False)
    for i, flip in ((0, True), (len(rings) - 1, False)):
        s = -1 if flip else 1
        mid = np.mean(rings[i], axis=0)
        inner = [mid + (p - mid) * 0.55 + np.array([0, 0, s * rng.uniform(-0.006, 0.010)]) for p in rings[i]]
        pts = [p.copy() for p in rings[i]] + inner + [mid + np.array([0, 0, s * 0.004])]
        faces = []
        for k in range(sides):
            j = (k + 1) % sides
            quad, tri = (k, j, sides + j, sides + k), (sides + k, sides + j, 2 * sides)
            faces += [tuple(reversed(quad)), tuple(reversed(tri))] if flip else [quad, tri]
        m.add(pts, faces, [[(0.5, 0.5)] * len(f) for f in faces], WOOD)
    return m, 24


def log_half():
    """Half of a log that has been split. The flat side looks up, +y, and the middle of the trunk is at the origin."""
    m, rng, sides = Mesh(), random.Random(8), 8
    rows = bark_rings(LOG, THICK, rng, sides + 1)
    turn = [math.pi + math.pi * k / sides for k in range(sides + 1)]
    rings, us = [], []
    for z, rad in rows:
        rings.append([np.array([q * math.cos(a), q * math.sin(a) + 0.004 * math.sin(z * 9), z]) for a, q in zip(turn, rad)])
        us.append((z + LOG / 2) / 1.2)
    n = sides + 1
    verts = [p for r in rings for p in r]
    faces, uvs = [], []
    for i in range(len(rings) - 1):
        for k in range(sides):
            faces.append((i * n + k, i * n + k + 1, (i + 1) * n + k + 1, (i + 1) * n + k))
            uvs.append(((us[i], k * 0.05), (us[i], k * 0.05 + 0.05), (us[i + 1], k * 0.05 + 0.05), (us[i + 1], k * 0.05)))
    m.add(verts, [tuple(reversed(f)) for f in faces], [tuple(reversed(u)) for u in uvs], BARK)
    flat, ff = [], []
    for i, r in enumerate(rings):    # the split face, a little uneven
        a, b = r[0], r[-1]
        for t in (0.0, 0.3, 0.62, 1.0):
            flat.append(a + (b - a) * t + np.array([0, rng.uniform(-0.007, 0.007) if 0 < t < 1 else 0, 0]))
    for i in range(len(rings) - 1):
        for k in range(3):
            ff.append((i * 4 + k, (i + 1) * 4 + k, (i + 1) * 4 + k + 1, i * 4 + k + 1))
    up = Mesh(); up.add(flat, ff, [[(0.5, 0.5)] * 4 for _ in ff], WOOD)
    if np.cross(flat[4] - flat[0], flat[1] - flat[0])[1] < 0:
        up.f = [tuple(reversed(f)) for f in up.f]
    m.merge(up)
    for i, s in ((0, -1), (len(rings) - 1, 1)):
        pts = [p.copy() for p in rings[i]] + [np.array([0, 0.0, rings[i][0][2]])]
        tris = [(k, k + 1, n) if s > 0 else (k + 1, k, n) for k in range(sides)]
        m.add(pts, tris, [[(0.5, 0.5)] * 3 for _ in tris], WOOD)
    return m, 30


def splinters():
    """Torn fibres standing up where the last of the wood gave way. For a trunk with a radius of 1, cut from the +z side."""
    m, rng = Mesh(), random.Random(12)
    count = 0
    while count < 74:
        x, z = rng.uniform(-0.94, 0.94), rng.uniform(-0.94, -0.18)
        if math.hypot(x, z) > 0.93:
            continue
        edge = max(0.0, (z + 0.45) / 0.3)       # shorter near the cut, tallest near the bark at the back
        tall = rng.uniform(0.12, 0.62) * (1.0 - 0.55 * min(edge, 1.0)) * (1.35 if rng.random() < 0.18 else 1.0)
        w = rng.uniform(0.045, 0.105)
        a = rng.uniform(0, math.pi)
        lean = np.array([rng.uniform(-0.13, 0.13), 0, rng.uniform(-0.20, 0.05)]) * tall
        base = np.array([x, -0.06, z])
        t, s = np.array([math.cos(a), 0, math.sin(a)]) * w, np.array([-math.sin(a), 0, math.cos(a)]) * w * rng.uniform(0.35, 0.7)
        mid = base + np.array([0, 0.06 + tall * rng.uniform(0.35, 0.6), 0]) + lean * 0.4
        top = base + np.array([0, 0.06 + tall, 0]) + lean
        k = 0.78
        verts = [base + t + s, base - t + s, base - t - s, base + t - s, mid + (t + s) * k, mid + (-t + s) * k, mid - (t + s) * k, mid + (t - s) * k, top + t * 0.2]
        faces = [(0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0), (4, 8, 5), (5, 8, 6), (6, 8, 7), (7, 8, 4)]
        vol = sum(np.dot(verts[f[0]] - mid, np.cross(verts[f[1]] - verts[f[0]], verts[f[2]] - verts[f[0]])) for f in faces)
        if vol < 0:
            faces = [tuple(reversed(f)) for f in faces]
        m.add(verts, faces, [[(0.5, 0.5)] * len(f) for f in faces], WOOD)
        count += 1
    return m, 20


def chip():
    """A flake of fresh wood, bent the way an axe lifts it. One metre long: it is made smaller where it is used."""
    m = Mesh()
    top = [(-0.5, 0.02, -0.16), (-0.42, 0.05, 0.20), (0.02, 0.17, -0.27), (0.06, 0.18, 0.28), (0.5, 0.0, -0.10), (0.46, 0.01, 0.17)]
    low = [(x * 0.96, y - (0.16 if abs(x) < 0.2 else 0.07), z * 0.95) for x, y, z in top]
    v = [np.array(p) for p in top + low]
    faces = [(0, 1, 3, 2), (2, 3, 5, 4), (6, 8, 9, 7), (8, 10, 11, 9), (0, 2, 8, 6), (2, 4, 10, 8), (1, 7, 9, 3), (3, 9, 11, 5), (0, 6, 7, 1), (4, 5, 11, 10)]
    m.add(v, faces, [[(0.2 + 0.25 * v[i][0], 0.4 + 0.3 * v[i][2]) for i in f] for f in faces])
    return m, 30


def leaf_bit():
    """A strip of palm leaf come loose. One metre long, made smaller where it is used."""
    m = Mesh()
    v, f, u = [], [], []
    for i in range(5):
        t = i / 4
        w = 0.055 * math.sin(math.pi * min(0.15 + 0.85 * t, 0.98)) ** 0.6
        y = 0.16 * math.sin(t * math.pi) * (1 - 0.4 * t)
        v += [np.array([t - 0.5, y, -w]), np.array([t - 0.5, y + 0.012, 0.0]), np.array([t - 0.5, y, w])]
    for i in range(4):
        for k in range(2):
            a = i * 3 + k
            f.append((a, a + 1, a + 4, a + 3))
            u.append(((i / 4, k * 0.5), (i / 4, k * 0.5 + 0.5), (i / 4 + 0.25, k * 0.5 + 0.5), (i / 4 + 0.25, k * 0.5)))
    m.add(v, f, u, (0.95, 0.10, 0.0))
    return m, 180


def frond():
    """One whole palm leaf, cut off and lying down. The cut end is at -x."""
    m, rng = Mesh(), random.Random(3)
    n, long = 10, 2.3
    pts, dirs, p = [], [], np.array([-long * 0.5, 0.045, 0.0])
    for k in range(n + 1):
        s = k / n
        e = math.radians(9 - 17 * s)
        d = np.array([math.cos(e) * math.cos(0.16 * s), math.sin(e), math.cos(e) * math.sin(0.16 * s)])
        pts.append(p.copy()); dirs.append(unit(d)); p = p + d * long / n
    rings = []
    for k, (q, d) in enumerate(zip(pts, dirs)):
        side = unit(np.cross(d, [0, 1, 0])); up = np.cross(side, d); r = 0.030 * (1 - 0.86 * k / n) * (1.35 if k == 0 else 1.0)
        rings.append([q + r * side, q + r * 0.7 * up, q - r * side, q - r * 0.7 * up])
    m.loft(rings, [0.45] * (n + 1), [0.44, 0.47, 0.5, 0.53, 0.56], (0.80, 0.30, 0.0))
    pairs = 24
    for j in range(pairs):
        s = 0.16 + 0.84 * (j + 0.5) / pairs
        f = s * n; a = min(int(f), n - 1); w = f - a
        q = pts[a] * (1 - w) + pts[a + 1] * w; d = unit(dirs[a] * (1 - w) + dirs[a + 1] * w)
        side = unit(np.cross(d, [0, 1, 0])); up = np.cross(side, d)
        size = 0.62 * math.sin(math.pi * min(0.20 + 0.78 * s, 0.985)) ** 0.75 * rng.uniform(0.86, 1.08)
        half = 0.028 * rng.uniform(0.85, 1.15)
        ang = math.radians(62 - 36 * s + rng.uniform(-6, 6))
        for sg in (-1, 1):
            out = unit(side * sg * math.sin(ang) + d * math.cos(ang) + up * 0.10)
            flat = unit(np.cross(out, up) * sg)
            b0 = q + side * sg * 0.012
            b1 = b0 + out * size * 0.42
            b2 = b0 + out * size * 0.96
            b1[1] = max(b1[1] - size * 0.05, 0.02 + rng.uniform(0, 0.03)); b2[1] = 0.012 + rng.uniform(0, 0.03)
            verts = [b0 - flat * half * 0.45, b0 + flat * half * 0.45, b1 + flat * half, b1 - flat * half, b2]
            c = (rng.uniform(0.78, 1.05), rng.uniform(0.05, 0.22), 0.0)
            m.add(verts, [(0, 1, 2, 3), (3, 2, 4)], [((0, 0.2), (0, 0.8), (0.45, 1), (0.45, 0)), ((0.45, 0), (0.45, 1), (1, 0.5))], c)
    return m, 180


def coconut_husk():
    """Still in its husk: brown and green, a little three sided, with a pale cap where it hung."""
    m = Mesh()
    rings, cols, sides = [], [], 14
    for i, t in enumerate(np.linspace(0.12, math.pi - 0.10, 10)):
        r, y = 0.098 * math.sin(t) ** 0.92, 0.118 * math.cos(t)
        row = []
        for k in range(sides):
            a = 2 * math.pi * k / sides
            q = r * (1 + 0.055 * math.cos(3 * a))
            row.append(np.array([q * math.cos(a), y, q * math.sin(a)]))
            g = 0.5 + 0.5 * math.sin(a * 2 + 1.0)
            cols.append((0.95, 0.80, 0.55) if i == 0 else (0.52 + 0.06 * g, 0.40 + 0.13 * g, 0.20 + 0.02 * g))
        rings.append(row)
    m.loft(rings, [0.09 * k for k in range(10)], [k / sides * 1.2 for k in range(sides + 1)], cols)
    return m, 50


# ---------------------------------------------------------------- the saw bench. A log lies across it along x, with you in front at +z

BED = 0.56      # how high the underside of the log is
BACK = -0.42    # and how far back its middle


def saw_bench_wood():
    m, rng = Mesh(), random.Random(9)
    items = []
    for x in (-0.52, 0.52):     # two crossed frames
        for s in (-1, 1):
            items.append((0.98, 0.085, 0.045, rot("y", 90) @ rot("z", s * 58), (x + s * 0.024, 0.410, BACK)))
        items.append((0.52, 0.08, 0.045, rot("y", 90), (x, 0.17, BACK)))
    items += [(1.24, 0.085, 0.045, rot("x", 90), (0, 0.17, BACK - 0.235)), (1.24, 0.085, 0.045, rot("x", 90), (0, 0.17, BACK + 0.235))]
    for z in (-0.13, 0.0, 0.13):   # a shelf for what has been sawn
        items.append((1.18, 0.10, 0.022, rot("y", 0), (0, 0.225, BACK + z)))
    for x in (-0.70, 0.70):     # the posts that keep the saw upright
        items.append((1.06, 0.06, 0.045, rot("z", 90), (x, 0.53, BACK - 0.235)))
        items.append((0.30, 0.06, 0.040, rot("y", 90), (x, 0.20, BACK - 0.10)))
    items.append((1.46, 0.07, 0.040, rot("x", 90), (0, 1.04, BACK - 0.235)))
    boards(m, items, rng)
    return m, 28


def saw_bench_iron():
    """Two dogs that bite the ends of the log and hold it still."""
    m = Mesh()
    for x in (-0.52, 0.52):
        for z in (-0.21, 0.21):
            m.box((0.10, 0.030, 0.012), (x, 0.605, BACK + z * 1.18), rot("x", 0), uv=1.4)
    return m, 30


def saw_bench_rope():
    m = Mesh()
    for x in (-0.52, 0.52):
        lash(m, (x, 0.410, BACK), (1, 0, 0), 0.052, 5, 0.0075)
    for x in (-0.70, 0.70):
        lash(m, (x, 1.04, BACK - 0.235), (0, 1, 0), 0.042, 4, 0.0065)
    return m, 100


def saw_wood():
    """A frame saw as long as the log. The blade is at height 0 with its teeth down, and it runs along x."""
    m = Mesh()
    for x in (-0.80, 0.80):
        pole(m, [(x, -0.02, 0), (x * 0.995, 0.16, 0), (x * 0.985, 0.36, 0)], [0.019, 0.021, 0.018], 8)
    pole(m, [(-0.79, 0.17, 0), (0, 0.175, 0), (0.79, 0.17, 0)], [0.016, 0.018, 0.016], 8)
    for x in (-0.24, 0.24):     # the handles, one for each hand, towards you
        pole(m, [(x, 0.172, 0.0), (x, 0.178, 0.09), (x, 0.180, 0.17)], [0.0165, 0.0170, 0.0185], 8)
    return m, 40


def saw_iron():
    m = Mesh()
    n, teeth = 1, 64
    x0, x1, tall = -0.79, 0.79, 0.052
    for s in (-1, 1):
        verts, faces, uvs = [], [], []
        for k in range(teeth + 1):
            x = x0 + (x1 - x0) * k / teeth
            verts += [np.array([x, tall, s * 0.0012]), np.array([x, 0.012 if k % 2 else 0.0, s * 0.0016])]
        for k in range(teeth):
            f = (2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2)
            faces.append(f if s > 0 else tuple(reversed(f)))
            uvs.append([(verts[i][0] * 1.4, verts[i][1] * 1.4) for i in faces[-1]])
        m.add(verts, faces, uvs, (0.95, 0.95, 0.95))
    return m, 30


def saw_rope():
    """The twisted cord that keeps the blade tight."""
    m = Mesh()
    for s in (-1, 1):
        m.tube([(x, 0.335 + 0.006 * math.cos(x * 40) * s, 0.006 * math.sin(x * 40) * s) for x in np.linspace(-0.78, 0.78, 26)], 0.0055, 5, 6.0)
    m.tube([(0.0, 0.345, 0.0), (0.01, 0.26, 0.012), (0.0, 0.165, 0.022)], 0.008, 6, 6.0)
    return m, 100


def sawn_board():
    """One sawn board, fresh and pale, along x."""
    m, rng = Mesh(), random.Random(4)
    boards(m, [(LOG * 0.97, 0.205, 0.040, rot("y", 0), (0, 0, 0))], rng)
    m.c = [(1.0, 1.0, 1.0)] * len(m.c)
    return m, 28


def middle(m, size):
    v, rows = np.array(m.v), []
    for i in range(0, len(v) - 19, 20):
        a, b = v[i:i + 10], v[i + 10:i + 20]
        mid = (a.mean(axis=0) + b.mean(axis=0)) / 2 * size
        r = (np.linalg.norm(a - a.mean(axis=0), axis=1).mean() + np.linalg.norm(b - b.mean(axis=0), axis=1).mean()) / 2 * size
        rows.append([round(float(x), 4) for x in (*mid, r)])
    return rows


def paths(file):
    """Where the middle of each palm's trunk is, and how thick it is there, from the ground up: x, y, z, radius."""
    out = {}
    for k, name in enumerate("abc"):
        m, _ = trunk(31 + k, [6.4, 5.3, 4.2][k], [1.6, -1.1, 0.7][k])      # the same numbers as in make_meshes.py
        v, rows = np.array(m.v), []
        for i in range(0, len(v) - 9, 20):     # two rings for each step of the bark. Between them is what the eye takes for its size
            a, b = v[i:i + 10], v[i + 10:i + 20]
            if len(b) < 10:
                break
            mid = (a.mean(axis=0) + b.mean(axis=0)) / 2
            r = (np.linalg.norm(a - a.mean(axis=0), axis=1).mean() + np.linalg.norm(b - b.mean(axis=0), axis=1).mean()) / 2
            rows.append([round(float(x), 4) for x in (*mid, r)])
        out[name] = rows
    m, _ = make_nature.palm_lean()
    out["lean"] = middle(m, 1.0)[2:]       # it starts half a metre down in the sand
    with open(file, "w") as f:
        json.dump(out, f, separators=(",", ":"))


ALL = ["axe_wood", "axe_iron", "axe_edge", "axe_rope", "log", "log_half", "splinters", "chip", "leaf_bit", "frond", "coconut_husk",
       "saw_bench_wood", "saw_bench_iron", "saw_bench_rope", "saw_wood", "saw_iron", "saw_rope", "sawn_board"]

if __name__ == "__main__":
    out, *names = sys.argv[1:]
    if not names:
        paths(os.path.join(out, "..", "..", "workshop", "palm_paths.json"))
    for name in names or ALL:
        m, sm = globals()[name]()
        path = os.path.join(out, name + ".obj")
        tris = m.save(path, sm, weld=name not in ("splinters",))
        print(f"{name}: {tris} tris, {os.path.getsize(path) // 1024} KB")
