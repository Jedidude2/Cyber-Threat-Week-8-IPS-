"""Build the benches: grill, drying rack, furnace, workbench, loom, grindstone and the tools that go with them.

Usage:  python make_benches.py <models folder> [name ...]

One file for each paint, and one for each part that moves. Everything stands on a floor piece 1.5 metres square with its deck
at height 0, and has its back at the -z edge. Parts that move have their hinge or their middle at 0, 0, 0.
game/workshop/build/bench.gd puts them together.
"""
import math
import random
import sys
import numpy as np
from make_goods import build, cu, cv, hollow, rod, skin, slab, spin
from make_things import boards, lash, lathe, pole, ring
from meshkit import Mesh, rot, unit

IRON = 1.4


def bar(m, a, b, r=0.009, sides=6):
    m.tube([a, b], r, sides, IRON)


# ---------------------------------------------------------------- grill

def grill_iron():
    """A grate on four legs, bent up from old bars. The middle of it is at 0, 0.50, 0."""
    m = Mesh()
    w, d, y = 0.345, 0.285, 0.50
    edge = [(-w, y, -d), (w, y, -d), (w, y, d), (-w, y, d)]
    m.tube(edge, 0.0115, 6, IRON, loop=True)
    for i in range(13):
        x = -w + 2 * w * (i + 1) / 14
        bar(m, (x, y + 0.004, -d), (x, y + 0.004, d), 0.0062, 5)
    bar(m, (-w, y - 0.010, 0.0), (w, y - 0.010, 0.0), 0.0085)
    for x in (-w, w):
        for z in (-d, d):
            m.tube([(x, y + 0.03, z), (x * 1.01, 0.26, z * 1.02), (x * 1.16, 0.0, z * 1.22)], [0.0125, 0.0125, 0.0135], 7, IRON)
    for x in (-1, 1):   # a handle on each side
        m.tube([(x * w, y, -0.09), (x * (w + 0.055), y + 0.012, -0.07), (x * (w + 0.055), y + 0.012, 0.07), (x * w, y, 0.09)], 0.0095, 6, IRON)
    return m, 40


# ---------------------------------------------------------------- drying rack

RACK = 1.40   # how high the pegs are


def rack_wood():
    m = Mesh()
    for x in (-0.63, 0.63):
        for z in (-0.72, -0.18):
            s = 1 if z < -0.4 else -1
            pole(m, [(x, 0.0, z), (x * 0.995, 0.75, -0.45 - s * 0.125), (x * 0.99, 1.52, -0.45 + s * 0.022)], [0.027, 0.025, 0.021], 8)
        pole(m, [(x * 1.005, 0.42, -0.70), (x, 0.43, -0.20)], 0.019, 7)
    pole(m, [(-0.74, 1.462, -0.45), (0.0, 1.448, -0.45), (0.75, 1.466, -0.45)], [0.026, 0.028, 0.025], 9)
    pole(m, [(-0.70, 0.445, -0.665), (0.71, 0.455, -0.665)], 0.020, 7)
    for i in range(6):   # pegs, a little up at the end so that nothing slides off
        x = -0.50 + 0.20 * i
        pole(m, [(x, RACK + 0.050, -0.462), (x, RACK + 0.034, -0.405), (x, RACK + 0.046, -0.365)], [0.0095, 0.0085, 0.0075], 6)
    return m, 40


def rack_rope():
    m = Mesh()
    for x in (-0.625, 0.625):
        lash(m, (x, 1.455, -0.45), (1, 0, 0), 0.036, 5, 0.0075)
        lash(m, (x, 1.485, -0.45), (0.2, 1, 0), 0.032, 3, 0.0070)
        for z in (-0.665, -0.235):
            lash(m, (x, 0.43, z), (0, 1, -0.3), 0.031, 4, 0.0065)
    return m, 100


# ---------------------------------------------------------------- furnace

MOUTH = (0.150, 0.50, 0.72)     # half as wide as the hole, where it starts and how high it goes
STOKE = (0.115, 0.115, 0.265)   # and the hole for the fire below


def shell_radius(y):
    """How far the clay is from the middle at this height."""
    p = [(0.0, 0.455), (0.10, 0.462), (0.35, 0.452), (0.60, 0.410), (0.80, 0.335), (0.95, 0.235), (1.05, 0.150), (1.12, 0.118), (1.32, 0.105)]
    return float(np.interp(y, [a for a, _ in p], [b for _, b in p]))


def in_arch(x, y, hole):
    w, low, top = hole
    r = w
    if y < low or abs(x) > w:
        return False
    mid = top - r * 0.75
    return y < mid or (x / w) ** 2 + ((y - mid) / (top - mid)) ** 2 < 1.0


def arch(hole, out, n=9):
    """The way round a hole, on the front of the clay."""
    w, low, top = hole
    mid = top - w * 0.75
    path = [(-w, low), (-w, (low + mid) / 2)] + [(-w * math.cos(a), mid + (top - mid) * math.sin(a)) for a in np.linspace(0, math.pi, n)] + [(w, (low + mid) / 2), (w, low)]
    return [np.array([x, y, math.sqrt(max(shell_radius(y) ** 2 - x * x, 0.0)) + out]) for x, y in path]


def furnace_clay():
    """A clay oven with a hole to load it, one below for the fire, and a short chimney."""
    m, rng = Mesh(), random.Random(8)
    front = [math.asin(max(-1.0, min(1.0, x / 0.455))) for x in np.arange(-0.20, 0.2001, 0.025)]
    angles = front + list(np.linspace(front[-1], front[0] + 2 * math.pi, 22)[1:-1])
    rows = sorted(set([0.0, 0.05] + list(np.round(np.arange(0.09, 0.78, 0.029), 4)) + [0.80, 0.87, 0.95, 1.01, 1.05, 1.09, 1.14, 1.32]))
    n = len(angles)
    lump = [[rng.uniform(-0.005, 0.005) for _ in range(n)] for _ in rows]
    at = lambda i, j: np.array([math.sin(angles[j % n]), 0, math.cos(angles[j % n])]) * (shell_radius(rows[i]) + lump[i][j % n]) + np.array([0, rows[i], 0])
    v = [at(i, j) for i in range(len(rows)) for j in range(n)]
    around = np.cumsum([0] + [((angles[(j + 1) % n] - angles[j]) % (2 * math.pi)) for j in range(n)]) / (2 * math.pi)
    faces, uvs = [], []
    for i in range(len(rows) - 1):
        for j in range(n):
            k = (j + 1) % n
            mid = (v[i * n + j] + v[i * n + k] + v[(i + 1) * n + j] + v[(i + 1) * n + k]) / 4
            if mid[2] > 0 and (in_arch(mid[0], mid[1], MOUTH) or in_arch(mid[0], mid[1], STOKE)):
                continue
            faces.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j))
            a, b = around[j] * 4, around[j + 1] * 4
            uvs.append(((a, rows[i] * 1.4), (b, rows[i] * 1.4), (b, rows[i + 1] * 1.4), (a, rows[i + 1] * 1.4)))
    m.add(v, faces, uvs, (1, 1, 1))
    m.tube(arch(MOUTH, 0.010), 0.040, 8, 1.6, (0, 0.35), (0.90, 0.86, 0.84))
    m.tube(arch(STOKE, 0.008), 0.032, 8, 1.6, (0.4, 0.7), (0.90, 0.86, 0.84))
    m.tube([np.array(p) for p in ring((0, 1.32, 0), (0, 1, 0), 0.104, 14)], 0.024, 7, 1.6, (0, 0.3), (0.80, 0.76, 0.74), loop=True)
    m.tube([np.array(p) for p in ring((0, 1.03, 0), (0, 1, 0), 0.172, 16)], 0.022, 7, 1.6, (0, 0.3), (0.92, 0.88, 0.86), loop=True)
    # the ledge you load from and draw the metal out on
    m.box((0.50, 0.075, 0.27), (0, MOUTH[1] - 0.052, 0.50), uv=1.6, color=(0.92, 0.90, 0.88))
    for x in (-0.17, 0.17):
        m.box((0.11, MOUTH[1] - 0.09, 0.15), (x, (MOUTH[1] - 0.09) / 2, 0.53), uv=1.6, color=(0.82, 0.80, 0.80), uv_at=(x, 0.3))
    return m, 45


def furnace_inside():
    """What you see through the two holes. Its paint glows with the fire."""
    m = Mesh()
    hollow(m, [(0.32, 0.60), (0.315, 0.40), (0.26, 0.20), (0.14, 0.05), (0.02, 0.0)][::1], "coal", (0.9, 0.8, 0.75), 16)   # upside down, turned over below
    m.v = [np.array([p[0], 1.06 - p[1], -p[2]]) for p in m.v]
    floor = Mesh()
    spin(floor, [(0.34, 0.455), (0.34, 0.470), (0.02, 0.471)], "coal", (0.9, 0.8, 0.75), 16)
    m.merge(floor)
    low = Mesh()
    hollow(low, [(0.34, 0.45), (0.36, 0.25), (0.36, 0.06), (0.02, 0.055)], "coal", (0.9, 0.8, 0.75), 16)
    m.merge(low)
    return m, 45


def furnace_iron():
    """An iron plate on the ledge, so hot metal has somewhere to lie, and a hook for the tongs."""
    m = Mesh()
    m.box((0.40, 0.014, 0.20), (0, MOUTH[1] - 0.008, 0.515), uv=IRON)
    for x in (-0.19, 0.19):
        m.box((0.016, 0.026, 0.20), (x, MOUTH[1] - 0.002, 0.515), uv=IRON)
    m.tube([(-0.395, 0.86, 0.17), (-0.43, 0.86, 0.20), (-0.445, 0.875, 0.21)], [0.008, 0.008, 0.007], 6, IRON)
    return m, 30


def pear(y, thick, long=0.46, wide=0.15, n=12):
    """The outline of one board of the bellows. The nozzle is at -x."""
    out = []
    for k in range(2 * n):
        t = k / n * math.pi
        u = 0.5 - 0.5 * math.cos(t)                   # 0 at the nozzle, 1 at the round end, and back
        w = wide * (0.16 + 0.84 * math.sin(math.pi * min(u, 0.999) ** 0.62) ** 0.75) * (1 if k < n else -1)
        if k in (0, n):
            w = 0.0
        out.append(np.array([u * long, y, w]))
    return out


def bellows_board(m, y, up):
    low, high = pear(y, 0), pear(y + 0.020, 0)
    n = len(low)
    faces = [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(k, k + n, (k + 1) % n + n, (k + 1) % n) for k in range(n)]
    v = low + high
    uv = lambda p: (p[0] / 2.6 + 0.1, 0.80 + p[2] * 0.16)
    m.add(v, faces, [tuple(uv(v[i]) for i in f) for f in faces], (0.95, 0.90, 0.85))


def bellows_low():
    """The board that stays still, on two legs. The hinge is at 0, 0, 0 and the round end is at +x."""
    m = Mesh()
    bellows_board(m, -0.075, False)
    for x, z in ((0.12, 0.0), (0.37, 0.09), (0.37, -0.09)):
        pole(m, [(x, -0.075, z), (x * 1.02, -0.38, z * 1.35)], 0.017, 7)
    return m, 35


def bellows_top():
    """The board that you pump, with its handle."""
    m = Mesh()
    bellows_board(m, 0.055, True)
    pole(m, [(0.40, 0.068, 0.0), (0.50, 0.075, 0.0), (0.64, 0.090, 0.0)], [0.016, 0.017, 0.019], 8)
    return m, 35


def bellows_skin():
    """The leather between them. One metre high, so the game can fold it."""
    m = Mesh()
    rings = []
    for i, k in enumerate((0.93, 1.02, 0.90, 1.02, 0.90, 1.02, 0.93)):
        rings.append([np.array([0.02 + (p[0] - 0.02) * (0.98 if k < 1 else 1.01), i / 6, p[2] * k]) for p in pear(0, 0)])
    m.loft(rings, [cu("hide", i / 6) for i in range(7)], [cv("hide", abs(2 * ((j / 24) % 1.0) - 1)) for j in range(25)], (0.52, 0.34, 0.20), caps=False)
    return m, 25


def bellows_iron():
    m = Mesh()
    m.tube([(0.03, -0.010, 0), (-0.05, -0.010, 0), (-0.13, -0.022, 0)], [0.030, 0.022, 0.015], 8, IRON)
    m.box((0.018, 0.14, 0.09), (0.028, -0.010, 0), uv=IRON)
    return m, 40


def tongs():
    """Held like a tool: the handles go round z, the jaws are at -z."""
    m = Mesh()
    for s in (-1, 1):
        m.tube([(s * 0.026, 0, 0.12), (s * 0.020, 0, 0.0), (s * 0.011, 0, -0.16), (-s * 0.004, 0.004 * s, -0.255), (-s * 0.026, 0, -0.33), (-s * 0.030, 0, -0.40), (-s * 0.014, 0, -0.475)],
               [0.0085, 0.0085, 0.0090, 0.0110, 0.0095, 0.0085, 0.0075], 6, IRON)
    m.tube([(0, -0.012, -0.245), (0, 0.014, -0.245)], 0.012, 8, IRON)
    return m, 50


# ---------------------------------------------------------------- workbench

TOP = 0.86


def bench_wood():
    m, rng = Mesh(), random.Random(12)
    for x in (-0.57, 0.57):
        for z in (-0.66, -0.16):
            pole(m, [(x * 1.03, 0.0, z * 1.005), (x, 0.42, z), (x * 0.99, TOP - 0.05, z)], [0.044, 0.041, 0.040], 9)
    z = -0.72
    items = []
    for wide in (0.16, 0.14, 0.17, 0.15):
        items.append((1.36, wide - 0.006, 0.046, np.eye(3), (0, TOP - 0.023, z + wide / 2)))
        z += wide
    items += [(1.22, 0.10, 0.034, rot("x", 90), (0, TOP - 0.10, -0.125)), (1.22, 0.10, 0.034, rot("x", 90), (0, TOP - 0.10, -0.695)),
              (0.52, 0.10, 0.034, rot("y", 90) @ rot("x", 90), (0.60, TOP - 0.10, -0.41)), (0.52, 0.10, 0.034, rot("y", 90) @ rot("x", 90), (-0.60, TOP - 0.10, -0.41)),
              (1.18, 0.17, 0.028, np.eye(3), (0, 0.235, -0.30)), (1.18, 0.17, 0.028, np.eye(3), (0, 0.235, -0.50)),
              (1.30, 0.15, 0.026, rot("x", 90), (0, TOP + 0.16, -0.715))]   # the last one is where the tools hang
    for x in (-0.55, 0.55):
        items.append((0.30, 0.055, 0.026, rot("z", 90) @ rot("x", 90), (x, TOP + 0.09, -0.735)))
    boards(m, items, rng)
    return m, 30


def bench_iron():
    """A bit of old rail to hammer on, and the nails the tools hang from. The rail is in the middle, its top at 0.965."""
    m = Mesh()
    prof = [(-0.048, 0.0), (0.048, 0.0), (0.048, 0.012), (0.012, 0.026), (0.012, 0.062), (0.036, 0.074), (0.036, 0.100), (0.030, 0.106), (-0.030, 0.106), (-0.036, 0.100), (-0.036, 0.074), (-0.012, 0.062), (-0.012, 0.026), (-0.048, 0.012)]
    rings = [[np.array([x, TOP + y, z - 0.36]) for z, y in prof] for x in (-0.17, 0.17)]
    d = np.cumsum([0] + [math.dist(prof[i], prof[(i + 1) % len(prof)]) for i in range(len(prof))])
    m.loft(rings, [0.1, 0.1 + 0.34 * IRON], [float(x) * IRON for x in d], (1.05, 1.05, 1.1))
    for x in (-0.50, -0.44, 0.10, 0.36):
        bar(m, (x, TOP + 0.175, -0.70), (x, TOP + 0.185, -0.655), 0.005, 5)
    return m, 25


# ---------------------------------------------------------------- loom

LOOM = (0.60, 0.42, 1.34)   # how wide the cloth is, where it starts and where the threads end


def loom_wood():
    m, rng = Mesh(), random.Random(21)
    for x in (-0.46, 0.46):
        pole(m, [(x * 1.02, 0.0, -0.47), (x, 0.75, -0.50), (x, 1.50, -0.53)], [0.036, 0.034, 0.031], 9)
        pole(m, [(x * 1.02, 0.03, -0.74), (x * 1.01, 0.05, -0.45), (x, 0.03, -0.02)], [0.030, 0.032, 0.029], 8)
        pole(m, [(x * 1.01, 0.62, -0.50), (x * 1.02, 0.05, -0.12)], 0.020, 7)
    pole(m, [(-0.58, 1.40, -0.525), (0.0, 1.41, -0.525), (0.59, 1.395, -0.525)], [0.030, 0.032, 0.029], 9)   # the threads hang from this one
    pole(m, [(-0.52, 0.34, -0.485), (0.52, 0.345, -0.485)], 0.030, 9)                                          # and the cloth is wound on this one
    boards(m, [(0.98, 0.07, 0.026, rot("x", 90), (0, 0.165, -0.46))], rng)
    for s in (-1, 1):   # pegs to turn the roll with
        pole(m, [(s * 0.525, 0.30, -0.445), (s * 0.525, 0.39, -0.525)], 0.010, 6)
    return m, 40


def loom_rope():
    m = Mesh()
    for x in (-0.46, 0.46):
        lash(m, (x, 1.405, -0.525), (1, 0, 0), 0.040, 5, 0.0075)
        lash(m, (x, 0.343, -0.487), (1, 0, 0), 0.040, 4, 0.0075)
        lash(m, (x, 0.60, -0.497), (0, 1, 0), 0.042, 4, 0.0070)
    return m, 100


def loom_threads():
    """The threads that run up and down, in two layers."""
    m = Mesh()
    w, low, top = LOOM
    n = 26
    for i in range(n):
        x = -w / 2 + w * (i + 0.5) / n
        s = 1 if i % 2 else -1
        m.tube([(x, low - 0.08, -0.452), (x, (low + top) / 2 + 0.1, -0.476 + s * 0.012), (x, top + 0.03, -0.494), (x, top + 0.09, -0.530)], 0.0030, 4, 6.0, caps=False)
    return m, 80


def loom_cloth():
    """New cloth, one metre high so that the game can let it grow. Its foot is at 0, 0, 0."""
    m = Mesh()
    w, d = 0.60, 0.004
    cream = (0.96, 0.90, 0.74)
    n = 4
    for i in range(n):
        a, b = i / n, (i + 1) / n
        for s in (1, -1):
            q = [(-w / 2, a, s * d), (w / 2, a, s * d), (w / 2, b, s * d), (-w / 2, b, s * d)]
            uv = [(cu("weave", 0), cv("weave", 0)), (cu("weave", 1), cv("weave", 0)), (cu("weave", 1), cv("weave", 1)), (cu("weave", 0), cv("weave", 1))]
            if s < 0:
                q, uv = q[::-1], uv[::-1]
            m.add(q, [(0, 1, 2, 3)], [tuple(uv)], cream)
    return m, 20


def loom_beater():
    """The comb that knocks each new row down. Its middle is at 0, 0, 0."""
    m, rng = Mesh(), random.Random(4)
    pole(m, [(-0.40, 0.028, 0.012), (0.0, 0.030, 0.012), (0.40, 0.028, 0.012)], [0.018, 0.019, 0.018], 8)
    for i in range(16):
        x = -0.30 + 0.60 * (i + 0.5) / 16
        m.box((0.008, 0.060, 0.007), (x, -0.008, 0.012), uv=1.0, color=(0.92, 0.88, 0.80))
    return m, 40


def loom_twist():
    """A rope as it is twisted, from its left end."""
    m = Mesh()
    m.tube([(x, 0.004 * math.sin(x * 14), 0) for x in np.linspace(0, 0.84, 12)], 0.0135, 7, 6.0)
    return m, 90


def shuttle():
    """A small boat of wood with a spool of twine in it. It lies along x."""
    m = Mesh()
    rings = []
    for x, h, w in ((-0.105, 0.004, 0.004), (-0.080, 0.013, 0.014), (-0.035, 0.018, 0.022), (0.035, 0.018, 0.022), (0.080, 0.013, 0.014), (0.105, 0.004, 0.004)):
        rings.append([np.array([x, h * math.cos(a), w * math.sin(a)]) for a in (2 * math.pi * k / 10 for k in range(10))])
    m.loft(rings, [0.3 + i * 0.05 for i in range(6)], [0.60 + 0.012 * k for k in range(11)], (1.05, 0.95, 0.85))
    return m, 45


def shuttle_twine():
    m = Mesh()
    for i in range(7):
        x = -0.036 + 0.012 * i
        m.tube(ring((x, 0.004, 0), (1, 0.1, 0), 0.0215, 9), 0.0055, 4, 6.0, loop=True)
    return m, 90


# ---------------------------------------------------------------- grindstone

def grind_wood():
    m, rng = Mesh(), random.Random(31)
    for x in (-0.17, 0.17):
        for s in (-1, 1):
            pole(m, [(x * 1.25, 0.0, -0.38 + s * 0.27), (x, 0.64, -0.38 + s * 0.035)], [0.030, 0.026], 8)
        pole(m, [(x * 1.18, 0.24, -0.60), (x * 1.18, 0.24, -0.16)], 0.019, 7)
        m.box((0.07, 0.075, 0.13), (x, 0.655, -0.38), uv=1 / 2.6, uv_at=(0.3, 0.55))
    # a trough of water under the stone
    boards(m, [(0.46, 0.13, 0.022, rot("y", 90), (0, 0.285, -0.38)), (0.46, 0.09, 0.020, rot("y", 90) @ rot("x", 90), (0.062, 0.325, -0.38)), (0.46, 0.09, 0.020, rot("y", 90) @ rot("x", 90), (-0.062, 0.325, -0.38)),
               (0.13, 0.09, 0.020, rot("x", 90), (0, 0.325, -0.155)), (0.13, 0.09, 0.020, rot("x", 90), (0, 0.325, -0.605)), (0.46, 0.06, 0.026, np.eye(3), (0, 0.24, -0.17)), (0.46, 0.06, 0.026, np.eye(3), (0, 0.24, -0.59))], rng)
    return m, 35


def grind_wheel():
    """The stone. It turns round x, and its middle is at 0, 0, 0."""
    m, rng = Mesh(), random.Random(3)
    n, r, w = 26, 0.27, 0.038
    prof = [(0.03, -w), (r - 0.022, -w - 0.003), (r - 0.004, -w + 0.010), (r, 0.0), (r - 0.004, w - 0.010), (r - 0.022, w + 0.003), (0.03, w)]
    rings = [[np.array([x, (q + (rng.uniform(-0.002, 0.002) if q > 0.2 else 0)) * math.cos(a), q * math.sin(a)]) for a in (2 * math.pi * k / n for k in range(n))] for q, x in prof]
    d = np.cumsum([0] + [math.dist(prof[i], prof[i + 1]) for i in range(len(prof) - 1)])
    m.loft(rings, [float(x) * 1.8 for x in d], [k / n * 3 for k in range(n + 1)], (0.80, 0.83, 0.86))
    return m, 40


def grind_iron():
    """The axle, and the crank that turns it."""
    m = Mesh()
    m.tube([(-0.24, 0, 0), (0.27, 0, 0)], 0.014, 8, IRON)
    m.tube([(0.262, 0.0, 0.0), (0.266, -0.090, 0.0), (0.266, -0.150, 0.0)], [0.013, 0.012, 0.012], 7, IRON)
    m.tube([(0.262, -0.146, 0.0), (0.372, -0.146, 0.0)], 0.0105, 7, IRON)
    m.box((0.024, 0.075, 0.075), (0.047, 0, 0), rot("x", 45), uv=IRON)
    m.box((0.024, 0.075, 0.075), (-0.047, 0, 0), rot("x", 10), uv=IRON)
    return m, 40


def barrel_water():
    """The top of the water in the rain barrel, one metre across."""
    m = Mesh()
    lathe(m, [(0.5, 0.0), (0.25, 0.0005), (0.01, 0.001)], 18, uv=0.8, caps=False)
    return m, 40


BENCHES = {f.__name__: f for f in (grill_iron, rack_wood, rack_rope, furnace_clay, furnace_inside, furnace_iron, bellows_low, bellows_top, bellows_skin, bellows_iron, tongs, bench_wood, bench_iron,
                                   loom_wood, loom_rope, loom_threads, loom_cloth, loom_beater, loom_twist, shuttle, shuttle_twine, grind_wood, grind_wheel, grind_iron, barrel_water)}

if __name__ == "__main__":
    build(sys.argv[1], BENCHES, sys.argv[2:])
