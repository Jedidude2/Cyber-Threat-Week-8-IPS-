"""Make what belongs to the hunt for the animals with a name: what they leave behind, what draws them out, what is stuck in them,
and what is left of them for the cabinet. Everything takes its colour from the mesh.

Usage:  python make_hunt_things.py <game folder> [name ...]
"""
import math
import sys
import numpy as np
from meshkit import Mesh, rot, unit

RUST = (0.40, 0.21, 0.12)
IRON = (0.34, 0.33, 0.34)
STEEL = (0.74, 0.76, 0.80)
BRASS = (0.80, 0.60, 0.22)
BONE = (0.90, 0.86, 0.74)
ROPE = (0.55, 0.45, 0.30)
RAW = (0.74, 0.56, 0.36)
RED = (0.80, 0.20, 0.14)
CREAM = (0.90, 0.86, 0.76)
INK = (0.10, 0.09, 0.10)
SAND = (0.80, 0.69, 0.50)


def mix(a, b, t):
    return tuple(np.asarray(a) * (1 - t) + np.asarray(b) * t)


def blob(m, rows, color, sides=10, turn=None, move=(0, 0, 0)):
    """A soft body along z. rows: (z, y, half width, half height). color: one, or a function of the point and the angle."""
    rings = []
    for z, y, rx, ry in rows:
        rings.append([np.array([rx * math.cos(a), y + ry * math.sin(a), z]) for a in np.linspace(0, 2 * math.pi, sides, endpoint=False)])
    cols = [color(p, 2 * math.pi * k / sides) for ring in rings for k, p in enumerate(ring)] if callable(color) else color
    if turn is not None or np.any(move):
        t = np.eye(3) if turn is None else turn
        rings = [[t @ p + np.asarray(move, float) for p in ring] for ring in rings]
    n = len(rings)
    m.loft(rings, [i / (n - 1) * 0.6 for i in range(n)], [k / sides * 0.6 for k in range(sides + 1)], color=cols)


def lathe(m, rows, color, sides=16, turn=None, move=(0, 0, 0)):
    """Turned round the y axis. rows: (y, radius). color: one, or a function of (row, angle)."""
    rings = [[np.array([r * math.cos(a), y, r * math.sin(a)]) for a in np.linspace(0, 2 * math.pi, sides, endpoint=False)] for y, r in rows]
    cols = [color(i, 2 * math.pi * k / sides) for i, ring in enumerate(rings) for k in range(sides)] if callable(color) else color
    if turn is not None or np.any(move):
        t = np.eye(3) if turn is None else turn
        rings = [[t @ p + np.asarray(move, float) for p in ring] for ring in rings]
    n = len(rings)
    m.loft(rings, [i / (n - 1) for i in range(n)], [k / sides for k in range(sides + 1)], color=cols)


def bite(m, at, r, inside, deep=1.0):
    """Take a round piece out of what is there: points inside the ball go to its skin."""
    at = np.asarray(at, float)
    for i, p in enumerate(m.v):
        d = p - at
        far = np.linalg.norm(d)
        if far < r:
            m.v[i] = at + (d / far if far > 1e-6 else np.array([0, -1.0, 0])) * (far + (r - far) * deep)
            m.c[i] = inside
        elif far < r * 1.12:
            m.c[i] = mix(m.c[i], inside, 0.5)


def leaf(m, path, wide, thick, color, edge=None):
    """A flat paddle along a path: a flipper, or the handle of a spoon."""
    path = [np.asarray(p, float) for p in path]
    rings, cols = [], []
    for i, p in enumerate(path):
        t = unit(path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)])
        side = unit(np.cross(np.array([0, 1.0, 0]), t))
        up = np.cross(t, side)
        w, h = wide[i], thick[i]
        rings.append([p + side * w, p + up * h, p - side * w, p - up * h])
        cols += [edge or color, color, edge or color, edge or color]
    n = len(rings)
    m.loft(rings, [i / (n - 1) for i in range(n)], [0, .25, .5, .75, 1], color=cols)


def turtle(folder):
    """A green turtle, not quite a metre long. A piece is missing from the edge of its shell, long healed."""
    m = Mesh()
    shell, light, skin, pale = (0.33, 0.29, 0.16), (0.62, 0.52, 0.27), (0.38, 0.44, 0.33), (0.78, 0.74, 0.56)
    N, R = 30, 10
    rings, cols = [], []

    def outline(a):                                             # x, z. The tail end is narrower
        return 0.33 * math.cos(a) * (1 - 0.10 * math.sin(a)), 0.43 * math.sin(a) * (1.0 + 0.06 * abs(math.sin(a)))
    for i in range(R + 1):                                      # from the top out to the edge, then the belly
        t = i / R
        ring = []
        for k in range(N):
            a = 2 * math.pi * k / N
            x, z = outline(a)
            rr = math.sin(t * math.pi / 2) ** 0.9 + 1e-4
            ring.append(np.array([x * rr, 0.17 * max(math.cos(t * math.pi / 2), 0.0) ** 0.8 + 0.012, z * rr]))
            seam = i in (4, 8) or (i > 0 and k % (6 if i < 4 else 3) == 0)      # plates with light seams between them
            cols.append(light if seam or (i == R and k % 2) else shell)
        rings.append(ring)
    for rr, y in ((0.94, -0.030), (0.70, -0.060), (0.30, -0.070)):
        rings.append([np.array([outline(2 * math.pi * k / N)[0] * rr, y, outline(2 * math.pi * k / N)[1] * rr]) for k in range(N)])
        cols += [pale] * N
    m.loft(rings, [i / len(rings) for i in range(len(rings))], [k / N for k in range(N + 1)], color=cols)
    bite(m, (0.40, 0.03, 0.25), 0.190, (0.88, 0.82, 0.68))
    # head and neck

    def face(p, a):
        return pale if math.sin(a) < -0.3 else skin
    blob(m, [(-0.36, 0.015, 0.075, 0.055), (-0.44, 0.030, 0.062, 0.052), (-0.50, 0.040, 0.070, 0.062), (-0.555, 0.040, 0.066, 0.058), (-0.605, 0.030, 0.044, 0.042), (-0.630, 0.018, 0.018, 0.022)], face, 12)
    for s in (-1, 1):
        blob(m, [(-0.012, 0, .003, .003), (0, 0, .013, .015), (.012, 0, .003, .003)], INK, 8, rot("y", 90 * s), (s * 0.058, 0.052, -0.572))
        # the long front flippers sweep out and back
        leaf(m, [(s * 0.22, -0.010, -0.27), (s * 0.36, 0.000, -0.33), (s * 0.50, -0.010, -0.30), (s * 0.62, -0.040, -0.19), (s * 0.69, -0.070, -0.06)], [0.075, 0.085, 0.078, 0.055, 0.012], [0.022, 0.020, 0.014, 0.010, 0.004], skin, pale)
        leaf(m, [(s * 0.15, -0.015, 0.33), (s * 0.22, -0.020, 0.44), (s * 0.27, -0.030, 0.54)], [0.050, 0.066, 0.020], [0.018, 0.014, 0.005], skin, pale)
    leaf(m, [(0, -0.01, 0.40), (0, -0.015, 0.50)], [0.030, 0.006], [0.015, 0.004], skin)
    m.save(f"{folder}/assets/models/turtle.obj")
    return m


def spine(folder):
    """A ray's spine: flat, pointed, with teeth like a saw that lie backwards, and broken off at the thick end."""
    m = Mesh()
    rings, cols = [], []
    n = 13
    for i in range(n):
        t = i / (n - 1)
        w = 0.0100 * (1 - t) ** 0.6 + 0.0004
        out = w + (0.0042 * (1 - t * 0.6) if i % 2 else 0.0)
        y = 0.20 * t
        down = 0.006 if i % 2 else 0.0
        rings.append([np.array([out, y - down, 0]), np.array([0, y, 0.0032 * (1 - t) + 0.0003]), np.array([-out, y - down, 0]), np.array([0, y, -0.0032 * (1 - t) - 0.0003])])
        cols += [(0.46, 0.33, 0.26) if i == 0 else mix((0.62, 0.50, 0.38), BONE, min(t * 5, 1))] * 4
    m.loft(rings, [i / n for i in range(n)], [0, .25, .5, .75, 1], color=cols)
    m.save(f"{folder}/assets/models/ray_spine.obj", smooth=20)
    return m


def spoon(folder):
    """A tablespoon that hangs by a wire, and is bent from being hung on to."""
    m = Mesh()
    blob(m, [(-0.030, 0.0, 0.002, 0.001), (-0.024, -0.002, 0.012, 0.0022), (-0.010, -0.005, 0.0195, 0.0030), (0.006, -0.006, 0.0205, 0.0032), (0.022, -0.003, 0.0145, 0.0026), (0.032, 0.0, 0.0055, 0.0020)], STEEL, 12)
    leaf(m, [(0, 0.0, 0.028), (0, 0.004, 0.060), (0.002, 0.004, 0.092), (0.006, -0.002, 0.122), (0.010, -0.012, 0.142)], [0.0045, 0.0040, 0.0050, 0.0080, 0.0060], [0.0022, 0.0018, 0.0016, 0.0015, 0.0010], STEEL)
    m.tube([(0.010, -0.012, 0.139), (0.010, 0.002, 0.150), (0.006, 0.012, 0.146)], 0.0014, sides=5, color=IRON)
    m.save(f"{folder}/assets/models/spoon_bent.obj")
    return m


def plate(folder):
    """A hub cap off some old car, polished until it hurts to look at. It hangs on edge from a ring."""
    m = Mesh()
    turn = rot("x", 90)
    lathe(m, [(0.000, 0.002), (0.020, 0.030), (0.024, 0.052), (0.012, 0.062), (0.010, 0.112), (0.022, 0.124), (0.022, 0.140), (0.010, 0.150), (-0.004, 0.148), (-0.002, 0.110), (-0.004, 0.002)],
          lambda i, a: (0.96, 0.97, 1.0) if i in (1, 2, 6) else (STEEL if i < 8 else IRON), 28, turn, (0, -0.16, 0))
    for k in range(8):                                          # pressed ribs
        a = 45 * k
        m.box((0.036, 0.008, 0.006), rot("z", a) @ np.array([0.088, 0, 0.0]) + np.array([0, -0.16, -0.012]), rot("z", a), color=(0.52, 0.54, 0.58))
    m.tube([(0.018 * math.cos(a), 0.008 + 0.018 * math.sin(a), 0) for a in np.linspace(0, 2 * math.pi, 9)[:-1]], 0.0030, sides=6, color=IRON, loop=True)
    m.save(f"{folder}/assets/models/bright_plate.obj")
    return m


def clock(folder):
    """An alarm clock with two bells on top, shut up in a preserving jar so that it goes on ticking under water."""
    m = Mesh()
    turn = rot("x", 90)                                         # its face looks to -z, so it is built along y and laid over
    lathe(m, [(-0.030, 0.002), (-0.030, 0.050), (-0.024, 0.060), (0.020, 0.060), (0.027, 0.056)], RED, 20, turn)
    lathe(m, [(-0.0310, 0.052), (-0.0325, 0.002)], CREAM, 20, turn)
    lathe(m, [(-0.024, 0.061), (-0.033, 0.061), (-0.033, 0.053), (-0.025, 0.053)], BRASS, 20, turn)
    front = np.min([p[2] for p in m.v]) if abs(min(p[2] for p in m.v)) > abs(max(p[2] for p in m.v)) else np.max([p[2] for p in m.v])
    face = math.copysign(abs(front) + 0.0012, front)
    for k in range(12):
        a = math.pi / 6 * k
        m.box((0.0035, 0.010 if k % 3 == 0 else 0.006, 0.002), (0.045 * math.sin(a), 0.045 * math.cos(a), face), rot("z", -math.degrees(a)), color=INK)
    m.box((0.0045, 0.030, 0.002), (0.0085, 0.010, face), rot("z", -40), color=INK)
    m.box((0.0035, 0.040, 0.002), (-0.012, 0.0145, face * 1.02), rot("z", 38), color=INK)
    for s in (-1, 1):
        lathe(m, [(0.0, 0.026), (0.010, 0.025), (0.020, 0.016), (0.025, 0.002)], BRASS, 12, rot("z", -28 * s), (0.030 * s, 0.056, 0))
        m.tube([(0.030 * s, -0.045, 0.0), (0.044 * s, -0.074, 0.012)], 0.005, sides=6, color=BRASS)
    m.tube([(0, 0.058, 0), (0, 0.082, 0)], 0.003, sides=6, color=IRON)
    m.box((0.020, 0.010, 0.008), (0, 0.084, 0), color=IRON)
    m.save(f"{folder}/assets/models/ticker_clock.obj")
    j = Mesh()                                                  # the lid, and the net that it hangs in. The glass is its own mesh
    lathe(j, [(0.100, 0.076), (0.100, 0.084), (0.124, 0.084), (0.128, 0.076), (0.128, 0.002)], BRASS, 20)
    for y in (-0.040, 0.050):
        j.tube([(0.092 * math.cos(a), y, 0.092 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 17)[:-1]], 0.0032, sides=5, color=ROPE, loop=True)
    for k in range(4):
        a = math.pi / 2 * k + .4
        c, s = math.cos(a), math.sin(a)
        j.tube([(0.050 * c, -0.103, 0.050 * s), (0.090 * c, -0.085, 0.090 * s), (0.092 * c, 0.050, 0.092 * s), (0.060 * c, 0.136, 0.060 * s), (0.0, 0.160, 0.0)], 0.0032, sides=5, color=ROPE)
    j.save(f"{folder}/assets/models/ticker_lid.obj")
    g = Mesh()
    lathe(g, [(-0.100, 0.002), (-0.100, 0.076), (-0.092, 0.087), (0.070, 0.087), (0.090, 0.078), (0.100, 0.076)], (1, 1, 1), 20)
    g.save(f"{folder}/assets/models/ticker_jar.obj")
    return m


def harpoon(folder):
    """An iron from an old whaler: a barbed head, a shank that something strong has bent, and a rag of rope. Point towards -z."""
    m = Mesh()
    path = [(0, 0, -0.26), (0, 0.002, -0.10), (0.006, 0.010, 0.05), (0.022, 0.026, 0.18), (0.034, 0.030, 0.30)]
    m.tube(path, [0.0085, 0.0095, 0.0100, 0.0105, 0.0125], sides=8, color=RUST)
    m.tube([(0.034, 0.030, 0.285), (0.038, 0.031, 0.350)], [0.0165, 0.0185], sides=10, color=IRON)
    leaf(m, [(0, 0, -0.395), (0, 0, -0.355), (0, 0, -0.300), (0, 0, -0.255)], [0.002, 0.022, 0.036, 0.010], [0.002, 0.008, 0.010, 0.009], mix(RUST, IRON, .5), STEEL)
    for s in (-1, 1):                                           # the barbs lie back along the shank
        leaf(m, [(s * 0.020, 0, -0.310), (s * 0.040, 0, -0.262), (s * 0.052, 0, -0.215)], [0.012, 0.009, 0.0015], [0.006, 0.005, 0.0015], RUST, STEEL)
    rng = np.random.default_rng(3)
    for k in range(6):                                          # what is left of the line
        a = 2 * math.pi * k / 6
        z = 0.300 + 0.008 * k
        m.tube([(0.035 + 0.019 * math.cos(b), 0.030 + 0.019 * math.sin(b), z + 0.007 * (b - a) / 6.28) for b in np.linspace(a, a + 6.28, 9)], 0.0050, sides=5, color=ROPE)
    for k in range(4):
        d = rng.normal(0, .3, 3)
        m.tube([(0.038, 0.030, 0.345), (0.040 + .03 * d[0], 0.012 + .02 * d[1], 0.385), (0.044 + .06 * d[0], -0.030 + .03 * d[1], 0.410 + .02 * d[2])], [0.0050, 0.0040, 0.0015], sides=5, color=ROPE)
    for k in range(11):                                         # barnacles
        t = rng.random() * 3
        i = min(int(t), 2)
        p = np.asarray(path[i + 1]) * (1 - (t - i)) + np.asarray(path[min(i + 2, 4)]) * (t - i)
        a = rng.random() * 6.28
        out = np.array([math.cos(a), math.sin(a), 0])
        side = np.array([0, 0, 1.0])
        q = p + out * 0.008
        r = 0.006 + 0.004 * rng.random()
        rings = [[q + out * h + (np.cross(out, side) * math.cos(b) + side * math.sin(b)) * w for b in np.linspace(0, 6.28, 7)[:-1]] for h, w in ((0, r), (r * 1.1, r * .55), (r * .8, r * .25))]
        m.loft(rings, [0, .5, 1], [i / 6 for i in range(7)], color=CREAM)
    m.save(f"{folder}/assets/models/old_harpoon.obj")
    return m


def jaw(folder):
    """The jaws of a barracuda as long as a man, wide open, with teeth like nails."""
    m = Mesh()
    rng = np.random.default_rng(5)

    def half(up, long, wide):
        side = [np.array([wide * (1 - t ** 1.7), 0.0, 0.11 - long * t]) for t in np.linspace(0, 1, 9)]      # from the hinge to the tip
        turn = rot("x", 21 if up else -17)
        base = np.array([0, 0.010 if up else -0.010, 0.11])
        for s in (-1, 1):
            pts = [turn @ (p * np.array([s, 1, 1]) - np.array([0, 0, 0.11])) + base for p in side]
            m.tube(pts, [0.0120, 0.0125, 0.0120, 0.0110, 0.0100, 0.0090, 0.0085, 0.0080, 0.0070], sides=7, color=BONE)
            for k in range(1, 9):                               # the teeth are slim and uneven, and lie a little back
                for q, big in ((pts[k], 1.0), ((pts[k] + pts[k - 1]) / 2, 0.62)):
                    h = (0.034 if k in (8, 6) else 0.022) * big * rng.uniform(.8, 1.15)
                    tip = q + turn @ np.array([0, -h if up else h, 0.004 + h * .22])
                    m.tube([q, q * .5 + tip * .5, tip], [0.0046, 0.0036, 0.0004], sides=5, color=(0.97, 0.95, 0.88))
    half(True, 0.265, 0.062)
    half(False, 0.285, 0.056)
    for s in (-1, 1):                                           # the bones that they turn on
        leaf(m, [(s * 0.060, 0.060, 0.125), (s * 0.064, 0.020, 0.118), (s * 0.062, -0.030, 0.112), (s * 0.056, -0.062, 0.122)], [0.010, 0.020, 0.018, 0.008], [0.004, 0.006, 0.006, 0.003], BONE)
    m.save(f"{folder}/assets/models/barracuda_jaw.obj")
    return m


def tag(folder):
    """A brass disc with a big 1 on it, on a loop of steel wire: the other half of what is on his fin."""
    m = Mesh()
    lathe(m, [(-0.0030, 0.002), (-0.0030, 0.043), (0.0, 0.045), (0.0046, 0.045), (0.0046, 0.040), (0.0026, 0.039), (0.0026, 0.002)], BRASS, 28)
    dark = mix(BRASS, INK, .72)
    m.box((0.0085, 0.0030, 0.046), (0.002, 0.0036, 0.0), color=dark)
    m.box((0.022, 0.0030, 0.0070), (0.002, 0.0036, 0.0225), color=dark)
    m.box((0.0070, 0.0030, 0.0165), (-0.0045, 0.0036, -0.0175), rot("y", -42), color=dark)
    m.tube([(0.0, 0.0, -0.040), (0.010, 0.002, -0.056), (0.004, 0.004, -0.074), (-0.012, 0.003, -0.070), (-0.009, 0.001, -0.052), (-0.001, 0.0, -0.040)], 0.0015, sides=5, color=STEEL)
    m.save(f"{folder}/assets/models/number_tag.obj")
    return m


def buoy(folder):
    """A mooring buoy with a half moon out of its side, and foam showing where the skin is gone."""
    m = Mesh()
    N = 28
    rows = [(-0.30, 0.02), (-0.29, 0.12), (-0.24, 0.215), (-0.17, 0.270), (-0.09, 0.300), (-0.02, 0.310), (0.05, 0.306), (0.12, 0.286), (0.19, 0.245), (0.25, 0.180), (0.29, 0.095), (0.30, 0.050), (0.335, 0.046), (0.345, 0.02)]
    lathe(m, rows, lambda i, a: CREAM if 4 <= i <= 6 else (IRON if i > 10 else RED), N)
    bite(m, (0.33, 0.17, 0.02), 0.235, (0.95, 0.88, 0.62))
    m.tube([(0.034 * math.cos(a), 0.365 + 0.034 * math.sin(a), 0) for a in np.linspace(0, 2 * math.pi, 11)[:-1]], 0.008, sides=6, color=IRON, loop=True)
    m.save(f"{folder}/assets/models/buoy_bitten.obj")
    return m


def lure(folder):
    """A wooden fish for trolling, painted by hand, with its steel wire bitten through and the paint raked off its side."""
    m = Mesh()

    def coat(p, a):
        if abs((p[2] * 26) % 1 - .5) < .16 and math.cos(a) > .1:
            return RAW
        return RED if math.sin(a) > 0.25 else CREAM
    blob(m, [(-0.150, 0.0, 0.006, 0.008), (-0.140, 0.0, 0.022, 0.026), (-0.105, 0.002, 0.034, 0.042), (-0.075, 0.004, 0.037, 0.047), (-0.045, 0.004, 0.038, 0.048), (-0.015, 0.003, 0.036, 0.046), (0.015, 0.002, 0.033, 0.042), (0.045, 0.0, 0.028, 0.036), (0.080, 0.0, 0.021, 0.027), (0.115, 0.0, 0.013, 0.017), (0.135, 0.0, 0.005, 0.007)], coat, 14)
    for s in (-1, 1):
        lathe(m, [(0.0, 0.013), (0.005, 0.011), (0.007, 0.002)], CREAM, 10, rot("z", -90 * s), (s * 0.030, 0.012, -0.112))
        lathe(m, [(0.005, 0.0065), (0.0085, 0.002)], INK, 8, rot("z", -90 * s), (s * 0.030, 0.012, -0.112))
    leaf(m, [(0, 0.0, 0.125), (0.0, 0.008, 0.160), (0.0, 0.020, 0.190)], [0.006, 0.026, 0.040], [0.004, 0.003, 0.001], RED, CREAM)
    m.tube([(0, 0.0, -0.148), (0.004, 0.012, -0.200), (0.020, 0.018, -0.250), (0.016, 0.034, -0.300)], 0.0026, sides=5, color=STEEL)
    m.tube([(0.016, 0.034, -0.300), (0.022, 0.044, -0.314)], [0.0026, 0.0006], sides=5, color=STEEL)
    for z in (-0.030, 0.090):                                   # two hooks
        m.tube([(0, -0.036, z), (0, -0.066, z + .004), (0, -0.084, z + .018), (0, -0.074, z + .032), (0, -0.058, z + .032)], [.0028, .0028, .0028, .0024, .0008], sides=5, color=IRON)
    m.save(f"{folder}/assets/models/lure_bitten.obj")
    return m


def dent(folder):
    """The print of a head like a hammer in the sand: wide, pressed in, with a wall of sand pushed up in front of it."""
    m = Mesh()
    NX, NZ = 27, 21
    verts, cols, faces, uvs = [], [], [], []
    for j in range(NZ):
        for i in range(NX):
            x, z = (i / (NX - 1) - .5) * 2.7, (j / (NZ - 1) - .5) * 2.1
            head = max(0.0, 1 - (abs(x) / .86) ** 6) * max(0.0, 1 - (abs(z + .12 + .16 * x * x) / .24) ** 4)    # the bar of the hammer
            body = max(0.0, 1 - (abs(x) / .24) ** 4) * max(0.0, min(1.0, (z - .02) / .2)) * max(0.0, 1 - max(0.0, z - .3) / .7)
            low = max(head, body * .7)
            wall = math.exp(-((z + .50 + .16 * x * x) / .15) ** 2) * max(0.0, 1 - (abs(x) / 1.10) ** 4) + .45 * math.exp(-((abs(x) - .98) / .14) ** 2) * math.exp(-((z + .1) / .34) ** 2)
            edge = max(min(1.0, (1.35 - abs(x)) / .35) * min(1.0, (1.05 - abs(z)) / .30), 0.0)
            y = (.075 - .070 * low + .150 * wall) * edge - .10 * (1 - edge) + .008 * math.sin(x * 17 + z * 5) * edge * (1 - low)
            verts.append((x, y, z))
            cols.append(mix(SAND, (0.50, 0.40, 0.27), min(low * .75 + (.14 if wall < .1 else 0), 1)))
    for j in range(NZ - 1):
        for i in range(NX - 1):
            a, b, c, d = j * NX + i, j * NX + i + 1, (j + 1) * NX + i + 1, (j + 1) * NX + i
            faces.append((a, d, c, b))
            uvs.append([(verts[k][0], verts[k][2]) for k in (a, d, c, b)])
    m.add(verts, faces, uvs, cols)
    m.save(f"{folder}/assets/models/hammer_dent.obj", smooth=80)
    return m


# ---------------------------------------------------------------- what is stuck in them

SWATCHES = [RUST, IRON, STEEL, BONE, ROPE, BRASS, CREAM, (0.46, 0.33, 0.26), mix(BRASS, INK, .72)]


def swatches(folder):
    """The colours of what is stuck in the animals, with a bit of a worn look. shark.gdshader wants a picture and not the mesh's colour."""
    from PIL import Image
    rng = np.random.default_rng(8)
    n, size = len(SWATCHES), 32
    a = np.zeros((size, size * n, 3))
    for i, c in enumerate(SWATCHES):
        streak = rng.normal(0, .06, (size, 1)) + rng.normal(0, .035, (size, size))
        a[:, i * size:(i + 1) * size] = np.asarray(c) * (1 + streak[..., None])
    big = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((512, 64), Image.BICUBIC)
    big.save(f"{folder}/assets/textures/beast_worn.webp", quality=92)


def stick(m, thing, at, along, size=1.0, up=(0, 1, 0), stout=1.0):
    """Put a thing that points to -z in the animal, so that it comes out at a place and its tail end points along."""
    back = unit(along)
    side = unit(np.cross(np.asarray(up, float), back))
    turn = np.stack([side, np.cross(back, side), back], axis=1)
    m.merge(thing, turn @ np.diag([size * stout, size * stout, size]), at)


def finish(m, folder, name, only):
    """Every face is given the place of its colour in the picture. The colour in the mesh says what the shader does with it: nothing."""
    look = np.asarray([c if i in only else (9, 9, 9) for i, c in enumerate(SWATCHES)])
    for i, f in enumerate(m.f):
        c = np.mean([m.c[k] for k in f], axis=0)
        k = int(np.argmin(np.sum((look - c) ** 2, axis=1)))
        uv = np.asarray(m.t[i], float)
        uv = (uv * .37) % 1 * .6 + .2
        m.t[i] = tuple(((k + float(q[0])) / len(SWATCHES), float(q[1])) for q in uv)
    m.c = [(0.0, 0.0, 0.0)] * len(m.v)
    m.save(f"{folder}/assets/models/{name}.obj")
    return m


def worn(folder):
    """The iron in Old Rags' back with the rest of its line, the spines in the Carpenter's jaw, and the tag for his fin."""
    swatches(folder)
    rags = Mesh()
    iron = harpoon(folder)
    out = unit((0.30, 0.78, 0.55))
    root = np.array([0.07, 0.31, 0.05])
    stick(rags, iron, root + out * 0.24, out, 1.35, stout=1.7)
    end = root + out * (0.24 + 0.345 * 1.35)
    knots = [end - out * .1, end, end + np.array([0.06, -0.08, 0.16]), end + np.array([0.07, -0.34, 0.38]), np.array([0.33, 0.36, 1.10]), np.array([0.29, 0.30, 1.50]), np.array([0.24, 0.22, 1.85]), np.array([0.27, 0.12, 2.20]), np.array([0.25, 0.05, 2.45])]
    line = []
    for i in range(1, len(knots) - 2):                          # a smooth line through them
        a, b, c, d = knots[i - 1:i + 3]
        line += [.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3) for t in (0, .25, .5, .75)]
    rags.tube(line, list(np.linspace(0.020, 0.014, len(line) - 1)) + [0.004], sides=6, u_scale=3.0, color=ROPE)
    finish(rags, folder, "old_rags_worn", (0, 1, 2, 4, 6))
    carp = Mesh()
    one = spine(folder)
    flat = Mesh()
    flat.merge(one, rot("x", -90))                              # it points to -z now, and the broken end is at the middle
    rng = np.random.default_rng(11)
    for i in range(13):                                         # round the mouth and under the hammer, like a beard
        s = -1 if i % 2 else 1
        t = i / 12
        at = np.array([s * (0.06 + 0.30 * t), -0.155 + 0.035 * t, -2.03 + 0.20 * math.sin(t * 5) * .4])
        way = unit(np.array([s * (0.20 + 0.7 * t), -1.0 + 0.3 * t, -0.35 + rng.uniform(-.35, .35)]))
        back = -way                                             # the point is inside, so the broken end sticks out
        carp_piece = Mesh().merge(flat, None, (0, 0, 0.0))
        stick(carp, carp_piece, at + way * (0.22 + 0.10 * rng.random()), -back, 2.3 * rng.uniform(.8, 1.2))
    finish(carp, folder, "carpenter_worn", (3, 7))
    disc = Mesh()
    t = tag(folder)
    for s in (-1, 1):                                           # one on each side of the fin
        disc.merge(t, rot("z", -90 * s) @ rot("y", 90) * 1.9, (s * 0.075, 0.86, -0.72))
    finish(disc, folder, "carpenter_tag", (2, 5, 8))
    rags.f += carp.f                                            # only to count them
    return rags


ALL = [turtle, spine, spoon, plate, clock, harpoon, jaw, tag, buoy, lure, dent, worn]

if __name__ == "__main__":
    for make in ALL:
        if len(sys.argv) < 3 or make.__name__ in sys.argv[2:]:
            print(make.__name__, make(sys.argv[1]).triangles(), "triangles")
