"""Build the three boats that come by to trade: a wooden trawler, a home made catamaran and a scrap barge.

Usage:  python make_boats.py <models folder> [trawler] [catamaran] [barge]

One file for each paint on each boat. game/workshop/build/traders.gd puts them together and says where people stand.
The water is at height 0, the bow points to -z, and everything is in metres. Pictures come from paint_boats.py.
"""
import math
import os
import random
import sys
import numpy as np
from make_meshes import SEAMS
from meshkit import Mesh, rot, unit

CREAM, RUST, INKY = (0.93, 0.89, 0.78), (0.52, 0.24, 0.14), (0.10, 0.10, 0.12)
STEEL, GREY, WHITE = (0.52, 0.54, 0.55), (0.42, 0.44, 0.45), (0.96, 0.96, 0.93)
NET_GREEN, FLOAT = (0.13, 0.34, 0.26), (0.95, 0.42, 0.10)

# Where each sign is in boat_signs.webp, in pixels out of 1024 by 512. paint_boats.py draws them in the same places.
SIGNS = {
    "patience": (0, 0, 512, 96), "thread": (0, 96, 512, 192), "finders": (0, 192, 512, 288), "fish": (512, 0, 768, 192),
    "tailor": (768, 0, 1024, 192), "junk": (512, 192, 768, 384), "cat": (768, 192, 1024, 288), "rego": (0, 288, 256, 352),
    "dial": (768, 288, 896, 416), "solar": (0, 352, 384, 512), "radio": (896, 288, 1024, 352), "cold": (512, 384, 768, 448),
    "plate": (768, 416, 1024, 512), "quilt": (384, 352, 512, 512),
}
# And each piece of cloth in boat_cloth.webp, out of 1024 by 1024.
CLOTH = {
    "sail": (0, 0, 600, 1024), "shirt_red": (608, 8, 808, 218), "shirt_blue": (816, 8, 1016, 218), "johns": (608, 226, 758, 526),
    "towel": (766, 226, 1016, 426), "sock_a": (766, 434, 846, 594), "sock_b": (854, 434, 934, 594), "quilt": (608, 602, 868, 862),
    "dress": (876, 602, 1016, 862), "flags": (608, 870, 1016, 1016),
}


def in_light(m):
    """The colours here are chosen as you see them. The game multiplies with amounts of light, so turn them into that."""
    m.c = [tuple(min(max(x, 0.0), 1.0) ** 2.2 for x in c) for c in m.c]


class Boat:
    """One mesh for each paint."""

    def __init__(self, name):
        self.name, self.parts, self.rng = name, {}, random.Random(name)

    def __getitem__(self, paint):
        return self.parts.setdefault(paint, Mesh())

    def save(self, folder):
        total = 0
        for paint, m in self.parts.items():
            if paint != "cloth":   # there the colours say how it moves
                in_light(m)
            total += m.save(os.path.join(folder, f"{self.name}_{paint}.obj"), 38)
        print(self.name, total, "triangles,", ", ".join(f"{p} {m.triangles()}" for p, m in self.parts.items()))


# ---------------------------------------------------------------- small helpers

def board_v(k):
    """One board of the wood picture."""
    k %= len(SEAMS) - 1
    return 1 - (SEAMS[k] + 1) / 1024, 1 - (SEAMS[k + 1] - 1) / 1024


def paint_v(k, cream=False):
    """One board of boat_planks.webp: three blue ones on top, three cream ones below."""
    row = (k % 3 + (3 if cream else 0)) * 1024 / 6
    return 1 - (row + 4) / 1024, 1 - (row + 1024 / 6 - 4) / 1024


def tone(rng, c=(1, 1, 1), by=0.10):
    s = rng.uniform(1 - by, 1 + by * 0.6)
    return tuple(min(x * s, 1.6) for x in c)


def quad(m, a, b, c, d, uv=((0, 0), (1, 0), (1, 1), (0, 1)), color=(1, 1, 1)):
    """Four corners, anticlockwise as you look at it."""
    m.add([a, b, c, d], [(0, 1, 2, 3)], [uv], color)


def face(m, centre, right, up, w, h, uv=((0, 0), (1, 0), (1, 1), (0, 1)), color=(1, 1, 1)):
    c, r, u = np.asarray(centre, float), unit(right) * w / 2, unit(up) * h / 2
    quad(m, c - r - u, c + r - u, c + r + u, c - r + u, uv, color)


def spot(table, name, wide, high):
    x0, y0, x1, y1 = table[name]
    x0, y0, x1, y1 = (x0 + 1.5) / wide, (y0 + 1.5) / high, (x1 - 1.5) / wide, (y1 - 1.5) / high
    return (x0, 1 - y1), (x1, 1 - y1), (x1, 1 - y0), (x0, 1 - y0)


def sign(b, name, centre, right, up, w, h, back=0.03):
    """A picture on a board. Its edges and back are plain wood."""
    right, up = unit(right), unit(up)
    out = np.cross(right, up)
    face(b["signs"], np.asarray(centre, float) + out * (back / 2 + 0.002), right, up, w, h, spot(SIGNS, name, 1024, 512))
    if back:
        b["wood"].box((w + 0.02, h + 0.02, back), centre, np.stack([right, up, out], 1), 0.385, (0.8, 0.8, 0.8))


def frame(a, b, up=(0, 1, 0)):
    """Axes for something long that runs from a to b: its side, its top and its length."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    z = unit(b - a)
    x = unit(np.cross(up, z)) if abs(np.dot(unit(up), z)) < 0.98 else unit(np.cross((1, 0, 0), z))
    return np.stack([x, np.cross(z, x), z], 1)


def beam(b, start, end, wide, thick, up=(0, 1, 0), paint="wood", color=(1, 1, 1), plank=None):
    """A straight piece of timber or steel. Each side of it shows one whole board, so it gets inked edges."""
    start, end = np.asarray(start, float), np.asarray(end, float)
    m, long = frame(start, end, up), np.linalg.norm(end - start)
    k = b.rng.randrange(12) if plank is None else plank
    v0, v1 = board_v(k) if paint == "wood" else ((0.0, wide) if paint != "paint" else paint_v(k, True))
    u0 = b.rng.random() * 3
    u1 = u0 + long / (2.6 if paint == "wood" else 1.0)
    x, y = m[:, 0] * wide / 2, m[:, 1] * thick / 2
    ring = [(-x - y), (x - y), (x + y), (-x + y)]
    mesh, c = b[paint], tone(b.rng, color, 0.08)
    for i in range(4):
        p, q = ring[i], ring[(i + 1) % 4]
        thin = i % 2 == 1
        lo, hi = (v0, v0 + (v1 - v0) * min(thick / wide, 1.0)) if thin else (v0, v1)
        quad(mesh, start + q, start + p, end + p, end + q, ((u0, hi), (u0, lo), (u1, lo), (u1, hi)), c)
    s = 0.12
    quad(mesh, *(start + p for p in ring), ((u0, v0), (u0 + s, v0), (u0 + s, v1), (u0, v1)), c)
    quad(mesh, *(end + p for p in reversed(ring)), ((u0, v0), (u0 + s, v0), (u0 + s, v1), (u0, v1)), c)


def pole(b, path, radius, sides=7, paint="wood", color=(1, 1, 1)):
    v = (1 - SEAMS[6] / 1024, 1 - SEAMS[4] / 1024) if paint == "wood" else (0, 0.35)
    b[paint].tube(path, radius, sides, 1 / 2.6 if paint == "wood" else 1.0, v, color)


def cord(b, start, end, sag=0.0, r=0.012, steps=1, paint="rope", color=(1, 1, 1), sides=3):
    a, c = np.asarray(start, float), np.asarray(end, float)
    n = steps if sag == 0 else max(steps, 6)
    pts = [a + (c - a) * t + np.array([0, -sag * 4 * t * (1 - t), 0]) for t in np.linspace(0, 1, n + 1)]
    b[paint].tube(pts, r, sides, 6.0, (0, 1), color, caps=False)
    return pts


def lathe(m, profile, sides=10, at=(0, 0, 0), matrix=None, color=(1, 1, 1), uv=1.0, caps=True, colors=None):
    """Spin a profile of (radius, height) round the upright axis."""
    rings, us, d = [], [], 0.0
    for i, (r, y) in enumerate(profile):
        if i:
            d += math.hypot(r - profile[i - 1][0], y - profile[i - 1][1])
        rings.append([np.array([r * math.cos(a), y, r * math.sin(a)]) for a in (2 * math.pi * k / sides for k in range(sides))])
        us.append(d * uv)
    wide = max(r for r, _ in profile) * 2 * math.pi * uv
    part = Mesh()
    cols = [c for c in colors for _ in range(sides)] if colors else color
    part.loft(rings, us, [wide * k / sides for k in range(sides + 1)], cols, caps)
    m.merge(part, matrix, at)


def ball(m, at, r, color, sides=7, rings=4, squash=1.0, matrix=None):
    prof = [(max(r * math.sin(math.pi * i / rings), r * 0.04), -r * squash * math.cos(math.pi * i / rings)) for i in range(rings + 1)]
    lathe(m, prof, sides, at, matrix, color)


def blob(m, at, size, color, rng, sides=8, rings=5, rough=0.12, matrix=None):
    """A lumpy heap."""
    pts = []
    for i in range(rings + 1):
        a = math.pi * i / rings
        pts.append([np.array([math.sin(a) * math.cos(t) * size[0], -math.cos(a) * size[1], math.sin(a) * math.sin(t) * size[2]]) * rng.uniform(1 - rough, 1 + rough)
                    for t in (2 * math.pi * k / sides for k in range(sides))])
    part = Mesh()
    cols = [tone(rng, color, 0.22) for _ in range((rings + 1) * sides)]
    part.loft(pts, [i * 0.2 for i in range(rings + 1)], [k * 0.25 for k in range(sides + 1)], cols)
    m.merge(part, matrix, at)


def tyre(b, at, axis="x", r=0.31, turned=0.0, sides=12, color=(0.17, 0.17, 0.18)):
    w = 0.09 * r / 0.31
    prof = [(r * 0.55, -w * 0.75), (r * 0.66, -w), (r * 0.90, -w * 0.94), (r, -w * 0.62), (r, w * 0.62), (r * 0.90, w * 0.94), (r * 0.66, w), (r * 0.55, w * 0.75), (r * 0.55, -w * 0.75)]
    dark, lit = tuple(c * 0.6 for c in color), tuple(c * 1.35 for c in color)
    cols = [dark, color, color, lit, lit, color, color, dark, dark]
    m = {"x": rot("z", 90), "y": np.eye(3), "z": rot("x", 90)}[axis]
    lathe(b["scuffed"], prof, sides, at, rot("y", turned) @ m, caps=False, colors=cols)


def ring_of(centre, normal, r, steps=10):
    n = unit(normal)
    a = unit(np.cross(n, [0, 1, 0] if abs(n[1]) < 0.9 else [1, 0, 0]))
    c = np.cross(n, a)
    return [np.asarray(centre, float) + r * (math.cos(t) * a + math.sin(t) * c) for t in np.linspace(0, 2 * math.pi, steps, endpoint=False)]


def lashing(b, at, axis, r, turns=3, rope=0.013):
    axis = unit(axis)
    for i in range(turns):
        b["rope"].tube(ring_of(np.asarray(at, float) + axis * (i - (turns - 1) / 2) * rope * 2, axis + np.array([0.05, 0.04, -0.05]), r + rope * 0.6, 8), rope, 4, 6.0, loop=True)


def window(b, centre, right, up, w, h, rim=0.05, color=RUST, glow=(1.0, 0.78, 0.42), bars=0):
    """Glass that lights up at night, in a frame."""
    c, r, u = np.asarray(centre, float), unit(right), unit(up)
    out = np.cross(r, u)
    face(b["lamps"], c + out * 0.012, r, u, w, h, color=glow)
    for s in (-1, 1):
        beam(b, c + r * s * (w / 2 + rim / 2) - u * (h / 2 + rim), c + r * s * (w / 2 + rim / 2) + u * (h / 2 + rim), rim, 0.05, out, "scuffed", color)
        beam(b, c + u * s * (h / 2 + rim / 2) - r * w / 2, c + u * s * (h / 2 + rim / 2) + r * w / 2, rim, 0.05, out, "scuffed", color)
    for i in range(bars):
        x = (i + 1) / (bars + 1) - 0.5
        beam(b, c + r * w * x - u * h / 2 + out * 0.012, c + r * w * x + u * h / 2 + out * 0.012, 0.025, 0.02, out, "scuffed", color)


def lamp(b, at, r=0.05, color=(1.0, 0.80, 0.45), cap=True):
    ball(b["lamps"], at, r, color, 6, 3)
    if cap:
        lathe(b["iron"], [(r * 0.5, r * 1.6), (r * 1.7, r * 0.5), (r * 1.75, r * 0.35)], 7, at, None, (0.6, 0.6, 0.6), 1.4)


def boards_between(b, left, right, count, paint="wood", cream=True, first=0, color=(1, 1, 1), along=2.6):
    """Boards laid side by side between two lines of points. Each board follows both."""
    u = 0.0
    starts = [b.rng.random() * 3 for _ in range(count)]
    cols = [tone(b.rng, color, 0.13) for _ in range(count)]
    for i in range(len(left) - 1):
        a0, a1, c0, c1 = (np.asarray(p, float) for p in (left[i], right[i], left[i + 1], right[i + 1]))
        du = np.linalg.norm((c0 + c1 - a0 - a1) / 2) / along
        for j in range(count):
            f0, f1 = j / count, (j + 1) / count
            v0, v1 = board_v(j * 5 + first) if paint == "wood" else paint_v(j + first, cream)
            s = starts[j] + u
            quad(b[paint], a0 + (a1 - a0) * f0, a0 + (a1 - a0) * f1, c0 + (c1 - c0) * f1, c0 + (c1 - c0) * f0,
                 ((s, v0), (s, v1), (s + du, v1), (s + du, v0)), cols[j])
        u += du


def wall(b, low_left, low_right, high, count, cream=True, color=(1, 1, 1)):
    """An upright wall of painted boards. Low left and low right are as you look at it from outside."""
    a, c, up = np.asarray(low_left, float), np.asarray(low_right, float), np.array([0, high, 0.0])
    boards_between(b, [c, a], [c + up, a + up], count, "paint", cream, b.rng.randrange(3), color, 1.6)


def fish(b, at, long, color, turned=0.0, lying=80.0, belly=(0.85, 0.85, 0.82)):
    rings, cols = [], []
    for t, h, w in ((0.0, 0.02, 0.015), (0.12, 0.10, 0.06), (0.32, 0.155, 0.08), (0.62, 0.11, 0.055), (0.84, 0.035, 0.02), (1.0, 0.13, 0.006)):
        z = (t - 0.5) * long
        rings.append([np.array(p) for p in ((0, h * long, z), (w * long, 0.02 * long, z), (0, -h * long, z), (-w * long, 0.02 * long, z))])
        cols += [color, tuple(0.55 * c + 0.45 * w for c, w in zip(color, belly)), belly, tuple(0.55 * c + 0.45 * w for c, w in zip(color, belly))]
    part = Mesh()
    part.loft(rings, [i * 0.1 for i in range(6)], [0, 0.1, 0.2, 0.3, 0.4], cols)
    b["scuffed"].merge(part, rot("y", turned) @ rot("z", lying), at)


def fish_box(b, at, size, color, load, turned=0.0):
    """An open box of ice with fish on top."""
    w, h, l = size
    m = rot("y", turned)
    at = np.asarray(at, float)
    t = 0.03
    for dx, dz, sx, sz in ((-w / 2 + t / 2, 0, t, l), (w / 2 - t / 2, 0, t, l), (0, -l / 2 + t / 2, w, t), (0, l / 2 - t / 2, w, t)):
        b["scuffed"].box((sx, h, sz), at + m @ np.array([dx, h / 2, dz]), m, 1.0, color)
    n, k = 4, 3
    pts = [[at + m @ np.array([(i / n - 0.5) * (w - 2 * t), h * 0.72 + b.rng.uniform(-0.02, 0.03), (j / k - 0.5) * (l - 2 * t)]) for i in range(n + 1)] for j in range(k + 1)]
    for j in range(k):
        for i in range(n):
            quad(b["scuffed"], pts[j + 1][i], pts[j + 1][i + 1], pts[j][i + 1], pts[j][i], color=tone(b.rng, (0.86, 0.95, 1.0), 0.12))
    for c, long, x, z, a in load:
        fish(b, at + m @ np.array([x, h * 0.72 + 0.045 + long * 0.03, z]), long, c, turned + a, b.rng.uniform(70, 100))


# ---------------------------------------------------------------- the trawler

DECK = 0.80


class Hull:
    """The shape of the trawler. t runs from 0 at the stern to 1 at the bow."""
    Z = [5.0, 3.9, 2.55, 1.65, 0.6, -0.5, -1.5, -2.45, -3.2, -3.9, -4.5, -4.95, -5.25]
    BANDS = 8

    def __init__(self):
        self.t = [(5.0 - z) / 10.25 for z in self.Z]

    def wide(self, t):
        if t < 0.35:
            return 1.45 + 0.33 * math.sin(t / 0.35 * math.pi / 2)
        return 0.06 + 1.72 * (1 - ((t - 0.35) / 0.65) ** 2.5)

    def rail(self, t):
        return 1.55 + 0.78 * max(0.0, (t - 0.36) / 0.64) ** 1.8 + 0.06 * max(0.0, 0.2 - t) / 0.2

    def level(self, t, k):
        return 0.05 + (self.rail(t) - 0.05) * k / self.BANDS

    def at(self, i, y, side=1, inside=0.0):
        t = self.t[i]
        top = self.wide(t)
        low = top * (0.94 if t < 0.45 else 0.94 - 0.42 * ((t - 0.45) / 0.55) ** 1.4)
        w = low + (top - low) * min(max(y - 0.05, 0) / (self.rail(t) * 0.8), 1.0) ** 0.8
        z = self.Z[i] - 0.62 * max(0.0, (t - 0.7) / 0.3) ** 1.6 * (y / 2.3) + (0.22 * y / 1.5 if i == 0 else 0.0)
        return np.array([side * max(w - inside, 0.0), y, z])

    def under(self, i, side=1):
        t = self.t[i]
        low = self.at(i, 0.05)[0]
        deep = float(np.interp(t, [0, 0.12, 0.5, 0.85, 0.95, 1.0], [0.45, 0.80, 0.98, 0.90, 0.55, 0.12]))
        z = self.Z[i]
        return [np.array([side * w, y, z]) for w, y in ((0.03, -deep), (low * 0.62, -deep * 0.62), (low * 0.98, -0.18))] + [self.at(i, 0.05, side)]


def trawler():
    b, h = Boat("trawler"), Hull()
    rng, n = b.rng, len(Hull.Z)
    red = (0.50, 0.20, 0.15)
    # the skin: red below the water, blue boards above it, one cream board under the rail
    starts = [rng.random() * 4 for _ in range(h.BANDS)]
    shade = [rng.uniform(0.88, 1.06) for _ in range(h.BANDS)]
    for side in (1, -1):
        def put(m, a, c, d, e, uv, col):
            quad(m, *((a, c, d, e) if side > 0 else (e, d, c, a)), uv if side > 0 else tuple(reversed(uv)), col)
        for i in range(n - 1):
            p, q = h.under(i, side), h.under(i + 1, side)
            for k in range(3):
                put(b["scuffed"], p[k], q[k], q[k + 1], p[k + 1], ((h.Z[i] / 2, k / 3), (h.Z[i + 1] / 2, k / 3), (h.Z[i + 1] / 2, k / 3 + 0.3), (h.Z[i] / 2, k / 3 + 0.3)),
                    tone(rng, red if k < 2 else (0.34, 0.20, 0.16), 0.08))
            for k in range(h.BANDS):
                if i == 2 and k >= 4:
                    continue   # the gate
                y = [h.level(h.t[i], k), h.level(h.t[i + 1], k), h.level(h.t[i + 1], k + 1), h.level(h.t[i], k + 1)]
                pts = [h.at(i, y[0], side), h.at(i + 1, y[1], side), h.at(i + 1, y[2], side), h.at(i, y[3], side)]
                v0, v1 = paint_v(k, k == h.BANDS - 1)
                u0, u1 = starts[k] - h.Z[i] / 1.6, starts[k] - h.Z[i + 1] / 1.6
                s = shade[k]
                wet = (0.70, 0.76, 0.66) if k == 0 else (1, 1, 1)
                stain = [(1.0, 0.70, 0.50) if j in (1, 4, 8) and 0 < k < 5 else (1, 1, 1) for j in (i, i + 1, i + 1, i)]
                cols = [tuple(s * w * r for w, r in zip(wet, x)) for x in stain]
                put(b["paint"], *pts, ((u0, v1), (u1, v1), (u1, v0), (u0, v0)), cols if side > 0 else list(reversed(cols)))
                if k >= 4 and i < 7:   # the inside of it, down to the deck
                    pts = [h.at(i, y[0], side, 0.07), h.at(i + 1, y[1], side, 0.07), h.at(i + 1, y[2], side, 0.07), h.at(i, y[3], side, 0.07)]
                    v0, v1 = paint_v(k + 1, True)
                    put(b["paint"], pts[1], pts[0], pts[3], pts[2], ((u1, v1), (u0, v1), (u0, v0), (u1, v0)), tone(rng, (0.86, 0.86, 0.86), 0.08))
        for i in (0, 1, 2, 3, 4, 5, 6):   # posts along the inside
            lo, hi = h.at(i, DECK, side, 0.10), h.at(i, h.rail(h.t[i]), side, 0.10)
            if i == 0:
                lo[2] -= 0.10
                hi[2] -= 0.10
            beam(b, lo, hi, 0.09, 0.07, (0, 0, 1), "scuffed", CREAM)
        # the rail on top, in two lengths because of the gate, and a rubbing strip at the height of the deck
        for part in (range(0, 3), range(3, n)):
            for i, j in zip(part, list(part)[1:]):
                a, c = h.at(i, h.rail(h.t[i]), side, 0.035), h.at(j, h.rail(h.t[j]), side, 0.035)
                beam(b, a + (0, 0.03, 0), c + (0, 0.03, 0), 0.17, 0.06, color=(0.80, 0.50, 0.38), plank=3)
        b["wood"].tube([h.at(i, h.level(h.t[i], 4) - 0.02, side) + np.array([side * 0.015, 0, 0]) for i in range(n)], 0.045, 5, 1 / 2.6, board_v(4), (0.72, 0.62, 0.55))
        # a ladder over the side
        g = h.at(2, 0.4, side)[0] * side + 0.05
        for z in (1.86, 2.34):
            pole(b, [(side * (g + 0.02), -0.65, z), (side * (g + 0.02), 0.80, z), (side * (g - 0.08), 0.90, z)], 0.02, 5, "iron")
        for y in (-0.55, -0.28, 0.0, 0.27, 0.54):
            pole(b, [(side * (g + 0.02), y, 1.86), (side * (g + 0.02), y, 2.34)], 0.018, 5, "iron")
        for z in (-1.0, 0.35, 3.35):   # tyres to lie against
            x = np.interp(z, [-1.5, 0.6, 3.9], [h.at(6, 0.6)[0], h.at(4, 0.6)[0], h.at(1, 0.6)[0]])
            tyre(b, (side * (x + 0.11), 0.62, z), "x")
            cord(b, (side * (x + 0.10), 0.92, z), (side * (x - 0.02), 1.60, z), r=0.014)
        # its number on the bow
        p = [h.at(i, y, side) + np.array([side * 0.016, 0, 0]) for i, y in ((9, 1.18), (8, 1.16), (8, 1.44), (9, 1.46))]
        uv = spot(SIGNS, "rego", 1024, 512)
        quad(b["signs"], *((p[1], p[0], p[3], p[2]) if side > 0 else p), uv)
    # the stern
    for k in range(3):
        p, q = h.under(0, -1), h.under(0, 1)
        quad(b["scuffed"], p[k], q[k], q[k + 1], p[k + 1], color=tone(rng, red, 0.08))
    for k in range(h.BANDS):
        y0, y1 = h.level(0, k), h.level(0, k + 1)
        v0, v1 = paint_v(k, k == h.BANDS - 1)
        quad(b["paint"], h.at(0, y0, -1), h.at(0, y0, 1), h.at(0, y1, 1), h.at(0, y1, -1), ((0, v1), (1.8, v1), (1.8, v0), (0, v0)), tone(rng, (1, 1, 1), 0.08))
        if k >= 4:
            a = [h.at(0, y, s, 0.07) - np.array([0, 0, 0.07]) for y, s in ((y0, 1), (y0, -1), (y1, -1), (y1, 1))]
            quad(b["paint"], *a, ((0, paint_v(k, True)[1]), (1.8, paint_v(k, True)[1]), (1.8, paint_v(k, True)[0]), (0, paint_v(k, True)[0])), (0.86, 0.86, 0.86))
    r0 = h.rail(0)
    beam(b, h.at(0, r0, -1) + (0, 0.03, -0.03), h.at(0, r0, 1) + (0, 0.03, -0.03), 0.17, 0.06, color=(0.80, 0.50, 0.38), plank=3)
    tilt = unit((0, 1, 0.147))
    sign(b, "patience", (0, 1.12, 5.0 + 0.147 * 1.12 + 0.02), (1, 0, 0), tilt, 1.75, 0.33)
    # the stem
    path = [h.at(12, y) * (0, 1, 1) + (0, 0, -0.03) for y in (-0.10, 0.5, 1.2, 1.9, 2.42)]
    b["wood"].tube(path, 0.075, 6, 1 / 2.6, board_v(4), (0.55, 0.34, 0.27))
    # decks
    main = range(0, 8)
    boards_between(b, [h.at(i, DECK, -1, 0.05) for i in main], [h.at(i, DECK, 1, 0.05) for i in main], 15, color=(1.05, 1.02, 0.98))
    fore = range(7, n)
    up = lambda i: h.rail(h.t[i]) - 0.30
    boards_between(b, [h.at(i, up(i), -1, 0.03) for i in fore], [h.at(i, up(i), 1, 0.03) for i in fore], 11, color=(1.0, 0.97, 0.93))
    y = up(7)
    wall(b, (-1.62, DECK, -2.45), (1.62, DECK, -2.45), y - DECK, 3)
    # the wheelhouse
    x, z0, z1, top = 0.95, -2.36, -0.36, 2.84
    tall = top - DECK
    wall(b, (-x, DECK, z1), (x, DECK, z1), tall, 11)
    wall(b, (x, DECK, z1), (x, DECK, z0), tall, 11)
    wall(b, (-x, DECK, z0), (-x, DECK, z1), tall, 11)
    wall(b, (x, DECK, z0), (-x, DECK, z0), tall, 11)
    for sx in (-1, 1):
        for z in (z0, z1):
            beam(b, (sx * x, DECK, z), (sx * x, top, z), 0.09, 0.09, (0, 0, 1), "scuffed", RUST)
    for i in (-1, 0, 1):
        window(b, (i * 0.60, 2.32, z0), (-1, 0, 0), (0, 1, 0), 0.46, 0.50)
    for z in (-1.86, -1.05):
        window(b, (x, 2.32, z), (0, 0, -1), (0, 1, 0), 0.52, 0.48)
        window(b, (-x, 2.32, z), (0, 0, 1), (0, 1, 0), 0.52, 0.48)
    # its door, a little open, and a round window
    for i in range(4):
        beam(b, (-0.78 + 0.155 * i, DECK + 0.06, z1 + 0.035), (-0.78 + 0.155 * i, 2.62, z1 + 0.035), 0.15, 0.04, (0, 0, 1), "paint", (0.52, 0.72, 0.85), i)
    b["lamps"].tube([(-0.545, 2.16, z1 + 0.055), (-0.545, 2.16, z1 + 0.072)], 0.13, 10, color=(1.0, 0.78, 0.42))
    b["iron"].tube(ring_of((-0.545, 2.16, z1 + 0.07), (0, 0, 1), 0.145, 10), 0.022, 5, 1.4, loop=True)
    ball(b["iron"], (-0.30, 1.72, z1 + 0.09), 0.032, (0.9, 0.8, 0.5), 6, 3)
    sign(b, "cat", (0.45, 1.62, z1 + 0.02), (1, 0, 0), (0, 1, 0), 0.62, 0.23, 0.02)
    lathe(b["scuffed"], [(0.155, -0.03), (0.21, -0.055), (0.27, 0.0), (0.21, 0.055), (0.155, 0.03), (0.155, -0.03)], 12, (0.45, 2.20, z1 + 0.06), rot("x", 90), caps=False, color=(0.90, 0.36, 0.16))
    # the roof, bent a little so that the rain runs off
    arc = [(-1.14, 2.80), (-0.76, 2.875), (-0.38, 2.915), (0, 2.93), (0.38, 2.915), (0.76, 2.875), (1.14, 2.80)]
    ring = [(px, py) for px, py in arc] + [(px, py - 0.07) for px, py in reversed(arc)]
    b["scuffed"].loft([[np.array([px, py, z]) for px, py in ring] for z in (-0.06, -2.66)], [0, 2.6], [i * 0.2 for i in range(len(ring) + 1)], (0.60, 0.27, 0.17))
    # what is on it: a stove pipe, two brass horns, a lamp, an aerial and a cat that likes the warm
    pole(b, [(-0.60, 2.80, -0.85), (-0.60, 3.42, -0.85)], 0.062, 8, "iron", (0.55, 0.5, 0.5))
    pole(b, [(-0.60, 3.40, -0.85), (-0.60, 3.50, -0.85)], 0.078, 8, "iron", (0.55, 0.5, 0.5))
    lathe(b["iron"], [(0.14, 0.0), (0.15, 0.015), (0.02, 0.10)], 8, (-0.60, 3.56, -0.85), None, (0.5, 0.45, 0.45), 1.4)
    for px, long in ((0.30, 0.42), (0.46, 0.34)):
        lathe(b["scuffed"], [(0.018, 0.0), (0.022, long * 0.6), (0.045, long * 0.85), (0.085, long)], 8, (px, 3.00, -2.20), rot("x", -90), (0.86, 0.62, 0.22))
        beam(b, (px, 2.86, -2.30), (px, 3.0, -2.30), 0.03, 0.03, (0, 0, 1), "iron")
    cat(b, (0.30, 2.915, -0.62), 150)
    cord(b, (0.90, 2.80, -0.45), (0.98, 4.7, -0.35), r=0.008, paint="iron", color=(0.7, 0.7, 0.7))
    for sx, c in ((-1, (1.0, 0.16, 0.10)), (1, (0.10, 0.95, 0.35))):   # red to the left, green to the right
        b["iron"].box((0.05, 0.16, 0.24), (sx * 0.985, 2.66, -2.12), uv=1.4, color=INKY)
        ball(b["lamps"], (sx * 1.03, 2.66, -2.14), 0.05, c, 6, 3)
    # the mast, its boom, and the two long poles that carry the nets, folded up
    pole(b, [(0, DECK, 0.0), (0, 3.2, 0.0), (0, 5.7, 0.0)], [0.085, 0.075, 0.05], 8, color=(0.95, 0.88, 0.8))
    lamp(b, (0, 5.80, 0.0), 0.06, (1.0, 0.95, 0.8))
    pole(b, [(0, 1.95, 0.08), (0, 3.55, 3.9)], [0.055, 0.045], 7)
    cord(b, (0, 5.45, 0.0), (0, 3.55, 3.85), r=0.012)
    cord(b, (0, 4.45, 0.0), (0, 2.80, 2.1), r=0.012)
    for side in (1, -1):
        foot, tip = np.array([side * 1.55, 1.62, 0.05]), np.array([side * 2.55, 6.1, 0.25])
        pole(b, [foot, (foot + tip) / 2 + (side * 0.03, 0, 0), tip], [0.055, 0.05, 0.032], 7, color=(0.92, 0.86, 0.78))
        cord(b, (0, 5.5, 0), foot + (tip - foot) * 0.72, 0.10)
        cord(b, tip, (side * 0.25, h.rail(1) + 0.02, -5.15), 0.25, 0.010)
        cord(b, tip, (side * 1.42, r0 + 0.05, 4.7), 0.20, 0.010)
        cord(b, foot + (tip - foot) * 0.95, foot + (tip - foot) * 0.35 + (side * 0.18, 0, 0.1), 0.0, 0.014, color=(0.5, 0.75, 0.6))
        for f in (0.45, 0.6, 0.75, 0.9):
            ball(b["scuffed"], foot + (tip - foot) * f + (side * 0.13, 0, 0.09), 0.06, FLOAT, 6, 4)
    # the winch
    for px in (-0.62, 0.0, 0.62):
        b["iron"].box((0.05, 0.72, 0.40), (px, DECK + 0.36, 0.78), uv=1.4, color=(0.75, 0.62, 0.55))
    pole(b, [(-0.78, DECK + 0.46, 0.78), (0.78, DECK + 0.46, 0.78)], 0.035, 7, "iron")
    for px in (-0.31, 0.31):
        b["rope"].tube([(px - 0.24, DECK + 0.46, 0.78), (px + 0.24, DECK + 0.46, 0.78)], 0.19, 10, 6.0, (0, 9))
        for e in (-0.25, 0.25):
            b["iron"].tube([(px + e - 0.012, DECK + 0.46, 0.78), (px + e + 0.012, DECK + 0.46, 0.78)], 0.27, 12, 1.4, (0, 1), (0.8, 0.75, 0.7))
    b["iron"].tube(ring_of((0.80, DECK + 0.46, 0.78), (1, 0, 0), 0.20, 10), 0.016, 5, 1.4, color=(0.9, 0.3, 0.2), loop=True)
    for a in (0, 90):
        d = rot("x", a) @ np.array([0, 0.2, 0])
        b["iron"].tube([np.array([0.80, DECK + 0.46, 0.78]) - d, np.array([0.80, DECK + 0.46, 0.78]) + d], 0.012, 4, 1.4)
    # the net drum across the stern, under a steel frame
    for side in (1, -1):
        pole(b, [(side * 1.22, DECK, 4.40), (side * 1.12, 2.95, 4.32)], 0.05, 7, "iron", (0.85, 0.7, 0.6))
        b["scuffed"].tube([(side * 0.93, DECK + 0.62, 4.36), (side * 0.97, DECK + 0.62, 4.36)], 0.47, 14, color=(0.22, 0.38, 0.50))
        cord(b, (side * 1.12, 2.93, 4.32), (side * 1.40, r0, 4.95), r=0.012, paint="iron")
        b["iron"].tube([(side * 0.55, 2.72, 4.32), (side * 0.60, 2.72, 4.32)], 0.10, 9, 1.4, color=(0.8, 0.7, 0.6))
    pole(b, [(-1.14, 2.95, 4.32), (1.14, 2.95, 4.32)], 0.05, 7, "iron", (0.85, 0.7, 0.6))
    net = [[np.array([px, DECK + 0.62 + r * math.cos(a), 4.36 + r * math.sin(a)]) for a in np.linspace(0, 2 * math.pi, 11, endpoint=False)
            for r in [rr * rng.uniform(0.92, 1.06)]] for px, rr in ((-0.92, 0.33), (-0.55, 0.38), (-0.1, 0.35), (0.35, 0.39), (0.92, 0.32))]
    b["fabric"].loft(net, [0, 0.9, 1.9, 2.9, 4.0], [k * 0.3 for k in range(12)], [tone(rng, NET_GREEN, 0.3) for _ in range(55)])
    for i in range(7):
        a = 0.6 + i * 0.75
        ball(b["scuffed"], (-0.78 + 0.26 * i, DECK + 0.62 + 0.39 * math.cos(a), 4.36 + 0.39 * math.sin(a)), 0.065, FLOAT, 6, 4)
    lamp(b, (0.0, 2.80, 4.30), 0.065)
    # more net, drying over the rail, and a heap of it
    blob(b["fabric"], (-1.02, DECK + 0.16, 3.62), (0.42, 0.24, 0.38), NET_GREEN, rng)
    ball(b["scuffed"], (-0.80, DECK + 0.32, 3.42), 0.07, FLOAT, 6, 4)
    ball(b["scuffed"], (-1.12, DECK + 0.40, 3.70), 0.07, FLOAT, 6, 4)
    # the stall: a plank on two boxes, with the catch on ice
    for px in (-0.38, 0.62):
        b["scuffed"].box((0.42, 0.50, 0.50), (px + 0.15, DECK + 0.25, 3.42), rot("y", 4 * px), 1.0, (0.30, 0.45, 0.58))
    beam(b, (-0.62, DECK + 0.525, 3.42), (1.18, DECK + 0.525, 3.42), 0.62, 0.05, color=(1.0, 0.95, 0.9))
    silver, rose, blue = (0.50, 0.58, 0.62), (0.82, 0.34, 0.28), (0.22, 0.42, 0.62)
    fish_box(b, (-0.28, DECK + 0.55, 3.42), (0.60, 0.17, 0.50), (0.85, 0.86, 0.82), [(rose, 0.46, 0.02, -0.08, 80), (silver, 0.42, -0.03, 0.08, 95), (blue, 0.36, 0.08, 0.17, 70)], 3)
    fish_box(b, (0.42, DECK + 0.55, 3.42), (0.60, 0.17, 0.50), (0.24, 0.46, 0.66), [(silver, 0.50, 0.0, -0.10, 92), (silver, 0.46, 0.03, 0.04, 84), (rose, 0.40, -0.05, 0.16, 100)], -4)
    sign(b, "fish", (0.22, DECK + 0.26, 3.085), (-1, 0, 0), (0, 1, -0.05), 0.60, 0.44, 0.02)
    # the scales, hung from the boom, and an old cool box
    cord(b, (0.98, 2.74, 3.32), (0.0, 3.32, 3.32), r=0.012)
    b["scuffed"].tube([(0.98, 2.52, 3.28), (0.98, 2.52, 3.36)], 0.17, 12, color=(0.85, 0.30, 0.20))
    face(b["signs"], (0.98, 2.52, 3.276), (-1, 0, 0), (0, 1, 0), 0.27, 0.27, spot(SIGNS, "dial", 1024, 512))
    cord(b, (0.98, 2.35, 3.32), (0.98, 2.05, 3.32), r=0.008, paint="iron")
    lathe(b["iron"], [(0.04, 0.0), (0.16, 0.02), (0.21, 0.08)], 10, (0.98, 1.74, 3.32), None, (1.2, 1.15, 1.1), 1.4)
    for a in (30, 150, 270):
        d = rot("y", a) @ np.array([0.2, 0, 0])
        cord(b, (0.98 + d[0], 1.82, 3.32 + d[2]), (0.98, 2.06, 3.32), r=0.005, paint="iron")
    b["scuffed"].box((0.62, 0.36, 0.38), (1.12, DECK + 0.18, 2.86), rot("y", 90), 1.0, (0.90, 0.92, 0.90))
    b["scuffed"].box((0.64, 0.07, 0.40), (1.12, DECK + 0.395, 2.86), rot("y", 90), 1.0, (0.20, 0.52, 0.66))
    face(b["signs"], (0.925, DECK + 0.18, 2.86), (0, 0, 1), (0, 1, 0), 0.50, 0.125, spot(SIGNS, "cold", 1024, 512))
    # the foredeck: a hatch, two posts, an anchor and a coil of chain
    b["paint"].box((0.70, 0.12, 0.62), (0, up(7) + 0.10, -3.05), rot("x", 3.5), 0.12, (0.50, 0.68, 0.80))
    for px in (-0.28, 0.28):
        pole(b, [(px, up(9) - 0.05, -3.95), (px, up(9) + 0.30, -3.95)], 0.05, 7, "iron", (0.8, 0.65, 0.55))
    pole(b, [(-0.36, up(9) + 0.20, -3.95), (0.36, up(9) + 0.20, -3.95)], 0.035, 6, "iron", (0.8, 0.65, 0.55))
    a = np.array([0.40, up(10) + 0.10, -4.55])
    b["iron"].tube([a + (0, 0, 0.45), a, a + (0.10, 0, -0.42)], 0.024, 5, 1.4)
    b["iron"].tube([a + (-0.16, 0.0, -0.18), a + (-0.02, 0.0, -0.42), a + (0.10, 0, -0.44), a + (0.26, 0.05, -0.30)], [0.010, 0.024, 0.028, 0.010], 5, 1.4)
    b["iron"].tube([a + (-0.14, 0.06, 0.40), a + (0.14, -0.02, 0.42)], 0.018, 5, 1.4)
    blob(b["iron"], (-0.42, up(9) + 0.03, -3.55), (0.22, 0.09, 0.22), (0.6, 0.5, 0.45), rng, 7, 4)
    return b


def cat(b, at, turned):
    """Asleep in a loaf, with one eye on the fish. Ginger."""
    ginger, dark, pale = (0.90, 0.50, 0.20), (0.70, 0.34, 0.12), (0.98, 0.90, 0.80)
    m = Mesh()
    rings, cols = [], []
    for z, w, h, y in ((-0.17, 0.045, 0.055, 0.075), (-0.12, 0.085, 0.095, 0.085), (0.0, 0.105, 0.115, 0.09), (0.11, 0.110, 0.110, 0.085), (0.18, 0.055, 0.06, 0.07)):
        rings.append([np.array([w * math.cos(t), max(y + h * math.sin(t), 0.0), z]) for t in (2 * math.pi * k / 9 for k in range(9))])
        cols += [(dark if len(rings) % 2 and 1 <= k <= 3 else ginger) for k in range(9)]
    m.loft(rings, [i * 0.1 for i in range(5)], [k * 0.05 for k in range(10)], cols)
    ball(m, (0, 0.20, -0.18), 0.068, ginger, 8, 5, 0.92)
    ball(m, (0, 0.183, -0.236), 0.030, pale, 6, 3, 0.8)
    ball(m, (0, 0.198, -0.262), 0.009, (0.75, 0.35, 0.32), 5, 3)
    for s in (-1, 1):
        m.add([(s * 0.018, 0.255, -0.185), (s * 0.062, 0.238, -0.175), (s * 0.052, 0.305, -0.180), (s * 0.040, 0.245, -0.150)],
              [(0, 1, 2), (1, 3, 2), (3, 0, 2)] if s < 0 else [(1, 0, 2), (3, 1, 2), (0, 3, 2)], [((0, 0), (0.1, 0), (0, 0.1))] * 3, dark)
        ball(m, (s * 0.027, 0.212, -0.240), 0.009, INKY, 5, 3)
        ball(m, (s * 0.035, 0.022, -0.185), 0.028, pale, 6, 3, 0.8)
    path = [(0.03, 0.05, 0.17), (0.12, 0.035, 0.16), (0.155, 0.032, 0.05), (0.145, 0.032, -0.05), (0.12, 0.034, -0.11)]
    m.tube(path, [0.026, 0.026, 0.025, 0.024, 0.014], 6, color=[c for i in range(5) for c in [dark if i % 2 else ginger] * 6])
    b["scuffed"].merge(m, rot("y", turned), at)


# ---------------------------------------------------------------- the catamaran

FLOOR = 0.72


def float_hull(b, x, colours, patches):
    """One of its two hulls: a long canoe of plywood, with a low step at the back to climb out of the water on."""
    rng = b.rng
    Z = [4.45, 4.2, 3.25, 3.15, 2.2, 1.0, -0.4, -1.8, -3.0, -3.9, -4.5, -4.85]
    W = [0.26, 0.34, 0.38, 0.38, 0.40, 0.40, 0.40, 0.38, 0.32, 0.22, 0.11, 0.02]
    TOP = [0.34, 0.34, 0.34, 0.60, 0.60, 0.60, 0.60, 0.62, 0.66, 0.74, 0.84, 0.92]
    DEEP = [0.10, 0.30, 0.42, 0.42, 0.46, 0.46, 0.46, 0.44, 0.36, 0.24, 0.08, -0.25]
    rows = []
    for z, w, t, d in zip(Z, W, TOP, DEEP):
        stripe = max(t - 0.14, 0.12)
        rows.append([np.array(p) for p in ((x, -d, z), (x + w * 0.72, -d * 0.62, z), (x + w * 0.96, 0.06, z), (x + w, stripe, z), (x + w, t, z), (x, t, z),
                                           (x - w, t, z), (x - w, stripe, z), (x - w * 0.96, 0.06, z), (x - w * 0.72, -d * 0.62, z))])
    base, stripe, low = colours
    for i in range(len(Z) - 1):
        for k in range(10):
            p, q, r, s = rows[i][k], rows[i + 1][k], rows[i + 1][(k + 1) % 10], rows[i][(k + 1) % 10]
            c = low if k in (0, 1, 8, 9) else (stripe if k in (3, 6) else ((0.72, 0.60, 0.44) if k in (4, 5) else base))
            if k in (2, 7) and (i, k) in patches:
                c = patches[(i, k)]
            quad(b["scuffed"], p, q, r, s, ((-Z[i] / 2, k / 4), (-Z[i + 1] / 2, k / 4), (-Z[i + 1] / 2, k / 4 + 0.25), (-Z[i] / 2, k / 4 + 0.25)), tone(rng, c, 0.10))
    back = rows[0]
    for k in range(4):
        quad(b["scuffed"], back[(9 - k) % 10 if k else 9], back[8 - k], back[1 + k + 1] if k < 3 else back[4], back[1 + k], color=low if k == 0 else base)
    quad(b["scuffed"], back[9], back[0], back[1], back[1], color=low)


def cloth_piece(b, name, corners, cols=4, rows=4):
    """Something hung by its top edge. corners: top left, top right, bottom right, bottom left. The picture's v doubles as how loose it is."""
    tl, tr, br, bl = (np.asarray(p, float) for p in corners)
    uv = spot(CLOTH, name, 1024, 1024)   # bottom left, bottom right, top right, top left
    verts, faces, uvs, shade = [], [], [], []
    for j in range(rows + 1):
        for i in range(cols + 1):
            s, t = i / cols, j / rows
            verts.append((tl + (tr - tl) * s) * (1 - t) + (bl + (br - bl) * s) * t)
            shade.append((t, s, 1.0))   # red: how loose. green: how far along, so that no two move together
    at = lambda i, j: (uv[3][0] + (uv[2][0] - uv[3][0]) * i / cols, uv[3][1] + (uv[0][1] - uv[3][1]) * j / rows)
    for j in range(rows):
        for i in range(cols):
            k = j * (cols + 1) + i
            faces.append((k + cols + 1, k + cols + 2, k + 1, k))
            uvs.append((at(i, j + 1), at(i + 1, j + 1), at(i + 1, j), at(i, j)))
    b["cloth"].add(verts, faces, uvs, shade)


def hang(b, name, line, where, wide, high, turned=0.0):
    """Pegs a piece of washing to a line of points."""
    line = [np.asarray(p, float) for p in line]
    long = [0.0]
    for p, q in zip(line, line[1:]):
        long.append(long[-1] + np.linalg.norm(q - p))
    def at(d):
        d = min(max(d, 0), long[-1])
        i = max(k for k in range(len(line)) if long[k] <= d)
        return line[i] if i == len(line) - 1 else line[i] + (line[i + 1] - line[i]) * (d - long[i]) / (long[i + 1] - long[i])
    a, c = at(where * long[-1] - wide / 2), at(where * long[-1] + wide / 2)
    down = np.array([0, -high, 0])
    cloth_piece(b, name, (a, c, c + down, a + down), 3, 1 if name == "flags" else 4)
    for p in () if name == "flags" else (a + (c - a) * 0.08, a + (c - a) * 0.92):
        b["wood"].box((0.018, 0.07, 0.018), p + (0, 0.0, 0), uv=0.385)


def plant(b, at, size, pot=(0.75, 0.38, 0.24), leaf=(0.30, 0.52, 0.20), leaves=9):
    lathe(b["scuffed"], [(size * 0.32, 0), (size * 0.45, size * 0.72), (size * 0.52, size * 0.72), (size * 0.52, size * 0.88), (size * 0.40, size * 0.86)], 8, at, None, pot)
    for i in range(leaves):
        a, t = i * 2.4, b.rng.uniform(0.35, 0.95)
        d = np.array([math.cos(a), 0, math.sin(a)])
        s = np.array([-d[2], 0, d[0]]) * size * 0.20
        p = np.asarray(at, float) + (0, size * 0.80, 0)
        mid, tip = p + d * size * t * 0.55 + (0, size * (1.35 - t * 0.5), 0), p + d * size * t * 1.25 + (0, size * (1.25 - t), 0)
        c = tone(b.rng, leaf, 0.25)
        b["scuffed"].add([p, mid + s, tip, mid - s], [(0, 1, 2, 3), (3, 2, 1, 0)], [((0, 0), (0.1, 0), (0.1, 0.1), (0, 0.1))] * 2, c)


def catamaran():
    b = Boat("catamaran")
    rng = b.rng
    teal, mustard, coral, sage, sky = (0.26, 0.56, 0.55), (0.86, 0.58, 0.20), (0.80, 0.36, 0.26), (0.48, 0.60, 0.42), (0.42, 0.62, 0.76)
    float_hull(b, -1.90, (teal, CREAM, (0.30, 0.22, 0.20)), {(4, 7): coral, (7, 2): mustard, (8, 7): sky})
    float_hull(b, 1.90, (mustard, (0.62, 0.22, 0.18), (0.30, 0.22, 0.20)), {(3 + 1, 2): teal, (6, 7): sage, (7, 2): CREAM})
    # logs across, tied down with rope
    for z in (-2.25, -0.5, 1.3, 2.95):
        pole(b, [(-2.32, 0.60, z), (0, 0.585, z + 0.01), (2.32, 0.60, z)], 0.068, 7, color=(0.92, 0.86, 0.78))
        for x in (-1.9, 1.9):
            lashing(b, (x, 0.60, z), (1, 0, 0), 0.075)
    for i in range(18):   # the deck
        x = -1.83 + i * 0.2153
        front, back = -2.48 + rng.uniform(-0.05, 0.06), 3.14 + rng.uniform(-0.04, 0.04)
        beam(b, (x, FLOOR - 0.024 + rng.uniform(-0.004, 0.004), back), (x, FLOOR - 0.024 + rng.uniform(-0.004, 0.004), front), 0.203, 0.045, color=(1.05, 1.0, 0.95))
    for side in (-1, 1):   # steps up from the back of each hull
        beam(b, (side * 2.10, 0.50, 3.24), (side * 1.62, 0.50, 3.24), 0.22, 0.04)
        pole(b, [(side * 2.18, 0.34, 4.20), (side * 2.18, 1.35, 4.05), (side * 2.18, 1.40, 3.20), (side * 2.18, 0.72, 3.10)], 0.022, 6, "iron", (1.1, 1.05, 1.0))
    # the net between the bows
    for i in range(9):
        x = -1.44 + i * 0.36
        cord(b, (x, 0.66, -2.45), (x * 1.02, 0.66, -4.15), 0.05, 0.011, 3)
    for j in range(5):
        z = -2.75 - j * 0.34
        cord(b, (-1.56, 0.66, z), (1.56, 0.66, z), 0.05, 0.011, 3)
    pole(b, [(-1.95, 0.72, -4.15), (1.95, 0.72, -4.15)], 0.05, 7, color=(0.92, 0.86, 0.78))
    # the hut: every wall is somebody's old door
    x, z0, z1, top = 1.0, 1.15, 2.80, 2.42
    doors = [(coral, 0.70), (sky, 0.60), (sage, 0.70)]
    def panels(a, c, colours):
        a, c = np.asarray(a, float), np.asarray(c, float)
        total, done = sum(w for _, w in colours), 0.0
        for col, w in colours:
            p, q = a + (c - a) * done / total, a + (c - a) * (done + w) / total
            done += w
            quad(b["scuffed"], p, q, q + (0, top - FLOOR, 0), p + (0, top - FLOOR, 0), ((0, 0), (0.7, 0), (0.7, 1.7), (0, 1.7)), tone(rng, col, 0.05))
            r = unit(c - a)
            out = np.cross(r, (0, 1, 0))
            for e in (p + r * 0.03, q - r * 0.03):
                beam(b, e + out * 0.01, e + out * 0.01 + (0, top - FLOOR, 0), 0.05, 0.035, out, "scuffed", tuple(k * 0.72 for k in col))
            for hy in (0.10, 0.92, 1.62):
                beam(b, p + r * 0.05 + out * 0.008 + (0, hy, 0), q - r * 0.05 + out * 0.008 + (0, hy, 0), 0.05, 0.028, out, "scuffed", tuple(k * 0.80 for k in col))
    panels((x, FLOOR, z0), (-x, FLOOR, z0), [(coral, 0.75), ((0.90, 0.82, 0.62), 1.25)])
    panels((-x, FLOOR, z1), (x, FLOOR, z1), [(sage, 0.8), (mustard, 0.6), (sky, 0.6)])
    panels((x, FLOOR, z1), (x, FLOOR, z0), [(teal, 0.8), (CREAM, 0.85)])
    panels((-x, FLOOR, z0), (-x, FLOOR, z1), [(sky, 0.8), (coral, 0.85)])
    window(b, (-0.40, 1.78, z0 - 0.02), (-1, 0, 0), (0, 1, 0), 0.62, 0.46, 0.045, WHITE, bars=1)
    window(b, (-x - 0.02, 1.80, 2.38), (0, 0, 1), (0, 1, 0), 0.44, 0.42, 0.045, WHITE)
    window(b, (x + 0.02, 1.80, 1.58), (0, 0, -1), (0, 1, 0), 0.44, 0.42, 0.045, WHITE)
    b["lamps"].tube([(0.63, 1.95, z0 - 0.035), (0.63, 1.95, z0 - 0.05)], 0.12, 10, color=(1.0, 0.70, 0.36))
    b["wood"].tube(ring_of((0.63, 1.95, z0 - 0.045), (0, 0, 1), 0.14, 10), 0.024, 5, 1 / 2.6, loop=True)
    ball(b["iron"], (0.33, 1.62, z0 - 0.06), 0.03, (1.1, 0.9, 0.5), 6, 3)
    face(b["signs"], (0.55, FLOOR + 0.012, 0.78), (0, 0, -1), (-1, 0, 0), 0.42, 0.66, spot(SIGNS, "quilt", 1024, 512))
    # a roof of old canvas in stripes, out over the front on two poles
    arc = [(-1.24, 2.38), (-0.86, 2.56), (-0.43, 2.66), (0, 2.69), (0.43, 2.66), (0.86, 2.56), (1.24, 2.38)]
    stops = [2.98, 2.0, 1.05, 0.10]
    for j in range(3):
        for i in range(6):
            (xa, ya), (xb, yb) = arc[i], arc[i + 1]
            d0, d1 = (0.05 if j == 2 else 0.0), 0.0
            c = ((0.88, 0.80, 0.62), (0.72, 0.42, 0.22))[i % 2]
            za, zb, da, db = stops[j], stops[j + 1], (0.0, 0.0, 0.03)[j], (0.0, 0.03, 0.10)[j]
            pts = [np.array([xa, ya - da, za]), np.array([xb, yb - da, za]), np.array([xb, yb - db, zb]), np.array([xa, ya - db, zb])]
            quad(b["fabric"], *pts, ((xa, za), (xb, za), (xb, zb), (xa, zb)), tone(rng, c, 0.06))
            quad(b["fabric"], *(p - np.array([0, 0.012, 0]) for p in reversed(pts)), color=tuple(k * 0.62 for k in c))
    for s in (-1, 1):
        pole(b, [(s * 1.20, FLOOR, 0.14), (s * 1.22, 2.30, 0.12)], 0.032, 6)
        cord(b, (s * 1.24, 2.29, 0.10), (s * 1.78, FLOOR, -0.55), r=0.009)
    # flower pots on the roof, a drum for rain water, and lights
    for px, pz, size in ((-0.55, 2.55, 0.20), (-0.18, 2.62, 0.16), (0.48, 2.45, 0.22)):
        plant(b, (px, 2.64, pz), size, tone(rng, (0.78, 0.40, 0.26)), leaf=(0.34, 0.55, 0.22))
    plant(b, (1.55, FLOOR, 1.05), 0.30, (0.30, 0.46, 0.62), (0.26, 0.48, 0.24), 12)
    ball(b["scuffed"], (1.60, FLOOR + 0.50, 1.10), 0.05, (0.92, 0.22, 0.16), 6, 4)
    ball(b["scuffed"], (1.44, FLOOR + 0.44, 0.98), 0.045, (0.95, 0.40, 0.14), 6, 4)
    lamp(b, (0.0, 2.44, 0.16), 0.06)
    # the mast and the sail, which is mostly patches
    pole(b, [(0, FLOOR, -0.35), (0, 4.0, -0.35), (0, 7.75, -0.35)], [0.085, 0.075, 0.045], 8, color=(0.95, 0.88, 0.8))
    pole(b, [(0, 2.93, -0.30), (0, 2.83, 3.75)], [0.05, 0.04], 7, color=(0.92, 0.86, 0.78))
    lashing(b, (0, 2.93, -0.30), (0, 0, 1), 0.05, 3)
    lamp(b, (0, 7.85, -0.35), 0.055, (1.0, 0.95, 0.8))
    nu, nv = 8, 11
    verts, faces, uvs, shade = [], [], [], []
    uv = spot(CLOTH, "sail", 1024, 1024)
    for j in range(nv + 1):
        v = j / nv
        for i in range(nu + 1):
            u = i / nu
            long = (3.92 * (1 - v) + 0.10 * v) * (1 + 0.16 * math.sin(math.pi * v))
            belly = 0.30 * math.sin(math.pi * u ** 0.8) * math.sin(math.pi * min(v * 0.9 + 0.12, 1.0))
            verts.append(np.array([belly, 2.98 - 0.08 * u * (1 - v) + 4.62 * v, -0.26 + long * u]))
            shade.append((0.25 * math.sin(math.pi * u) + 0.75 * u * u * (0.3 + 0.7 * v), v, 0.0))
    for j in range(nv):
        for i in range(nu):
            k = j * (nu + 1) + i
            faces.append((k, k + nu + 1, k + nu + 2, k + 1))
            at = lambda a, c: (uv[0][0] + (uv[1][0] - uv[0][0]) * a / nu, uv[0][1] + (uv[3][1] - uv[0][1]) * c / nv)
            uvs.append((at(i, j), at(i, j + 1), at(i + 1, j + 1), at(i + 1, j)))
    b["cloth"].add(verts, faces, uvs, shade)
    for v in np.linspace(0.04, 0.94, 9):   # hoops that hold it to the mast
        b["rope"].tube(ring_of((0, 2.98 + 4.62 * v, -0.33), (0, 1, 0), 0.10, 7), 0.010, 3, 6.0, loop=True)
    for s in (-1, 1):
        cord(b, (0, 7.55, -0.35), (s * 2.18, 0.66, 0.35), r=0.009)
    cord(b, (0, 7.5, -0.35), (0, 0.76, -4.15), r=0.010)
    cord(b, (0, 7.45, -0.35), (0, 2.86, 3.7), 0.0, 0.007)
    # the washing
    for s in (-1, 1):
        pole(b, [(s * 1.68, FLOOR - 0.1, -2.36), (s * 1.70, 2.72, -2.42)], 0.030, 6)
    left = cord(b, (0, 2.92, -0.42), (-1.70, 2.66, -2.42), 0.16, 0.007)
    right = cord(b, (0, 2.92, -0.42), (1.70, 2.66, -2.42), 0.16, 0.007)
    across = cord(b, (-1.70, 2.68, -2.42), (1.70, 2.68, -2.42), 0.14, 0.007)
    hang(b, "shirt_red", left, 0.33, 0.62, 0.66)
    hang(b, "johns", left, 0.66, 0.42, 0.86)
    hang(b, "sock_a", left, 0.86, 0.16, 0.34)
    hang(b, "quilt", right, 0.40, 1.00, 0.92)
    hang(b, "sock_b", right, 0.70, 0.16, 0.34)
    hang(b, "shirt_blue", across, 0.27, 0.62, 0.66)
    hang(b, "towel", across, 0.60, 0.80, 0.62)
    hang(b, "dress", across, 0.86, 0.48, 0.90)
    # little flags along the front and the back of the roof
    for z, y in ((0.10, 2.34), (3.02, 2.40)):
        line = cord(b, (-1.24, y, z), (1.24, y, z), 0.10, 0.006, 8)
        for i in range(2):
            hang(b, "flags", line if z > 1 else line[::-1], 0.26 + 0.48 * i, 1.16, 0.24)
    # the shop: a rail of clothes on one side, a table with a sewing machine on the other
    for z in (-0.35, 0.98):
        pole(b, [(-1.62, FLOOR, z), (-1.62, 2.18, z)], 0.026, 6)
    pole(b, [(-1.62, 2.16, -0.42), (-1.62, 2.16, 1.05)], 0.022, 6)
    rail = [(-1.62, 2.13, -0.35), (-1.62, 2.13, 0.98)]
    for i, name in enumerate(("shirt_blue", "dress", "shirt_red", "towel", "shirt_blue")):
        z = -0.18 + 0.25 * i
        w = 0.24
        turn = 0.10
        cloth_piece(b, name, ((-1.62 - w, 2.10, z - turn), (-1.62 + w, 2.10, z + turn), (-1.62 + w, 1.38, z + turn), (-1.62 - w, 1.38, z - turn)), 2, 3)
        cord(b, (-1.62, 2.17, z), (-1.62, 2.09, z), r=0.006, paint="iron")
    sign(b, "tailor", (-1.62, 1.02, -0.62), (-1, 0, 0), (0, 1, -0.12), 0.56, 0.42, 0.02)
    for px, pz in ((1.08, -0.42), (1.08, 0.40), (1.68, -0.42), (1.68, 0.40)):
        beam(b, (px, FLOOR, pz), (px, FLOOR + 0.72, pz), 0.05, 0.05, (0, 0, 1))
    beam(b, (1.38, FLOOR + 0.74, -0.52), (1.38, FLOOR + 0.74, 0.50), 0.74, 0.05, color=(1.0, 0.94, 0.88))
    t = FLOOR + 0.765
    black, gold = (0.13, 0.13, 0.15), (0.85, 0.62, 0.22)
    s = Mesh()   # the sewing machine
    s.box((0.17, 0.05, 0.40), (0, 0.025, 0), color=(0.50, 0.32, 0.20))
    s.box((0.085, 0.24, 0.085), (0, 0.17, 0.13), color=black)
    s.box((0.075, 0.075, 0.33), (0, 0.27, 0.0), color=black)
    s.box((0.060, 0.13, 0.055), (0, 0.20, -0.14), color=black)
    s.box((0.077, 0.012, 0.20), (0, 0.27, 0.0), color=gold)
    s.tube([(0, 0.15, -0.14), (0, 0.055, -0.14)], 0.006, 4, color=(0.9, 0.9, 0.9))
    s.tube(ring_of((0, 0.27, 0.19), (0, 0, 1), 0.062, 9), 0.011, 5, color=black, loop=True)
    s.tube([(0, 0.27, 0.16), (0, 0.27, 0.20)], 0.016, 6, color=gold)
    lathe(s, [(0.018, 0), (0.018, 0.05)], 6, (0, 0.31, 0.06), None, (0.85, 0.25, 0.20))
    b["scuffed"].merge(s, rot("y", 90), (1.34, t, -0.14))
    quad(b["fabric"], (1.20, t + 0.062, -0.42), (1.02, t + 0.062, 0.06), (1.38, t + 0.064, 0.06), (1.42, t + 0.062, -0.40), color=mustard)
    quad(b["fabric"], (1.02, t + 0.060, 0.06), (1.005, t - 0.30, 0.03), (1.005, t - 0.26, -0.30), (1.13, t + 0.060, -0.24), color=tuple(k * 0.85 for k in mustard))
    for i, c in enumerate((coral, sage, (0.36, 0.42, 0.66), (0.90, 0.82, 0.62), mustard)):   # rolls of cloth
        z, y = 0.33 + 0.11 * (i % 3) - (0.05 if i > 2 else 0), t + 0.055 + (0.095 if i > 2 else 0)
        b["fabric"].tube([(1.08, y, z * 0.9 + 0.02), (1.70, y, z * 0.9 + 0.02)], 0.052, 8, color=c)
    for i in range(4):   # a jar of buttons and bobbins
        lathe(b["scuffed"], [(0.022, 0), (0.022, 0.045)], 6, (1.62 - 0.055 * i, t, -0.44 + 0.02 * (i % 2)), None, (coral, teal, mustard, WHITE)[i])
    beam(b, (0.60, FLOOR + 0.42, -0.02), (0.60, FLOOR + 0.42, 0.32), 0.32, 0.04, color=(0.9, 0.7, 0.5))   # a stool
    for px in (-0.11, 0.11):
        for pz in (0.04, 0.26):
            pole(b, [(0.60 + px * 1.3, FLOOR, pz + (pz - 0.15) * 0.3), (0.60 + px, FLOOR + 0.41, pz)], 0.018, 5)
    blob(b["fabric"], (-1.25, FLOOR + 0.14, 0.95), (0.24, 0.17, 0.24), (0.62, 0.34, 0.30), rng, 8, 5, 0.08)   # a sack of offcuts
    blob(b["fabric"], (-1.55, FLOOR + 0.10, 1.40), (0.26, 0.12, 0.22), (0.36, 0.48, 0.60), rng, 8, 5, 0.08)
    sign(b, "thread", (0, FLOOR - 0.10, 3.19), (1, 0, 0), (0, 1, 0), 1.60, 0.30)
    for s in (-1, 1):   # tyres to lie against
        for z in (-1.3, 1.9):
            tyre(b, (s * 2.42, 0.36, z), "x", 0.29)
            cord(b, (s * 2.40, 0.62, z), (s * 2.14, 0.70, z), r=0.013)
    for x, z in ((-0.9, -2.3), (0.9, -2.3)):
        lamp(b, (x, 2.36, -2.42), 0.05)
    return b


# ---------------------------------------------------------------- the barge

PLATE = 0.55


def barge():
    b = Boat("barge")
    rng = b.rng
    w = 2.10
    # a flat box of rusty steel with a sloping bow
    prof = [(5.45, PLATE), (5.45, 0.02), (5.05, -0.50), (-4.30, -0.50), (-5.10, 0.02), (-5.65, PLATE)]
    brown, wet = (1.35, 1.10, 0.95), (0.62, 0.66, 0.56)
    teal = (0.95, 0.95, 0.95)
    zs = [5.45, 3.6, 1.8, 0.0, -1.8, -3.6, -5.10]
    for side in (1, -1):
        def put(m, a, c, d, e, uv, col):
            quad(m, *((a, c, d, e) if side > 0 else (e, d, c, a)), uv if side > 0 else tuple(reversed(uv)), col)
        for z, q in zip(zs, zs[1:]):
            q2 = q if q > -5 else -5.45
            put(b["steel"], (side * w, 0.02, z), (side * w, 0.02, q), (side * w, 0.32, q2 if q < -5 else q), (side * w, 0.32, z),
                ((-z / 2.4, 0), (-q / 2.4, 0), (-q / 2.4, 0.13), (-z / 2.4, 0.13)), tone(rng, brown, 0.12))
            put(b["yellow"], (side * w, 0.32, z), (side * w, 0.32, q2 if q < -5 else q), (side * w, PLATE, -5.65 if q < -5 else q), (side * w, PLATE, z),
                ((-z / 1.6, 0.10), (-q / 1.6, 0.10), (-q / 1.6, 0.34), (-z / 1.6, 0.34)), tone(rng, (0.92, 0.88, 0.85), 0.1))
        put(b["steel"], (side * w, -0.50, 5.05), (side * w, -0.50, -4.30), (side * w, 0.02, -5.10), (side * w, 0.02, 5.45), ((0, 0), (4, 0), (4.2, 0.2), (-0.1, 0.2)), wet)
        pole(b, [(side * (w + 0.01), PLATE - 0.02, 5.45), (side * (w + 0.01), PLATE - 0.02, -5.66)], 0.055, 6, "iron", (0.75, 0.62, 0.55))
        for z in (3.4, 1.9, 0.35, -1.35, -2.9, -4.3):   # tyres all along
            tyre(b, (side * (w + 0.10), 0.24, z), "x", 0.33, rng.uniform(-3, 3))
            cord(b, (side * (w + 0.09), 0.55, z), (side * (w - 0.10), PLATE + 0.03, z), r=0.015)
    for (z0, y0), (z1, y1) in zip(prof, prof[1:]):
        c = brown if y0 > 0.01 and y1 >= 0.02 else wet
        quad(b["steel"], (-w, y1, z1), (w, y1, z1), (w, y0, z0), (-w, y0, z0), ((0, 0), (1.75, 0), (1.75, 0.3), (0, 0.3)), c)
    pole(b, [(-w, PLATE - 0.02, -5.66), (w, PLATE - 0.02, -5.66)], 0.055, 6, "iron", (0.75, 0.62, 0.55))
    pole(b, [(-w, PLATE - 0.02, 5.45), (w, PLATE - 0.02, 5.45)], 0.055, 6, "iron", (0.75, 0.62, 0.55))
    # deck plates, none of them quite level
    for i, z in enumerate(np.arange(-5.62, 5.4, 1.38)):
        for j, x in enumerate((-w, -0.70, 0.70)):
            z1, x1 = min(z + 1.38, 5.45), x + 1.40
            y = [PLATE + rng.uniform(-0.008, 0.008) for _ in range(4)]
            quad(b["iron"], (x, y[0], z1), (x1, y[1], z1), (x1, y[2], z), (x, y[3], z), ((x * 0.42, z1 * 0.42), (x1 * 0.42, z1 * 0.42), (x1 * 0.42, z * 0.42), (x * 0.42, z * 0.42)), tone(rng, (0.80, 0.76, 0.74), 0.16))
    sign(b, "finders", (0, 0.30, 5.47), (1, 0, 0), (0, 1, 0), 2.1, 0.39, 0.02)
    # the cabin: a small old caravan that never saw a road again
    x0, x1, z0, z1, y0, y1 = 0.02, 1.88, 1.55, 4.15, PLATE + 0.22, PLATE + 2.12
    prof, r = [], 0.42
    for cz, cy, a0, rr in ((z1 - 0.30, y0 + 0.30, 270, 0.30), (z1 - r, y1 - r, 0, r), (z0 + 0.62, y1 - 0.62, 90, 0.62), (z0 + 0.30, y0 + 0.30, 180, 0.30)):
        for a in np.linspace(a0, a0 + 90, 4):
            prof.append((cz + rr * math.cos(math.radians(a)), cy + rr * math.sin(math.radians(a))))
    cream, band = (0.94, 0.90, 0.80), (0.92, 0.62, 0.16)
    n = len(prof)
    for i in range(n):
        (za, ya), (zb, yb) = prof[i], prof[(i + 1) % n]
        c = band if max(ya, yb) < y0 + 0.95 and max(ya, yb) > y0 + 0.4 else cream
        quad(b["scuffed"], (x1, ya, za), (x1, yb, zb), (x0, yb, zb), (x0, ya, za), ((0.9, i * 0.2), (0.9, i * 0.2 + 0.2), (0, i * 0.2 + 0.2), (0, i * 0.2)), tone(rng, c, 0.05))
    for x, flip in ((x0, True), (x1, False)):   # its two sides, cut into a low yellow part and a high cream part
        cut = y0 + 0.72
        for low in (True, False):
            pts = [(z, min(max(y, y0), cut) if low else max(y, cut)) for z, y in prof]
            keep = []
            for p in pts:
                if not keep or abs(p[0] - keep[-1][0]) + abs(p[1] - keep[-1][1]) > 1e-4:
                    keep.append(p)
            mid = (np.mean([p[0] for p in keep]), np.mean([p[1] for p in keep]))
            for p, q in zip(keep, keep[1:] + keep[:1]):
                tri = [(x, mid[1], mid[0]), (x, p[1], p[0]), (x, q[1], q[0])]
                if flip:
                    tri = [tri[0], tri[2], tri[1]]
                area = np.cross(np.subtract(tri[1], tri[0]), np.subtract(tri[2], tri[0]))
                want = -1 if flip else 1
                if area[0] * want < 0:
                    tri = [tri[0], tri[2], tri[1]]
                b["scuffed"].add(tri, [(0, 1, 2)], [tuple((t[2], t[1]) for t in tri)], band if low else cream)
    for x, right in ((x0 - 0.005, (0, 0, 1)), (x1 + 0.005, (0, 0, -1))):
        window(b, (x, y0 + 1.28, 2.42 if x < 1 else 2.85), right, (0, 1, 0), 0.74, 0.44, 0.045, (0.70, 0.72, 0.72), bars=1)
    window(b, (0.95, y0 + 1.22, z1 - 0.004), (1, 0, 0), (0, 1, 0), 0.9, 0.42, 0.045, (0.70, 0.72, 0.72), bars=1)
    beam(b, (x0 - 0.02, y0 + 0.06, 3.50), (x0 - 0.02, y0 + 1.72, 3.50), 0.62, 0.035, (1, 0, 0), "scuffed", (0.86, 0.80, 0.66))   # the door
    window(b, (x0 - 0.045, y0 + 1.32, 3.50), (0, 0, 1), (0, 1, 0), 0.30, 0.30, 0.03, (0.70, 0.72, 0.72))
    ball(b["iron"], (x0 - 0.07, y0 + 0.86, 3.28), 0.026, WHITE, 6, 3)
    b["iron"].box((0.42, 0.10, 0.50), (x0 - 0.22, PLATE + 0.05, 3.50), uv=1.4, color=(0.8, 0.75, 0.7))
    for z in (2.05, 3.65):   # it stands on old wheels
        for x in (0.40, 1.50):
            tyre(b, (x, PLATE + 0.11, z), "y", 0.30)
    for i in range(6):   # a striped blind over the window
        za, zb = 1.94 + i * 0.16, 1.94 + (i + 1) * 0.16
        c = ((0.80, 0.24, 0.18), WHITE)[i % 2]
        p = [(x0, y0 + 1.66, zb), (x0, y0 + 1.66, za), (x0 - 0.52, y0 + 1.44, za), (x0 - 0.52, y0 + 1.44, zb)]
        quad(b["fabric"], *(p[k] for k in (1, 0, 3, 2)), color=c)
        quad(b["fabric"], *(np.array(p[k]) - (0, 0.01, 0) for k in (0, 1, 2, 3)), color=tuple(k * 0.6 for k in c))
    for za in (1.94, 2.90):
        cord(b, (x0 - 0.52, y0 + 1.44, za), (x0, y0 + 1.10, za), r=0.010, paint="iron")
    # sun panels on its roof
    tilt = rot("z", 14)
    for i in range(2):
        for j in range(2):
            c = np.array([0.95, y1 + 0.26, 2.85]) + tilt @ np.array([(i - 0.5) * 0.98, 0, (j - 0.5) * 1.12])
            b["scuffed"].box((0.94, 0.035, 1.08), c, tilt, 1.0, (0.62, 0.64, 0.66))
            face(b["signs"], c + tilt @ np.array([0, 0.021, 0]), tilt @ np.array([0, 0, 1.0]), tilt @ np.array([1.0, 0, 0]), 1.00, 0.86, spot(SIGNS, "solar", 1024, 512))
    for x, z in ((0.25, 2.0), (0.25, 3.7), (1.65, 2.0), (1.65, 3.7)):
        beam(b, (x, y1 - 0.15, z), (x, y1 + 0.24 + (x - 0.95) * 0.25, z), 0.035, 0.035, (0, 0, 1), "iron")
    # the engine's frame and fuel, at the back. The engine itself shakes, so it is a mesh of its own
    for x in (-1.45, -0.55):
        b["iron"].box((0.10, 0.14, 1.30), (x, PLATE + 0.07, 4.62), uv=1.4, color=(0.8, 0.55, 0.45))
    b["iron"].tube([(-1.0, PLATE + 0.36, 5.25), (-1.0, 0.0, 5.85), (-1.0, -0.42, 6.05)], 0.05, 7, 1.4, color=(0.8, 0.7, 0.6))
    for a in range(4):
        d = rot("z", a * 90 + 20) @ np.array([0, 0.20, 0])
        b["iron"].tube([np.array([-1.0, -0.42, 6.07]), np.array([-1.0, -0.42, 6.09]) + d], [0.03, 0.055], 4, 1.4, color=(1.0, 0.8, 0.5))
    b["iron"].tube(ring_of((-1.0, -0.42, 6.05), (0, 0, 1), 0.28, 12), 0.018, 4, 1.4, color=(0.8, 0.7, 0.6), loop=True)
    pole(b, [(-0.30, PLATE, 3.92), (-0.30, PLATE + 0.78, 3.92)], 0.02, 5, "iron")
    sign(b, "plate", (-0.30, PLATE + 0.80, 3.90), (-1, 0, 0), (0, 1, -0.10), 0.66, 0.248, 0.02)
    # the crane: a post, an arm and a hook
    base = np.array([-0.05, PLATE, -3.05])
    b["iron"].box((0.42, 0.10, 0.42), base + (0, 0.05, 0), uv=1.4, color=(0.75, 0.6, 0.5))
    for i in range(4):
        d = np.array([(-1, -1), (1, -1), (1, 1), (-1, 1)][i]) * 0.11
        beam(b, base + (d[0], 0, d[1]), base + (d[0] * 0.8, 2.9, d[1] * 0.8), 0.045, 0.045, (0, 0, 1), "yellow", (1, 0.95, 0.9))
        e = np.array([(-1, -1), (1, -1), (1, 1), (-1, 1)][(i + 1) % 4]) * 0.11
        for k in range(4):
            p, q = (d, e) if k % 2 else (e, d)
            beam(b, base + (p[0] * 0.95, 0.15 + 0.66 * k, p[1] * 0.95), base + (q[0] * 0.95, 0.81 + 0.66 * k, q[1] * 0.95), 0.028, 0.02, (0, 1, 0.1), "yellow", (1, 0.95, 0.9))
    top, tip = base + (0, 2.85, 0), base + (-1.25, 4.05, -1.75)
    beam(b, top - (tip - top) * 0.16, tip, 0.13, 0.15, (0, 1, 0), "yellow", (1.0, 0.95, 0.9))
    b["iron"].box((0.36, 0.34, 0.36), top - (tip - top) * 0.20, uv=1.4, color=(0.7, 0.55, 0.45))
    b["iron"].tube([tip + (-0.03, -0.04, 0), tip + (0.03, -0.04, 0)], 0.09, 8, 1.4)
    cord(b, tip + (0, -0.08, -0.07), tip + (0, -1.55, -0.07), r=0.012, paint="iron")
    cord(b, top + (0, 0.3, 0.1), tip, r=0.010, paint="iron")
    h = tip + (0, -1.62, -0.07)
    b["iron"].tube([h + (0, 0.08, 0), h, h + (0.06, -0.06, 0), h + (0.02, -0.13, 0), h + (-0.05, -0.09, 0)], [0.02, 0.022, 0.024, 0.020, 0.008], 6, 1.4)
    salvage(b)
    counter(b)
    # a string of coloured lights, from the crane to the caravan and on to the chimney
    bulbs = [(1.0, 0.30, 0.18), (1.0, 0.80, 0.30), (0.30, 0.85, 0.45), (0.30, 0.60, 1.0), (1.0, 0.45, 0.75)]
    k = 0
    for a, c, sag, count in ((base + (0, 2.95, 0.1), (-1.05, 2.85, 1.35), 0.30, 8), ((-1.05, 2.85, 1.35), (x0 + 0.10, y1 + 0.02, 1.75), 0.10, 2), ((-1.05, 2.85, 1.35), (-1.02, 3.05, 4.36), 0.26, 6)):
        pts = cord(b, a, c, sag, 0.006, 8, "scuffed", INKY)
        for i in range(count):
            t = (i + 0.5) / count
            p = np.asarray(a) + (np.asarray(c) - np.asarray(a)) * t + np.array([0, -sag * 4 * t * (1 - t) - 0.05, 0])
            ball(b["lamps"], p, 0.034, bulbs[k % 5], 5, 3, 1.3)
            k += 1
    pole(b, [(-1.05, PLATE, 1.35), (-1.05, 2.88, 1.35)], 0.028, 6, "iron")
    lamp(b, base + (0, 3.10, 0), 0.06, (1.0, 0.95, 0.8))
    return b


def salvage(b):
    """Two heaps of what other people threw away, with a way through between them."""
    rng = b.rng
    y = PLATE
    for i in range(4):   # a stack of tyres
        tyre(b, (1.42 + rng.uniform(-0.04, 0.04), y + 0.11 + 0.20 * i, -4.62 + rng.uniform(-0.04, 0.04)), "y", 0.36)
    tyre(b, (0.98, y + 0.34, -4.30), "x", 0.35, 28)
    # a washing machine
    m = rot("y", -12)
    at = np.array([1.38, y, -3.62])
    b["scuffed"].box((0.60, 0.84, 0.58), at + (0, 0.42, 0), m, 1.0, (0.92, 0.93, 0.92))
    c = at + m @ np.array([-0.302, 0.44, 0])
    b["scuffed"].tube([c, c - m @ np.array([0.03, 0, 0])], 0.20, 12, color=(0.35, 0.38, 0.40))
    b["scuffed"].tube([c - m @ np.array([0.03, 0, 0]), c - m @ np.array([0.04, 0, 0])], 0.155, 12, color=(0.14, 0.20, 0.24))
    b["scuffed"].box((0.02, 0.09, 0.40), at + m @ np.array([-0.305, 0.75, 0]), m, 1.0, (0.55, 0.62, 0.66))
    plant(b, at + (0.05, 0.84, 0.05), 0.20, (0.55, 0.57, 0.58), (0.30, 0.50, 0.22))   # with a fern in a pot on top
    # sheets, pipes and a girder leaning on it
    for i, (px, pz, turn, c, paint) in enumerate(((1.72, -2.85, 8, (1, 1, 1), "yellow"), (1.60, -2.72, -4, (0.5, 0.75, 0.9), "yellow"), (1.50, -2.95, 14, (1.2, 1.1, 1.0), "steel"))):
        mm = rot("y", turn) @ rot("z", 14)
        b[paint].box((0.03, 1.10, 0.90), np.array([px, y + 0.54, pz]), mm, 0.8, c)
    for i in range(5):
        a = np.array([-1.92 + 0.10 * i, y + 0.05 + 0.03 * (i % 2), -5.2 + 0.06 * i])
        b["iron"].tube([a, a + (0.10, 0.12 + 0.06 * (i % 3), 2.3 - 0.15 * i)], 0.045, 7, 1.4, color=tone(rng, (0.9, 0.7, 0.6), 0.3))
    beam(b, (-1.78, y + 0.30, -5.1), (-1.20, y + 0.16, -2.9), 0.14, 0.03, paint="iron", color=(0.85, 0.5, 0.4))
    beam(b, (-1.78, y + 0.44, -5.1), (-1.20, y + 0.30, -2.9), 0.14, 0.03, paint="iron", color=(0.85, 0.5, 0.4))
    beam(b, (-1.78, y + 0.37, -5.1), (-1.20, y + 0.23, -2.9), 0.03, 0.12, paint="iron", color=(0.85, 0.5, 0.4))
    # an old television, a fan, a bicycle wheel, a road cone, a bath
    at = np.array([-1.35, y + 0.42, -3.95])
    m = rot("y", 24)
    b["scuffed"].box((0.62, 0.46, 0.40), at + (0, 0.23, 0), m, 1.0, (0.46, 0.28, 0.16))
    face(b["scuffed"], at + (0, 0.24, 0) + m @ np.array([-0.07, 0, 0.203]), m @ np.array([1.0, 0, 0]), (0, 1, 0), 0.40, 0.33, color=(0.24, 0.32, 0.32))
    for i in range(3):
        c = at + m @ np.array([0.22, 0.34 - 0.10 * i, 0.20])
        b["scuffed"].tube([c, c + m @ np.array([0, 0, 0.025])], 0.028, 7, color=(0.80, 0.78, 0.70))
    for s in (-1, 1):
        cord(b, at + (0, 0.46, 0), at + (s * 0.22, 0.85, 0.02), r=0.005, paint="iron")
    b["iron"].tube(ring_of((-1.72, y + 0.52, -2.62), (1, 0.25, 0.2), 0.30, 14), 0.014, 4, 1.4, loop=True)
    for i in range(7):
        p = ring_of((-1.72, y + 0.52, -2.62), (1, 0.25, 0.2), 0.30, 14)
        cord(b, p[i], p[i + 7], r=0.003, paint="iron")
    lathe(b["scuffed"], [(0.17, 0), (0.17, 0.03), (0.115, 0.03), (0.082, 0.20), (0.068, 0.27), (0.05, 0.36), (0.028, 0.48)], 9, (-0.95, y, -2.55), rot("z", 5), colors=[FLOAT, FLOAT, FLOAT, FLOAT, WHITE, WHITE, FLOAT])
    bath = [[np.array([sx * wx, yy, zz]) for zz, wx in ((-0.62, 0.0), (-0.58, 0.22), (-0.30, 0.33), (0.30, 0.33), (0.58, 0.22), (0.62, 0.0)) for sx in (1,)] for yy in (0.0,)]
    rings = []
    for f, yy in ((0.62, 0.12), (0.90, 0.32), (1.0, 0.56), (1.06, 0.58), (0.94, 0.55), (0.84, 0.34)):
        rings.append([np.array([0.34 * f * math.cos(a), yy, 0.70 * f * math.sin(a)]) for a in (2 * math.pi * k / 12 for k in range(12))])
    part = Mesh()
    part.loft(rings, [i * 0.2 for i in range(6)], [k * 0.15 for k in range(13)], [c for i in range(6) for c in [(0.86, 0.60, 0.62) if i < 3 else (0.92, 0.90, 0.88)] * 12])
    b["scuffed"].merge(part, rot("y", 74), (1.02, y, -1.92))
    for i in range(9):   # which is full of odds and ends
        c = [(0.7, 0.72, 0.74), (0.80, 0.30, 0.20), (0.30, 0.46, 0.62), (0.88, 0.66, 0.22)][i % 4]
        a = rng.uniform(0, 6)
        p = np.array([1.02 + rng.uniform(-0.42, 0.42), y + 0.44 + rng.uniform(0, 0.10), -1.92 + rng.uniform(-0.14, 0.14)])
        if i % 3 == 0:
            b["iron"].tube([p, p + np.array([math.cos(a) * 0.3, 0.20, math.sin(a) * 0.3])], 0.025, 6, 1.4)
        elif i % 3 == 1:
            b["scuffed"].box((0.16, 0.10, 0.12), p, rot("y", a * 57) @ rot("z", 20), 1.0, c)
        else:
            lathe(b["scuffed"], [(0.05, 0), (0.05, 0.12)], 7, p, rot("x", 60) @ rot("z", a * 20), c)


def counter(b):
    """The shop: a door on two drums, a radio, a duck, and a beach umbrella over it."""
    y = PLATE
    top = y + 0.93
    beam(b, (-1.62, top, -0.42), (0.42, top, -0.42), 0.72, 0.05, color=(1, 1, 1), paint="scuffed")
    b["scuffed"].box((2.04, 0.02, 0.74), (-0.60, top + 0.03, -0.42), uv=0.6, color=(0.32, 0.50, 0.46))
    for px in (-1.35, -0.62, 0.12):
        b["scuffed"].box((0.50, 0.012, 0.44), (px, top + 0.043, -0.42), uv=0.6, color=(0.26, 0.42, 0.39))
    # the radio
    at = np.array([-1.30, top + 0.045, -0.46])
    b["scuffed"].box((0.46, 0.24, 0.13), at + (0, 0.12, 0), None, 1.0, (0.20, 0.21, 0.23))
    face(b["signs"], at + (0, 0.12, -0.067), (-1, 0, 0), (0, 1, 0), 0.45, 0.225, spot(SIGNS, "radio", 1024, 512))
    b["scuffed"].tube([at + (-0.18, 0.24, 0), at + (-0.16, 0.31, 0), at + (0.16, 0.31, 0), at + (0.18, 0.24, 0)], 0.012, 5, color=(0.6, 0.6, 0.6))
    cord(b, at + (0.20, 0.24, 0.04), at + (0.34, 0.68, 0.10), r=0.005, paint="iron")
    # a duck that is not for sale
    d = np.array([-0.86, top + 0.045, -0.58])
    yellow = (0.98, 0.76, 0.14)
    blob(b["scuffed"], d + (0, 0.055, 0), (0.065, 0.055, 0.085), yellow, random.Random(3), 8, 5, 0.02)
    ball(b["scuffed"], d + (0, 0.140, -0.035), 0.045, yellow, 7, 5)
    b["scuffed"].box((0.035, 0.012, 0.035), d + (0, 0.135, -0.088), None, 1.0, (0.92, 0.36, 0.10))
    for s in (-1, 1):
        ball(b["scuffed"], d + (s * 0.025, 0.155, -0.070), 0.007, INKY, 5, 3)
    # a cash tin, a mug and some parts laid out for sale
    b["scuffed"].box((0.24, 0.10, 0.17), (0.18, top + 0.095, -0.48), rot("y", 10), 1.0, (0.24, 0.36, 0.30))
    lathe(b["scuffed"], [(0.036, 0), (0.040, 0.09), (0.034, 0.088)], 8, (-0.55, top + 0.045, -0.26), None, (0.82, 0.30, 0.22))
    b["iron"].tube(ring_of((-0.30, top + 0.062, -0.52), (0, 1, 0), 0.075, 10), 0.020, 5, 1.4, loop=True)
    for i in range(3):
        b["iron"].tube([(-0.12 + 0.05 * i, top + 0.055, -0.62), (-0.10 + 0.05 * i, top + 0.055, -0.42)], 0.010, 5, 1.4)
    sign(b, "junk", (-0.62, y + 0.52, -0.80), (-1, 0, 0), (0, 1, -0.04), 0.74, 0.54, 0.02)
    # the umbrella
    foot, tip = np.array([-0.30, y, 0.06]), np.array([-0.42, y + 2.35, -0.12])
    pole(b, [foot, tip], 0.022, 6, "iron", (1.2, 1.2, 1.2))
    lathe(b["scuffed"], [(0.20, 0), (0.20, 0.10), (0.05, 0.12)], 9, foot, None, (0.55, 0.55, 0.52))
    axis = unit(tip - foot)
    a, c = unit(np.cross(axis, (0, 0, 1))), None
    c = np.cross(axis, a)
    n = 8
    rim = [tip - axis * 0.34 + (a * math.cos(t) + c * math.sin(t)) * 1.18 for t in (2 * math.pi * k / n for k in range(n))]
    mid = [tip - axis * 0.10 + (a * math.cos(t) + c * math.sin(t)) * 0.62 for t in (2 * math.pi * k / n for k in range(n))]
    hub = tip + axis * 0.03
    for k in range(n):
        q = (k + 1) % n
        col = ((0.86, 0.32, 0.22), (0.95, 0.90, 0.78))[k % 2]
        for shape in ([hub, mid[k], mid[q]], [mid[k], rim[k], rim[q], mid[q]]):
            nrm = np.cross(np.subtract(shape[1], shape[0]), np.subtract(shape[2], shape[0]))
            if np.dot(nrm, axis) < 0:
                shape = shape[::-1]
            uv = tuple((float(p[0]), float(p[2])) for p in shape)
            b["fabric"].add(shape, [tuple(range(len(shape)))], [uv], col)
            b["fabric"].add([p - axis * 0.01 for p in shape[::-1]], [tuple(range(len(shape)))], [uv[::-1]], tuple(x * 0.62 for x in col))


def barge_engine():
    """A big old diesel, out in the open. It stands on its own feet at height 0."""
    b = Boat("barge_engine")
    green, dark = (0.30, 0.46, 0.36), (0.20, 0.22, 0.23)
    s, i = b["scuffed"], b["iron"]
    s.box((0.52, 0.50, 1.05), (0, 0.39, 0.0), color=green)
    s.box((0.40, 0.10, 0.98), (0, 0.69, 0.0), color=(0.24, 0.38, 0.30))
    for k in range(4):   # the tops of its cylinders, and what goes in and out of them
        z = -0.36 + 0.24 * k
        s.box((0.30, 0.14, 0.17), (0, 0.80, z), color=(0.62, 0.30, 0.20))
        i.tube([(0.16, 0.78, z), (0.30, 0.80, z), (0.34, 0.90, z)], 0.028, 5, 1.4, color=(0.9, 0.7, 0.6))
        i.tube([(-0.16, 0.80, z), (-0.27, 0.74, z), (-0.30, 0.52, z)], 0.014, 4, 1.4, color=(1.2, 1.1, 0.9))
    i.tube([(0.34, 0.92, -0.42), (0.34, 0.92, 0.42)], 0.060, 7, 1.4, color=(0.8, 0.55, 0.45))
    i.tube([(0.34, 0.92, 0.10), (0.34, 1.45, 0.10), (0.34, 2.18, 0.10)], [0.055, 0.052, 0.052], 8, 1.4, color=(0.75, 0.55, 0.45))
    i.tube([(0.34, 1.38, 0.10), (0.34, 1.80, 0.10)], 0.095, 9, 1.4, color=(0.85, 0.62, 0.5))
    lathe(i, [(0.065, 0), (0.065, 0.012)], 8, (0.36, 2.22, 0.13), rot("x", 35), (0.7, 0.55, 0.5), 1.4)
    i.tube([(0, 0.42, -0.54), (0, 0.42, -0.60)], 0.21, 14, 1.4, color=(1.1, 1.0, 0.9))   # the belt wheel and its belt
    i.tube([(0, 0.76, -0.55), (0, 0.76, -0.60)], 0.10, 10, 1.4, color=(1.1, 1.0, 0.9))
    s.tube([(-0.205, 0.42, -0.575), (-0.10, 0.76, -0.575), (0.0, 0.865, -0.575), (0.10, 0.76, -0.575), (0.205, 0.42, -0.575), (0.15, 0.27, -0.575), (0, 0.205, -0.575), (-0.15, 0.27, -0.575)], 0.016, 4, color=INKY, loop=True)
    for a in range(5):
        d = rot("z", a * 72) @ np.array([0, 0.19, 0])
        i.tube([(0, 0.76, -0.64), np.array([0, 0.76, -0.66]) + d], [0.02, 0.045], 4, 1.4, color=(1.3, 1.2, 1.1))
    s.box((0.24, 0.34, 0.20), (-0.38, 0.56, 0.36), color=dark)
    lathe(s, [(0.10, 0), (0.115, 0.02), (0.115, 0.17), (0.06, 0.20)], 9, (0, 0.88, 0.40), None, (0.80, 0.24, 0.18))
    for x in (-0.24, 0.24):
        for z in (-0.40, 0.40):
            s.box((0.10, 0.16, 0.12), (x, 0.08, z), color=dark)
    return b


BOATS = {"trawler": [trawler], "catamaran": [catamaran], "barge": [barge, barge_engine]}

if __name__ == "__main__":
    folder, *names = sys.argv[1:]
    for name in names or BOATS:
        for make in BOATS[name]:
            make().save(folder)
