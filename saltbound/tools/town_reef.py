"""The reef Container Town ran on to: the sea bed round the ship, the deep way in, the rocks beside it and what grows there.

height(x, z) is the bed in the town's own frame. make_town.py calls build(). Nothing here is random from one run to the next.
"""
import math
import random
import numpy as np
from town_kit import rot, unit

rng = random.Random(31)
OPEN = -11.0                                                           # the open sea bed
WAY_IN = [(-236.0, 142.0), (-190.0, 110.0), (-150.0, 80.0), (-118.0, 60.0), (-84.0, 46.0), (-50.0, 42.0), (-18.0, 42.0)]  # the middle of the channel
WIDTH = 10.5                                                           # half of it
CELL = 4.0
X0, X1, Z0, Z1 = -212.0, 128.0, -84.0, 132.0


def noise(x, z, size, seed):
    """Smooth lumps from -1 to 1, this many metres across."""
    x, z = np.asarray(x, float) / size + seed * 17.3, np.asarray(z, float) / size - seed * 9.1
    i, j = np.floor(x).astype(np.int64), np.floor(z).astype(np.int64)
    f, g = x - i, z - j
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)

    def at(a, b):
        h = (a * 374761393 + b * 668265263 + seed * 144665) & 0xFFFFFFFF
        h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
        return ((h ^ (h >> 16)) & 0xFFFF) / 32767.5 - 1.0
    return (at(i, j) * (1 - f) + at(i + 1, j) * f) * (1 - g) + (at(i, j + 1) * (1 - f) + at(i + 1, j + 1) * f) * g


def step(a, b, x):
    q = np.clip((x - a) / (b - a), 0, 1)
    return q * q * (3 - 2 * q)


def from_way(x, z):
    """Metres from the middle line of the channel."""
    best = np.full(np.shape(x), 1e9)
    for (ax, az), (bx, bz) in zip(WAY_IN[:-1], WAY_IN[1:]):
        dx, dz = bx - ax, bz - az
        q = np.clip(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1)
        best = np.minimum(best, np.hypot(x - ax - q * dx, z - az - q * dz))
    return best


def deep(x, z):
    """How much of a spot belongs to the channel or the basin at the berths, 0 to 1."""
    way = 1 - step(WIDTH - 1.0, WIDTH + 4.5, from_way(x, z) + 1.5 * noise(x, z, 9.0, 5))
    ex = np.maximum(np.maximum(-96.0 - x, x - 4.0), 0)
    ez = np.maximum(np.maximum(16.0 - z, z - 58.0), 0)
    basin = 1 - step(0.0, 7.0, np.hypot(ex, ez) + 1.5 * noise(x, z, 8.0, 6))
    return np.maximum(way, basin)


def height(x, z):
    x, z = np.asarray(x, float), np.asarray(z, float)
    ex = np.maximum(np.maximum(-104.0 - x, x - 78.0), 0)
    ez = np.maximum(np.abs(z) - 14.0, 0)
    d = np.hypot(ex, ez) + 9.0 * noise(x, z, 46.0, 1) + 3.5 * noise(x, z, 15.0, 2)
    # a flat top a little under the water, heads of coral that nearly reach it, and a steep edge
    top = -1.75 + 0.55 * noise(x, z, 19.0, 3) + 0.35 * noise(x, z, 7.0, 4)
    heads = step(0.42, 0.72, noise(x, z, 10.5, 7)) * 1.05
    top = np.minimum(top + heads, -1.0)    # deep enough for a raft to pass
    wide = 34.0 + 40.0 * step(0.0, 62.0, z)   # it reaches further out on the side the market is on
    edge = step(wide, wide + 20.0, d)
    y = top * (1 - edge) + (OPEN - 0.35) * edge
    way = deep(x, z)
    floor = -5.3 + 0.5 * noise(x, z, 14.0, 8) - 1.2 * step(60.0, 130.0, np.hypot(x + 60, z - 30))
    y = np.where(y > floor, y * (1 - way) + floor * way, y)
    return y


def bed(t, area="reef", cell=CELL):
    nx, nz = round((X1 - X0) / cell), round((Z1 - Z0) / cell)
    xs, zs = np.linspace(X0, X1, nx + 1), np.linspace(Z0, Z1, nz + 1)
    X, Z = np.meshgrid(xs, zs, indexing="ij")
    # corners wander a little, so that you don't see the squares
    X = X + 0.9 * noise(X, Z, 5.0, 11) * ((X > X0 + 1) & (X < X1 - 1))
    Z = Z + 0.9 * noise(X, Z, 5.0, 12) * ((Z > Z0 + 1) & (Z < Z1 - 1))
    Y = height(X, Z)
    e = 0.6
    n = np.stack([height(X - e, Z) - height(X + e, Z), np.full(X.shape, 2 * e), height(X, Z - e) - height(X, Z + e)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    slope = 1 - n[..., 1]
    way = deep(X, Z)
    sand = np.clip(0.62 + 0.42 * way + 0.5 * noise(X, Z, 13.0, 9) - 3.0 * slope - 0.5 * step(-1.5, -0.9, Y), 0, 1)
    grow = np.clip(0.55 + 0.4 * noise(X, Z, 9.0, 13) + 1.5 * slope, 0, 1)
    shade = np.clip(0.86 + 0.14 * noise(X, Z, 11.0, 14), 0, 1)
    uv = np.stack([0.5 + 0.5 * noise(X, Z, 24.0, 15), 0.5 + 0.5 * noise(X, Z, 17.0, 16)], -1)
    P = np.stack([X, Y, Z], -1).reshape(-1, 3)
    keep, f = [], []
    k = lambda i, j: i * (nz + 1) + j
    for i in range(nx):
        for j in range(nz):
            c = (Y[i, j], Y[i + 1, j], Y[i, j + 1], Y[i + 1, j + 1])
            if max(c) < OPEN - 0.1:
                continue   # the open sea bed covers it
            mx, mz = (X[i, j] + X[i + 1, j + 1]) / 2, (Z[i, j] + Z[i + 1, j + 1]) / 2
            if -108 < mx < 58 and abs(mz) < 10 and not 20 < mx < 38:
                continue   # under the ship
            if (i + j) % 2:
                f += [(k(i, j), k(i + 1, j), k(i + 1, j + 1)), (k(i, j), k(i + 1, j + 1), k(i, j + 1))]
            else:
                f += [(k(i, j), k(i + 1, j), k(i, j + 1)), (k(i + 1, j), k(i + 1, j + 1), k(i, j + 1))]
    f = np.array(f)
    used, back = np.unique(f, return_inverse=True)
    f = back.reshape(-1, 3)
    p = t.part(area, "bed")
    p.add(P[used], n.reshape(-1, 3)[used], uv.reshape(-1, 2)[used], f, np.stack([grow, sand, shade], -1).reshape(-1, 3)[used])


def rock(t, x, z, r, tall, seed, area="reef"):
    """A head of rock that stands out of the water: a few flat-sided lumps, the middle one the highest. You bump into each of them."""
    from scipy.spatial import ConvexHull
    q = random.Random(seed * 7 + 1)
    foot = float(height(x, z)) - 1.0
    lumps = [(0.0, 0.0, 0.62, 1.0)]
    n = q.randint(3, 5)
    for i in range(n):
        a = 2 * math.pi * (i + q.uniform(-0.25, 0.25)) / n
        lumps.append((math.cos(a) * r * 0.62, math.sin(a) * r * 0.56, q.uniform(0.36, 0.52), q.uniform(0.18, 0.72)))
    lean = q.uniform(0, 2 * math.pi)
    for dx, dz, w, h in lumps if area == "reef" else lumps[:1]:
        top, w = max(tall * h, 0.25), w * r
        pts = []
        for y, k, many in ((foot, 1.55, 6), (foot * 0.35, 1.22, 7), (top * 0.10, 1.0, 7), (top * 0.62, 0.80, 6), (top, 0.42, 4)):
            o = q.uniform(0, 6)
            for i in range(many):
                a = o + 2 * math.pi * i / many + q.uniform(-0.25, 0.25)
                j = k * q.uniform(0.84, 1.14)
                pts.append((x + dx + math.cos(a) * w * j + math.cos(lean) * max(y, 0) * 0.16, y + (q.uniform(-0.16, 0.16) * top if y > 0 else 0), z + dz + math.sin(a) * w * j + math.sin(lean) * max(y, 0) * 0.16))
        P = np.array(pts)
        hull = ConvexHull(P)
        mid = P.mean(0)
        v, nn, f = [], [], []
        for tri in hull.simplices:
            a, b, c = P[tri]
            m = np.cross(b - a, c - a)
            if np.dot(m, a - mid) < 0:
                b, c, m = c, b, -m
            if m[1] < -0.6 * np.linalg.norm(m):
                continue   # nobody sees its underside
            k = len(v)
            v += [a, b, c]; nn += [unit(m)] * 3; f.append((k, k + 2, k + 1))
        v = np.array(v)
        white = np.clip(0.05 + 0.35 * step(1.2, 3.2, v[:, 1]) * (h > 0.9), 0, 1)
        t.part(area, "rock").add(v, np.array(nn), v[:, [0, 2]] / 4.0, np.array(f), np.stack([white, np.zeros(len(v)), np.full(len(v), q.uniform(0.86, 1.0))], 1))
        if area == "reef":
            t.extra.setdefault("rocks", []).append([[round(float(c), 2) for c in P[i]] for i in hull.vertices])


# x, z, how wide, how high above the water. None between the berths and the way from the home island, from the light round to the south:
# people who sail in for the first time keep the bow on the berth and not on the channel
ROCKS = [(58, 71.0, 3.4, 1.9), (-181, 84.0, 4.2, 2.6), (-158, 66.0, 2.6, 1.2), (76, 60.0, 3.6, 2.2), (-131, 45.5, 4.6, 3.4), (27, 74.0, 3.0, 1.6), (-109, 38.0, 3.4, 1.9), (43, 58.0, 4.8, 3.8), (96, 47.0, 3.2, 1.7),
         (30, 45.0, 4.0, 2.4), (-9, 64.0, 3.0, 1.5), (14, 50.0, 4.4, 2.9), (12, 31.0, 2.6, 1.4), (47, 27.0, 5.2, 4.2), (80, 34.0, 4.0, 2.6), (-128, -24.0, 5.0, 3.6), (-92, -38.0, 3.6, 2.0), (-40, -33.0, 4.4, 2.8), (12, -36.0, 3.6, 2.0), (58, -32.0, 5.0, 3.6), (100, -8.0, 5.6, 4.4),
         (22.6, 17.4, 2.2, 0.9), (35.0, 17.8, 2.4, 1.2), (24.0, -18.2, 2.0, 0.8)]


def posts():
    """Red posts along the reef, to your left as you come in. The other side is open water, where the bell buoys lie."""
    out = []
    for (ax, az), (bx, bz), q in (((-236.0, 142.0), (-190.0, 110.0), 1.0), ((-190.0, 110.0), (-150.0, 80.0), 1.0), ((-150.0, 80.0), (-118.0, 60.0), 1.0), ((-118.0, 60.0), (-84.0, 46.0), 0.55)):
        d = unit((bx - ax, 0, bz - az))
        c = np.array([ax + (bx - ax) * q, 0, az + (bz - az) * q])
        side = np.array([-d[2], 0, d[0]])         # going in, right is +side
        out.append((c - side * (WIDTH + 1.6), True))
    return out


def scatter(t):
    """What grows on it: rows for crowd() in workshop/build/reef.gd."""
    out = {}
    def put(title, x, z, size, tint, sink=0.0, up=True):
        y = float(height(x, z)) - sink
        a = rng.random() * 2 * math.pi
        q = (0, math.sin(a / 2), 0, math.cos(a / 2))
        out.setdefault(title, []).append([round(x, 2), round(y, 2), round(z, 2), *[round(k, 3) for k in q], round(size, 3), *[round(k, 3) for k in tint]])
    warm = [(0.93, 0.62, 0.40), (0.90, 0.52, 0.56), (0.95, 0.80, 0.46), (0.66, 0.56, 0.86), (0.58, 0.78, 0.60)]
    # most of it where people look: along the edge of the berths, beside the channel and under the floating floor
    for _ in range(9000):
        x, z = rng.uniform(-150, 40), rng.uniform(17, 92)
        w = float(deep(x, z))
        near = 1.0 if -84 < x < 8 and z < 70 else 0.30
        if rng.random() > near:
            continue
        y = float(height(x, z))
        if 0.12 < w < 0.95 and y > -5.0 and rng.random() < 0.62:      # on the slope
            k = rng.random()
            c = rng.choice(warm)
            if k < 0.30: put("staghorn_a", x, z, rng.uniform(0.9, 1.7), c, 0.05)
            elif k < 0.52: put("brain_coral", x, z, rng.uniform(0.8, 1.6), c, 0.1)
            elif k < 0.76: put("bush_coral", x, z, rng.uniform(1.0, 1.9), c, 0.02)
            elif y < -2.2: put("barrel_sponge", x, z, rng.uniform(0.7, 1.2), c, 0.05)
        elif w > 0.95 and rng.random() < 0.07:   # on the sand
            put("sea_grass" if rng.random() < 0.8 else "sea_stone_a", x, z, rng.uniform(0.9, 1.6), (0.50, 0.66, 0.36))
        elif w < 0.12 and y < -1.35 and rng.random() < 0.10:
            put("table_coral" if rng.random() < 0.35 and y < -1.6 else "bush_coral", x, z, rng.uniform(0.7, 1.1), rng.choice(warm), 0.05)
    return out


def far(t):
    """As much of it as you can tell from far out."""
    bed(t, "far", 9.0)
    for i, (x, z, r, h) in enumerate(ROCKS):
        rock(t, x, z, r * 1.25, h, i + 1, "far")


def build(t):
    bed(t)
    for i, (x, z, r, h) in enumerate(ROCKS):
        rock(t, x, z, r, h, i + 1)
    t.extra["corals"] = scatter(t)
    return posts()
