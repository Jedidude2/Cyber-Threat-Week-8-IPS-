"""Shapes that the five places at sea share: ladders, rails, gratings, towers, pipes, and a file to keep them all in.

It builds on wreck_kit.py. x is right, y is up and z is towards you, the same as in the game. A mesh is known by where it is
and by its paint, and carries for every corner its colour, how much sky reaches it and how far it has rusted.
"""
import ctypes
import json
import math
import os
import struct
import subprocess
import tempfile
import numpy as np
from wreck_kit import Part, Solids, ring, turn, unit  # noqa: F401

SEE_THROUGH = ("glass", "lamp", "lens", "signs", "rope")


class Site:
    """One place, or one thing with a middle of its own."""

    def __init__(self, title):
        self.title, self.parts, self.solids, self.spots = title, {}, {}, {}

    def part(self, where, paint):
        return self.parts.setdefault((where, paint), Part())

    def solid(self, where="solid"):
        return self.solids.setdefault(where, Solids())

    def group(self, m=None, move=(0, 0, 0)):
        return Group(self, m, move)


class Group:
    """Some shapes that share a turn and a place. Call done() at the end."""

    def __init__(self, site, m=None, move=(0, 0, 0)):
        self.site, self.m, self.move = site, np.eye(3) if m is None else np.asarray(m, float), np.asarray(move, float)
        self.parts, self.solids = {}, {}

    def part(self, where, paint):
        return self.parts.setdefault((where, paint), Part())

    def solid(self, where="solid"):
        return self.solids.setdefault(where, Solids())

    def to(self, p):
        return self.m @ np.asarray(p, float) + self.move

    def spot(self, title, at, out=(0, 0, 1), up=(0, 1, 0), **more):
        self.site.spots[title] = dict(at=[round(float(v), 4) for v in self.to(at)], out=[round(float(v), 5) for v in self.m @ unit(out)], up=[round(float(v), 5) for v in self.m @ unit(up)], **more)

    def done(self):
        for key, p in self.parts.items():
            self.site.part(*key).merge(p, self.m, self.move)
        for where, s in self.solids.items():
            o = self.site.solid(where)
            for size, move, m in s.boxes:
                o.boxes.append((size, self.m @ move + self.move, self.m @ m))
            for t in s.tris:
                o.tris.append(t @ self.m.T + self.move)
        return self


# ---------------------------------------------------------------- shapes

def rod(p, a, b, r=0.03, sides=6, color=(1, 1, 1), age=0.4, caps=True):
    p.tube([a, b], r, sides, color, age, caps=caps)


def turned(p, profile, sides=16, color=(1, 1, 1), age=0.4, sharp=32.0, arc=(0.0, 360.0), solid=None):
    """Spins (radius, height) round the upright axis like Part.lathe, but with rows that run round it and columns that run up."""
    prof = [np.asarray(q, float) for q in profile]
    runs, now = [], [prof[0]]
    for i in range(1, len(prof)):
        now.append(prof[i])
        if i < len(prof) - 1 and np.dot(unit(prof[i] - prof[i - 1]), unit(prof[i + 1] - prof[i])) < math.cos(math.radians(sharp)):
            runs.append(now); now = [prof[i]]
    runs.append(now)
    full = arc[1] - arc[0] >= 359.9
    ang = np.radians(np.linspace(arc[0], arc[1], sides + 1))
    d = 0.0
    for run in runs:
        L = [d]
        for a, b in zip(run[:-1], run[1:]):
            d += np.linalg.norm(b - a); L.append(d)
        P = np.array([[[r * math.cos(q), y, r * math.sin(q)] for q in ang] for r, y in run])
        if abs(run[-1][1] - run[0][1]) > 1.0:
            L = [y for _, y in run]
        wide = max(max(q[0] for q in run), 0.01)
        uv = np.stack(np.meshgrid(ang * wide, L, indexing="xy"), -1)
        along = run[-1] - run[0]
        way = np.array([along[1], -along[0]])
        out = np.array([[[way[0] * math.cos(q), way[1], way[0] * math.sin(q)] for q in ang] for _ in run])
        p.sheet(P, uv, color, age, out=out, close=full)
        if solid is not None:
            solid.sheet(P)


def ladder(p, foot, top, out, wide=0.46, color=(1, 1, 1), age=0.5, hoops=False, rung=0.30):
    """Two rails and rungs, and a cage of hoops if it goes high. "out" is the side you climb on."""
    foot, top = np.asarray(foot, float), np.asarray(top, float)
    up = unit(top - foot); out = unit(np.asarray(out, float) - up * np.dot(out, up)); side = np.cross(up, out)
    high = np.linalg.norm(top - foot)
    for s in (-1, 1):
        rod(p, foot + side * s * wide / 2, top + side * s * wide / 2, 0.026, 6, color, age)
    for i in range(int(high / rung)):
        a = foot + up * (i + 0.6) * rung
        rod(p, a - side * wide / 2, a + side * wide / 2, 0.016, 4, color, age, False)
    if hoops:
        bow = [(math.sin(t) * 0.36, 0.05 + 0.68 * (1 - abs(t / 1.95) ** 2.4)) for t in np.linspace(-1.95, 1.95, 9)]
        bow[0], bow[-1] = (-wide / 2, 0.0), (wide / 2, 0.0)
        heights = np.arange(2.3, high + 0.9, 1.05)
        for h in heights:
            p.tube([foot + up * h + side * x + out * z for x, z in bow], 0.014, 4, color, age, caps=False)
        for k in (2, 4, 6):
            x, z = bow[k]
            rod(p, foot + up * heights[0] + side * x + out * z, foot + up * heights[-1] + side * x + out * z, 0.012, 4, color, age, False)


def rail(p, points, high=1.02, mid=(0.55,), r=0.024, color=(1, 1, 1), age=0.5, solid=None, posts=True, close=False):
    """A handrail along some points on a floor."""
    pts = [np.asarray(q, float) for q in points]
    up = np.array([0, 1.0, 0])
    for h in (high, *mid):
        p.tube([q + up * h for q in pts], r, 5, color, age, loop=close, caps=not close)
    if posts:
        for q in pts:
            rod(p, q, q + up * high, r * 1.1, 5, color, age, False)
    if solid is not None:
        for a, b in zip(pts, pts[1:] + ([pts[0]] if close else [])):
            if a is b or np.linalg.norm(b - a) < 1e-6:
                continue
            u = unit(b - a); n = np.cross(u, up)
            solid.box((np.linalg.norm(b - a), high, 0.05), (a + b) / 2 + up * high / 2, np.stack([u, up, n], 1))


def wheel(p, r=0.17, thick=0.019, spokes=5, color=(1, 1, 1), age=0.3):
    """A valve's hand wheel. It lies in the plane of x and y and turns about z."""
    p.tube(ring((0, 0, 0), (0, 0, 1), r, 16), thick, 6, color, age, loop=True)
    for i in range(spokes):
        a = 2 * math.pi * i / spokes
        rod(p, (0, 0, 0), (math.cos(a) * r, math.sin(a) * r, 0), thick * 0.72, 5, color, age, False)
    p.tube([(0, 0, -0.05), (0, 0, 0.035)], 0.034, 8, color, age)


def flange(p, at, way, r, color=(1, 1, 1), age=0.5, thick=0.05, bolts=6):
    """Two plates that a pipe is bolted together with."""
    at, way = np.asarray(at, float), unit(way)
    p.tube([at - way * thick, at + way * thick], r, 12, color, age)
    for q in ring(at, way, r * 0.78, bolts):
        rod(p, q - way * (thick + 0.022), q + way * (thick + 0.022), 0.016, 6, (0.35, 0.33, 0.30), 0.3)


def rust_down(part_v, low, high, a, b):
    """An age that goes from a at the bottom to b at the top."""
    return np.interp(part_v, [low, high], [a, b])


def bumps(x, z, seed, long=(4.0, 15.0), many=8):
    """Rolling ground, about -1 to 1."""
    r = np.random.default_rng(seed)
    out = np.zeros(np.broadcast(x, z).shape)
    for _ in range(many):
        a, l, q = r.uniform(0, 2 * math.pi), r.uniform(*long), r.uniform(0, 6.28)
        out += np.sin((x * math.cos(a) + z * math.sin(a)) * 2 * math.pi / l + q) * l / long[1]
    return out / (many * 0.36)


def ground(site, height, x0, x1, z0, z1, step, paint="rock", where="ground", floor=-11.08, colour=None):
    """A piece of land from a function of x and z. Whatever lies under the sea bed is left out."""
    x, z = np.meshgrid(np.arange(x0, x1 + step / 2, step), np.arange(z0, z1 + step / 2, step), indexing="ij")
    y = height(x, z)
    P = np.stack([x, y, z], -1)
    q = Part()
    c = np.stack([np.zeros_like(x), np.zeros_like(x), np.ones_like(x)], -1) if colour is None else colour(x, y, z)
    q.sheet(P, np.stack([x, z], -1), c, 0.0, out=(0, 1, 0))
    v, n, t, col, ag, f = q.arrays()
    keep = v[f][:, :, 1].max(1) > floor
    used, new = np.unique(f[keep], return_inverse=True)
    site.part(where, paint).add(v[used], n[used], t[used], new.reshape(-1, 3), col[used], ag[used])
    site.solid("ground").tris.append(v[f[keep]])


def water_line(site, around, step=0.5, legs=(), blocks=()):
    """How far every bit of the water is from what stands in it, for the foam. A leg is (x, z, radius). A block is its middle, the way
    its first side runs, and half of both sides."""
    q = -around + step * np.arange(int(round(2 * around / step)) + 1)
    x, z = np.meshgrid(q, q, indexing="ij")
    far = np.full(x.shape, 9.0)
    for cx, cz, r in legs:
        far = np.minimum(far, np.hypot(x - cx, z - cz) - r)
    for c, u, a, b in blocks:
        u = np.asarray(u, float) / np.hypot(*u)
        i, k = np.abs((x - c[0]) * u[0] + (z - c[1]) * u[1]) - a, np.abs(-(x - c[0]) * u[1] + (z - c[1]) * u[0]) - b
        far = np.minimum(far, np.hypot(np.maximum(i, 0), np.maximum(k, 0)) + np.minimum(np.maximum(i, k), 0))
    site.spots["Foam"] = dict(at=[0, 0, 0], out=[0, 0, 1], up=[0, 1, 0], step=step, x=-around, z=-around, far=[[round(float(v), 2) for v in row] for row in np.clip(far, -1, 9)])


# ---------------------------------------------------------------- light

_c = None


def tracer():
    """The part written in C, see rays.c."""
    global _c
    if _c is None:
        lib = os.path.join(tempfile.mkdtemp(prefix="rays"), "rays.so")
        here = os.path.dirname(os.path.abspath(__file__))
        subprocess.run([os.environ.get("CC", "cc"), "-O3", "-march=native", "-ffast-math", "-shared", "-fPIC", "-o", lib, os.path.join(here, "rays.c"), "-lm"], check=True)
        _c = ctypes.CDLL(lib)
        _c.pile_make.restype = ctypes.c_void_p
        _c.pile_make.argtypes = [ctypes.c_void_p, ctypes.c_int]
        _c.pile_free.argtypes = [ctypes.c_void_p]
        _c.pile_trace.argtypes = [ctypes.c_void_p] * 4 + [ctypes.c_int, ctypes.c_int, ctypes.c_void_p]
    return _c


def bake(site, rays=22, bounce=0.45, reach=40.0):
    """How much of the sky reaches every corner, with a little that comes back off the walls."""
    meshes = []
    for (where, paint), p in site.parts.items():
        if p.count:
            v, n, t, c, a, f = p.arrays()
            meshes.append(dict(where=where, paint=paint, v=v, n=n, t=t, c=c, a=a, f=f, sky=np.ones(len(v))))
    block = [m for m in meshes if m["paint"] not in SEE_THROUGH]
    if not block or rays == 0:
        return meshes
    c = tracer()
    tris = np.ascontiguousarray(np.concatenate([m["v"][m["f"]] for m in block]).reshape(-1, 9), np.float32)
    pile = c.pile_make(tris.ctypes.data, len(tris))
    start = np.cumsum([0] + [len(m["v"]) for m in block])
    corner = np.concatenate([m["f"] + s for m, s in zip(block, start)])
    P, N = np.concatenate([m["v"] for m in block]), np.concatenate([m["n"] for m in block])
    N = N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-9)
    key = np.round(np.concatenate([P, N * 0.4], 1) / 0.02).astype(np.int64)
    _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
    back = back.ravel(); p, n = P[first], N[first]
    i = np.arange(rays) + 0.5
    r, ph = np.sqrt(i / rays), i * 2.39996
    base = np.stack([r * np.cos(ph), r * np.sin(ph), np.sqrt(np.maximum(1 - r * r, 0.0025))], 1)
    spin = np.random.default_rng(1).uniform(0, 2 * math.pi, len(p))
    a = np.cross(n, np.where(np.abs(n[:, 1:2]) < 0.9, [[0, 1.0, 0]], [[1.0, 0, 0]]))
    a /= np.linalg.norm(a, axis=1, keepdims=True) + 1e-9
    b = np.cross(n, a)
    ca, sa = np.cos(spin)[:, None], np.sin(spin)[:, None]
    a, b = a * ca + b * sa, b * ca - a * sa
    hit = np.empty((len(p), rays), np.int32)
    o = np.ascontiguousarray(p + n * 0.03, np.float32)
    far = np.full(len(p), reach, np.float32)
    for k in range(rays):
        d = np.ascontiguousarray(a * base[k, 0] + b * base[k, 1] + n * base[k, 2], np.float32)
        got = np.empty(len(p), np.int32)
        c.pile_trace(pile, o.ctypes.data, d.ctypes.data, far.ctypes.data, len(p), 0, got.ctypes.data)
        hit[:, k] = got
    c.pile_free(pile)
    direct = (hit == -1).mean(1)
    now = direct.copy()
    corner = back[corner]
    for _ in range(3):
        face = np.append(now[corner].mean(1), 0.0)
        now = direct + bounce * face[np.where(hit >= 0, hit, len(face) - 1)].mean(1)
    for m, s in zip(block, start):
        m["sky"] = np.clip(now[back[s:s + len(m["v"])]], 0, 1)
    return meshes


# ---------------------------------------------------------------- saving

def save(sites, path, rays=22):
    """Everything in one file, in the same layout as the wreck's. game/workshop/build/sites.gd reads it."""
    blobs, at, head = [], 0, {}

    def put(a):
        nonlocal at
        b = np.ascontiguousarray(a).tobytes()
        b += b"\0" * (-len(b) % 4)
        blobs.append(b); here = at; at += len(b)
        return here

    def b8(a):
        return np.clip(np.round(np.asarray(a) * 255), 0, 255).astype(np.uint8)
    for s in sites:
        table, count = [], 0
        for m in bake(s, rays):
            k = len(m["v"])
            col = np.concatenate([b8(np.clip(m["c"], 0, 1)), b8(m["sky"])[:, None]], 1)
            cus = np.stack([np.zeros(k, np.uint8), np.full(k, 255, np.uint8), b8(m["a"]), np.zeros(k, np.uint8)], 1)
            f = m["f"][:, ::-1]                                     # Godot goes round the other way
            count += len(f)
            table.append(dict(where=m["where"], paint=m["paint"], points=k, corners=int(f.size), v=put(m["v"].astype("<f4")), n=put(m["n"].astype("<f4")), uv=put(m["t"].astype("<f4")),
                              colour=put(col), custom=put(cus), index=put(f.astype("<i4").ravel())))
        solids = {}
        for where, so in s.solids.items():
            tris = np.concatenate(so.tris) if so.tris else np.zeros((0, 3, 3))
            solids[where] = dict(boxes=[dict(size=[round(float(v), 4) for v in a], at=[round(float(v), 4) for v in b], turn=[round(float(v), 6) for v in m.ravel()]) for a, b, m in so.boxes],
                                 points=int(tris.shape[0] * 3), tris=put(tris[:, ::-1].astype("<f4").reshape(-1, 3)))
        head[s.title] = dict(meshes=table, solids=solids, spots=s.spots)
        print("%-12s %6d triangles in %2d meshes, %3d boxes" % (s.title, count, len(table), sum(len(v["boxes"]) for v in solids.values())))
    words = json.dumps(head).encode()
    with open(path + ".new", "wb") as o:
        o.write(struct.pack("<4sI", b"SITE", len(words))); o.write(words); o.write(b" " * (-(8 + len(words)) % 4))
        for b in blobs:
            o.write(b)
    os.replace(path + ".new", path)
    print("%s: %.1f MB" % (os.path.basename(path), os.path.getsize(path) / 1e6))
