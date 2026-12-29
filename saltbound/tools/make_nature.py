"""Build the plants, animals, small islands and new things adrift that don't come from scans.

Usage:  python make_nature.py <models folder> [name ...]

One file for each material a thing is made of. game/workshop/build/nature.gd puts them together.
Leaves: vertex red is brightness, green is how dry it is, blue is how much it moves in the wind.
"""
import math
import os
import random
import sys
import numpy as np
from meshkit import Mesh, rot, unit

UP = np.array([0.0, 1.0, 0.0])


def v3(*p):
    return np.array(p, float)


def heading(az):
    """A flat direction, in radians round the upright axis."""
    return v3(math.cos(az), 0, math.sin(az))


# ---------------------------------------------------------------- pieces everything is made of

def limb(m, path, radius, sides=7, v_scale=1.0, u_span=(0.0, 0.5), color=(1, 1, 1), end=None, flat=1.0, bumps=0.0, rng=None):
    """A branch or a root. The grain of the bark runs up the picture, so v goes along the limb and u round it.
    end: where in the picture to find bare wood for the ends. flat squashes it from top to bottom."""
    path = [np.asarray(p, float) for p in path]
    rad = [radius] * len(path) if np.ndim(radius) == 0 else list(radius)
    ref = v3(0, 0, 1) if abs(unit(path[-1] - path[0])[2]) < 0.9 else v3(1, 0, 0)
    n = len(path)
    side = None
    verts, cols, faces, uvs, d = [], [], [], [], 0.0
    vs = []
    for i, (p, r) in enumerate(zip(path, rad)):
        t = unit(path[min(i + 1, n - 1)] - path[max(i - 1, 0)])
        side = unit(np.cross(ref, t)) if side is None else unit(side - t * np.dot(side, t))
        up = np.cross(t, side)
        if i:
            d += np.linalg.norm(p - path[i - 1])
        vs.append(d * v_scale)
        for k in range(sides):
            a = 2 * math.pi * k / sides
            q = r * (1 + (rng.uniform(-bumps, bumps) if rng else 0.0))
            verts.append(p + q * (math.cos(a) * side + math.sin(a) * up * flat))
            cols.append(color if np.ndim(color) == 1 else color[i])
    for i in range(n - 1):
        for k in range(sides):
            j = (k + 1) % sides
            faces.append((i * sides + k, i * sides + j, (i + 1) * sides + j, (i + 1) * sides + k))
            u0, u1 = (u_span[0] + (u_span[1] - u_span[0]) * q / sides for q in (k, k + 1))
            uvs.append(((u0, vs[i]), (u1, vs[i]), (u1, vs[i + 1]), (u0, vs[i + 1])))
    for i, flip in ((0, True), (n - 1, False)):
        if rad[i] < 0.004:
            continue
        c = len(verts)
        verts.append(path[i]); cols.append(cols[i * sides])
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            tri = (b, a, c) if flip else (a, b, c)
            faces.append(tri)
            q0, q1 = 2 * math.pi * k / sides, 2 * math.pi * (k + 1) / sides
            e = end or (0.5, 0.5)
            w = 0.03
            ta, tb = (e[0] + w * math.cos(q0), e[1] + w * math.sin(q0)), (e[0] + w * math.cos(q1), e[1] + w * math.sin(q1))
            uvs.append((tb, ta, e) if flip else (ta, tb, e))
    m.add(verts, faces, uvs, cols)


def blade(m, base, way, long, wide, rise, bend, rng, segs=7, fold=0.35, shade=1.0, dry=0.0, tip_dry=0.0, swing=1.0, kink=None, twist=0.0, stop=1.0,
          thin=1.6, foot=0.55, dark=0.62):
    """A long leaf that rises, then bends over. way: the flat direction it leans. rise: degrees above flat at the start.
    bend: how many degrees it has turned down by the tip. fold: how much it is folded along the middle, like a sword.
    stop: cut it off after this part of its length."""
    way = unit(way)
    across = unit(np.cross(way, UP))
    p = np.asarray(base, float)
    verts, cols, faces, uvs = [], [], [], []
    e = rise
    n = segs
    for k in range(n + 1):
        t = k / n * stop
        a = math.radians(rise - bend * t ** 1.5 - (55 * max(0.0, (t - kink) / (1 - kink)) ** 0.6 if kink and t > kink else 0))
        d = way * math.cos(a) + UP * math.sin(a)
        up = unit(np.cross(across, d))
        tw = twist * t
        s = across * math.cos(tw) + up * math.sin(tw)
        w = wide * (foot + (1 - foot) * min(1.0, t / 0.3)) * (1 - max(0.0, (t - 0.45) / 0.55) ** thin) + 0.0015
        f = fold * w * (1 - 0.75 * t)
        verts += [p - s * w + up * f, p.copy(), p + s * w + up * f]
        c = shade * (dark + (1 - dark) * min(1.0, t * 2.2))
        g = min(1.0, dry + tip_dry * max(0.0, (t - 0.72) / 0.28))
        cols += [(c, g, swing * t)] * 3
        if k < n:
            p = p + d * long * stop / n
    for k in range(n):
        a, b = k * 3, (k + 1) * 3
        u0, u1 = k / n * stop, (k + 1) / n * stop
        faces += [(a, a + 1, b + 1, b), (a + 1, a + 2, b + 2, b + 1)]
        uvs += [((u0, 0), (u0, 0.5), (u1, 0.5), (u1, 0)), ((u0, 0.5), (u0, 1), (u1, 1), (u1, 0.5))]
    m.add(verts, faces, uvs, cols)
    return p


def clump_light(middle=0.5, own=0.45, lift=0.6):
    """Leaves are lit as one soft clump, not as a hundred slivers. Give this to save()."""
    def soften(p, n):
        out = unit(v3(p[0], p[1] * 0.6 + lift, p[2]))
        if np.dot(n, out) < 0:
            n = -n
        return n * own + out * (1 - own)
    return soften


# ---------------------------------------------------------------- things to gather

BARE = (0.555, 0.88)   # bare pale wood in the branch picture


def stick_a():
    """A fallen stick, a bit crooked, with the stump of a twig. It lies along x."""
    m, rng = Mesh(), random.Random(5)
    path = [(-0.47, 0.024, 0.02), (-0.33, 0.026, -0.012), (-0.17, 0.030, -0.028), (0.0, 0.028, -0.012), (0.15, 0.024, 0.026), (0.30, 0.022, 0.030), (0.45, 0.020, 0.0)]
    limb(m, path, [0.0195, 0.0225, 0.0235, 0.0250, 0.0215, 0.0195, 0.0170], 7, 1.3, (0.05, 0.42), (1, 1, 1), BARE, bumps=0.07, rng=rng)
    limb(m, [(-0.02, 0.030, -0.015), (0.035, 0.050, -0.055), (0.080, 0.062, -0.105)], [0.015, 0.0115, 0.0095], 6, 1.3, (0.05, 0.42), (0.95, 0.95, 0.95), BARE)
    limb(m, [(0.17, 0.024, 0.026), (0.205, 0.034, 0.058)], [0.010, 0.0075], 5, 1.3, (0.05, 0.42), (0.95, 0.95, 0.95), BARE)
    return m, 60


def stick_b():
    """A shorter one that forks."""
    m, rng = Mesh(), random.Random(8)
    limb(m, [(-0.34, 0.020, 0.0), (-0.20, 0.022, 0.016), (-0.06, 0.024, 0.014), (0.06, 0.023, -0.006), (0.19, 0.021, -0.045), (0.32, 0.026, -0.070)],
         [0.0180, 0.0205, 0.0215, 0.0195, 0.0145, 0.0105], 7, 1.3, (0.45, 0.80), (0.92, 0.90, 0.88), BARE, bumps=0.07, rng=rng)
    limb(m, [(0.02, 0.023, 0.002), (0.12, 0.030, 0.050), (0.22, 0.034, 0.075), (0.30, 0.028, 0.125)], [0.0155, 0.0130, 0.0110, 0.0085], 6, 1.3, (0.45, 0.80), (0.92, 0.90, 0.88), BARE)
    limb(m, [(-0.15, 0.024, 0.014), (-0.115, 0.040, -0.022)], [0.0095, 0.0070], 5, 1.3, (0.45, 0.80), (0.88, 0.86, 0.84), BARE)
    return m, 60


FANS = [(0.0, 0.0, 20, 7), (0.16, 0.06, 95, 6), (-0.15, 0.10, 150, 6), (0.03, -0.17, 55, 6), (-0.12, -0.10, 118, 5)]   # where, which way the fan spreads, how many leaves


def flax(cut=False):
    """New Zealand flax: fans of tall leaves like swords. The cut one keeps its stumps and a few new leaves."""
    m, rng = Mesh(), random.Random(17)
    for x, z, az, count in FANS:
        along = heading(math.radians(az))
        for i in range(count):
            t = i / (count - 1) * 2 - 1    # -1 to 1 across the fan
            t += rng.uniform(-0.08, 0.08)
            off = heading(math.radians(az + 90)) * rng.uniform(-0.25, 0.25)
            way = along * (t if abs(t) > 0.05 else 0.05) + off * 0.5
            base = v3(x, -0.02, z) + along * t * 0.055
            old = abs(t) > 0.85 and rng.random() < 0.55
            rise = 88 - 30 * abs(t) - (14 if old else 0) + rng.uniform(-3, 3)
            long = rng.uniform(1.45, 1.95) * (1 - 0.20 * abs(t))
            wide = rng.uniform(0.046, 0.060)
            if cut:
                stop = rng.uniform(0.10, 0.19)
                blade(m, base, way, long, wide, rise, 10, rng, 2, 0.55, rng.uniform(0.85, 1.05), 0.15, 0, 0, stop=stop, dark=0.55, foot=0.8)
                k = len(m.c)
                for j in range(k - 3, k):   # the cut end is pale
                    m.c[j] = (1.15, 1.0, 0.0)
                continue
            blade(m, base, way, long, wide, rise, rng.uniform(38, 62) * (0.55 + 0.75 * abs(t)), rng, 8, 0.38, rng.uniform(0.78, 1.10), 0.85 if old else rng.uniform(0, 0.12),
                  0.8, 1.0, rng.uniform(0.62, 0.82) if rng.random() < 0.28 else None, rng.uniform(-0.55, 0.55), thin=2.7, foot=0.62)
    if cut:
        for i in range(5):   # new leaves in the middle
            a = i * 2.4 + 0.4
            blade(m, heading(a) * 0.05 + v3(0, -0.02, 0), heading(a), rng.uniform(0.34, 0.52), 0.034, 80, 26, rng, 4, 0.5, 1.05, 0.0, 0.2, 0.5, thin=2.4)
        for a in (0.9, 2.7, 4.6):   # dead ones left lying
            blade(m, heading(a) * 0.12 + v3(0, 0.03, 0), heading(a + 0.3), rng.uniform(0.75, 1.0), 0.048, 9, 12, rng, 5, 0.25, 0.9, 1.0, 0, 0, thin=2.5)
    else:
        for x, z, az, tall in ((0.03, 0.02, 1.1, 2.35), (-0.07, -0.05, 3.9, 2.05)):   # flower stalks, long finished
            tip = v3(x, tall, z) + heading(az) * 0.42
            path = [v3(x, 0, z), v3(x, tall * 0.5, z) + heading(az) * 0.10, tip]
            limb(m, path, [0.014, 0.011, 0.006], 5, 1.0, (0.3, 0.6), [(0.50, 1.0, 0.0), (0.46, 1.0, 0.5), (0.42, 1.0, 1.0)])
            for i in range(9):
                t = 0.56 + 0.05 * i
                at = path[1] * (1 - (t - 0.5) * 2) + path[2] * (t - 0.5) * 2
                q = az + (1.2 if i % 2 else -1.2)
                blade(m, at, heading(q), 0.13, 0.016, 48, 20, rng, 2, 0.8, 0.45, 1.0, 0, t)
    return m, 180, clump_light(own=0.6)


# ---------------------------------------------------------------- the sandbar

def palm_lean():
    """A palm that grew out over the water and then turned up to the light. Leans along +x."""
    rng = random.Random(33)
    m = Mesh()
    p, path, n = v3(0, -0.5, 0), [], 34
    for i in range(n + 1):
        t = i / n
        path.append(p.copy())
        a = math.radians(64 - 46 * t ** 0.8 - 4 * math.sin(t * 9))
        p = p + v3(math.sin(a), math.cos(a), 0.05 * math.sin(t * 5)) * 8.0 / n
    rings, us = [], []
    for i in range(n):
        a, b = path[i], path[i + 1]
        t = i / n
        r = 0.135 + 0.12 * math.exp(-t * 8) - 0.035 * t
        d = unit(b - a); side = unit(np.cross([0, 0, 1.0], d)); fwd = np.cross(d, side)
        for s, k in ((0.0, 0.93), (0.86, 1.08)):
            c = a + (b - a) * s
            rings.append([c + r * k * rng.uniform(0.97, 1.03) * (math.cos(q) * side + math.sin(q) * fwd) for q in np.linspace(0, 2 * math.pi, 10, endpoint=False)])
            us.append((i + s) * 0.235 / 1.2)
    m.loft(rings, us, [k / 10 * 0.8 for k in range(11)])
    palm_lean.path = path
    return m, 25


def panel_shade(rng, c, spread=0.06):
    k = rng.uniform(1 - spread, 1 + spread)
    return tuple(x * k for x in c)


def umbrella_cloth():
    """A faded beach umbrella. One panel has torn loose."""
    m, rng = Mesh(), random.Random(14)
    red, cream = (0.86, 0.34, 0.24), (0.95, 0.90, 0.76)
    n, big = 8, 1.22
    top = v3(0, 2.05, 0)
    def at(k, t, sag=0.0):
        a = 2 * math.pi * k / n
        r = big * t
        return v3(r * math.cos(a), 2.05 - 0.46 * t ** 1.7 - sag, r * math.sin(a))
    for k in range(n):
        colour = panel_shade(rng, red if k % 2 else cream)
        torn = k == 5
        steps = [0.0, 0.35, 0.7, 1.0]
        for i in range(3):
            if torn and i > 0:
                continue
            a, b, c, d = at(k, steps[i]), at(k + 1, steps[i]), at(k + 1, steps[i + 1]), at(k, steps[i + 1])
            mid0, mid1 = (a + b) / 2, (c + d) / 2 - v3(0, 0.030 * steps[i + 1], 0)
            quads = [(a, d, mid1, mid0), (mid0, mid1, c, b)] if i else [(a, d, mid1), (a, mid1, c)]
            for q in quads:
                uv = [(p[0] * 0.8, p[2] * 0.8) for p in q]
                m.add(q, [tuple(range(len(q)))], [uv], colour)
                m.add([p - v3(0, 0.012, 0) for p in q], [tuple(reversed(range(len(q))))], [list(reversed(uv))], tuple(x * 0.72 for x in colour))
        if not torn:      # the frill
            a, b = at(k, 1.0), at(k + 1, 1.0)
            mid = (a + b) / 2 - v3(0, 0.030, 0)
            low = [p * v3(1.02, 1, 1.02) - v3(0, h, 0) for p, h in ((a, 0.10), (mid, 0.17), (b, 0.10))]
            q = [a, low[0], low[1], mid, low[2], b]
            f = [(0, 1, 2, 3), (3, 2, 4, 5)]
            uv = [[(q[i][0], q[i][1]) for i in t] for t in f]
            m.add(q, f, uv, tuple(x * 0.95 for x in colour))
            m.add([p * v3(0.99, 1, 0.99) for p in q], [tuple(reversed(t)) for t in f], [list(reversed(u)) for u in uv], tuple(x * 0.7 for x in colour))
        else:             # a rag that hangs from the rib
            a, d = at(k, 0.35), at(k, 1.0)
            q = [a, d, d + v3(0.05, -0.42, 0.10), a + v3(0.10, -0.30, 0.16)]
            uv = [(p[0], p[1]) for p in q]
            m.add(q, [(0, 1, 2, 3), (3, 2, 1, 0)], [uv, list(reversed(uv))], colour)
    return m, 30


def umbrella_pole():
    m = Mesh()
    m.tube([(0, -0.5, 0), (0, 1.0, 0), (0, 2.12, 0)], 0.019, 7, 1.0, color=(0.86, 0.85, 0.80))
    m.tube([(0, 2.10, 0), (0, 2.18, 0)], [0.028, 0.012], 7, 1.0, color=(0.70, 0.30, 0.22))
    for k in range(8):
        a = 2 * math.pi * k / 8
        path = [(1.215 * t * math.cos(a), 2.05 - 0.46 * t ** 1.7 - 0.022, 1.215 * t * math.sin(a)) for t in (0.02, 0.4, 0.75, 1.0)]
        m.tube(path, 0.0075, 4, 1.0, color=(0.62, 0.62, 0.60))
        m.tube([(0, 1.62, 0), (0.55 * math.cos(a), 1.62 + 0.26, 0.55 * math.sin(a))], 0.006, 4, 1.0, color=(0.62, 0.62, 0.60))
    return m, 45


def rounded(wide, deep, corner, n=3):
    """A rectangle with round corners, as points on the ground."""
    pts = []
    for cx, cz, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((cx * (wide / 2 - corner) + corner * math.cos(a), cz * (deep / 2 - corner) + corner * math.sin(a)))
    return pts


def tub(m, levels, colours, corner=0.045, caps=True):
    """A box with round corners. levels: (height, width, depth)."""
    rings, us, cols, d = [], [], [], 0.0
    for i, ((y, w, dp), c) in enumerate(zip(levels, colours)):
        ring = [v3(x, y, z) for x, z in rounded(w, dp, corner)]
        rings.append(ring); d += 0 if i == 0 else abs(y - levels[i - 1][0]) + abs(w - levels[i - 1][1]) / 2
        us.append(d); cols += [c] * len(ring)
    n = len(rings[0])
    m.loft(rings, us, [k * 0.08 for k in range(n + 1)], cols, caps)


def cooler():
    """An ice box that has been in the sun for years."""
    m = Mesh()
    red, dark, lid, worn = (0.80, 0.22, 0.17), (0.56, 0.15, 0.13), (0.93, 0.91, 0.84), (0.80, 0.78, 0.72)
    tub(m, [(0.0, 0.54, 0.32), (0.03, 0.575, 0.355), (0.23, 0.60, 0.375), (0.24, 0.60, 0.375)], [dark, red, red, red])
    tub(m, [(0.235, 0.615, 0.39), (0.262, 0.625, 0.40), (0.262, 0.61, 0.385), (0.335, 0.60, 0.375), (0.352, 0.565, 0.34), (0.345, 0.50, 0.27), (0.350, 0.46, 0.23)],
        [worn, worn, lid, lid, lid, worn, lid])
    for s in (-1, 1):       # where the handle turns
        m.tube([(s * 0.295, 0.285, 0), (s * 0.335, 0.285, 0)], 0.030, 8, 1.0, color=worn)
    m.tube([(-0.325, 0.285, 0), (-0.328, 0.30, 0.15), (-0.28, 0.305, 0.222), (0, 0.307, 0.228), (0.28, 0.305, 0.222), (0.328, 0.30, 0.15), (0.325, 0.285, 0)], 0.0115, 6, 1.0, color=lid)
    m.box((0.10, 0.055, 0.014), (0, 0.232, 0.197), color=worn)
    m.box((0.16, 0.10, 0.008), (0.0, 0.13, 0.185), rot("x", -4), color=lid)
    m.tube([(0.22, 0.045, 0.165), (0.22, 0.045, 0.192)], 0.016, 7, 1.0, color=worn)
    return m, 40


def dinghy():
    """A clinker dinghy with a hole in it, bleached by the sun. The bow is at +x."""
    m, rng = Mesh(), random.Random(21)
    L, n, strakes = 3.1, 12, 5
    def section(t, side, s, inner=0.0):
        """t from stern to bow, s from keel to rail."""
        beam = 0.66 * (0.80 + 0.20 * math.sin(min(t / 0.45, 1) * math.pi / 2)) * (1 - max(0, (t - 0.45) / 0.55) ** 2.3 * 0.985)
        depth = 0.50 + 0.18 * t ** 2.2
        keel = 0.26 * max(0, (t - 0.72) / 0.28) ** 2
        a = s * math.pi / 2
        w = max((beam - inner) * math.sin(a) ** 0.80, 0.0)
        return v3((t - 0.5) * L + 0.12 * t * s, keel + inner * 0.6 + (depth - keel - inner * 0.4) * (1 - math.cos(a)) ** 0.92, side * max(w, 0.014 - inner * 0.0))
    blue, bare, white = (0.62, 0.80, 0.86), (0.96, 0.94, 0.90), (1.0, 0.99, 0.95)
    hole = {(1, 2, 5), (1, 2, 6), (1, 3, 6), (1, 3, 5), (1, 2, 7), (-1, 1, 3)}
    for side in (-1, 1):
        for k in range(strakes):
            s0, s1 = k / strakes, (k + 1) / strakes
            for i in range(n):
                if (side, k, i) in hole:
                    continue
                t0, t1 = i / n, (i + 1) / n
                q = [section(t0, side, s0), section(t1, side, s0), section(t1, side, s1), section(t0, side, s1)]
                lap = v3(0, -0.004, side * 0.020)
                q[0] = q[0] + lap; q[1] = q[1] + lap          # each plank laps over the one below
                if (side, k, i + 1) in hole or (side, k, i - 1) in hole:       # broken ends
                    j = (1, 2) if (side, k, i + 1) in hole else (0, 3)
                    q[j[0]] = q[j[0]] + v3(rng.uniform(-0.05, 0.07), 0, 0); q[j[1]] = q[j[1]] + v3(rng.uniform(-0.07, 0.05), 0, 0)
                c = panel_shade(rng, blue if k < 4 else white, 0.05) if rng.random() < 0.8 else bare
                uv = [((p[0]) * 0.45 + k * 0.21, k * 0.137 + h) for p, h in zip(q, (0.0, 0.0, 0.10, 0.10))]
                order = (0, 1, 2, 3) if side > 0 else (3, 2, 1, 0)
                # facing out
                nrm = np.cross(q[1] - q[0], q[3] - q[0])
                out = (q[0] + q[2]) / 2 - v3((t0 - 0.5) * L, 0.5, 0)
                f = (0, 1, 2, 3) if np.dot(nrm, out) > 0 else (3, 2, 1, 0)
                m.add(q, [f], [[uv[j] for j in f]], c)
                w = [section(t0, side, s0, 0.03), section(t1, side, s0, 0.03), section(t1, side, s1, 0.03), section(t0, side, s1, 0.03)]
                g = tuple(reversed(f))
                m.add(w, [g], [[uv[j] for j in g]], panel_shade(rng, (0.80, 0.77, 0.72), 0.06))
    for i in range(1, n, 2):         # ribs
        t = i / n
        path = [section(t, side, s, 0.045) for side, ss in ((-1, (1, 0.75, 0.5, 0.25, 0.05)), (1, (0.05, 0.25, 0.5, 0.75, 1))) for s in ss]
        m.tube(path, 0.017, 4, 0.5, (0.1, 0.16), (0.90, 0.88, 0.82))
    for side in (-1, 1):             # the rail
        m.tube([section(t, side, 1.0) + v3(0, 0.01, 0) for t in np.linspace(0, 1, 11)], 0.026, 5, 0.5, (0.3, 0.38), white)
    stern = [section(0, side, s) for side, ss in ((-1, (1, 0.8, 0.6, 0.4, 0.2)), (1, (0, 0.2, 0.4, 0.6, 0.8, 1))) for s in ss]
    uv = [(p[2] * 0.5, p[1] * 0.5) for p in stern]
    for dx, flip, c in ((0.0, False, blue), (0.03, True, (0.8, 0.77, 0.72))):
        q = [p + v3(dx, 0, 0) for p in stern]
        for i in range(1, len(q) - 1):
            f = (0, i, i + 1)
            a, b, d = (q[j] for j in f)
            if (np.cross(b - a, d - a)[0] > 0) != flip:
                f = tuple(reversed(f))
            m.add(q, [f], [[uv[j] for j in f]], c)
    m.tube([section(t, 1, 0.0) * v3(1, 1, 0) + v3(0, -0.012, 0) for t in np.linspace(0, 1, 10)] + [section(1, 1, 1) * v3(1, 1, 0) + v3(0.02, 0.05, 0)], 0.030, 5, 0.5, (0.5, 0.58), bare)
    for t, w in ((0.13, 0.26), (0.46, 0.22), (0.76, 0.20)):          # seats
        half = abs(section(t, 1, 0.78)[2])
        y = section(t, 1, 0.62)[1]
        m.box((w, 0.028, half * 1.92), ((t - 0.5) * L, y, 0), rot("x", 3 if t == 0.46 else 0), 0.5, (0.93, 0.91, 0.85), (0.1, 0.45))
    return m, 32


def driftwood_b():
    """A bleached log with the stumps of its roots."""
    m, rng = Mesh(), random.Random(3)
    path = [v3(-1.30, 0.17, 0.05), v3(-0.95, 0.15, 0.0), v3(-0.45, 0.13, -0.06), v3(0.1, 0.13, -0.05), v3(0.65, 0.15, 0.04), v3(1.15, 0.22, 0.16), v3(1.55, 0.33, 0.20)]
    limb(m, path, [0.165, 0.135, 0.120, 0.112, 0.098, 0.078, 0.048], 9, 0.7, (0.0, 0.7), (1, 1, 1), BARE, bumps=0.10, rng=rng)
    for a, long in ((0.4, 0.42), (1.5, 0.55), (2.6, 0.36), (4.3, 0.40), (5.4, 0.48)):
        d = v3(-0.45, math.sin(a) * 0.9, math.cos(a))
        s = path[0] + v3(0.06, 0, 0)
        limb(m, [s, s + d * long * 0.45, s + d * long + v3(-0.05, 0.03, 0)], [0.080, 0.050, 0.022], 6, 0.7, (0.2, 0.6), (0.96, 0.96, 0.95), BARE, bumps=0.1, rng=rng)
    limb(m, [v3(0.35, 0.15, 0), v3(0.52, 0.38, -0.22), v3(0.60, 0.52, -0.46)], [0.055, 0.036, 0.020], 6, 0.7, (0.2, 0.6), (0.98, 0.98, 0.97), BARE, bumps=0.1, rng=rng)
    limb(m, [v3(0.85, 0.18, 0.08), v3(1.02, 0.16, 0.34)], [0.038, 0.024], 6, 0.7, (0.2, 0.6), (0.98, 0.98, 0.97), BARE)
    return m, 50


def crab_hole():
    """A hole with the sand its owner threw out, in little balls."""
    m, rng = Mesh(), random.Random(9)
    sand, wet, dark = (0.80, 0.68, 0.50), (0.60, 0.49, 0.36), (0.05, 0.04, 0.04)
    n = 10
    rings, cols = [], []
    for r, y, c in ((0.030, 0.004, dark), (0.043, 0.010, wet), (0.066, 0.020, wet), (0.120, 0.005, sand), (0.150, -0.012, sand)):
        rings.append([v3(r * (1 + 0.10 * math.sin(k * 2.3 + r * 40)) * math.cos(2 * math.pi * k / n), y, r * math.sin(2 * math.pi * k / n)) for k in range(n)])
        cols += [c] * n
    m.loft(rings[::-1], [0] * 5, [0] * (n + 1), cols[::-1], caps=False)
    k = len(m.v)
    m.add([(0, 0.003, 0), *rings[0]], [(0, (i + 1) % n + 1, i + 1) for i in range(n)], [((0, 0),) * 3] * n, dark)
    for i in range(13):
        a, r = rng.uniform(-0.9, 1.4), rng.uniform(0.13, 0.42)
        s = rng.uniform(0.008, 0.015)
        c = v3(r * math.cos(a), s * 0.4, r * math.sin(a))
        p = [c + v3(s, 0, 0), c + v3(0, 0, s), c + v3(-s, 0, 0), c + v3(0, 0, -s), c + v3(0, s, 0)]
        m.add(p, [(0, 4, 1), (1, 4, 2), (2, 4, 3), (3, 4, 0)], [((0, 0),) * 3] * 4, wet if i % 3 else sand)
    # facing up
    for i, f in enumerate(m.f):
        a, b, c = (m.v[j] for j in f[:3])
        if np.cross(b - a, c - a)[1] < 0:
            m.f[i] = tuple(reversed(f)); m.t[i] = tuple(reversed(m.t[i]))
    return m, 40


def coil(m, turns, long, big, fat, colours, sides=7, steps=9, flat=1.0, open_end=1.0):
    """A shell that winds round itself, its point at +y."""
    n = int(turns * steps)
    path, rad, cols = [], [], []
    for i in range(n + 1):
        t = i / n                     # 0 at the point, 1 at the mouth
        a = turns * 2 * math.pi * t
        g = t ** 1.25
        path.append(v3(big * g * math.cos(a), long * (1 - g), big * g * math.sin(a)))
        rad.append(max(fat * g * (open_end if i == n else 1), 0.0015))
        cols.append(colours[int(t * 11) % len(colours)])
    m.tube(path, rad, sides, 1.0, color=[c for c in cols for _ in range(sides)] + [cols[0], (0.35, 0.16, 0.12)])


def shell_cone():
    m = Mesh()
    coil(m, 3.0, 0.075, 0.022, 0.026, [(0.93, 0.82, 0.66), (0.93, 0.82, 0.66), (0.72, 0.42, 0.26)], 6, 7)
    m.v = [rot("z", 98) @ p + v3(0.02, 0.036, 0) for p in m.v]
    return m, 60


def shell_spire():
    m = Mesh()
    coil(m, 5.0, 0.115, 0.012, 0.0145, [(0.90, 0.80, 0.70), (0.70, 0.50, 0.40)], 5, 6)
    m.v = [rot("z", 86) @ p + v3(0.05, 0.018, 0) for p in m.v]
    return m, 60


def shell_fan():
    """A scallop, hollow side down."""
    m = Mesh()
    ribs, cols, verts, faces = 14, [], [], []
    pink, pale = (0.90, 0.52, 0.42), (0.96, 0.86, 0.74)
    for j, r in enumerate((0.0, 0.35, 0.72, 1.0)):
        for i in range(ribs + 1):
            a = math.radians(-74 + 148 * i / ribs)
            q = 0.060 * r * (1 - 0.10 * abs(a) ** 2) * (1.05 if i % 2 else 0.97)
            verts.append(v3(q * math.sin(a), 0.026 * math.sin(min(r + 0.18, 1.0) * 2.6) * (0.45 + 0.55 * math.cos(a)) + (0.0028 * r if i % 2 else 0) - 0.004 * (r == 1.0), q * math.cos(a) - 0.024))
            cols.append(pink if (j + (i % 2)) % 2 else pale)
    for j in range(3):
        for i in range(ribs):
            a = j * (ribs + 1) + i
            faces.append((a, a + ribs + 1, a + ribs + 2, a + 1))
    m.add(verts, faces, [((0, 0),) * 4] * len(faces), cols)
    m.add([v3(-0.020, 0.010, -0.026), v3(0.020, 0.010, -0.026), v3(0.012, 0.013, -0.014), v3(-0.012, 0.013, -0.014)], [(0, 3, 2, 1)], [((0, 0),) * 4], pale)
    return m, 25


def starfish():
    m = Mesh()
    rust, dots = (0.86, 0.40, 0.16), (0.98, 0.72, 0.44)
    n = 5
    top, rim, cols = [v3(0, 0.026, 0)], [], [dots]
    for k in range(n * 2):
        a = math.pi * k / n
        arm = k % 2 == 0
        bend = 0.16 * math.sin(k * 1.9)
        for t, w in ((0.32, 0), (0.72, 0), (1.0, 0)) if arm else ((0.30, 0),):
            r = 0.105 * t
            q = a + bend * t * t
            top.append(v3(r * math.cos(q), 0.020 * (1 - t) + 0.006, r * math.sin(q))); cols.append(dots if arm and t < 0.9 else rust)
    # each arm is a ridge between two hollows
    m2 = Mesh()
    for k in range(n):
        a = 2 * math.pi * k / n
        bend = 0.16 * math.sin(k * 3.8)
        ridge = [v3(0, 0.026, 0)] + [v3(0.108 * t * math.cos(a + bend * t * t), 0.024 * (1 - t) + 0.008, 0.108 * t * math.sin(a + bend * t * t)) for t in (0.36, 0.70, 1.0)]
        for s in (-1, 1):
            edge = []
            for t, w in ((0.0, 0.0), (0.34, 0.030), (0.70, 0.020), (1.0, 0.006)):
                d = v3(math.cos(a + bend * t * t), 0, math.sin(a + bend * t * t)); side = v3(-d[2], 0, d[0]) * s
                h = a + s * math.pi / n
                edge.append(v3(0.034 * math.cos(h), 0.004, 0.034 * math.sin(h)) if t == 0 else d * 0.108 * t + side * w + v3(0, 0.002, 0))
            for i in range(3):
                f = [ridge[i], ridge[i + 1], edge[i + 1], edge[i]]
                order = (0, 1, 2, 3)
                if np.cross(f[1] - f[0], f[2] - f[0])[1] < 0:
                    order = (3, 2, 1, 0)
                m2.add(f, [order], [((0, 0),) * 4], [dots, dots, rust, rust])
    return m2, 50


def weed_line():
    """Seaweed the tide has left behind, about a metre and a half of it. It lies flat, one ribbon over another."""
    m, rng = Mesh(), random.Random(6)
    for i in range(26):
        base = v3(rng.uniform(-0.85, 0.75), 0.008 + 0.0011 * i, rng.gauss(0, 0.075))
        a = rng.choice([0, 0, math.pi]) + rng.gauss(0, 0.34)
        k = len(m.v)
        blade(m, base, heading(a), rng.uniform(0.34, 0.80), rng.uniform(0.016, 0.042), rng.uniform(0, 3), rng.uniform(1, 5), rng, 4, 0.04, rng.uniform(0.75, 1.25), rng.random() ** 1.5, 0, 0,
              thin=2.6, dark=0.95)
        bow = rng.uniform(-0.09, 0.09)
        n = len(m.v) - k
        for j in range(k, len(m.v)):      # wavy, and nothing may dig into the sand
            t = (j - k) / n
            m.v[j] = np.array(m.v[j]) + v3(0, 0, bow * math.sin(t * math.pi * 1.7))
            m.v[j][1] = max(m.v[j][1], 0.006 + 0.0011 * i) + (0.012 * math.sin(t * 9 + i) if i % 4 == 0 else 0)
    for i in range(7):                    # bladders and small bits
        c = v3(rng.uniform(-0.8, 0.8), 0.018, rng.gauss(0, 0.10))
        r = rng.uniform(0.012, 0.022)
        ring = [c + v3(r * math.cos(q), -0.012, r * math.sin(q)) for q in np.linspace(0, 2 * math.pi, 5, endpoint=False)]
        m.add([c + v3(0, r * 0.8, 0), *ring], [(0, j + 1, (j + 1) % 5 + 1) for j in range(5)], [((0.5, 0.5),) * 3] * 5, (0.8, 0.7, 0))
    return m, 180, lambda p, n: v3(0, 1, 0)


def grit_patch():
    """A low bank of sand and shell grit that has gathered on the rock. Somewhere to dig."""
    m, rng = Mesh(), random.Random(21)
    n, rings, cols = 22, [], []
    wob = [1 + 0.16 * math.sin(3 * a + 0.7) + 0.10 * math.sin(5 * a + 2.0) + rng.uniform(-0.04, 0.04) for a in np.linspace(0, 2 * math.pi, n, endpoint=False)]
    for t, y in ((1.0, -0.10), (0.94, 0.015), (0.74, 0.085), (0.45, 0.135), (0.16, 0.150)):
        rings.append([v3(1.55 * t * wob[k] * math.cos(2 * math.pi * k / n), y + (rng.uniform(-0.010, 0.012) if y > 0.05 else 0), 1.55 * t * wob[k] * math.sin(2 * math.pi * k / n)) for k in range(n)])
        cols += [(0, 0, 0.80 if t > 0.9 else 1.0)] * n
    verts = [p for r in rings for p in r] + [v3(0, 0.150, 0)]
    faces = [(j * n + k, (j + 1) * n + k, (j + 1) * n + (k + 1) % n, j * n + (k + 1) % n) for j in range(4) for k in range(n)]
    faces += [(4 * n + k, 5 * n, 4 * n + (k + 1) % n) for k in range(n)]
    m.add(verts, faces, [((0, 0),) * len(f) for f in faces], cols + [(0, 0, 1.0)])
    for i, f in enumerate(m.f):
        a, b, c = (np.asarray(m.v[j]) for j in f[:3])
        if np.cross(b - a, c - a)[1] < 0:
            m.f[i] = tuple(reversed(f)); m.t[i] = tuple(reversed(m.t[i]))
    return m, 60


def spinifex():
    """Dune grass: stiff thin leaves in every direction, and a seed head like a ball of spikes."""
    m, rng = Mesh(), random.Random(12)
    for i in range(46):
        a = rng.uniform(0, 2 * math.pi)
        blade(m, heading(a) * rng.uniform(0, 0.09) + v3(0, -0.02, 0), heading(a + rng.uniform(-0.4, 0.4)), rng.uniform(0.38, 0.78), rng.uniform(0.006, 0.010), rng.uniform(28, 86), rng.uniform(8, 46), rng, 3, 0.3,
              rng.uniform(0.8, 1.12), rng.uniform(0.1, 0.75), 0.3, 1.0, thin=2.0, dark=0.6)
    c = v3(0.10, 0.62, 0.05)
    limb(m, [v3(0.02, 0, 0), v3(0.06, 0.35, 0.02), c], 0.0045, 4, 1.0, (0.3, 0.6), (0.8, 0.7, 0.7))
    for i in range(26):
        y = 1 - 2 * (i + 0.5) / 26; r = math.sqrt(1 - y * y); a = i * 2.39996
        d = v3(r * math.cos(a), y, r * math.sin(a))
        s = unit(np.cross(d, [0.3, 1, 0.2])) * 0.005
        m.add([c - s, c + s, c + d * 0.115], [(0, 1, 2)], [((0, 0.3), (0, 0.7), (1, 0.5))], (1.05, 0.85, 0.8))
    return m, 180, clump_light(own=0.5)


def oval_leaf(m, base, way, long, wide, rise, rng, shade=1.0, dry=0.0, swing=1.0, curl=18, notch=0.0, segs=3, roll=0.0, cup=0.25, widest=0.5):
    """A rounded leaf. notch: how deeply its end is split. widest: how far along it is broadest."""
    way = unit(way)
    across = unit(np.cross(way, UP))
    p = np.asarray(base, float)
    n = segs
    verts, cols, faces, uvs = [], [], [], []
    for k in range(n + 1):
        t = k / n
        a = math.radians(rise - curl * t)
        d = way * math.cos(a) + UP * math.sin(a)
        up = np.cross(across, d)
        s = across * math.cos(roll) + up * math.sin(roll)
        if t <= widest:
            w = wide * math.sin(math.pi / 2 * min(1.0, (t + 0.10) / (widest + 0.10))) ** 0.8
        else:
            w = wide * max(0.0, 1 - ((t - widest) / (1 - widest)) ** 2.4) ** 0.6
        if notch and k == n:
            w = wide * 0.55
        lift = up * cup * w
        fork = d * notch * long if notch and k == n else 0
        verts += [p - s * w + lift + fork, p.copy(), p + s * w + lift + fork]
        cols += [(shade * (0.82 + 0.18 * t), dry, swing)] * 3
        if k < n:
            p = p + d * long / n
    for k in range(n):
        a, b = k * 3, (k + 1) * 3
        u0, u1 = k / n, (k + 1) / n
        faces += [(a, a + 1, b + 1, b), (a + 1, a + 2, b + 2, b + 1)]
        uvs += [((u0, 0), (u0, 0.5), (u1, 0.5), (u1, 0)), ((u0, 0.5), (u0, 1), (u1, 1), (u1, 0.5))]
    m.add(verts, faces, uvs, cols)


def vine_paths():
    rng = random.Random(4)
    runs = []
    for i in range(5):
        a = i * 1.3 + rng.uniform(-0.3, 0.3)
        p, path = heading(a) * 0.05, []
        for k in range(9):
            path.append(p + v3(0, 0.012, 0))
            a += rng.uniform(-0.45, 0.45)
            p = p + heading(a) * 0.24
        runs.append(path)
    return runs


def vine():
    """Beach morning glory: long runners over the sand, with leaves split like a goat's foot."""
    m, rng = Mesh(), random.Random(5)
    for path in vine_paths():
        limb(m, path, 0.008, 4, 1.0, (0.3, 0.7), (0.55, 0.75, 0.0))
        for k, p in enumerate(path[1:]):
            for s in (-1, 1):
                if rng.random() < 0.15:
                    continue
                d = unit(path[k + 1] - path[k])
                way = heading(math.atan2(d[2], d[0]) + s * rng.uniform(0.7, 1.5))
                foot = p + way * 0.05 + v3(0, 0.05, 0)
                oval_leaf(m, foot, way, rng.uniform(0.085, 0.13), rng.uniform(0.040, 0.056), rng.uniform(10, 50), rng, rng.uniform(0.8, 1.12), rng.random() ** 4, 0.3, 14, 0.16, 2, rng.uniform(-0.3, 0.3))
    return m, 180, lambda p, n: unit(v3(n[0], abs(n[1]) + 0.8, n[2]))


def vine_flowers():
    m, rng = Mesh(), random.Random(6)
    for path in vine_paths():
        for k in (3, 6):
            p = path[k] + v3(rng.uniform(-0.05, 0.05), 0.085, rng.uniform(-0.05, 0.05))
            trumpet(m, p, unit(v3(rng.uniform(-0.5, 0.5), 0.9, rng.uniform(-0.5, 0.5))), 0.042, 0.05, rng)
    return m, 180


def trumpet(m, p, way, big, long, rng, petals=5, dry=0.0):
    """A flower like a funnel. Green in the colour is how pale it is, so the throat glows."""
    side = unit(np.cross(way, v3(0.3, 0.2, 1))); up = np.cross(way, side)
    n = petals * 2
    rings = []
    for r, h in ((0.12, 0.0), (0.45, 0.72), (1.0, 1.0)):
        ring = []
        for k in range(n):
            a = 2 * math.pi * k / n
            q = big * r * (1.0 if k % 2 == 0 else (0.80 if r == 1.0 else 1.0))
            ring.append(p + way * long * (h - (0.12 if k % 2 == 0 and r == 1.0 else 0)) + (side * math.cos(a) + up * math.sin(a)) * q)
        rings.append(ring)
    cols = [(1.0, 0.9, 0.2)] * n + [(1.0, 0.35 + dry, 0.2)] * n + [(rng.uniform(0.85, 1.05), dry, 0.2)] * n
    m.loft(rings, [0.2, 0.5, 0.9], [0.2 + 0.6 * k / n for k in range(n + 1)], cols, caps=False)


# ---------------------------------------------------------------- Gull rocks

def nest():
    """Weed and twigs, trodden into a ring."""
    m, rng = Mesh(), random.Random(2)
    n = 12
    rings, cols = [], []
    for r, y in ((0.06, 0.012), (0.10, 0.022), (0.135, 0.070), (0.18, 0.080), (0.235, 0.045), (0.27, -0.01)):
        rings.append([v3((r + rng.uniform(-0.012, 0.012)) * math.cos(2 * math.pi * k / n), y + rng.uniform(-0.008, 0.008), (r + rng.uniform(-0.012, 0.012)) * math.sin(2 * math.pi * k / n)) for k in range(n)])
    m.loft(rings[::-1], [0, 0.05, 0.1, 0.14, 0.2, 0.25], [k / n for k in range(n + 1)], (0.86, 0.80, 0.62), caps=False)
    m.add([(0, 0.010, 0), *rings[0]], [(0, (i + 1) % n + 1, i + 1) for i in range(n)], [((0.3, 0.3), (0.35, 0.3), (0.3, 0.35))] * n, (0.5, 0.46, 0.38))
    for i, f in enumerate(m.f):
        a, b, c = (m.v[j] for j in f[:3])
        if np.dot(np.cross(b - a, c - a), unit(v3(a[0], 0.4, a[2]) if np.hypot(a[0], a[2]) > 0.16 else v3(-a[0], 0.5, -a[2]))) < 0:
            m.f[i] = tuple(reversed(f)); m.t[i] = tuple(reversed(m.t[i]))
    for i in range(26):
        a = rng.uniform(0, 2 * math.pi); r = rng.uniform(0.13, 0.23)
        d = heading(a + math.pi / 2 + rng.uniform(-0.7, 0.7)) * rng.uniform(0.07, 0.15)
        c = v3(r * math.cos(a), 0.074 + rng.uniform(-0.03, 0.02), r * math.sin(a))
        limb(m, [c - d + v3(0, rng.uniform(-0.02, 0.02), 0), c + d + v3(0, rng.uniform(-0.02, 0.03), 0)], rng.uniform(0.0035, 0.006), 3, 1.0, (0.1, 0.3), (1, 0.95, 0.8))
    return m, 50


def eggs():
    m = Mesh()
    for x, z, a, c in ((0.030, 0.012, 20, (0.62, 0.62, 0.46)), (-0.030, 0.020, 140, (0.56, 0.60, 0.48)), (0.002, -0.034, 260, (0.66, 0.62, 0.44))):
        rings, cols = [], []
        for t in (0.10, 0.30, 0.55, 0.78, 0.94):
            r = 0.0245 * math.sin(math.pi * t) ** 0.75 * (1.08 - 0.22 * t)
            rings.append([v3((t - 0.5) * 0.074, r * math.cos(q), r * math.sin(q)) for q in np.linspace(0, 2 * math.pi, 9, endpoint=False)])
            cols += [tuple(k * (0.45 if (j * 7 + int(t * 50)) % 4 == 0 else 1.0) for k in c) for j in range(9)]
        part = Mesh()
        part.loft(rings, [0] * 5, [0] * 10, cols)
        m.merge(part, rot("y", a), (x, 0.040, z))
    return m, 70


def float_ball(m, at, r, colour, band=None, sides=10):
    """A net float: a ball with a hole through it for the rope."""
    prof = [(0.22, -0.96), (0.62, -0.78), (0.93, -0.36), (1.0, 0.0), (0.93, 0.36), (0.62, 0.78), (0.22, 0.96)]
    rings = [[np.asarray(at, float) + v3(h * r, q * r * math.cos(a), q * r * math.sin(a)) for a in np.linspace(0, 2 * math.pi, sides, endpoint=False)] for q, h in prof]
    cols = []
    for q, h in prof:
        cols += [band if band and abs(h) < 0.1 else colour] * sides
    m.loft(rings, [i * 0.05 for i in range(7)], [k * 0.05 for k in range(sides + 1)], cols)


def net_floats():
    """What is left of the line along the top of a fishing net."""
    m = Mesh()
    orange, white = (0.93, 0.40, 0.12), (0.90, 0.88, 0.80)
    for i, (x, y, z) in enumerate(((-0.95, 0.09, 0.02), (-0.42, 0.10, 0.10), (0.10, 0.10, -0.04), (0.62, 0.09, 0.06), (1.05, 0.10, -0.08))):
        float_ball(m, (x, y, z), 0.095, white if i == 2 else orange)
    return m, 60


# ---------------------------------------------------------------- the list

MAKE = {
    "stick_a": stick_a, "stick_b": stick_b,
    "flax_full": lambda: flax(False), "flax_cut": lambda: flax(True),
    "palm_lean": palm_lean, "umbrella_cloth": umbrella_cloth, "umbrella_pole": umbrella_pole, "cooler": cooler, "dinghy": dinghy,
    "driftwood_b": driftwood_b, "crab_hole": crab_hole, "shell_cone": shell_cone, "shell_spire": shell_spire, "shell_fan": shell_fan,
    "starfish_shore": starfish, "weed_line": weed_line, "grit_patch": grit_patch, "spinifex": spinifex, "vine": vine, "vine_flowers": vine_flowers,
    "nest": nest, "eggs": eggs, "net_floats": net_floats,
}

if __name__ == "__main__":
    out, *names = sys.argv[1:]
    os.makedirs(out, exist_ok=True)
    for name in names or MAKE:
        got = MAKE[name]()
        path = os.path.join(out, name + ".obj")
        tris = got[0].save(path, got[1], got[2] if len(got) > 2 else None)
        if name == "palm_lean":      # where the trunk goes, for its solid shape and its crown
            open(path[:-4] + ".tip", "w").write(" ".join("%.3f" % x for k in (0, 9, 18, 27, 34) for x in palm_lean.path[k]))
        print(f"{name}: {tris} tris, {os.path.getsize(path) // 1024} KB")
