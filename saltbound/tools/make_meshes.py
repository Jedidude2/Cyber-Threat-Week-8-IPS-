"""Build the meshes that can't be downloaded: raft parts, container, palms, grass, island, Container Town.

Usage:  python make_meshes.py <output folder> [name ...]
"""
import concurrent.futures as cf
import math
import os
import random
import sys
import numpy as np
import island as I
from meshkit import Mesh, rot, unit

# Plank seams in the wood texture, as pixel rows out of 1024. One plank in the game uses one plank in the scan,
# so every board gets its own inked edges.
SEAMS = [40, 118, 197, 276, 354, 434, 512, 590, 669, 748, 826, 906, 986]
TILE = 1.5   # a floor piece is 1.5 m square


def plank(m, length, width, thick, move, yaw=0.0, rng=random, chipped=0.018, twist=0.004):
    k = rng.randrange(len(SEAMS) - 1)
    v0, v1 = 1 - (SEAMS[k] + 1) / 1024, 1 - (SEAMS[k + 1] - 1) / 1024
    ink = 0.010
    b, w, t = 0.007, width / 2, thick / 2
    ring = [(t, -w + b), (t, w - b), (t - b, w), (-t + b, w), (-t, w - b), (-t, -w + b), (-t + b, -w), (t - b, -w)]
    vs = [v0, v1, v1 + ink * 0.3, v1 + ink, v1, v0, v0 - ink, v0 - ink * 0.3, v0]
    start, n = rng.random() * 3, 5
    rings, us = [], []
    for i in range(n + 1):
        x = (i / n - 0.5) * length
        dy, dz = rng.uniform(-twist, twist), rng.uniform(-twist, twist)
        end = i in (0, n)
        rings.append([np.array([x + (rng.uniform(-chipped, chipped) if end else 0), y + dy, z + dz]) for y, z in ring])
        us.append(start + x / 2.6)
    part = Mesh()
    part.loft(rings, us, vs)
    shade = rng.uniform(0.82, 1.08)
    m.merge(part, rot("y", yaw), move, (shade, shade * rng.uniform(0.97, 1.0), shade * rng.uniform(0.93, 1.0)))


def loop_around(half_y, half_z, corner=0.03, n=3):
    """A rounded rectangle in the y-z plane, for rope wrapped round timber."""
    pts = []
    for cy, cz, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((cy * (half_y - corner) + corner * math.cos(a), cz * (half_z - corner) + corner * math.sin(a)))
    return pts


def deck(seed):
    rng = random.Random(seed)
    m = Mesh()
    n, pitch = 6, TILE / 6
    for i in range(n):
        z = (i + 0.5) * pitch - TILE / 2
        ln = TILE + rng.uniform(-0.03, 0.07)
        if seed == 3 and i == 4:  # one short, broken board
            ln -= 0.22
        plank(m, ln, pitch - rng.uniform(0.008, 0.022), 0.045, (rng.uniform(-0.02, 0.02), -0.0225 + rng.uniform(-0.003, 0.004), z),
              rng.uniform(-0.7, 0.7), rng)
    for x in (-0.5, 0.5):  # two beams underneath
        part = Mesh()
        plank(part, TILE + rng.uniform(0.0, 0.08), 0.11, 0.11, (0, 0, 0), 0, rng, 0.01)
        m.merge(part, rot("y", 90 + rng.uniform(-0.6, 0.6)), (x, -0.102, 0))
    return m, 28


def deck_rope():
    m = Mesh()
    r = 0.0115
    for x in (-0.5, 0.5):
        for side in (-1, 1):
            z = side * (TILE / 2 - TILE / 12)
            for k in (-1, 0, 1):
                pts = [np.array([x + k * 0.0235, y - 0.079, z + dz]) for y, dz in loop_around(0.079 + r, 0.125 + r)]
                m.tube(pts, r, 6, 6.0, loop=True)
    for z in (-0.4, 0.4):  # ropes round the drums below
        for x in (-0.27, 0.27):
            for k in (0, 1):
                pts = [np.array([x + k * 0.026, -0.395 + 0.258 * math.cos(a), z + 0.258 * math.sin(a)])
                       for a in np.linspace(0, 2 * math.pi, 20, endpoint=False)]
                m.tube(pts, r * 1.1, 6, 6.0, loop=True)
    return m, 60


def mast():
    m = Mesh()
    rng = random.Random(4)
    strip = (1 - SEAMS[6] / 1024, 1 - SEAMS[4] / 1024)
    path = [(0.02 * math.sin(y * 1.7), y, 0.016 * math.sin(y * 1.1 + 1)) for y in np.linspace(-0.12, 3.1, 9)]
    m.tube(path, list(np.linspace(0.058, 0.038, 9)), 9, 1 / 2.6, strip)
    m.tube([(-0.52, 2.42, 0.05), (0, 2.46, 0.055), (0.55, 2.44, 0.05)], [0.027, 0.03, 0.025], 7, 1 / 2.6, strip, (0.9, 0.88, 0.85))
    for a in range(4):  # blocks that hold the foot
        part = Mesh()
        plank(part, 0.36, 0.09, 0.07, (0, 0, 0), 0, rng, 0.01)
        m.merge(part, rot("y", a * 90) , rot("y", a * 90) @ np.array([0.04, 0.036, 0.105]))
    return m, 40


def mast_rope():
    m = Mesh()
    for y in (2.40, 2.424, 2.448, 2.472):  # lashing where the arm crosses
        m.tube([(0.07 * math.cos(a), y + 0.02 * math.sin(a), 0.03 + 0.085 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 14, endpoint=False)], 0.0105, 6, 6.0, loop=True)
    for y in (0.13, 0.153, 0.176):
        m.tube([(0.066 * math.cos(a), y, 0.066 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 14, endpoint=False)], 0.0105, 6, 6.0, loop=True)
    for x, z in ((-2.12, -2.12), (2.12, -2.12), (2.12, 2.12), (-2.12, 2.12)):  # stays to the raft's corners
        a, b = np.array([0.02, 2.62, 0.02]), np.array([x, 0.02, z])
        pts = [a + (b - a) * t + np.array([0, -0.10 * math.sin(math.pi * t), 0]) for t in np.linspace(0, 1, 9)]
        m.tube(pts, 0.0085, 5, 6.0)
        m.tube([b + np.array([0.035 * math.cos(q), 0.03, 0.035 * math.sin(q)]) for q in np.linspace(0, 2 * math.pi, 10, endpoint=False)], 0.013, 5, 6.0, loop=True)
    # loop that holds the lantern
    m.tube([(0.5, 2.44, 0.05), (0.5, 2.36, 0.05), (0.5, 2.27, 0.05)], 0.006, 5, 6.0)
    return m, 60


def rope_coil():
    m = Mesh()
    pts = []
    for i in range(150):
        a = i * 2 * math.pi / 22
        layer = i // 66
        r = 0.20 - 0.028 * ((i % 66) / 22) - 0.004 * layer
        pts.append((r * math.cos(a), 0.016 + 0.030 * layer + 0.004 * math.sin(a * 3.1), r * math.sin(a)))
    pts += [(0.24, 0.016, 0.05), (0.33, 0.014, 0.12), (0.40, 0.014, 0.10)]
    m.tube(pts, 0.0155, 7, 6.0)
    return m, 60


def flag():
    """Vertex red is how loose the cloth is: 0 at the pole, 1 at the free edge."""
    m = Mesh()
    nx, ny, w, h = 14, 8, 0.78, 0.44
    rng = random.Random(8)
    verts, cols, faces, uvs = [], [], [], []
    for j in range(ny + 1):
        fray = rng.uniform(-0.05, 0.03)
        for i in range(nx + 1):
            t = i / nx
            x = t * (w + fray * t)
            verts.append((x, -j / ny * h * (1 - 0.18 * t) - 0.05 * t, 0)); cols.append((t, 1, 1))
    for j in range(ny):
        for i in range(nx):
            a = j * (nx + 1) + i
            q = (a, a + nx + 1, a + nx + 2, a + 1)
            faces.append(q); uvs.append([(verts[k][0] * 0.9, verts[k][1] * 0.9 + 0.7) for k in q])
    m.add(verts, faces, uvs, cols)
    return m, 80


def fish():
    """A little reef fish, 1 m long and nose first, to be scaled down. Texture u runs from nose to tail. Texture v goes belly, back, belly, and 5 marks a fin."""
    m = Mesh()
    s = [0, .05, .13, .25, .40, .55, .70, .84, 1.0]
    tall = [.012, .070, .125, .172, .182, .155, .108, .062, .040]
    wide = [.010, .040, .062, .076, .072, .058, .038, .020, .012]
    sides = 12
    rings = []
    for a, h, w in zip(s, tall, wide):
        z = -0.5 + a * 0.78
        rings.append([(w * math.sin(t), -h * math.cos(t) - 0.012 * math.sin(a * math.pi), z) for t in (2 * math.pi * k / sides for k in range(sides))])
    vs = [k / sides * 2 for k in range(sides + 1)]              # 0 is the belly, 1 the back, 2 the belly again
    m.loft(rings, [a * 0.78 for a in s], vs)
    def fin(points):
        m.add(points, [tuple(range(len(points)))], [[(p[2] + 0.5, 5.0) for p in points]])
    fin([(0, -.036, .27), (0, -.165, .50), (0, -.02, .42), (0, .036, .27)])
    fin([(0, .036, .27), (0, -.02, .42), (0, .165, .50)])
    fin([(0, .160, -.24), (0, .165, .02), (0, .225, .02), (0, .235, -.10)])
    fin([(0, .165, .02), (0, .095, .16), (0, .165, .15), (0, .225, .02)])
    fin([(0, -.150, .04), (0, -.215, .14), (0, -.150, .17), (0, -.085, .16)])
    for side in (-1, 1):
        fin([(side * .070, -.02, -.24), (side * .135, -.07, -.13), (side * .125, -.02, -.11), (side * .074, .03, -.20)])
    return m, 60


def container():
    """A 20 foot shipping container, corrugated for real so the ink finds the ridges."""
    L, W, H = 6.06, 2.44, 2.59
    m = Mesh()
    uv = 1 / 2.6
    c = 0.15
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.box((c, H, c), (sx * (L / 2 - c / 2), H / 2, sz * (W / 2 - c / 2)), uv=uv, color=(0.92, 0.92, 0.92))
            for y in (0.06, H - 0.06):  # corner castings
                m.box((0.19, 0.125, 0.18), (sx * (L / 2 - 0.085), y, sz * (W / 2 - 0.08)), uv=uv, color=(0.62, 0.6, 0.58))
    for sz in (-1, 1):
        m.box((L - 0.3, 0.11, 0.09), (0, H - 0.055, sz * (W / 2 - 0.045)), uv=uv, color=(0.95, 0.95, 0.95))
        m.box((L - 0.3, 0.16, 0.09), (0, 0.08, sz * (W / 2 - 0.045)), uv=uv, color=(0.85, 0.85, 0.85))
    for y, h in ((H - 0.07, 0.14), (0.08, 0.16)):
        for sx in (-1, 1):
            m.box((0.12, h, W - 0.3), (sx * (L / 2 - 0.06), y, 0), uv=uv, color=(0.95, 0.95, 0.95))

    def ridged(a, b, up, out, depth, pitch, vlen):
        """Corrugated sheet from a to b, rising by up, ridges pushed along out."""
        a, b, up, out = (np.asarray(q, float) for q in (a, b, up, out))
        ln = np.linalg.norm(b - a); d = (b - a) / ln
        n = int(round(ln / pitch)); p = ln / n
        xs = []
        for i in range(n):
            xs += [(i * p, 0), (i * p + p * 0.25, 0), (i * p + p * 0.5, 1), (i * p + p * 0.75, 1)]
        xs.append((ln, 0))
        verts, faces, uvs = [], [], []
        for s, k in xs:
            verts += [a + d * s + out * depth * (k - 1), a + d * s + out * depth * (k - 1) + up]
        for i in range(len(xs) - 1):
            q = (2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1)
            nrm = np.cross(verts[q[1]] - verts[q[0]], verts[q[2]] - verts[q[0]])
            st = [(xs[i][0] * uv, 0), (xs[i + 1][0] * uv, 0), (xs[i + 1][0] * uv, vlen * uv), (xs[i][0] * uv, vlen * uv)]
            if np.dot(nrm, out) < 0:
                q = q[::-1]; st = st[::-1]
            faces.append(q); uvs.append(st)
        m.add(verts, faces, uvs)

    for sz in (-1, 1):
        ridged((-L / 2 + c, 0.14, sz * W / 2 * 0.985), (L / 2 - c, 0.14, sz * W / 2 * 0.985), (0, H - 0.24, 0), (0, 0, sz), 0.04, 0.29, H)
    ridged((-L / 2 + 0.02, 0.14, -W / 2 + c), (-L / 2 + 0.02, 0.14, W / 2 - c), (0, H - 0.26, 0), (-1, 0, 0), 0.04, 0.29, H)
    ridged((-L / 2 + 0.1, H - 0.03, -W / 2 + 0.08), (L / 2 - 0.1, H - 0.03, -W / 2 + 0.08), (0, 0, W - 0.16), (0, 1, 0), 0.022, 0.42, W)
    x = L / 2 - 0.035
    for sz in (-1, 1):  # doors
        m.box((0.05, H - 0.32, W / 2 - 0.17), (x, H / 2, sz * (W / 4 - 0.07)), uv=uv, uv_at=(0.3 * sz, 0.2))
        for k in (0.24, 0.72):
            z = sz * (0.05 + k * (W / 2 - 0.2))
            m.tube([(x + 0.055, 0.12, z), (x + 0.055, H - 0.12, z)], 0.019, 7, uv, color=(0.75, 0.74, 0.72))
            for y in (0.32, 0.95, H - 0.95, H - 0.32):
                m.box((0.05, 0.07, 0.11), (x + 0.045, y, z), uv=uv, color=(0.7, 0.69, 0.67))
            m.box((0.03, 0.045, 0.42), (x + 0.085, 1.08, z + 0.16 * -sz), uv=uv, color=(0.66, 0.65, 0.63))
        for y in (0.4, 1.0, 1.6, 2.2):  # hinges
            m.box((0.07, 0.13, 0.09), (x + 0.02, y, sz * (W / 2 - 0.17)), uv=uv, color=(0.7, 0.69, 0.67))
    m.box((L - 0.2, 0.04, W - 0.2), (0, 0.10, 0), uv=uv, color=(0.5, 0.48, 0.46))
    return m, 20


def palm_crown(seed, count=17, scale=1.0, young=False):
    """Vertex colour: red is brightness, green is how dry the frond is, blue is how much it sways."""
    rng = random.Random(seed)
    m = Mesh()
    for i in range(count):
        t = i / (count - 1)
        az = i * 137.5 + rng.uniform(-12, 12)
        elev = (78 - 34 * t if young else 74 - 92 * t) + rng.uniform(-6, 6)
        ln = scale * (3.1 - 0.5 * abs(t - 0.45)) * rng.uniform(0.9, 1.08) * (0.72 if young else 1)
        bend = (62 if young else 74) + rng.uniform(-8, 12)
        dry = 0.0
        if not young and t > 0.86:
            elev, bend, dry, ln = -52 - rng.uniform(0, 22), 38, rng.uniform(0.75, 1.0), ln * 0.85
        elif t > 0.7:
            dry = rng.uniform(0.0, 0.35)
        shade = rng.uniform(0.72, 1.06)
        R = rot("y", az)
        n = 11
        pts, dirs, p, e = [], [], np.zeros(3), elev
        for k in range(n + 1):
            s = k / n
            e = elev - bend * s ** 1.35
            d = np.array([math.cos(math.radians(e)), math.sin(math.radians(e)), 0])
            pts.append(p.copy()); dirs.append(d); p = p + d * ln / n
        pts = [R @ q for q in pts]; dirs = [R @ q for q in dirs]
        cols = [(shade * 0.92, max(dry, 0.25), k / n) for k in range(n + 1) for _ in range(4)]
        side = R @ np.array([0, 0, 1.0])
        rings = []
        for k, (q, d) in enumerate(zip(pts, dirs)):
            up = np.cross(side, d); r = 0.030 * scale * (1 - 0.88 * k / n)
            rings.append([q + r * side, q + r * 0.7 * up, q - r * side, q - r * 0.7 * up])
        m.loft(rings, [0.45] * (n + 1), [0.44, 0.47, 0.5, 0.53, 0.56], cols, caps=False)
        pairs = 25 if not young else 19
        for j in range(pairs):
            s = 0.13 + 0.87 * (j + 0.5) / pairs
            f = s * n; a = min(int(f), n - 1); w = f - a
            q = pts[a] * (1 - w) + pts[a + 1] * w; d = unit(dirs[a] * (1 - w) + dirs[a + 1] * w)
            up = np.cross(side, d)
            size = scale * 0.80 * math.sin(math.pi * min(0.18 + 0.80 * s, 0.985)) ** 0.75 * rng.uniform(0.86, 1.08) * (0.8 if young else 1)
            half = scale * 0.031 * rng.uniform(0.85, 1.15)
            ang = math.radians(62 - 36 * s + rng.uniform(-6, 6))
            for sg in (-1, 1):
                if dry > 0.7 and rng.random() < 0.25:
                    continue
                out = unit(side * sg * math.sin(ang) + d * math.cos(ang) + up * (0.30 - 0.15 * s))
                flat = unit(np.cross(out, up) * sg)
                sag = 0.16 + 0.34 * rng.random() * 0.5 + (0.45 if dry > 0.7 else 0)
                b0 = q + side * sg * 0.012
                b1 = b0 + out * size * 0.42 + np.array([0, -size * 0.06, 0])
                b2 = b0 + out * size * 0.96 + np.array([0, -size * sag * 1.25, 0])
                verts = [b0 - flat * half * 0.45, b0 + flat * half * 0.45, b1 + flat * half, b1 - flat * half, b2]
                c = (shade * rng.uniform(0.9, 1.08), min(1, dry + rng.uniform(0, 0.10)), s)
                m.add(verts, [(0, 1, 2, 3), (3, 2, 4)], [((0, 0.2), (0, 0.8), (0.45, 1), (0.45, 0)), ((0.45, 0), (0.45, 1), (1, 0.5))], c)
    if not young:
        for i in range(5):  # coconuts
            a = math.radians(i * 72 + 20); c = np.array([0.17 * math.cos(a), -0.17 - 0.03 * (i % 2), 0.17 * math.sin(a)]) * scale
            r = 0.095 * scale
            rings = [[c + r * np.array([math.sin(p) * math.cos(q), math.cos(p) * 1.15, math.sin(p) * math.sin(q)]) for q in np.linspace(0, 2 * math.pi, 8, endpoint=False)]
                     for p in (0.25, 0.8, 1.4, 2.0, 2.6, 2.95)]
            m.loft(rings, [0.4] * 6, [0.46 + 0.01 * k for k in range(9)], (0.62, 0.8, 0.0))
    return m


def soft_leaves(p, n):
    """Foliage is lit as one soft clump instead of a hundred separate slivers."""
    out = unit(np.array([p[0], p[1] + 0.9, p[2]]))
    if np.dot(n, out) < 0:
        n = -n
    return n * 0.45 + out * 0.75


def trunk(seed, tall, lean):
    rng = random.Random(seed)
    m = Mesh()
    n = int(tall / 0.21)
    az = rng.uniform(0, 360)
    path = []
    for i in range(n + 1):
        t = i / n
        off = lean * (t ** 1.7)
        path.append(rot("y", az) @ np.array([off, t * tall - 0.35, 0.10 * math.sin(t * 5) * t]))
    rings, us = [], []
    for i in range(n):
        a, b = path[i], path[i + 1]
        t = i / n
        r = 0.125 + 0.10 * math.exp(-t * 9) - 0.028 * t
        d = unit(b - a); side = unit(np.cross([0, 0, 1.0], d)); fwd = np.cross(d, side)
        for s, k in ((0.0, 0.93), (0.86, 1.08)):
            c = a + (b - a) * s
            rings.append([c + r * k * rng.uniform(0.97, 1.03) * (math.cos(q) * side + math.sin(q) * fwd) for q in np.linspace(0, 2 * math.pi, 10, endpoint=False)])
            us.append((i + s) * 0.21 / 1.2)
    m.loft(rings, us, [k / 10 * 0.8 for k in range(11)])
    return m, path[-1]


def grass(seed):
    rng = random.Random(seed)
    m = Mesh()
    for i in range(26):
        a, r = rng.uniform(0, 2 * math.pi), 0.13 * math.sqrt(rng.random())
        base = np.array([r * math.cos(a), -0.03, r * math.sin(a)])
        h, lean = rng.uniform(0.22, 0.52), rng.uniform(0.15, 0.8)
        az = a + rng.uniform(-0.6, 0.6)
        out = np.array([math.cos(az), 0, math.sin(az)]); side = np.array([-out[2], 0, out[0]])
        w = rng.uniform(0.007, 0.012); c = rng.uniform(0.7, 1.05); dry = rng.uniform(0.15, 0.6)
        verts, cols = [], []
        for k in range(4):
            t = k / 3
            p = base + np.array([0, h * (t - 0.30 * lean * t * t), 0]) + out * h * lean * t ** 1.8
            ww = w * (1 - t ** 1.5)
            verts += [p - side * ww, p + side * ww] if k < 3 else [p]
            cols += [(c * (0.62 + 0.38 * t), dry, t)] * (2 if k < 3 else 1)
        m.add(verts, [(0, 1, 3, 2), (2, 3, 5, 4), (4, 5, 6)],
              [((0, 0), (0, 1), (0.35, 1), (0.35, 0)), ((0.35, 0), (0.35, 1), (0.7, 1), (0.7, 0)), ((0.7, 0), (0.7, 1), (1, 0.5))], cols)
    return m


def terrain():
    """Vertex colour: red is soil against sand, green is spare, blue darkens hollows."""
    n = int(I.SIZE / I.STEP) + 1
    g = np.linspace(-I.SIZE / 2, I.SIZE / 2, n)
    X, Z = np.meshgrid(g, g)
    Y, S = I.height(X, Z), I.soil(X, Z)
    e = 1.6
    hollow = np.clip(((I.height(X + e, Z) + I.height(X - e, Z) + I.height(X, Z + e) + I.height(X, Z - e)) / 4 - Y) * 2.2, 0, 0.6)
    m = Mesh()
    idx = np.arange(n * n).reshape(n, n)
    faces, uvs = [], []
    for j in range(n - 1):
        for i in range(n - 1):
            if Y[j:j + 2, i:i + 2].max() < I.FLOOR + 0.05:
                continue
            q = (idx[j, i], idx[j + 1, i], idx[j + 1, i + 1], idx[j, i + 1])
            faces.append(q); uvs.append([(X.flat[k] / 4, Z.flat[k] / 4) for k in q])
    m.add(list(zip(X.ravel(), Y.ravel(), Z.ravel())), faces, uvs, list(zip(S.ravel(), S.ravel() * 0, 1 - hollow.ravel())))
    used = sorted({i for f in m.f for i in f}); back = {k: i for i, k in enumerate(used)}
    m.v = [m.v[k] for k in used]; m.c = [m.c[k] for k in used]; m.f = [tuple(back[i] for i in f) for f in m.f]
    return m


TOWN = [(0.62, 0.20, 0.13), (0.15, 0.36, 0.40), (0.72, 0.50, 0.16), (0.34, 0.40, 0.30), (0.52, 0.50, 0.46), (0.20, 0.26, 0.42), (0.45, 0.24, 0.16)]


def town(kind):
    """Container Town: a grounded container ship, 230 m long, made to be read from far away. Colour is in the vertices."""
    rng = random.Random(21)
    m, lights = Mesh(), Mesh()
    L, B = 230.0, 32.0
    rings, cols = [], []
    for i in range(15):
        t = i / 14
        x = (t - 0.5) * L
        w = B / 2 * (1 - max(0, (t - 0.78) / 0.22) ** 2.2 * 0.97) * (1 - max(0, (0.10 - t) / 0.10) * 0.18)
        rise = 5.5 * max(0, (t - 0.8) / 0.2) ** 2
        flare = 1 - 0.42 * max(0, (t - 0.72) / 0.28)
        sec = [(16 + rise, w), (7, w * (0.98 * flare + 0.02)), (1.5, w * flare * 0.96), (-6, w * flare * 0.8)]
        ring = [np.array([x + (7 * max(0, (t - 0.8) / 0.2) * (y > 7)), y, z]) for y, z in sec] + [np.array([x + (7 * max(0, (t - 0.8) / 0.2) * (y > 7)), y, -z]) for y, z in reversed(sec)]
        rings.append(ring)
        cols += [(0.24, 0.27, 0.30), (0.25, 0.28, 0.31), (0.40, 0.17, 0.12), (0.34, 0.14, 0.10), (0.34, 0.14, 0.10), (0.40, 0.17, 0.12), (0.25, 0.28, 0.31), (0.24, 0.27, 0.30)]
    m.loft(rings, [i * 0.8 for i in range(15)], [0, 0.35, 0.6, 1, 1.2, 1.5, 1.8, 2.1, 2.4], cols)
    deck_y = 16.0

    def lamp(p, s=0.55):
        lights.box((s, s, s), p, color=(1, 0.75, 0.38))

    # accommodation block and bridge at the stern
    bx = -L / 2 + 26
    m.box((15, 27, 29), (bx, deck_y + 13.5, 0), uv=0.12, color=(0.70, 0.68, 0.60))
    m.box((10, 3.4, 40), (bx + 2, deck_y + 27.5, 0), uv=0.12, color=(0.66, 0.64, 0.57))
    m.box((8.4, 1.5, 36), (bx + 3.1, deck_y + 27.9, 0), uv=0.12, color=(0.10, 0.13, 0.15))
    for f in range(7):
        m.box((15.3, 0.9, 25), (bx, deck_y + 3 + f * 3.3, 0), uv=0.12, color=(0.16, 0.19, 0.21))
        for z in range(-10, 12, 4):
            if rng.random() < 0.4:
                lamp((bx + 7.8, deck_y + 3 + f * 3.3, z + rng.uniform(-1, 1)), 0.7)
    m.box((7, 13, 8), (bx - 13, deck_y + 20, 0), uv=0.12, color=(0.42, 0.18, 0.13))
    for z, h in ((-6, 15), (4, 21), (9, 11)):
        m.tube([(bx, deck_y + 28, z), (bx + 0.4, deck_y + 28 + h, z)], [0.28, 0.1], 4, 0.1, color=(0.3, 0.3, 0.3))
        for k in range(3):
            m.box((0.2, 0.2, 5 - k), (bx + 0.2, deck_y + 30 + h * (0.4 + 0.2 * k), z), color=(0.3, 0.3, 0.3))
    # container stacks, thinned out and built on
    cl, ch, cw = 12.2, 2.6, 2.44
    for bay in range(12):
        x = bx + 24 + bay * 13.6
        if bay in (5, 9):
            continue
        base = [6, 7, 5, 8, 6, 0, 5, 7, 6, 0, 4, 3][bay]
        for row in range(11):
            z = (row - 5) * 2.55
            h = max(0, base + rng.choice([-3, -2, -1, -1, 0, 0, 0, 1]))
            for k in range(h):
                if rng.random() < 0.05 and k > 1:
                    continue
                c = np.array(rng.choice(TOWN)) * rng.uniform(0.75, 1.1)
                edge = row in (0, 10)
                m.box((cl, ch * 0.97, cw), (x + rng.uniform(-0.25, 0.25), deck_y + ch * (k + 0.5), z), rot("y", rng.uniform(-0.6, 0.6)), 0.12, tuple(c))
                if edge and rng.random() < 0.30:  # a home: window, awning, light
                    s = -1 if row == 0 else 1
                    m.box((2.2, 1.1, 0.2), (x + rng.uniform(-4, 4), deck_y + ch * (k + 0.55), z + s * cw / 2), color=(0.12, 0.13, 0.13))
                    if rng.random() < 0.7:
                        m.box((3.2, 0.14, 1.7), (x + rng.uniform(-3, 3), deck_y + ch * (k + 0.9), z + s * (cw / 2 + 0.8)), rot("x", 14 * s), color=tuple(np.array(rng.choice(TOWN)) * 1.15))
                    if rng.random() < 0.7:
                        lamp((x + rng.uniform(-4, 4), deck_y + ch * (k + 0.7), z + s * (cw / 2 + 0.4)))
            if h and rng.random() < 0.34:  # a shack on the roof
                sw, sh = rng.uniform(3, 6), rng.uniform(2, 3.4)
                y = deck_y + ch * h
                c = tuple(np.array(rng.choice(TOWN)) * 0.85)
                m.box((sw, sh, 2.4), (x + rng.uniform(-2.5, 2.5), y + sh / 2, z), rot("y", rng.uniform(-7, 7)), 0.12, c)
                m.box((sw + 1, 0.18, 3.2), (x, y + sh + 0.15, z), rot("z", rng.uniform(-9, 9)), 0.12, (0.40, 0.36, 0.33))
    for bay, hgt in ((5, 40), (9, 33)):  # two deck cranes, working again
        x = bx + 24 + bay * 13.6
        m.box((3, hgt, 3), (x, deck_y + hgt / 2, 0), uv=0.12, color=(0.66, 0.46, 0.14))
        m.box((5, 4.5, 5), (x, deck_y + hgt, 0), uv=0.12, color=(0.62, 0.42, 0.13))
        tip = np.array([x + (28 if bay == 5 else -24), deck_y + hgt + (13 if bay == 5 else 7), 15])
        a = np.array([x, deck_y + hgt, 1.5])
        for dz in (-0.9, 0.9):
            m.tube([a + (0, 0, dz), tip + (0, 0, dz * 0.4)], 0.42, 4, 0.1, color=(0.66, 0.46, 0.14))
        for t in np.linspace(0.1, 0.9, 7):
            p = a + (tip - a) * t
            m.box((0.35, 0.35, 1.9 * (1 - 0.5 * t)), p, color=(0.6, 0.42, 0.13))
        m.tube([tip, tip - (0, 17, 0)], 0.12, 4, 0.1, color=(0.12, 0.12, 0.12))
        m.box((6, 2.5, 2.4), tip - np.array([0, 18, 0]), rot("y", 24), 0.12, TOWN[1])
        lamp(a + (0, 3.4, 0), 1.0)
    # washing lines and strings of lights between the stacks
    for i in range(9):
        x0 = bx + 24 + rng.choice([0, 1, 2, 3, 6, 7]) * 13.6 + 5
        y0, z0 = deck_y + rng.uniform(13, 22), rng.choice([-13.5, 13.5])
        a, b = np.array([x0, y0, z0]), np.array([x0 + rng.uniform(12, 30), y0 + rng.uniform(-5, 4), z0])
        pts = [a + (b - a) * t - np.array([0, 2.2 * math.sin(math.pi * t), 0]) for t in np.linspace(0, 1, 8)]
        m.tube(pts, 0.09, 3, 0.1, color=(0.1, 0.1, 0.1))
        for p in pts[1:-1]:
            if i % 2: lamp(p, 0.45)
            else: m.box((1.1, 1.5, 0.08), p - np.array([0, 0.8, 0]), color=tuple(np.array(rng.choice(TOWN)) * 1.3))
    # floating market round the hull at the waterline
    for i in range(26):
        x = rng.uniform(-L / 2 + 30, L / 2 - 30); s = rng.choice([-1, 1]); z = s * (B / 2 + rng.uniform(4, 15))
        w, d = rng.uniform(5, 11), rng.uniform(4, 8)
        m.box((w, 0.8, d), (x, 0.7, z), rot("y", rng.uniform(-10, 10)), 0.12, (0.36, 0.29, 0.22))
        if rng.random() < 0.8:
            h = rng.uniform(2.2, 4)
            m.box((w * 0.6, h, d * 0.55), (x, 1.1 + h / 2, z), rot("y", rng.uniform(-10, 10)), 0.12, tuple(np.array(rng.choice(TOWN)) * 0.9))
            m.box((w * 0.8, 0.2, d * 0.8), (x, 1.2 + h, z), rot("x", rng.uniform(-10, 10)), 0.12, tuple(np.array(rng.choice(TOWN)) * 1.2))
            if rng.random() < 0.6: lamp((x, 1 + h * 0.7, z + s * d * 0.35), 0.6)
        if rng.random() < 0.35:
            m.tube([(x, 1, z), (x + 0.4, rng.uniform(7, 12), z)], 0.12, 4, 0.1, color=(0.25, 0.2, 0.16))
    lean = rot("z", 1.6) @ rot("x", -4.5)  # aground, down by the stern and leaning
    out = Mesh().merge(lights if kind == "lights" else m, lean, (0, -1.0, 0))
    return out


def build(job):
    name, out = job
    soften = None
    if name in ("deck_a", "deck_b", "deck_c"):
        m, sm = deck("abc".index(name[-1]) + 1)
    elif name in ("deck_rope", "mast", "mast_rope", "rope_coil", "flag", "container", "fish"):
        m, sm = globals()[name]()
    elif name in ("palm_a", "palm_b", "palm_c"):
        k = "abc".index(name[-1])
        m, tip = trunk(31 + k, [6.4, 5.3, 4.2][k], [1.6, -1.1, 0.7][k]); sm = 25
        with open(os.path.join(out, name + ".tip"), "w") as f:
            f.write(" ".join("%.3f" % x for x in tip))
    elif name in ("crown_a", "crown_b"):
        m, sm, soften = palm_crown(41 + "ab".index(name[-1])), 180, soft_leaves
    elif name == "palm_young":
        m, sm, soften = palm_crown(77, 11, 0.62, True), 180, soft_leaves
    elif name in ("grass_a", "grass_b"):
        m, sm, soften = grass(51 + "ab".index(name[-1])), 180, lambda p, n: np.array([p[0] * 1.5, 0.9, p[2] * 1.5])
    elif name == "island":
        m, sm = terrain(), 180
    elif name in ("town", "town_lights"):
        m, sm = town("lights" if "lights" in name else "ship"), 30
    tris = m.save(os.path.join(out, name + ".obj"), sm, soften, weld=name != "town")
    return f"{name}: {tris} tris, {os.path.getsize(os.path.join(out, name + '.obj')) // 1024} KB"


ALL = ["deck_a", "deck_b", "deck_c", "deck_rope", "mast", "mast_rope", "rope_coil", "flag", "container", "palm_a", "palm_b", "palm_c",
       "crown_a", "crown_b", "palm_young", "grass_a", "grass_b", "island", "town", "town_lights", "fish"]

if __name__ == "__main__":
    out, *names = sys.argv[1:]
    os.makedirs(out, exist_ok=True)
    with cf.ProcessPoolExecutor(min(4, os.cpu_count() or 1)) as ex:
        for line in ex.map(build, [(n, out) for n in names or ALL]):
            print(line)
