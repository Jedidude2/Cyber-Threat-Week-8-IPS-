"""Builds the big water filter that the supply run is about.

Usage:  python make_supply.py <models folder>

Its colours are painted on, so it wears the "scuffed" paint. Metres, and the middle of the thing is at 0, 0, 0: 0.66 wide (x), 0.80 high, 1.06 long.
"""
import math
import os
import sys
import numpy as np
from meshkit import Mesh, rot

BLUE = (0.13, 0.36, 0.47)
DEEP = (0.08, 0.25, 0.34)
CREAM = (0.86, 0.80, 0.66)
IRON = (0.34, 0.35, 0.37)
DARK = (0.17, 0.17, 0.19)
BRASS = (0.80, 0.55, 0.20)
RED = (0.68, 0.15, 0.09)
SKID = (0.80, 0.52, 0.12)


def turned(m, profile, at, axis, sides, colors):
    """A shape as if from a lathe. profile: (along the axis, radius)."""
    a = np.asarray(axis, float)
    b = np.cross(a, [0, 1, 0] if abs(a[1]) < 0.9 else [1, 0, 0])
    b /= np.linalg.norm(b)
    c = np.cross(a, b)
    rings, us, d = [], [], 0.0
    for i, (s, r) in enumerate(profile):
        rings.append([np.asarray(at, float) + a * s + r * (math.cos(t) * b + math.sin(t) * c) for t in (2 * math.pi * k / sides for k in range(sides))])
        if i:
            d += math.hypot(s - profile[i - 1][0], r - profile[i - 1][1])
        us.append(d)
    cols = [q for i in range(len(profile)) for q in [colors[i] if isinstance(colors, list) else colors] * sides]
    m.loft(rings, us, [k / sides * 1.4 for k in range(sides + 1)], cols, True)


def bolts(m, at, axis, r, many, size=0.013):
    a = np.asarray(axis, float)
    b = np.cross(a, [0, 1, 0] if abs(a[1]) < 0.9 else [1, 0, 0])
    c = np.cross(a, b)
    for k in range(many):
        t = 2 * math.pi * (k + 0.5) / many
        p = np.asarray(at, float) + r * (math.cos(t) * b + math.sin(t) * c)
        m.tube([p, p + a * 0.020], size, 6, 1.0, color=DARK)


def flange(m, at, axis, r, hole, color=IRON):
    turned(m, [(0.0, hole), (0.0, r), (0.030, r), (0.030, hole)], at, axis, 14, color)
    bolts(m, np.asarray(at, float) + np.asarray(axis, float) * 0.030, axis, (r + hole) * 0.5 + 0.004, 6)


def filter_body():
    m = Mesh()
    Y = 0.0
    # the frame it stands on
    for s in (-1, 1):
        m.box((0.065, 0.075, 1.04), (s * 0.255, -0.360, 0), color=SKID)
        for z in (-0.27, 0.27): # saddles under the drum
            m.box((0.055, 0.21, 0.07), (s * 0.215, -0.235, z), rot("z", s * 24), color=SKID)
    for z in (-0.43, -0.02, 0.43):
        m.box((0.47, 0.055, 0.075), (0, -0.362, z), color=SKID)
    # the drum, with domed ends and a cream band round the middle
    R = 0.262
    prof, cols = [], []
    for z, r, c in ((-0.455, 0.02, DEEP), (-0.447, 0.115, DEEP), (-0.418, 0.195, DEEP), (-0.372, 0.245, BLUE), (-0.325, R, BLUE), (-0.118, R, BLUE), (-0.116, R + 0.002, CREAM), (0.116, R + 0.002, CREAM),
                    (0.118, R, BLUE), (0.325, R, BLUE), (0.345, R, BLUE), (0.360, R - 0.02, DARK)):
        prof.append((z, r)); cols.append(c)
    turned(m, prof, (0, Y, 0), (0, 0, 1), 22, cols)
    for z in (-0.318, 0.21): # hoops
        turned(m, [(-0.022, R - 0.01), (-0.022, R + 0.014), (0.022, R + 0.014), (0.022, R - 0.01)], (0, Y, z), (0, 0, 1), 22, IRON)
    # the lid with its bolts, and the way in
    turned(m, [(0.350, 0.02), (0.350, 0.300), (0.392, 0.300), (0.392, 0.17), (0.410, 0.15), (0.410, 0.02)], (0, Y, 0), (0, 0, 1), 22, [IRON, IRON, IRON, BLUE, BLUE, BLUE])
    bolts(m, (0, Y, 0.392), (0, 0, 1), 0.274, 10, 0.017)
    m.tube([(0, Y, 0.405), (0, Y, 0.480)], 0.068, 12, 1.0, color=BLUE)
    flange(m, (0, Y, 0.475), (0, 0, 1), 0.118, 0.052)
    # the way out on top, with a valve
    m.tube([(0, Y + 0.24, -0.20), (0, Y + 0.330, -0.20)], 0.058, 12, 1.0, color=BLUE)
    flange(m, (0, Y + 0.330, -0.20), (0, 1, 0), 0.104, 0.045)
    m.tube([(0.02, Y + 0.17, -0.235), (0.245, Y + 0.30, -0.235)], 0.026, 8, 1.0, color=BRASS)
    hub = np.array([0.262, Y + 0.310, -0.235])
    n = np.array([0.866, 0.5, 0.0])
    b = np.array([0, 0, 1.0]); c = np.cross(n, b)
    ring = [hub + 0.078 * (math.cos(t) * b + math.sin(t) * c) for t in (2 * math.pi * k / 14 for k in range(14))]
    m.tube(ring, 0.013, 6, 1.0, color=RED, loop=True)
    for k in range(3):
        t = 2 * math.pi * k / 3
        m.tube([hub, hub + 0.078 * (math.cos(t) * b + math.sin(t) * c)], 0.010, 5, 1.0, color=RED)
    # a gauge, and the eye it is lifted by
    m.tube([(0, Y + 0.25, 0.02), (0, Y + 0.31, 0.02)], 0.016, 7, 1.0, color=BRASS)
    turned(m, [(-0.022, 0.01), (-0.022, 0.056), (0.016, 0.056), (0.020, 0.046), (0.020, 0.01)], (0, Y + 0.345, 0.02), (-0.92, 0.39, 0), 14, [BRASS, BRASS, BRASS, CREAM, CREAM])
    arch = [(0, Y + 0.235 + 0.115 * math.sin(t), 0.215 - 0.062 * math.cos(t)) for t in np.linspace(0, math.pi, 8)]
    m.tube(arch, 0.019, 7, 1.0, color=IRON)
    # a drop of water on both sides, so that you know what it is for
    for s in (-1, 1):
        pts = []
        for k in range(18):
            t = 2 * math.pi * k / 18
            w = 0.070 * math.sin(t) * (0.55 - 0.45 * math.cos(t)) * 1.35 if False else 0.072 * math.sin(t) * math.sin(t / 2) ** 0.9
            h = 0.105 * math.cos(t)
            a = h / R + 0.10
            pts.append(np.array([s * (R + 0.006) * math.cos(a), Y + (R + 0.006) * math.sin(a), w]))
        mid = np.mean(pts, axis=0) * np.array([1.002, 1, 1])
        k = len(pts)
        faces = [(i, (i + 1) % k, k) if s < 0 else ((i + 1) % k, i, k) for i in range(k)]
        m.add(pts + [mid], faces, [((0, 0), (0.05, 0), (0.05, 0.05))] * k, BLUE)
    return m


def strap():
    """One band of webbing over the filter and down to the floor on both sides, with a buckle on the right."""
    m = Mesh()
    path = [(-0.52, -0.395), (-0.40, -0.10), (-0.28, 0.10), (-0.16, 0.262), (0.0, 0.295), (0.16, 0.262), (0.28, 0.10), (0.40, -0.10), (0.52, -0.395)]
    for i in range(len(path) - 1):
        a, b = np.array(path[i]), np.array(path[i + 1])
        d = b - a
        long = float(np.linalg.norm(d))
        m.box((long + 0.008, 0.011, 0.052), ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0), rot("z", math.degrees(math.atan2(d[1], d[0]))), color=(0.80, 0.36, 0.10))
    for s in (-1, 1):
        m.tube([(s * 0.52, -0.40, -0.035), (s * 0.52, -0.355, 0.0), (s * 0.52, -0.40, 0.035)], 0.012, 6, 1.0, color=IRON)
    a = math.degrees(math.atan2(-0.20, 0.12))
    m.box((0.115, 0.040, 0.082), (0.345, 0.02, 0), rot("z", a), color=IRON)
    m.box((0.120, 0.016, 0.044), (0.362, 0.040, 0), rot("z", a - 10), color=RED)
    return m


THINGS = {"filter_big": (filter_body, 40), "filter_strap": (strap, 40)}

if __name__ == "__main__":
    folder = sys.argv[1]
    for name, (make, smooth) in THINGS.items():
        mesh = make()
        path = os.path.join(folder, name + ".obj")
        size = mesh.save(path, smooth)
        v = np.array(mesh.v)
        print(name, "tris", mesh.triangles(), "from", v.min(0).round(3), "to", v.max(0).round(3), os.path.getsize(path) // 1024, "KB")
