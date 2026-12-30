"""The arch, the vanishing sandbar and the bones of the ship that lies on it. make_sites.py calls this.

The arch is worked out as a solid in a block of small cells, skinned, and cut down in Blender, the way gull_rocks.py does it.
Everything is in metres from the middle of the place. +z looks towards home.
"""
import math
import numpy as np
from scipy import ndimage as ndi
import gull_rocks as G
import island as I
from site_kit import Site, bumps, ground, ring, rod, turn, unit

UP = np.array([0, 1.0, 0])
CELL = 0.36
LOW, HIGH = np.array([-25.0, -12.2, -12.5]), np.array([24.0, 21.5, 12.5])
TRIANGLES = 15000
HOLE = dict(x=1.0, half=8.3, tall=12.6)                  # what you sail through: 16 m wide at the water and 12 m high
LEDGE = dict(x=-9.2, z=3.6, y=1.25)                      # a shelf inside the big leg, just above the waves


def rock():
    """Less than nothing inside the rock, more outside, about in metres."""
    G.CELL, G.LOW, G.HIGH = CELL, LOW, HIGH
    axes, (x, y, z) = G.grid()
    tilt = y + 0.13 * x - 0.04 * z                         # the beds of rock lean, and the whole arch with them
    layer = G.beds(tilt, 9) * 1.35

    def leg(cx, cz, lean, shape, wide, sides, turned):
        hs, rs = zip(*shape)
        s = dict(at=(cx, cz), lean=lean, sides=sides, turn=turned, wide=wide)
        return G.sided(s, x, y, z) - np.interp(y, hs, rs).astype(np.float32), hs[-1]
    f = np.full(x.shape, 99.0, np.float32)
    for cx, cz, lean, shape, wide, sides, turned in (
            (-14.0, 0.0, (0.10, 0.0), [(-12, 9.5), (-6, 7.4), (-1, 6.2), (2, 5.7), (8, 5.5), (13, 5.2), (17, 4.4), (20.2, 2.6)], 1.05, 7, 0.4),
            (14.2, -0.6, (-0.16, 0.0), [(-12, 7.6), (-6, 5.6), (-1, 4.4), (2, 3.9), (7, 3.7), (11, 3.9), (14.4, 3.2)], 0.95, 6, 0.9)):
        d, top = leg(cx, cz, lean, shape, wide, sides, turned)
        f = np.minimum(f, np.maximum(d + layer * np.clip((y + 2) / 3, 0, 1), y - top - 0.05 * x))
    # the span, thickest over the big leg
    crown = np.interp(x, [-16, -8, 0, 8, 16], [19.6, 18.2, 16.6, 15.2, 13.6])
    span = np.maximum.reduce([np.abs(z - 0.3 - 0.04 * x) - np.interp(x, [-14, 0, 14], [4.6, 3.5, 3.0]) - 0.10 * (y - 13), y - crown, np.abs(x) - 15.5, 5.0 - y])
    f = np.minimum(f, span + layer * 0.9)
    # a stack that has parted from it, and two low ones
    for cx, cz, lean, shape, wide, sides, turned in (
            (20.6, 3.8, (0.05, 0.05), [(-12, 5.2), (-6, 3.6), (0, 2.4), (4, 1.9), (7.6, 1.1)], 1.0, 5, 0.2),
            (-21.0, 5.6, (0, 0), [(-12, 5.0), (-5, 3.2), (0, 2.0), (2.6, 1.1)], 1.2, 5, 0.7),
            (12.5, 8.0, (0, 0), [(-12, 4.2), (-5, 2.6), (0, 1.6), (1.5, 0.9)], 1.3, 5, 1.2)):
        d, top = leg(cx, cz, lean, shape, wide, sides, turned)
        f = np.minimum(f, np.maximum(d + layer * 0.5, y - top))
    near = np.abs(f) < 1.5
    b = np.full(x.shape, 0.5, np.float32)
    b[near] = G.blocks(x[near], y[near] + 0.13 * x[near], z[near], (2.6, 1.5, 2.6), 7)
    f = f - (b - 0.5) * 1.05 * np.where(y > -2, 1, 0.6)
    f = f + (I.fbm(x / 3.4 + 0.3 * y, z / 3.4 - 0.27 * y, 2, 31).astype(np.float32) - 0.5) * 0.8
    # the hole. It leans like the beds do, and the channel under it stays deep
    e = np.hypot((x - HOLE["x"] + 0.10 * y) / HOLE["half"], np.maximum(y + 0.5, 0) / HOLE["tall"]) - 1.0
    e = e * 5.0 + (b - 0.5) * 0.8 + (I.fbm(z / 2.6 + y * 0.3, x / 2.6, 2, 17).astype(np.float32) - 0.5) * 0.8
    f = np.maximum(f, -np.maximum(e, -(y + 5.4) * 0.9))
    # a shelf to climb out on in the big leg, with a hollow behind it
    k = LEDGE
    d = np.maximum.reduce([np.abs(x - k["x"] + 0.6) - 2.1, np.abs(z - k["z"]) - 1.7, y - k["y"], -6.5 - y])
    f = np.minimum(f, d + (b - 0.5) * 0.10)
    room = np.maximum.reduce([np.hypot((x - k["x"] + 1.0) / 2.6, (z - k["z"]) / 2.0) - 1.0, k["y"] - y, y - k["y"] - 2.5 + 0.5 * np.abs(z - k["z"])])
    f = np.maximum(f, -(room * 1.6))
    return axes, f.astype(np.float32), b


def carve(path, blender):
    axes, f, _ = rock()
    lab, n = ndi.label(f < 0)
    size = ndi.sum(np.ones_like(f), lab, range(1, n + 1))
    for i, s in enumerate(size):
        if s < 1500:
            f[lab == i + 1] = 1.0
    ins = f < 0
    f[:, 0, :] = np.maximum(f[:, 0, :], 0.05)
    P, Q = G.skin(f)
    print("arch skin", len(P), "points", len(Q) * 2, "triangles")
    ys = axes[1]
    thick = ndi.gaussian_filter(ins.astype(np.float32), 1.0 / CELL)
    up = ins & ~np.roll(ins, -1, 1)
    up[:, -1, :] = False
    perch = up * np.clip((ys[None, :, None] - 2.4) / 2.0, 0, 1) * np.clip((0.62 - thick) / 0.12, 0, 1)
    white = ndi.gaussian_filter(perch.astype(np.float32), (0.35 / CELL, 0.1, 0.35 / CELL)) * 2.0
    run, last = np.zeros_like(white), np.zeros_like(white[:, 0, :])
    for j in range(white.shape[1] - 1, -1, -1):
        last = np.maximum(white[:, j, :], last * math.exp(-CELL / 1.6))
        run[:, j, :] = last
    keep = np.where(P[:, 1] > -1.5, 1.0, 0.10)
    V, F = G.cut_down(P, Q, keep, TRIANGLES, blender)
    R, B = np.clip(G.sample(run, V), 0, 1), np.clip(1.0 - (G.sample(thick, V) - 0.52) * 2.1, 0.42, 1.0)
    a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    nrm = np.cross(b - a, c - a); area = np.linalg.norm(nrm, axis=1); nrm /= area[:, None] + 1e-9
    mid = (a + b + c) / 3
    clear = np.cumsum(ins[:, ::-1, :], 1)[:, ::-1, :]
    rng = np.random.default_rng(4)
    good = np.flatnonzero((nrm[:, 1] > 0.86) & (area > 0.05))
    spots = []
    for i in good[np.argsort(-mid[good, 1] - rng.uniform(0, 5, len(good)))]:
        p = mid[i]
        g = ((p + [0, 0.8, 0] - LOW) / CELL).round().astype(int)
        if p[1] < 3.0 or clear[tuple(np.minimum(g, np.array(ins.shape) - 1))] > 0:
            continue
        if all(np.linalg.norm(p - q) > 0.95 for q in spots):
            spots.append(p)
        if len(spots) >= 60:
            break
    j = int(round((0.0 - LOW[1]) / CELL))
    flat = ins[:, j - 1:j + 2, :].any(1)
    away = (ndi.distance_transform_edt(~flat) - ndi.distance_transform_edt(flat)) * CELL
    top = np.where(ins.any(1), ys[ins.shape[1] - 1 - np.argmax(ins[:, ::-1, :], 1)], -12.0)
    np.savez_compressed(path, v=V.astype(np.float32), f=F, bird=R, dark=B, perches=np.round(spots, 2), foam=np.round(ndi.gaussian_filter(away, 1.0)[::2, ::2], 2), top=np.round(top, 2).astype(np.float32))
    print("arch", len(F), "triangles", len(spots), "perches")


def hard_edges(V, F, C, smooth):
    """Points, normals and colours for flat-sided rock: each corner gets the average of the faces near it that turn less than this."""
    a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    n = np.cross(b - a, c - a)
    ln = np.linalg.norm(n, axis=1)
    F, n = F[ln > 1e-9], n[ln > 1e-9]
    u = n / np.linalg.norm(n, axis=1, keepdims=True)
    around = [[] for _ in range(len(V))]
    for i, t in enumerate(F):
        for k in t:
            around[k].append(i)
    lim, ids, vs, ns, cs, out = math.cos(math.radians(smooth)), {}, [], [], [], []
    for i, t in enumerate(F):
        row = []
        for k in t:
            q = n[[j for j in around[k] if np.dot(u[i], u[j]) >= lim]].sum(0)
            q = q / (np.linalg.norm(q) + 1e-12)
            key = (k, *np.round(q, 2))
            if key not in ids:
                ids[key] = len(vs); vs.append(V[k]); ns.append(q); cs.append(C[k])
            row.append(ids[key])
        out.append(row)
    return np.array(vs), np.array(ns), np.array(cs), np.array(out)


def arch(path):
    s = Site("arch")
    d = np.load(path)
    V, F = d["v"].astype(float), d["f"]
    v, n, c, f = hard_edges(V, F, np.stack([d["bird"], np.zeros(len(V)), d["dark"]], 1), 38)
    s.part("out", "rock_red").add(v, n, v[:, [0, 2]], f, c, 0.0)
    s.solid().tris.append(V[F])
    k = s.group()
    k.spot("Ledge", (LEDGE["x"] - 0.8, LEDGE["y"], LEDGE["z"]), (1, 0, 0.3))
    k.spot("Chest", (LEDGE["x"] - 2.2, LEDGE["y"] + 0.02, LEDGE["z"] - 0.2), (1, 0, 0.1))
    k.spot("Bottles", (HOLE["x"] - 3.6, 9.6, 2.0)); k.spot("Middle", (HOLE["x"], 0.0, 0.0))
    s.spots["Perches"] = dict(at=[0, 0, 0], out=[0, 0, 1], up=[0, 1, 0], list=[[float(q) for q in p] for p in d["perches"]])
    foam = d["foam"]
    s.spots["Foam"] = dict(at=[0, 0, 0], out=[0, 0, 1], up=[0, 1, 0], step=2 * CELL, x=float(LOW[0]), z=float(LOW[2]), far=[[float(q) for q in row] for row in foam])
    # grass and bushes on the top
    top, green = d["top"], []
    gx, gz = np.gradient(ndi.gaussian_filter(top, 1.0), CELL)
    rng = np.random.default_rng(8)
    for _ in range(4000):
        i, j = rng.integers(3, top.shape[0] - 3), rng.integers(3, top.shape[1] - 3)
        y = float(top[i, j])
        if y > 10.5 and np.hypot(gx[i, j], gz[i, j]) < 0.75:
            p = np.array([LOW[0] + i * CELL, y, LOW[2] + j * CELL])
            if all(np.linalg.norm(p - q[0]) > (0.75 if q[1] < 0.75 else 1.5) for q in green):
                green.append((p, rng.random()))
        if len(green) > 85:
            break
    s.spots["Green"] = dict(at=[0, 0, 0], out=[0, 0, 1], up=[0, 1, 0], list=[[round(float(q), 2) for q in p] + [round(float(w), 2)] for p, w in green])
    return s


# ================================================================ the vanishing sandbar

def bar_height(x, z):
    """The top of it is at +0.95 when the tide is out. The game lets it down again by two metres."""
    a = math.radians(-24)
    u, w = x * math.cos(a) + z * math.sin(a), -x * math.sin(a) + z * math.cos(a)
    w = w - 0.030 * u * u + 1.5                              # a crescent
    q = np.arctan2(w, u)
    bites = 0.13 * np.sin(3 * q + 0.7) + 0.09 * np.sin(5 * q + 2.1) + 0.05 * np.sin(9 * q + 0.4)     # the current has been at its edge
    d = np.hypot(u / 18.5, w / np.where(w > 0, 8.4, 6.6)) * (1 - bites)
    h = np.interp(d, [0, 0.32, 0.62, 1.0, 1.5, 2.2], [0.98, 0.80, 0.32, -1.1, -5.2, -11.6])

    def bay(x0, z0, rx, rz, deep):
        return deep * np.exp(-(((u - x0) / rx) ** 2 + ((w - z0) / rz) ** 2))
    h = h - bay(6.4, 0.6, 2.0, 1.25, 1.05) - bay(-2.4, 6.6, 2.6, 2.2, 0.95) - bay(11.0, -4.4, 2.4, 1.8, 0.85)
    # a second hump off its end, lower, so it is an island of its own for an hour and then only a pale spot
    e = np.hypot((u + 20.0) / 6.8, (w + 5.4) / 3.8) * (1 + 0.16 * np.sin(4 * q + 1.0))
    h2 = np.interp(e, [0, 0.45, 1.0, 1.9, 3.0], [0.46, 0.22, -1.2, -5.6, -11.6])
    k = np.clip(0.5 + 0.5 * (h - h2) / 0.7, 0, 1)
    h = h2 + (h - h2) * k + 0.7 * k * (1 - k) * 0.5
    ridges = 0.045 * np.sin((w * 1.9 + 0.9 * np.sin(u * 0.42) + 0.35 * u)) * np.clip((h + 0.9) / 0.9, 0, 1)     # long low ones that the ebb leaves
    return h + ridges + 0.10 * bumps(x, z, 61, (3.0, 12.0)) * np.clip((h + 9) / 6, 0, 1)


def sandbar():
    s = Site("sandbar")
    ground(s, bar_height, -36, 31, -26, 27, 0.9, "beach", floor=-11.6)
    k = s.group()

    def on(x, z, up=0.0):
        return (x, float(bar_height(np.array(x), np.array(z))) + up, z)
    k.spot("Chest", on(-5.4, -2.6, -0.24), (0.2, 0, 1), up=(0.16, 1, 0.12))
    for i, (x, z) in enumerate(((-1.8, 3.3), (3.4, -1.2), (8.6, -1.0), (-8.4, 1.4), (1.6, -3.6), (10.6, -1.6))):
        k.spot("Wash%d" % (i + 1), on(x, z, 0.03))
    k.spot("Top", on(-1.0, 0.0)); k.spot("Edge", on(0.2, 2.8))
    g = np.random.default_rng(3)
    rows = []                                              # x, y, z, turn, size, luck: what the last tide has left, most of it in one line
    for _ in range(4000):
        x, z = g.uniform(-22, 15), g.uniform(-11, 12)
        h = float(bar_height(np.array(x), np.array(z)))
        line = abs(h - 0.46 - 0.05 * math.sin(x * 0.9))
        if h > 0.05 and (line < 0.035 and len(rows) < 120 or g.random() < 0.012):
            rows.append([round(float(q), 3) for q in (x, h + 0.01, z, g.uniform(0, 360), g.uniform(0.7, 1.6), g.random())])
            if len(rows) >= 170:
                break
    print("the sandbar holds", len(rows), "things the tide has left")
    s.spots["Shells"] = dict(at=[0, 0, 0], out=[0, 0, 1], up=[0, 1, 0], list=rows)
    return s


def ribs():
    """What is left of a wooden ship: her keel, one bent rib after the other, and the stump of a mast with a rag on it."""
    s = Site("ribs")
    g = s.group(turn("y", 28) @ turn("z", -9) @ turn("x", 3), (0.6, -0.35, -0.3))
    p, iron = g.part("out", "wood"), g.part("out", "steel")
    hard = g.solid()
    C, D = (0.47, 0.42, 0.36), (0.36, 0.32, 0.28)
    L = 7.6
    p.tube([(0, -0.10 + 0.012 * f * f * (1 if f > 0 else 0.5), -f) for f in np.linspace(-L, L, 9)], 0.17, 6, D, 0.6)
    p.tube([(0, 0.55, -L), (0, 1.6, -L - 0.55), (0, 2.8, -L - 0.85), (0, 3.6, -L - 0.95)], [0.18, 0.17, 0.14, 0.10], 6, D, 0.6)
    hard.box((0.32, 3.6, 0.5), (0, 1.9, -L - 0.55))
    dice = np.random.default_rng(12)
    for i, f in enumerate(np.linspace(-L + 0.9, L - 0.9, 10)):
        wide = 2.75 * (1 - abs(f / (L + 1.5)) ** 2.6) + 0.15
        for sx in (1, -1):
            high = (3.7 - 0.10 * abs(f)) * dice.uniform(0.62, 1.0) * (0.55 if sx < 0 and i in (3, 4) else 1.0)
            lean = dice.uniform(-0.25, 0.25)
            ts = np.linspace(0, high / 3.9, 7)
            pts = [np.array([sx * wide * math.sin(min(t * 1.25, 1.0) * math.pi / 2) ** 0.75 * (1.0 - 0.10 * max(t - 0.7, 0)), 3.9 * t ** 1.35 - 0.05, -f - lean * t]) for t in ts]
            p.tube(pts, [0.125 * (1 - 0.30 * t) for t in ts], 6, C if (i + sx) % 3 else D, 0.6, squash=0.72)
            for a, b in zip(pts[2:-1], pts[3:]):
                u = unit(b - a); w = unit(np.cross(u, (0, 0, 1)))
                hard.box((0.20, float(np.linalg.norm(b - a)), 0.22), (a + b) / 2, np.stack([w, u, np.cross(w, u)], 1))
    for sx, y, f0, f1, k0 in ((1, 1.35, -5.6, 1.2, 0.0), (1, 2.10, -4.6, -1.0, 0.0), (-1, 1.05, 0.4, 5.8, 0.0), (1, 0.75, 1.4, 6.0, 0.0), (-1, 1.75, 2.6, 5.2, 0.0)):    # planks that still hang on
        pts = []
        for f in np.linspace(f0, f1, 5):
            wide = 2.75 * (1 - abs(f / (L + 1.5)) ** 2.6) + 0.15
            t = (y / 3.9) ** (1 / 1.35)
            pts.append(np.array([sx * (wide * math.sin(min(t * 1.25, 1.0) * math.pi / 2) ** 0.75 + 0.13), y, -f]))
        for a, b in zip(pts[:-1], pts[1:]):
            u = unit(b - a); w = unit(np.cross((0, 1, 0), u))
            p.box((0.055, 0.27, float(np.linalg.norm(b - a)) + 0.02), (a + b) / 2, np.stack([w, np.cross(u, w), u], 1), C, 0.6, 1.2)
    m = turn("z", 17) @ turn("x", -8)
    top = m @ np.array([0, 6.6, 0])
    p.tube([(0, -0.1, 1.6), np.array([0, 0, 1.6]) + m @ np.array([0, 3.2, 0]), np.array([0, 0, 1.6]) + top], [0.19, 0.17, 0.12], 8, D, 0.55)
    a, b = np.array([0, -0.1, 1.6]), np.array([0, 0, 1.6]) + top
    u = unit(b - a); w = unit(np.cross(u, (0, 0, 1)))
    hard.box((0.32, float(np.linalg.norm(b - a)), 0.32), (a + b) / 2, np.stack([w, u, np.cross(w, u)], 1))
    y = np.array([0, 0, 1.6]) + m @ np.array([0, 5.4, 0])
    rod(p, y + m @ np.array([-1.5, 0.12, 0.05]), y + m @ np.array([1.1, -0.10, -0.05]), 0.075, 6, D, 0.6)
    for h in (2.0, 3.6, 5.0):
        iron.tube(ring(np.array([0, 0, 1.6]) + m @ np.array([0, h, 0]), m @ UP, 0.185 - 0.012 * h, 10), 0.026, 5, (0.20, 0.17, 0.15), 0.9, loop=True)
    g.spot("Rag", y + m @ np.array([-1.0, 0.02, 0.0]), m @ np.array([0, 0, 1.0]), m @ UP)
    g.spot("Stem", (0, 3.5, -L - 0.95)); g.spot("Stern", (0, 1.4, L - 0.9))
    g.done()
    return s
