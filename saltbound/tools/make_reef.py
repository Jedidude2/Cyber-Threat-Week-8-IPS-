"""Corals, weed, sponges and the small animals that sit still on the bottom, each as a single piece.

Every kind has a near one and a plainer far one ("_far") for more than about ten metres away.
The colours here are mostly pale: the game gives every coral a tint of its own.

Usage:  python make_reef.py <output folder> [name ...]
"""
import concurrent.futures as cf
import math
import os
import sys
import numpy as np
from reef_kit import Piece, bend, lumps, mix, noise, ramp, rgb, smooth, turn, unit, upright

UP = np.array([0.0, 1.0, 0.0])


def way(az, tilt):
    """A direction: az round the compass, tilt down from straight up. Both in radians."""
    return np.array([math.cos(az) * math.sin(tilt), math.cos(tilt), math.sin(az) * math.sin(tilt)])


def shades(path, low, high, dark=0.45, pale=1.0):
    """Darker near the bottom, where little light gets in, and pale at the tips."""
    return np.repeat((dark + (pale - dark) * ramp(low, high, np.asarray(path)[:, 1]))[:, None], 3, 1)


# ---------------------------------------------------------------- branching corals

def staghorn(rng, far, spread_=1.0, stems=7, tall=0.62):
    m = Piece()
    tip = 0.0 if far else -1.7

    def grow(p, d, length, r, level, w):
        k = 3 if level == 2 else 2
        side = unit(np.cross(d, way(rng.uniform(0, 6.28), 1.2)))
        end = p + d * length + side * length * rng.uniform(-0.10, 0.10) + UP * length * 0.12
        path = bend(p, end, side * length * rng.uniform(-0.06, 0.06), k)
        c = shades(path, 0.0, tall * 0.95, 0.42, 1.0)
        rr = np.linspace(r, r * 0.80, k)
        last = level == 0
        if last:
            rr = np.linspace(r, r * 0.52, k)
            c[-1] = [1.0, 1.0, 1.0]
        own = np.zeros(k)
        if last:
            own[-1] = 0.67
        m.tube(path, rr * (1.45 if far else 1.12), 3 if far or last else 4, c, w, "polyp", (0.0, length * 2.6), 0.34, tip if last else 0.0, own=own)
        if level > 0:
            a0 = rng.uniform(0, 6.28)
            n = 2 if (far or rng.random() < 0.62) else 3
            for i in range(n):
                axis = unit(np.cross(d, way(a0 + i * 6.28 / n + rng.uniform(-0.4, 0.4), 1.3)))
                nd = unit(turn(axis, rng.uniform(0.42, 0.85)) @ d + UP * 0.32)
                at = path[-1] - d * r * 0.3 if i else path[-1] - d * length * rng.uniform(0.0, 0.25)
                grow(at, nd, length * rng.uniform(0.72, 0.95), r * 0.80, level - 1, w)
    for i in range(stems):
        az = i * 2.4 + rng.uniform(-0.3, 0.3)
        t = 0.15 + 0.95 * ((i + 0.5) / stems) ** 0.7
        p = np.array([math.cos(az), 0, math.sin(az)]) * 0.10 * spread_ * t + np.array([0, -0.05, 0])
        grow(p, way(az, t * 0.92 * spread_), tall * rng.uniform(0.34, 0.44), 0.034, 1 if far else 2, 0.0)
    return m


def bush(rng, far):
    """Cauliflower coral: a tight ball of short blunt knobs."""
    m = Piece()
    n = 7 if far else 13
    for i in range(n):
        az, t = i * 2.4, 1.25 * math.sqrt((i + 0.4) / n)
        d = way(az, t)
        a = d * 0.03 - UP * 0.04
        b = a + d * rng.uniform(0.17, 0.21)
        c = shades([a, b], 0.0, 0.17, 0.42, 0.9)
        m.tube([a, b], [0.030, 0.034] if not far else [0.05, 0.075], 3 if far else 4, c, 0, "polyp", (0, 0.35), 0.3, 1.0 if far else 0.0)
        if far:
            continue
        for k in range(3):
            e = unit(d + 0.75 * way(az + k * 2.09 + rng.uniform(-0.4, 0.4), 1.4) * rng.uniform(0.6, 1.0))
            q = b + e * rng.uniform(0.060, 0.090)
            m.tube([b - d * 0.015, q], [0.028, 0.037], 3, shades([b, q], 0.02, 0.2, 0.6, 1.0), 0, "polyp", (0.3, 0.55), 0.3, -0.8)
    return m


def table(rng, far):
    """A wide flat plate on a short foot, with stubby fingers all over the top."""
    m = Piece()
    rings, around = (3, 12) if far else (5, 22)
    a = np.linspace(0, 2 * np.pi, around + 1)
    ph = rng.uniform(0, 6.28, 4)
    rim = 0.88 + 0.075 * np.sin(3 * a + ph[0]) + 0.05 * np.sin(5 * a + ph[1]) + 0.035 * np.sin(11 * a + ph[2])
    rim[-1] = rim[0]
    r = np.linspace(0.02, 1.0, rings + 1)[:, None]
    x, z = np.cos(a)[None] * rim[None] * r, np.sin(a)[None] * rim[None] * r

    def top(x, z):
        q = np.hypot(x, z)
        return 0.46 + 0.085 * q ** 2 + 0.05 * np.sin(x * 3.1 + ph[3]) * np.cos(z * 2.7) + 0.02 * np.sin(x * 9 + z * 7)
    y = top(x, z)
    t = np.stack([0.5 + 0.49 * x / 1.05, 0.5 + 0.49 * z / 1.05], -1)
    tone = 0.62 + 0.30 * ramp(0.5, 1.0, np.broadcast_to(r, x.shape))
    m.grid(np.stack([x, y, z], -1), t, np.repeat(tone[..., None], 3, 2), 0, "polyp", True, flip=False)
    # underneath: it narrows down to the foot
    rr = np.array([1.0, 0.24, 0.14, 0.20])[:, None] if not far else np.array([1.0, 0.22, 0.18])[:, None]
    yy = np.array([-0.025, -0.15, -0.34, -0.56]) if not far else np.array([-0.02, -0.17, -0.56])
    ux, uz = np.cos(a)[None] * rim[None] * rr, np.sin(a)[None] * rim[None] * rr
    uy = top(ux, uz) * 0 + np.array([top(ux[0], uz[0]) if i == 0 else np.full(around + 1, 0.50) for i in range(len(yy))]) + yy[:, None]
    ut = np.stack(np.broadcast_arrays(np.linspace(0, 1, len(yy))[:, None], (np.linspace(0, 3.999, around + 1) % 1)[None]), -1)
    ut = np.stack(np.broadcast_arrays(np.linspace(0, 1, len(yy))[:, None], np.linspace(0, 1, around + 1)[None]), -1)
    shade = np.array([0.80, 0.36, 0.36, 0.36]) if not far else np.array([0.7, 0.36, 0.36])
    m.grid(np.stack([ux, uy, uz], -1), ut, np.repeat(np.repeat(shade[:, None], around + 1, 1)[..., None], 3, 2), 0, "ridge", True, flip=True)
    if not far:
        n = 104
        for i in range(n):
            q = math.sqrt((i + 0.5) / n)
            az = i * 2.39996 + rng.uniform(-0.1, 0.1)
            e = q * np.interp(az % (2 * np.pi), a, rim) * 0.985
            p = np.array([math.cos(az) * e, 0, math.sin(az) * e])
            p[1] = top(p[0], p[2])
            out = way(az, 0.25 + 1.0 * q ** 5)
            h = rng.uniform(0.050, 0.100)
            s = rng.uniform(0.024, 0.036)
            b = upright(out, rng.uniform(0, 6))
            ring = np.array([[math.cos(k * 2.0944), 0, math.sin(k * 2.0944)] for k in range(3)]) * s
            v = np.vstack([ring @ b.T + p - out * 0.01, p + out * h])
            c = np.vstack([np.full((3, 3), 0.62 + 0.18 * q), np.full((1, 3), 1.0)])
            m.add(v, [(1, 0, 3), (2, 1, 3), (0, 2, 3)], [(0.30, 0.3), (0.38, 0.3), (0.34, 0.36), (0.34, 0.33)], c, 0, unit(np.vstack([ring @ b.T * 30 + out * 0.4, out[None]])), "polyp", [0, 0, 0, 0.67])
    return m


# ---------------------------------------------------------------- lumps

def brain(rng, far):
    rings, around = (4, 9) if far else (9, 20)
    a = np.linspace(0, 2 * np.pi, around + 1)
    t = np.linspace(0.02, 1.0, rings + 1)
    seed = int(rng.integers(1000))
    phi = t[:, None] * 1.95                             # comes round under itself a little
    d = np.stack([np.sin(phi) * np.cos(a)[None], np.cos(phi) * np.ones_like(a)[None], np.sin(phi) * np.sin(a)[None]], -1)
    d[:, -1] = d[:, 0]
    r = 0.5 * (0.88 + 0.30 * (lumps(d * 1.3 + 5, 2, seed) - 0.35))
    p = d * r[..., None] * np.array([1.0, 0.80, 1.0]) + np.array([0, 0.10, 0])
    uv = np.stack([0.5 + 0.495 * t[:, None] * np.cos(a)[None], 0.5 + 0.495 * t[:, None] * np.sin(a)[None]], -1)
    tone = 0.45 + 0.55 * ramp(-0.05, 0.35, p[..., 1])
    m = Piece()
    m.grid(p, uv, np.repeat(tone[..., None], 3, 2), 0, "brain", True, flip=False)
    return m


def plates(rng, far):
    """Leafy coral: thin curling plates, one above the other, like an open cabbage."""
    m = Piece()
    leaves = 5 if far else 8
    for i in range(leaves):
        k = i / leaves
        az = i * 2.4 + rng.uniform(-0.3, 0.3)
        wide = rng.uniform(1.5, 2.1) * (1.25 if far else 1)
        size = 0.56 - 0.22 * k
        lift = 0.30 + 0.75 * k
        nu, nv = (2, 4) if far else (4, 8)
        u = np.linspace(0, 1, nu + 1)[:, None]
        v = np.linspace(-0.5, 0.5, nv + 1)[None]
        ang = az + v * wide * (0.35 + 0.65 * u)
        ph = rng.uniform(0, 6.28)
        ripple = np.sin(v * wide * 6.0 + ph) * 0.045 + np.sin(v * wide * 13.0 + ph * 2) * 0.018
        rad = 0.04 + size * u * (0.90 + 0.12 * np.cos(v * 9 + ph)) * (1 - 0.30 * (2 * v) ** 4)
        y = 0.02 + 0.13 * k + size * (u ** 1.35) * lift + ripple * u ** 1.5 * (0 if far else 1) + 0.05 * u * u * np.cos(v * 5)
        p = np.stack([np.cos(ang) * rad, np.broadcast_to(y, rad.shape), np.sin(ang) * rad], -1)
        t = np.stack(np.broadcast_arrays(u * 0.9 + 0.05, v + 0.5), -1)
        tone = 0.42 + 0.34 * u + 0.30 * ramp(0.86, 1.0, u)
        c = np.repeat(np.broadcast_to(tone, rad.shape)[..., None], 3, 2)
        m.grid(p, t, c, 0, "ridge")
    return m


def sponge(rng, far, count=8):
    """A cluster of open pipes."""
    m = Piece()
    for i in range(5 if far else count):
        az = i * 2.4 + rng.uniform(-0.3, 0.3)
        q = math.sqrt((i + 0.3) / count)
        d = way(az, 0.10 + 0.55 * q)
        tall = rng.uniform(0.48, 0.72) * (1.05 - 0.45 * q)
        a = np.array([math.cos(az), 0, math.sin(az)]) * 0.13 * q - UP * 0.04
        path = bend(a, a + d * tall, UP * -0.03, 2 if far else 4)
        r0 = rng.uniform(0.045, 0.058) * (1.15 if far else 1)
        r = r0 * np.linspace(0.8, 1.22, len(path)) + (0 if far else 0.004 * np.sin(np.arange(len(path)) * 2.2))
        c = shades(path, 0, 0.6, 0.5, 0.92)
        m.tube(path, r, 4 if far else 7, c, 0, "pores", (0, 1), 0.9)
        e = unit(path[-1] - path[-2])
        lip = [path[-1], path[-1] + e * 0.012, path[-1] - e * 0.01, path[-1] - e * (0.08 if far else 0.16)]
        m.tube(lip, [r[-1], r[-1] * 0.93, r[-1] * 0.74, r[-1] * 0.60], 4 if far else 7, np.array([[1.0] * 3, [1.0] * 3, [0.34] * 3, [0.07] * 3]), 0, "pores", (0.2, 0.5), 0.8)
        if far or i % 3:
            continue
    return m


def barrel(rng, far):
    """Barrel sponge: a big ribbed vase you could hide in."""
    around = 14 if far else 36
    a = np.linspace(0, 2 * np.pi, around + 1)
    prof = np.array([(0.26, -0.06), (0.36, 0.12), (0.43, 0.36), (0.44, 0.62), (0.38, 0.84), (0.335, 0.92), (0.29, 0.86), (0.25, 0.55), (0.10, 0.36)])
    if far:
        prof = prof[[0, 2, 4, 5, 7, 8]]
    rib = (1 + 0.075 * np.cos(a * around / 2)) if not far else np.ones_like(a)
    lean = rng.uniform(-0.1, 0.1, 2)
    p, c = [], []
    for i, (r, y) in enumerate(prof):
        inner = y < 0.9 and i > (3 if far else 5)
        k = rib if not inner else 1.0
        wob = 1 + 0.05 * np.sin(a * 2 + 1) + 0.03 * np.sin(a * 3 + y * 4)
        p.append(np.stack([np.cos(a) * r * k * wob + lean[0] * y, np.full_like(a, y) + 0.02 * np.sin(a * 3) * (y > 0.8), np.sin(a) * r * k * wob + lean[1] * y], -1))
        tone = 0.10 if i == len(prof) - 1 else (0.28 if inner else 0.50 + 0.42 * ramp(0, 0.8, y))
        shade = tone * (0.80 + 0.28 * (np.cos(a * around / 2) > 0)) if not inner and not far else np.full_like(a, tone)
        c.append(np.repeat(shade[:, None], 3, 1))
    p, c = np.array(p), np.array(c)
    t = np.stack(np.broadcast_arrays(np.linspace(0, 1, len(prof))[:, None], np.linspace(0, 1, around + 1)[None]), -1)
    m = Piece()
    m.grid(p, t, c, 0, "ridge", True, flip=True)
    return m


# ---------------------------------------------------------------- soft things

BALL = None


def ball(level=0):
    """A small many-sided ball: 20 faces, or 80 at level 1."""
    g = (1 + 5 ** 0.5) / 2
    v = unit(np.array([(-1, g, 0), (1, g, 0), (-1, -g, 0), (1, -g, 0), (0, -1, g), (0, 1, g), (0, -1, -g), (0, 1, -g), (g, 0, -1), (g, 0, 1), (-g, 0, -1), (-g, 0, 1)], float))
    f = np.array([(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)])
    for i in range(level):
        w, nf, seen = list(v), [], {}

        def mid(a, b):
            k = (min(a, b), max(a, b))
            if k not in seen:
                seen[k] = len(w); w.append(unit(w[a] + w[b]))
            return seen[k]
        for a, b, c in f:
            x, y, z = mid(a, b), mid(b, c), mid(c, a)
            nf += [(a, x, z), (b, y, x), (c, z, y), (x, y, z)]
        v, f = np.array(w), np.array(nf)
    return v, f


def carnation(rng, far):
    """Soft coral: a pale trunk that ends in puffs of bright little polyps."""
    m = Piece()
    bv, bf = ball()
    puffs = []

    def limb(p, d, length, r, level):
        q = p + d * length
        path = bend(p, q, way(rng.uniform(0, 6.28), 1.4) * length * 0.10, 2 if far else 3)
        w = ramp(0.05, 0.75, path[:, 1]) * 0.55
        tone = np.array([1.0, 0.86, 0.86]) * (0.60 + 0.35 * ramp(0, 0.4, path[:, 1]))[:, None]
        m.tube(path, np.linspace(r, r * 0.72, len(path)), 3 if far else 3 + level, tone, w, "flesh", (0, 0.8), 0.9)
        if level == 0:
            puffs.append((q, d))
            if not far:
                for k in range(2):
                    puffs.append((q - d * length * 0.35 * (k + 0.5) + way(rng.uniform(0, 6.28), 1.5) * r * 2.6, d))
            return
        for i in range(3):
            nd = unit(d * 0.9 + way(i * 2.09 + rng.uniform(-0.5, 0.5) + level, 1.15) * 0.95 + UP * 0.1)
            limb(q, nd, length * rng.uniform(0.62, 0.82), r * 0.62, level - 1)
    limb(np.array([0, -0.04, 0]), unit(np.array([0.06, 1, 0.03])), 0.23, 0.062, 1 if far else 2)
    for q, d in puffs:
        s = rng.uniform(0.056, 0.084) * (1.75 if far else 1.0)
        b = upright(d, rng.uniform(0, 6)) * np.array([1, 0.85, 1])
        jag = 1 + 0.32 * (noise(bv * 3 + q * 40, 4) - 0.5)
        v = (bv * jag[:, None] * s) @ b.T + q + d * s * 0.3
        tone = 0.62 + 0.42 * ramp(-0.6, 0.9, bv @ np.array([0.2, 0.9, 0.1]))
        c = np.stack([tone * 1.0, tone * 0.66, tone * 0.72], 1)
        t = np.stack([0.5 + bv[:, 0] * 0.09 + rng.uniform(-0.3, 0.3), 0.5 + bv[:, 2] * 0.09 + bv[:, 1] * 0.04 + rng.uniform(-0.3, 0.3)], 1)
        m.add(v, bf, t, c, 0.25 + 0.45 * ramp(0.05, 0.75, v[:, 1]), unit(bv @ b.T), "polyp")
    return m


def leather(rng, far):
    """Toadstool coral: a thick stalk under a cap folded like a skirt."""
    m = Piece()
    path = bend([0, -0.05, 0], [0.03, 0.26, 0.02], [0.03, 0, -0.02], 2 if far else 4)
    m.tube(path, np.array([0.10, 0.14]) if far else np.array([0.10, 0.092, 0.105, 0.15]), 5 if far else 10, shades(path, 0, 0.26, 0.45, 0.62), 0.05, "flesh", (0, 0.7), 1.0)
    rings, around = (2, 10) if far else (6, 34)
    a = np.linspace(0, 2 * np.pi, around + 1)
    r = np.linspace(0.02, 1, rings + 1)[:, None]
    ph = rng.uniform(0, 6.28, 3)
    fold = np.sin(5 * a + ph[0]) * 0.6 + np.sin(8 * a + ph[1]) * 0.4
    e = r ** 2.2
    rad = 0.34 * r * (1 + 0.10 * np.cos(5 * a + ph[0] + 1.2) * e)
    y = 0.30 + 0.05 * np.sin(r * 3.0) - 0.05 * e + 0.075 * fold * e * (0.4 if far else 1)
    p = np.stack([np.cos(a) * rad + 0.03, np.broadcast_to(y, rad.shape), np.sin(a) * rad + 0.02], -1)
    p[:, -1] = p[:, 0]
    t = np.stack([0.5 + 0.40 * r * np.cos(a), 0.5 + 0.40 * r * np.sin(a)], -1)
    tone = np.broadcast_to(0.70 + 0.30 * ramp(0.4, 1.0, r) + 0.10 * fold * e, rad.shape)
    m.grid(p, t, np.repeat(tone[..., None], 3, 2), np.broadcast_to(0.10 + 0.16 * e, rad.shape), "polyp", True)
    return m


def anemone(rng, far):
    """Long soft fingers round a mouth. The tint is for the fingers, and the tips stay pale."""
    m = Piece()
    k = 6 if far else 14
    m.tube([[0, -0.05, 0], [0, 0.07, 0], [0, 0.11, 0]], [0.13, 0.15, 0.19], k, np.array([[0.42, 0.26, 0.24], [0.62, 0.36, 0.30], [0.74, 0.50, 0.40]]), 0, "flesh", (0, 0.5), 1.0, own=1.0)
    a = np.linspace(0, 2 * np.pi, k + 1)
    r = np.array([0.01, 0.09, 0.19])[:, None]
    p = np.stack([np.cos(a)[None] * r, np.array([0.095, 0.12, 0.11])[:, None] * np.ones_like(a), np.sin(a)[None] * r], -1)
    m.grid(p, np.stack([0.5 + 2 * p[..., 0], 0.5 + 2 * p[..., 2]], -1), 0.5, 0, "flesh", True)
    n = 26 if far else 60
    for i in range(n):
        q = 0.38 + 0.62 * math.sqrt((i + 0.5) / n)
        az = i * 2.39996 + rng.uniform(-0.15, 0.15)
        b = np.array([math.cos(az) * 0.185 * q, 0.115, math.sin(az) * 0.185 * q])
        d = way(az, 0.15 + 1.12 * q ** 1.6 + rng.uniform(-0.12, 0.12))
        long = rng.uniform(0.19, 0.27) * (1.05 if far else 1)
        s = 3 if far else 4
        path = bend(b, b + d * long, UP * long * 0.16 + way(rng.uniform(0, 6.28), 1.5) * long * 0.08, s)
        w = np.linspace(0, 1, s) ** 1.2 * 0.85
        rr = np.array([0.020, 0.018, 0.013]) if far else np.array([0.0145, 0.0125, 0.0105, 0.0150])
        c = mix(np.array([0.52, 0.52, 0.52]), np.array([0.95, 0.95, 0.95]), np.linspace(0, 1, s)[:, None] ** 1.5)
        c[-1] = [1.0, 0.97, 0.90]
        own = np.zeros(s)
        own[-1] = 0.67
        m.tube(path, rr, 3, c, w, "flesh", (0, 0.4), 0.3, 0.0 if far else -0.9, own=own)
    return m


# ---------------------------------------------------------------- animals that stay put

def clam(rng, far):
    """Giant clam, its shell gaping, with bright lips. The lips take the tint and the shell hardly does."""
    m = Piece()
    folds = 5
    nu, nv = (10, 2) if far else (30, 6)
    u = np.linspace(0, 1, nu + 1)[None]
    v = np.linspace(0, 1, nv + 1)[:, None]
    wave = np.cos(u * folds * 2 * np.pi)
    span = np.sin(np.pi * np.clip(u, 0.0, 1.0)) ** 0.55
    white = np.array([0.93, 0.90, 0.80])
    for s in (-1, 1):
        x = (u - 0.5) * 0.74 * (0.45 + 0.55 * v ** 0.7)
        y = -0.06 + (0.40 * span + 0.05 * wave * s * 0.5) * v ** 0.75 + 0.03 * wave * s * v ** 2
        z = s * (0.03 + 0.20 * np.sin(v * 2.0) * (0.35 + 0.65 * span) - 0.055 * v) + 0.045 * wave * v ** 1.4
        p = np.stack(np.broadcast_arrays(x, y, z), -1)
        t = np.stack(np.broadcast_arrays(v, u), -1)
        tone = (0.52 + 0.36 * v) * (0.86 + 0.14 * wave * s)
        m.grid(p, t, tone[..., None] * white, 0, "ridge", flip=s > 0, own=1.0)
        lip = p[-1]
        k = np.linspace(0, 1, 2 if far else 4)[:, None, None]
        inner = lip * np.array([0.93, 1.0, 0]) + np.array([0, -0.045, s * 0.008])
        w = lip[None] * (1 - k) + inner[None] * k + np.array([0, 1, 0]) * (np.sin(k * np.pi) * 0.028)
        w = w + np.array([0, 0.008, 0]) + np.array([0, 0, -s]) * 0.012
        tint = mix(np.array([1.0, 1.0, 1.0]), np.array([0.45, 0.5, 0.62]), np.broadcast_to(k ** 1.5, w.shape[:2] + (1,)))
        m.grid(w, np.stack(np.broadcast_arrays(u, 0.1 + 0.4 * k[..., 0] + (0.5 if s > 0 else 0)), -1), tint, 0.0, "spots", flip=s < 0)
    return m


def urchin(rng, far):
    m = Piece()
    bv, bf = ball(0 if far else 1)
    m.add(bv * np.array([0.085, 0.065, 0.085]) + np.array([0, 0.055, 0]), bf, 0.5 + bv[:, [0, 2]] * 0.4, 0.16, 0, bv, "crust")
    n = 34 if far else 92
    for i in range(n):
        y = 1 - 1.55 * (i + 0.5) / n
        r = math.sqrt(max(0, 1 - y * y))
        d = unit(np.array([math.cos(i * 2.39996) * r, y, math.sin(i * 2.39996) * r]) + rng.normal(0, 0.06, 3))
        long = rng.uniform(0.17, 0.27) * (1 if y > -0.2 else 0.6)
        b = upright(d, rng.uniform(0, 6))
        s = 0.0085 if far else 0.0058
        ring = np.array([[math.cos(k * 2.0944), 0, math.sin(k * 2.0944)] for k in range(3)]) * s
        o = np.array([0, 0.055, 0]) + d * np.array([0.075, 0.055, 0.075])
        v = np.vstack([ring @ b.T + o, o + d * long])
        c = np.vstack([np.full((3, 3), 0.26), np.full((1, 3), 0.62)])
        m.add(v, [(1, 0, 3), (2, 1, 3), (0, 2, 3)], [(0.1, 0.4), (0.1, 0.5), (0.1, 0.6), (0.9, 0.5)], c, np.array([0, 0, 0, 0.12]), None, "flesh")
    return m


def starfish(rng, far, fat=0.045):
    m = Piece()
    for i in range(5):
        az = i * 1.2566 + 0.2
        d, s = np.array([math.cos(az), 0, math.sin(az)]), np.array([-math.sin(az), 0, math.cos(az)])
        k = 4 if far else 7
        e = np.linspace(0, 1, k)
        mid = d[None] * (0.02 + 0.17 * e[:, None]) + s[None] * (0.02 * np.sin(e * 3 + i))[:, None]
        half = fat * (1.0 - 0.62 * e ** 1.3); half[-1] = 0.010
        across = np.linspace(-1, 1, 3 if far else 5)
        p = mid[:, None] + s[None, None] * (half[:, None] * across[None])[..., None] + UP * ((half[:, None] * 0.72 * np.sqrt(np.clip(1 - across ** 2, 0, 1))[None]) + 0.004)[..., None]
        t = np.stack(np.broadcast_arrays(e[:, None] * 0.7 + 0.1, across[None] * 0.22 + 0.5), -1)
        tone = 0.62 + 0.38 * np.broadcast_to(1 - np.abs(across)[None] * 0.7, p.shape[:2])
        m.grid(p, t, np.repeat(tone[..., None], 3, 2), 0, "polyp")
    return m


# ---------------------------------------------------------------- weed

def kelp(rng, far, tall=9.4, stems=3):
    """Giant kelp: ropes that climb to the light, with a float and a long leaf every hand or two."""
    m = Piece()
    gold = np.array([1.0, 0.86, 0.36]); olive = np.array([0.70, 0.64, 0.24]); dark = np.array([0.42, 0.33, 0.16])
    for st in range(stems):
        az = st * 2.09 + rng.uniform(-0.4, 0.4)
        h = tall * (1.0 if st == 0 else rng.uniform(0.62, 0.95))
        k = 5 if far else 13
        e = np.linspace(0, 1, k)
        ph, off = rng.uniform(0, 6.28, 2), 0.12 + 0.25 * rng.random()
        path = np.stack([math.cos(az) * (0.05 + off * e) + 0.13 * np.sin(e * 7 + ph[0]), -0.1 + (h + 0.1) * e, math.sin(az) * (0.05 + off * e) + 0.13 * np.sin(e * 6 + ph[1])], -1)
        sway = path[:, 1].clip(0) / tall
        m.tube(path, np.linspace(0.026, 0.012, k) * (1.5 if far else 1), 3, mix(dark, olive, e[:, None]), sway, "flesh", (0, 0.99), 0.3)
        n = int(h / (0.55 if far else 0.25))
        for i in range(n):
            q = (i + 0.9 + rng.uniform(-0.2, 0.2)) / (n + 0.4)
            if q < 0.05 or q > 1:
                continue
            at = np.array([np.interp(q, e, path[:, j]) for j in range(3)])
            a = i * 2.5 + rng.uniform(-0.5, 0.5)
            d = way(a, rng.uniform(1.05, 1.55))
            long = rng.uniform(0.80, 1.25) * (0.75 + 0.45 * ramp(0.05, 0.75, q)) * (1.15 if far else 1)
            s = 3 if far else 4
            t = np.linspace(0, 1, s)
            droop = -0.62 * long * t ** 1.8 + 0.10 * long * np.sin(t * 5 + a) * t
            lp = at + d[None] * (long * t)[:, None] + UP * droop[:, None]
            side = unit(np.cross(d, UP))
            hang = 1.25 + 0.5 * math.sin(a * 1.7)                       # leaves hang on edge, like flags, more than they lie flat
            across = np.array([turn(d, hang + 0.5 * math.sin(3.0 * x + a)) @ side for x in t])
            wide = 0.108 * np.array([0.34, 1.0, 0.86, 0.06]) if s == 4 else 0.16 * np.array([0.40, 1.0, 0.08])
            tone = mix(olive, gold, ramp(0.2, 1.0, q) * 0.75 + 0.25 * t[:, None]) * rng.uniform(0.82, 1.12)
            w = np.clip(np.interp(lp[:, 1].clip(0), [0, tall], [0, 1]) + 0.10 * t, 0, 1)
            m.ribbon(lp, wide, across, tone, np.full(s, max(w[0], 0.02)) + 0.09 * t, "blade", (0.02, 0.98), 0.0 if far else 0.12)
            if not far:                              # the float
                bv = np.array([[0, 1, 0], [1, 0, 0], [-0.5, 0, 0.87], [-0.5, 0, -0.87], [0, -1, 0]], float)
                bf = [(0, 2, 1), (0, 3, 2), (0, 1, 3), (4, 1, 2), (4, 2, 3), (4, 3, 1)]
                b = upright(d)
                m.add((bv * np.array([0.026, 0.055, 0.026])) @ b.T + at + d * 0.045, bf, 0.5 + bv[:, [0, 2]] * 0.3, gold * 0.95, w[0], bv @ b.T, "flesh")
    # the holdfast: a knot of roots on the rock
    for i in range(3 if far else 9):
        a = i * 2.4
        m.tube(bend([0, 0.10, 0], [math.cos(a) * 0.16, -0.05, math.sin(a) * 0.16], [0, 0.05, 0], 2 if far else 3), 0.022, 3, dark, 0, "flesh", (0, 0.4), 0.3)
    return m


def kelp_cut(rng, far):
    """What is left after the harvest: a knot of roots and three short stumps with a few leaves."""
    return kelp(rng, far, 1.05, 3)


def sea_grass(rng, far, blades=15, tall=0.52):
    m = Piece()
    lo, hi, old = np.array([0.20, 0.33, 0.13]), np.array([0.60, 0.80, 0.27]), np.array([0.74, 0.62, 0.30])
    for i in range(6 if far else blades):
        az, r = i * 2.4 + rng.uniform(-0.4, 0.4), 0.15 * math.sqrt((i + 0.4) / blades) * (1.5 if far else 1)
        b = np.array([math.cos(az) * r, -0.03, math.sin(az) * r])
        h = tall * rng.uniform(0.65, 1.15)
        lean = rng.uniform(0.10, 0.42)
        out = np.array([math.cos(az + rng.uniform(-0.8, 0.8)), 0, math.sin(az + rng.uniform(-0.8, 0.8))])
        k = 3 if far else 4
        e = np.linspace(0, 1, k)
        p = b + UP * (h * (e - 0.15 * e * e))[:, None] + out * (h * lean * e ** 1.8)[:, None]
        side = unit(np.cross(out, UP))
        wide = 0.032 * np.array([0.8, 1.0, 0.12]) if far else 0.0155 * np.array([0.8, 1.0, 0.9, 0.12])
        tip = old if rng.random() < 0.3 else hi
        c = mix(lo, tip, e[:, None] ** 0.8) * rng.uniform(0.8, 1.1)
        m.ribbon(p, wide, side, c, e ** 1.1 * 0.55, "grass", (0.02, 0.98))
    return m


def wrack(rng, far):
    """Brown weed that grows on rocks: forked straps with little floats."""
    m = Piece()
    low, high = np.array([0.36, 0.26, 0.10]), np.array([0.86, 0.66, 0.24])
    n = 6 if far else 15
    for i in range(n):
        az, q = i * 2.4 + rng.uniform(-0.3, 0.3), math.sqrt((i + 0.5) / n)
        d = way(az, 0.25 + 0.95 * q)
        long = rng.uniform(0.42, 0.72)
        k = 3 if far else 5
        e = np.linspace(0, 1, k)
        p = np.array([math.cos(az), 0, math.sin(az)]) * 0.05 * q + d * (long * e)[:, None] + UP * (0.10 * long * np.sin(e * 4 + i) * e)[:, None]
        side = unit(np.cross(d, UP) + 0.4 * way(rng.uniform(0, 6), 1.0))
        c = mix(low, high, e[:, None]) * rng.uniform(0.8, 1.1)
        w = e * 0.7 * long / 0.72
        m.ribbon(p, (0.045 if far else 0.026) * np.array([0.6, 1.0, 1.0, 0.9, 0.5])[[0, 2, 4] if far else slice(None)], side, c, w, "frond", (0, 1))
        if far:
            continue
        for s in (-1, 1):                             # each strap forks near its end
            j = 2 + (i % 2)
            nd = unit(d + side * s * 0.65)
            fp = p[j] + nd * (long * 0.42 * np.linspace(0, 1, 3))[:, None] + UP * (0.03 * np.linspace(0, 1, 3))[:, None]
            m.ribbon(fp, [0.020, 0.023, 0.008], unit(np.cross(nd, UP) + side * 0.3), mix(c[j], high, np.linspace(0, 1, 3)[:, None]), w[j] + 0.2 * np.linspace(0, 1, 3), "frond", (0.4, 1))
            bv = np.array([[0, 1, 0], [1, 0, 0], [0, 0, 1], [-1, 0, 0], [0, 0, -1], [0, -1, 0]], float) * 0.017
            bf = [(0, 2, 1), (0, 3, 2), (0, 4, 3), (0, 1, 4), (5, 1, 2), (5, 2, 3), (5, 3, 4), (5, 4, 1)]
            m.add(bv + fp[1] + nd * 0.02, bf, np.full((6, 2), 0.5), high * 0.95, w[j] + 0.1, unit(bv), "flesh")
    return m


def fan(rng, far):
    """A sheet for the lace picture, cupped a little. The holes come from the picture."""
    m = Piece()
    k = 3 if far else 7
    u, v = np.meshgrid(np.linspace(0, 1, k), np.linspace(0, 1, k), indexing="ij")
    x = (v - 0.5) * 1.30
    y = u * 1.30 - 0.03
    z = 0.10 * (x / 0.65) ** 2 + 0.06 * np.sin(x * 4 + 1) * u + 0.05 * u * u
    tone = 0.72 + 0.28 * u
    m.grid(np.stack([x, y, z], -1), np.stack([v, 1 - u], -1), np.repeat(tone[..., None], 3, 2), 0.42 * u ** 1.3)
    if not far:      # a foot that is really round
        m.tube([[0, -0.08, 0.0], [0.0, 0.08, 0.002], [0.012, 0.24, 0.012]], [0.035, 0.022, 0.014], 5, 0.75, np.array([0, 0.0, 0.06]), None, (0.44, 0.46), 0.02)
        # its place on the picture is the solid stalk
        m.t[-1][:] = np.array([0.503, 0.93])
    return m


# ---------------------------------------------------------------- bits and pieces

def rubble(rng, far):
    m = Piece()
    bv, bf = ball()
    for i in range(6 if far else 11):               # lumps
        az, r = rng.uniform(0, 6.28), 0.42 * math.sqrt(rng.random())
        s = rng.uniform(0.035, 0.085)
        jag = 1 + 0.7 * (noise(bv * 2.1 + i * 9, 3) - 0.5)
        b = upright(way(az, rng.uniform(0, 1)), az)
        v = (bv * jag[:, None] * s * np.array([1.2, 0.62, 0.9])) @ b.T + np.array([math.cos(az) * r, s * 0.25, math.sin(az) * r])
        m.add(v, bf, 0.5 + bv[:, [0, 2]] * 0.13 + rng.uniform(-0.3, 0.3, 2), rng.uniform(0.62, 0.95), 0, None, "crust")
    for i in range(3 if far else 10):                # snapped fingers of coral
        az, r = rng.uniform(0, 6.28), 0.46 * math.sqrt(rng.random())
        d = way(rng.uniform(0, 6.28), rng.uniform(1.25, 1.5))
        a = np.array([math.cos(az) * r, 0.012, math.sin(az) * r])
        m.tube([a - d * 0.02, a + d * rng.uniform(0.10, 0.2)], [0.017, 0.011], 3 if far else 5, rng.uniform(0.75, 1.0), 0, "polyp", (0.1, 0.5), 0.3, 1.0)
    return m


def cups(rng, far):
    """Sun coral: a crust of open orange cups. It likes the dark."""
    m = Piece()
    n = 7 if far else 19
    for i in range(n):
        q = math.sqrt((i + 0.4) / n)
        az = i * 2.4
        d = way(az, 0.75 * q)
        a = np.array([math.cos(az), 0, math.sin(az)]) * 0.17 * q - UP * 0.02
        long, r = rng.uniform(0.055, 0.095), rng.uniform(0.024, 0.032) * (1.5 if far else 1)
        k = 4 if far else 6
        m.tube([a, a + d * long], [r * 0.7, r], k, np.array([[0.55] * 3, [0.95] * 3]), 0, "ridge", (0, 0.4), 0.8)
        m.tube([a + d * long, a + d * (long + 0.006), a + d * (long - 0.012)], [r, r * 0.80, r * 0.1], k, np.array([[1.0] * 3, [1.0, 1.0, 0.9], [0.55, 0.40, 0.40]]), 0.05, "flesh", (0, 0.2), 0.8)
        if far:
            continue
        for j in range(8):                           # a crown of short feelers
            e = j * 0.785
            s = way(e, 0.7)
            b = upright(d)
            p = a + d * (long + 0.004) + b @ np.array([math.cos(e) * r * 0.72, 0, math.sin(e) * r * 0.72])
            o = p + b @ s * 0.030
            side = unit(np.cross(b @ s, d)) * 0.0042
            m.add([p - side, p + side, o], [(0, 1, 2)], [(0.1, 0.1), (0.1, 0.2), (0.3, 0.15)], [[0.95, 0.9, 0.7]] * 2 + [[1, 1, 0.85]], np.array([0, 0, 0.25]), np.repeat(d[None], 3, 0), "flesh")
    return m


def stone(rng, far, flat=0.72):
    """A sea-worn rock. shaders/reef_rock.gdshader paints it: red is how much grows on it, blue is shade."""
    bv, bf = ball(1 if far else 2)
    seed = int(rng.integers(999))
    r = 0.62 + 0.75 * (lumps(bv * 1.15 + 7, 2, seed) - 0.5) + 0.22 * (lumps(bv * 3.4 + 3, 2, seed + 1) - 0.5)
    r = r * (1 - 0.22 * ramp(0.35, 0.75, np.abs(bv @ unit(rng.normal(size=3)))))    # a broken face or two
    p = bv * r[:, None] * np.array([1.0, flat, 0.86]) + np.array([0, 0.12, 0])
    n = smooth(p, bf)
    c = np.stack([np.clip(0.15 + 0.9 * lumps(p * 2.2 + 11, 2, seed + 2) * ramp(-0.3, 0.6, n[:, 1]), 0, 1), np.zeros(len(p)), 0.45 + 0.55 * ramp(-0.15, 0.35, p[:, 1])], 1)
    m = Piece()
    m.add(p, bf, p[:, [0, 2]] * 0.5 + 0.5, c, 0, n)
    return m


def eel_hole(rng, far):
    """A burrow in the coral, 25 cm wide, that looks out along -z. Painted like the rock: red is growth and blue is shade."""
    m = Piece()
    around, seed = (9 if far else 18), 5
    a = np.linspace(0, 2 * np.pi, around + 1)
    prof = [(0.60, 0.26), (0.46, 0.06), (0.30, -0.10), (0.185, -0.165), (0.130, -0.13), (0.118, 0.02), (0.122, 0.30), (0.05, 0.42)]    # radius, z
    if far:
        prof = [prof[i] for i in (0, 2, 3, 4, 7)]
    p, c = [], []
    for i, (r, z) in enumerate(prof):
        inside = r < 0.14
        d = np.stack([np.cos(a), np.sin(a), np.full_like(a, z)], -1)
        bump = 0.0 if inside else (lumps(d * 1.9 + 4, 2, seed) - 0.5) * 0.42 * r
        rr = r + bump
        zz = z + (0 if inside else (lumps(d * 2.3 + 9, 2, seed + 1) - 0.5) * 0.12)
        q = np.stack([np.cos(a) * rr, np.sin(a) * rr * (0.92 if inside else 1.0), np.broadcast_to(zz, a.shape)], -1)
        q[-1] = q[0]
        p.append(q)
        dark = [0.75, 0.95, 1.0, 1.0, 0.62, 0.20, 0.03, 0.0][[0, 1, 2, 3, 4, 5, 6, 7][i] if not far else [0, 2, 3, 4, 7][i]]
        g = 0.0 if inside else 0.45 + 0.7 * lumps(d * 2.2 + 30, 2, 8)
        c.append(np.stack([np.broadcast_to(g, a.shape), np.zeros_like(a), np.full_like(a, dark)], -1))
    m.grid(np.array(p), np.full((len(prof), around + 1, 2), 0.5), np.array(c), 0, None, True, flip=True)
    return m


def fish_nest(rng, far):
    """A ring of sand that a fish has blown up round its eggs, 1.7 m across. Painted like the rock."""
    m = Piece()
    k = 14 if far else 26
    a = np.linspace(0, 2 * np.pi, k + 1)
    p, c, uv = [], [], []
    for r, h, s in ((0.0, 0.015, 0.75), (0.30, 0.02, 0.8), (0.52, 0.06, 0.9), (0.68, 0.155, 1.0), (0.80, 0.150, 1.0), (0.98, 0.04, 1.0), (1.18, -0.10, 1.0)):
        rr = r * (1 + 0.10 * np.sin(3 * a + 1) + 0.05 * np.sin(7 * a))
        rr[-1] = rr[0]
        q = np.stack([np.cos(a) * rr, h + 0.03 * np.sin(5 * a + r * 9) * (r > 0.4), np.sin(a) * rr], -1)
        q[-1] = q[0]
        p.append(q)
        c.append(np.stack([np.zeros_like(a), np.ones_like(a), np.full_like(a, s)], -1))
    m.grid(np.array(p), np.full((7, k + 1, 2), 0.5), np.array(c), 0, None, True, flip=True)
    return m


# name: (maker, seed, more)
PIECES = {
    "staghorn_a": (staghorn, 3, {}), "staghorn_b": (staghorn, 12, dict(spread_=1.28, stems=7, tall=0.48)), "bush_coral": (bush, 5, {}),
    "table_coral": (table, 4, {}), "brain_coral": (brain, 6, {}), "plate_coral": (plates, 9, {}), "tube_sponge": (sponge, 2, {}), "barrel_sponge": (barrel, 8, {}),
    "carnation_coral": (carnation, 7, {}), "leather_coral": (leather, 3, {}), "anemone": (anemone, 11, {}), "clam": (clam, 2, {}), "urchin": (urchin, 5, {}),
    "starfish": (starfish, 1, {}), "kelp": (kelp, 21, {}), "kelp_b": (kelp, 34, dict(tall=8.4, stems=2)), "kelp_cut": (kelp_cut, 5, {}), "sea_grass": (sea_grass, 6, {}),
    "sea_grass_long": (sea_grass, 16, dict(blades=12, tall=0.95)), "brown_weed": (wrack, 4, {}), "sea_fan": (fan, 1, {}), "rubble": (rubble, 9, {}), "sun_coral": (cups, 3, {}),
    "sea_stone_a": (stone, 3, {}), "sea_stone_b": (stone, 14, dict(flat=0.95)), "sea_stone_c": (stone, 27, dict(flat=0.5)),
    "eel_hole": (eel_hole, 1, {}), "fish_nest": (fish_nest, 1, {}),
}
NO_FAR = ("starfish",)


def build(job):
    name, far, out = job
    make, seed, more = PIECES[name]
    m = make(np.random.default_rng(seed), far, **more)
    title = name + ("_far" if far else "")
    path = os.path.join(out, title + ".obj")
    tris = m.save(path)
    return f"{title}: {tris} tris, {os.path.getsize(path) // 1024} KB"


if __name__ == "__main__":
    out, *names = sys.argv[1:]
    os.makedirs(out, exist_ok=True)
    jobs = [(n, far, out) for n in names or PIECES for far in (False, True) if not (far and n in NO_FAR)]
    with cf.ProcessPoolExecutor(min(3, os.cpu_count() or 1)) as ex:
        for line in ex.map(build, jobs):
            print(line)
