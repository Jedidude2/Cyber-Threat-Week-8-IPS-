"""Build what divers use: the head torch, the lift bag, the heavy things on the sea bed, and the air pump with its hose.

Usage:  python make_dive.py <models folder> [name ...]

Everything is painted from goods.webp (tools/bench_textures.py) and gets its colour from the mesh.
"""
import math
import random
import sys
import numpy as np
from make_goods import build, cu, cv, hollow, rod, skin, slab, spin
from meshkit import Mesh, rot, unit
from make_things import ring

WHITE = (1, 1, 1)
RUST, RUST_DARK = (0.60, 0.30, 0.16), (0.36, 0.19, 0.12)
IRON, DARK = (0.42, 0.45, 0.47), (0.15, 0.16, 0.18)
WOOD, WOOD_DARK = (0.60, 0.43, 0.27), (0.40, 0.27, 0.17)
BRASS = (0.96, 0.70, 0.26)
RUBBER = (0.17, 0.17, 0.18)
WEED = (0.28, 0.38, 0.14)
SHELL = (0.90, 0.86, 0.74)


def disc(m, at, r, thick, axis, c="plain", colour=WHITE, sides=14):
    """A short round bar along x, y or z."""
    d = {"x": np.array([1.0, 0, 0]), "y": np.array([0, 1.0, 0]), "z": np.array([0, 0, 1.0])}[axis] * thick / 2
    at = np.asarray(at, float)
    rod(m, [at - d, at + d], r, c, colour, sides)


def barnacles(m, spots, seed, size=0.026):
    """Little cones with a hole in the top. spots: [place, which way it faces]."""
    rng = random.Random(seed)
    for at, n in spots:
        n = unit(n)
        a = unit(np.cross(n, [0.3, 1, 0.2]))
        b = np.cross(n, a)
        r = size * rng.uniform(0.6, 1.35)
        at = np.asarray(at, float)
        rings = [[at + n * h * r + (a * math.cos(t) + b * math.sin(t)) * w * r for t in np.linspace(0, 2 * math.pi, 7, endpoint=False)] for w, h in ((1.0, -0.2), (0.72, 0.55), (0.40, 0.95), (0.20, 0.70))]
        shade = rng.uniform(0.75, 1.0)
        skin(m, rings, "shell", [tuple(x * shade for x in SHELL)] * 3 + [(0.20, 0.18, 0.15)])


def on_box(rng, half, count, sides=("top", "x", "-x", "z", "-z")):
    out = []
    for _ in range(count):
        s = rng.choice(sides)
        a, b = rng.uniform(-0.92, 0.92), rng.uniform(-0.92, 0.92)
        x, y, z = half
        out.append({"top": ((a * x, y, b * z), (0, 1, 0)), "x": ((x, a * y, b * z), (1, 0, 0)), "-x": ((-x, a * y, b * z), (-1, 0, 0)),
                    "z": ((a * x, b * y, z), (0, 0, 1)), "-z": ((a * x, b * y, -z), (0, 0, -1))}[s])
    return out


# ---------------------------------------------------------------- the head torch, where it sits on a head whose bone is at 0, 0, 0

def torch_strap():
    m = Mesh()
    at = np.array([0, 0.157, -0.039])
    n = 26
    rings = []
    for k in range(n + 1):
        a = 2 * math.pi * k / n
        out = np.array([math.sin(a), 0, -math.cos(a)])
        mid = at + out * np.array([0.105, 1, 0.119]) + [0, -0.010 * math.cos(a), 0]
        w = 0.013
        rings.append([mid + out * 0.0018 + [0, w, 0], mid + out * 0.0045 + [0, w, 0], mid + out * 0.0045 + [0, -w, 0], mid + out * 0.0018 + [0, -w, 0]])
    skin(m, rings, "weave", (0.86, 0.24, 0.10), caps=False)
    return m, 40


def torch_lamp():
    m = Mesh()
    at = np.array([0, 0.147, -0.170])
    slab(m, (0.058, 0.040, 0.020), at + [0, 0, 0.004], c="plain", colour=DARK)
    disc(m, at + [0, 0.002, -0.020], 0.0245, 0.032, "z", "plain", (0.96, 0.62, 0.12), 14)
    disc(m, at + [0, 0.002, -0.037], 0.0275, 0.008, "z", "steel", (0.75, 0.78, 0.80), 14)
    disc(m, at + [0.020, 0.024, 0.0], 0.006, 0.010, "y", "plain", (0.80, 0.16, 0.10), 8)
    # the box for the battery, at the back of the head
    slab(m, (0.062, 0.034, 0.022), (0, 0.170, 0.086), c="plain", colour=DARK)
    return m, 40


def torch_lens():
    m = Mesh()
    at = np.array([0, 0.149, -0.0415 - 0.170])
    rings = [[at + [r * math.cos(t), r * math.sin(t), -h] for t in np.linspace(0, 2 * math.pi, 14, endpoint=False)] for r, h in ((0.0235, 0.0), (0.018, 0.004), (0.008, 0.006))]
    m.loft(rings, [0, 0.5, 1], list(np.linspace(0, 1, 15)), WHITE)
    return m, 60


# ---------------------------------------------------------------- the lift bag. The ring that it is tied by is at 0, 0, 0, and it stands up from there

def lift_bag():
    """The cloth, full of air. The game squeezes it in while there is less in it."""
    m = Mesh()
    gold, dark = (1.0, 0.62, 0.10), (0.16, 0.19, 0.24)
    prof = [(0.05, 1.215), (0.16, 1.185), (0.265, 1.105), (0.335, 0.985), (0.355, 0.860), (0.340, 0.745), (0.290, 0.625), (0.225, 0.520), (0.180, 0.450), (0.170, 0.435)]
    spin(m, prof, "weave", [gold, gold, gold, gold, dark, dark, gold, gold, dark, dark], 20, turns=4)
    hollow(m, [(0.165, 0.437), (0.215, 0.525), (0.10, 0.60)], "weave", (0.10, 0.10, 0.12), 20)
    return m, 50


def lift_ropes():
    m = Mesh()
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        d = np.array([math.cos(a), 0, math.sin(a)])
        rod(m, [d * 0.350 + [0, 0.88, 0], d * 0.344 + [0, 0.745, 0], d * 0.228 + [0, 0.52, 0], d * 0.172 + [0, 0.435, 0], d * 0.085 + [0, 0.20, 0], [0, 0.03, 0]], 0.011, "plain", (0.93, 0.90, 0.80), 6)
    rod(m, ring((0, 0, 0), (0, 0, 1), 0.040, 12) + [ring((0, 0, 0), (0, 0, 1), 0.040, 12)[0]], 0.011, "steel", (0.95, 0.95, 1.0), 7, caps=False)
    return m, 45


# ---------------------------------------------------------------- heavy things. The middle of each is at 0, 0, 0, and it lies as it would on the bottom

def salvage_crate():
    m = Mesh()
    x, y, z = 0.36, 0.25, 0.47
    rng = random.Random(4)
    for s in (-1, 1):                               # boards
        for k in range(3):
            h = -y + (k + 0.5) * 2 * y / 3
            t = rng.uniform(0.8, 1.1)
            slab(m, (0.030, 2 * y / 3 - 0.012, 2 * z), (s * (x - 0.015), h, 0), rot("x", rng.uniform(-0.8, 0.8)), "husk", tuple(v * t for v in WOOD))
            slab(m, (2 * x - 0.02, 2 * y / 3 - 0.012, 0.030), (0, h, s * (z - 0.015)), rot("z", rng.uniform(-0.8, 0.8)), "husk", tuple(v * t * 0.95 for v in WOOD))
    for k in range(5):
        t = rng.uniform(0.75, 1.1)
        slab(m, (2 * x + 0.02, 0.028, 2 * z / 5 - 0.010), (0, y + 0.004, -z + (k + 0.5) * 2 * z / 5), rot("y", rng.uniform(-0.7, 0.7)), "husk", tuple(v * t for v in WOOD))
    slab(m, (2 * x - 0.03, 0.03, 2 * z - 0.03), (0, -y + 0.015, 0), c="husk", colour=WOOD_DARK)
    for zz in (-z * 0.62, z * 0.62):                # iron bands
        slab(m, (2 * x + 0.030, 0.008, 0.055), (0, y + 0.022, zz), c="steel", colour=RUST)
        for s in (-1, 1):
            slab(m, (0.010, 2 * y + 0.03, 0.055), (s * (x + 0.004), 0.006, zz), c="steel", colour=RUST)
    for sx in (-1, 1):
        for sz in (-1, 1):
            slab(m, (0.060, 2 * y + 0.02, 0.060), (sx * (x - 0.022), 0.0, sz * (z - 0.022)), c="husk", colour=WOOD_DARK)
    rod(m, ring((0, y + 0.050, 0), (1, 0, 0), 0.050, 10) + [ring((0, y + 0.050, 0), (1, 0, 0), 0.050, 10)[0]], 0.011, "steel", RUST_DARK, 7, caps=False)
    barnacles(m, on_box(rng, (x + 0.004, y + 0.016, z + 0.002), 34), 9)
    return m, 35


def strongbox():
    """An iron-bound chest with a curved lid."""
    m = Mesh()
    x, y, z = 0.30, 0.17, 0.44
    rng = random.Random(8)
    slab(m, (2 * x, 2 * y, 2 * z), (0, -0.06, 0), c="husk", colour=WOOD_DARK)
    arc = [np.array([x * 1.02 * math.cos(a), -0.06 + y + 0.17 * math.sin(a), 0]) for a in np.linspace(math.pi, 0, 9)] + [np.array([0, -0.06 + y - 0.01, 0])]
    skin(m, [[p + [0, 0, zz] for p in arc] for zz in (-z, z)], "husk", WOOD)
    for zz in (-z * 0.80, 0.0, z * 0.80):
        path = [np.array([-x - 0.010, -0.06 - y, zz])] + [np.array([(x + 0.012) * math.cos(a), -0.06 + y + 0.182 * math.sin(a), zz]) for a in np.linspace(math.pi, 0, 9)] + [np.array([x + 0.010, -0.06 - y, zz])]
        rings = []
        for p in path:
            out = unit(p * [1, 1, 0] - np.array([0, -0.02, 0]))
            rings.append([p + [0, 0, -0.030], p + out * 0.008 + [0, 0, -0.030], p + out * 0.008 + [0, 0, 0.030], p + [0, 0, 0.030]])
        skin(m, rings, "steel", RUST)
    slab(m, (0.024, 0.12, 0.11), (x + 0.012, 0.10, 0.0), c="steel", colour=BRASS)
    disc(m, (x + 0.026, 0.085, 0.0), 0.017, 0.008, "x", "plain", DARK, 10)
    for s in (-1, 1):
        rod(m, [(-0.10, -0.02, s * (z + 0.012)), (-0.09, -0.07, s * (z + 0.045)), (0.09, -0.07, s * (z + 0.045)), (0.10, -0.02, s * (z + 0.012))], 0.012, "steel", RUST, 7)
    barnacles(m, on_box(rng, (x + 0.004, 0.14, z), 14, ("-x", "z", "-z")) + [((0.16, 0.27, 0.2), (0.4, 1, 0)), ((-0.12, 0.275, -0.18), (-0.2, 1, 0)), ((-0.17, 0.26, -0.13), (-0.4, 1, 0))], 5)
    return m, 35


def engine_block():
    """The engine out of a fishing boat, four cylinders in a row."""
    m = Mesh()
    rng = random.Random(3)
    slab(m, (0.42, 0.36, 0.80), (0, -0.04, 0), c="grit", colour=RUST)
    slab(m, (0.34, 0.12, 0.72), (0, -0.27, 0.02), c="grit", colour=RUST_DARK)                 # the sump
    slab(m, (0.36, 0.10, 0.78), (0, 0.185, 0), c="grit", colour=(0.30, 0.38, 0.36))           # the head
    slab(m, (0.22, 0.075, 0.70), (0.02, 0.265, 0), c="plain", colour=(0.20, 0.42, 0.40))      # the cover over the valves
    disc(m, (0.02, 0.315, -0.20), 0.035, 0.040, "y", "plain", DARK, 10)
    for k in range(4):                                                                        # pipes out to the side, and a pot to catch them
        zz = -0.28 + k * 0.187
        rod(m, [(0.17, 0.175, zz), (0.27, 0.170, zz), (0.305, 0.10, zz), (0.300, 0.02, zz + 0.02)], [0.030, 0.030, 0.028, 0.026], "steel", RUST_DARK, 8)
        rod(m, [(-0.17, 0.20, zz), (-0.235, 0.235, zz), (-0.25, 0.30, zz)], 0.011, "plain", DARK, 6)
    rod(m, [(0.300, 0.005, -0.33), (0.300, 0.005, 0.36), (0.290, -0.03, 0.44)], 0.050, "steel", RUST, 9)
    disc(m, (0, -0.08, 0.435), 0.215, 0.055, "z", "steel", RUST, 20)                          # the flywheel
    disc(m, (0, -0.08, 0.470), 0.085, 0.030, "z", "steel", IRON, 12)
    disc(m, (0, -0.10, -0.43), 0.100, 0.045, "z", "steel", IRON, 14)                          # the pulley and the fan's hub
    disc(m, (0.02, 0.10, -0.43), 0.060, 0.040, "z", "steel", RUST, 12)
    disc(m, (-0.27, -0.02, 0.10), 0.075, 0.26, "z", "plain", (0.50, 0.24, 0.12), 12)          # the starter and the filter
    disc(m, (-0.26, -0.12, -0.22), 0.055, 0.16, "y", "plain", (0.72, 0.46, 0.14), 12)
    for s in (-1, 1):
        for zz in (-0.26, 0.26):
            slab(m, (0.12, 0.03, 0.10), (s * 0.255, -0.17, zz), c="steel", colour=RUST_DARK)
    rod(m, ring((0, 0.345, 0.12), (1, 0, 0), 0.055, 10) + [ring((0, 0.345, 0.12), (1, 0, 0), 0.055, 10)[0]], 0.013, "steel", IRON, 7, caps=False)
    barnacles(m, on_box(rng, (0.21, 0.13, 0.38), 16, ("x", "-x")) + on_box(rng, (0.17, 0.236, 0.36), 9, ("top",)), 2, 0.028)
    return m, 38


def ships_anchor():
    """A big old anchor, lying flat. Its ring is at -z."""
    m = Mesh()
    rng = random.Random(6)
    rod(m, [(0, 0, -0.62), (0, 0, 0.0), (0, 0, 0.60)], [0.042, 0.050, 0.062], "steel", RUST, 8, squash=(1.0, 0.75, 1.0))
    arc = [np.array([math.sin(a) * 0.55, 0, 0.60 - (1 - math.cos(a)) * 0.62]) for a in np.linspace(-1.12, 1.12, 13)]
    rod(m, arc, [0.026, 0.034, 0.042, 0.050, 0.056, 0.060, 0.064, 0.060, 0.056, 0.050, 0.042, 0.034, 0.026], "steel", RUST, 8, squash=(1.0, 0.8, 1.0))
    for s in (-1, 1):                                # the palms
        tip = np.array([s * 0.485, 0, 0.27])
        slab(m, (0.045, 0.21, 0.20), tip, rot("y", s * 32), "steel", RUST_DARK)
    rod(m, [(0, -0.46, -0.50), (0, 0.0, -0.50), (0, 0.46, -0.50)], [0.026, 0.040, 0.026], "husk", WOOD_DARK, 8)
    rod(m, ring((0, 0, -0.70), (0, 1, 0), 0.085, 12) + [ring((0, 0, -0.70), (0, 1, 0), 0.085, 12)[0]], 0.020, "steel", RUST_DARK, 7, caps=False)
    spots = []
    for _ in range(22):
        k = rng.uniform(-0.55, 0.5)
        a = rng.uniform(0, 2 * math.pi)
        spots.append(((0.050 * math.cos(a), 0.038 * math.sin(a), k), (math.cos(a), math.sin(a), 0)))
    barnacles(m, spots, 7)
    return m, 40


# ---------------------------------------------------------------- the pump. The deck is at y = 0 and its back is towards -z

def pump_wood():
    m = Mesh()
    for k, xx in enumerate((-0.27, 0.0, 0.27)):
        slab(m, (0.255, 0.045, 0.80), (xx, 0.055, -0.08), rot("y", (-0.4, 0.3, -0.2)[k]), "husk", tuple(v * (0.95, 1.08, 1.0)[k] for v in WOOD))
    for zz in (-0.40, 0.24):
        slab(m, (0.80, 0.035, 0.09), (0, 0.018, zz), c="husk", colour=WOOD_DARK)
    for s in (-1, 1):                                # the two posts that carry the beam
        slab(m, (0.060, 0.76, 0.085), (s * 0.085, 0.45, -0.08), rot("z", s * 2.5), "husk", WOOD)
        rod(m, [(s * 0.095, 0.09, -0.08), (s * 0.30, 0.09, -0.08), (s * 0.115, 0.34, -0.08)], 0.018, "husk", WOOD_DARK, 6)
    return m, 35


def pump_beam():
    """The rocking beam, with a bar to hold at the front. It turns about 0, 0, 0."""
    m = Mesh()
    slab(m, (0.075, 0.085, 1.02), (0, 0, 0.06), c="husk", colour=(0.66, 0.47, 0.30))
    rod(m, [(-0.27, 0.02, 0.60), (0.0, 0.02, 0.60), (0.27, 0.02, 0.60)], 0.0175, "husk", (0.70, 0.50, 0.32), 9)
    for zz in (-0.26, 0.26):
        rod(m, [(0, -0.02, zz), (0, -0.16, zz)], 0.016, "steel", IRON, 7)
    disc(m, (0, 0, 0), 0.026, 0.25, "x", "steel", IRON, 10)
    return m, 35


def pump_skin():
    """One leather bellows, a metre high, so the game can fold it."""
    m = Mesh()
    n = 16
    rings = []
    for i, k in enumerate((0.92, 1.05, 0.88, 1.05, 0.88, 1.05, 0.88, 1.05, 0.92)):
        rings.append([np.array([0.115 * k * math.cos(a), i / 8, 0.115 * k * math.sin(a)]) for a in (2 * math.pi * j / n for j in range(n))])
    skin(m, rings, "hide", (0.60, 0.35, 0.20))
    return m, 25


def pump_iron():
    m = Mesh()
    for zz in (-0.34, 0.18):                         # a plate and a pipe under each bellows
        disc(m, (0, 0.088, zz), 0.130, 0.020, "y", "steel", IRON, 16)
    rod(m, [(0.05, 0.10, -0.34), (0.20, 0.105, -0.34), (0.27, 0.12, -0.30), (0.27, 0.15, -0.20)], 0.018, "steel", BRASS, 8)
    rod(m, [(0.05, 0.10, 0.18), (0.20, 0.105, 0.18), (0.27, 0.12, 0.10), (0.27, 0.15, 0.0)], 0.018, "steel", BRASS, 8)
    spin(m, [(0.02, 0.62), (0.075, 0.605), (0.105, 0.56), (0.112, 0.50), (0.112, 0.22), (0.105, 0.16), (0.06, 0.125), (0.02, 0.12)], "steel", BRASS, 18, at=(0.27, 0, -0.10))
    for y in (0.23, 0.36, 0.49):
        spin(m, [(0.108, y - 0.012), (0.117, y - 0.008), (0.117, y + 0.008), (0.108, y + 0.012)], "steel", (0.80, 0.52, 0.18), 18, at=(0.27, 0, -0.10), caps=False)
    rod(m, [(0.27, 0.60, -0.10), (0.27, 0.70, -0.10), (0.27, 0.715, -0.085)], 0.014, "steel", IRON, 7)
    disc(m, (0.27, 0.755, -0.075), 0.062, 0.034, "z", "steel", BRASS, 18)
    disc(m, (0.27, 0.755, -0.055), 0.054, 0.006, "z", "plain", (0.96, 0.94, 0.84), 18)
    # the hook that the hose hangs on
    rod(m, [(-0.30, 0.08, -0.36), (-0.30, 0.62, -0.36), (-0.30, 0.66, -0.33), (-0.30, 0.66, -0.20), (-0.30, 0.69, -0.18)], 0.017, "steel", IRON, 8)
    return m, 35


def pump_needle():
    """The hand of the dial, straight up. It turns about 0, 0, 0."""
    m = Mesh()
    slab(m, (0.006, 0.050, 0.004), (0, 0.018, 0), c="plain", colour=(0.72, 0.10, 0.07))
    return m, 40


def hose_coil():
    """What is left of the hose, on its hook. The game makes it smaller as it runs out."""
    m = Mesh()
    path = []
    turns = 5
    for k in range(turns * 14 + 1):
        a = 2 * math.pi * k / 14
        wob = 0.012 * math.sin(k * 1.7)
        path.append(np.array([0.030 * (k / (turns * 14) * 2 - 1) + 0.008 * math.sin(k * 0.9), -0.20 + (0.200 + wob) * math.cos(a), (0.175 + wob) * math.sin(a)]))
    rod(m, path, 0.0145, "plain", (0.92, 0.60, 0.10), 6)
    return m, 50


def mouthpiece():
    """What you breathe through. The part for your mouth is at +z and the hose comes in at -z."""
    m = Mesh()
    disc(m, (0, 0, 0), 0.034, 0.050, "z", "steel", BRASS, 14)
    disc(m, (0, 0, -0.030), 0.024, 0.030, "z", "plain", DARK, 12)
    rod(m, [(0, 0, 0.020), (0, 0, 0.052)], 0.018, "plain", RUBBER, 10, squash=(1.5, 0.8, 1.0))
    slab(m, (0.074, 0.032, 0.010), (0, 0, 0.056), c="plain", colour=RUBBER)
    rod(m, [(0.026, -0.018, 0.0), (0.034, -0.044, 0.006), (0.030, -0.060, 0.016)], 0.012, "plain", DARK, 7)
    return m, 40


def patch():
    """A strip of rubber wound round a hole in the hose."""
    m = Mesh()
    spin(m, [(0.012, -0.05), (0.0245, -0.045), (0.027, 0.0), (0.0245, 0.045), (0.012, 0.05)], "tread", (0.55, 0.55, 0.58), 10)
    return m, 40


DIVE = {f.__name__: f for f in (torch_strap, torch_lamp, torch_lens, lift_bag, lift_ropes, salvage_crate, strongbox, engine_block, ships_anchor,
                                pump_wood, pump_beam, pump_skin, pump_iron, pump_needle, hose_coil, mouthpiece, patch)}


if __name__ == "__main__":
    folder, *names = sys.argv[1:]
    build(folder, DIVE, names)
