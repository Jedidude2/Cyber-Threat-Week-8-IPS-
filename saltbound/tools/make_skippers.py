"""Build the three people who come by to trade: Nola the fish buyer, Jasper the tailor and Boof the scrap dealer.

Usage:  python make_skippers.py <models folder> [nola] [jasper] [boof]

Each is made of a few stiff parts that game/scripts/skipper.gd turns about their joints: leg_l, leg_r, body, head, eyes,
mouth, arm_l, arm_r, fore_l and fore_r. They face -z, and every part has its joint at 0. JOINTS says where those go.
"""
import json
import math
import os
import random
import sys
import numpy as np
from make_boats import in_light
from meshkit import Mesh, rot, unit

INK, WHITE = (0.09, 0.08, 0.10), (0.97, 0.96, 0.92)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def dark(c, k=0.78):
    return tuple(x * k for x in c)


def stack(m, rows, sides=12, square=2.4, caps=True, front=None):
    """Flat rings on top of each other: (height, half width, half depth, how far forward, colour). front paints the ring's front in another colour."""
    rings, cols = [], []
    for row in rows:
        y, rx, rz, fwd, c = row[:5]
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides
            q = lambda v: math.copysign(abs(v) ** (2 / square), v)
            ring.append(np.array([rx * q(math.cos(a)), y, rz * q(math.sin(a)) - fwd]))
            cols.append(front if front and math.sin(a) < -0.55 and len(row) > 5 else c)
        rings.append(ring)
    m.loft(rings, [r[0] for r in rows], [k * 0.08 for k in range(sides + 1)], cols, caps)


def limb(m, points, radii, colours, sides=8, caps=True):
    m.tube(points, radii, sides, 1.0, (0, 0.4), [c for c in colours for _ in range(sides)], caps)


def ball(m, at, r, colour, sides=8, rings=5, squash=(1, 1, 1), matrix=None):
    pts = []
    for i in range(rings + 1):
        a = math.pi * i / rings
        w = max(math.sin(a), 0.03)
        pts.append([np.array([w * math.cos(t) * r * squash[0], -math.cos(a) * r * squash[1], w * math.sin(t) * r * squash[2]]) for t in (2 * math.pi * k / sides for k in range(sides))])
    part = Mesh()
    part.loft(pts, [i * 0.05 for i in range(rings + 1)], [k * 0.05 for k in range(sides + 1)], colour)
    m.merge(part, matrix, at)


def ring(centre, normal, r, steps=10):
    n = unit(normal)
    a = unit(np.cross(n, [0, 1, 0] if abs(n[1]) < 0.9 else [1, 0, 0]))
    c = np.cross(n, a)
    return [np.asarray(centre, float) + r * (math.cos(t) * a + math.sin(t) * c) for t in np.linspace(0, 2 * math.pi, steps, endpoint=False)]


def hoop(m, centre, normal, r, thick, colour, steps=12, sides=5):
    m.tube(ring(centre, normal, r, steps), thick, sides, 1.0, (0, 1), colour, loop=True)


def hand(m, wrist, side, skin, size=1.0):
    """Points down. The thumb is in front."""
    s = size
    x, y, z = wrist
    part = Mesh()
    stack(part, [(0.0, 0.020, 0.029, 0, skin), (-0.035, 0.019, 0.042, 0, skin), (-0.085, 0.017, 0.044, 0, skin)], 8, 2.6)
    for i in range(4):
        f = -0.032 + 0.0215 * i
        long = (0.062, 0.074, 0.070, 0.055)[i]
        part.tube([(0, -0.080, f), (-side * 0.006, -0.080 - long * 0.55, f), (-side * 0.024, -0.080 - long, f)], [0.0115, 0.0110, 0.0085], 5, color=skin)
    part.tube([(0, -0.020, -0.034), (-side * 0.008, -0.050, -0.062), (-side * 0.018, -0.085, -0.066)], [0.014, 0.0125, 0.009], 5, color=skin)
    m.merge(part, np.eye(3) * s, (x, y, z))


def head_shape(m, skin, wide=1.0, jaw=1.0, long=1.0):
    """The neck joint is at 0. The chin is just in front of it and the top of the head 0.27 up."""
    blush = mix(skin, (0.86, 0.34, 0.26), 0.22)
    rows = [(-0.055, 0.052, 0.054, -0.012, dark(skin, 0.86)), (0.012, 0.052, 0.056, -0.004, dark(skin, 0.86)), (0.020, 0.052 * jaw, 0.066, 0.018, skin), (0.040, 0.066 * jaw, 0.084, 0.018, skin),
            (0.075, 0.080 * jaw, 0.094, 0.012, skin, 1), (0.120, 0.086, 0.100, 0.006, skin, 1), (0.165, 0.086, 0.102, 0.002, skin), (0.205, 0.082, 0.100, -0.004, skin), (0.245, 0.064, 0.082, -0.008, skin), (0.270, 0.028, 0.040, -0.010, skin)]
    stack(m, [(r[0] * long, r[1] * wide, *r[2:]) for r in rows], 14, 2.15, front=blush)
    for s in (-1, 1):
        ball(m, (s * 0.090 * wide, 0.130 * long, 0.006), 0.026, dark(skin, 0.94), 7, 4, (0.45, 1.15, 0.8))


def eyes(m, colour, apart=0.034, size=0.0185):
    """The pivot is on the line between them."""
    for s in (-1, 1):
        ball(m, (s * apart, 0, 0), size, WHITE, 8, 5, (1.0, 1.0, 0.62))
        ball(m, (s * apart * 0.98, -0.001, -size * 0.44), size * 0.66, colour, 8, 4, (1, 1, 0.45))
        ball(m, (s * apart * 0.98, -0.001, -size * 0.62), size * 0.42, INK, 7, 3, (1, 1, 0.5))
        ball(m, (s * apart * 0.98 + size * 0.16, size * 0.18, -size * 0.80), size * 0.13, WHITE, 5, 3)


def lids(h, at, skin, apart=0.034, size=0.0185, open=0.42, tilt=0.0):
    """Upper lids, which stop them from staring, and a fold under each eye."""
    y, z = at
    for s in (-1, 1):
        part = Mesh()
        rings = []
        for a in (92, 70, 48, 26, 26 - 40 * (1 - open)):
            r, up = math.cos(math.radians(a)), math.sin(math.radians(a))
            rings.append([np.array([size * 1.16 * r * math.cos(t), size * 1.18 * up, size * 0.80 * r * math.sin(t)]) for t in (2 * math.pi * k / 9 for k in range(9))])
        part.loft(rings[::-1], [0, 0.01, 0.02, 0.03, 0.04], [k * 0.01 for k in range(10)], dark(skin, 0.90))
        h.merge(part, rot("z", s * tilt), (s * apart, y, z))
        h.tube([(s * (apart - size), y - size * 0.85, z - size * 0.42), (s * apart, y - size * 1.15, z - size * 0.55), (s * (apart + size), y - size * 0.75, z - size * 0.25)], [0.0022, 0.0038, 0.0018], 4, color=dark(skin, 0.80))


def mouth(m, colour=(0.38, 0.13, 0.12), wide=0.024, smile=0.30):
    """A smile. It is squashed nearly flat when they are quiet, and opens when they talk."""
    n = 8
    top, low = [], []
    for i in range(n + 1):
        x = (i / n - 0.5) * 2
        z = -0.010 + 0.012 * x * x
        top.append(np.array([x * wide, wide * smile * 2.0 * x * x, z]))
        low.append(np.array([x * wide, wide * smile * 2.0 * x * x - wide * 0.62 * (1 - x * x) - 0.0015, z]))
    m.add(top + low, [(i, i + 1, n + 2 + i, n + 1 + i) for i in range(n)], [((0, 0), (0.01, 0), (0.01, 0.01), (0, 0.01))] * n, colour)


def brow(m, side, y, colour, thick=0.007, arch=0.010, z=-0.098, apart=0.034, long=0.026):
    m.tube([(side * (apart - long), y - arch * 0.3, z + 0.002), (side * apart, y + arch, z), (side * (apart + long), y - arch * 0.4, z + 0.013)], [thick * 0.8, thick, thick * 0.5], 5, color=colour)


def nose(m, skin, long=0.030, wide=0.017, y=0.105, z=-0.108):
    ball(m, (0, y, z), wide, mix(skin, (0.90, 0.36, 0.26), 0.25), 7, 5, (1.0, 0.95, long / wide * 0.62))
    m.tube([(0, y + 0.048, z + 0.012), (0, y + 0.012, z + 0.002)], [0.0085, 0.013], 6, color=skin)


def strap(m, path, wide, thick, colour):
    """A flat band along a path, as wide as it is across the body."""
    pts = [np.asarray(p, float) for p in path]
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        d = b - a
        x = np.array([wide / 2, 0, 0])
        n = unit(np.cross(x, d)) * thick
        for off, flip in ((n, False), (-n * 0.2, True)):
            q = [a - x + off, a + x + off, b + x + off, b - x + off]
            m.add(q[::-1] if flip else q, [(0, 1, 2, 3)], [((0, 0), (wide, 0), (wide, 0.2), (0, 0.2))], colour)
        for s in (-1, 1):
            q = [a + s * x - n * 0.2, b + s * x - n * 0.2, b + s * x + n, a + s * x + n]
            m.add(q if s > 0 else q[::-1], [(0, 1, 2, 3)], [((0, 0), (0.2, 0), (0.2, 0.02), (0, 0.02))], dark(colour))


class Person(dict):
    def __missing__(self, part):
        self[part] = Mesh()
        return self[part]


def nola():
    p = Person()
    skin, grey, navy, yellow, boot = (0.80, 0.55, 0.41), (0.74, 0.74, 0.76), (0.16, 0.22, 0.36), (0.95, 0.70, 0.16), (0.20, 0.36, 0.29)
    cream = (0.92, 0.87, 0.74)
    # wide overalls tucked into gumboots
    for side, name in ((-1, "leg_l"), (1, "leg_r")):
        m = p[name]
        stack(m, [(0.05, 0.108, 0.125, 0, yellow), (-0.12, 0.104, 0.120, 0, yellow), (-0.34, 0.090, 0.100, 0.006, dark(yellow, 0.92)), (-0.43, 0.094, 0.102, 0.004, yellow), (-0.47, 0.080, 0.086, 0, dark(yellow, 0.7))], 10)
        stack(m, [(-0.425, 0.074, 0.078, 0, dark(boot, 0.6)), (-0.420, 0.082, 0.086, 0, boot), (-0.440, 0.082, 0.086, 0, (0.88, 0.86, 0.76)), (-0.455, 0.078, 0.082, 0, boot), (-0.62, 0.062, 0.070, 0, boot), (-0.70, 0.060, 0.090, 0.018, boot)], 10)
        stack(m, [(-0.655, 0.050, 0.075, 0.02, boot), (-0.70, 0.062, 0.120, 0.05, boot), (-0.745, 0.064, 0.140, 0.062, boot), (-0.752, 0.066, 0.142, 0.062, (0.85, 0.82, 0.70)), (-0.78, 0.066, 0.142, 0.062, (0.85, 0.82, 0.70))], 10, 2.8)
    m = p["body"]
    rows = [(-0.06, 0.185, 0.150, 0, yellow), (0.05, 0.198, 0.165, 0.004, yellow), (0.13, 0.196, 0.160, 0.006, yellow), (0.135, 0.190, 0.154, 0.006, dark(yellow, 0.55))]
    stripes = [navy, cream]
    for i, (y, rx, rz) in enumerate(((0.14, 0.186, 0.150), (0.19, 0.185, 0.149), (0.195, 0.185, 0.149), (0.24, 0.186, 0.148), (0.245, 0.186, 0.148), (0.29, 0.187, 0.145), (0.295, 0.187, 0.145), (0.34, 0.186, 0.138), (0.345, 0.186, 0.138), (0.385, 0.176, 0.126), (0.39, 0.174, 0.125), (0.425, 0.130, 0.100), (0.44, 0.072, 0.078), (0.485, 0.064, 0.070))):
        c = navy if i >= 12 else stripes[(i // 2) % 2]
        rows.append((y, rx, rz, 0.0, c))
    stack(m, rows, 14)
    bib = [(-0.02, 0.150, 0.172), (0.13, 0.140, 0.172), (0.31, 0.105, 0.156)]   # the bib, a little in front of her
    for (y0, w0, z0), (y1, w1, z1) in zip(bib, bib[1:]):
        m.add([(w0, y0, -z0), (-w0, y0, -z0), (-w1, y1, -z1), (w1, y1, -z1)], [(0, 1, 2, 3)], [((0, 0), (0.3, 0), (0.3, 0.2), (0, 0.2))], yellow)
        for s in (-1, 1):
            q = [(s * w0, y0, -z0), (s * w1, y1, -z1), (s * (w1 + 0.03), y1, -z1 + 0.05), (s * (w0 + 0.03), y0, -z0 + 0.05)]
            m.add(q if s < 0 else q[::-1], [(0, 1, 2, 3)], [((0, 0), (0.1, 0), (0.1, 0.1), (0, 0.1))], dark(yellow))
    m.add([(0.105, 0.31, -0.156), (-0.105, 0.31, -0.156), (-0.10, 0.31, -0.130), (0.10, 0.31, -0.130)], [(0, 1, 2, 3)], [((0, 0), (0.1, 0), (0.1, 0.1), (0, 0.1))], dark(yellow))
    m.box((0.115, 0.085, 0.010), (0, 0.205, -0.172), rot("x", 5), color=dark(yellow, 0.88))   # its pocket, with a pencil and a knife in it
    m.tube([(0.03, 0.19, -0.178), (0.036, 0.295, -0.172)], 0.006, 6, color=(0.90, 0.36, 0.24))
    m.tube([(-0.02, 0.19, -0.180), (-0.026, 0.275, -0.173)], 0.009, 6, color=(0.42, 0.28, 0.18))
    for s in (-1, 1):
        strap(m, [(s * 0.082, 0.30, -0.160), (s * 0.090, 0.385, -0.132), (s * 0.086, 0.428, -0.05), (s * 0.075, 0.425, 0.05), (s * 0.05, 0.36, 0.128), (s * 0.02, 0.14, 0.163)][::-1 if s < 0 else -1], 0.036, 0.008, yellow)
        m.tube([(s * 0.083, 0.292, -0.170), (s * 0.083, 0.292, -0.160)], 0.013, 8, color=(0.80, 0.68, 0.38))
    # her head
    h = p["head"]
    head_shape(h, skin, 1.06, 1.12, 0.98)
    nose(h, skin, 0.026, 0.018, 0.102)
    for s in (-1, 1):
        brow(h, s, 0.166, (0.80, 0.80, 0.80), 0.0065, 0.008, -0.099)
        hoop(h, (s * 0.036, 0.130, -0.121), (s * 0.12, 0, 1), 0.0275, 0.0032, (0.80, 0.60, 0.26), 12, 4)   # round glasses
        h.tube([(s * 0.063, 0.134, -0.117), (s * 0.094, 0.140, -0.01)], 0.0028, 4, color=(0.80, 0.60, 0.26))
    h.tube([(-0.010, 0.134, -0.123), (0.010, 0.134, -0.123)], 0.003, 4, color=(0.80, 0.60, 0.26))
    stack(h, [(0.030, 0.050, 0.030, -0.080, grey), (0.10, 0.091, 0.060, -0.052, grey), (0.17, 0.095, 0.072, -0.044, grey), (0.21, 0.092, 0.080, -0.030, grey)], 12)   # hair at the back
    for s in (-1, 1):
        h.tube([(s * 0.060, 0.186, -0.088), (s * 0.088, 0.160, -0.052), (s * 0.095, 0.118, -0.022)], [0.012, 0.017, 0.010], 6, color=grey)
    stack(h, [(0.172, 0.101, 0.118, 0, dark(navy, 0.8)), (0.170, 0.108, 0.125, 0, navy), (0.214, 0.108, 0.124, -0.002, navy), (0.216, 0.101, 0.117, -0.002, dark(navy, 0.7)), (0.245, 0.098, 0.112, -0.004, navy), (0.290, 0.074, 0.084, -0.010, navy), (0.314, 0.030, 0.034, -0.014, navy)], 14, 2.0)
    ball(h, (0, 0.336, 0.014), 0.034, (0.95, 0.42, 0.10), 9, 6)   # a net float for a pom pom
    for i in range(7):   # the plait, over her left shoulder
        t = i / 6
        ball(h, (-0.055 - 0.035 * math.sin(t * 2.2), 0.045 - 0.235 * t, 0.090 - 0.19 * t ** 1.4), 0.030 - 0.010 * t, mix(grey, (0.60, 0.60, 0.64), i % 2 * 0.6), 7, 4, (1.05, 0.82, 0.95))
    hoop(h, (-0.086, -0.205, -0.10), (0, 1, 0.3), 0.017, 0.006, (0.86, 0.32, 0.22), 7, 4)
    ball(h, (-0.088, -0.226, -0.106), 0.017, grey, 6, 4, (0.9, 1.5, 0.9))
    lids(h, (0.130, -0.094), skin, 0.035, 0.0165, 0.5, -8)
    eyes(p["eyes"], (0.30, 0.46, 0.52), 0.035, 0.0165)
    mouth(p["mouth"], (0.46, 0.17, 0.15), 0.026, 0.16)
    for side, a, f in ((-1, "arm_l", "fore_l"), (1, "arm_r", "fore_r")):
        band = [navy, navy, navy, navy, cream, cream, navy, navy, cream, cream, navy, navy]
        ys = [0.058, 0.048, 0.022, -0.02, -0.022, -0.075, -0.077, -0.13, -0.132, -0.185, -0.187, -0.235]
        limb(p[a], [(side * 0.004, y, 0) for y in ys], [0.016, 0.038, 0.058, 0.068, 0.068, 0.066, 0.066, 0.062, 0.062, 0.060, 0.060, 0.060], band, 9)
        hoop(p[a], (0, -0.235, 0), (0, 1, 0), 0.050, 0.018, cream, 10, 5)
        limb(p[f], [(0, 0.02, 0), (0, -0.02, 0), (0, -0.09, 0), (0, -0.20, 0), (0, -0.225, 0)], [0.044, 0.050, 0.050, 0.034, 0.032], [skin] * 5, 9)
        hand(p[f], (0, -0.215, 0), side, skin, 1.05)
    p.joints = {"hip": (0.090, 0.78), "body": 0.78, "neck": (0.470, 0.0), "eyes": (0.130, -0.094), "mouth": (0.060, -0.104), "shoulder": (0.178, 0.362), "elbow": -0.235}
    return p


def jasper():
    p = Person()
    skin, hair, blue, sage = (0.47, 0.30, 0.21), (0.13, 0.10, 0.10), (0.50, 0.66, 0.78), (0.52, 0.60, 0.44)
    cream, straw, coral = (0.93, 0.89, 0.78), (0.90, 0.74, 0.40), (0.84, 0.36, 0.26)
    for side, name in ((-1, "leg_l"), (1, "leg_r")):
        m = p[name]
        stack(m, [(0.05, 0.088, 0.105, 0, sage), (-0.10, 0.084, 0.098, 0, sage), (-0.42, 0.068, 0.074, 0.004, sage), (-0.62, 0.070, 0.074, 0, dark(sage, 0.94))], 9)
        for y in (-0.625, -0.650):
            hoop(m, (0, y, 0), (0, 1, 0), 0.062, 0.015, mix(sage, cream, 0.35), 10, 5)
        stack(m, [(-0.60, 0.050, 0.056, 0, skin), (-0.72, 0.050, 0.058, -0.010, skin), (-0.88, 0.032, 0.036, -0.006, skin), (-0.93, 0.036, 0.050, 0.006, skin)], 8)
        stack(m, [(-0.905, 0.030, 0.050, 0.012, skin), (-0.945, 0.042, 0.105, 0.045, skin), (-0.975, 0.047, 0.122, 0.055, dark(skin, 0.9))], 9, 2.6)   # bare feet
        for i in range(5):
            ball(m, ((i - 2) * 0.0175 * side * -1, -0.962, -0.172 + abs(i - 1) * 0.005), 0.012 if i else 0.015, skin, 6, 3)
    q = Mesh()
    q.box((0.075, 0.085, 0.010), (0, 0, 0), rot("z", 8), color=coral)   # a patch on one knee
    p["leg_r"].merge(q, None, (0.004, -0.42, -0.074))
    m = p["body"]
    stack(m, [(-0.07, 0.152, 0.118, 0, sage), (0.03, 0.148, 0.112, 0, sage), (0.035, 0.150, 0.114, 0, (0.40, 0.26, 0.16)), (0.065, 0.150, 0.114, 0, (0.40, 0.26, 0.16)), (0.066, 0.140, 0.104, 0, cream), (0.20, 0.146, 0.106, 0.004, cream), (0.34, 0.160, 0.112, 0.008, cream), (0.43, 0.150, 0.104, 0.004, cream), (0.485, 0.085, 0.075, 0, skin), (0.50, 0.056, 0.060, 0, skin), (0.545, 0.050, 0.054, 0, skin)], 14)
    # an open shirt: a shell with a gap in front
    rows = [(-0.10, 0.176, 0.140), (0.05, 0.166, 0.130), (0.20, 0.168, 0.128), (0.34, 0.182, 0.130), (0.44, 0.168, 0.116), (0.495, 0.100, 0.088)]
    n, gap = 15, 0.62
    outer = [[np.array([rx * math.copysign(abs(math.cos(a)) ** 0.85, math.cos(a)), y, rz * math.copysign(abs(math.sin(a)) ** 0.85, math.sin(a))]) for a in np.linspace(-math.pi / 2 + gap - 0.12 * j / 5, 1.5 * math.pi - gap + 0.12 * j / 5, n)] for j, (y, rx, rz) in enumerate(rows)]
    for j in range(len(rows) - 1):
        for k in range(n - 1):
            a, b, c, d = outer[j][k], outer[j][k + 1], outer[j + 1][k + 1], outer[j + 1][k]
            col = coral if (j, k) == (1, 11) else ((0.90, 0.68, 0.26) if (j, k) == (2, 3) else blue)
            uv = [((k * 0.07, j * 0.15), (k * 0.07 + 0.07, j * 0.15), (k * 0.07 + 0.07, j * 0.15 + 0.15), (k * 0.07, j * 0.15 + 0.15))]
            m.add([b, a, d, c], [(0, 1, 2, 3)], uv, col)
            s = np.array([0.93, 1, 0.93])
            m.add([a * s, b * s, c * s, d * s], [(0, 1, 2, 3)], uv, dark(blue, 0.62))
    for k in (0, n - 1):   # its two front edges
        m.tube([outer[j][k] for j in range(len(rows))], 0.007, 5, color=mix(blue, cream, 0.4))
    for s in (-1, 1):   # collar
        m.add([(s * 0.030, 0.485, -0.092), (s * 0.090, 0.505, -0.060), (s * 0.098, 0.445, -0.118), (s * 0.050, 0.420, -0.128)], [(0, 1, 2, 3)] if s < 0 else [(3, 2, 1, 0)], [((0, 0), (0.1, 0), (0.1, 0.1), (0, 0.1))], mix(blue, cream, 0.35))
        # and his tape measure, hung round his neck
        strap(m, [(s * 0.058, 0.500, 0.045), (s * 0.078, 0.505, -0.03), (s * 0.072, 0.455, -0.125), (s * 0.070, 0.34, -0.142), (s * 0.072, 0.12 + 0.09 * (s > 0), -0.140)], 0.022, 0.006, (0.96, 0.80, 0.26))
    h = p["head"]
    head_shape(h, skin, 0.95, 0.90, 1.06)
    nose(h, skin, 0.036, 0.016, 0.112, -0.110)
    for s in (-1, 1):
        brow(h, s, 0.176, hair, 0.0075, 0.013, -0.100, 0.033)
        h.tube([(s * 0.002, 0.083, -0.119), (s * 0.028, 0.080, -0.116), (s * 0.052, 0.072, -0.098), (s * 0.068, 0.084, -0.082)], [0.010, 0.0125, 0.008, 0.003], 6, color=hair)   # a moustache with opinions
        h.tube([(s * 0.082, 0.20, -0.026), (s * 0.084, 0.15, -0.030), (s * 0.080, 0.112, -0.032)], [0.010, 0.008, 0.003], 5, color=hair)
    stack(h, [(0.055, 0.050, 0.030, -0.076, hair), (0.12, 0.084, 0.062, -0.050, hair), (0.20, 0.090, 0.082, -0.032, hair), (0.24, 0.084, 0.084, -0.024, hair)], 12)
    hat = Mesh()
    stack(hat, [(0.0, 0.098, 0.112, 0, dark(straw, 0.7)), (0.0, 0.205, 0.215, 0, straw), (0.012, 0.205, 0.215, 0, straw), (0.016, 0.104, 0.118, 0, straw), (0.017, 0.106, 0.120, 0, coral), (0.050, 0.104, 0.118, 0, coral), (0.051, 0.101, 0.115, 0, straw), (0.115, 0.088, 0.104, 0, straw), (0.128, 0.050, 0.070, 0, dark(straw, 0.92))], 16, 2.0)
    h.merge(hat, rot("x", 7) @ rot("z", -5), (0, 0.212, 0.012))
    h.tube([(0.098, 0.245, -0.03), (0.128, 0.300, 0.03), (0.146, 0.352, 0.055)], [0.004, 0.012, 0.002], 5, color=(0.92, 0.92, 0.90))   # a gull's feather in the band
    lids(h, (0.139, -0.096), skin, 0.033, 0.0170, 0.35, 4)
    eyes(p["eyes"], (0.24, 0.15, 0.10), 0.033, 0.0170)
    mouth(p["mouth"], (0.26, 0.09, 0.09), 0.024, 0.26)
    for side, a, f in ((-1, "arm_l", "fore_l"), (1, "arm_r", "fore_r")):
        limb(p[a], [(0, 0.052, 0), (0, 0.043, 0), (0, 0.018, 0), (0, -0.02, 0), (0, -0.14, 0), (0, -0.27, 0)], [0.014, 0.033, 0.050, 0.058, 0.052, 0.052], [blue] * 5 + [dark(blue, 0.94)], 9)
        hoop(p[a], (0, -0.275, 0), (0, 1, 0), 0.043, 0.014, mix(blue, cream, 0.35), 9, 5)
        limb(p[f], [(0, 0.02, 0), (0, -0.02, 0), (0, -0.10, 0), (0, -0.23, 0), (0, -0.255, 0)], [0.036, 0.040, 0.038, 0.025, 0.024], [skin] * 5, 8)
        hand(p[f], (0, -0.245, 0), side, skin, 1.06)
    hoop(p["fore_l"], (0, -0.215, 0), (0, 1, 0), 0.028, 0.007, (0.30, 0.42, 0.40), 8, 4)   # a pincushion on his wrist
    ball(p["fore_l"], (-0.040, -0.215, 0), 0.026, (0.82, 0.22, 0.20), 8, 5, (0.8, 1, 1))
    for i, c in enumerate((WHITE, (0.96, 0.80, 0.26), (0.40, 0.70, 0.85), WHITE)):
        d = unit((-1.0, 0.5 - 0.35 * i, 0.45 * (i % 2) - 0.2))
        p["fore_l"].tube([np.array([-0.045, -0.215, 0]) + d * 0.012, np.array([-0.045, -0.215, 0]) + d * 0.046], 0.0016, 3, color=(0.8, 0.8, 0.8))
        ball(p["fore_l"], np.array([-0.045, -0.215, 0]) + d * 0.047, 0.0050, c, 5, 3)
    p.joints = {"hip": (0.076, 0.975), "body": 0.975, "neck": (0.530, 0.0), "eyes": (0.139, -0.096), "mouth": (0.066, -0.108), "shoulder": (0.166, 0.424), "elbow": -0.275}
    return p


def boof():
    p = Person()
    skin, beard, suit, boot = (0.90, 0.64, 0.51), (0.66, 0.38, 0.20), (0.36, 0.47, 0.56), (0.36, 0.24, 0.16)
    grease, leather, yellow, brass = (0.20, 0.22, 0.24), (0.42, 0.28, 0.17), (0.96, 0.74, 0.14), (0.80, 0.62, 0.28)
    for side, name in ((-1, "leg_l"), (1, "leg_r")):
        m = p[name]
        stack(m, [(0.05, 0.122, 0.135, 0, suit), (-0.12, 0.116, 0.130, 0, suit), (-0.40, 0.094, 0.104, 0.004, mix(suit, grease, 0.35)), (-0.44, 0.094, 0.104, 0.004, suit), (-0.68, 0.096, 0.104, 0, dark(suit, 0.9)), (-0.71, 0.084, 0.090, 0, dark(suit, 0.6))], 10)
        stack(m, [(-0.66, 0.066, 0.080, 0.0, boot), (-0.74, 0.066, 0.100, 0.026, boot), (-0.79, 0.074, 0.145, 0.055, boot), (-0.83, 0.078, 0.160, 0.066, boot), (-0.832, 0.082, 0.164, 0.066, INK), (-0.87, 0.082, 0.164, 0.066, INK)], 10, 2.8)
        for i in range(3):
            m.tube([(-0.032, -0.735 - 0.020 * i, -0.100 - 0.034 * i), (0.032, -0.735 - 0.020 * i, -0.100 - 0.034 * i)], 0.006, 4, color=(0.88, 0.80, 0.60))
    m = p["body"]
    stack(m, [(-0.08, 0.205, 0.180, 0, suit), (0.02, 0.236, 0.215, 0.022, suit), (0.10, 0.246, 0.228, 0.030, suit), (0.105, 0.250, 0.232, 0.030, leather), (0.150, 0.250, 0.232, 0.030, leather), (0.155, 0.242, 0.224, 0.028, suit), (0.27, 0.236, 0.200, 0.018, suit), (0.40, 0.246, 0.170, 0.004, suit), (0.49, 0.226, 0.145, -0.004, suit), (0.545, 0.150, 0.112, -0.004, suit), (0.570, 0.098, 0.096, 0, dark(suit, 0.8)), (0.60, 0.090, 0.090, 0, skin)], 16)
    m.box((0.075, 0.052, 0.016), (0, 0.128, -0.262), color=brass)   # belt, zip, name patch and a smear of grease
    m.tube([(0, 0.17, -0.252), (0, 0.30, -0.212), (0, 0.45, -0.158), (0, 0.55, -0.112)], 0.006, 5, color=(0.86, 0.84, 0.76))
    m.box((0.095, 0.055, 0.010), (-0.115, 0.405, -0.160), rot("y", 12) @ rot("x", 14), color=WHITE)
    m.box((0.072, 0.014, 0.012), (-0.115, 0.405, -0.161), rot("y", 12) @ rot("x", 14), color=(0.76, 0.22, 0.18))
    ball(m, (0.10, 0.24, -0.198), 0.052, grease, 8, 4, (1.0, 0.7, 0.24))
    ball(m, (0.15, 0.32, -0.160), 0.032, grease, 7, 4, (0.8, 1.0, 0.25))
    # what hangs from his belt: a spanner, a roll of tape and a red rag
    m.tube([(0.205, 0.13, -0.155), (0.220, -0.10, -0.165)], 0.012, 6, color=(0.62, 0.64, 0.66))
    hoop(m, (0.222, -0.125, -0.166), (0.6, 0, 1), 0.022, 0.010, (0.62, 0.64, 0.66), 8, 5)
    hoop(m, (-0.215, 0.045, -0.165), (0.5, 0.1, 1), 0.036, 0.016, (0.70, 0.72, 0.74), 10, 5)
    m.add([(-0.12, 0.12, 0.205), (-0.05, 0.12, 0.215), (-0.03, -0.12, 0.225), (-0.10, -0.08, 0.215)], [(0, 1, 2, 3), (3, 2, 1, 0)], [((0, 0), (0.1, 0), (0.1, 0.2), (0, 0.2))] * 2, (0.82, 0.24, 0.20))
    h = p["head"]
    head_shape(h, skin, 1.14, 1.20, 1.0)
    nose(h, skin, 0.034, 0.023, 0.104, -0.112)
    for s in (-1, 1):
        brow(h, s, 0.164, dark(beard, 0.9), 0.011, 0.006, -0.103, 0.037, 0.028)
        h.tube([(s * 0.004, 0.080, -0.122), (s * 0.034, 0.074, -0.118), (s * 0.066, 0.058, -0.094)], [0.012, 0.017, 0.010], 6, color=beard)
    # a beard you could lose a sandwich in
    stack(h, [(-0.160, 0.030, 0.030, 0.085, dark(beard, 0.85)), (-0.110, 0.070, 0.056, 0.074, beard), (-0.040, 0.100, 0.080, 0.050, beard), (0.020, 0.112, 0.094, 0.030, beard), (0.052, 0.110, 0.092, 0.026, mix(beard, (0.80, 0.70, 0.58), 0.25)), (0.070, 0.106, 0.072, 0.010, beard)], 12, 2.1)
    for i in range(6):
        a = -0.9 + 0.36 * i
        h.tube([(0.095 * math.sin(a), -0.02, -0.055 - 0.070 * math.cos(a)), (0.070 * math.sin(a), -0.12, -0.075 - 0.055 * math.cos(a)), (0.036 * math.sin(a), -0.185 - 0.02 * (i % 2), -0.092)], [0.012, 0.014, 0.003], 5, color=mix(beard, dark(beard, 0.7), i % 2))
    # goggles pushed up, and ear muffs
    hoop(h, (0, 0.205, -0.004), (0, 1, 0.12), 0.103, 0.010, leather, 16, 5)
    for s in (-1, 1):
        h.tube([(s * 0.037, 0.206, -0.094), (s * 0.039, 0.212, -0.128)], [0.036, 0.032], 10, color=brass)
        h.tube([(s * 0.039, 0.2115, -0.126), (s * 0.0393, 0.2125, -0.131)], 0.025, 10, color=(0.30, 0.62, 0.60))
        h.tube([(s * 0.092, 0.128, 0.004), (s * 0.132, 0.128, 0.004)], [0.050, 0.044], 11, color=yellow)
        h.tube([(s * 0.084, 0.128, 0.004), (s * 0.096, 0.128, 0.004)], 0.052, 11, color=INK)
    h.tube([(-0.122, 0.165, 0.010), (-0.112, 0.245, 0.016), (-0.062, 0.296, 0.018), (0, 0.310, 0.018), (0.062, 0.296, 0.018), (0.112, 0.245, 0.016), (0.122, 0.165, 0.010)], 0.012, 6, color=yellow)
    lids(h, (0.130, -0.097), skin, 0.037, 0.0165, 0.6, 0)
    eyes(p["eyes"], (0.28, 0.40, 0.62), 0.037, 0.0165)
    mouth(p["mouth"], (0.40, 0.11, 0.10), 0.030, 0.30)
    for side, a, f in ((-1, "arm_l", "fore_l"), (1, "arm_r", "fore_r")):
        limb(p[a], [(0, 0.075, 0), (0, 0.062, 0), (0, 0.028, 0), (0, -0.02, 0), (0, -0.14, 0), (0, -0.23, 0)], [0.018, 0.048, 0.072, 0.083, 0.078, 0.080], [suit] * 5 + [dark(suit, 0.95)], 10)
        hoop(p[a], (0, -0.235, 0), (0, 1, 0), 0.066, 0.021, mix(suit, WHITE, 0.25), 11, 5)
        limb(p[f], [(0, 0.03, 0), (0, -0.03, 0), (0, -0.11, 0), (0, -0.23, 0), (0, -0.255, 0)], [0.056, 0.064, 0.064, 0.043, 0.040], [skin, skin, mix(skin, beard, 0.25), skin, skin], 9)
    hand(p["fore_l"], (0, -0.245, 0), -1, skin, 1.24)
    hand(p["fore_r"], (0, -0.245, 0), 1, (0.88, 0.66, 0.24), 1.30)   # he has one glove. Nobody knows where the other went
    hoop(p["fore_r"], (0, -0.235, 0), (0, 1, 0), 0.046, 0.012, (0.80, 0.30, 0.20), 9, 5)
    p.joints = {"hip": (0.108, 0.87), "body": 0.87, "neck": (0.580, 0.0), "eyes": (0.130, -0.097), "mouth": (0.052, -0.120), "shoulder": (0.238, 0.462), "elbow": -0.240}
    return p


PEOPLE = {"nola": nola, "jasper": jasper, "boof": boof}

if __name__ == "__main__":
    folder, *names = sys.argv[1:]
    joints = {}
    for name in names or PEOPLE:
        person = PEOPLE[name]()
        for m in person.values():
            in_light(m)
        total = sum(m.save(os.path.join(folder, f"{name}_{part}.obj"), 40) for part, m in person.items())
        joints[name] = person.joints
        print(name, total, "triangles")
    print(json.dumps(joints))
