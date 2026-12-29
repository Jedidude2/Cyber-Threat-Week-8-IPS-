"""Build the meshes for the raft loop: tools and hands, things adrift, what you can build, and the shark.

Usage:  python make_things.py <models folder> <textures folder> [name ...]

One file for each material a thing is made of. game/workshop/build_scenes.gd puts them together.
The few shapes that only the icons need go in game/workshop/models, which is left out of the finished game.
"""
import math
import os
import random
import sys
import numpy as np
from meshkit import Mesh, rot, unit
from make_meshes import SEAMS, TILE, loop_around, plank

STRIP = (1 - SEAMS[6] / 1024, 1 - SEAMS[4] / 1024)   # a strip of the wood texture that wraps round a pole
WOOD = 1 / 2.6


def pole(m, path, radius, sides=8, color=(1, 1, 1)):
    m.tube(path, radius, sides, WOOD, STRIP, color)


def ring(centre, normal, radius, steps=12, squash=1.0):
    """Points of a circle, for hoops and lashings."""
    n = unit(normal)
    a = unit(np.cross(n, [0, 1, 0] if abs(n[1]) < 0.9 else [1, 0, 0]))
    b = np.cross(n, a)
    return [np.asarray(centre, float) + radius * (math.cos(t) * a + squash * math.sin(t) * b)
            for t in np.linspace(0, 2 * math.pi, steps, endpoint=False)]


def lash(m, centre, axis, radius, turns=4, rope=0.0085, sides=4):
    """Rope wound round a pole."""
    axis = unit(axis)
    for i in range(turns):
        at = np.asarray(centre, float) + axis * (i - (turns - 1) / 2) * rope * 2.0
        m.tube(ring(at, axis + np.array([0.06, 0.04, -0.05]), radius + rope * 0.7, 10), rope, sides, 6.0, loop=True)


def boards(m, items, rng):
    """items: (length, width, thickness, matrix, middle). A board's length runs along x before it is turned."""
    for length, width, thick, matrix, at in items:
        part = Mesh()
        plank(part, length, width, thick, (0, 0, 0), 0, rng, 0.010, 0.003)
        m.merge(part, matrix, at)


def lathe(m, profile, sides=16, color=(1, 1, 1), uv=1.0, caps=True):
    """Spin a profile of (radius, height) round the upright axis."""
    rings, us, d = [], [], 0.0
    for i, (r, y) in enumerate(profile):
        if i:
            d += math.hypot(r - profile[i - 1][0], y - profile[i - 1][1])
        rings.append([np.array([r * math.cos(a), y, r * math.sin(a)]) for a in (2 * math.pi * k / sides for k in range(sides))])
        us.append(d * uv)
    wide = max(r for r, _ in profile) * 2 * math.pi * uv
    m.loft(rings, us, [wide * k / sides for k in range(sides + 1)], color, caps)


# ---------------------------------------------------------------- tools

def hook_iron():
    """A four-pronged grapple. The rope goes on the back (+z)."""
    m = Mesh()
    m.tube([(0, 0, 0.155), (0, 0, 0.02), (0, 0, -0.10)], [0.012, 0.013, 0.017], 7, 1.4)
    for k in range(4):
        a = math.radians(45 + 90 * k)
        path, rad = [], []
        for t in np.linspace(0, 1, 11):
            q = math.radians(182 + 190 * t)
            r, z = 0.074 + 0.074 * math.cos(q), -0.098 + 0.082 * math.sin(q)
            path.append((r * math.cos(a), r * math.sin(a), z))
            rad.append(0.0125 - 0.0092 * max(0, (t - 0.72) / 0.28) - 0.002 * t)
        m.tube(path, rad, 6, 1.4)
    m.tube(ring((0, 0, 0.180), (1, 0, 0), 0.026, 12), 0.0072, 6, 1.4, loop=True)
    return m, 50


def hook_rope():
    """A grip wound round the shank, and a loop through the eye that is tied off behind it."""
    m = Mesh()
    lash(m, (0, 0, 0.085), (0, 0, 1), 0.013, 5, 0.0075)
    m.tube(ring((0, 0, 0.210), (0, 1, 0.2), 0.021, 12, 1.15), 0.0080, 6, 6.0, loop=True)
    lash(m, (0, 0, 0.246), (0, 0, 1), 0.0105, 3, 0.0078, 5)
    m.tube([(0, 0, 0.225), (0.001, 0.001, 0.265), (0.004, -0.002, 0.290), (0.003, -0.008, 0.315)], 0.0088, 6, 6.0)
    m.tube([(0.004, 0.004, 0.262), (0.012, 0.012, 0.272), (0.016, 0.022, 0.274)], [0.0075, 0.0075, 0.0060], 5, 6.0)   # the loose end
    return m, 100


def spear_wood():
    m = Mesh()
    path = [(0.004 * math.sin(z * 5), 0.004 * math.sin(z * 3 + 1), z) for z in np.linspace(0.72, -1.12, 10)]
    pole(m, path, list(np.linspace(0.0165, 0.0190, 10)))
    return m, 40


def spear_iron():
    """A blade cut from scrap, ground to a point."""
    m = Mesh()
    rings = []
    for z, w, t in ((-1.02, 0.014, 0.009), (-1.10, 0.019, 0.010), (-1.15, 0.046, 0.009), (-1.23, 0.043, 0.008), (-1.46, 0.0015, 0.001)):
        rings.append([np.array(p) for p in ((w, 0, z), (0, t, z), (-w, 0, z), (0, -t, z))])
    m.loft(rings, [0.35, 0.45, 0.52, 0.60, 0.85], [0.8, 0.85, 0.9, 0.95, 1.0])   # a cleaner patch of the picture
    return m, 20


def spear_rope():
    m = Mesh()
    lash(m, (0, 0, -1.075), (0, 0, 1), 0.021, 6, 0.0065)
    lash(m, (0.003, 0, 0.10), (0, 0, 1), 0.019, 5, 0.0060)
    return m, 100


def hammer_wood():
    m = Mesh()
    pole(m, [(0, 0, 0.085), (0, 0, 0.0), (0, 0.002, -0.16), (0, 0, -0.325)], [0.0175, 0.0160, 0.0145, 0.0155])
    return m, 40


def hammer_iron():
    m = Mesh()
    m.box((0.040, 0.062, 0.042), (0, 0.004, -0.300), uv=1.4)
    m.tube([(0, 0.030, -0.300), (0, 0.062, -0.300), (0, 0.066, -0.300), (0, 0.084, -0.300)], [0.0150, 0.0150, 0.0205, 0.0205], 9, 1.4)
    for s in (-1, 1):   # the claw
        m.tube([(s * 0.007, -0.022, -0.300), (s * 0.010, -0.052, -0.297), (s * 0.014, -0.082, -0.284), (s * 0.017, -0.100, -0.268)],
               [0.0130, 0.0105, 0.0075, 0.0035], 6, 1.4)
    return m, 30


def glove(side=1):
    """A work glove closed round a handle. The handle runs along z, forward is -z. side 1 is a right hand, -1 a left."""
    m = Mesh()
    # Dark enough to keep their shading in full sun. The canvas back is what stops them from looking like bare hands.
    leather, worn, canvas, cuff = (0.37, 0.27, 0.14), (0.46, 0.35, 0.20), (0.33, 0.32, 0.27), (0.20, 0.11, 0.06)

    def oval(at, along, wide, half_a, half_b, n=10):
        """A squarish ring: half_a along "wide", half_b across it."""
        along, wide = unit(along), np.asarray(wide, float)
        wide = unit(wide - along * np.dot(wide, along))
        other = np.cross(along, wide)
        out = []
        for k in range(n):
            t = 2 * math.pi * k / n
            c, s = math.cos(t), math.sin(t)
            f = (abs(c) ** 3 + abs(s) ** 3) ** (-1 / 3)
            out.append(np.asarray(at, float) + wide * half_a * c * f + other * half_b * s * f)
        return out

    # the back of the hand, from the knuckles to the wrist
    spine = [((0.047, 0.016, -0.004), 0.053, 0.0150), ((0.056, 0.013, 0.026), 0.047, 0.0205), ((0.066, 0.000, 0.058), 0.038, 0.0250),
             ((0.077, -0.018, 0.088), 0.031, 0.0270), ((0.087, -0.036, 0.114), 0.029, 0.0270)]
    way = unit(np.subtract(spine[-1][0], spine[0][0]))
    rings = [oval(at, way if i else (0.9, -0.1, 0.45), (-0.42, 0.10, 0.90) if i else (0, 0, 1), a, b) for i, (at, a, b) in enumerate(spine)]
    m.loft(rings, [i * 0.03 for i in range(5)], [k * 0.02 for k in range(11)], canvas)
    # four fingers curled round the handle
    for i in range(4):
        z = -0.0405 + 0.0268 * i
        big = (1.0, 1.06, 1.0, 0.86)[i]
        pts, rad = [], []
        for t in np.linspace(0, 1, 9):
            a = math.radians(24 - 236 * t)
            r = 0.050 - 0.0145 * t
            pts.append((r * math.cos(a), r * math.sin(a), z + 0.004 * math.sin(t * 3)))
            rad.append((0.0150 - 0.0030 * t) * big * (0.80 if t == 1 else 1))
        m.tube(pts, rad, 8, 1.0, (0.3, 0.5), worn if i % 2 else leather)
    # the thumb, over the top
    m.tube([(0.060, 0.022, 0.040), (0.040, 0.042, 0.018), (0.012, 0.046, -0.010), (-0.012, 0.036, -0.030), (-0.020, 0.026, -0.040)],
           [0.0190, 0.0178, 0.0160, 0.0150, 0.0105], 8, 1.0, (0.55, 0.75), worn)
    # the cuff
    start, end = np.array([0.085, -0.032, 0.108]), np.array([0.116, -0.090, 0.200])
    d = unit(end - start)
    m.loft([oval(start + d * s, d, (-0.42, 0.10, 0.90), a, b, 12) for s, a, b in ((0, 0.032, 0.029), (0.004, 0.038, 0.035), (0.058, 0.044, 0.041), (0.064, 0.038, 0.035))],
           [0, 0.02, 0.08, 0.10], [k * 0.02 for k in range(13)], cuff)
    return mirror(m, side), 50


def sleeve(side=1):
    m = Mesh()
    start, end = np.array([0.098, -0.057, 0.149]), np.array([0.235, -0.315, 0.560])   # starts inside the cuff
    d = unit(end - start)
    long = np.linalg.norm(end - start)
    path, rad = [], []
    for i, t in enumerate(np.linspace(0, 1, 9)):
        path.append(start + d * long * t)
        rad.append(0.041 + 0.020 * t + (0.0035 if i % 2 else -0.001) - 0.008 * (i == 0))   # creases in the cloth
    m.tube(path, rad, 12, 1.6, (0, 0.5), (0.12, 0.19, 0.30))
    return mirror(m, side), 40


def mirror(m, side):
    if side > 0:
        return m
    out = Mesh()
    out.add([p * np.array([-1, 1, 1]) for p in m.v], [tuple(reversed(f)) for f in m.f], [tuple(reversed(t)) for t in m.t], m.c)
    return out


# ---------------------------------------------------------------- things adrift

def adrift_plank():
    m, rng = Mesh(), random.Random(3)
    boards(m, [(1.35, 0.21, 0.040, rot("x", 4), (0, 0, 0.02)), (0.62, 0.13, 0.034, rot("y", 74), (0.24, 0.037, 0))], rng)
    return m, 28


def adrift_pallet():
    m, rng = Mesh(), random.Random(9)
    items = [(1.05, 0.115, 0.026, rot("y", rng.uniform(-3, 3)), (rng.uniform(-0.03, 0.03), 0.058, z)) for z in (-0.40, -0.21, 0.0, 0.40)]
    items += [(0.92, 0.075, 0.085, rot("y", 90), (x, 0, 0)) for x in (-0.44, 0, 0.44)]
    items += [(0.55, 0.115, 0.026, rot("y", 9), (-0.27, 0.058, 0.20))]
    boards(m, items, rng)
    return m, 28


def adrift_rope():
    """A tangle of old mooring line."""
    m, rng = Mesh(), random.Random(12)
    pts = []
    for i in range(170):
        a = i * 0.34
        r = 0.23 + 0.075 * math.sin(i * 0.21) + 0.03 * math.sin(i * 0.77)
        pts.append((r * math.cos(a) * 1.1, 0.030 + 0.048 * math.sin(i * 0.113 + 1) ** 2 + 0.012 * math.sin(i * 0.9), r * math.sin(a)))
    pts += [(0.36, 0.02, 0.10), (0.45, 0.015, 0.16), (0.52, 0.01, 0.13), (0.58, 0.0, 0.17)]
    m.tube(pts, 0.0185, 5, 5.0)
    return m, 100


def bag_cloth():
    """A dry bag that floats, for what you were carrying."""
    m = Mesh()
    body = (1.0, 0.46, 0.14)
    rings, us = [], []
    for x, r in ((-0.33, 0.05), (-0.325, 0.135), (-0.29, 0.165), (-0.12, 0.178), (0.10, 0.176), (0.27, 0.165), (0.325, 0.120), (0.355, 0.050), (0.42, 0.055), (0.425, 0.02)):
        rings.append([np.array([x, 0.88 * r * math.sin(a) + 0.006 * math.sin(a * 5 + x * 20), r * math.cos(a)]) for a in np.linspace(0, 2 * math.pi, 16, endpoint=False)])
        us.append(x)
    m.loft(rings, us, [k * 0.07 for k in range(17)], body)
    return m, 45


def bag_strap():
    m = Mesh()
    dark = (0.16, 0.17, 0.20)
    for x in (-0.18, 0.16):
        m.tube([(x + 0.0, 0.163 * math.sin(a), 0.186 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 18, endpoint=False)], 0.0135, 5, 2.0, color=dark, loop=True)
    m.tube([(-0.18, 0.155, 0.03), (-0.12, 0.225, 0.03), (0.0, 0.245, 0.03), (0.10, 0.225, 0.03), (0.16, 0.155, 0.03)], 0.0125, 6, 2.0, color=dark)
    m.tube([(0.05, 0.15, -0.05), (0.05, 0.60, -0.06), (0.05, 1.08, -0.06)], 0.0095, 6, 2.0, color=(0.75, 0.73, 0.68))
    return m, 45


# ---------------------------------------------------------------- what you can build

def deck_bitten(stage):
    """A floor piece with bites out of its outer edge (+z). 1 is chewed, 2 is hanging on."""
    rng = random.Random(40 + stage)
    m = Mesh()
    pitch = TILE / 6
    for i in range(6):
        z = (i + 0.5) * pitch - TILE / 2
        long = TILE + rng.uniform(-0.03, 0.05)
        reach = (0, 0, 0, 0.0, 0.42, 0.95) if stage == 1 else (0, 0, 0.30, 0.75, 1.10, 1.30)   # how much is missing
        gone = reach[i] * rng.uniform(0.85, 1.1)
        if gone < 0.1:
            plank(m, long, pitch - 0.014, 0.045, (0, -0.0225, z), rng.uniform(-0.8, 0.8), rng)
            continue
        middle = rng.uniform(-0.12, 0.12)
        for side in (-1, 1):   # a stump each side of the bite
            stump = (long - gone) / 2 - side * middle
            if stump > 0.08:
                part = Mesh()
                plank(part, stump, pitch - 0.016, 0.045, (0, 0, 0), 0, rng, 0.055, 0.006)
                m.merge(part, rot("z", side * -rng.uniform(1, 7) * stage), (side * (long / 2 - stump / 2), -0.026 - 0.012 * stage, z))
    for x in (-0.5, 0.5):   # the beams hold, or the ropes round them would hang in the air
        part = Mesh()
        plank(part, TILE, 0.11, 0.11, (0, 0, 0), 0, rng, 0.03 * stage)
        m.merge(part, rot("y", 90), (x, -0.102, 0))
    return m, 28


def still_wood():
    m, rng = Mesh(), random.Random(5)
    for x in (-0.38, 0.38):
        for z in (-0.66, 0.02):
            pole(m, [(x, 0, z), (x * 0.97, 0.30, z * 0.99), (x * 0.95, 0.62, z)], [0.034, 0.031, 0.030], 8)
    y = 0.50
    boards(m, [(0.92, 0.085, 0.035, rot("x", 90), (0, y, 0.058)), (0.92, 0.085, 0.035, rot("x", 90), (0, y, -0.698)),
               (0.80, 0.085, 0.035, rot("y", 90) @ rot("x", 90), (0.415, y - 0.02, -0.32)), (0.80, 0.085, 0.035, rot("y", 90) @ rot("x", 90), (-0.415, y - 0.02, -0.32)),
               (0.90, 0.15, 0.030, np.eye(3), (0, 0.135, 0.075)), (0.90, 0.16, 0.030, np.eye(3), (0, 0.135, -0.09))], rng)
    return m, 30


def still_rope():
    m = Mesh()
    for x in (-0.363, 0.363):
        for z in (-0.655, 0.02):
            lash(m, (x, 0.50, z), (0, 1, 0), 0.040, 5, 0.0075)
    m.tube(ring((0, 0.685, -0.32), (0, 1, 0), 0.392, 26), 0.0095, 5, 6.0, loop=True)
    return m, 100


def still_basin():
    """Half a plastic drum."""
    m = Mesh()
    part = Mesh()
    lathe(part, [(0.10, 0.44), (0.30, 0.445), (0.345, 0.475), (0.360, 0.55), (0.372, 0.555), (0.372, 0.585), (0.360, 0.59), (0.365, 0.675), (0.385, 0.68), (0.385, 0.70),
                 (0.350, 0.70), (0.345, 0.60), (0.300, 0.50), (0.05, 0.50)], 22, (0.16, 0.42, 0.74))
    m.merge(part, None, (0, 0, -0.32))
    m.tube([(0.0, 0.47, 0.02), (0.0, 0.43, 0.07), (0.0, 0.375, 0.085)], 0.017, 8, 1.0, color=(0.88, 0.88, 0.82))
    return m, 35


def still_cover():
    """Clear sheet stretched to a point. The water runs down the inside."""
    m = Mesh()
    lathe(m, [(0.392, 0.685), (0.270, 0.82), (0.140, 0.965), (0.018, 1.09)], 10, caps=False)
    m.v = [p + np.array([0, 0, -0.32]) for p in m.v]
    return m, 20


def still_ribs():
    m = Mesh()
    for k in range(5):
        a = 2 * math.pi * k / 5 + 0.3
        m.tube([(r * math.cos(a), y, r * math.sin(a) - 0.32) for r, y in ((0.386, 0.690), (0.264, 0.825), (0.134, 0.970), (0.012, 1.098))], 0.0068, 5, 1.0, color=(0.80, 0.78, 0.70))
    m.tube([(0, 1.075, -0.32), (0, 1.13, -0.32)], [0.026, 0.018], 7, 1.0, color=(0.85, 0.32, 0.20))
    return m, 40


def bottle():
    """A drink bottle, stood on its base."""
    m = Mesh()
    lathe(m, [(0.022, 0.0), (0.036, 0.003), (0.040, 0.020), (0.040, 0.128), (0.036, 0.150), (0.016, 0.178), (0.0145, 0.194)], 12)
    return m, 40


def bottle_cap():
    m = Mesh()
    lathe(m, [(0.018, 0.188), (0.018, 0.212), (0.002, 0.213)], 12, (0.95, 0.33, 0.14))
    return m, 40


def bottle_water():
    """What is in it. Made a full bottle high, so the game can squash it to show how full it is."""
    m = Mesh()
    lathe(m, [(0.029, 0.004), (0.0365, 0.018), (0.0365, 0.128), (0.030, 0.142)], 12)
    return m, 40


def net_wood():
    m = Mesh()
    h = TILE / 2 - 0.045
    for z in (-h, h):
        pole(m, [(-TILE / 2 - 0.03, -0.052, z), (0, -0.056, z * 1.005), (TILE / 2 + 0.04, -0.050, z)], [0.044, 0.047, 0.043], 9)
    for x in (-h, h):
        pole(m, [(x, -0.090, -TILE / 2 - 0.04), (x * 1.005, -0.094, 0), (x, -0.088, TILE / 2 + 0.03)], [0.043, 0.046, 0.044], 9)
    return m, 40


def net_rope():
    m = Mesh()
    h = TILE / 2 - 0.05
    n = 9
    for i in range(n):
        s = -h + (i + 0.5) * 2 * h / n
        for along in (0, 1):
            pts = []
            for t in np.linspace(-1, 1, 9):
                y = -0.030 - 0.055 * (1 - t * t) * (1 - (s / h) ** 2) + 0.004 * along
                pts.append((t * h, y, s) if along == 0 else (s, y, t * h))
            m.tube(pts, 0.0082, 4, 6.0, caps=False)
    for x in (-h, h):
        for z in (-h, h):
            for way in (1, -1):
                m.tube(ring((x, -0.072, z), (1, 0, way), 0.074, 10), 0.0125, 4, 6.0, loop=True)
    # skirt that hangs in the water on every side
    for q in range(4):
        r = rot("y", 90 * q)
        for i in range(7):
            s = -h + (i + 0.5) * 2 * h / 7
            m.tube([r @ np.array(p) for p in ((s, -0.08, h), (s + 0.02, -0.30, h - 0.03), (s - 0.01, -0.62, h - 0.10))], 0.0082, 4, 6.0, caps=False)
        for y, inset in ((-0.27, 0.025), (-0.47, 0.06), (-0.62, 0.10)):
            m.tube([r @ np.array((t * (h - inset), y - 0.025 * (1 - t * t), h - inset)) for t in np.linspace(-1, 1, 7)], 0.0082, 4, 6.0, caps=False)
    return m, 100


def guard_rope():
    """Hangs one tyre over an outside edge. The edge is at z = 0 and the sea is on the +z side."""
    m = Mesh()
    for x in (-0.035, 0.035):
        m.tube([(x, 0.012, -0.24), (x, 0.016, -0.10), (x, 0.010, 0.02), (x, -0.045, 0.085), (x * 1.4, -0.135, 0.185), (x * 1.2, -0.24, 0.175), (x, -0.18, 0.06), (x, -0.06, 0.035)], 0.0125, 6, 6.0)
    m.tube(ring((0, 0.014, -0.23), (0, 1, 0), 0.052, 10, 0.6), 0.0125, 6, 6.0, loop=True)
    return m, 100


def bunk_wood():
    m, rng = Mesh(), random.Random(6)
    for x in (-0.66, 0.66):
        for z in (-0.67, -0.06):
            tall = 0.56 if x < 0 else 0.36
            pole(m, [(x, 0, z), (x, tall * 0.5, z), (x, tall, z)], [0.034, 0.032, 0.031], 8)
    items = [(1.36, 0.125, 0.032, rot("x", 90), (0, 0.245, z)) for z in (-0.705, -0.025)]
    items += [(0.62, 0.125, 0.032, rot("y", 90) @ rot("x", 90), (x, 0.245, -0.365)) for x in (-0.695, 0.695)]
    items += [(0.66, 0.110, 0.028, rot("y", 90) @ rot("x", 90), (-0.688, y, -0.365)) for y in (0.40, 0.51)]
    items += [(0.62, 0.17, 0.024, rot("y", 90), (x, 0.225, -0.365)) for x in (-0.50, -0.25, 0.0, 0.25, 0.50)]
    boards(m, items, rng)
    return m, 30


def bunk_cloth():
    m = Mesh()

    def pad(x0, x1, z0, z1, y0, y1, color, puff=0.030, n=7):
        """A stuffed rectangle with soft edges."""
        rings, us = [], []
        for i in range(n + 1):
            t = i / n
            e = math.sin(math.pi * min(max(t, 0.02), 0.98)) ** 0.28
            half = (z1 - z0) / 2 * (0.93 + 0.07 * e)
            top = (y1 - y0) / 2 * (0.45 + 0.55 * e) + puff * 0.25 * math.sin(t * 17)
            c = np.array([x0 + (x1 - x0) * t, (y0 + y1) / 2, (z0 + z1) / 2])
            r = []
            for k in range(14):
                a = 2 * math.pi * k / 14
                q, s = math.cos(a), math.sin(a)
                f = (abs(q) ** 4 + abs(s) ** 4) ** (-1 / 4)
                r.append(c + np.array([0, top * s * f, half * q * f]))
            rings.append(r)
            us.append((x1 - x0) * t)
        m.loft(rings, us, [k * 0.09 for k in range(15)], color)
    pad(-0.655, 0.665, -0.665, -0.065, 0.235, 0.345, (0.86, 0.84, 0.74))
    pad(-0.635, -0.360, -0.610, -0.120, 0.345, 0.430, (0.94, 0.92, 0.84), 0.02, 5)
    pad(-0.130, 0.672, -0.690, -0.040, 0.225, 0.372, (0.72, 0.24, 0.16), 0.045, 9)
    pad(-0.190, -0.070, -0.692, -0.038, 0.225, 0.392, (0.88, 0.80, 0.62), 0.01, 3)
    return m, 60


def mast_rope():
    """The mast's lashings, without the stays the first raft had, so there is room to build."""
    m = Mesh()
    for y in (2.40, 2.424, 2.448, 2.472):
        m.tube([(0.07 * math.cos(a), y + 0.02 * math.sin(a), 0.03 + 0.085 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 14, endpoint=False)], 0.0105, 6, 6.0, loop=True)
    for y in (0.13, 0.153, 0.176, 1.10, 1.123):
        m.tube([(0.066 * math.cos(a), y, 0.066 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 14, endpoint=False)], 0.0105, 6, 6.0, loop=True)
    m.tube([(0.5, 2.44, 0.05), (0.5, 2.36, 0.05), (0.5, 2.27, 0.05)], 0.006, 5, 6.0)
    return m, 60


# ---------------------------------------------------------------- the shark

# z, height of the middle, half height above it, half height below it, half width
SHARK = [(-1.560, 0.020, 0.012, 0.012, 0.016), (-1.530, 0.020, 0.045, 0.038, 0.055), (-1.480, 0.020, 0.080, 0.064, 0.100), (-1.420, 0.020, 0.108, 0.084, 0.140),
         (-1.370, 0.020, 0.128, 0.098, 0.168), (-1.310, 0.020, 0.148, 0.114, 0.192), (-1.240, 0.020, 0.168, 0.134, 0.214), (-1.160, 0.020, 0.189, 0.157, 0.234),
         (-1.080, 0.018, 0.208, 0.180, 0.251), (-0.950, 0.015, 0.235, 0.212, 0.276), (-0.780, 0.010, 0.265, 0.246, 0.300), (-0.560, 0.005, 0.295, 0.278, 0.322),
         (-0.300, 0.000, 0.313, 0.298, 0.334), (-0.020, 0.000, 0.306, 0.290, 0.320), (0.240, 0.005, 0.280, 0.260, 0.286), (0.480, 0.012, 0.238, 0.216, 0.236),
         (0.700, 0.020, 0.190, 0.166, 0.182), (0.900, 0.027, 0.143, 0.122, 0.132), (1.080, 0.033, 0.103, 0.088, 0.092), (1.220, 0.037, 0.076, 0.065, 0.078),
         (1.320, 0.040, 0.058, 0.050, 0.060), (1.390, 0.040, 0.036, 0.032, 0.026)]
MOUTH = (-1.385, -1.000)   # from the lips to the hinge
MOUTH_WIDE = 62            # degrees either side of straight down


def shark_at(z):
    zs = [s[0] for s in SHARK]
    return [float(np.interp(z, zs, [s[i] for s in SHARK])) for i in range(1, 5)]


def shark_skin(z, degrees, out=0.0):
    """A point on the body. 0 degrees is straight down, 180 the top of the back, minus is the left side."""
    mid, up, down, wide = shark_at(z)
    a = math.radians(degrees)
    h = down if abs(degrees) < 90 else up
    f = (abs(math.sin(a)) ** 2.2 + abs(math.cos(a)) ** 2.2) ** (-1 / 2.2)
    return np.array([(wide + out) * math.sin(a) * f, mid - (h + out) * math.cos(a) * f, z])


def shark():
    """Vertex colour: red moves with the jaw, green is 0 for skin, 0.5 for fins and 1 for teeth, blue marks the inside
    of the jaw (0.3), the points of the teeth (0.6) and the eyes (1).
    u runs from nose to tail. v goes belly 0, back 1, belly 2."""
    m = Mesh()
    sides = 24
    u = lambda z: (z + 1.56) / 3.4
    # the body
    rings = [[shark_skin(s[0], -180 + 360 * ((k + sides / 2) % sides) / sides) for k in range(sides)] for s in SHARK]
    m.loft(rings, [u(s[0]) for s in SHARK], [2 * k / sides for k in range(sides + 1)], (0, 0, 0))
    # the lower jaw: a curved piece that sits over the red of the mouth
    zs = [MOUTH[0] - 0.004, -1.360, -1.310, -1.240, -1.160, -1.080, MOUTH[1] + 0.02]
    wide = [30, 47, 56, 60, 62, 62, 60]
    jaw = []
    for z, w in zip(zs, wide):
        arc = np.linspace(-w, w, 11)
        jaw.append([shark_skin(z, d, 0.016) for d in arc] + [shark_skin(z, d, 0.002) for d in arc[::-1]])
    inside = ([(1, 0, 0)] * 11 + [(1, 0, 0.3)] * 11) * len(zs)
    m.loft(jaw, [u(z) for z in zs], [abs(x) for x in np.linspace(-0.34, 0.34, 11)] + list(np.abs(np.linspace(0.30, -0.30, 11))) + [0.34], inside)

    def tooth(at, down, along, size, colour):
        down, along = unit(down), unit(along)
        thick = np.cross(down, along) * size * 0.16
        a, b, tip = at - along * size * 0.42, at + along * size * 0.42, at + down * size
        m.add([a + thick, b + thick, b - thick, a - thick, tip], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], [[(0.05, 1)] * 3] * 4, [colour] * 4 + [colour[:2] + (0.6,)])

    def row(lower):
        path = [(z, MOUTH_WIDE - 6 * (z < -1.3)) for z in np.linspace(-1.05, -1.345, 7)] + [(-1.375, 38), (-1.385, 20), (-1.388, 0)]
        spots = [(z, d) for z, d in path] + [(z, -d) for z, d in reversed(path[:-1])]
        pts = [shark_skin(z, d, 0.004) for z, d in spots]
        for i, (p, (z, d)) in enumerate(zip(pts, spots)):
            along = unit(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)])
            if lower:   # straight up and a little in, so they are out of sight while the mouth is shut
                way = np.array([-p[0] * 0.7, 1.0, 0.12])
            else:       # down along the skin, so the jaw covers them
                way = unit(shark_skin(z, d * 0.72, 0.007) - p) if abs(d) > 25 else np.array([0, -1.0, 0.10])
            tooth(p, way, along, 0.036 if lower else 0.050, (1 if lower else 0, 1, 0))
    row(False)
    row(True)

    def fin(sections, colour=(0, 0.5, 0)):
        """sections, root to tip: (front point, back point, thickness)."""
        rings = []
        for front, back, t in sections:
            front, back = np.asarray(front, float), np.asarray(back, float)
            rings.append((front, front * 0.62 + back * 0.38, back, t))
        rise = unit(rings[-1][0] - rings[0][0])
        side = unit(np.cross(unit(rings[0][2] - rings[0][0]), rise))
        loops = [[f, mid + side * t, b, mid - side * t] for f, mid, b, t in rings]
        n = len(loops)
        m.loft(loops, [u(l[0][2]) for l in loops], [0.9, 1.0, 1.1, 1.0, 0.9], [colour] * (4 * n))
    fin([((0, 0.270, -0.47), (0, 0.262, 0.13), 0.040), ((0, 0.42, -0.33), (0, 0.42, 0.035), 0.030), ((0, 0.57, -0.17), (0, 0.57, 0.030), 0.020), ((0, 0.70, 0.01), (0, 0.69, 0.095), 0.009), ((0, 0.745, 0.115), (0, 0.735, 0.140), 0.003)])
    fin([((0, 0.165, 0.83), (0, 0.150, 1.00), 0.014), ((0, 0.235, 0.945), (0, 0.225, 1.05), 0.004)])
    fin([((0, -0.095, 0.88), (0, -0.075, 1.02), 0.012), ((0, -0.165, 0.985), (0, -0.155, 1.07), 0.004)])
    fin([((0, 0.03, 1.20), (0, 0.03, 1.47), 0.034), ((0, 0.22, 1.335), (0, 0.20, 1.525), 0.022), ((0, 0.42, 1.525), (0, 0.40, 1.655), 0.012), ((0, 0.60, 1.735), (0, 0.585, 1.790), 0.003)])
    fin([((0, 0.05, 1.20), (0, 0.05, 1.47), 0.034), ((0, -0.13, 1.315), (0, -0.11, 1.505), 0.022), ((0, -0.29, 1.450), (0, -0.27, 1.575), 0.012), ((0, -0.42, 1.600), (0, -0.41, 1.640), 0.003)])
    for s in (-1, 1):
        fin([((s * 0.255, -0.120, -0.70), (s * 0.270, -0.135, -0.24), 0.030), ((s * 0.50, -0.215, -0.55), (s * 0.49, -0.225, -0.20), 0.022), ((s * 0.76, -0.305, -0.33), (s * 0.73, -0.312, -0.09), 0.014), ((s * 0.985, -0.385, -0.075), (s * 0.965, -0.385, 0.015), 0.004)])
        fin([((s * 0.130, -0.185, 0.40), (s * 0.120, -0.150, 0.60), 0.014), ((s * 0.255, -0.275, 0.555), (s * 0.235, -0.255, 0.665), 0.004)])
        eye = shark_skin(-1.285, s * 104, -0.004)
        m.loft([[eye + 0.026 * np.array([s * math.sin(p), math.cos(p) * math.cos(q), math.cos(p) * math.sin(q)]) for q in np.linspace(0, 2 * math.pi, 12, endpoint=False)] for p in (0.0, 0.5, 1.0, 1.45)],
               [0.1, 0.3, 0.6, 1.0], [k / 12 for k in range(13)], (0, 0, 1))
    return m, 50


# ---------------------------------------------------------------- shapes for the icons only

def icon_timber():
    m, rng = Mesh(), random.Random(21)
    boards(m, [(1.20, 0.25, 0.12, rot("y", 0), (0.04, 0.06, 0.15)), (1.16, 0.25, 0.12, rot("y", 0), (-0.03, 0.06, -0.15)), (1.18, 0.25, 0.12, rot("y", 14), (0.0, 0.185, 0.0))], rng)
    return m, 28


def icon_scrap():
    """A cog, a bent plate and a bit of pipe."""
    m = Mesh()
    teeth, outer, inner = 10, 0.30, 0.235
    rim = []
    for k in range(teeth):
        for part, r in ((-0.30, inner), (-0.17, outer), (0.17, outer), (0.30, inner)):
            a = 2 * math.pi * (k + part) / teeth
            rim.append((r * math.cos(a), r * math.sin(a)))
    n = len(rim)
    hole = [(0.085 * math.cos(2 * math.pi * k / n), 0.085 * math.sin(2 * math.pi * k / n)) for k in range(n)]
    t = 0.055
    cog = Mesh()
    verts = [np.array([x, y, z]) for z in (t, -t) for x, y in rim] + [np.array([x, y, z]) for z in (t, -t) for x, y in hole]
    f, uv = [], []
    for k in range(n):
        j = (k + 1) % n
        for q in ((k, k + n, j + n, j), (k, j, j + 2 * n, k + 2 * n), (k + n, k + 3 * n, j + 3 * n, j + n), (k + 2 * n, j + 2 * n, j + 3 * n, k + 3 * n)):
            f.append(tuple(reversed(q)) if q[0] == k and q[1] == k + n else q)
            uv.append([(verts[i][0] * 1.3 + 0.4, verts[i][1] * 1.3 + verts[i][2]) for i in f[-1]])
    cog.add(verts, f, uv)
    m.merge(cog, rot("y", 14) @ rot("x", -16), (0.06, 0.30, 0.02))
    for z, (x0, y0), (x1, y1) in ((0, (-0.42, 0.02), (-0.06, 0.05)), (0, (-0.42, 0.02), (-0.47, 0.40))):   # an angle plate
        d = unit([x1 - x0, y1 - y0, 0])
        up = np.array([-d[1], d[0], 0])
        c = np.array([(x0 + x1) / 2, (y0 + y1) / 2, 0.10])
        m.box((math.hypot(x1 - x0, y1 - y0), 0.035, 0.30), c, np.stack([d, up, [0, 0, 1]], axis=1), 1.4)
    m.tube([(-0.30, 0.055, 0.36), (0.10, 0.055, 0.40), (0.44, 0.055, 0.30)], 0.055, 10, 1.4)
    return m, 35


def icon_drop():
    m = Mesh()
    lathe(m, [(0.004 + 0.385 * math.sin(t) * math.sin(t / 2) ** 2, 0.5 + 0.5 * math.cos(t)) for t in np.linspace(0, math.pi, 26)], 36)
    return m, 60


def icon_shine(x, y, z, wide, tall, lean):
    """The white glint that makes a drop look wet."""
    m = Mesh()
    r = rot("z", lean)
    rim = [r @ np.array([wide * math.cos(a) + 0.35 * wide * math.sin(a) ** 2, tall * math.sin(a), 0]) + np.array([x, y, z]) for a in np.linspace(0, 2 * math.pi, 18, endpoint=False)]
    m.add(rim, [tuple(range(18))], [[(0.05, 1)] * 18], (1.0, 1.0, 1.0))
    return m, 60


def icon_heart():
    m = Mesh()
    line = []
    for t in np.linspace(0, 2 * math.pi, 40, endpoint=False):
        line.append((0.030 * 16 * math.sin(t) ** 3, 0.030 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))))
    rings, us = [], []
    for z, s in ((-0.20, 0.35), (-0.17, 0.70), (-0.09, 0.94), (0.0, 1.0), (0.09, 0.94), (0.17, 0.70), (0.20, 0.35)):
        rings.append([np.array([x * s, y * s + 0.02 * (1 - s), z]) for x, y in line])
        us.append(z)
    m.loft(rings, us, [k * 0.05 for k in range(41)], (0.93, 0.17, 0.15))
    return m, 60


# ---------------------------------------------------------------- the textures

def patches(big, seed, wide):
    """Soft blotches that join up at the edges, about -2 to 2."""
    f = np.fft.fftfreq(big)[:, None] ** 2 + np.fft.fftfreq(big)[None] ** 2
    cloud = np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).standard_normal((big, big))) * np.exp(-f * (2 * np.pi * wide) ** 2 / 2)).real
    return cloud / cloud.std()


def iron(path, size=512):
    """Old steel: grey, with rust in patches, dark pits and bright scratches."""
    from PIL import Image, ImageDraw, ImageFilter
    big, dice = size * 2, random.Random(5)
    rust, wear, pits = patches(big, 14, 22) + 0.35 * patches(big, 15, 5), patches(big, 16, 14), patches(big, 17, 4)
    grey, dull, brown, dark = (np.array(c, float) for c in ((172, 180, 186), (132, 141, 150), (150, 84, 47), (92, 47, 30)))
    img = np.where((wear > 0.5)[..., None], dull, grey)
    img = np.where((rust > 0.75)[..., None], brown, img)
    img = np.where(((rust > 1.35) | ((rust > 0.62) & (rust < 0.75)))[..., None], dark, img)
    img = np.where((pits > 2.3)[..., None], np.array((40, 32, 30), float), img)
    img = Image.fromarray(img.astype(np.uint8))
    draw = ImageDraw.Draw(img)
    for i in range(80):
        x, y, a, long = dice.uniform(0, big), dice.uniform(0, big), dice.gauss(0.5, 0.6), dice.uniform(20, 110)
        shade = dice.choice([(222, 228, 230), (222, 228, 230), (52, 44, 44)])
        for ox in (-big, 0, big):
            for oy in (-big, 0, big):
                draw.line([(x + ox, y + oy), (x + ox + math.cos(a) * long, y + oy + math.sin(a) * long)], fill=shade, width=dice.choice([2, 2, 3]))
    img.filter(ImageFilter.GaussianBlur(0.8)).resize((size, size), Image.LANCZOS).save(path, quality=88)


def scuffed(path, size=512):
    """Plain grey with worn patches and pen scratches, for anything that gets its colour from the mesh."""
    from PIL import Image, ImageDraw, ImageFilter
    big = size * 2
    cloud = patches(big, 4, 26)
    tone = 0.93 - 0.075 * (cloud > 0.75) - 0.075 * (cloud > 1.55) + 0.045 * (cloud < -1.0)
    img = Image.fromarray((tone * 255).clip(0, 255).astype(np.uint8)).convert("L")
    draw = ImageDraw.Draw(img)
    dice = random.Random(8)

    def stroke(x, y, a, long, wide, shade):
        for ox in (-big, 0, big):
            for oy in (-big, 0, big):
                draw.line([(x + ox, y + oy), (x + ox + math.cos(a) * long, y + oy + math.sin(a) * long)], fill=shade, width=wide)
    for i in range(95):
        a = dice.gauss(0.5, 0.7)
        stroke(dice.uniform(0, big), dice.uniform(0, big), a, dice.uniform(12, 90), dice.choice([1, 2, 2, 3]), dice.choice([70, 90, 120, 255, 255]))
    for i in range(16):   # little groups of pen hatching
        x, y, a = dice.uniform(0, big), dice.uniform(0, big), dice.uniform(0.6, 1.0)
        for k in range(dice.randint(4, 8)):
            stroke(x + k * 11, y + dice.uniform(-6, 6), a, dice.uniform(24, 52), 2, 95)
    img.filter(ImageFilter.GaussianBlur(0.8)).resize((size, size), Image.LANCZOS).convert("RGB").save(path, quality=88)


def fabric(folder):
    """The flag's cloth without its blue, so the mesh can say what colour a thing is."""
    from PIL import Image, ImageOps
    grey = ImageOps.autocontrast(Image.open(os.path.join(folder, "cloth.webp")).convert("L"), cutoff=(0.5, 2))
    tone = np.asarray(grey).astype(float) / 255
    tone = np.where(tone > 0.45, 0.80 + 0.20 * (tone - 0.45) / 0.55, 0.30 + 0.50 * tone / 0.45)   # flat colour, with only the dark strokes kept dark
    Image.fromarray((tone * 255).astype(np.uint8)).convert("RGB").save(os.path.join(folder, "fabric.webp"), quality=88)


THINGS = {
    "hook_iron": hook_iron, "hook_rope": hook_rope, "spear_wood": spear_wood, "spear_iron": spear_iron, "spear_rope": spear_rope,
    "hammer_wood": hammer_wood, "hammer_iron": hammer_iron, "glove_right": lambda: glove(1), "glove_left": lambda: glove(-1),
    "sleeve_right": lambda: sleeve(1), "sleeve_left": lambda: sleeve(-1),
    "adrift_plank": adrift_plank, "adrift_pallet": adrift_pallet, "adrift_rope": adrift_rope, "bag_cloth": bag_cloth, "bag_strap": bag_strap,
    "deck_bitten_1": lambda: deck_bitten(1), "deck_bitten_2": lambda: deck_bitten(2),
    "still_wood": still_wood, "still_rope": still_rope, "still_basin": still_basin, "still_cover": still_cover, "still_ribs": still_ribs,
    "bottle": bottle, "bottle_cap": bottle_cap, "bottle_water": bottle_water, "net_wood": net_wood, "net_rope": net_rope, "guard_rope": guard_rope,
    "bunk_wood": bunk_wood, "bunk_cloth": bunk_cloth, "mast_rope": mast_rope, "shark": shark,
}

ICONS = {"icon_timber": icon_timber, "icon_scrap": icon_scrap, "icon_drop": icon_drop, "icon_heart": icon_heart,
         "icon_drop_shine": lambda: icon_shine(-0.135, 0.36, 0.32, 0.034, 0.105, -14), "icon_heart_shine": lambda: icon_shine(-0.235, 0.175, 0.26, 0.036, 0.092, -42)}

if __name__ == "__main__":
    models, textures, *names = sys.argv[1:]
    if not names or "scuffed" in names:
        scuffed(os.path.join(textures, "scuffed.webp"))
    if not names or "iron" in names:
        iron(os.path.join(textures, "iron.webp"))
    if not names or "fabric" in names:
        fabric(textures)
    for_icons = os.path.join(models, "..", "..", "workshop", "models")
    os.makedirs(for_icons, exist_ok=True)
    for folder, shapes in ((models, THINGS), (for_icons, ICONS)):
        for name in shapes:
            if not names or name in names:
                mesh, smooth = shapes[name]()
                path = os.path.join(folder, name + ".obj")
                print("%s: %d tris, %d KB" % (name, mesh.save(path, smooth), os.path.getsize(path) // 1024))
