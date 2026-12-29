"""Build the meshes for fishing: the rod and its reel, the float, the hook and the bait, the tub and the live well.

Usage:  python make_fishing.py <models folder> [name ...]

One file for each material a thing is made of. game/workshop/build/fishing.gd puts them together.
The rod lies along z with the tip at -z, and the right hand closes round it at 0, 0, 0. shaders/rod.gdshaderinc bends it
from BEND_FROM onwards, so scripts/rod_tool.gd has the same two numbers.
"""
import math
import os
import random
import sys
import numpy as np
from meshkit import Mesh, rot
from make_things import boards, lash, ring

BEND_FROM = -0.45   # where the thin part of the rod starts
LONG = 1.65         # and how long it is
REEL = (0.0, 0.066, -0.155)   # the middle of the spool
RINGS = (0.10, 0.34, 0.57, 0.79, 1.0)   # where the line is held, as a part of LONG

BAMBOO, NODE, THREAD, LINE = (0.80, 0.62, 0.32), (0.40, 0.26, 0.12), (0.66, 0.12, 0.08), (0.86, 0.88, 0.82)


def rod_radius(z):
    """The rod is thickest at the hand and gets thinner all the way to the tip."""
    e = max(0.0, (BEND_FROM - z) / LONG)
    return 0.0135 if z > -0.40 else 0.0128 - 0.0096 * min(e, 1.0) ** 0.85


def ring_at(e):
    """Where the line goes through a ring, and how wide the ring is."""
    z = BEND_FROM - LONG * e
    wide = 0.0150 - 0.0095 * e
    return np.array([0.0, rod_radius(z) + wide + 0.003, z]), wide


def rod_blank():
    """A bamboo pole with red thread round it, and the line from the reel to the tip."""
    m = Mesh()
    nodes = [0.20, -0.32, -0.60, -0.90, -1.19, -1.46, -1.71, -1.93]
    zs = sorted(set([round(z, 4) for z in np.linspace(0.31, BEND_FROM - LONG, 40)] + [n + d for n in nodes for d in (-0.008, 0.0, 0.008)]), reverse=True)
    path, rad, tone = [], [], []
    for z in zs:
        near = min(abs(z - n) for n in nodes)
        path.append((0.0, 0.0, z))
        rad.append(rod_radius(z) * (1.16 if near < 0.001 else 1.0))
        shade = 0.93 + 0.10 * math.sin(z * 9.0)
        tone.append(NODE if near < 0.001 else tuple(c * shade for c in BAMBOO))
    sides = 7
    m.tube(path, rad, sides, 2.0, color=[t for t in tone for _ in range(sides)] + [NODE] * 2)
    for e in RINGS[:-1]:   # thread that ties each ring on
        z = BEND_FROM - LONG * e
        for off in (-0.022, 0.022):
            r = rod_radius(z)
            m.tube([(0, 0, z + off - 0.011), (0, 0, z + off + 0.011)], r + 0.0016, 7, 1.0, color=THREAD)
    m.tube([(0, 0, BEND_FROM - LONG + 0.050), (0, 0, BEND_FROM - LONG + 0.006)], rod_radius(-9) + 0.0014, 7, 1.0, color=THREAD)
    # the line, wound on the spool and out through the rings
    x, y, z = REEL
    m.tube([(x - 0.024, y, z), (x - 0.012, y, z), (x + 0.004, y, z), (x + 0.024, y, z)], [0.0355, 0.0375, 0.0370, 0.0350], 14, 3.0, color=LINE)
    points = [np.array([x, y + 0.036, z])] + [ring_at(e)[0] for e in RINGS]
    path = []
    for a, b in zip(points[:-1], points[1:]):
        path += [a + (b - a) * t for t in np.linspace(0, 1, 6, endpoint=False)]
    m.tube(path + [points[-1]], 0.0013, 3, 1.0, color=LINE, caps=False)
    return m, 50


def rod_rope():
    """Cord wound round the grip, and what holds the reel on."""
    m = Mesh()
    lash(m, (0, 0, 0.005), (0, 0, 1), 0.0135, 20, 0.0038)
    lash(m, (0, 0, -0.100), (0, 0, 1), 0.0165, 4, 0.0045)
    lash(m, (0, 0, -0.212), (0, 0, 1), 0.0165, 4, 0.0045)
    return m, 100


def rod_iron():
    """A reel cut from scrap, and rings of wire."""
    m = Mesh()
    x, y, z = REEL
    m.box((0.020, 0.006, 0.150), (0, 0.0165, z), uv=1.4)
    for s in (-1, 1):
        m.tube([(s * 0.0270, y, z), (s * 0.0275, y, z), (s * 0.0315, y, z), (s * 0.0320, y, z)], [0.040, 0.047, 0.047, 0.040], 14, 1.4)
        m.box((0.0045, 0.050, 0.030), (s * 0.0345, 0.040, z), uv=1.4)
    m.tube([(-0.044, y, z), (0.042, y, z)], 0.0065, 7, 1.4)
    for e in RINGS:
        at, wide = ring_at(e)
        m.tube(ring(at, (0, 0, 1), wide, 10), 0.0021 - 0.0008 * e, 4, 1.4, loop=True)
        if e < 1.0:
            low = rod_radius(at[2])
            m.tube([(0, low + 0.002, at[2] + 0.030), (0, low + 0.004, at[2] + 0.012), (0, at[1] - wide, at[2])], 0.0019 - 0.0006 * e, 4, 1.4)
    return m, 45


def rod_crank():
    """It turns about x. The knob is a mesh of its own."""
    m = Mesh()
    m.tube([(0.004, 0, 0), (-0.010, 0, 0)], 0.0105, 8, 1.4)
    m.box((0.005, 0.062, 0.013), (-0.0085, 0.024, 0), uv=1.4)
    m.tube([(-0.009, 0.050, 0), (-0.044, 0.050, 0)], 0.0036, 5, 1.4)
    return m, 40


def rod_knob():
    m = Mesh()
    m.tube([(-0.0145, 0.050, 0), (-0.0160, 0.050, 0), (-0.030, 0.050, 0), (-0.0440, 0.050, 0), (-0.0465, 0.050, 0)], [0.0070, 0.0095, 0.0112, 0.0098, 0.0060], 9, 2.0, color=(0.46, 0.27, 0.13))
    return m, 50


def painted_lathe(m, profile, sides=16, uv=1.0, caps=True):
    """Spins a profile of (radius, height, colour) round the upright axis."""
    rings, us, d, tones = [], [], 0.0, []
    for i, (r, y, tone) in enumerate(profile):
        if i:
            d += math.hypot(r - profile[i - 1][0], y - profile[i - 1][1])
        rings.append([np.array([r * math.cos(a), y, r * math.sin(a)]) for a in (2 * math.pi * k / sides for k in range(sides))])
        us.append(d * uv)
        tones += [tone] * sides
    wide = max(p[0] for p in profile) * 2 * math.pi * uv
    m.loft(rings, us, [wide * k / sides for k in range(sides + 1)], tones + ([profile[0][2]] + [profile[-1][2]] if caps else []), caps)


def float_cork():
    """A cork float with a bright top. The water comes up to 0."""
    m = Mesh()
    red, white, black, stem = (0.95, 0.20, 0.08), (0.93, 0.91, 0.82), (0.07, 0.08, 0.10), (0.62, 0.44, 0.22)
    painted_lathe(m, [(0.004, -0.105, stem), (0.007, -0.103, stem), (0.007, -0.066, stem), (0.018, -0.060, white), (0.038, -0.032, white), (0.0445, -0.004, white), (0.0450, 0.000, black),
                      (0.0450, 0.008, black), (0.0445, 0.010, red), (0.037, 0.038, red), (0.018, 0.060, red), (0.0075, 0.066, white), (0.0075, 0.100, white), (0.0075, 0.101, red), (0.0095, 0.104, red),
                      (0.0095, 0.150, red), (0.003, 0.155, red)], 12, 3.0)
    return m, 40


def float_hook():
    """Hangs under the float by a bit of line. 0 is the top of that line."""
    m = Mesh()
    path, rad = [(0, -0.205, 0), (0, -0.240, 0)], [0.0022, 0.0024]
    for t in np.linspace(0, 1, 9):
        a = math.radians(180 + 205 * t)
        path.append((0.013 + 0.013 * math.cos(a), -0.245 + 0.016 * math.sin(a), 0))
        rad.append(0.0025 * (1 - 0.75 * max(0, (t - 0.75) / 0.25)))
    m.tube(path, rad, 5, 1.4)
    m.tube([(0.024, -0.240, 0), (0.017, -0.246, 0)], [0.0016, 0.0004], 4, 1.4)
    m.tube(ring((0, -0.200, 0), (0, 0, 1), 0.0045, 8), 0.0014, 4, 1.4, loop=True)
    return m, 60


def float_line():
    m = Mesh()
    m.tube([(0, 0.02, 0), (0, -0.10, 0), (0, -0.196, 0)], 0.0011, 3, 1.0, color=LINE, caps=False)
    return m, 60


def bait(seed, tones, long):
    """A lump of something on the hook."""
    rng = random.Random(seed)
    m = Mesh()
    rings, cols = [], []
    for i, t in enumerate(np.linspace(0, 1, 6)):
        r = 0.0155 * math.sin(math.pi * min(max(t, 0.10), 0.92)) ** 0.7
        rings.append([np.array([0.013 + r * math.cos(a) * rng.uniform(0.8, 1.2), -0.240 - long * t, r * math.sin(a) * rng.uniform(0.8, 1.2)]) for a in np.linspace(0, 2 * math.pi, 7, endpoint=False)])
        cols += [tones[i % 2]] * 7
    m.loft(rings, list(np.linspace(0, 0.1, 6)), [k * 0.02 for k in range(8)], cols + [tones[0]] * 2)
    return m, 40


# ---------------------------------------------------------------- keeping fish alive

LENGTH, WIDTH, TALL, MIDDLE = 1.42, 0.98, 0.54, -0.245   # of the live well, which stands with its back against -z


def well_wood():
    """A box of planks with a wide rim."""
    m, rng = Mesh(), random.Random(21)
    long, wide = LENGTH / 2, WIDTH / 2
    items = []
    for i in range(3):
        y = 0.095 + 0.170 * i
        for s in (-1, 1):
            items.append((LENGTH - 0.02, 0.160, 0.034, rot("x", 90), (0, y, MIDDLE + s * (wide - 0.017))))
            items.append((WIDTH - 0.075, 0.160, 0.034, rot("y", 90) @ rot("x", 90), (s * (long - 0.017), y, MIDDLE)))
    for s in (-1, 1):   # the rim you lean on
        items.append((LENGTH + 0.05, 0.105, 0.030, rot("y", 0.6 * s), (0, TALL + 0.004, MIDDLE + s * (wide - 0.028))))
        items.append((WIDTH - 0.165, 0.105, 0.030, rot("y", 90 + 0.7 * s), (s * (long - 0.028), TALL + 0.002, MIDDLE)))
        for t in (-1, 1):   # posts outside the corners
            items.append((TALL - 0.02, 0.085, 0.040, rot("y", 90) @ rot("z", 90), (s * (long + 0.012), TALL / 2 - 0.012, MIDDLE + t * (wide - 0.075))))
        items.append((WIDTH - 0.10, 0.09, 0.040, rot("y", 90), (s * 0.45, 0.020, MIDDLE)))
    boards(m, items, rng)
    return m, 30


def well_liner():
    """Blue sheet that keeps the water in: the inside of the box, and a lip that hangs over the rim."""
    m = Mesh()
    dark, blue, light = (0.05, 0.25, 0.45), (0.10, 0.40, 0.66), (0.18, 0.52, 0.76)
    x, z = LENGTH / 2 - 0.040, WIDTH / 2 - 0.040
    n = 6
    corners = [(-x, -z), (x, -z), (x, z), (-x, z)]
    for k in range(4):
        a, b = np.array(corners[k]), np.array(corners[(k + 1) % 4])
        inward = -np.array([(a + b)[0], 0, (a + b)[1]]) / 2
        for i in range(n):
            p, q = a + (b - a) * i / n, a + (b - a) * (i + 1) / n
            crease = lambda j: 0.006 * math.sin(j * 2.7 + k)
            quad = [(p[0], 0.035, p[1]), (q[0], 0.035, q[1]), (q[0] + inward[0] * crease(i + 1), TALL + 0.018, q[1] + inward[2] * crease(i + 1)), (p[0] + inward[0] * crease(i), TALL + 0.018, p[1] + inward[2] * crease(i))]
            quad = [np.array([c[0], c[1], c[2] + MIDDLE]) for c in quad]
            face = np.cross(quad[1] - quad[0], quad[2] - quad[0])
            if np.dot(face, inward) < 0:
                quad.reverse()
            uv = tuple((float(c[0] + c[2]) * 0.8, float(c[1]) * 0.8) for c in quad)
            m.add(quad, [(0, 1, 2, 3)], [uv], [dark if c[1] < 0.1 else blue for c in quad])
    floor = [np.array(c, float) for c in ((-x, 0.035, MIDDLE + z), (x, 0.035, MIDDLE + z), (x, 0.035, MIDDLE - z), (-x, 0.035, MIDDLE - z))]
    m.add(floor, [(0, 1, 2, 3)], [((0, 0), (1.2, 0), (1.2, 0.8), (0, 0.8))], dark)
    # the lip: over the rim and a little way down the outside, cut roughly
    rng = random.Random(4)
    ox, oz = LENGTH / 2 + 0.030, WIDTH / 2 + 0.030
    outer = [(-ox, -oz), (ox, -oz), (ox, oz), (-ox, oz)]
    top = TALL + 0.024
    for k in range(4):
        a0, b0, a1, b1 = (np.array(c) for c in (corners[k], corners[(k + 1) % 4], outer[k], outer[(k + 1) % 4]))
        steps = 9
        drop = [0.0] + [rng.uniform(0.045, 0.105) for _ in range(steps - 1)] + [0.0]
        for i in range(steps):
            s, t = i / steps, (i + 1) / steps
            i0, i1, o0, o1 = a0 + (b0 - a0) * s, a0 + (b0 - a0) * t, a1 + (b1 - a1) * s, a1 + (b1 - a1) * t
            for quad, way in (([(i0[0], top, i0[1]), (i1[0], top, i1[1]), (o1[0], top, o1[1]), (o0[0], top, o0[1])], np.array([0.0, 1.0, 0.0])),
                              ([(o0[0], top, o0[1]), (o1[0], top, o1[1]), (o1[0] * 1.004, top - max(drop[i + 1], 0.05), o1[1] * 1.004), (o0[0] * 1.004, top - max(drop[i], 0.05), o0[1] * 1.004)], np.array([(o0 + o1)[0], 0, (o0 + o1)[1]]))):
                quad = [np.array([c[0], c[1], c[2] + MIDDLE]) for c in quad]
                if np.dot(np.cross(quad[1] - quad[0], quad[2] - quad[0]), way) < 0:
                    quad.reverse()
                m.add(quad, [(0, 1, 2, 3)], [tuple((float(c[0] + c[2]) * 0.8, float(c[1] + c[2]) * 0.8) for c in quad)], light if i % 4 else blue)
    return m, 30


def well_rope():
    """Holds the sheet down all the way round."""
    m = Mesh()
    x, z, y = LENGTH / 2 + 0.040, WIDTH / 2 + 0.040, TALL - 0.030
    path = []
    for cx, cz, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(4):
            a = math.radians(a0 + 30 * i)
            path.append((cx * (x - 0.03) + 0.03 * math.cos(a), y + 0.004 * math.sin(len(path) * 1.9), cz * (z - 0.03) + 0.03 * math.sin(a) + MIDDLE))
    m.tube(path, 0.0085, 5, 6.0, loop=True)
    for i, dx in enumerate((-0.012, 0.012)):   # the knot, and its two ends
        m.tube([(0.30 + dx, y, z + MIDDLE + 0.006), (0.30 + dx * 3, y - 0.045, z + MIDDLE + 0.014), (0.30 + dx * 4.5, y - 0.095 - 0.02 * i, z + MIDDLE + 0.010)], 0.0075, 5, 6.0)
    m.tube(ring((0.30, y, z + MIDDLE + 0.004), (1, 0, 0.2), 0.013, 8), 0.0078, 5, 6.0, loop=True)
    return m, 100


def well_pipe():
    """Fresh sea water comes up over the back corner."""
    m = Mesh()
    grey, orange = (0.62, 0.64, 0.62), (0.92, 0.42, 0.12)
    x, z = LENGTH / 2 - 0.17, -WIDTH / 2 + MIDDLE
    m.tube([(x, 0.03, z - 0.035), (x, 0.35, z - 0.036), (x, 0.60, z - 0.034), (x, 0.655, z - 0.012), (x, 0.672, z + 0.045), (x, 0.655, z + 0.105), (x, 0.610, z + 0.128)], 0.0225, 9, 1.0, color=grey)
    m.tube([(x, 0.625, z + 0.121), (x, 0.598, z + 0.131)], 0.0285, 9, 1.0, color=orange)
    m.tube([(x, 0.40, z - 0.036), (x, 0.44, z - 0.036)], 0.0275, 9, 1.0, color=orange)
    return m, 40


def tub():
    """A plastic tub for one small fish."""
    m = Mesh()
    white, band, inside = (0.90, 0.89, 0.80), (0.86, 0.30, 0.12), (0.72, 0.80, 0.78)
    painted_lathe(m, [(0.140, 0.004, white), (0.152, 0.000, white), (0.160, 0.008, white), (0.177, 0.150, white), (0.1775, 0.152, band), (0.182, 0.192, band), (0.1825, 0.194, white), (0.191, 0.270, white), (0.207, 0.276, white),
                      (0.209, 0.298, white), (0.190, 0.300, white), (0.183, 0.286, inside), (0.152, 0.018, inside), (0.004, 0.018, inside)], 22, 1.5)
    return m, 40


def tub_rope():
    """A loop on each side to carry it by."""
    m = Mesh()
    for s in (-1, 1):
        m.tube([(s * 0.176, 0.262, -0.075), (s * 0.206, 0.258, -0.076), (s * 0.230, 0.292, -0.070), (s * 0.243, 0.330, -0.050), (s * 0.246, 0.340, 0.0), (s * 0.243, 0.330, 0.050),
                (s * 0.230, 0.292, 0.070), (s * 0.206, 0.258, 0.076), (s * 0.176, 0.262, 0.075)], 0.0105, 6, 6.0)
        for z in (-0.076, 0.076):   # a knot on the outside of each hole
            m.tube(ring((s * 0.212, 0.262, z), (1, 0, 0), 0.0115, 7), 0.0085, 5, 6.0, loop=True)
    return m, 100


# ---------------------------------------------------------------- only for the icons

def icon_rod():
    """Short and fat, because the real one is too thin to read when it is small."""
    m = Mesh()
    path, rad = [], []
    for t in np.linspace(0, 1, 16):
        a = 0.35 + 1.15 * t ** 2.2
        path.append((-0.52 + 1.02 * t ** 0.92, -0.50 + 0.98 * t - 0.30 * t ** 4, 0.0))
        rad.append(0.050 - 0.034 * t)
    m.tube(path[:5], [0.060] * 5, 9, 2.0, color=(0.42, 0.25, 0.12))
    m.tube(path[4:], rad[4:], 9, 2.0, color=BAMBOO)
    for i in (6, 9, 12):
        m.tube([np.array(path[i]) - 0.018, np.array(path[i]) + 0.018], rad[i] + 0.012, 9, 1.0, color=THREAD)
    m.tube([(-0.30, -0.30, 0.03), (-0.30, -0.30, 0.13)], 0.145, 14, 2.0, color=(0.55, 0.57, 0.58))
    m.tube([(-0.30, -0.30, 0.13), (-0.30, -0.30, 0.16)], 0.085, 12, 2.0, color=LINE)
    tip = np.array(path[-1])
    m.tube([tip, tip + (0.03, -0.18, 0), tip + (0.035, -0.34, 0)], 0.0095, 5, 1.0, color=(0.95, 0.95, 0.90))
    ball = Mesh()
    painted_lathe(ball, [(0.01, -0.12, (0.93, 0.91, 0.82)), (0.07, -0.08, (0.93, 0.91, 0.82)), (0.092, 0.0, (0.93, 0.91, 0.82)), (0.092, 0.002, (0.95, 0.20, 0.08)), (0.07, 0.08, (0.95, 0.20, 0.08)), (0.015, 0.12, (0.95, 0.20, 0.08))], 12, 2.0)
    m.merge(ball, None, tip + (0.035, -0.44, 0))
    return m, 40


THINGS = {
    "rod_blank": rod_blank, "rod_rope": rod_rope, "rod_iron": rod_iron, "rod_crank": rod_crank, "rod_knob": rod_knob,
    "float_cork": float_cork, "float_hook": float_hook, "float_line": float_line,
    "bait_fish": lambda: bait(3, ((0.90, 0.56, 0.50), (0.80, 0.80, 0.76)), 0.052), "bait_crab": lambda: bait(5, ((0.93, 0.42, 0.16), (0.95, 0.80, 0.66)), 0.040),
    "well_wood": well_wood, "well_liner": well_liner, "well_rope": well_rope, "well_pipe": well_pipe, "tub": tub, "tub_rope": tub_rope,
}
ICONS = {"icon_rod": icon_rod}

if __name__ == "__main__":
    models, *names = sys.argv[1:]
    for folder, shapes in ((models, THINGS), (os.path.join(models, "..", "..", "workshop", "models"), ICONS)):
        for name in shapes:
            if not names or name in names:
                mesh, smooth = shapes[name]()
                path = os.path.join(folder, name + ".obj")
                print("%s: %d tris, %d KB" % (name, mesh.save(path, smooth), os.path.getsize(path) // 1024))
