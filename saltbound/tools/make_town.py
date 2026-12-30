"""Builds Container Town: a grounded container ship turned market and home.

Usage:  python make_town.py <game folder> [quick]
Writes workshop/models/town.bin (every mesh, with the light on it) and town.json (solid shapes, spots, ladders and ways). workshop/build/town.gd
turns them into scenes. quick leaves the light out.

The town's own frame: x towards the bow, y up from still water, z towards the side the market is on. town_things.py has the pieces and
town_kit.py the meshes. This file says what stands where.
"""
import math
import os
import random
import sys
import numpy as np
import town_grows
import town_reef
import town_things as Q
from town_kit import Town, rot, unit
from town_things import DARK, LONG, STEEL, TARPS, UP, V, WARM, WIDE, bar, beam, plate, rod, rope, sign, tone, window

rng = random.Random(5)
M = 0.9  # the floor of the market
H = 2.6  # a container
L = [M + H * k for k in range(12)]  # every floor in the town is a whole number of containers above the market
D = L[3]  # the ship's deck, 8.7 m
SIDE = 16.0  # the ship's side

WHITE = (0.86, 0.84, 0.76)
RUST = (0.50, 0.20, 0.13)
HULL = (0.16, 0.27, 0.33)
DECK = (0.50, 0.33, 0.27)
YELLOW = (0.90, 0.64, 0.16)
RED, TEAL, MUSTARD, BLUE, GREY, GREEN, ORANGE, CREAM = CONTAINERS = [(0.74, 0.24, 0.17), (0.13, 0.50, 0.52), (0.90, 0.63, 0.17), (0.22, 0.42, 0.66), (0.58, 0.61, 0.60), (0.34, 0.54, 0.30), (0.84, 0.44, 0.18), (0.84, 0.79, 0.66)]


# ---------------------------------------------------------------- floors, walls, rails and stairs, with what you bump into

def floor(t, area, x0, x1, z0, z1, y, thick=0.3, look="planks", color=(1, 1, 1), along="x", solid=True, age=0.34, edge=True):
    if look == "planks":
        Q.planks(t, area, x0, x1, z0, z1, y, along, color=color, edge=edge)
    elif look == "steel":
        plate(t, area, (x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0), color, age, cell=2.6, uv_at=(x0, z0))
        if edge:
            bar(t, area, (x1 - x0, thick, z1 - z0), ((x0 + x1) / 2, y - thick / 2 - 0.004, (z0 + z1) / 2), tuple(q * 0.8 for q in color), age=age, skip="+y")
    if solid:
        t.solid(area, (x1 - x0, thick, z1 - z0), ((x0 + x1) / 2, y - thick / 2, (z0 + z1) / 2))


def solid_wall(t, area, a, b, y0, y1, thick=0.08, holes=()):
    """What you bump into of an upright wall from a to b, each (x, z). holes: [from, to, low, high] along it and up from its foot."""
    a, b = np.array(a, float), np.array(b, float)
    long = np.linalg.norm(b - a)
    way = (b - a) / long
    m = rot("y", math.degrees(math.atan2(-way[1], way[0])))
    cuts = sorted({0.0, long, *[h[0] for h in holes], *[h[1] for h in holes]})
    for s0, s1 in zip(cuts[:-1], cuts[1:]):
        if s1 - s0 < 1e-4:
            continue
        mid = (s0 + s1) / 2
        rows = [(0.0, y1 - y0)]
        for h in holes:
            if h[0] < mid < h[1]:
                rows = [r for lo, hi in rows for r in ((lo, min(hi, h[2])), (max(lo, h[3]), hi)) if r[1] - r[0] > 1e-3]
        for lo, hi in rows:
            p = a + way * mid
            t.solid(area, (s1 - s0, hi - lo, thick), (p[0], y0 + (lo + hi) / 2, p[1]), m)


def rail(t, area, points, high=1.05, color=STEEL, solid=True, gap=1.6, kind="pipe", feet=True):
    """A rail along points (x, y, z), where y is the floor it stands on. kind: pipe, wood, rope or sheet."""
    for a, b in zip(points[:-1], points[1:]):
        a, b = V(a), V(b)
        d = b - a
        long = np.linalg.norm(d)
        flat = math.hypot(d[0], d[2])
        m = rot("y", math.degrees(math.atan2(-d[2], d[0]))) @ rot("z", math.degrees(math.atan2(d[1], flat)))
        n = max(1, round(flat / gap))
        if kind == "wood":
            for up in (high, high * 0.52):
                beam(t, area, a + UP * up, b + UP * up, 0.05, 0.09, (0.80, 0.72, 0.62))
            for i in range(n + 1):
                p = a + d * i / n
                beam(t, area, p, p + UP * (high + 0.04), 0.08, 0.08, (0.74, 0.66, 0.58))
        elif kind == "rope":
            for i in range(n + 1):
                p = a + d * i / n
                beam(t, area, p, p + UP * (high + 0.04), 0.08, 0.08, (0.74, 0.66, 0.58))
                if i < n:
                    for up in (high - 0.04, high * 0.5):
                        rope(t, area, p + UP * up, a + d * (i + 1) / n + UP * up, 0.07, 0.014, n=5)
        else:
            c = tone(color, 0.06)
            for up in (high, high * 0.55):
                rod(t, Q.small(area), [a + UP * up, b + UP * up], 0.024, 4, c)
            for i in range(n + 1):
                p = a + d * i / n
                rod(t, Q.small(area), [p, p + UP * high], 0.02, 3, c)
            if kind == "sheet":
                at = (a + b) / 2 + UP * high * 0.5
                bar(t, area, (long - 0.1, high * 0.62, 0.02), at, tone(rng.choice(CONTAINERS), 0.1), m, 0.3, ridged=True)
        if solid:
            t.solid(area, (long, high, 0.07), (a + b) / 2 + (0, high / 2, 0), m, shade=kind == "sheet")


def stairs(t, area, foot, top, wide, color=STEEL, rails=(True, True), look="steel", solid=True):
    """Steps from foot to top, the middle of their lowest and highest edge. What you walk on is a plain ramp."""
    foot, top = V(foot), V(top)
    d = top - foot
    run, rise = math.hypot(d[0], d[2]), d[1]
    yaw = rot("y", math.degrees(math.atan2(-d[2], d[0])))
    lean = yaw @ rot("z", math.degrees(math.atan2(rise, run)))
    long = math.hypot(run, rise)
    if solid:
        t.solid(area, (long, 0.2, wide), (foot + top) / 2 - lean @ np.array([0, 0.1, 0]), lean)
    n = max(1, round(rise / 0.2))
    for i in range(n):
        at = foot + d * (i + 0.5) / n + (0, 0.02, 0)
        if look == "steel":
            bar(t, area, (run / n + 0.05, 0.04, wide - 0.06), at, tuple(q * 0.95 for q in color), yaw, 0.3)
        else:
            beam(t, area, at - yaw @ V(0, 0, wide / 2 - 0.03), at + yaw @ V(0, 0, wide / 2 - 0.03), run / n + 0.05, 0.05, (0.92, 0.86, 0.78))
    side = yaw @ np.array([0, 0, 1.0])
    for s, r in ((-1, rails[0]), (1, rails[1])):
        o = side * s * wide / 2
        if look == "steel":
            bar(t, area, (long, 0.24, 0.04), (foot + top) / 2 + o - (0, 0.06, 0), color, lean, 0.3)
        else:
            beam(t, area, foot + o - UP * 0.08, top + o - UP * 0.08, 0.06, 0.22, (0.78, 0.70, 0.62))
        if r:
            rail(t, area, [foot + o, top + o], color=color, gap=1.2, kind="pipe" if look == "steel" else "wood", solid=solid)


def container(t, area, x, y, z, color, solid=True, turn=0.0, **more):
    """A closed one. x and z are its middle and y its floor."""
    m = rot("y", turn) if turn else None
    Q.container(t, area, x, y, z, color, m=m, solid=False, **more)
    if solid:
        t.solid(area, (LONG, H, WIDE), (x, y + H / 2, z), m)


def home(t, area, x0, x1, z0, z1, y, color, holes=(), roof=True, inside=(0.86, 0.80, 0.68), age=0.15, back=()):
    """A container you can walk into. holes are in its front, which is at z1. Each is [from x, to x, low, high]."""
    floor(t, area, x0, x1, z0, z1, y + 0.03, 0.06, "planks", (0.95, 0.88, 0.8), edge=False)
    fr = [(h[0] - x0, h[1] - x0, h[2], h[3]) for h in holes]
    solid_wall(t, area, (x0, z1 - 0.04), (x1, z1 - 0.04), y, y + H, holes=fr)
    Q.panel(t, area, (x0, z1 - 0.04), (x1, z1 - 0.04), y, y + H, fr, color, age, inside=inside)
    bk = [(x1 - h[1], x1 - h[0], h[2], h[3]) for h in back]
    solid_wall(t, area, (x1, z0 + 0.04), (x0, z0 + 0.04), y, y + H, holes=bk)
    Q.panel(t, area, (x1, z0 + 0.04), (x0, z0 + 0.04), y, y + H, bk, color, age, inside=inside)
    for a, b in (((x0 + 0.04, z0 + 0.08), (x0 + 0.04, z1 - 0.08)), ((x1 - 0.04, z1 - 0.08), (x1 - 0.04, z0 + 0.08))):
        solid_wall(t, area, a, b, y, y + H)
        Q.panel(t, area, a, b, y, y + H, [], color, age, inside=inside)
    d = tuple(q * 0.84 for q in color)
    for x in (x0 + 0.08, x1 - 0.08):
        for z in (z0 + 0.08, z1 - 0.08):
            bar(t, area, (0.17, H, 0.17), (x, y + H / 2, z), d, age=age)
    for z in (z0 + 0.05, z1 - 0.05):
        for yy, h in ((y + H - 0.06, 0.12), (y + 0.02, 0.12)):
            bar(t, area, (x1 - x0, h, 0.11), ((x0 + x1) / 2, yy, z), d, age=age)
    if roof:
        t.solid(area, (x1 - x0, 0.08, z1 - z0), ((x0 + x1) / 2, y + H - 0.04, (z0 + z1) / 2))
        plate(t, area, (x0, y + H, z1), (x1, y + H, z1), (x1, y + H, z0), (x0, y + H, z0), tuple(q * 0.9 for q in color), 0.34, cell=3.1)
        plate(t, area, (x0, y + H - 0.08, z0), (x1, y + H - 0.08, z0), (x1, y + H - 0.08, z1), (x0, y + H - 0.08, z1), tuple(q * 0.95 for q in inside), 0.12, cell=2.0)


def ladder(t, area, name, at, high, turn):
    """at: the foot of it. turn: which way you face as you climb, as with spots."""
    if name:
        t.extra.setdefault("ladders", {})[name] = {"at": [round(float(q), 3) for q in at], "high": round(high, 3), "turn": float(turn)}
    m = rot("y", turn)
    for s in (-0.24, 0.24):
        beam(t, area, V(at) + m @ V(s, 0, -0.10), V(at) + m @ V(s, high + 0.9, -0.10), 0.07, 0.05, (0.85, 0.75, 0.6), up=(0, 0, 1))
    for i in range(int(high / 0.28) + 1):
        rod(t, area, [V(at) + m @ V(-0.24, 0.2 + i * 0.28, -0.10), V(at) + m @ V(0.24, 0.2 + i * 0.28, -0.10)], 0.018, 4, (0.72, 0.60, 0.44))


def rungs(t, area, x, z, y0, y1, out=(0, 0, 1)):
    """Iron rungs up a wall. For looking at."""
    out = V(out)
    side = np.cross(out, UP)
    for i in range(int((y1 - y0) / 0.32)):
        p = V(x, y0 + i * 0.32, z)
        rod(t, area, [p - side * 0.2, p - side * 0.2 + out * 0.14, p + side * 0.2 + out * 0.14, p + side * 0.2], 0.013, 3, (0.40, 0.26, 0.20))


# ---------------------------------------------------------------- the ship

NX = 47


def rings():
    """The shape of the hull: for each frame along the ship the points down its side, x, y, z."""
    out = []
    for i in range(NX):
        u = i / (NX - 1)
        x = (u - 0.5) * 230.0
        w = SIDE * (1 - max(0, (u - 0.78) / 0.22) ** 2.2 * 0.97) * (1 - max(0, (0.10 - u) / 0.10) * 0.18)
        rise = 5.0 * max(0, (u - 0.8) / 0.2) ** 2
        flare = 1 - 0.42 * max(0, (u - 0.72) / 0.28)
        ahead = 7 * max(0, (u - 0.8) / 0.2)
        out.append([(x + ahead, D + rise, w), (x + ahead * 0.7, 4.0, w * (0.96 * flare + 0.04)), (x, 0.8, w * flare), (x, -9.0, w * flare * 0.86)])
    return np.array(out)


HOLE = (24.6, 32.8, -3.2, 6.2)  # where the rocks came in: from x, to x, from y, to y. It goes right through the ship


def hull(t):
    R = rings()
    ys = [None, 6.4, 4.2, 2.3, 1.9, 0.75, -0.5, -3.0, -9.0]
    skin = [HULL, HULL, HULL, (0.80, 0.76, 0.64), RUST, RUST, (0.20, 0.25, 0.15), (0.14, 0.17, 0.14)]
    old = [0.10, 0.10, 0.14, 0.30, 0.30, 0.40, 0.30, 0.20]

    def at(i, y):
        r = R[i]
        if y is None or y >= r[0][1]:
            return r[0]
        for a, b in zip(r[:-1], r[1:]):
            if y >= b[1] - 1e-6:
                q = (a[1] - y) / (a[1] - b[1])
                return a + (b - a) * q
        return r[-1]
    for s in (1, -1):
        for i in range(NX - 1):
            mid = (R[i][2][0] + R[i + 1][2][0]) / 2
            for j in range(len(ys) - 1):
                if HOLE[0] < mid < HOLE[1] and ys[j + 1] > HOLE[2] - 0.1 and (ys[j] or D) < HOLE[3] + 0.3:
                    continue
                if s > 0 and -13.6 < mid < -10.0 and j < 6 and ys[j + 1] < 4.1:
                    continue  # the way into the hold is cut here
                a, b, c, d = at(i, ys[j + 1]), at(i + 1, ys[j + 1]), at(i + 1, ys[j]), at(i, ys[j])
                f = np.array([1, 1, s])
                p = [a * f, b * f, c * f, d * f]
                if s < 0:
                    p = [p[1], p[0], p[3], p[2]]
                k = tone(skin[j], 0.10 if j < 3 else 0.05)
                plate(t, "hull", *p, k, old[j] + rng.uniform(-0.08, 0.10), cell=2.5 if s > 0 and -100 < mid < 16 and j < 4 else 5.2, uv_at=(rng.random() * 9, rng.random() * 9))
    r = R[0]  # the stern
    for y0, y1, c, age in ((-9, -0.5, skin[6], 0.3), (-0.5, 1.9, RUST, 0.5), (1.9, 2.3, skin[3], 0.44), (2.3, 5.4, HULL, 0.36), (5.4, D, HULL, 0.32)):
        for k in range(4):
            z0, z1 = -r[0][2] + 2 * r[0][2] * k / 4, -r[0][2] + 2 * r[0][2] * (k + 1) / 4
            plate(t, "hull", (r[0][0], y0, z0), (r[0][0], y0, z1), (r[0][0], y1, z1), (r[0][0], y1, z0), tone(c, 0.08), age, cell=3.4, uv_at=(rng.random() * 9, 0))
    # what stops you: plates, with a gap where the door of the hold is, and one where the rocks came in
    gap = (HOLE[0] - 0.2, HOLE[1] + 0.2)
    for x0, x1, y0, y1 in ((-115, -13.5, -9, D), (-10.5, gap[0], -9, D), (gap[1], 66, -9, D), (gap[0], gap[1], 5.6, D), (gap[0], gap[1], -9, -3.0), (-13.5, -10.5, -9, M - 0.02), (-13.5, -10.5, 3.9, D)):
        t.solid("hull", (x1 - x0, y1 - y0, 0.5), ((x0 + x1) / 2, (y0 + y1) / 2, SIDE - 0.25))
    for x0, x1, y0, y1 in ((-114.5, gap[0], -9, D), (gap[1], 66.5, -9, D), (gap[0], gap[1], 5.6, D), (gap[0], gap[1], -9, -3.0)):
        t.solid("hull", (x1 - x0, y1 - y0, 0.5), ((x0 + x1) / 2, (y0 + y1) / 2, -SIDE + 0.25))
    t.solid("hull", (0.5, D + 9, 27), (-114.8, (D - 9) / 2, 0))
    for i in range(NX - 1):  # the bow, one plate after another
        a, b = R[i], R[i + 1]
        if a[0][0] < 63:
            continue
        for s in (1, -1):
            p, q = np.array([a[2][0], a[2][2] * s]), np.array([b[2][0], b[2][2] * s])
            d = q - p
            t.solid("hull", (np.linalg.norm(d) + 0.1, D + 9, 0.5), ((p[0] + q[0]) / 2, (D - 9) / 2, (p[1] + q[1]) / 2), rot("y", math.degrees(math.atan2(-d[1], d[0]))))
    # the deck
    t.solid("hull", (182, 0.5, 2 * SIDE - 0.07), (-21, D - 0.25, 0.015))
    for i in range(26):
        for k in range(4):
            x0, x1 = -112 + 7 * i, -105 + 7 * i
            z0, z1 = -SIDE + 0.05 + 7.99 * k, -SIDE + 0.05 + 7.99 * (k + 1)
            plate(t, "hull", (x0, D, z1), (x1, D, z1), (x1, D, z0), (x0, D, z0), tone(DECK, 0.09), rng.uniform(0.26, 0.42), cell=2.7, uv_at=(x0 * 1.1, z0))
    for i in range(NX - 1):
        a, b = R[i], R[i + 1]
        if b[0][0] > 70:
            plate(t, "hull", (a[0][0], a[0][1] - 0.1, a[0][2]), (b[0][0], b[0][1] - 0.1, b[0][2]), (b[0][0], b[0][1] - 0.1, -b[0][2]), (a[0][0], a[0][1] - 0.1, -a[0][2]), DECK, 0.36)
    # the way in through the side
    for x in (-13.55, -10.45):
        bar(t, "hull", (0.16, 3.1, 0.7), (x, M + 1.5, SIDE - 0.2), RUST)
    bar(t, "hull", (3.3, 0.18, 0.7), (-12, M + 3.05, SIDE - 0.2), RUST)
    for x0, x1, y0, y1 in ((-13.62, -9.98, M + 3.0, 4.3), (-10.42, -9.98, 0.0, M + 3.0)):
        plate(t, "hull", (x0, y0, SIDE - 0.02), (x1, y0, SIDE - 0.02), (x1, y1, SIDE - 0.02), (x0, y1, SIDE - 0.02), HULL, 0.42)
    # where it is stove in: a dark way through to the other side, ribs across it, and bent plates round the hole
    x0, x1, y0, y1 = HOLE
    dark = (0.30, 0.17, 0.13)
    for a, b in (((x0 - 1.2, SIDE), (x0 - 1.2, -SIDE)), ((x1 + 1.2, -SIDE), (x1 + 1.2, SIDE))):
        plate(t, "hull", (a[0], y0 - 6, a[1]), (b[0], y0 - 6, b[1]), (b[0], y1 + 1.2, b[1]), (a[0], y1 + 1.2, a[1]), dark, 0.62, cell=3.5)
    t.solid("hull", (0.3, 17, 31.5), (x0 - 1.35, 0.0, 0)); t.solid("hull", (0.3, 17, 31.5), (x1 + 1.35, 0.0, 0))
    plate(t, "hull", (x0 - 1.2, y1 + 1.2, -SIDE), (x1 + 1.2, y1 + 1.2, -SIDE), (x1 + 1.2, y1 + 1.2, SIDE), (x0 - 1.2, y1 + 1.2, SIDE), dark, 0.62, cell=3.5)
    for z in (-10.5, -5.0, 0.5, 6.0, 11.5):
        for x in (x0 - 1.0, x1 + 1.0):
            bar(t, "hull", (0.5, 13.5, 0.3), (x, 0.6, z), (0.42, 0.22, 0.15), age=0.5)
        bar(t, "hull", (x1 - x0 + 2.4, 0.5, 0.3), ((x0 + x1) / 2, y1 + 0.9, z), (0.42, 0.22, 0.15), age=0.5)
    for s in (1, -1):
        n = 26
        for i in range(n):
            a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            cx, cy, hx, hy = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2, (y1 - y0) / 2
            sq = lambda a: V(cx + hx * 1.12 * np.clip(1.25 * math.cos(a), -1, 1), cy + hy * 1.10 * np.clip(1.25 * math.sin(a), -1, 1), 0)
            p, q = sq(a0), sq(a1)
            inn = (p + q) / 2 + (V(cx, cy, 0) - (p + q) / 2) * rng.uniform(0.18, 0.46)
            z = s * (SIDE - 0.05)
            p[2], q[2], inn[2] = z, z, z + s * rng.uniform(-1.3, 0.5)
            c = tone(HULL if (p[1] + q[1]) / 2 > 2 else RUST, 0.15)
            for f, k in (((p, q, inn), c), ((q, p, inn), dark)):
                t.part("hull", "steel").look(age=0.55).quad(f[0], f[1], f[2], f[2], uv=((0, 0), (1.5, 0), (0.7, 1.2), (0.7, 1.2)), color=k)
        t.part("hull", "steel").look(age=0.22)
    z = SIDE + 0.02
    # names. The old one is nearly gone, the new one is anything but
    sign(t, "hull", "ship_new", (-101.2, 5.5, z + 0.02), (1, 0, 0), h=4.3, back=0, glow=0.0)
    sign(t, "hull", "ship_old", (R[0][0][0] - 0.03, 6.3, 0), (0, 0, 1), w=19.0, back=0)
    sign(t, "hull", "port", (R[0][0][0] - 0.03, 4.0, 0), (0, 0, 1), w=10.5, back=0)
    sign(t, "hull", "ship_old", (46.0, 5.9, z), (1, 0, 0), w=17.0, back=0)
    # patches, welded on over the years
    for x, y, w, h, c in ((-86.0, 5.9, 4.2, 2.6, RUST), (-61.0, 6.9, 3.4, 2.2, TEAL), (-50.2, 6.6, 5.4, 2.8, GREY), (-16.0, 6.6, 3.8, 3.0, MUSTARD), (-3.4, 5.6, 4.6, 2.4, RUST), (10.2, 4.0, 3.6, 3.4, BLUE), (18.6, 6.6, 4.4, 2.4, CREAM),
                          (38.4, 3.4, 3.0, 4.2, RUST), (58.0, 4.4, 5.2, 2.4, GREY)):
        bar(t, "hull", (w, h, 0.05), (x, y, SIDE + 0.03), tone(c, 0.1), rot("z", rng.uniform(-4, 4)), rng.uniform(0.34, 0.5), "-z")
    # scuppers, with twenty years of rust under each
    for x in np.arange(-108, 62, 8.3):
        x += rng.uniform(-1.5, 1.5)
        if HOLE[0] - 2 < x < HOLE[1] + 2 or -15 < x < -8:
            continue
        for s in (1, -1):
            bar(t, "hull", (0.7, 0.26, 0.10), (x, D - 0.55, s * (SIDE + 0.03)), (0.24, 0.16, 0.13), age=0.5)
            w = rng.uniform(1.6, 3.4)
            sign(t, "hull", "drip", (x, D - 0.68 - w * 0.55, s * (SIDE + 0.035)), (s, 0, 0), w=w, h=w * 1.1, back=0, color=(0.9, 0.9, 0.9))
    # weed along the water
    for s in (1, -1):
        for x in np.arange(-114, 58, 7.0):
            if HOLE[0] - 6 < x < HOLE[1] - 0.5:
                continue
            sign(t, "hull", "weed", (x + 3.5, 0.62, s * (SIDE + 0.03)), (s, 0, 0), w=7.05, h=1.0 + rng.uniform(-0.15, 0.25), back=0)
    for k in range(4):
        sign(t, "hull", "weed", (R[0][0][0] - 0.03, 0.62, -10 + 6.5 * k), (0, 0, 1), w=6.6, h=1.1, back=0)
    # ladders of iron, a net to climb, ropes and big fenders
    rungs(t, "hull", -112.6, SIDE, 1.2, D); rungs(t, "hull", 16.0, SIDE, 1.2, D); rungs(t, "hull", 40.6, SIDE, 1.2, D)
    Q.netting(t, "hull", ((-22.6, D + 0.1, SIDE + 0.12), (-17.4, D + 0.1, SIDE + 0.12), (-17.8, 3.7, SIDE + 0.45), (-22.2, 3.9, SIDE + 0.45)), 11, 9, 0.014, (0.70, 0.56, 0.36), 0.1)
    for x in (-110.0, -105.5, 18.6, 21.4, 36.0, 43.0, 47.5):
        rope(t, "hull", (x, D, SIDE + 0.05), (x + 0.1, 1.9, SIDE + 0.35), 0, 0.02)
        Q.tyre(t, "hull", (x + 0.1, 1.45, SIDE + 0.32), "z", 0.62)
    # lit portholes: somebody lives in there too
    for x in (-74.6, -71.8, -57.4, -54.6, -45.0, 2.6, 5.2, 7.8, 13.2):
        window(t, "hull", (x, 6.8, SIDE + 0.03), (1, 0, 0), "c", 0.72, 0.72)
    for z in (-9, -6, 6, 9):
        window(t, "hull", (R[0][0][0] - 0.04, 2.9, z), (0, 0, 1), "c", 0.8, 0.8)
    # the anchor chain and its anchor
    for s in (1, -1):
        rod(t, "hull", [(84.0, 8.4, s * 9.2), (87.0, 4.0, s * 11.0), (90.0, -1.0, s * 13.5), (96.0, -7.0, s * 19.0)], 0.16, 5, (0.30, 0.17, 0.12))
    # mooring lines out to the rocks
    for a, b in (((-112, D + 0.3, 15.2), (-131, -1.0, 34.0)), ((-112, D + 0.3, -15.2), (-134, -1.0, -30.0)), ((58, D + 0.3, 14.6), (76, -1.0, 40.0))):
        rope(t, "hull", a, b, 1.2, 0.045, (0.70, 0.62, 0.46), 10)


# ---------------------------------------------------------------- the market

FLOORS = {"slip": (-98, -82, 16.0, 21.5), "lift": (-82, -64, 16.0, 25.5), "landing": (-64, -44, 16.0, 28.0), "row": (-44, -18, 16.0, 26.0), "gate": (-18, -4, 16.0, 24.5),
          "jetty": (-8, -4.4, 24.5, 44.0), "east": (-4, 14, 16.0, 21.0), "pier": (-38, -35.2, 26.0, 38.0)}
RIPE = {"fish": ("heap_fish",), "fruit": ("heap_fruit",), "veg": ("heap_veg",), "shell": ("heap_shell",), "mixed": ("heap_fruit", "heap_veg", "heap_shell", "heap_fish")}


def stall(t, x, z, wide, deep, faces, colors, name=None, goods="mixed", area="market", skirt=None):
    """A counter with a striped roof on four posts and goods in heaps. faces +1: it sells towards +z."""
    f = faces
    X = V(f, 0, 0)
    at = lambda a, y, b: V(x + a * f, M + y, z + b * f)   # a along the counter from left to right for a customer, b towards him
    m = np.eye(3) if f > 0 else rot("y", 180)
    t.solid(area, (wide, 0.92, 0.6), (x, M + 0.46, z + f * (deep / 2 - 0.3)))
    front = deep / 2
    # the counter, with a cloth or boards down its front
    for k in range(3):
        beam(t, area, at(-wide / 2, 0.90, front - 0.10 - 0.2 * k), at(wide / 2, 0.90, front - 0.10 - 0.2 * k), 0.19, 0.04, (0.95, 0.88, 0.78))
    n = round(wide / 0.5)
    for i in range(n):
        a = -wide / 2 + (i + 0.5) * wide / n
        if skirt:
            c = tone(skirt[i % len(skirt)], 0.05)
            p = [at(a - wide / n / 2, 0.10, front - 0.02), at(a + wide / n / 2, 0.10, front - 0.02), at(a + wide / n / 2, 0.88, front - 0.03), at(a - wide / n / 2, 0.88, front - 0.03)]
            t.part(area, "fabric").quad(*p, uv=((0, 0), (0.35, 0), (0.35, 0.5), (0, 0.5)), color=c)
        else:
            beam(t, area, at(a, 0.04, front - 0.03), at(a, 0.88, front - 0.03), wide / n - 0.015, 0.03, tone((0.86, 0.76, 0.64), 0.12), up=(0, 0, 1))
    for sx in (-1, 1):
        beam(t, area, at(sx * (wide / 2 - 0.06), 0, front - 0.06), at(sx * (wide / 2 - 0.06), 2.42, front - 0.06), 0.09, 0.09)
        beam(t, area, at(sx * (wide / 2 - 0.06), 0, -front + 0.06), at(sx * (wide / 2 - 0.06), 2.95, -front + 0.06), 0.09, 0.09)
        beam(t, area, at(sx * (wide / 2 - 0.06), 2.38, front - 0.06), at(sx * (wide / 2 - 0.06), 2.92, -front + 0.06), 0.07, 0.07)
    Q.awning(t, area, at(-wide / 2 - 0.35, 3.0, -front - 0.1), at(wide / 2 + 0.35, 3.0, -front - 0.1), X * 0 + V(0, 0, f), 0.62, colors, deep + 0.75, 0.07)
    # what is for sale, tipped towards you in crates
    heaps = RIPE[goods]
    n = max(3, round(wide / 0.78))
    lean = m @ rot("x", 16)
    for i in range(n):
        a = -wide / 2 + (i + 0.5) * wide / n
        w = wide / n - 0.05
        h = heaps[i % len(heaps)] if goods != "mixed" else rng.choice(heaps)
        o = at(a, 0.93, front - 0.33)
        for s in (-1, 1):
            t.part(area, "wood").box((w, 0.13, 0.02), o + lean @ V(0, 0.09, s * 0.25), lean, 1 / 2.6, tone((0.92, 0.80, 0.62)), (rng.random() * 3, Q.strip()[0]))
            t.part(area, "wood").box((0.02, 0.13, 0.5), o + lean @ V(s * (w / 2 - 0.01), 0.09, 0), lean, 1 / 2.6, tone((0.92, 0.80, 0.62)), (rng.random() * 3, Q.strip()[0]))
        Q.pile(t, area, o + lean @ V(0, 0.11, 0), w - 0.04, 0.46, lean, h, 0.09)
    # behind: a shelf, and things that hang from the front rail
    if deep > 2.5:
        Q.shelf(t, area, at(-wide * 0.22, 0, -front + 0.2), 0 if f > 0 else 180, wide * 0.42, 1.6)
        Q.crate(t, area, at(wide * 0.24, 0, -front + 0.42), (0.9, 0.55, 0.55), rng.uniform(-6, 6), top=rng.choice(heaps))
    for i in range(int(wide / 0.55)):
        a = -wide / 2 + 0.35 + i * 0.55
        o = at(a, 2.36, front - 0.06)
        k = rng.randrange(4)
        if k == 0:      # a string of dried fish
            for j in range(3):
                q = o - UP * (0.12 + 0.2 * j)
                t.part(area, "scuffed").lathe([(0.004, -0.10), (0.045, -0.02), (0.035, 0.05), (0.008, 0.10), (0.05, 0.14)], 4, m, q, tone((0.72, 0.58, 0.40)), 1.0)
            rod(t, area, [o, o - UP * 0.7], 0.005, 3, DARK)
        elif k == 1:    # a pan or a coil
            t.part(area, "scuffed").lathe([(0.02, -0.02), (0.13, 0.0), (0.16, 0.05)], 8, m @ rot("x", 90), o - UP * 0.34, tone((0.52, 0.34, 0.24)), 1.0)
            rod(t, area, [o, o - UP * 0.2], 0.008, 3, DARK)
        elif k == 2:
            t.part(area, "scuffed").lathe([(0.02, -0.16), (0.07, -0.10), (0.085, 0.0), (0.03, 0.09)], 7, None, o - UP * 0.28, tone(rng.choice([(0.84, 0.42, 0.20), (0.90, 0.72, 0.28), (0.50, 0.58, 0.30)])), 1.0)
            rod(t, area, [o, o - UP * 0.2], 0.005, 3, DARK)
    Q.lantern(t, area, at(-wide * 0.27, 2.02, 0.1), cord=0.75, r=0.12, strong=0.95)
    Q.lantern(t, area, at(wide * 0.27, 2.06, 0.1), cord=0.70, r=0.12, strong=0.0)
    if name:
        sign(t, area, name, at(0, 2.62, front + 0.66), X, UP, h=0.66)
        for s in (-1, 1):
            rod(t, area, [at(s * wide * 0.2, 2.5, front + 0.62), at(s * wide * 0.2, 2.9, front - 0.4)], 0.012, 3, DARK)


def lamp_post(t, area, x, z, y=M, high=3.7, arm=(0, 0), solid=True, color=WARM, foot=True):
    """A pole with a lantern on an arm."""
    beam(t, area, (x, y - (1.4 if foot else 0), z), (x, y + high, z), 0.13, 0.13, (0.72, 0.62, 0.52))
    if solid:
        t.solid(area, (0.16, high, 0.16), (x, y + high / 2, z))
    a = V(x, y + high - 0.12, z)
    b = a + V(arm[0], 0.0, arm[1])
    if arm != (0, 0):
        beam(t, area, a, b, 0.06, 0.06, (0.72, 0.62, 0.52))
        rod(t, area, [a - UP * 0.5, a + (b - a) * 0.6], 0.02, 3, DARK)
        Q.lantern(t, area, b - UP * 0.42, color, 0.15, 1.1, 8.5, 0.42)
    else:
        Q.lantern(t, area, a + UP * 0.30, color, 0.15, 1.1, 8.5)
    return a


def arch(t):
    """The gate over the visitors' berth. You steer for it."""
    z, x0, x1 = 27.15, -63.3, -44.7
    top = 11.6
    red = (0.80, 0.24, 0.17)
    for x in (x0, x1):
        for sx in (-1, 1):
            for sz in (-1, 1):
                a, b = V(x + sx * 0.55, M - 1.8, z + sz * 0.55), V(x + sx * 0.34, top, z + sz * 0.34)
                bar(t, "arch", (0.14, np.linalg.norm(b - a), 0.14), (a + b) / 2, red, Q.axes(a, b, (0, 0, 1.0))[:, [1, 0, 2]] * np.array([1, 1, -1.0]), 0.22)
        for k in range(8):
            y0, y1 = M + 0.1 + k * (top - M) / 8, M + 0.1 + (k + 1) * (top - M) / 8
            r0, r1 = 0.55 - 0.21 * k / 8, 0.55 - 0.21 * (k + 1) / 8
            for s in (-1, 1):
                flip = 1 if k % 2 else -1
                rod(t, "arch", [(x - r0 * flip, y0, z + s * r0), (x + r1 * flip, y1, z + s * r1)], 0.035, 4, red, "steel")
                rod(t, "arch", [(x + s * r0, y0, z - r0 * flip), (x + s * r1, y1, z + r1 * flip)], 0.035, 4, red, "steel")
        t.solid("arch", (1.25, 9.0, 1.25), (x, M + 4.5, z))
        bar(t, "arch", (1.5, 0.35, 1.5), (x, M + 0.15, z), GREY)
    n = 14
    P = lambda i, up: V(x0 + (x1 - x0) * i / n, top - 0.2 + 2.1 * math.sin(math.pi * i / n) + up, z)
    for i in range(n):
        for up in (0, 1.0):
            for s in (-0.34, 0.34):
                rod(t, "arch", [P(i, up) + (0, 0, s), P(i + 1, up) + (0, 0, s)], 0.055, 4, red, "steel")
        k = i % 2
        for s in (-0.34, 0.34):
            rod(t, "arch", [P(i, k * 1.0) + (0, 0, s), P(i + 1, (1 - k) * 1.0) + (0, 0, s)], 0.03, 3, red, "steel")
    c = V((x0 + x1) / 2, 0, z)
    sign(t, "arch", "market", c + V(0, 10.35, 0.5), (1, 0, 0), w=13.6, back=0.10, glow=0.55)
    sign(t, "arch", "berth", c + V(0, 7.55, 0.52), (1, 0, 0), w=5.6, back=0.08, glow=0.40)
    sign(t, "arch", "market", c + V(0, 10.35, -0.5), (-1, 0, 0), w=13.6, back=0.10, glow=0.30)
    for s in (-1, 1):
        rod(t, "arch", [c + V(s * 2.3, 8.0, 0.5), c + V(s * 2.3, 9.0, 0.5)], 0.02, 3, DARK)
        Q.lantern(t, "arch", (x0 if s < 0 else x1, top + 0.55, z), (1.0, 0.30, 0.20) if s < 0 else (0.35, 0.95, 0.55), 0.36, 0.0)
    # lanterns in a row under it, big enough to be seen from out at sea
    for i in range(1, n):
        if 5 <= i <= 9:
            continue
        o = P(i, 0) - UP * (1.6 + 0.35 * (i % 2))
        Q.lantern(t, "arch", o, [(1.0, 0.42, 0.20), WARM, (1.0, 0.56, 0.42)][i % 3], 0.30, 1.0 if i % 2 else 0.0, 9.0, 1.5)
    Q.bulbs(t, "arch", (x0, M + 5.2, z + 0.5), (c[0] - 2.9, 7.6, z + 0.5), 0.5, 9)
    Q.bulbs(t, "arch", (c[0] + 2.9, 7.6, z + 0.5), (x1, M + 5.2, z + 0.5), 0.5, 9)
    Q.flag(t, "arch", (x0, top + 0.6, z), 3.6, "flag_b", (-1, 0, 0.3), 2.2)
    Q.flag(t, "arch", (x1, top + 0.6, z), 3.6, "flag_a", (-1, 0, 0.3), 2.2)
    Q.bunting(t, "arch", (x0, M + 6.4, z - 0.4), (-60.0, D + 0.8, 16.0), 0.8)
    Q.bunting(t, "arch", (x1, M + 6.4, z - 0.4), (-47.0, D + 0.8, 16.0), 0.8)


def edge(t, x0, x1, z, side=1, area="market"):
    """What the floating floor stands on: drums lashed under it, seen from the water. side: 1 if the water is towards +z."""
    n = max(1, round((x1 - x0) / 1.15))
    for i in range(n):
        x = x0 + (i + 0.5) * (x1 - x0) / n
        Q.drum(t, area, (x, 0.30, z - side * 0.34), rng.choice([(0.16, 0.36, 0.56), (0.16, 0.36, 0.56), (0.70, 0.36, 0.16), (0.20, 0.44, 0.40), (0.62, 0.62, 0.58)]), (x1 - x0) / n * 0.94)
    beam(t, area, (x0, 0.66, z - side * 0.05), (x1, 0.66, z - side * 0.05), 0.12, 0.20, (0.62, 0.54, 0.46))


def goods(t, area, x, z, turn=0.0, y=M, seed=0, solid=True):
    """A pile of crates, sacks and drums against a wall, about 2 m wide."""
    m = rot("y", turn)
    o = V(x, y, z)
    k = seed % 4
    if k == 0:
        Q.crate(t, area, o + m @ V(-0.45, 0, 0), (0.95, 0.6, 0.7), turn + 4)
        Q.crate(t, area, o + m @ V(-0.38, 0.63, 0.02), (0.8, 0.45, 0.6), turn - 7, top="heap_fruit")
        Q.barrel(t, area, o + m @ V(0.55, 0, -0.05), rng.choice(CONTAINERS))
        Q.sack(t, area, o + m @ V(0.95, 0, 0.35), 0.34)
        size = (2.2, 1.0, 0.8)
    elif k == 1:
        for i in range(3):
            Q.sack(t, area, o + m @ V(-0.6 + 0.55 * i, 0, rng.uniform(-0.1, 0.1)), 0.42, tone((0.78, 0.68, 0.48)), turn + 30 * i, None if i else (0.86, 0.80, 0.62))
        Q.sack(t, area, o + m @ V(-0.35, 0.48, -0.1), 0.40, (0.70, 0.60, 0.42), 80)
        size = (1.9, 0.9, 0.8)
    elif k == 2:
        Q.barrel(t, area, o + m @ V(-0.6, 0, 0), BLUE)
        Q.barrel(t, area, o + m @ V(0.05, 0, -0.1), MUSTARD)
        Q.barrel(t, area, o + m @ V(-0.28, 0.89, -0.05), RED)
        Q.crate(t, area, o + m @ V(0.75, 0, 0.05), (0.7, 0.42, 0.6), turn + 8, top="heap_veg")
        size = (2.0, 1.2, 0.8)
    else:
        for i in range(3):
            Q.pot_trap(t, area, o + m @ V(-0.45 + 0.05 * i, 0.42 * i, 0), turn + 5 * i - 4)
        Q.tub(t, area, o + m @ V(0.55, 0, 0), top="heap_shell")
        Q.tub(t, area, o + m @ V(0.62, 0, 0.72), 0.28, 0.36, (0.80, 0.52, 0.24))
        size = (2.0, 1.1, 0.8)
    if solid:
        t.solid(area, size, o + (0, size[1] / 2, 0), m)


def shopfront(t, area, x0, x1, z, y, wide_of, color, name, what, shade):
    """The open side of a shop in a container's wall: a counter window with an awning, or a shutter. z is the wall."""
    x = (x0 + x1) / 2
    w = x1 - x0
    if what == "shut":
        sign(t, area, "shutter", (x, y + 1.25, z + 0.03), (1, 0, 0), w=w, h=2.1, back=0)
    elif what == "door":
        sign(t, area, wide_of, (x, y + 1.03, z + 0.03), (1, 0, 0), w=0.95, h=2.04, back=0.02)
        Q.lantern(t, area, (x + 0.75, y + 2.05, z + 0.24), r=0.10, strong=0.6)
    else:
        # a dark opening with shelves in it, lit from inside
        t.part(area, "signs").look(glow=0.9)
        sign(t, area, what, (x, y + 1.45, z + 0.03), (1, 0, 0), w=w, h=1.15, back=0, glow=0.8)
        beam(t, area, (x0 - 0.1, y + 0.86, z + 0.2), (x1 + 0.1, y + 0.86, z + 0.2), 0.42, 0.05, (0.95, 0.86, 0.74))
        for i in range(max(2, round(w / 0.6))):
            a = x0 + (i + 0.5) * w / max(2, round(w / 0.6))
            Q.tub(t, area, (a, y + 0.88, z + 0.2), 0.17, 0.20, rng.choice(TARPS), rng.choice(["heap_fruit", "heap_veg", "heap_shell"])) if i % 2 else Q.plant(t, area, (a, y + 0.88, z + 0.2), 0.20, leaves=7)
    if shade:
        Q.awning(t, area, (x0 - 0.3, y + 2.45, z), (x1 + 0.3, y + 2.45, z), (0, 0, 1), 0.42, shade, 1.25, 0.05)
    if name:
        sign(t, area, name, (x, y + 2.86, z + 0.10), (1, 0, 0), h=0.62)


def market(t):
    for k, (x0, x1, z0, z1) in FLOORS.items():
        long = "z" if k in ("jetty", "pier") else "x"
        floor(t, "market", x0, x1, z0, z1, M, 0.35, "planks", {"slip": (0.86, 0.84, 0.82), "jetty": (0.90, 0.86, 0.80), "landing": (1.0, 0.95, 0.88)}.get(k, (0.95, 0.90, 0.84)), "x" if long == "z" else "z" if k in ("landing", "lift") else "x")
    for a, b, z in ((-98, -82, 21.5), (-82, -64, 25.5), (-44, -34, 26.0), (-20, -18, 26.0), (-18, -8, 24.5), (-4, 14, 21.0), (-64, -62, 28.0), (-46, -44, 28.0)):
        edge(t, a, b, z)
    # where you step ashore: the boards come down to the height of a raft
    for x0, x1, z in ((-62, -46, 28.0), (-34, -20, 26.0)):
        stairs(t, "market", ((x0 + x1) / 2, 0.25, z + 1.25), ((x0 + x1) / 2, M, z), x1 - x0, rails=(False, False), look="wood")
        edge(t, x0, x1, z + 1.1)
        beam(t, "market", (x0, 0.20, z + 1.28), (x1, 0.20, z + 1.28), 0.10, 0.16, YELLOW, "scuffed")
        for i in range(int((x1 - x0) / 2.6)):
            x = x0 + 1.4 + i * 2.6
            Q.tyre(t, "market", (x, 0.02, z + 1.42), "z", 0.40)
            rope(t, "market", (x, 0.38, z + 1.36), (x, 0.62, z + 0.95), 0, 0.014)
    for z0, z1, x in ((26.0, 38.0, -38.0), (26.0, 38.0, -35.2), (24.5, 44.0, -8.0), (24.5, 44.0, -4.4)):
        n = round((z1 - z0) / 1.2)
        for i in range(n):
            Q.drum(t, "market", (x + (0.36 if x in (-38.0, -8.0) else -0.36), 0.30, z0 + (i + 0.5) * (z1 - z0) / n), rng.choice([BLUE, BLUE, ORANGE, TEAL]), 1.1, "z")
    arch(t)

    # five stalls, each known by its roof
    stall(t, -61.3, 18.3, 4.2, 2.6, 1, [RED, CREAM], "fish", "fish", skirt=[(0.24, 0.44, 0.62), (0.90, 0.88, 0.80)])
    stall(t, -48.6, 18.6, 4.6, 3.0, 1, [MUSTARD, (0.96, 0.92, 0.80)], None, "veg", skirt=[(0.80, 0.30, 0.20), (0.92, 0.70, 0.28)])
    sign(t, "market", "nan", (-48.6, M + 3.05, 20.55), (1, 0, 0), h=1.05, glow=0.35)
    stall(t, -70.5, 24.0, 4.4, 2.4, -1, [TEAL, CREAM], "rope", "shell")
    stall(t, -41.0, 24.6, 4.4, 2.4, -1, [(0.62, 0.34, 0.52), CREAM], None, "fruit", skirt=[(0.44, 0.30, 0.50), (0.86, 0.76, 0.52)])
    stall(t, -7.4, 18.0, 4.0, 2.6, 1, [BLUE, CREAM], "cat", "mixed")
    # Nan cooks: a stove, a big pot with steam, stools to sit on
    for x in (-50.2, -47.0):
        t.part("market", "steel").lathe([(0.32, 0), (0.34, 0.76), (0.30, 0.80)], 9, None, (x, M, 17.55), (0.30, 0.22, 0.20))
    t.part("market", "scuffed").lathe([(0.26, 0.80), (0.34, 0.86), (0.36, 1.18), (0.39, 1.20), (0.32, 1.18), (0.30, 1.05)], 11, None, (-50.2, M, 17.55), (0.42, 0.44, 0.46), caps=False)
    t.part("market", "scuffed").lathe([(0.31, 1.10), (0.01, 1.12)], 11, None, (-50.2, M, 17.55), (0.78, 0.44, 0.16), caps=False)
    t.part("market", "lamp").look(flat=0.0).box((0.30, 0.16, 0.03), (-50.2, M + 0.38, 17.90), color=(1.0, 0.45, 0.12)); t.part("market", "lamp").look(flat=1.0)
    t.lamps.append((V(-50.2, M + 0.4, 18.1), 0.5, 4.0))
    sign(t, "market", "menu", (-45.75, M + 0.72, 20.35), unit(V(1, 0, -0.25)), unit(V(0, 1, -0.22)), h=1.3)
    for i, x in enumerate((-49.9, -48.9, -47.9)):
        Q.stool(t, "market", (x, M, 20.95), 0.50, TARPS[i])
    Q.table(t, "market", (-47.2, M, 24.3), (1.1, 0.74, 0.9), 12, cloth=(0.80, 0.30, 0.22))
    for x, z in ((-46.8, 20.7), (-48.1, 24.1), (-46.3, 24.5)):
        Q.stool(t, "market", (x, M, z))
    for i in range(4):
        t.part("market", "scuffed").lathe([(0.04, 0), (0.075, 0.05), (0.07, 0.05), (0.02, 0.03)], 7, None, (-47.5 + 0.22 * i, M + 0.75, 24.2 + 0.14 * (i % 2)), rng.choice([(0.86, 0.84, 0.76), (0.40, 0.62, 0.66)]), caps=False)

    # a wall for the job board to stand against
    for i in range(6):
        beam(t, "market", (-56.95, M + 0.35 + 0.42 * i, 16.75), (-53.85, M + 0.35 + 0.42 * i, 16.75), 0.05, 0.40, tone((0.66, 0.60, 0.54)))
    for x in (-57.0, -53.8):
        beam(t, "market", (x, M, 16.75), (x, M + 3.0, 16.75), 0.13, 0.13)
    t.solid("market", (3.2, 2.8, 0.14), (-55.4, M + 1.4, 16.75))
    Q.awning(t, "market", (-57.3, M + 3.1, 16.5), (-53.5, M + 3.1, 16.5), (0, 0, 1), 0.35, [(0.24, 0.40, 0.66), CREAM], 1.5, 0.05)
    Q.lantern(t, "market", (-57.0, M + 2.55, 17.35), cord=0.4, r=0.11, strong=0.9)
    Q.lantern(t, "market", (-53.8, M + 2.55, 17.35), cord=0.4, r=0.11, strong=0.0)

    # shops in containers, with a terrace on their roofs
    for i, (x0, c) in enumerate(((-41.5, TEAL), (-29.2, RED))):
        container(t, "terrace", x0 + 6.1, M, 19.98, c, solid=False, skip="-z", doors=0 if i else -1, roof=False)
        container(t, "terrace", x0 + 6.1, M, 17.42, tuple(q * 0.8 for q in c), solid=False, skip="+z-z", doors=0, roof=False)
        t.solid("terrace", (LONG, H, 5.0), (x0 + 6.1, M + H / 2, 18.7))
    floor(t, "terrace", -41.5, -17.0, 16.05, 21.25, L[1] + 0.012, 0.06, "planks", (0.92, 0.80, 0.68), "z", solid=False)
    z = 21.2
    for a, b, wide_of, name, what, shade in ((-41.1, -38.9, "", "noodles", "win_b", [ORANGE, CREAM]), (-38.3, -37.3, "door_a", None, "door", None), (-36.9, -34.3, "", "ice", "win_b", [BLUE, CREAM]), (-33.6, -31.0, "", None, "shut", None), (-30.7, -29.9, "door_b", None, "door", None),
                                             (-28.8, -26.2, "", "cat", "win_a", [GREEN, CREAM]), (-25.4, -24.4, "door_a", None, "door", None), (-23.8, -21.2, "", "maps", "win_b", [MUSTARD, CREAM]), (-20.4, -17.9, "", None, "shut", None)):
        shopfront(t, "terrace", a, b, z - 0.02, M, wide_of, None, name, what, shade)
    for x, k in ((-32.3, "post_a"), (-31.6, "post_b"), (-19.2, "post_c"), (-34.0, "post_b")):
        sign(t, "terrace", k, (x, M + 1.5 + rng.uniform(-0.2, 0.2), z + 0.05), rot("z", rng.uniform(-6, 6)) @ V(1, 0, 0), rot("z", rng.uniform(-3, 3)) @ UP, h=0.62, back=0)
    Q.cat(t, "terrace", (-27.0, M + 2.61, 20.7), 40)
    container(t, "terrace", -35.4, L[1], 17.42, MUSTARD, skip="-z", doors=0, logo=None)
    window(t, "terrace", (-39.6, L[1] + 1.45, 18.66), (1, 0, 0), "a"); window(t, "terrace", (-34.4, L[1] + 1.45, 18.66), (1, 0, 0), "d")
    sign(t, "terrace", "door_a", (-37.0, L[1] + 1.03, 18.67), (1, 0, 0), h=2.04, back=0.02)
    Q.awning(t, "terrace", (-38.0, L[1] + 2.35, 18.64), (-36.0, L[1] + 2.35, 18.64), (0, 0, 1), 0.35, [TEAL, CREAM], 1.0, 0.04)
    Q.lantern(t, "terrace", (-36.1, L[1] + 1.9, 18.95), r=0.12, strong=0.9)
    stairs(t, "terrace", (-44.9, M, 20.2), (-41.5, L[1], 20.2), 1.8, MUSTARD)
    stairs(t, "terrace", (-25.7, L[1], 17.3), (-29.3, L[2], 17.3), 1.6, MUSTARD)
    stairs(t, "terrace", (-35.9, L[2], 17.15), (-39.3, D, 17.15), 1.5, MUSTARD)
    floor(t, "terrace", -41.3, -39.3, 15.9, 18.0, D, 0.15, "steel", STEEL)
    rail(t, "terrace", [(-39.3, D, 18.0), (-41.3, D, 18.0), (-41.3, D, 16.0)], color=MUSTARD)
    rail(t, "terrace", [(-41.4, L[1], 19.2), (-41.4, L[1], 18.7)], color=MUSTARD)
    rail(t, "terrace", [(-41.4, L[1], 21.15), (-17.1, L[1], 21.15), (-17.1, L[1], 16.2)], kind="wood", color=MUSTARD)
    rail(t, "terrace", [(-29.35, L[2], 18.6), (-41.4, L[2], 18.6), (-41.4, L[2], 16.2)], kind="rope")
    # tea on the roof: tables, plants along the rail, and a sail over them
    for x, zz, c in ((-22.3, 17.3, TARPS[1]), (-18.7, 17.2, TARPS[2])):
        Q.table(t, "terrace", (x, L[1] + 0.02, zz), (0.9, 0.72, 0.9), 8, cloth=c)
        for s in (-1, 1):
            Q.stool(t, "terrace", (x + s * 0.85, L[1] + 0.02, zz + 0.1 * s), 0.44, tone(TARPS[4]))
    Q.stool(t, "terrace", (-20.5, L[1] + 0.02, 19.4), 0.44, TARPS[0])
    for x in np.arange(-40.6, -17.4, 1.7):
        Q.plant(t, "terrace", (x, L[1] + 0.02, 20.85), rng.uniform(0.30, 0.46), kind=rng.choice(["bush", "bush", "trailing", "tall"]), flowers=rng.choice([None, (0.92, 0.42, 0.30), (0.95, 0.78, 0.36), (0.86, 0.50, 0.66)]))
    for i, x in enumerate((-38.6, -34.8, -27.4, -23.2, -19.0)):   # greenery hanging down the front
        Q.plant(t, "terrace", (x, L[1] - 0.05, 21.28), 0.5, None, leaves=11, kind="trailing", leaf=(0.34, 0.56, 0.26))
    for x in (-24.6, -17.4):
        beam(t, "terrace", (x, L[1], 20.9), (x, L[1] + 2.7, 20.9), 0.10, 0.10)
    Q.tarp(t, "terrace", ((-24.6, L[1] + 2.7, 20.9), (-17.4, L[1] + 2.7, 20.9), (-17.2, L[1] + 3.3, 16.1), (-24.8, L[1] + 3.3, 16.1)), TARPS[2], 0.4)
    Q.bulbs(t, "terrace", (-24.6, L[1] + 2.6, 20.9), (-17.4, L[1] + 2.6, 20.9), 0.35)
    Q.tank(t, "terrace", (-31.2, L[2], 17.0), 0.62, 1.3, 0.4, (0.24, 0.46, 0.52), solid=False)
    for x in (-34.0, -32.9):
        Q.solar(t, "terrace", (x + 0.2, L[2] + 0.55, 18.0), 0, 30, 1.05, 0.9)
    Q.washing(t, "terrace", (-41.2, L[2] + 2.2, 18.5), (-29.6, L[2] + 2.2, 18.5), 0.35, ["shirt_red", "towel", "johns", "sock_a", "sock_b", "quilt", "dress"])
    for x in (-41.2, -29.6):
        beam(t, "terrace", (x, L[2], 18.5), (x, L[2] + 2.3, 18.5), 0.08, 0.08)

    # goods against the ship and along the edge
    for i, (x, z, turn) in enumerate(((-65.3, 16.9, 0), (-58.0, 16.8, 0), (-45.2, 17.4, 90), (-80.8, 16.8, 0), (-88.5, 16.8, 0), (-95.6, 16.9, 0), (-16.6, 16.8, 0), (-5.0, 16.8, 0), (-1.2, 16.8, 0))):
        goods(t, "market", x, z, turn, seed=i)
    for i, x in enumerate((3.4, 5.4, 7.4)):   # the lockers
        c = [RED, TEAL, MUSTARD][i]
        bar(t, "market", (1.1, 1.0, 0.7), (x, M + 0.5, 16.65), c, age=0.28)
        bar(t, "market", (1.14, 0.10, 0.74), (x, M + 0.98, 16.65), tuple(q * 0.8 for q in c))
        bar(t, "market", (0.16, 0.20, 0.05), (x, M + 0.80, 17.02), (0.80, 0.66, 0.30), age=0.1)
        t.solid("market", (1.1, 1.0, 0.7), (x, M + 0.5, 16.65))
        t.spot("Locker_%d" % (i + 1), (x, M, 17.1), 180)
    Q.crate(t, "market", (11.0, M, 18.7), (1.6, 1.3, 1.2), 0, (0.72, 0.80, 0.72)); t.solid("market", (1.6, 1.3, 1.2), (11.0, M + 0.65, 18.7))
    Q.crate(t, "market", (-5.3, M, 22.3), (1.4, 1.2, 1.4), 0, (0.92, 0.70, 0.52)); t.solid("market", (1.4, 1.2, 1.4), (-5.3, M + 0.6, 22.3))
    Q.crate(t, "market", (-7.2, M, 29.0), (1.2, 1.2, 1.4), 0); t.solid("market", (1.2, 1.2, 1.4), (-7.2, M + 0.6, 29.0))
    # tubs of fish in front of the fishmonger, ice, a table to clean them on
    for i, (x, z) in enumerate(((-63.2, 20.35), (-62.3, 20.45), (-59.4, 20.4))):
        Q.tub(t, "market", (x, M, z), 0.36, 0.44, [(0.24, 0.44, 0.62), (0.80, 0.36, 0.24), (0.88, 0.70, 0.28)][i], "heap_fish", solid=True)
    Q.table(t, "market", (-65.6, M, 24.6), (1.9, 0.86, 0.8), 0, (0.80, 0.86, 0.86))
    Q.tub(t, "market", (-65.9, M + 0.86, 24.6), 0.26, 0.24, (0.86, 0.86, 0.82), "heap_shell")
    # nets hung to dry
    for x0, x1 in ((-93.0, -88.2), (-87.6, -83.2)):
        for x in (x0, x1):
            beam(t, "market", (x, M, 20.9), (x, M + 2.6, 20.9), 0.09, 0.09)
        beam(t, "market", (x0, M + 2.6, 20.9), (x1, M + 2.6, 20.9), 0.07, 0.07)
        Q.netting(t, "market", ((x0, M + 2.55, 20.95), (x1, M + 2.55, 20.95), (x1 - 0.4, M + 0.5, 21.05), (x0 + 0.4, M + 0.3, 21.05)), 10, 6, 0.008, rng.choice([(0.14, 0.40, 0.36), (0.64, 0.36, 0.20)]), 0.15, True)
    # lamps on poles, and strings of bulbs from them to the ship
    posts = [(-96.6, 21.1, (0.6, 0)), (-82.6, 21.9, (-0.7, 0)), (-81.0, 25.0, (0.7, 0)), (-66.2, 25.1, (0, -0.8)), (-43.4, 25.6, (0.8, 0)), (-34.6, 25.6, (0, -0.8)), (-19.2, 25.5, (0, -0.8)), (-13.0, 24.1, (0.8, 0)), (-0.4, 20.6, (0, -0.8)), (6.6, 20.6, (0.8, 0)), (13.5, 20.5, (-0.8, 0)),
             (-37.6, 37.6, (0.8, 0)), (-7.6, 34.0, (0.8, 0)), (-7.6, 43.5, (0.8, 0))]
    tops = [lamp_post(t, "market", x, z, arm=a) for x, z, a in posts]
    for i, x in ((0, -92.0), (1, -86.0), (2, -78.5), (3, -69.5), (4, -45.0), (7, -15.5), (8, -3.0), (9, 4.0), (10, 11.0)):
        Q.bulbs(t, "market", tops[i], (x, 6.3, SIDE + 0.05), 0.7)
    for i, j in ((2, 3), (4, 5), (5, 6), (6, 7), (8, 9), (9, 10), (11, 5), (12, 13)):
        Q.bulbs(t, "market", tops[i], tops[j], 0.6)
    # cloth overhead in strong colours, tied to the ship
    for c, x0, x1, z1 in ((TARPS[6], -58.2, -51.4, 22.6), (TARPS[2], -17.8, -13.9, 21.6), (TARPS[1], -9.6, -3.6, 22.0), (TARPS[5], -94.0, -88.6, 20.6)):
        Q.tarp(t, "market", ((x0, 4.55, z1), (x1, 4.35, z1), (x1 + 0.3, 5.9, SIDE + 0.05), (x0 - 0.3, 5.9, SIDE + 0.05)), c, 0.35)
        for x, y in ((x0, 4.55), (x1, 4.35)):
            beam(t, "market", (x, M, z1), (x, y + 0.05, z1), 0.08, 0.08)
    sign(t, "market", "lift", (-73.9, M + 2.75, 20.75), (1, 0, 0), h=0.9, glow=0.35)
    for x in (-75.0, -72.8):
        beam(t, "market", (x + 0.1, M, 20.7), (x + 0.1, M + 3.2, 20.7), 0.08, 0.08)
    sign(t, "market", "hold", (-12.0, M + 3.62, SIDE + 0.16), (1, 0, 0), h=0.95, glow=0.7)
    for s in (-1, 1):
        Q.lantern(t, "market", (-12.0 + s * 1.95, M + 2.5, SIDE + 0.35), (1.0, 0.30, 0.16), 0.15, 0.9, 7.0)
    sign(t, "market", "mind", (-54.0, M + 0.62, 28.02), (-1, 0, 0), h=0.36, back=0.02)
    for x, z in ((-58.9, 27.2), (-49.2, 27.2)):
        Q.plant(t, "market", (x, M, z), 0.62, kind="tall", leaves=12)
    for x, z, k in ((-64.6, 20.4, "bush"), (-16.2, 23.9, "tall"), (-4.4, 20.4, "bush"), (13.4, 16.6, "tall"), (-44.6, 27.3, "bush"), (-82.4, 17.0, "tall")):
        Q.plant(t, "market", (x, M, z), rng.uniform(0.42, 0.6), rng.choice([(0.74, 0.38, 0.24), (0.24, 0.42, 0.56), (0.86, 0.80, 0.68)]), kind=k, leaves=12, flowers=(0.94, 0.52, 0.34) if k == "bush" else None)
    Q.cat(t, "market", (-65.2, M + 0.87, 24.75), 200)
    # the jetty and the pier have a rope on one side, traps, and a bench at the end
    for i, z in enumerate((31.5, 36.4, 40.2)):
        Q.pot_trap(t, "market", (-7.45, M, z), 90 + 6 * i)
    rail(t, "market", [(-4.5, M, 30.0), (-4.5, M, 41.6)], kind="rope", gap=2.4)
    beam(t, "market", (-7.6, M + 0.42, 42.4), (-6.6, M + 0.42, 42.4), 0.4, 0.05); beam(t, "market", (-7.4, M, 42.4), (-7.4, M + 0.40, 42.4), 0.3, 0.06); beam(t, "market", (-6.8, M, 42.4), (-6.8, M + 0.40, 42.4), 0.3, 0.06)
    Q.barrel(t, "market", (-37.6, M, 36.4), TEAL, solid=True)
    Q.tub(t, "market", (-35.6, M, 34.8), 0.3, 0.36, (0.80, 0.52, 0.24), "heap_fish")


# ---------------------------------------------------------------- inside the ship

def hold(t):
    dark = (0.36, 0.23, 0.18)
    floor(t, "hold", -19.0, 6.0, -15.4, 15.5, M, 0.4, "steel", (0.42, 0.31, 0.25), age=0.42)
    floor(t, "hold", -26.0, -19.0, -2.0, 0.2, M, 0.12, "planks")
    for x, s in ((-26.0, 1), (6.0, -1)):
        a, b = (x + s * 0.16, 15.4 * s), (x + s * 0.16, -15.4 * s)
        plate(t, "hold", (a[0], -9, a[1]), (b[0], -9, b[1]), (b[0], 8.15, b[1]), (a[0], 8.15, a[1]), dark, 0.42, cell=2.6)
        t.solid("hold", (0.3, 17.4, 31), (x, -0.5, 0))
    Q.panel(t, "hold", (6, 15.45), (-26, 15.45), -9.0, 8.2, [(16.5, 19.5, 8, 12.9)], dark, 0.42, ridged=False)
    Q.panel(t, "hold", (-26, -15.35), (6, -15.35), -9.0, 8.2, [], dark, 0.42, ridged=False)
    plate(t, "hold", (-26, 8.1, -15.4), (6, 8.1, -15.4), (6, 8.1, 15.5), (-26, 8.1, 15.5), (0.26, 0.19, 0.16), 0.40, cell=3.0)
    for x in np.arange(-24.0, 6, 3.2):   # frames up the sides and beams under the deck
        for z in (15.2, -15.1):
            if z > 0 and -14.4 < x < -9.6:
                continue
            bar(t, "hold", (0.22, 7.6 if x > -19 else 12, 0.45), (x, 4.4 if x > -19 else 2.2, z), (0.40, 0.25, 0.19), age=0.45)
        bar(t, "hold", (0.22, 0.5, 30.6), (x, 7.85, 0), (0.34, 0.22, 0.17), age=0.45)
    for x, z, turn, k, doors in ((-1.0, 9.5, 8, 0, -1), (-1.2, 9.4, 3, 1, -1), (-15.6, 3.5, 92, 4, 1), (-15.5, 3.4, 88, 0, 0), (-8.0, -12.6, 0, 3, 1), (2.6, -6.5, 90, 6, 0)):
        lift = 1 if (x, k) in ((-1.2, 1), (-15.5, 0)) else 0
        container(t, "hold", x, L[lift], z, np.array(CONTAINERS[k]) * 0.8, turn=turn, doors=doors, age=0.36)
    # the table where questions aren't asked
    Q.table(t, "hold", (-6.5, M, -5.0), (4.0, 1.0, 0.7), 0, (0.62, 0.44, 0.34), solid=False, cloth=(0.52, 0.14, 0.14)); t.solid("hold", (4.0, 1.0, 0.7), (-6.5, M + 0.5, -5.0))
    t.spot("Cutter", (-6.5, M, -6.2), 180)
    for i, c in enumerate(((0.36, 0.62, 0.70), (0.90, 0.72, 0.30), (0.74, 0.74, 0.78), (0.66, 0.30, 0.50))):
        t.part("hold", "scuffed").lathe([(0.02, 0), (0.09, 0.06), (0.03, 0.16)], 5, None, (-8.0 + 0.7 * i, M + 1.0, -5.0), c)
    Q.tarp(t, "hold", ((-9.6, M + 3.0, -3.0), (-3.4, M + 3.0, -3.0), (-3.4, M + 3.7, -8.0), (-9.6, M + 3.7, -8.0)), (0.62, 0.18, 0.16), 0.35)
    for x in (-9.6, -3.4):
        beam(t, "hold", (x, M, -3.0), (x, M + 3.0, -3.0), 0.09, 0.09); beam(t, "hold", (x, M, -8.0), (x, M + 3.7, -8.0), 0.09, 0.09)
    for x in (-8.4, -6.5, -4.6):
        Q.lantern(t, "hold", (x, M + 2.35, -4.0), (1.0, 0.34, 0.18), 0.16, 0.9, 7.5, 0.7, always=True)
    Q.shelf(t, "hold", (-6.6, M, -8.0), 0, 2.4, 1.9); Q.crate(t, "hold", (-9.0, M, -7.0), (0.9, 0.7, 0.8), 14, solid=True); Q.crate(t, "hold", (-3.9, M, -6.8), (1.0, 0.8, 0.8), -10, solid=True)
    # other dealers along the way in
    for x, z, w, c, g, turn in ((-17.0, 11.4, 2.6, [(0.30, 0.22, 0.46), (0.80, 0.60, 0.26)], "heap_shell", 90), (2.9, 2.6, 3.0, [(0.16, 0.40, 0.40), (0.80, 0.60, 0.26)], "heap_fruit", -90)):
        m = rot("y", turn)
        o = V(x, M, z)
        Q.table(t, "hold", o, (w, 0.86, 0.8), turn, (0.60, 0.46, 0.36), cloth=c[0])
        for k in range(3):
            Q.crate(t, "hold", o + m @ V((k - 1) * w * 0.3, 0.87, 0), (0.6, 0.18, 0.5), turn, top=g)
        a, b = o + m @ V(-w / 2 - 0.2, 2.5, -0.9), o + m @ V(w / 2 + 0.2, 2.5, -0.9)
        Q.awning(t, "hold", a, b, m @ V(0, 0, 1), 0.3, c, 1.9, 0.08)
        for q in (a, b):
            beam(t, "hold", (q[0], M, q[2]), q, 0.08, 0.08)
        Q.lantern(t, "hold", o + m @ V(0, 2.0, 0.2), WARM, 0.15, 1.0, 8.0, 0.5, always=True)
    for x, z, k in ((-12.0, 13.5, WARM), (-12.0, 9.0, (1.0, 0.36, 0.20)), (-10.4, 4.6, WARM), (-9.0, 0.0, (1.0, 0.36, 0.20)), (-20.6, -0.9, WARM), (1.8, 13.4, WARM), (-2.0, -10.4, (0.50, 0.80, 1.0)), (-14.0, -9.0, WARM)):
        Q.lantern(t, "hold", (x, M + 3.1, z), k, 0.19, 1.0, 9.0, 3.6, always=True)
    Q.bulbs(t, "hold", (-13.6, M + 4.6, 15.0), (-9.0, M + 4.6, 1.0), 0.8, always=True)
    Q.bulbs(t, "hold", (-9.0, M + 4.6, 1.0), (4.0, M + 4.6, -2.0), 0.8, always=True)
    for i, (x, z, turn) in enumerate(((-17.6, 14.2, 0), (4.8, 13.6, 90), (-17.8, -13.6, 0), (4.9, -13.6, 90), (-13.8, -13.8, 0), (-5.4, 14.6, 0))):
        goods(t, "hold", x, z, turn, seed=i + 1)
    for x, z in ((-3.0, 5.0), (-14.0, -4.0), (2.0, 9.0)):   # chains from the days it carried things
        rod(t, "hold", [(x, 7.8, z), (x + 0.1, 5.2, z)], 0.035, 4, (0.34, 0.24, 0.20))
        bar(t, "hold", (0.3, 0.4, 0.12), (x + 0.1, 5.0, z), YELLOW)
    for x, z, y in ((-23.6, 6.0, -0.3), (-22.0, -8.4, -0.5)):   # what fell in, where the floor is gone
        container(t, "hold", x, y, z, RED if z > 0 else GREY, solid=False, turn=84, doors=1, age=0.5)
        t.solid("hold", (LONG, H, WIDE), (x, y + H / 2, z), rot("y", 84))
    plate(t, "hold", (-26, -5.2, 15.4), (-18.8, -5.2, 15.4), (-18.8, -5.2, -15.4), (-26, -5.2, -15.4), (0.24, 0.20, 0.16), 0.6, cell=3.0)
    t.solid("hold", (7.4, 0.3, 31), (-22.4, -5.35, 0)); t.solid("hold", (0.3, 6.4, 31), (-18.9, -2.3, 0))
    plate(t, "hold", (-19.05, -5.2, -15.4), (-19.05, -5.2, 15.4), (-19.05, M - 0.05, 15.4), (-19.05, M - 0.05, -15.4), dark, 0.55, cell=3.0)
    sign(t, "hold", "post_c", (-9.7, M + 1.6, 15.38), (-1, 0, 0), h=0.8, back=0.02)
    sign(t, "hold", "chart", (-6.5, M + 1.9, -11.32), (1, 0, 0), h=1.1, back=0.03, glow=0.2)


# ---------------------------------------------------------------- on deck

def lattice(t, area, a, b, w0, w1, n, color, r=0.06):
    """A boom of four pipes and the bars between them."""
    a, b = V(a), V(b)
    m = Q.axes(a, b)
    P = lambda i, j: a + (b - a) * i / n + (m[:, 1] * [1, 1, -1, -1][j] + m[:, 2] * [1, -1, -1, 1][j]) * (w0 + (w1 - w0) * i / n) / 2
    for j in range(4):
        rod(t, area, [P(0, j), P(n, j)], r, 4, color, "steel")
    for i in range(n):
        for j in range(4):
            k = (j + 1) % 4
            rod(t, area, [P(i, j if i % 2 else k), P(i + 1, k if i % 2 else j)], r * 0.55, 3, color, "steel")


def crane(t, name, x, z, high, tip, color):
    bar(t, "cranes", (3.0, high - D, 3.0), (x, (high + D) / 2, z), color, age=0.30)
    t.solid("cranes", (3.0, high - D, 3.0), (x, (high + D) / 2, z))
    for y in np.arange(D + 3.5, high - 2, 4.0):
        bar(t, "cranes", (3.16, 0.22, 3.16), (x, y, z), tuple(q * 0.8 for q in color), age=0.36)
    rungs(t, "cranes", x + 0.6, z + 1.52, D + 0.3, high - 2)
    sign(t, "cranes", "door_b", (x - 0.4, D + 1.05, z + 1.53), (1, 0, 0), h=2.0, back=0.02)
    a, b = V(x, high + 1.4, z), V(tip)
    d = unit(V(b[0] - a[0], 0, b[2] - a[2]))
    m = Q.axes((0, 0, 0), d)
    # the house that turns: a cab with windows in front, a weight behind
    bar(t, "cranes", (5.6, 3.2, 3.6), V(x, high + 0.9, z) - d * 0.9, color, m, 0.28)
    bar(t, "cranes", (1.6, 2.4, 3.9), V(x, high + 0.7, z) - d * 4.2, (0.30, 0.31, 0.32), m, 0.3)
    cab = V(x, high + 0.4, z) + d * 2.2 + m[:, 2] * 1.75
    bar(t, "cranes", (2.0, 2.4, 1.5), cab, CREAM, m, 0.2)
    window(t, "cranes", cab + d * 1.02 + UP * 0.25, m[:, 2] * -1, "b", 1.3, 1.3)
    window(t, "cranes", cab + m[:, 2] * 0.77 + UP * 0.25, d, "b", 1.6, 1.3)
    mast = V(x, high + 2.4, z) - d * 1.6
    peak = mast + UP * 6.0
    for s in (-1, 1):
        rod(t, "cranes", [mast + m[:, 2] * s * 1.3, peak + m[:, 2] * s * 0.25], 0.10, 4, color, "steel")
        rod(t, "cranes", [V(x, high + 2.0, z) - d * 4.6 + m[:, 2] * s * 1.2, peak], 0.05, 3, DARK)
        rod(t, "cranes", [peak, b - unit(b - a) * 1.0 + m[:, 2] * s * 0.3], 0.035, 3, DARK)
    lattice(t, "cranes", a + d * 1.8, b, 2.1, 0.7, max(6, round(np.linalg.norm(b - a) / 2.2)), color, 0.075)
    Q.lantern(t, "cranes", b + UP * 0.6, (1.0, 0.24, 0.16), 0.24, 0)
    t.extra.setdefault("cranes", {})[name] = {"tip": [round(float(q), 3) for q in b]}


def crane_row(t):
    crane(t, "One", -76.0, 6.0, 30.0, (-76.0, 38.0, 18.6), YELLOW)
    crane(t, "Two", -28.0, -7.0, 34.0, (-6.0, 45.0, 6.0), (0.84, 0.34, 0.18))
    tip = V(-6.0, 44.4, 6.0)   # what hangs from the second one: a net full of somebody's furniture
    rod(t, "cranes", [tip, tip - UP * 15.0], 0.03, 3, DARK)
    bar(t, "cranes", (0.5, 0.8, 0.3), tip - UP * 15.2, YELLOW)
    Q.crate(t, "cranes", tip - UP * 18.4, (2.2, 1.3, 1.6), 24, (0.86, 0.66, 0.46))
    for s in (-1, 1):
        for q in (-1, 1):
            rod(t, "cranes", [tip - UP * 15.6, tip - UP * 17.1 + V(s * 1.0, 0, q * 0.8)], 0.02, 3, DARK)
    # Tug's shed, open at the front
    home(t, "yard", -67.0, -54.8, -9.5, -5.0, D, ORANGE, holes=[(-66.4, -55.4, 0.03, 2.3)], inside=(0.60, 0.58, 0.52))
    sign(t, "yard", "tug", (-61.0, D + 3.35, -4.9), (1, 0, 0), h=1.5, glow=0.35)
    for x in (-63.3, -58.7):
        beam(t, "yard", (x, D + 2.5, -5.0), (x, D + 3.9, -5.0), 0.08, 0.08)
    Q.awning(t, "yard", (-66.8, D + 2.52, -5.0), (-55.0, D + 2.52, -5.0), (0, 0, 1), 0.18, [(0.30, 0.42, 0.48), (0.88, 0.62, 0.20)], 2.2, 0.05, 13, posts=2.27)
    Q.table(t, "yard", (-61.0, D + 0.03, -8.6), (3.0, 0.9, 0.8), 0, (0.62, 0.50, 0.40), solid=False); t.solid("yard", (3.0, 0.9, 0.8), (-61.0, D + 0.45, -8.6))
    t.spot("Tug", (-61.0, D, -3.6), 180)
    Q.shelf(t, "yard", (-65.2, D + 0.04, -9.1), 0, 2.2, 1.9); Q.shelf(t, "yard", (-57.0, D + 0.04, -9.1), 0, 2.2, 1.9)
    for i in range(9):   # tools on the wall
        x = -62.4 + 0.35 * i
        rod(t, "yard", [(x, D + 1.35, -9.36), (x, D + 1.35 + rng.uniform(0.25, 0.5), -9.36)], 0.018, 4, rng.choice([STEEL, (0.70, 0.30, 0.20), YELLOW]))
        bar(t, "yard", (rng.uniform(0.06, 0.16), 0.07, 0.03), (x, D + 1.86, -9.36), STEEL)
    for x in (-63.5, -58.5):
        Q.lantern(t, "yard", (x, D + 2.12, -6.6), WARM, 0.14, 1.1, 8.0, 0.4)
    # an engine on blocks, gas bottles, tyres, scrap in a bin
    bar(t, "yard", (1.3, 0.7, 0.7), (-64.4, D + 0.55, -6.6), (0.28, 0.36, 0.34), age=0.4)
    for i in range(4):
        t.part("yard", "steel").lathe([(0.12, 0), (0.12, 0.28), (0.05, 0.34)], 7, None, (-64.85 + 0.3 * i, D + 0.88, -6.6), RUST)
    t.solid("yard", (1.4, 1.2, 0.8), (-64.4, D + 0.6, -6.6))
    for i, c in enumerate((RED, BLUE, (0.80, 0.80, 0.76))):
        t.part("yard", "steel").lathe([(0.13, 0), (0.13, 1.15), (0.05, 1.32), (0.05, 1.45)], 8, None, (-53.9 + 0.32 * i, D, -5.6), c)
    t.solid("yard", (1.0, 1.4, 0.4), (-53.6, D + 0.7, -5.6))
    for i in range(4):
        Q.tyre(t, "yard", (-68.4, D + 0.12 + 0.24 * i, -4.6), "y", 0.5 - 0.03 * i)
    t.solid("yard", (1.0, 1.0, 1.0), (-68.4, D + 0.5, -4.6))
    Q.tyre(t, "yard", (-67.4, D + 0.48, -4.6), "x", 0.48)
    bar(t, "yard", (3.4, 1.2, 1.8), (-72.0, D + 0.6, 0.2), (0.40, 0.44, 0.42), age=0.5, ridged=True); t.solid("yard", (3.4, 1.6, 1.8), (-72.0, D + 0.8, 0.2))
    for i in range(16):
        a = V(-72.0 + rng.uniform(-1.4, 1.4), D + 1.15, 0.2 + rng.uniform(-0.7, 0.7))
        d = unit(V(rng.uniform(-1, 1), rng.uniform(0.2, 1), rng.uniform(-1, 1)))
        bar(t, "yard", (rng.uniform(0.5, 1.6), rng.uniform(0.05, 0.3), rng.uniform(0.04, 0.4)), a + d * 0.3, rng.choice(CONTAINERS), Q.axes((0, 0, 0), d), 0.5)
    for x, n, k in ((-66.6, 2, 3), (-54.2, 3, 5), (-41.8, 2, 0)):
        for i in range(n):
            container(t, "yard", x, L[3 + i], -14.4, CONTAINERS[(k + i) % 8], doors=1)
            container(t, "yard", x + 0.3, L[3 + i], -11.9, CONTAINERS[(k + i + 3) % 8], doors=1, skip="" if i == n - 1 else "-z", logo=[None, "ombo", "tidebox", "kelpway"][(k + i) % 4])
    boat(t, -48.0, 1.5)
    edge_z = 15.85
    for a, b in ((-86.8, -77.7), (-74.3, -41.3), (-39.3, 45.6)):
        rail(t, "yard", [(a, D, edge_z), (b, D, edge_z)], color=(0.82, 0.80, 0.72), gap=2.0)
    rail(t, "yard", [(-86.8, D, -edge_z), (-72.6, D, -edge_z)])
    floor(t, "yard", -77.7, -74.3, 15.9, 17.0, D, 0.15, "steel", STEEL)   # the platform of the lift
    # hatch covers and vents, so the deck isn't a parade ground
    for x, z, w, d in ((-66.0, 8.0, 9.0, 6.5), (-34.0, 6.0, 7.0, 7.0)):
        bar(t, "yard", (w, 0.42, d), (x, D + 0.21, z), (0.42, 0.46, 0.44), age=0.36)
        for k in range(3):
            bar(t, "yard", (w + 0.1, 0.10, 0.14), (x, D + 0.44, z + (k - 1) * d * 0.36), (0.36, 0.40, 0.38))
        t.solid("yard", (w, 0.44, d), (x, D + 0.22, z))
    for x, z in ((-59.5, 12.8), (-44.5, 11.6), (-78.4, -3.0)):
        t.part("yard", "steel").lathe([(0.26, 0), (0.26, 1.3), (0.52, 1.5), (0.52, 1.62), (0.02, 1.80)], 10, None, (x, D, z), CREAM)
        t.solid("yard", (0.6, 1.7, 0.6), (x, D + 0.85, z))
    for x, z, a in ((-70.2, 14.9, (0, -0.9)), (-52.0, 14.9, (0, -0.9)), (-32.0, 14.9, (0, -0.9)), (-46.0, -4.4, (-0.8, 0)), (-69.6, -3.4, (0.8, 0)), (-82.0, 3.4, (0.8, 0))):
        lamp_post(t, "yard", x, z, D, 3.6, a, foot=False)
    for i, (x, z, turn) in enumerate(((-57.6, 15.0, 180), (-65.0, 14.9, 180), (-51.2, -8.6, 90), (-45.6, 14.9, 180))):
        goods(t, "yard", x, z, turn, D, i)


def boat(t, x, z):
    """Somebody's boat on trestles, with half its new paint on."""
    y = D + 0.75
    n, k = 9, 5
    P = np.zeros((n + 1, 2 * k + 1, 3))
    for i in range(n + 1):
        u = i / n
        w = 1.0 * math.sin(math.pi * min(0.5, 0.16 + 0.62 * (1 - u))) if u > 0.35 else 1.0 * (0.86 + 0.14 * u / 0.35)
        w = max(1.0 * (1 - max(0, (u - 0.35) / 0.65) ** 2.2), 0.02) * (0.86 + 0.14 * min(1, u / 0.35))
        for j in range(2 * k + 1):
            a = (j / k - 1)
            P[i, j] = (x - 3 + 6.0 * u + 0.35 * (1 - abs(a)) * -u, y + 1.05 * abs(a) ** 2.0 + 0.45 * max(0, u - 0.5) ** 2 * 4 * abs(a), z + w * np.sign(a) * abs(a) ** 0.62)
    uv = np.array([[(i * 0.6, j * 0.3) for j in range(2 * k + 1)] for i in range(n + 1)])
    p = t.part("yard", "wood")
    p.grid(P, uv, (0.90, 0.86, 0.78), up=(0, 1, 0))
    t.part("yard", "steel").look(age=0.12).grid(P * [1, 1, 1.02] + [0, -0.03, z * -0.02], uv, (0.24, 0.52, 0.56), up=(0, -1, 0))
    t.part("yard", "steel").look(age=0.22)
    for j in (0, 2 * k):
        rod(t, "yard", [P[i, j] + (0, 0.02, 0) for i in range(n + 1)], 0.05, 5, (0.80, 0.30, 0.20))
    for i in (2, 4, 6):
        beam(t, "yard", P[i, 0] + (0, -0.12, 0), P[i, 2 * k] + (0, -0.12, 0), 0.22, 0.04)
    for dx in (-1.8, 1.6):
        for s in (-1, 1):
            beam(t, "yard", (x + dx, D, z + s * 0.95), (x + dx, y + 0.35, z + s * 0.45), 0.10, 0.10)
        beam(t, "yard", (x + dx, D + 0.7, z - 0.8), (x + dx, D + 0.7, z + 0.8), 0.12, 0.12)
    t.solid("yard", (6.0, 1.1, 2.0), (x, D + 1.3, z))
    Q.tub(t, "yard", (x + 0.6, D, z + 1.5), 0.17, 0.26, (0.70, 0.70, 0.66), (0.24, 0.52, 0.56))


def room(t, x0, x1, z0, y, kind):
    """What somebody keeps in a container they live in. The door and the windows are at z0 + 2.44."""
    a = "rooms"
    # a bed at the far end, a table, a shelf, a rug, and a lamp that is on after dark
    beam(t, a, (x1 - 1.95, y + 0.36, z0 + 0.62), (x1 - 0.12, y + 0.36, z0 + 0.62), 0.92, 0.10, (0.80, 0.70, 0.60))
    c = [TARPS[0], TARPS[2], TARPS[1]][kind]
    t.part(a, "fabric").box((1.80, 0.16, 0.90), (x1 - 1.04, y + 0.48, z0 + 0.62), uv=0.7, color=(0.88, 0.84, 0.74))
    t.part(a, "fabric").box((1.20, 0.18, 0.96), (x1 - 1.36, y + 0.50, z0 + 0.62), uv=0.7, color=c)
    t.part(a, "fabric").box((0.40, 0.14, 0.62), (x1 - 0.40, y + 0.62, z0 + 0.62), uv=0.7, color=(0.94, 0.92, 0.84))
    t.solid(a, (1.9, 0.6, 0.95), (x1 - 1.05, y + 0.3, z0 + 0.62))
    Q.table(t, a, (x0 + 5.2, y + 0.03, z0 + 0.55), (1.3, 0.74, 0.62), 0, solid=True)
    Q.stool(t, a, (x0 + 5.0, y + 0.03, z0 + 1.15))
    Q.shelf(t, a, (x0 + 7.6, y + 0.03, z0 + 0.32), 0, 1.7, 1.8)
    t.part(a, "fabric").box((2.4, 0.015, 1.4), (x0 + 4.6, y + 0.045, z0 + 1.35), uv=0.7, color=[(0.70, 0.30, 0.24), (0.24, 0.42, 0.46), (0.82, 0.62, 0.30)][kind])
    sign(t, a, ["post_b", "chart", "chart"][kind], (x0 + 5.2, y + 1.62, z0 + 0.12), (1, 0, 0), h=0.62, back=0.02)
    Q.lantern(t, a, (x0 + 4.7, y + 1.95, z0 + 1.0), WARM, 0.13, 1.4, 7.0, 0.55)
    Q.lantern(t, a, (x1 - 1.4, y + 2.0, z0 + 0.9), WARM, 0.09, 0.7, 5.0, 0.5)
    Q.plant(t, a, (x0 + 5.6, y + 0.77, z0 + 0.5), 0.16, leaves=7)
    if kind == 2:   # Pip draws the maps
        for i in range(4):
            sign(t, a, "chart", (x0 + 1.0 + 0.0 * i, y + 0.9 + 0.36 * i, z0 + 0.12), (1, 0, rng.uniform(-0.05, 0.05)), h=0.34, back=0)
        for i in range(5):
            rod(t, a, [(x0 + 0.5 + 0.13 * i, y + 0.03, z0 + 0.4), (x0 + 0.5 + 0.13 * i, y + rng.uniform(0.7, 1.0), z0 + 0.32)], 0.04, 6, (0.90, 0.84, 0.68))


TALLEST = [[4, 5, 4, 6, 5], [5, 6, 6, 5, 5], [6, 5, 7, 6, 4], [5, 4, 5, 4, 3], [4, 5, 3, 4, 2]]
FORE = lambda i, j: [5, 4, 3][i] + (j * 7 + i * 3) % 3 - 1


def heap_of(t):
    """Every container of the great heap: x, floor, z, colour and the sides that others hide."""
    for i, x in enumerate((-18.0, -5.6, 7.0, 19.4, 31.8)):
        for j, z in enumerate((-13.0, -10.4, -7.8, -5.2, -2.6)):
            for k in range(TALLEST[i][j]):
                skip = ("+z" if j < 4 and k < TALLEST[i][j + 1] else "") + ("-z" if j > 0 and k < TALLEST[i][j - 1] else "") + ("+x" if i < 4 and k < TALLEST[i + 1][j] else "") + ("-x" if i > 0 and k < TALLEST[i - 1][j] else "")
                yield x, L[3 + k], z, CONTAINERS[(i * 3 + j * 5 + k * 7) % 8], skip + ("+y" if k < TALLEST[i][j] - 1 else "")
    for i, x in enumerate((52.4, 65.0, 77.4)):
        cnt = [11, 9, 5][i]
        for j in range(cnt):
            for k in range(FORE(i, j)):
                skip = ("+z" if j < cnt - 1 and k < FORE(i, j + 1) else "") + ("-z" if j > 0 and k < FORE(i, j - 1) else "")
                yield x, L[3 + k], (j - (cnt - 1) / 2) * 2.6, CONTAINERS[(i * 3 + j * 5 + k * 7 + 2) % 8], skip + ("+y" if k < FORE(i, j) - 1 else "")


def heap(t):
    """The great heap behind the homes and at the bow. Nobody has moved these for twenty years, and some have moved by themselves."""
    for n, (x, y, z, c, skip) in enumerate(heap_of(t)):
        last = "+y" not in skip
        logo = rng.choice([None, None, None, "ombo", "tidebox", "kelpway"]) if "+z" not in skip else None
        if last and n % 9 == 4 and x < 40:
            Q.container(t, "heap", x + rng.uniform(-0.8, 0.8), y, z, c, m=rot("y", rng.uniform(-9, 9)), solid=False, doors=1)
        else:
            container(t, "heap", x + rng.uniform(-0.12, 0.12), y, z, c, solid=False, skip=skip.replace("+y", ""), roof=last, frame="+z" not in skip or last, doors=1 if x < 40 else -1, logo=logo)
    for i, x in enumerate((-18.0, -5.6, 7.0, 19.4, 31.8)):
        for j, z in enumerate((-13.0, -10.4, -7.8, -5.2, -2.6)):
            t.solid("heap", (LONG, H * TALLEST[i][j], 2.6), (x, D + H * TALLEST[i][j] / 2, z))
    for i, x in enumerate((52.4, 65.0, 77.4)):
        cnt = [11, 9, 5][i]
        for j in range(cnt):
            t.solid("heap", (LONG, H * FORE(i, j), 2.6), (x, D + H * FORE(i, j) / 2, (j - (cnt - 1) / 2) * 2.6))


SHADE = [[TEAL, MUSTARD, RED, BLUE], [RED, CREAM, GREEN, ORANGE], [MUSTARD, BLUE, TEAL, GREY]]


def stacks(t):
    z0, z1 = 2.2, 4.64
    bays = [(-24.0, -11.8), (-11.6, 0.6), (0.8, 13.0)]
    tall = [4, 4, 3]
    n = 0
    for b, (x0, x1) in enumerate(bays):
        for k in range(tall[b]):
            c = SHADE[b][k]
            y = L[3 + k]
            holes = [(x0 + 1.4, x0 + 2.35, 0.03, 2.1), (x0 + 4.0, x0 + 5.6, 0.95, 1.95), (x0 + 8.0, x0 + 9.6, 0.95, 1.95)]
            if (b, k) in ((0, 0), (1, 1), (2, 2)):
                home(t, "stacks", x0, x1, z0, z1, y, c, holes)
                room(t, x0, x1, z0, y, [0, 1, 2][n % 3])
                n += 1
                for h in holes[1:]:   # half curtains
                    for s in (0, 1):
                        xx = h[0] + 0.18 if s == 0 else h[1] - 0.18
                        t.part("stacks", "fabric").quad((xx - 0.17, y + 1.0, z1 - 0.12), (xx + 0.17, y + 1.0, z1 - 0.12), (xx + 0.17, y + 1.95, z1 - 0.12), (xx - 0.17, y + 1.95, z1 - 0.12), uv=((0, 0), (0.3, 0), (0.3, 0.8), (0, 0.8)), color=(0.90, 0.68, 0.34))
                # the door stands open
                m = turned_door(t, x0 + 1.4, y, z1, c)
            else:
                container(t, "stacks", (x0 + x1) / 2, y, (z0 + z1) / 2, c, doors=0, logo=None)
                sign(t, "stacks", ["door_a", "door_b"][k % 2], (x0 + 1.9, y + 1.04, z1 + 0.0), (1, 0, 0), h=2.04, back=0.02)
                for j, xx in enumerate((x0 + 4.8, x0 + 8.8)):
                    window(t, "stacks", (xx, y + 1.45, z1 + 0.01), (1, 0, 0), "abd"[(b + k + j) % 3], glow=[0.9, 0.0, 0.8, 0.9][(b * 2 + k + j) % 4])
                    if (k + j) % 2 == 0:
                        beam(t, "stacks", (xx - 0.7, y + 0.90, z1 + 0.14), (xx + 0.7, y + 0.90, z1 + 0.14), 0.24, 0.18, (0.70, 0.50, 0.38))
                        for q in (-0.45, 0, 0.45):
                            Q.plant(t, "stacks", (xx + q, y + 0.96, z1 + 0.14), 0.26, None, leaves=8, kind=rng.choice(["bush", "trailing"]), flowers=rng.choice([(0.92, 0.36, 0.30), (0.96, 0.80, 0.40), None]))
            if k < 3:
                Q.awning(t, "stacks", (x0 + 1.0, y + 2.42, z1 + 0.02), (x0 + 2.9, y + 2.42, z1 + 0.02), (0, 0, 1), 0.34, [TARPS[(b * 2 + k * 3) % 8], CREAM], 0.95, 0.03, 5)
                Q.lantern(t, "stacks", (x0 + 2.75, y + 1.95, z1 + 0.22), WARM, 0.11, 0.9, 6.0)
    for k, a, c in ((4, -24.0, 13.0), (5, -11.6, 13.0)):  # catwalks
        floor(t, "stacks", a, c, z1, 6.1, L[k], 0.12, "planks", (0.92, 0.84, 0.74), "x")
    S = (0.86, 0.60, 0.22)
    stairs(t, "stacks", (-22.4, D, 7.1), (-19.0, L[4], 7.1), 1.5, S)
    floor(t, "stacks", -19.0, -17.4, 6.1, 7.9, L[4], 0.12, "planks", (0.92, 0.84, 0.74))
    R = lambda pts, kind="pipe", color=S: rail(t, "stacks", pts, kind=kind, color=color)
    R([(-24.0, L[4], 4.7), (-24.0, L[4], 6.1), (-19.0, L[4], 6.1)], "sheet")
    R([(-19.0, L[4], 7.9), (-17.4, L[4], 7.9), (-17.4, L[4], 6.1), (-14.7, L[4], 6.1)])
    stairs(t, "stacks", (-5.8, L[4], 6.9), (-2.4, L[5], 6.9), 1.5, S)
    floor(t, "stacks", -7.4, -5.8, 6.1, 7.7, L[4], 0.12, "planks", (0.92, 0.84, 0.74))
    floor(t, "stacks", -2.4, -0.8, 6.1, 7.7, L[5], 0.12, "planks", (0.92, 0.84, 0.74))
    R([(-13.3, L[4], 6.1), (-7.4, L[4], 6.1), (-7.4, L[4], 7.7), (-5.8, L[4], 7.7)])
    R([(-5.8, L[4], 6.1), (13.0, L[4], 6.1), (13.0, L[4], 4.7)], "sheet")
    R([(-11.6, L[5], 4.7), (-11.6, L[5], 6.1), (-2.4, L[5], 6.1)], "wood")
    R([(-2.4, L[5], 7.7), (-0.8, L[5], 7.7), (-0.8, L[5], 6.1), (13.0, L[5], 6.1), (13.0, L[5], 4.7)], "sheet")
    for x in (-24, -17.4, -11.6, -7.4, -0.8, 6.0, 13.0):
        h = L[5] if x > -12 else L[4]
        bar(t, "stacks", (0.12, h - D, 0.12), (x, (D + h) / 2, 6.1), STEEL)
    # over the street to the low row
    floor(t, "stacks", -14.7, -13.3, 6.1, 10.5, L[4], 0.12, "planks", (0.92, 0.84, 0.74), "z")
    R([(-14.7, L[4], 6.1), (-14.7, L[4], 10.5)], "rope")
    R([(-13.3, L[4], 6.1), (-13.3, L[4], 10.5)], "rope")
    for b, (x0, x1) in enumerate(bays):
        c = [ORANGE, GREEN, BLUE][b]
        container(t, "stacks", (x0 + x1) / 2, D, 11.72, c, doors=0)
        for s, zz in ((1, 12.94), (-1, 10.50)):
            r = V(s, 0, 0)
            o = V((x0 + x1) / 2, D, zz)
            sign(t, "stacks", ["door_b", "door_a"][b % 2], o + r * -3.6 + UP * 1.04, r, h=2.04, back=0.02)
            window(t, "stacks", o + r * 0.2 + UP * 1.45, r, "abd"[(b + (s > 0)) % 3]); window(t, "stacks", o + r * 3.6 + UP * 1.45, r, "dab"[(b + (s > 0)) % 3])
            Q.awning(t, "stacks", o + r * -4.7 + UP * 2.45, o + r * -2.5 + UP * 2.45, (0, 0, s), 0.36, [TARPS[(b * 3 + (s > 0)) % 8], CREAM], 1.1, 0.04, 5)
            Q.lantern(t, "stacks", o + r * -2.6 + UP * 1.95 + V(0, 0, s * 0.24), WARM, 0.11, 0.9, 6.0)
            Q.plant(t, "stacks", o + r * -2.3 + V(0, 0, s * 0.35), 0.42, kind=rng.choice(["tall", "bush"]))
            Q.plant(t, "stacks", o + r * 1.9 + V(0, 0, s * 0.32), 0.36, (0.24, 0.42, 0.56), flowers=(0.95, 0.70, 0.36))
    R([(-24.0, L[4], 10.5), (-24.0, L[4], 12.9), (13.0, L[4], 12.9), (13.0, L[4], 10.5), (-13.3, L[4], 10.5)], "rope")
    R([(-14.7, L[4], 10.5), (-24.0, L[4], 10.5)], "rope")
    sign(t, "stacks", "stacks", (-24.03, D + 3.25, 11.72), (0, 0, 1), h=1.0, glow=0.35)
    # Pip's lookout, on the roof
    ladder(t, "stacks", "Lookout", (10.4, L[5], 4.98), L[6] - L[5], 0)
    R([(9.9, L[6], 4.6), (0.9, L[6], 4.6), (0.9, L[6], 2.3), (12.9, L[6], 2.3), (12.9, L[6], 4.6), (10.9, L[6], 4.6)], "wood")
    sign(t, "stacks", "maps", (4.9, L[5] + 2.98, 4.75), (1, 0, 0), h=0.86, glow=0.35)
    t.part("stacks", "scuffed").lathe([(0.05, 0), (0.05, 1.15)], 6, None, (11.8, L[6], 3.0), DARK)   # a telescope and a mast with flags
    rod(t, "stacks", [(11.4, L[6] + 1.35, 3.3), (12.4, L[6] + 1.08, 2.6)], 0.06, 7, (0.72, 0.56, 0.26))
    Q.flag(t, "stacks", (1.4, L[6], 2.7), 8.5, "flag_a", (-1, 0, 0.35), 2.8)
    Q.flag(t, "stacks", (1.4, L[6], 2.7), 6.4, "flag_c", (-1, 0, 0.35), 2.2)
    Q.bunting(t, "stacks", (1.4, L[6] + 6.2, 2.7), (12.6, L[6] + 1.4, 4.4), 0.8)
    # on the roofs: water, sun and washing
    for x, y, c in ((-20.6, L[7], (0.24, 0.46, 0.52)), (-8.6, L[7], (0.70, 0.36, 0.22))):
        Q.tank(t, "stacks", (x, y, 3.4), 0.95, 2.0, 0.7, c)
    for x in (-17.6, -15.8, -14.0):
        Q.solar(t, "stacks", (x, L[7] + 0.62, 3.5), 0, 32, 1.6, 1.05)
    for x in (-5.4, -3.6):
        Q.solar(t, "stacks", (x, L[7] + 0.62, 3.5), 0, 32, 1.6, 1.05)
    Q.dish(t, "stacks", (-0.4, L[7] + 0.9, 3.8), (-0.6, 0.5, 0.7), 0.6)
    Q.mast(t, "stacks", (-12.4, L[7], 2.8), 5.0, 3)
    for y, a, b, names in ((L[4] + 2.2, (-23.6, 6.0), (-23.4, 10.6), ["shirt_red", "sock_a", "johns", "towel"]), (L[4] + 2.3, (-10.2, 6.1), (-10.0, 10.5), ["quilt", "shirt_blue"]), (L[5] + 1.7, (-9.4, 6.0), (-9.0, 12.6), ["dress", "towel", "shirt_red", "sock_b"]),
                           (L[4] + 2.3, (3.0, 6.1), (3.4, 10.5), ["towel", "johns", "shirt_red"]), (L[4] + 2.3, (9.0, 6.1), (9.2, 10.5), ["quilt", "dress"]), (L[6] + 0.9, (-11.0, 4.6), (-2.0, 4.6), ["johns", "shirt_blue", "quilt", "towel", "dress"])):
        Q.washing(t, "stacks", (a[0], y, a[1]), (b[0], y - 0.1, b[1]), 0.22, names)
        if b[1] > 7:
            beam(t, "stacks", (b[0], L[4], 10.6 if b[1] < 12 else 12.7), (b[0], y + 0.05, b[1]), 0.07, 0.07)
    for x in (-18.0, -6.0, 6.0):   # lanterns over the street
        Q.bulbs(t, "stacks", (x, L[4] - 0.25, 6.1), (x + 1.0, L[4] - 0.25, 10.5), 0.35, 6)
        Q.lantern(t, "stacks", (x + 0.5, D + 2.0, 8.3), [(1.0, 0.44, 0.22), WARM, (1.0, 0.60, 0.44)][int(x / 6) % 3], 0.18, 1.0, 8.0, 0.35)
    for i, (x, z, turn) in enumerate(((-16.6, 5.0, 0), (-1.4, 5.1, 0), (9.6, 5.0, 0), (7.4, 10.0, 180), (-20.8, 10.05, 180))):
        goods(t, "stacks", x, z, turn, D, i, solid=True)
    Q.cat(t, "stacks", (4.6, L[4] + 0.02, 11.4), -30)
    Q.table(t, "stacks", (-8.6, L[4] + 0.02, 11.6), (1.0, 0.72, 0.8), 0, cloth=TARPS[2]); Q.stool(t, "stacks", (-7.7, L[4] + 0.02, 11.7)); Q.stool(t, "stacks", (-9.5, L[4] + 0.02, 11.5))
    # and the great heap of them behind. Nobody has moved these for twenty years, and some have moved by themselves
    heap(t)
    # some have gone: one leans on its neighbours, one hangs over the side, one slid down and lies half in the sea
    lean = rot("x", -14)
    Q.container(t, "heap", 19.4, D + 7.9, -0.2, RED, m=rot("z", 5) @ rot("x", 11), solid=False, doors=-1, logo="ombo", age=0.4)
    m = rot("y", 72) @ rot("z", 0)
    Q.container(t, "heap", 41.4, D + 0.04, 13.8, MUSTARD, m=rot("y", -64), solid=False, doors=1, logo="tidebox", age=0.36)
    t.solid("heap", (LONG, H, WIDE), (41.4, D + H / 2, 13.8), rot("y", -64))
    slid(t, V(20.4, 0, 19.8), -12.0, 27.0, BLUE)


def turned_door(t, x, y, z, color):
    """A house door that stands open against the wall beside it."""
    sign(t, "stacks", "door_a", (x - 0.50, y + 1.06, z + 0.10), (1, 0, 0), h=2.0, w=0.92, back=0.05)


def slid(t, at, turn, dip, color):
    """A container that came down the side of the ship and stayed: one end on the plates, the other in the water. Someone put a door in it."""
    m = rot("y", turn) @ rot("z", dip)
    o = V(at) + V(0, 0.4, 0)
    Q.container(t, "heap", o[0], o[1], o[2], color, m=m, solid=False, doors=-1, logo="kelpway", age=0.46)
    t.solid("heap", (LONG, H, WIDE), o + m @ V(0, H / 2, 0), m)
    for k in range(4):
        q = o + m @ V(-1.0 + 1.6 * k, H, 0)
        Q.plant(t, "heap", q, 0.7, None, leaves=10, kind=["bush", "trailing"][k % 2])


# ---------------------------------------------------------------- the garden

def bed(t, x, z, color, crop):
    y = D
    bar(t, "garden", (LONG, 1.0, 0.08), (x, y + 0.5, z + WIDE / 2 - 0.04), color, ridged=True); bar(t, "garden", (LONG, 1.0, 0.08), (x, y + 0.5, z - WIDE / 2 + 0.04), color, rot("y", 180), ridged=True)
    for s in (-1, 1):
        bar(t, "garden", (0.08, 1.0, WIDE), (x + s * (LONG / 2 - 0.04), y + 0.5, z), color)
    for s in (-1, 1):
        beam(t, "garden", (x - LONG / 2, y + 1.02, z + s * (WIDE / 2 - 0.05)), (x + LONG / 2, y + 1.02, z + s * (WIDE / 2 - 0.05)), 0.16, 0.05)
    t.part("garden", "scuffed").box((LONG - 0.2, 0.06, WIDE - 0.2), (x, y + 0.93, z), uv=0.8, color=(0.30, 0.21, 0.14))
    t.solid("garden", (LONG, 1.0, WIDE), (x, y + 0.5, z))
    if crop:
        globals()["crop"](t, "garden", x, z, crop)
    else:   # only just sown
        for i in range(14):
            for j in range(3):
                if rng.random() < 0.7:
                    Q.plant(t, "garden", (x - 5.5 + 0.85 * i, y + 0.95, z - 0.75 + 0.75 * j), rng.uniform(0.12, 0.20), None, leaf=(0.46, 0.66, 0.30), leaves=5)


def crop(t, area, x, z, crop):
    """What grows in a bed."""
    top = D + 0.95
    if crop == "greens":
        for i in range(15):
            for j in range(3):
                Q.plant(t, area, (x - 5.6 + 0.8 * i, top, z - 0.75 + 0.75 * j), rng.uniform(0.34, 0.48), None, leaf=[(0.38, 0.62, 0.26), (0.26, 0.50, 0.26), (0.52, 0.64, 0.30)][j], leaves=9)
    elif crop == "tall":
        for i in range(18):
            for j in range(2):
                Q.plant(t, area, (x - 5.7 + 0.67 * i, top, z - 0.55 + 1.1 * j), rng.uniform(0.58, 0.82), None, kind="tall", leaves=10, leaf=(0.40, 0.58, 0.24), flowers=(0.94, 0.78, 0.30) if i % 3 == 0 else None)
    elif crop == "poles":
        for i in range(7):
            q = V(x - 5.2 + 1.72 * i, top, z)
            for a in range(3):
                b = a * 2.1
                rod(t, area, [q + V(math.cos(b) * 0.5, 0, math.sin(b) * 0.5), q + UP * 2.1], 0.018, 3, (0.72, 0.58, 0.38))
            for k in range(4):
                Q.plant(t, area, q + V(rng.uniform(-0.2, 0.2), 0.1 + 0.45 * k, rng.uniform(-0.2, 0.2)), 0.46 - 0.05 * k, None, leaves=9, flowers=(0.88, 0.24, 0.16) if k % 2 else None)
    else:
        for i in range(12):
            Q.plant(t, area, (x - 5.4 + rng.uniform(-0.1, 0.1) + 0.98 * i, top, z + rng.uniform(-0.5, 0.5)), rng.uniform(0.5, 0.8), None, leaves=12, flowers=rng.choice([(0.94, 0.44, 0.28), (0.96, 0.82, 0.40), (0.80, 0.44, 0.66), (0.92, 0.90, 0.82)]))


def garden(t):
    for (x, z), c, crop in zip(((23.0, 11.0), (37.4, 11.0), (23.0, 6.4), (37.4, 6.4)), (GREEN, TEAL, MUSTARD, GREEN), ("flowers", "", "", "")):
        bed(t, x, z, c, crop)
    for x, z, k in ((23.0, 1.8, 0), (37.4, 1.8, 3)):
        container(t, "garden", x, D, z, CONTAINERS[k], doors=0)
        for q in np.arange(x - 5.5, x + 6, 1.4):
            Q.plant(t, "garden", (q, D + H - 0.05, z + 1.24), 0.62, None, leaves=11, kind="trailing", leaf=(0.32, 0.56, 0.26))
    # a glasshouse made of old windows over the path, bananas, water butts and a man of straw
    for x in (28.9, 31.5):
        beam(t, "garden", (x, D, 12.6), (x, D + 2.7, 12.6), 0.10, 0.10); beam(t, "garden", (x, D, 5.0), (x, D + 2.7, 5.0), 0.10, 0.10)
        beam(t, "garden", (x, D + 2.7, 12.6), (x, D + 2.7, 5.0), 0.08, 0.10)
    for z in np.arange(5.4, 12.6, 0.9):
        beam(t, "garden", (28.7, D + 2.78, z), (31.7, D + 2.78, z), 0.05, 0.07)
        Q.plant(t, "garden", (30.2 + rng.uniform(-1, 1), D + 2.80, z), 0.55, None, leaves=11, kind="trailing", flowers=(0.72, 0.40, 0.70) if rng.random() < 0.5 else None)
    sign(t, "garden", "garden", (30.2, D + 3.15, 12.68), (1, 0, 0), h=0.95, glow=0.3)
    for z in (6.4, 11.2):
        Q.lantern(t, "garden", (30.2, D + 2.35, z), WARM, 0.13, 1.0, 7.5, 0.35)
    for x, z in ((17.4, 13.9), (43.2, 9.0), (16.2, 4.0)):
        Q.barrel(t, "garden", (x, D, z), (0.24, 0.40, 0.54), solid=True)
    for x, z in ((16.6, 8.0), (44.4, 5.2), (44.0, 12.0)):
        for k in range(2):
            Q.plant(t, "garden", (x + 0.4 * k, D, z + 0.3 * k), 1.35, (0.74, 0.38, 0.24) if k == 0 else None, kind="tall", leaves=9, leaf=(0.42, 0.64, 0.26))
        t.solid("garden", (0.9, 1.1, 0.9), (x, D + 0.55, z))
    q = V(34.0, D + 0.95, 11.6)
    beam(t, "garden", q, q + UP * 1.7, 0.06, 0.06); beam(t, "garden", q + V(-0.6, 1.25, 0), q + V(0.6, 1.25, 0), 0.05, 0.05)
    Q.hung(t, "garden", "shirt_red", [q + V(-0.6, 1.32, 0.05), q + V(0.6, 1.32, 0.05)], 0.5, 1.0, 0.85)
    t.part("garden", "fabric").lathe([(0.02, 1.42), (0.14, 1.50), (0.15, 1.66), (0.02, 1.78)], 8, None, q, (0.86, 0.74, 0.50))
    t.part("garden", "fabric").lathe([(0.32, 1.70), (0.15, 1.74), (0.12, 1.92), (0.01, 1.94)], 9, None, q, (0.80, 0.62, 0.32))
    rail(t, "garden", [(16.95, L[4], 3.0), (29.0, L[4], 3.0)], kind="rope")


# ---------------------------------------------------------------- the bridge

def office(t, y, x0, z0, z1):
    """What the harbour boss has gathered over the years."""
    a = "office"
    # the radio, on a table under the window that looks down on the berths
    Q.table(t, a, (-97.0, y, z1 - 0.50), (2.3, 0.78, 0.70), 0, (0.66, 0.46, 0.32))
    o = V(-97.5, y + 0.78, z1 - 0.42)
    t.part(a, "scuffed").box((0.62, 0.36, 0.34), o + UP * 0.18, uv=1.0, color=(0.26, 0.34, 0.32))
    t.part(a, "scuffed").box((0.54, 0.28, 0.01), o + V(0, 0.18, -0.175), uv=1.0, color=(0.70, 0.66, 0.54))
    for i, c in enumerate(((0.16, 0.16, 0.18), (0.70, 0.24, 0.18), (0.16, 0.16, 0.18))):
        t.part(a, "scuffed").lathe([(0.035, 0), (0.028, 0.03), (0.003, 0.032)], 8, rot("x", -90), o + V(-0.18 + 0.12 * i, 0.10, -0.18), c, caps=False)
    t.part(a, "lamp").look(flat=0.0).box((0.24, 0.08, 0.012), o + V(0.06, 0.24, -0.184), color=(1.0, 0.72, 0.34)); t.part(a, "lamp").look(flat=1.0)
    rod(t, a, [o + V(0.26, 0.36, 0.05), o + V(0.34, 1.1, 0.10)], 0.006, 3, STEEL)
    rod(t, a, [o + V(0.42, 0.02, -0.1), o + V(0.42, 0.24, -0.1)], 0.012, 5, DARK); t.part(a, "scuffed").lathe([(0.03, 0.22), (0.045, 0.27), (0.03, 0.33), (0.003, 0.34)], 7, None, o + V(0.42, 0, -0.1), (0.24, 0.24, 0.26), caps=False)
    for k in range(3):
        t.part(a, "scuffed").box((0.30, 0.03, 0.22), (-96.4 + 0.04 * k, y + 0.80 + 0.03 * k, z1 - 0.5), rot("y", 12 * k - 9), 1.0, [(0.66, 0.24, 0.20), (0.24, 0.40, 0.46), (0.86, 0.74, 0.44)][k])
    Q.lantern(t, a, (-96.15, y + 1.0, z1 - 0.42), WARM, 0.09, 0.7, 5.0)
    # a stove with a kettle on it, and mugs
    s = V(x0 + 0.75, y, z0 + 0.8)
    t.part(a, "steel").look(age=0.1).lathe([(0.20, 0.10), (0.30, 0.22), (0.32, 0.52), (0.24, 0.72), (0.28, 0.76), (0.003, 0.77)], 10, None, s, (0.20, 0.21, 0.23), caps=False); t.part(a, "steel").look(age=0.22)
    rod(t, a, [s + V(-0.12, 0.72, -0.1), s + V(-0.12, 2.8, -0.1)], 0.07, 7, (0.22, 0.22, 0.24))
    t.part(a, "lamp").look(flat=0.0).box((0.03, 0.14, 0.20), s + V(0.315, 0.38, 0), color=(1.0, 0.46, 0.14)); t.part(a, "lamp").look(flat=1.0)
    t.lamps.append((s + V(0.5, 0.4, 0), 0.5, 3.5)); t.solid(a, (0.7, 1.0, 0.7), s + UP * 0.5)
    t.part(a, "scuffed").lathe([(0.13, 0.78), (0.15, 0.86), (0.10, 0.98), (0.02, 1.01), (0.025, 1.04), (0.003, 1.05)], 9, None, s + V(0.03, 0, 0.04), (0.80, 0.30, 0.22), caps=False)
    rod(t, a, [s + V(0.15, 0.88, 0.04), s + V(0.26, 0.98, 0.04)], 0.018, 5, (0.80, 0.30, 0.22)); rod(t, a, [s + V(-0.06, 0.99, 0.04), s + V(0.03, 1.14, 0.04), s + V(0.12, 0.99, 0.04)], 0.01, 4, DARK)
    for i, c in enumerate(((0.88, 0.86, 0.78), (0.36, 0.56, 0.60), (0.86, 0.62, 0.28))):
        t.part(a, "scuffed").lathe([(0.04, 0), (0.042, 0.09), (0.034, 0.09), (0.03, 0.02)], 7, None, (-93.35 + 0.02 * i, y + 0.965, -0.5 + 0.2 * i), c, caps=False)
    # charts on every bit of wall, a row of hooks with a coat, and a glass on three legs that looks at the berths
    for z, w, kind in ((z0 + 1.3, 1.9, "chart"), (z1 - 1.2, 1.8, "chart")):
        sign(t, a, kind, (x0 + 0.10, y + 1.62, z), (0, 0, -1), w=w, back=0.03)
    for x, k in ((-94.4, "post_c"), (-93.4, "post_b"), (-95.3, "chart")):
        sign(t, a, k, (x, y + 1.75, z1 - 0.10), (-1, 0, 0), h=0.62, back=0.02)
        sign(t, a, k if k != "chart" else "post_a", (x - 0.2, y + 1.7, z0 + 0.10), (1, 0, 0), h=0.62, back=0.02)
    e = V(-95.0, y + 1.42, z1 - 1.25)
    for q in (0.4, 2.5, 4.6):
        rod(t, a, [e, (e[0] + 0.34 * math.cos(q), y, e[2] + 0.34 * math.sin(q))], 0.016, 4, (0.52, 0.36, 0.24))
    rod(t, a, [e + V(-0.1, 0.10, -0.42), e + V(0.02, 0.02, 0.10)], 0.035, 7, (0.78, 0.60, 0.28)); rod(t, a, [e + V(0.02, 0.02, 0.10), e + V(0.12, -0.05, 0.52)], 0.045, 7, (0.70, 0.52, 0.24), caps=True)
    Q.stool(t, a, (-96.9, y, z1 - 1.25), 0.46); Q.stool(t, a, (-95.9, y, -2.3), 0.46, TARPS[2])
    for i in range(5):
        Q.plant(t, a, (-88.95, y + 0.92, 4.2 - 1.9 * i), 0.22, rng.choice([(0.74, 0.38, 0.24), (0.30, 0.48, 0.60), (0.88, 0.80, 0.66)]), leaves=8, kind=rng.choice(["bush", "tall"]), flowers=rng.choice([None, (0.92, 0.42, 0.30)]))
    Q.cat(t, a, (-98.2, y + 0.42, 0.2), 90, ((0.30, 0.30, 0.33), (0.16, 0.16, 0.18), (0.92, 0.90, 0.86)))
    Q.bulbs(t, a, (x0 + 0.2, y + 2.6, z0 + 0.3), (-88.6, y + 2.6, z1 - 0.3), 0.25, 12, always=False)
    t.part(a, "scuffed").lathe([(0.14, 0), (0.12, 0.10), (0.05, 0.17), (0.003, 0.18)], 9, None, (-91.9, y + 2.32, z1 - 0.4), (0.84, 0.66, 0.30), caps=False)   # the ship's bell


def bridge(t):
    top = L[9]
    x0, x1, z0, z1 = -101.0, -87.0, -14.0, 14.0
    n = 6
    h = (top - 0.3 - D) / n
    for k in range(n):   # the house, floor by floor
        y = D + h * k
        for a, b in (((x1, z1), (x1, z0)), ((x0, z0), (x0, z1)), ((x0, z1), (x1, z1)), ((x1, z0), (x0, z0))):
            plate(t, "bridge", (a[0], y, a[1]), (b[0], y, b[1]), (b[0], y + h, b[1]), (a[0], y + h, a[1]), tone(WHITE, 0.03), 0.20 + 0.02 * k, cell=3.5, uv_at=(rng.random() * 9, y))
        if k:
            bar(t, "bridge", (x1 - x0 + 0.24, 0.14, z1 - z0 + 0.24), ((x0 + x1) / 2, y, 0), (0.66, 0.36, 0.24), age=0.4)
        for z in np.arange(-12.2, 12.6, 2.7):
            if 1.4 < z < 10.2:
                continue
            lit = rng.random()
            window(t, "bridge", (x1 + 0.03, y + 1.55, z), (0, 0, -1), rng.choice("abd") if lit > 0.35 else "c", 1.15 if lit > 0.35 else 0.8, 0.86 if lit > 0.35 else 0.8, 0.9 if lit > 0.45 else 0.0)
        for x in np.arange(-99.2, -88, 2.8):
            lit = rng.random()
            window(t, "bridge", (x, y + 1.55, z1 + 0.03), (1, 0, 0), rng.choice("abd"), 1.15, 0.86, 0.9 if lit > 0.4 else 0.0)
            window(t, "bridge", (x, y + 1.55, z0 - 0.03), (-1, 0, 0), rng.choice("abd"), 1.15, 0.86, 0.9 if lit > 0.6 else 0.0)
        for z in np.arange(-11, 12, 3.6):
            window(t, "bridge", (x0 - 0.03, y + 1.55, z), (0, 0, 1), rng.choice("abdc"), 1.1, 0.86, 0.9 if rng.random() > 0.5 else 0.0)
    t.solid("bridge", (14.0, top - D - 0.3, 28.0), (-94.0, (top - 0.3 + D) / 2, 0))
    # rust that has run down it, a pipe, a painted cat's worth of patches, and what people have hung out
    for x, z, y, right, w in ((x1 + 0.04, -6.0, top - 0.5, (0, 0, -1), 5.0), (x1 + 0.04, 12.4, top - 0.5, (0, 0, -1), 3.0), (-96.0, z1 + 0.04, top - 0.5, (1, 0, 0), 5.0), (-90.0, z1 + 0.04, L[7], (1, 0, 0), 3.0), (x0 - 0.04, 4.0, top - 0.5, (0, 0, 1), 6.0), (x0 - 0.04, -8.0, L[6], (0, 0, 1), 4.0)):
        sign(t, "bridge", "drip", (x, y - w * 0.4, z), right, w=w, h=w * 0.8, back=0)
    for z in (-13.0, 13.2):
        rod(t, "bridge", [(x1 + 0.12, D, z), (x1 + 0.12, top - 0.4, z)], 0.09, 6, (0.62, 0.36, 0.24), "steel")
    for k, z, c in ((1, -10.5, TARPS[0]), (3, -4.0, TARPS[2]), (4, -11.0, TARPS[1]), (2, 12.0, TARPS[5])):   # balconies
        y = D + h * k
        floor(t, "bridge", x1, x1 + 1.3, z - 1.7, z + 1.7, y + 0.02, 0.12, "planks", (0.90, 0.80, 0.70), "z", solid=False)
        rail(t, "bridge", [(x1 + 0.05, y, z - 1.65), (x1 + 1.25, y, z - 1.65), (x1 + 1.25, y, z + 1.65), (x1 + 0.05, y, z + 1.65)], 0.95, solid=False, kind=["wood", "sheet"][k % 2])
        Q.awning(t, "bridge", (x1 + 0.02, y + 2.4, z + 1.7), (x1 + 0.02, y + 2.4, z - 1.7), (1, 0, 0), 0.4, [c, CREAM], 1.4, 0.04)
        for q in (-1.1, 0.2, 1.2):
            Q.plant(t, "bridge", (x1 + 1.02, y + 0.03, z + q), 0.42, kind=rng.choice(["bush", "tall", "trailing"]), flowers=rng.choice([None, (0.92, 0.42, 0.30)]))
        Q.lantern(t, "bridge", (x1 + 0.5, y + 2.0, z), WARM, 0.12, 0.9, 6.0, 0.3)
    Q.washing(t, "bridge", (x1 + 0.6, L[5] + 1.0, -8.4), (x1 + 0.6, L[5] + 1.3, 1.6), 0.4, ["quilt", "shirt_red", "johns", "towel", "dress", "shirt_blue"])
    # the bridge deck and its wings
    floor(t, "bridge", x0, x1, z0, z1, top, 0.3, "steel", (0.55, 0.40, 0.32))
    for s in (1, -1):
        a, b = (14.0, 19.0) if s > 0 else (-19.0, -14.0)
        floor(t, "bridge", -94.0, -87.0, a, b, top, 0.3, "steel", (0.55, 0.40, 0.32))
        for x in (-93.0, -88.0):
            rod(t, "bridge", [(x, top - 0.3, s * 18.6), (x, top - 5.0, s * 14.05)], 0.12, 5, WHITE, "steel")
        Q.lantern(t, "bridge", (-87.4, top + 1.35, s * 18.6), (0.35, 0.95, 0.55) if s < 0 else (1.0, 0.30, 0.20), 0.20, 0)
        bar(t, "bridge", (0.7, 1.15, 0.6), (-88.0, top + 0.57, s * 17.0), WHITE, age=0.2)   # the wing's own wheel stand
        t.solid("bridge", (0.7, 1.15, 0.6), (-88.0, top + 0.57, s * 17.0))
    # the office
    x0, x1, z0, z1 = -99.0, -88.4, -7.0, 7.0
    win = [(0.8 + 2.1 * i, 2.5 + 2.1 * i, 1.0, 2.2) for i in range(6)]
    side = [(1.0, 3.0, 1.0, 2.2), (6.4, 7.5, 0.0, 2.15), (8.3, 9.9, 1.0, 2.2)]
    wood = (0.72, 0.60, 0.48)
    for a, b, holes in (((x1, z1), (x1, z0), [(14 - q, 14 - p, c, d) for p, q, c, d in win]), ((x0, z0), (x0, z1), win[1:5]), ((x0, z1), (x1, z1), side), ((x1, z0), (x0, z0), [(10.6 - q, 10.6 - p, c, d) for p, q, c, d in side])):
        solid_wall(t, "bridge", a, b, top, top + 2.8, 0.12, holes)
        Q.panel(t, "bridge", a, b, top, top + 2.8, holes, WHITE, 0.16, 0.12, wood, ridged=False)
    t.solid("bridge", (x1 - x0 + 1.4, 0.2, z1 - z0 + 1.2), ((x0 + x1) / 2 + 0.1, top + 2.9, 0))
    bar(t, "bridge", (x1 - x0 + 1.4, 0.22, z1 - z0 + 1.2), ((x0 + x1) / 2 + 0.1, top + 2.9, 0), (0.80, 0.42, 0.24), age=0.3)
    plate(t, "bridge", (x0, top + 2.77, z0), (x1, top + 2.77, z0), (x1, top + 2.77, z1), (x0, top + 2.77, z1), (0.78, 0.72, 0.60), 0.1)
    # a dark band round it, over and under the windows, so it reads as the bridge from far off
    for y, hh in ((top + 2.36, 0.24), (top + 0.86, 0.20)):
        bar(t, "bridge", (0.05, hh, 14.1), (x1 + 0.09, y, 0), (0.16, 0.20, 0.24)); bar(t, "bridge", (0.05, hh, 14.1), (x0 - 0.09, y, 0), (0.16, 0.20, 0.24))
        for z in (z0 - 0.09, z1 + 0.09):
            for a, b in ((x0, x0 + 6.35), (x0 + 7.55, x1)):
                bar(t, "bridge", (b - a, hh, 0.05), ((a + b) / 2, y, z), (0.16, 0.20, 0.24))
    sign(t, "bridge", "office", (-93.6, top + 3.55, z1 + 0.62), (1, 0, 0), h=1.05, glow=0.4)
    sign(t, "bridge", "office", (x1 + 0.92, top + 3.55, 0), (0, 0, -1), h=1.3, glow=0.4)
    beam(t, "office", (-93.6, top + 0.93, -2.5), (-93.6, top + 0.93, 0.1), 0.95, 0.06, (0.62, 0.40, 0.28))
    bar(t, "office", (0.75, 0.88, 2.4), (-93.6, top + 0.45, -1.2), (0.40, 0.28, 0.22)); t.solid("office", (0.9, 0.95, 2.6), (-93.6, top + 0.48, -1.2))
    t.spot("Marrow", (-94.8, top, -1.2), -90)
    m = np.stack([V(0, 0, -1), V(1, 0, 0), V(0, 1, 0)], 1)
    x, y, zz = -93.6, top + 0.975, -1.3
    t.part("office", "signs").quad((x - 0.35, y, zz + 0.5), (x + 0.35, y, zz + 0.5), (x + 0.35, y, zz - 0.5), (x - 0.35, y, zz - 0.5), uv=[(1536 / 2048 + 0.002, 0.935), (1792 / 2048 - 0.002, 0.935), (1792 / 2048 - 0.002, 0.768), (1536 / 2048 + 0.002, 0.768)])
    Q.lantern(t, "office", (-93.5, top + 1.22, -2.2), WARM, 0.12, 1.2, 8.0)
    Q.lantern(t, "office", (-93.8, top + 2.3, 3.4), WARM, 0.15, 1.2, 9.0, 0.45); Q.lantern(t, "office", (-93.8, top + 2.3, -5.0), WARM, 0.15, 1.0, 9.0, 0.45)
    # instruments under the front windows, the old wheel, a bookcase, a sofa and a map of everything
    bar(t, "office", (0.7, 0.92, 9.0), (-89.0, top + 0.46, 0.6), (0.34, 0.42, 0.42), age=0.14); t.solid("office", (0.8, 0.95, 9.0), (-89.0, top + 0.47, 0.6))
    for i in range(6):
        zz = 4.4 - 1.5 * i
        bar(t, "office", (0.05, 0.36, 0.52), (-89.22, top + 1.12, zz), (0.20, 0.22, 0.24), rot("z", 14))
        t.part("office", "lamp").box((0.02, 0.27, 0.42), (-89.255, top + 1.125, zz), rot("z", 14), color=[(0.30, 0.90, 0.62), (0.36, 0.72, 0.92), (0.95, 0.66, 0.30)][i % 3])
    wheel = V(-90.6, top + 1.05, 0.0)
    ring = [wheel + V(0, math.cos(a) * 0.45, math.sin(a) * 0.45) for a in np.linspace(0, 2 * math.pi, 15)[:-1]]
    t.part("office", "scuffed").tube(ring, 0.03, 5, 1.0, (0.62, 0.38, 0.22), False, True)
    for a in np.linspace(0, math.pi, 5)[:-1]:
        d = V(0, math.cos(a), math.sin(a)) * 0.60
        rod(t, "office", [wheel - d, wheel + d], 0.017, 4, (0.72, 0.48, 0.28))
    bar(t, "office", (0.3, 1.0, 0.3), (-90.4, top + 0.5, 0), WHITE); t.solid("office", (0.5, 1.4, 0.8), (-90.45, top + 0.7, 0))
    Q.shelf(t, "office", (-98.6, top, -5.0), 90, 2.6, 2.0); Q.shelf(t, "office", (-98.6, top, 5.0), 90, 2.4, 2.0)
    t.part("office", "fabric").box((0.8, 0.40, 2.3), (-98.3, top + 0.20, 0.8), uv=0.7, color=(0.60, 0.24, 0.20)); t.part("office", "fabric").box((0.24, 0.55, 2.3), (-98.68, top + 0.60, 0.8), uv=0.7, color=(0.60, 0.24, 0.20))
    t.solid("office", (0.9, 0.7, 2.3), (-98.4, top + 0.35, 0.8))
    sign(t, "office", "chart", (-98.9, top + 1.55, 3.0 - 6.0), (0, 0, -1), w=1.9, back=0.03)
    sign(t, "office", "clock", (-88.52, top + 2.48, 0.0), (0, 0, 1), h=0.42, back=0)
    t.part("office", "fabric").box((4.0, 0.015, 2.6), (-94.6, top + 0.012, -1.2), uv=0.7, color=(0.56, 0.22, 0.20))
    office(t, top, x0, z0, z1)
    for z in (z0 - 0.5, z1 + 0.5):
        Q.lantern(t, "bridge", (-91.2, top + 2.2, z), WARM, 0.14, 1.1, 8.0)
        Q.plant(t, "bridge", (-90.9, top, z), 0.5, kind="tall")
    # stairs up the front of the house
    xa, xb = -86.2, -84.75
    S = (0.80, 0.30, 0.20)
    for k in range(6):
        x = xa if k % 2 == 0 else xb
        if k % 2 == 0:
            stairs(t, "bridge", (x, L[3 + k], 7.8), (x, L[4 + k], 4.4), 1.3, S, rails=(k % 2 == 0, True))
            floor(t, "bridge", -86.9, -84.05, 3.0, 4.4, L[4 + k], 0.12, "steel", STEEL)
            rail(t, "bridge", [(-86.9, L[4 + k], 3.0), (-84.05, L[4 + k], 3.0), (-84.05, L[4 + k], 4.4)], color=S)
        else:
            stairs(t, "bridge", (x, L[3 + k], 4.4), (x, L[4 + k], 7.8), 1.3, S)
            floor(t, "bridge", -87.0, -84.05, 7.8, 9.2, L[4 + k], 0.12, "steel", STEEL)
            rail(t, "bridge", [(-84.05, L[4 + k], 7.8), (-84.05, L[4 + k], 9.2), (-86.9, L[4 + k], 9.2)], color=S)
        Q.lantern(t, "bridge", (-84.1, L[4 + k] + 1.25, 3.05 if k % 2 == 0 else 9.15), WARM, 0.12, 0.8, 6.5)
    for x in (-86.9, -84.05):
        for z in (3.0, 9.2):
            bar(t, "bridge", (0.14, top - D, 0.14), (x, (top + D) / 2, z), S)
    # rails round the bridge deck, and the catwalk to the lift
    R = (0.86, 0.84, 0.76)
    rail(t, "bridge", [(-87.1, top, 9.2), (-87.1, top, 17.0)], color=R)
    rail(t, "bridge", [(-87.1, top, 18.9), (-93.9, top, 18.9), (-93.9, top, 14.0), (-100.9, top, 13.9), (-100.9, top, -13.9), (-93.9, top, -14.0), (-93.9, top, -18.9), (-87.1, top, -18.9), (-87.1, top, 7.8)], color=R)
    floor(t, "bridge", -87.0, -77.7, 17.0, 18.9, top, 0.15, "steel", STEEL)
    rail(t, "bridge", [(-87.1, top, 17.05), (-77.7, top, 17.05)], color=YELLOW)
    rail(t, "bridge", [(-87.1, top, 18.85), (-77.7, top, 18.85)], color=YELLOW)
    # on the roof: a mast with everything on it, a dish, tanks, sun
    y = top + 3.02
    lattice(t, "bridge", (-95.0, y, 0), (-95.0, y + 8.5, 0), 1.1, 0.4, 7, WHITE, 0.05)
    bar(t, "bridge", (0.22, 0.24, 3.6), (-95.0, y + 7.0, 0.5), WHITE, rot("y", 24)); bar(t, "bridge", (0.18, 0.18, 2.4), (-95.0, y + 8.6, 0), WHITE, rot("y", -40))
    Q.mast(t, "bridge", (-95.0, y + 8.5, 0), 4.2, 3, lamp=(1.0, 0.24, 0.16))
    Q.dish(t, "bridge", (-91.4, y + 1.5, -4.2), (-0.5, 0.7, 0.5), 1.35); Q.dish(t, "bridge", (-97.4, y + 1.0, 4.8), (-0.8, 0.5, 0.4), 0.7)
    rod(t, "bridge", [(-91.4, y, -4.2), (-91.4, y + 1.4, -4.2)], 0.09, 6, WHITE)
    Q.tank(t, "bridge", (-91.6, y, 4.6), 0.9, 1.7, 0.6, (0.24, 0.46, 0.52))
    for x in (-97.6, -96.0):
        Q.solar(t, "bridge", (x, y + 0.6, -4.6), 0, 30)
    for a, b in (((-95.0, y + 8.0, 0), (-87.4, top + 1.1, 18.6)), ((-95.0, y + 8.0, 0), (-87.4, top + 1.1, -18.6))):
        Q.bunting(t, "bridge", a, b, 1.6)
    Q.bulbs(t, "bridge", (-95.0, y + 7.6, 0), (-77.8, top + 1.2, 17.1), 2.2, 26)
    # the funnel, with the ship's old mark painted over
    c = (0.88, 0.42, 0.18)
    f = V(-107.4, D, 0)
    for y0, y1, k in ((0, 9.0, c), (9.0, 11.6, (0.90, 0.86, 0.74)), (11.6, 14.6, c), (14.6, 16.6, (0.16, 0.18, 0.20))):
        bar(t, "bridge", (5.4 - y0 * 0.05, y1 - y0, 8.4 - y0 * 0.07), f + UP * (y0 + y1) / 2, k, age=0.28, skip="-y")
    t.solid("bridge", (5.4, 16.6, 8.4), f + UP * 8.3)
    for z in (-1.6, 0.2, 1.9):
        t.part("bridge", "steel").lathe([(0.45, 16.4), (0.45, 18.0 + z * 0.2), (0.38, 18.0 + z * 0.2), (0.36, 17.0)], 9, None, f + V(-0.4, 0, z), (0.28, 0.20, 0.17), caps=False)
    sign(t, "bridge", "post_a", f + V(0, 5.8, 4.24), (1, 0, 0), h=5.2, back=0)
    # behind the house
    for i, (x, z, turn) in enumerate(((-103.0, 9.0, 90), (-103.0, -8.0, 90))):
        goods(t, "bridge", x, z, turn, D, i)
    rail(t, "bridge", [(-101.2, D, 15.4), (-114.4, D, 12.8), (-114.4, D, -12.8), (-101.2, D, -15.4)], color=R, gap=2.4)


# ---------------------------------------------------------------- the way in

def paper(t, area, o, r, n, rows):
    """A round lantern with stripes of red and cream paper."""
    p = t.part(area, "lamp")
    for k in range(n):
        a0, a1 = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n
        ys = np.linspace(-0.88, 0.88, rows + 1)
        P = [[o + V(math.cos(a) * r * math.sqrt(1 - q * q), q * r * 0.92, math.sin(a) * r * math.sqrt(1 - q * q)) for q in ys] for a in (a0, a1)]
        p.grid(np.array(P), None, (1.0, 0.34, 0.20) if k % 2 else (1.0, 0.80, 0.50))


def beacon(t):
    """The great paper lantern that hangs out over the visitors' berth on a boom. You see it from far out, by day and by night."""
    foot, tip = V(-54.0, D + 0.2, 12.4), V(-54.0, 26.5, 27.2)
    c = YELLOW
    for s in (-1, 1):
        bar(t, "arch", (0.3, 6.4, 0.3), (foot[0] + s * 1.5, D + 3.0, 10.4), c, rot("z", s * 11), 0.25)
        rod(t, "arch", [(foot[0] + s * 0.95, D + 6.0, 10.4), tip], 0.03, 3, DARK)
        rod(t, "arch", [(foot[0] + s * 0.95, D + 6.0, 10.4), (foot[0] + s * 1.5, D, 4.6)], 0.035, 3, DARK)
        t.solid("arch", (0.35, 3.0, 0.35), (foot[0] + s * 1.95, D + 1.5, 10.4))
    bar(t, "arch", (2.4, 0.3, 0.3), (foot[0], D + 6.0, 10.4), c)
    lattice(t, "arch", foot, tip, 1.3, 0.5, 9, c, 0.07)
    bar(t, "arch", (2.0, 0.9, 1.4), (foot[0], D + 0.45, 12.2), GREY); t.solid("arch", (2.0, 1.0, 1.4), (foot[0], D + 0.5, 12.2))
    r = 2.35
    o = tip - UP * (r + 3.2)
    rod(t, "arch", [tip, o + UP * r], 0.03, 3, DARK)
    paper(t, "arch", o, r, 16, 8)
    for y, w in ((0.84, 0.52), (-0.84, 0.52)):
        t.part("arch", "scuffed").lathe([(r * w * 1.02, y * r * 0.94 - 0.08), (r * w * 1.02, y * r * 0.94 + 0.08), (0.02, y * r * 0.94 + 0.10 * np.sign(y))], 14, None, o, DARK, caps=False)
    for k in range(9):   # a fringe
        a = k * 2 * math.pi / 9
        q = o + V(math.cos(a) * r * 0.45, -r * 0.84, math.sin(a) * r * 0.45)
        rod(t, "arch", [q, q - UP * 1.1], 0.05, 3, (0.86, 0.30, 0.18))
    t.lamps.append((o, 5.0, 26.0))


def way_in(t):
    """The reef, and a red post with a lamp wherever its edge bends, to your left as you come in."""
    for at, red in town_reef.build(t):
        x, z = at[0], at[2]
        y = float(town_reef.height(x, z)) - 0.5
        top = V(x + rng.uniform(-0.25, 0.25), 3.6, z + rng.uniform(-0.25, 0.25))
        beam(t, "reef", (x, y, z), top, 0.17, 0.17, (0.72, 0.60, 0.48))
        c, light = ((0.82, 0.24, 0.17), (1.0, 0.24, 0.14)) if red else ((0.20, 0.56, 0.34), (0.26, 0.95, 0.46))
        for k in range(3):
            w = 0.62 - 0.12 * k if red else 0.42 + 0.0 * k
            t.part("reef", "scuffed").lathe([(w * 0.86, 2.0 + 0.42 * k), (w, 2.06 + 0.42 * k), (w * (0.80 if red else 1.0), 2.38 + 0.42 * k)], 9, None, (x, 0, z), tone(c if k != 1 else (0.92, 0.88, 0.76), 0.05))
        Q.lantern(t, "reef", top + UP * 0.30, light, 0.24, 0.0)
        t.solid("reef", (0.3, 3.6 - y, 0.3), (x, (y + 3.6) / 2, z))


def dive(t):
    """What lies on the sand off the berths: a container that came down open side first, a boat, a door that leads nowhere, and tea for two."""
    a = "under"
    bed_at = lambda x, z: float(town_reef.height(x, z))
    # the container, open at the end that looks at the berths. A strongbox lies at the back of it, see salvage.gd
    x, z, turn = -30.0, 47.0, 70.0
    m = rot("y", turn) @ rot("z", -2.6)   # as the sand slopes
    o = V(x, bed_at(x, z) - 0.08, z)
    put = lambda *q: o + m @ V(*q)
    c, long = RED, LONG * 0.62
    for zz, s in ((WIDE / 2, 1), (-WIDE / 2, -1)):
        for k, col in ((s, c), (-s, (0.34, 0.26, 0.22))):
            q = [put(-long / 2, 0.05, zz + k * 0.03), put(long / 2, 0.05, zz + k * 0.03), put(long / 2, H - 0.05, zz + k * 0.03), put(-long / 2, H - 0.05, zz + k * 0.03)]
            plate(t, a, *(q if k > 0 else [q[1], q[0], q[3], q[2]]), col, 0.5, True, 3.0)
        t.solid(a, (long, H, 0.08), put(0, H / 2, zz), m, shade=False)
    for k, col in ((1, c), (-1, (0.34, 0.26, 0.22))):
        q = [put(-long / 2 - 0.03 * k, 0.05, -WIDE / 2), put(-long / 2 - 0.03 * k, 0.05, WIDE / 2), put(-long / 2 - 0.03 * k, H, WIDE / 2), put(-long / 2 - 0.03 * k, H, -WIDE / 2)]
        plate(t, a, *(q if k > 0 else [q[1], q[0], q[3], q[2]]), col, 0.5, True, 3.0)
    bar(t, a, (long, 0.08, WIDE), put(0, H - 0.04, 0), c, m, 0.5); bar(t, a, (long, 0.08, WIDE), put(0, 0.04, 0), (0.34, 0.26, 0.22), m, 0.5)
    t.solid(a, (0.08, H, WIDE), put(-long / 2, H / 2, 0), m, shade=False); t.solid(a, (long, 0.1, WIDE), put(0, H - 0.05, 0), m, shade=False); t.solid(a, (long, 0.1, WIDE), put(0, 0.03, 0), m, shade=False)
    for s in (-1, 1):   # its doors, one hanging, one fallen
        mm = m @ rot("y", 118 if s > 0 else -62)
        if s > 0:
            bar(t, a, (1.15, H - 0.2, 0.05), put(long / 2 + 0.3, H / 2, s * WIDE / 2 + 0.45), c, mm, 0.5)
        else:
            bar(t, a, (1.15, 0.05, H - 0.2), put(long / 2 + 1.5, -0.1, -0.4), c, rot("y", 30), 0.5)
    sign(t, a, "tidebox", put(0.4, H * 0.6, WIDE / 2 + 0.05), m @ V(1, 0, 0), m @ UP, h=0.9, back=0)
    for q in ((-1.4, 0.1, 0.5), (0.2, 0.1, -0.7), (1.6, 0.1, 0.6)):
        Q.crate(t, a, put(*q), (0.7, 0.45, 0.6), turn + rng.uniform(-30, 30), (0.60, 0.62, 0.50))
    # a boat on its side
    x, z = -69.0, 50.5
    n, k = 8, 4
    mm = rot("y", 25) @ rot("x", 68)
    o = V(x, bed_at(x, z) + 0.7, z)
    P = np.zeros((n + 1, 2 * k + 1, 3))
    for i in range(n + 1):
        u = i / n
        w = 0.95 * max(1 - max(0, (u - 0.4) / 0.6) ** 2.2, 0.03) * (0.84 + 0.16 * min(1, u / 0.3))
        for j in range(2 * k + 1):
            q = j / k - 1
            P[i, j] = o + mm @ V(-2.4 + 4.8 * u, 0.95 * abs(q) ** 2 + 0.4 * max(0, u - 0.5) ** 2 * abs(q), w * np.sign(q) * abs(q) ** 0.6)
    uv = np.array([[(i * 0.5, j * 0.3) for j in range(2 * k + 1)] for i in range(n + 1)])
    t.part(a, "scuffed").grid(P, uv, (0.36, 0.50, 0.44), both=True, up=mm @ UP)
    t.solid(a, (4.4, 0.7, 1.5), o + mm @ V(0, 0.4, 0), mm, shade=False)
    # a door in its frame, with a mat before it
    x, z = -47.0, 55.0
    y = bed_at(x, z)
    r = rot("y", -28)
    for s in (-0.56, 0.56):
        beam(t, a, V(x, y - 0.3, z) + r @ V(s, 0, 0), V(x, y + 2.2, z) + r @ V(s, 0, 0), 0.12, 0.12, (0.66, 0.60, 0.50))
    beam(t, a, V(x, y + 2.2, z) + r @ V(-0.66, 0, 0), V(x, y + 2.2, z) + r @ V(0.66, 0, 0), 0.12, 0.12, (0.66, 0.60, 0.50))
    sign(t, a, "door_a", V(x, y + 1.08, z), r @ V(1, 0, 0), h=2.06, w=0.98, back=0.04, both=True)
    sign(t, a, "mind", V(x, y + 0.05, z) + r @ V(0, 0, 0.8), r @ V(1, 0, 0), r @ V(0, 0, -1), h=0.42, back=0.02)
    t.solid(a, (1.2, 2.3, 0.14), (x, y + 1.1, z), r, shade=False)
    # somebody laid the table, and sat down to wait
    x, z = -58.5, 45.0
    y = bed_at(x, z)
    Q.table(t, a, (x, y, z), (0.9, 0.7, 0.9), 14, (0.56, 0.62, 0.52), cloth=(0.70, 0.28, 0.26))
    for s in (-1, 1):
        Q.stool(t, a, (x + s * 0.8, y, z + 0.1 * s), 0.44, (0.50, 0.60, 0.54))
        t.part(a, "scuffed").lathe([(0.03, 0), (0.05, 0.07), (0.04, 0.07), (0.02, 0.02)], 7, None, (x + s * 0.24, y + 0.71, z), (0.90, 0.88, 0.80), caps=False)
    t.part(a, "scuffed").lathe([(0.07, 0), (0.09, 0.06), (0.05, 0.14), (0.003, 0.16)], 8, None, (x, y + 0.71, z + 0.12), (0.34, 0.56, 0.62), caps=False)
    # the hook of an old crane, tyres and drums, for the fish to live in
    x, z = -16.0, 40.0
    y = bed_at(x, z)
    bar(t, a, (0.7, 1.1, 0.5), (x, y + 0.6, z), YELLOW, rot("z", 24), 0.5)
    rod(t, a, [(x + 0.3, y + 0.2, z), (x + 0.8, y + 0.1, z), (x + 1.0, y + 0.4, z), (x + 0.7, y + 0.6, z)], 0.09, 7, RUST, "steel")
    rod(t, a, [(x - 0.3, y + 1.1, z), (x - 1.5, y + 0.5, z - 0.6), (x - 3.5, y + 0.1, z - 0.4), (x - 5.0, y + 0.08, z - 2.0)], 0.03, 4, DARK)
    for i, (dx, dz) in enumerate(((2.0, 1.2), (2.7, 0.7), (2.3, 1.9))):
        Q.tyre(t, a, (x + dx, y + 0.12 + 0.02 * i, z + dz), "y", 0.46)
    for dx, dz, col in ((-1.0, 2.4, BLUE), (0.2, 3.0, RED)):
        Q.barrel(t, a, (x + dx, y - 0.05, z + dz), col, lying=(1, 0, 0.4 * dx))


# ---------------------------------------------------------------- the whole town as you see it from far out

def far(t):
    """A plain one, drawn beyond 200 metres in place of everything else: the big shapes, the signs and the lights."""
    a = "far"
    R = rings()
    rows = [(None, 2.3, HULL, 0.24), (2.3, 1.9, (0.80, 0.76, 0.64), 0.3), (1.9, -0.7, RUST, 0.42), (-0.7, -9.0, (0.17, 0.20, 0.14), 0.3)]

    def at(i, y):
        r = R[i]
        if y is None:
            return r[0]
        for p, q in zip(r[:-1], r[1:]):
            if y >= q[1] - 1e-6:
                return p + (q - p) * (p[1] - y) / (p[1] - q[1])
        return r[-1]
    step = list(range(0, NX - 13, 4)) + list(range(NX - 13, NX, 2))
    for s in (1, -1):
        for i, k in zip(step[:-1], step[1:]):
            for y1, y0, c, age in rows:
                p = [at(i, y0), at(k, y0), at(k, y1), at(i, y1)]
                p = [q * np.array([1, 1, s]) for q in p]
                plate(t, a, *(p if s > 0 else [p[1], p[0], p[3], p[2]]), tone(c, 0.06), age, cell=99)
    for i, k in zip(step[:-1], step[1:]):
        p, q = R[i][0], R[k][0]
        plate(t, a, p, q, q * [1, 1, -1], p * [1, 1, -1], DECK, 0.3, cell=99)
    r = R[0]
    for y0, y1, c in ((-9, 1.9, RUST), (1.9, D, HULL)):
        plate(t, a, (r[0][0], y0, -r[0][2]), (r[0][0], y0, r[0][2]), (r[0][0], y1, r[0][2]), (r[0][0], y1, -r[0][2]), c, 0.3, cell=99)
    z = SIDE + 0.05
    sign(t, a, "ship_new", (-101.2, 5.5, z), (1, 0, 0), h=4.3, back=0)
    sign(t, a, "ship_old", (R[0][0][0] - 0.05, 6.3, 0), (0, 0, 1), w=19.0, back=0)
    sign(t, a, "ship_old", (46.0, 5.9, z), (1, 0, 0), w=17.0, back=0)
    box = lambda size, at, c, m=None, skip="-y", age=0.2: bar(t, a, size, at, c, m, age, skip)
    boxes = lambda x, y, z, c, skip="": box((LONG, H, WIDE), (x, y + H / 2, z), c, None, "-y" + skip)
    for x, y, zz, c, skip in heap_of(t):
        boxes(x, y, zz, c, skip)
    for b, (x, tall) in enumerate(((-17.9, 4), (-5.5, 4), (6.9, 3))):
        for k in range(tall):
            c = SHADE[b][k]
            boxes(x, L[3 + k], 3.42, c, "+y" if k < tall - 1 else "")
            for q in (-1.1, 2.9):
                window(t, a, (x + q, L[3 + k] + 1.45, 4.68), (1, 0, 0), "abd"[(b + k) % 3], 1.5, 1.0, 0.9 if (b + k) % 3 else 0.0)
        boxes(x, D, 11.72, [ORANGE, GREEN, BLUE][b])
    for x, zz, c in ((23.0, 1.8, RED), (37.4, 1.8, BLUE), (-66.4, -13.1, BLUE), (-54.0, -13.1, GREEN), (-41.6, -13.1, RED)):
        boxes(x, D, zz, c); boxes(x, L[4], zz, tone(MUSTARD, 0.2)) if zz < 0 else None
    for x, zz in ((23.0, 11.0), (37.4, 11.0), (23.0, 6.4), (37.4, 6.4)):
        box((LONG, 1.7, WIDE), (x, D + 0.85, zz), (0.34, 0.50, 0.24))
    box((LONG, H, 4.5), (-60.9, D + H / 2, -7.25), ORANGE)
    sign(t, a, "tug", (-61.0, D + 3.35, -4.9), (1, 0, 0), h=1.5, back=0, glow=0.35)
    for x, c in ((-35.4, TEAL), (-23.1, RED)):
        box((LONG, H, 5.0), (x, M + H / 2, 18.7), c)
    box((LONG, H, WIDE), (-35.4, L[1] + H / 2, 17.42), MUSTARD)
    # the cranes
    for x, zz, high, tip, c in ((-76.0, 6.0, 30.0, (-76.0, 38.0, 18.6), YELLOW), (-28.0, -7.0, 34.0, (-6.0, 45.0, 6.0), (0.84, 0.34, 0.18))):
        d = unit(V(tip[0] - x, 0, tip[2] - zz))
        box((3.0, high - D, 3.0), (x, (high + D) / 2, zz), c)
        box((5.6, 3.2, 3.6), V(x, high + 0.9, zz) - d * 0.9, c, Q.axes((0, 0, 0), d), "")
        lattice(t, a, V(x, high + 1.4, zz) + d * 1.8, tip, 2.1, 0.7, 5, c, 0.11)
    # the house of the bridge, its windows and what is on it
    top = L[9]
    box((14.0, top - D, 28.0), (-94.0, (top + D) / 2 - 0.1, 0), WHITE)
    h = (top - 0.3 - D) / 6
    for k in range(6):
        y = D + h * k + 1.55
        for zz in np.arange(-12.2, 12.6, 5.4):
            window(t, a, (-86.94, y, zz), (0, 0, -1), "b", 2.4, 0.9, 0.9 if rng.random() > 0.5 else 0.0)
            window(t, a, (-101.06, y, zz), (0, 0, 1), "d", 2.4, 0.9, 0.9 if rng.random() > 0.5 else 0.0)
        for x in np.arange(-99.0, -88, 3.6):
            for s in (1, -1):
                window(t, a, (x, y, s * 14.06), (s, 0, 0), "b", 1.6, 0.9, 0.9 if rng.random() > 0.5 else 0.0)
    box((7.0, 0.3, 38.0), (-90.5, top - 0.15, 0), (0.55, 0.40, 0.32), None, "")
    box((10.6, 2.8, 14.0), (-93.7, top + 1.4, 0), WHITE); box((12.0, 0.22, 15.2), (-93.6, top + 2.9, 0), (0.80, 0.42, 0.24), None, "")
    sign(t, a, "band", (-88.32, top + 1.6, 0), (0, 0, -1), w=13.0, h=1.3, back=0, glow=0.6); sign(t, a, "band", (-99.08, top + 1.6, 0), (0, 0, 1), w=13.0, h=1.3, back=0, glow=0.6)
    lattice(t, a, (-95.0, top + 3, 0), (-95.0, top + 15, 0), 1.1, 0.3, 4, WHITE, 0.09)
    f = V(-107.4, D, 0)
    for y0, y1, c in ((0, 9.0, ORANGE), (9.0, 11.6, (0.90, 0.86, 0.74)), (11.6, 14.6, ORANGE), (14.6, 16.6, (0.16, 0.18, 0.20))):
        box((5.4 - y0 * 0.05, y1 - y0, 8.4 - y0 * 0.07), f + UP * (y0 + y1) / 2, c)
    # the floating market: floors, roofs, the gate and the great lantern
    for x0, x1, z0, z1 in FLOORS.values():
        box((x1 - x0, 0.7, z1 - z0), ((x0 + x1) / 2, M - 0.36, (z0 + z1) / 2), (0.50, 0.38, 0.28))
    roof = lambda x, y, zz, w, d, c, lean=10: t.part(a, "scuffed").box((w, 0.08, d), (x, y, zz), rot("x", lean), color=c)
    for x, zz, w, c, s in ((-61.3, 18.6, 4.9, RED, 1), (-48.6, 18.9, 5.3, MUSTARD, 1), (-70.5, 23.8, 5.1, TEAL, -1), (-41.0, 24.4, 5.1, (0.62, 0.34, 0.52), -1), (-7.4, 18.3, 4.7, BLUE, 1)):
        roof(x, M + 2.7, zz, w, 3.2, tuple(q * 0.7 + 0.25 for q in c), 10 * s)
        box((w - 0.6, 0.9, 1.6), (x, M + 0.45, zz), (0.5, 0.4, 0.3))
    for c, x0, x1, z1 in ((TARPS[6], -58.2, -51.4, 22.6), (TARPS[2], -17.8, -13.9, 21.6), (TARPS[1], -9.6, -3.6, 22.0), (TARPS[5], -94.0, -88.6, 20.6)):
        roof((x0 + x1) / 2, 5.1, (z1 + SIDE) / 2, x1 - x0, z1 - SIDE, c, 13)
    zz, x0, x1, red = 27.15, -63.3, -44.7, (0.80, 0.24, 0.17)
    for x in (x0, x1):
        lattice(t, a, (x, 0, zz), (x, 11.6, zz), 1.1, 0.7, 4, red, 0.09)
    P = [V(x0 + (x1 - x0) * q, 11.4 + 2.1 * math.sin(math.pi * q), zz) for q in np.linspace(0, 1, 7)]
    for up in (0, 1.0):
        rod(t, a, [p + UP * up for p in P], 0.12, 4, red, "steel")
    sign(t, a, "market", (-54, 10.35, zz + 0.5), (1, 0, 0), w=13.6, back=0, glow=0.55); sign(t, a, "market", (-54, 10.35, zz - 0.5), (-1, 0, 0), w=13.6, back=0, glow=0.30)
    sign(t, a, "berth", (-54, 7.55, zz + 0.52), (1, 0, 0), w=5.6, back=0, glow=0.40)
    lattice(t, a, (-54.0, D + 0.2, 12.4), (-54.0, 26.5, 27.2), 1.3, 0.5, 4, YELLOW, 0.10)
    paper(t, a, V(-54.0, 26.5 - 5.55, 27.2), 2.35, 10, 4)
    # a spark for every lamp that is out of doors, and the heads of rock, the posts and the shallows
    for o, strong, reach in t.lamps:
        if strong >= 0.6 and (o[1] > D - 0.1 or o[2] > SIDE) and not (o[1] > L[9] and abs(o[2]) < 7):
            t.part(a, "lamp").lathe([(0.003, -0.24), (0.20, 0.0), (0.003, 0.24)], 4, None, o, WARM, caps=False)
    town_reef.far(t)
    for at_, red_ in town_reef.posts():
        c = (0.82, 0.24, 0.17) if red_ else (0.20, 0.56, 0.34)
        t.part(a, "scuffed").lathe([(0.10, -1.0), (0.10, 2.0), (0.62 if red_ else 0.45, 2.0), (0.30 if red_ else 0.45, 3.3), (0.003, 3.4)], 6, None, (at_[0], 0, at_[2]), c, caps=False)
        t.part(a, "lamp").lathe([(0.003, 3.4), (0.26, 3.85), (0.003, 4.2)], 5, None, (at_[0], 0, at_[2]), (1.0, 0.24, 0.14) if red_ else (0.26, 0.95, 0.46), caps=False)


# ---------------------------------------------------------------- the marks others put their people on, and the ways between them

def marks(t):
    s = t.spot
    s("Berth", (-54.0, 0, 33.0), -90)
    s("OwnBerth", (-27.0, 0, 31.0), -90)
    s("TowIn", (-91.0, 0, 26.0), -90)
    s("Board", (-55.4, M, 17.1), 180)
    s("DropOff", (-68.0, M, 19.2), 180)
    s("Nan", (-48.6, M, 17.9), 180)
    s("Nan_night", (-49.6, M, 17.9), 180)
    s("Tug_night", (-47.6, M, 20.6), 0)
    s("Pip", (8.0, L[5], 5.3), 180)
    s("Pip_night", (6.0, L[5], 3.4), 180)
    s("Watch_1", (-58.5, M, 26.4), 180)
    s("Watch_2", (-42.6, D, 14.6), 180)
    s("Hide_1", (12.3, M, 18.7), 90)
    s("Hide_2", (-5.3, M, 23.6), 0)
    s("Hide_3", (-7.2, M, 30.3), 0)
    for i, p in enumerate(((13.6, M, 19.6), (10.0, M, 20.2), (5.4, M, 18.0), (-1.5, M, 19.0), (-6.2, M, 26.0), (-5.4, M, 43.0))):
        s("Thief_%d" % (i + 1), p, [90, 90, 0, 90, 180, 180][i])
    crowd = [("stand", "day", (-61.3, M, 17.6), 180), ("stand", "day", (-70.5, M, 24.7), 0), ("stand", "day", (-41.0, M, 25.3), 0), ("stand", "always", (-7.4, M, 17.4), 180),
             ("sit", "day", (-46.8, M, 20.7), 0), ("sit", "always", (-20.5, L[1], 19.4), 180), ("lean", "day", (-29.2, M, 21.7), 180), ("lean", "night", (-14.6, M, 17.0), 180),
             ("sweep", "day", (-52.9, M, 22.6), -60), ("sweep", "day", (-9.0, D, 8.5), 90), ("carry", "day", (-72.5, M, 20.8), -90), ("carry", "day", (-31.0, M, 23.4), 90),
             ("fish", "always", (-6.2, M, 43.4), 180), ("fish", "day", (-93.0, M, 21.0), 180), ("work", "day", (-48.0, D, 3.4), 0), ("work", "day", (28.4, D, 8.7), 180),
             ("stand", "day", (-3.0, D, 9.6), 0), ("lean", "night", (-62.6, M, 24.6), -90)]
    for i, (does, when, at, turn) in enumerate(crowd):
        s("Crowd_%02d" % (i + 1), at, turn, does=does, when=when)
    w = t.way
    w("ashore", (-54, M, 27.4)); w("plaza", (-54, M, 22.5), "ashore"); w("board", (-55.4, M, 18.8), "plaza"); w("nan", (-48.6, M, 21.4), "plaza")
    w("fishmonger", (-61.3, M, 21.0), "plaza"); w("west", (-68.0, M, 21.4), "fishmonger"); w("lift", (-76.0, M, 21.4), "west"); w("slip", (-84.0, M, 19.5), "lift"); w("slip_end", (-95.0, M, 19.0), "slip")
    w("foot", (-45.6, M, 20.4), "nan"); w("row", (-43.0, M, 22.6), "nan", "foot"); w("row_mid", (-30.0, M, 23.0), "row"); w("own", (-27.0, M, 25.2), "row_mid"); w("gate", (-15.5, M, 22.6), "row_mid", "own")
    w("hold_door", (-12.0, M, 17.4), "gate"); w("hold_in", (-12.0, M, 12.0), "hold_door"); w("hold_mid", (-8.5, M, 2.0), "hold_in"); w("cutter", (-6.5, M, -3.6), "hold_mid")
    w("corner", (-6.2, M, 23.2), "gate"); w("jetty", (-6.0, M, 26.0), "corner"); w("jetty_end", (-5.6, M, 42.5), "jetty"); w("east", (-1.5, M, 19.0), "gate"); w("lockers", (5.4, M, 18.6), "east"); w("east_end", (12.8, M, 20.2), "lockers")
    w("pier", (-36.6, M, 26.6), "row_mid"); w("pier_end", (-36.6, M, 37.0), "pier")
    w("t1_a", (-40.8, L[1], 20.0), "foot"); w("t1_b", (-24.6, L[1], 19.6), "t1_a"); w("t1_c", (-24.8, L[1], 17.3), "t1_b"); w("t1_end", (-19.0, L[1], 18.8), "t1_b")
    w("t2_a", (-30.0, L[2], 17.3), "t1_c"); w("t2_b", (-35.2, L[2], 17.2), "t2_a"); w("t3", (-40.2, D, 17.1), "t2_b"); w("deck", (-40.2, D, 14.4), "t3")
    w("yard", (-52.0, D, 8.0), "deck"); w("tug", (-61.0, D, -1.8), "yard"); w("deck_lift", (-76.0, D, 14.4), "yard"); w("house", (-83.0, D, 9.6), "deck_lift")
    w("by_stacks", (-25.6, D, 14.4), "deck"); w("street_w", (-25.4, D, 8.6), "by_stacks"); w("d_foot", (-23.2, D, 7.2), "street_w"); w("street", (-10.0, D, 8.8), "street_w"); w("street_e", (14.6, D, 8.6), "street")
    w("side_e", (15.0, D, 14.4), "by_stacks", "street_e"); w("garden", (30.2, D, 14.4), "side_e"); w("garden_in", (30.2, D, 8.7), "garden_mid"); w("garden_mid", (30.2, D, 11.0), "garden")
    w("s4_a", (-18.2, L[4], 7.0), "d_foot"); w("s4_b", (-14.0, L[4], 5.4), "s4_a"); w("s4_d", (-6.6, L[4], 5.4), "s4_b"); w("s4_c", (-6.6, L[4], 6.8), "s4_d"); w("over", (-14.0, L[4], 11.6), "s4_b")
    w("s5_a", (-1.6, L[5], 6.9), "s4_c"); w("s5_b", (0.4, L[5], 5.4), "s5_a"); w("pip", (8.0, L[5], 5.5), "s5_b"); w("pip_door", (2.7, L[5], 5.4), "s5_b", "pip"); w("pip_in", (2.7, L[5], 3.4), "pip_door"); w("pip_bed", (6.0, L[5], 3.4), "pip_in")
    # up to the bridge
    w("b3", (-86.2, D, 8.6), "house")
    last = "b3"
    for k in range(1, 7):
        far = k % 2 == 1
        a, b = ("b%d_in" % (3 + k), "b%d" % (3 + k))
        x0, x1 = (-86.2, -84.75) if far else (-84.75, -86.2)
        z = 3.7 if far else 8.5
        w(a, (x0, L[3 + k], z), last); w(b, (x1, L[3 + k], z), a)
        last = b
    w("wing", (-90.0, L[9], 9.2), "b9"); w("marrow_door", (-92.05, L[9], 8.0), "wing"); w("marrow", (-92.2, L[9], -1.2), "marrow_in"); w("marrow_in", (-92.05, L[9], 5.6), "marrow_door")
    w("wing_end", (-90.0, L[9], 17.9), "wing"); w("bridge_lift", (-78.6, L[9], 17.95), "wing_end")


def main(game, quick=False):
    t = Town()
    for make in (hull, market, hold, crane_row, stacks, garden, bridge, beacon, way_in, dive, far, marks):
        make(t)
    plan = {"levels": [round(q, 3) for q in L], "lift": {"at": [-76.0, 18.6], "size": [3.2, 3.2], "stops": [M, D, L[9]]}, "floors": {k: list(v) for k, v in FLOORS.items()},
            "berths": {"Berth": {"edge": [-62.0, -46.0], "z": 29.25}, "OwnBerth": {"edge": [-34.0, -20.0], "z": 27.25}},
            "gate": {"at": [-86.2, D, 7.95], "size": [1.4, 2.1, 0.08]}, "hold_door": {"at": [-12.0, M, 15.9], "size": [3.0, 3.0, 0.12]}}
    together = {"heap": "hull", "bridge": "hull", "cranes": "hull", "arch": "hull", "yard": "stacks", "garden": "stacks", "terrace": "market"}
    town_grows.grows(t, sys.modules[__name__])
    t.split("market_small", -43.5, "market_west", "market_east")
    t.save(os.path.join(game, "workshop", "models", "town"), plan, quick, together)


if __name__ == "__main__":
    main(sys.argv[1], "quick" in sys.argv[2:])
