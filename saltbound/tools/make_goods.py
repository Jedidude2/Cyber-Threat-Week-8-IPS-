"""Build what the benches use and make: fish and crab for the grill, seaweed for the rack, coal, metal, glass and cloth.

Usage:  python make_goods.py <models folder> [name ...]

Most of it is painted from one sheet, goods.webp (tools/bench_textures.py), and gets its colour from the mesh.
Shapes that only the icons need go in game/workshop/models, which is left out of the finished game.
"""
import math
import os
import random
import sys
import numpy as np
from scipy.spatial import ConvexHull
import bench_textures as B
from meshkit import Mesh, rot, unit
from make_things import pole, ring

PAD = 0.03


def cu(c, u):
    return (B.CELLS[c][0] + PAD + (1 - 2 * PAD) * u) / 4


def cv(c, v):
    return 1 - (B.CELLS[c][1] + PAD + (1 - 2 * PAD) * v) / 4


def skin(m, rings, c, colour=(1, 1, 1), caps=True, u=(0, 1), v=(0, 1), turns=1):
    """Skin a stack of rings with one picture from the sheet. The picture is mirrored half way round, so there is no seam."""
    n, k = len(rings[0]), len(rings) - 1
    us = [cu(c, u[0] + (u[1] - u[0]) * i / k) for i in range(k + 1)]
    vs = [cv(c, v[0] + (v[1] - v[0]) * (1 - abs(2 * ((j * turns / n) % 1.0) - 1))) for j in range(n)]
    vs.append(vs[0])
    if np.ndim(colour) == 2 and len(colour) == k + 1:   # one colour for each ring
        colour = [x for x in colour for _ in range(n)]
    m.loft(rings, us, vs, colour, caps)


def rod(m, path, radius, c="plain", colour=(1, 1, 1), sides=7, squash=None, caps=True):
    """A round bar along a path, painted from the sheet."""
    t = Mesh()
    t.tube(path, radius, sides, 1.0, (0, 1), colour if np.ndim(colour) == 1 else (1, 1, 1), caps)
    n = len(path)
    out = Mesh()
    rings = [t.v[i * sides:(i + 1) * sides] for i in range(n)]
    if squash is not None:
        mid = [np.mean(r, axis=0) for r in rings]
        rings = [[q + (p - q) * np.asarray(squash) for p in r] for r, q in zip(rings, mid)]
    skin(out, rings, c, colour, caps)
    m.merge(out)


def slab(m, size, at=(0, 0, 0), matrix=None, c="plain", colour=(1, 1, 1)):
    """A box with the whole picture on every side."""
    b = Mesh()
    b.box(size, at, matrix, 1.0, colour)
    b.t = [tuple((cu(c, a), cv(c, d)) for a, d in ((0, 0), (1, 0), (1, 1), (0, 1))) for _ in b.t]
    m.merge(b)


def spin(m, profile, c="plain", colour=(1, 1, 1), sides=16, at=(0, 0, 0), caps=True, turns=2):
    """Spin a profile of (radius, height) round the upright axis."""
    rings = [[np.array([at[0] + r * math.cos(a), at[1] + y, at[2] + r * math.sin(a)]) for a in (2 * math.pi * k / sides for k in range(sides))] for r, y in profile]
    skin(m, rings, c, colour, caps, turns=turns)


def hollow(m, profile, c, colour, sides=16):
    """The inside of a bowl. A loft always turns its faces outwards, so turn them back in."""
    part = Mesh()
    spin(part, profile, c, colour, sides, caps=False)
    part.f = [tuple(reversed(f)) for f in part.f]
    part.t = [tuple(reversed(t)) for t in part.t]
    m.merge(part)


# ---------------------------------------------------------------- to eat

def fillet():
    """One side of a fish, skin down, tail at +x."""
    m = Mesh()
    ts = (0, .05, .16, .34, .54, .74, .87, .93, 1.0)
    back = (.018, .032, .040, .041, .035, .024, .013, .021, .037)
    belly = (.010, .030, .046, .048, .038, .024, .012, .020, .035)
    thick = (.008, .021, .028, .029, .024, .016, .009, .005, .003)
    top, under = 8, 6
    rings, cols = [], []
    for t, a, b, h in zip(ts, back, belly, thick):
        r = []
        for j in range(top):
            s = j / (top - 1)
            r.append((t, -a + (a + b) * s, 0.003 + h * math.sin(math.pi * min(max(s, 0.0), 1.0) ** 0.86) ** 0.6))
            red = (1.0, 0.63 + 0.17 * s, 0.55 + 0.18 * s)
            cols.append((0.46, 0.53, 0.60) if t > 0.9 else red)
        for j in range(under):
            s = 1 - (j + 1) / (under + 1)
            r.append((t, -a + (a + b) * s, 0.0))
            cols.append((0.62, 0.72, 0.80) if t < 0.9 else (0.42, 0.50, 0.58))
        rings.append([np.array([(x - 0.5) * 0.215 + (0.012 * abs(z) / 0.036 if x == 1.0 else 0), y, z]) for x, z, y in r])
    vs = [cv("flesh", j / (top - 1)) for j in range(top)] + [cv("skin", (j + 1) / (under + 1)) for j in range(under)] + [cv("skin", 1)]
    m.loft(rings, [cu("flesh", t) for t in ts], vs, cols)
    return m, 50


def claw():
    """A crab's claw with the two joints behind it."""
    m = Mesh()
    top, tip = (0.44, 0.52, 0.50), (0.16, 0.15, 0.16)
    flat = (1, 1, 0.66)
    rod(m, [(-0.024, 0, 0), (-0.012, 0.002, 0), (0.012, 0.004, 0), (0.040, 0.004, 0), (0.060, 0.000, 0)], [0.011, 0.021, 0.030, 0.030, 0.021], "shell", top, 10, flat)
    rod(m, [(0.046, -0.012, 0), (0.074, -0.022, 0), (0.104, -0.018, 0), (0.124, -0.004, 0)], [0.0155, 0.0130, 0.0085, 0.0015], "shell", [top, top, (0.36, 0.40, 0.40), tip], 8, flat)
    rod(m, [(0.040, 0.020, 0), (0.066, 0.038, 0), (0.100, 0.036, 0), (0.122, 0.018, 0)], [0.0140, 0.0125, 0.0080, 0.0015], "shell", [top, top, (0.36, 0.40, 0.40), tip], 8, flat)
    rod(m, [(-0.020, 0, 0), (-0.034, -0.004, 0), (-0.052, -0.010, 0), (-0.062, -0.012, 0)], [0.009, 0.0140, 0.0135, 0.008], "shell", top, 8, flat)
    rod(m, [(-0.058, -0.012, 0), (-0.070, -0.004, 0), (-0.086, 0.010, 0), (-0.094, 0.018, 0)], [0.0085, 0.0125, 0.0115, 0.0075], "shell", [top, top, top, (0.95, 0.88, 0.80)], 8, flat)
    for x, y in ((0.000, 0.033), (0.018, 0.037), (0.034, 0.036)):   # spines along the top
        rod(m, [(x, y - 0.006, 0), (x + 0.004, y + 0.006, 0)], [0.006, 0.001], "shell", top, 5)
    m.v = [np.array([p[0], p[2] + 0.020, -p[1]]) for p in m.v]   # lay it on its side, ready for the grill
    return m, 50


def blades(seed, count, long, wide, wavy, colours):
    """Seaweed hung up by its foot, blades down."""
    rng = random.Random(seed)
    m = Mesh()
    for i in range(count):
        a = 2 * math.pi * i / count + rng.uniform(-0.3, 0.3)
        out = np.array([math.cos(a), 0, math.sin(a)])
        side = np.array([-math.sin(a), 0, math.cos(a)])
        ln, w0 = long * rng.uniform(0.78, 1.05), wide * rng.uniform(0.85, 1.12)
        ph, n = rng.uniform(0, 6), 9
        c = colours[i % len(colours)]
        rings = []
        for k in range(n + 1):
            t = k / n
            at = out * (0.010 + 0.050 * math.sin(t * 2.4) + wavy * 0.5 * math.sin(t * 9 + ph)) + side * wavy * math.sin(t * 6 + ph) + np.array([0, -ln * t, 0])
            w = w0 * (0.14 + 0.86 * math.sin(math.pi * min(0.06 + t * 0.90, 1.0)) ** 0.6)
            curl = wavy * 1.1 * math.sin(t * 14 + ph)
            l, r = at - side * w + out * curl, at + side * w - out * curl
            q = out * 0.0016
            rings.append([l, at - side * w * 0.35 + q, at + side * w * 0.35 + q, r, at + side * w * 0.35 - q, at - side * w * 0.35 - q])
        us = [cu("weed", k / n) for k in range(n + 1)]
        m.loft(rings, us, [cv("weed", x) for x in (0, 0.33, 0.67, 1, 0.67, 0.33, 0)], c)
    rod(m, [(0, 0.030, 0), (0.002, 0.0, 0), (0, -0.035, 0)], [0.006, 0.012, 0.014], "weed", colours[0], 7)
    return m


def weed():
    m = blades(4, 6, 0.40, 0.024, 0.010, [(0.44, 0.56, 0.17), (0.36, 0.49, 0.15), (0.50, 0.58, 0.20)])
    return m, 70


def weed_dry():
    m = blades(9, 6, 0.33, 0.016, 0.014, [(0.33, 0.31, 0.13), (0.25, 0.26, 0.11), (0.40, 0.35, 0.16)])
    return m, 40


def ball(m, at, r, c, colour, squash=(1, 1, 1), sides=12, rows=8):
    rings = [[np.asarray(at, float) + r * np.array(squash) * np.array([math.sin(p) * math.cos(q), math.cos(p), math.sin(p) * math.sin(q)])
              for q in np.linspace(0, 2 * math.pi, sides, endpoint=False)] for p in np.linspace(0.14, math.pi - 0.14, rows)]
    skin(m, rings, c, colour)


def coconut():
    """A whole one."""
    m = Mesh()
    ball(m, (0, 0, 0), 0.068, "husk", (0.60, 0.40, 0.23), (1, 1.12, 1), 14, 9)
    for a in (0, 2.1, 4.2):   # the three eyes on its end
        ball(m, (0.016 * math.cos(a), 0.0735, 0.016 * math.sin(a)), 0.0075, "coal", (0.55, 0.36, 0.25), (1, 0.4, 1), 7, 4)
    return m, 60


SHELL_LOW = -0.052


def half_shell(m, meat=True):
    """Half a coconut shell, open side up. Also a very good bowl."""
    brown, white, inside = (0.55, 0.36, 0.21), (1.0, 0.99, 0.95), (0.42, 0.28, 0.18)
    r = 0.072
    outer = [(r * math.sin(p), -r * 1.02 * math.cos(p)) for p in np.linspace(0.02, math.pi / 2 - 0.02, 8)]
    spin(m, outer, "husk", brown, 16, caps=False)
    spin(m, [(r - 0.001, 0.0), (r - 0.0045, 0.003), (r - 0.007, 0.0)], "plain", (0.40, 0.26, 0.16), 16, caps=False)
    if meat:
        hollow(m, [(0.0655, 0.001), (0.0630, 0.0025), (0.0530, -0.002), (0.0440, -0.022), (0.0250, -0.038), (0.001, -0.043)], "meat", white)
    else:
        hollow(m, [(0.0660, 0.001), (0.0600, -0.020), (0.0400, -0.048), (0.001, -0.058)], "plain", inside)


def coconut_half():
    m = Mesh()
    half_shell(m)
    return m, 60


def bowl():
    m = Mesh()
    half_shell(m, False)
    return m, 60


def broth(m, r, y, sides=18):
    """The top of a stew."""
    c, n = [np.array([0, y, 0])], sides
    c += [np.array([r * math.cos(a), y, r * math.sin(a)]) for a in (-2 * math.pi * k / n for k in range(n))]
    uv = lambda p: (cu("broth", 0.5 + 0.5 * p[0] / r), cv("broth", 0.5 + 0.5 * p[2] / r))
    faces = [(0, 1 + k, 1 + (k + 1) % n) for k in range(n)]
    m.add(c, faces, [tuple(uv(c[i]) for i in f) for f in faces], (1, 1, 1))


def lump(seed, size, stretch=(1, 1, 1)):
    """A broken chunk with flat sides."""
    rng = np.random.default_rng(seed)
    p = rng.standard_normal((13, 3))
    p = p / np.linalg.norm(p, axis=1)[:, None] * rng.uniform(0.78, 1.0, (13, 1)) * size * np.asarray(stretch)
    hull = ConvexHull(p)
    m = Mesh()
    for tri, eq in zip(hull.simplices, hull.equations):
        a, b, c = p[tri]
        if np.dot(np.cross(b - a, c - a), eq[:3]) < 0:
            b, c = c, b
        yield_uv = [(q[0] + q[1] * 0.6, q[2] + q[1] * 0.6) for q in (a, b, c)]
        m.add([a, b, c], [(0, 1, 2)], [yield_uv])
    return m


def on_sheet(m, c, scale, seed=0):
    """Fits loose coordinates in metres onto one picture. They are folded back at its edges."""
    fold = lambda x: 1 - abs(((x * scale + 0.13 * seed) % 2.0) - 1)
    m.t = [tuple((cu(c, fold(a)), cv(c, fold(b))) for a, b in f) for f in m.t]
    return m


def chunks(m, places, c, colour, scale=9.0, stretch=(1, 0.75, 1.1)):
    for i, (x, y, z, size) in enumerate(places):
        one = on_sheet(lump(i * 7 + 3, size, stretch), c, scale, i)
        m.merge(one, rot("y", i * 67) @ rot("x", (i * 31) % 40 - 20), (x, y, z), colour if np.ndim(colour) == 1 else colour[i % len(colour)])


def stew_top():
    """What floats in a bowl of stew: the soup, two bits of fish, coconut and a green leaf."""
    m = Mesh()
    broth(m, 0.062, -0.010)
    chunks(m, [(-0.020, -0.006, 0.012, 0.022), (0.022, -0.007, -0.016, 0.019), (0.026, -0.008, 0.024, 0.013)], "meat", [(1.0, 0.86, 0.70), (0.98, 0.80, 0.62), (1, 1, 0.96)], 9.0, (1.2, 0.6, 1.0))
    rod(m, [(-0.046, -0.006, -0.018), (-0.020, 0.002, -0.026), (0.006, -0.003, -0.044)], [0.005, 0.013, 0.003], "weed", (0.55, 0.74, 0.22), 6, (1, 0.4, 1))
    rod(m, [(0.004, -0.006, 0.040), (-0.012, 0.000, 0.047), (-0.034, -0.004, 0.040)], [0.003, 0.009, 0.003], "weed", (0.62, 0.78, 0.26), 6, (1, 0.4, 1))
    return m, 40


def pot_soup():
    """The same for the pot. One metre across, so that the game can fit it."""
    m = Mesh()
    broth(m, 0.115, 0.0, 22)
    chunks(m, [(-0.040, 0.000, 0.026, 0.028), (0.046, -0.002, -0.030, 0.025), (0.040, -0.002, 0.050, 0.018), (-0.050, -0.002, -0.044, 0.020)], "meat",
           [(1.0, 0.86, 0.70), (0.98, 0.80, 0.62), (1, 1, 0.96), (1.0, 0.86, 0.70)], 9.0, (1.2, 0.6, 1.0))
    for a in (0.5, 2.6, 4.4):
        x, z = 0.075 * math.cos(a), 0.075 * math.sin(a)
        rod(m, [(x - 0.02, 0.002, z - 0.01), (x, 0.007, z), (x + 0.018, 0.003, z + 0.012)], [0.004, 0.010, 0.002], "weed", (0.55, 0.74, 0.22), 6, (1, 0.4, 1))
    return m, 40


# ---------------------------------------------------------------- stuff

def coals():
    """A bed of charcoal, 44 cm across, for the grill and the furnace."""
    m, rng, spots = Mesh(), random.Random(5), []
    for i in range(24):
        a, r = i * 2.4, 0.205 * math.sqrt((i + 0.5) / 24)
        spots.append((r * math.cos(a), 0.022 + 0.030 * (1 - r / 0.22) + rng.uniform(-0.006, 0.010), r * math.sin(a), rng.uniform(0.034, 0.050)))
    chunks(m, spots, "coal", (1, 1, 1), 8.0, (1.15, 0.80, 0.95))
    return m, 25


def one_coal():
    m = Mesh()
    chunks(m, [(0, 0.022, 0, 0.046)], "coal", (1, 1, 1), 8.0, (1.5, 0.7, 0.8))
    return m, 25


def split_log():
    """A short bit of timber for the fire, 34 cm long, along x."""
    m = Mesh()
    pole(m, [(-0.17, 0, 0), (-0.05, 0.004, 0.003), (0.17, 0.002, -0.002)], [0.030, 0.034, 0.029], 7)
    return m, 30


def bar():
    """Metal as it comes out of the mould."""
    m = Mesh()
    rings = []
    for x, z, y in ((0.076, 0.026, 0.0), (0.081, 0.031, 0.004), (0.072, 0.023, 0.034), (0.067, 0.018, 0.037)):
        q, edge = [], 0.006
        for sx, sz in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
            pair = [(sx * x, sz * (z - edge)), (sx * (x - edge), sz * z)]
            q += pair if sx * sz > 0 else pair[::-1]
        rings.append([np.array([a, y, b]) for a, b in q])
    skin(m, rings, "steel", (1, 1, 1), True, (0.1, 0.5), (0.05, 0.95))
    return m, 25


def pane():
    m = Mesh()
    slab(m, (0.30, 0.24, 0.010), (0, 0.12, 0), None, "glint", (0.60, 0.93, 0.90))
    return m, 20


def cloth_roll():
    """A bolt of new cloth, 60 cm wide. It lies along x."""
    m = Mesh()
    cream = (0.93, 0.87, 0.71)
    rings = [[np.array([x, r * math.cos(a), r * math.sin(a)]) for a in np.linspace(0, 2 * math.pi, 14, endpoint=False)]
             for x, r in ((-0.30, 0.040), (-0.298, 0.055), (0.0, 0.057), (0.298, 0.055), (0.30, 0.040))]
    skin(m, rings, "weave", cream, True, (0, 1), (0, 1))
    return m, 40


def heap_of_sand():
    m, rng = Mesh(), random.Random(3)
    rings, cols = [], []
    for r, y, tone in ((0.150, 0.0, 0.80), (0.135, 0.014, 0.88), (0.105, 0.040, 0.95), (0.072, 0.072, 1.0), (0.040, 0.096, 1.04), (0.012, 0.106, 1.06)):
        rings.append([np.array([r * math.cos(a) * rng.uniform(0.94, 1.06), y + rng.uniform(-0.003, 0.003), r * math.sin(a) * rng.uniform(0.94, 1.06)]) for a in np.linspace(0, 2 * math.pi, 15, endpoint=False)])
        cols.append((0.96 * tone, 0.80 * tone, 0.50 * tone))
    skin(m, rings, "sand", cols, True, (0, 1), (0, 1), 2)
    return m, 50


# ---------------------------------------------------------------- shapes for the icons only

def icon_folded(m, w, d, thick, y, colour, turn=0.0):
    """One fold of cloth: a flat pillow with a round front."""
    part, rings = Mesh(), []
    for i in range(6):
        t = i / 5
        s = 0.94 + 0.06 * math.sin(math.pi * t)
        r = []
        for k in range(14):
            a = 2 * math.pi * k / 14
            c, q = math.cos(a), math.sin(a)
            f = (abs(c) ** 5 + abs(q) ** 5) ** (-1 / 5)
            r.append(np.array([(t - 0.5) * w, thick / 2 * q * f * s + 0.002 * math.sin(t * 9 + k), d / 2 * c * f * s]))
        rings.append(r)
    skin(part, rings, "weave", colour)
    m.merge(part, rot("y", turn), (0, y, 0))


def icon_cloth():
    m = Mesh()
    for i, (c, t) in enumerate((((0.86, 0.79, 0.62), 2), ((0.95, 0.89, 0.73), -2), ((0.90, 0.83, 0.67), 1), ((0.98, 0.93, 0.80), -5))):
        icon_folded(m, 0.36, 0.26, 0.046, 0.024 + 0.046 * i, c, t)
    return m, 60


def icon_glass():
    m = Mesh()
    slab(m, (0.34, 0.40, 0.014), (0.06, 0.20, -0.05), rot("y", 10) @ rot("z", -7), "glint", (0.60, 0.95, 0.92))
    slab(m, (0.30, 0.26, 0.014), (-0.08, 0.13, 0.07), rot("y", -8) @ rot("z", 9), "glint", (0.50, 0.88, 0.90))
    return m, 20


def icon_wires():
    m = Mesh()
    rng = random.Random(7)
    for i, c in enumerate(((0.86, 0.20, 0.15), (0.16, 0.36, 0.74), (0.96, 0.74, 0.16))):
        path = []
        for k in range(46):
            a = k * 2 * math.pi / 18 + i * 2.1
            r = 0.125 + 0.014 * math.sin(k * 0.5 + i * 2) + 0.012 * i
            path.append((r * math.cos(a), 0.016 + 0.018 * i + 0.012 * math.sin(k * 0.8 + i), r * math.sin(a)))
        end = np.array(path[-1])
        out = unit([-math.sin(45 * 2 * math.pi / 18 + i * 2.1), 0.12, math.cos(45 * 2 * math.pi / 18 + i * 2.1)])
        path += [tuple(end + out * d + np.array([0, 0.01 * d, 0])) for d in (0.03, 0.07, 0.10)]
        rod(m, path, 0.0125, "plain", c, 7)
        tip = np.array(path[-1])
        rod(m, [tip, tip + out * 0.045], [0.0065, 0.0055], "steel", (1.0, 0.58, 0.28), 6)
    return m, 60


def icon_twine():
    """A ball of twine with its end hanging out."""
    m, rng = Mesh(), random.Random(6)
    path, n = [], 15
    for k in range(36):
        tilt = rot("y", k * 47) @ rot("x", 25 + (k * 71) % 130)
        for j in range(n):
            a = 2 * math.pi * j / n
            r = 0.098 + 0.004 * math.sin(k * 1.7)
            path.append(tilt @ np.array([r * math.cos(a), 0.018 * math.sin(k), r * math.sin(a)]))
    m.tube(path, 0.0098, 5, 7.0)
    m.tube([(0.06, -0.080, 0.06), (0.10, -0.099, 0.09), (0.15, -0.100, 0.07), (0.20, -0.099, 0.11)], 0.0098, 6, 7.0)
    return m, 80


def icon_leaf():
    """One leaf of a palm, for the palm paint. See palm_crown in make_meshes.py for the colours."""
    m, rng = Mesh(), random.Random(2)
    n = 10
    pts = [np.array([-0.5 + k / n, 0.10 * math.sin(k / n * 2.6), 0.10 * (k / n) ** 2]) for k in range(n + 1)]
    m.loft([[p + np.array(q) * 0.017 * (1.15 - k / n) for q in ((0, 0, 1), (0, 1, 0), (0, 0, -1), (0, -1, 0))] for k, p in enumerate(pts)],
           [0.45] * (n + 1), [0.44, 0.47, 0.5, 0.53, 0.56], [(1.1, 0.45, 0)] * (4 * (n + 1)))
    for j in range(15):
        s = 0.14 + 0.86 * (j + 0.5) / 15
        a = min(int(s * n), n - 1)
        w = s * n - a
        q, d = pts[a] * (1 - w) + pts[a + 1] * w, unit(pts[a + 1] - pts[a])
        size = 0.42 * math.sin(math.pi * min(0.20 + 0.78 * s, 0.98)) ** 0.7
        for sg in (-1, 1):
            ang = math.radians(60 - 34 * s)
            out = unit(np.array([0, 0, sg]) * math.sin(ang) + d * math.cos(ang) + np.array([0, 0.14, 0]))
            flat = unit(np.cross(out, [0, 1, 0]) * sg) * 0.026
            b1, b2 = q + out * size * 0.45, q + out * size * 0.97 + np.array([0, -size * 0.12, 0])
            shade = rng.uniform(0.92, 1.12)
            m.add([q - flat * 0.5, q + flat * 0.5, b1 + flat, b1 - flat, b2], [(0, 1, 2, 3), (3, 2, 4)], [((0, 0.2), (0, 0.8), (0.45, 1), (0.45, 0)), ((0.45, 0), (0.45, 1), (1, 0.5))], (shade, rng.uniform(0, 0.12), 0))
    return m, 60


def icon_charcoal():
    m = Mesh()
    chunks(m, [(-0.085, 0.045, 0.02, 0.085), (0.085, 0.045, 0.03, 0.088), (0.0, 0.042, -0.095, 0.080), (0.005, 0.040, 0.115, 0.072), (0.0, 0.125, 0.01, 0.084)], "coal", (1.35, 1.35, 1.45), 5.0, (1.15, 0.85, 1.0))
    return m, 25


def icon_metal():
    m, one = Mesh(), bar()[0]
    for x, y, z, t in ((0.0, 0, -0.042, 0), (0.008, 0, 0.042, 2), (0.0, 0.0375, 0.0, -7)):
        m.merge(one, rot("y", t), (x, y, z))
    return m, 25


def icon_rubber():
    """Strips cut from an old tyre."""
    m = Mesh()

    def strip(r, a0, a1, wide, at, turn, shade):
        part, rings, n = Mesh(), [], 9
        for k in range(n + 1):
            a = math.radians(a0 + (a1 - a0) * k / n)
            rings.append([np.array([q * math.cos(a), q * math.sin(a), z]) for q, z in ((r, -wide), (r, wide), (r - 0.012, wide), (r - 0.012, -wide))])
        us = [cu("tread", k / n) for k in range(n + 1)]
        part.loft(rings, us, [cv("tread", 0.0), cv("tread", 1.0), cv("tread", 0.98), cv("tread", 0.90), cv("tread", 0.88)], (shade, shade, shade * 1.06))
        m.merge(part, rot("y", turn), at)
    strip(0.20, 25, 155, 0.050, (0.02, -0.10, -0.075), 8, 0.62)
    strip(0.19, 32, 148, 0.050, (-0.02, -0.105, 0.055), -14, 0.72)
    return m, 30


def icon_bandage():
    m = Mesh()
    white = (0.98, 0.96, 0.90)
    for r, x in ((0.078, 0.052), (0.060, 0.056), (0.040, 0.054), (0.022, 0.057)):   # the end of the roll shows its layers
        rings = [[np.array([sx * x, q * math.cos(a), q * math.sin(a)]) for a in np.linspace(0, 2 * math.pi, 20, endpoint=False)] for sx, q in ((-1, r - 0.007), (-1, r), (1, r), (1, r - 0.007))]
        skin(m, rings, "weave", white if r > 0.03 else (0.80, 0.76, 0.66))
    n = 8
    rings = []
    for k in range(n + 1):
        t = k / n
        z, y = 0.02 + 0.20 * t, -0.0775 + 0.012 * math.sin(t * 5)
        rings.append([np.array([x, y + h, z]) for x, h in ((-0.052, -0.003), (0.052, -0.003), (0.052, 0.003), (-0.052, 0.003))])
    skin(m, rings, "weave", white)
    return m, 50


def icon_lift_bag():
    """An open bag of bright cloth that holds air, with the ropes that carry the load."""
    m = Mesh()
    gold, dark = (1.0, 0.66, 0.13), (0.16, 0.19, 0.24)
    prof = [(0.030, 0.525), (0.095, 0.505), (0.155, 0.455), (0.190, 0.380), (0.190, 0.300), (0.160, 0.215), (0.110, 0.140), (0.086, 0.110), (0.080, 0.104)]
    spin(m, prof, "weave", [gold, gold, gold, gold, dark, gold, gold, dark, dark], 16, turns=4)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        d = np.array([math.cos(a), 0, math.sin(a)])
        rod(m, [d * 0.192 + [0, 0.40, 0], d * 0.196 + [0, 0.31, 0], d * 0.166 + [0, 0.215, 0], d * 0.115 + [0, 0.14, 0], d * 0.050 + [0, 0.05, 0], [0, -0.010, 0]], 0.0105, "plain", (0.93, 0.90, 0.80), 6)
    rod(m, [np.array([0.030 * math.sin(a), -0.042 + 0.030 * math.cos(a), 0]) for a in np.linspace(0, 5.6, 12)], 0.010, "steel", (0.95, 0.95, 1.0), 7)
    return m, 45


def icon_food():
    """A whole fish on a stick, for the hunger meter."""
    m = Mesh()
    zs = (-0.200, -0.185, -0.150, -0.095, -0.030, 0.045, 0.110, 0.160, 0.185)
    tall = (0.012, 0.030, 0.052, 0.074, 0.082, 0.070, 0.044, 0.022, 0.018)
    wide = (0.010, 0.022, 0.032, 0.040, 0.041, 0.034, 0.022, 0.012, 0.008)
    rings = [[np.array([x, h * math.cos(a), w * math.sin(a)]) for a in np.linspace(0, 2 * math.pi, 14, endpoint=False)] for x, h, w in zip(zs, tall, wide)]
    skin(m, rings, "skin", (0.98, 0.98, 0.98))

    def fin(points, colour=(0.80, 0.78, 0.74)):
        a = [np.array([x, y, 0.006]) for x, y in points]
        b = [np.array([x, y, -0.006]) for x, y in points]
        n = len(points)
        faces = [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(k, k + n, (k + 1) % n + n, (k + 1) % n) for k in range(n)]
        uv = lambda p: (cu("skin", min(max((p[0] + 0.25) / 0.6, 0), 1)), cv("skin", 0.3 + p[1]))
        v = a + b
        if np.cross(a[1] - a[0], a[2] - a[1])[2] < 0:
            faces = [tuple(reversed(f)) for f in faces]
        m.add(v, faces, [tuple(uv(v[i]) for i in f) for f in faces], colour)
    fin([(0.165, 0.0), (0.265, 0.082), (0.238, 0.0), (0.265, -0.082)])
    fin([(-0.075, 0.070), (-0.030, 0.128), (0.060, 0.098), (0.085, 0.052)])
    fin([(0.075, -0.056), (0.020, -0.070), (0.055, -0.108)])
    ball(m, (-0.150, 0.016, 0.030), 0.0145, "plain", (1.35, 1.30, 1.20), (1, 1, 0.7), 10, 6)
    ball(m, (-0.151, 0.016, 0.040), 0.0068, "coal", (0.2, 0.2, 0.2), (1, 1, 0.6), 8, 5)
    return m, 50


def icon_stick():
    m = Mesh()
    pole(m, [(-0.33, 0.004, 0), (-0.10, 0, 0), (0.12, 0.004, 0), (0.36, 0, 0)], [0.004, 0.013, 0.014, 0.014], 7)
    return m, 40


GOODS = {"fillet": fillet, "claw": claw, "weed": weed, "weed_dry": weed_dry, "coconut": coconut, "coconut_half": coconut_half, "bowl": bowl, "stew_top": stew_top,
         "pot_soup": pot_soup, "coals": coals, "one_coal": one_coal, "split_log": split_log, "bar": bar, "pane": pane, "cloth_roll": cloth_roll, "heap_of_sand": heap_of_sand}
ICONS = {"icon_cloth": icon_cloth, "icon_glass": icon_glass, "icon_wires": icon_wires, "icon_twine": icon_twine, "icon_leaf": icon_leaf, "icon_charcoal": icon_charcoal,
         "icon_metal": icon_metal, "icon_rubber": icon_rubber, "icon_bandage": icon_bandage, "icon_lift_bag": icon_lift_bag, "icon_food": icon_food, "icon_stick": icon_stick}


def build(folder, shapes, names):
    os.makedirs(folder, exist_ok=True)
    for name in shapes:
        if not names or name in names:
            mesh, smooth = shapes[name]()
            path = os.path.join(folder, name + ".obj")
            print("%s: %d tris, %d KB" % (name, mesh.save(path, smooth), os.path.getsize(path) // 1024))


if __name__ == "__main__":
    models, *names = sys.argv[1:]
    build(models, GOODS, names)
    build(os.path.join(models, "..", "..", "workshop", "models"), ICONS, names)
