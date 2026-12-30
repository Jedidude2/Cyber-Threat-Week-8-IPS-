"""What tools/make_town.py builds Container Town with: meshes sorted by area and paint, the light that falls on them, plain solid shapes, marked spots and
the ways between them.

Metres, in the town's own frame: x towards the bow, y up from still water, z towards home. The same axes as Godot.
"""
import ctypes
import json
import math
import os
import struct
import subprocess
import tempfile
import numpy as np


def rot(axis, deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return {"x": np.array([[1, 0, 0], [0, c, -s], [0, s, c]]), "y": np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]),
            "z": np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])}[axis]


def unit(v):
    v = np.asarray(v, float)
    n = np.linalg.norm(v)
    return v / n if n > 1e-12 else v


# the six sides of a box: which way it faces, which way its picture runs, and which way is up in the picture
SIDES = [((1, 0, 0), (0, 0, -1), (0, 1, 0)), ((-1, 0, 0), (0, 0, 1), (0, 1, 0)), ((0, 1, 0), (1, 0, 0), (0, 0, -1)),
         ((0, -1, 0), (1, 0, 0), (0, 0, 1)), ((0, 0, 1), (1, 0, 0), (0, 1, 0)), ((0, 0, -1), (-1, 0, 0), (0, 1, 0))]
SIDES = [tuple(np.array(q, float) for q in s) for s in SIDES]
NAMES = ["+x", "-x", "+y", "-y", "+z", "-z"]


class Part:
    """One mesh: points, the way they face, where the picture goes and a colour. And three numbers for each point: how old its paint is
    (0 new, 1 rusted through), how much it glows by itself after dark, and 0 where the steel is ridged like a container."""

    def __init__(self):
        self.v, self.n, self.t, self.c, self.e, self.f, self.count = [], [], [], [], [], [], 0
        self.age, self.glow, self.flat = 0.22, 0.0, 1.0

    def look(self, age=None, glow=None, flat=None):
        """For everything added from here on."""
        self.age = self.age if age is None else age
        self.glow = self.glow if glow is None else glow
        self.flat = self.flat if flat is None else flat
        return self

    def add(self, v, n, t, faces, color=(1, 1, 1), extra=None):
        v = np.asarray(v, float).reshape(-1, 3)
        k = len(v)
        if k == 0:
            return self
        n = np.asarray(n, float)
        self.v.append(v)
        self.n.append(np.tile(n, (k, 1)) if n.ndim == 1 else n.reshape(-1, 3))
        self.t.append(np.asarray(t, float).reshape(-1, 2))
        c = np.asarray(color, float)
        self.c.append(np.tile(c, (k, 1)) if c.ndim == 1 else c.reshape(-1, 3))
        self.e.append(np.tile((self.age, self.glow, self.flat), (k, 1)) if extra is None else np.asarray(extra, float).reshape(-1, 3))
        self.f.append(np.asarray(faces, int).reshape(-1, 3) + self.count)
        self.count += k
        return self

    def arrays(self):
        return tuple(np.concatenate(a) for a in (self.v, self.n, self.t, self.c, self.e, self.f))

    def triangles(self):
        return sum(len(f) for f in self.f)

    def quad(self, a, b, c, d, uv=((0, 0), (1, 0), (1, 1), (0, 1)), color=(1, 1, 1)):
        """Four corners, against the clock when you look at its front."""
        a, b, c, d = (np.asarray(p, float) for p in (a, b, c, d))
        n = unit(np.cross(b - a, d - a) + np.cross(c - b, d - c))
        return self.add([a, b, c, d], n, uv, [(0, 2, 1), (0, 3, 2)], color)

    def box(self, size, at=(0, 0, 0), m=None, uv=1.0, color=(1, 1, 1), uv_at=(0, 0), skip="", turned=False, grade=None):
        """skip: sides nobody sees, such as "-y" or "+x-x". turned: the picture runs up instead of along. grade: how dark its foot is."""
        h = np.asarray(size, float) / 2
        m = np.eye(3) if m is None else np.asarray(m, float)
        at = np.asarray(at, float)
        V, N, T, F, C = [], [], [], [], []
        for name, (n, u, w) in zip(NAMES, SIDES):
            if name in skip:
                continue
            k = len(V)
            hu, hw = abs(np.dot(h, u)), abs(np.dot(h, w))
            for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                V.append(m @ (n * h + u * h * i + w * h * j) + at)
                N.append(m @ n)
                a, b = (i * hu + hu) * uv + uv_at[0], (j * hw + hw) * uv + uv_at[1]
                T.append((b, a) if turned else (a, b))
                C.append(np.asarray(color) * (1.0 if grade is None or abs(n[1]) > 0.5 else (grade if j < 0 else 1.0)))
            F += [(k, k + 2, k + 1), (k, k + 3, k + 2)]
        return self.add(V, N, T, F, C)

    def merge(self, other, m=None, move=(0, 0, 0), color=None):
        if other.count == 0:
            return self
        v, n, t, c, e, f = other.arrays()
        m = np.eye(3) if m is None else np.asarray(m, float)
        nn = n @ np.linalg.inv(m)
        nn /= np.linalg.norm(nn, axis=1, keepdims=True) + 1e-12
        if np.linalg.det(m) < 0:
            f = f[:, ::-1]
        return self.add(v @ m.T + np.asarray(move, float), nn, t, f, c * np.asarray(color) if color is not None else c, e)

    def tube(self, path, r, sides=5, uv=1.0, color=(1, 1, 1), caps=True, loop=False, v_span=None):
        path = [np.asarray(p, float) for p in path]
        if loop:
            path = path + [path[0]]
        rad = [r] * len(path) if np.ndim(r) == 0 else list(r) + ([r[0]] if loop else [])
        T = []
        for i in range(len(path)):
            T.append(unit(path[1] - path[-2]) if loop and i in (0, len(path) - 1) else unit(path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]))
        ref = np.array([0, 1.0, 0]) if abs(T[0][1]) < 0.9 else np.array([1.0, 0, 0])
        side = unit(np.cross(ref, T[0]))
        V, N, U, d = [], [], [], 0.0
        ang = np.linspace(0, 2 * math.pi, sides + 1)
        for i, (p, t, q) in enumerate(zip(path, T, rad)):
            side = unit(side - t * np.dot(side, t))
            up = np.cross(t, side)
            if i:
                d += np.linalg.norm(p - path[i - 1])
            out = np.cos(ang)[:, None] * side + np.sin(ang)[:, None] * up
            V.append(p + q * out)
            N.append(out)
            around = np.linspace(0, 2 * math.pi * max(rad) * uv, sides + 1) if v_span is None else np.linspace(v_span[0], v_span[1], sides + 1)
            U.append(np.stack([np.full(sides + 1, d * uv), around], 1))
        k = sides + 1
        F = []
        for i in range(len(path) - 1):
            for j in range(sides):
                a, b = i * k + j, i * k + j + 1
                F += [(a, a + k, b), (b, a + k, b + k)]
        # make sure that it faces outwards: a clock's way round, as Godot likes it
        V, N, U = np.concatenate(V), np.concatenate(N), np.concatenate(U)
        F = np.array(F)
        q = V[F[0]]
        if np.dot(np.cross(q[1] - q[0], q[2] - q[0]), N[F[0][0]]) > 0:
            F = F[:, ::-1]
        self.add(V, N, U, F, color)
        if caps and not loop:
            for i, s in ((0, -1), (len(path) - 1, 1)):
                if rad[i] > 0.015:
                    ring = V[i * k:i * k + sides]
                    o = np.arange(sides)
                    f = np.stack([np.full(sides, sides), o, (o + 1) % sides], 1)
                    n = T[i] * s
                    if np.dot(np.cross(ring[0] - path[i], ring[1] - path[i]), n) > 0:
                        f = f[:, ::-1]
                    self.add(np.vstack([ring, path[i]]), n, np.vstack([(ring - path[i])[:, :2] * uv, [[0, 0]]]), f, color)
        return self

    def grid(self, P, uv=None, color=(1, 1, 1), both=False, up=None):
        """A bent sheet from rows of points, P[i][j]. both: seen from either side. up: roughly the way it faces."""
        P = np.asarray(P, float)
        nu, nv = P.shape[:2]
        du, dv = np.gradient(P, axis=0) if nu > 1 else 0, np.gradient(P, axis=1)
        n = np.cross(du, dv)
        n /= np.linalg.norm(n, axis=2, keepdims=True) + 1e-12
        if uv is None:
            lu = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[:, nv // 2], axis=0), axis=1))])
            lv = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[nu // 2], axis=0), axis=1))])
            uv = np.stack(np.meshgrid(lu, lv, indexing="ij"), -1)
        i, j = np.meshgrid(np.arange(nu - 1), np.arange(nv - 1), indexing="ij")
        a = (i * nv + j).ravel()
        b, c, d = a + nv, a + nv + 1, a + 1
        f = np.concatenate([np.stack([a, c, b], 1), np.stack([a, d, c], 1)])
        if up is not None and (n * np.asarray(up, float)).sum() < 0:
            n, f = -n, f[:, ::-1]
        col = np.asarray(color, float)
        col = col.reshape(-1, 3) if col.ndim == 3 else col
        self.add(P, n, uv, f, col)
        if both:
            self.add(P, -n, uv, f[:, ::-1], col)
        return self

    def lathe(self, profile, sides=10, m=None, at=(0, 0, 0), color=(1, 1, 1), uv=1.0, caps=True):
        """Spins (radius, height) pairs round the upright axis. Every ring keeps a crisp edge."""
        m = np.eye(3) if m is None else np.asarray(m, float)
        at = np.asarray(at, float)
        ang = np.linspace(0, 2 * math.pi, sides + 1)
        ring = np.stack([np.cos(ang), np.zeros(sides + 1), np.sin(ang)], 1)
        up, d = np.array([0, 1.0, 0]), 0.0
        for (r0, y0), (r1, y1) in zip(profile[:-1], profile[1:]):
            ln = math.hypot(r1 - r0, y1 - y0)
            if ln < 1e-6:
                continue
            n = ring * ((y1 - y0) / ln) + up * ((r0 - r1) / ln)
            V = np.concatenate([ring * r0 + up * y0, ring * r1 + up * y1])
            u = ang / (2 * math.pi) * 2 * math.pi * max(r0, r1) * uv
            U = np.concatenate([np.stack([u, np.full(sides + 1, d * uv)], 1), np.stack([u, np.full(sides + 1, (d + ln) * uv)], 1)])
            d += ln
            F = []
            for j in range(sides):
                a, b = j, j + 1
                if r0 > 0.006:
                    F.append((a, b, a + sides + 1))
                if r1 > 0.006:
                    F.append((b, b + sides + 1, a + sides + 1))
            self.add(V @ m.T + at, np.concatenate([n, n]) @ m.T, U, F, color)
        if caps:
            for (r, y), s in ((profile[0], -1), (profile[-1], 1)):
                if r > 0.01:
                    V = np.concatenate([ring[:-1] * r + up * y, [up * y]])
                    o = np.arange(sides)
                    f = np.stack([np.full(sides, sides), o, (o + 1) % sides], 1)
                    if s < 0:
                        f = f[:, ::-1]
                    self.add(V @ m.T + at, m @ (up * s), V[:, [0, 2]] * uv, f, color)
        return self


class Rays:
    """Follows rays through a pile of triangles, to find out how much light gets to a point. The part written in C is rays.c."""
    c = None

    def __init__(self, triangles):
        if Rays.c is None:
            lib = os.path.join(tempfile.mkdtemp(prefix="rays"), "rays.so")
            here = os.path.dirname(os.path.abspath(__file__))
            subprocess.run([os.environ.get("CC", "cc"), "-O3", "-march=native", "-ffast-math", "-shared", "-fPIC", "-o", lib, os.path.join(here, "rays.c"), "-lm"], check=True)
            c = ctypes.CDLL(lib)
            c.pile_make.restype = ctypes.c_void_p
            c.pile_make.argtypes = [ctypes.c_void_p, ctypes.c_int]
            c.pile_trace.argtypes = [ctypes.c_void_p] * 4 + [ctypes.c_int, ctypes.c_int, ctypes.c_void_p]
            Rays.c = c
        t = np.ascontiguousarray(np.asarray(triangles).reshape(-1, 9), np.float32)
        self.pile = self.c.pile_make(t.ctypes.data, len(t))

    def clear(self, o, d, reach):
        """Is there nothing in the way?"""
        o, d = np.ascontiguousarray(o, np.float32), np.ascontiguousarray(d, np.float32)
        r = np.ascontiguousarray(np.broadcast_to(reach, len(o)), np.float32)
        hit = np.empty(len(o), np.int32)
        self.c.pile_trace(self.pile, o.ctypes.data, d.ctypes.data, r.ctypes.data, len(o), 1, hit.ctypes.data)
        return hit < 0

    def sky(self, p, n, rays=20, reach=14.0):
        """How much of the open air each point sees, 0 to 1."""
        i = np.arange(rays) + 0.5
        r, ph = np.sqrt(i / rays), i * 2.39996
        base = np.stack([r * np.cos(ph), r * np.sin(ph), np.sqrt(np.maximum(1 - r * r, 0.0025))], 1)
        a = np.cross(n, np.where(np.abs(n[:, 1:2]) < 0.9, [[0, 1.0, 0]], [[1.0, 0, 0]]))
        a /= np.linalg.norm(a, axis=1, keepdims=True) + 1e-9
        b = np.cross(n, a)
        o = p + n * 0.04
        got = np.zeros(len(p))
        for k in range(rays):
            got += self.clear(o, a * base[k, 0] + b * base[k, 1] + n * base[k, 2], reach)
        return got / rays

    def lamp(self, p, n, at, reach):
        """How brightly a lamp shines on each point."""
        d = np.asarray(at, float) - p
        l = np.linalg.norm(d, axis=1)
        out = np.zeros(len(p))
        face = (n * d).sum(1) / np.maximum(l, 0.05)
        near = np.nonzero((l < reach) & (face > -0.25))[0]
        if len(near):
            o = p[near] + n[near] * 0.04
            v = np.asarray(at, float) - o
            q = np.linalg.norm(v, axis=1)
            clear = self.clear(o, v / np.maximum(q, 1e-6)[:, None], np.maximum(q - 0.25, 0.001))
            l, face = l[near], face[near]
            out[near] = (0.22 + 0.78 * clear) * (0.34 + 0.66 * np.clip(face, 0, 1)) / (0.40 + 0.17 * l ** 2) * (1 - (l / reach) ** 2) ** 2
        return out


UV = {"wood": 1 / 2.6, "scuffed": 1 / 2.6, "iron": 0.8, "fabric": 0.7, "rope": 6.0}


class Town:
    def __init__(self):
        self.lamps = []  # where, how strong, how far it reaches
        self.own = {}    # the same for things that only come later: their lamps light nothing but themselves
        self.parts, self.solids, self.spots, self.ways, self.links, self.extra = {}, {}, {}, {}, [], {}

    def part(self, area, paint):
        return self.parts.setdefault((area, paint), Part())

    def box(self, area, paint, size, at, color=(1, 1, 1), m=None, solid=False, **more):
        more.setdefault("uv", UV.get(paint, 1.0))
        self.part(area, paint).box(size, at, m, color=color, **more)
        if solid:
            self.solid(area, size, at, m)

    def shade(self, size, at, m=None):
        """A box that only throws a shadow. The real thing has too much in it to be drawn again for that."""
        self.part("shade", "shade").box(size, at, m)

    def solid(self, area, size, at, m=None, shade=True):
        if shade and not area.startswith("grow_"):
            self.shade([max(float(s) - 0.06, 0.02) for s in size], at, m)
        self.solids.setdefault(area, []).append({"size": [round(float(s), 4) for s in size], "at": [round(float(s), 4) for s in at],
                                                 "turn": None if m is None else [round(float(q), 6) for q in np.asarray(m).ravel()]})

    def spot(self, name, at, faces=0.0, **meta):
        """faces: which way somebody looks here, in degrees: 0 is along -z, 90 along -x, 180 along +z and -90 along +x."""
        self.spots[name] = {"at": [round(float(q), 3) for q in at], "turn": float(faces), **meta}

    def way(self, name, at, *to):
        """A point on a path people can walk, and the points it leads to."""
        self.ways[name] = [round(float(q), 3) for q in at]
        for other in to:
            self.links.append([name, other])

    def light(self, quick=False):
        """Works out for every point how much sky it sees and what the lamps give it."""
        some = [(k, p.arrays()) for k, p in sorted(self.parts.items()) if p.count]
        if quick:
            return {k: (np.ones(len(a[0])), np.zeros(len(a[0]))) for k, a in some}
        stops = [a[0][a[5]] for k, a in some if k[1] not in ("cloth", "lamp", "signs", "bed", "rock", "shade") and not k[0].startswith("grow_")]
        rays = Rays(np.concatenate(stops))
        P, N = np.concatenate([a[0] for k, a in some]), np.concatenate([a[1] for k, a in some])
        key = np.round(np.concatenate([P / 0.05, N * 6], 1)).astype(np.int64)
        _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
        back = back.ravel()
        p, n = P[first], N[first]
        sky = rays.sky(p, n)
        lamp = np.zeros(len(p))
        cloth = np.concatenate([np.full(len(a[0]), k[1] == "fabric") for k, a in some])[first]
        for at, strong, reach in self.lamps:
            lamp += strong * rays.lamp(p, n, at, reach * 1.5)
            lamp[cloth] += 0.8 * strong * rays.lamp(p[cloth], -n[cloth], at, reach * 1.5)  # it shines through
        out, i = {}, 0
        for k, a in some:
            q = back[i:i + len(a[0])]
            out[k] = (sky[q], lamp[q])
            for at, strong, reach in self.own.get(k[0], []):
                out[k] = (sky[q], out[k][1] + strong * rays.lamp(a[0], a[1], at, reach * 1.5) + (0.8 * strong * rays.lamp(a[0], -a[1], at, reach * 1.5) if k[1] == "fabric" else 0))
            i += len(a[0])
        return out

    def split(self, area, x, west, east):
        """Cuts an area in two along the ship, so that only the half you are in has to be drawn."""
        for (where, paint) in [k for k in self.parts if k[0] == area]:
            p = self.parts.pop((where, paint))
            a = p.arrays()
            side = a[0][a[5]].mean(1)[:, 0] < x
            for f, title in ((a[5][side], west), (a[5][~side], east)):
                if len(f):
                    used, back = np.unique(f, return_inverse=True)
                    self.part(title, paint).add(a[0][used], a[1][used], a[2][used], back.reshape(-1, 3), a[3][used], a[4][used])

    def save(self, stem, plan, quick=False, groups={}):
        """groups: areas that are drawn together, so that there are fewer things to draw."""
        for (area, paint), p in sorted(self.parts.items()):
            if area.startswith("grow_") and paint == "steel":   # fewer things to draw
                self.part(area, "scuffed").merge(p)
                del self.parts[area, paint]
            elif area in groups and groups[area] != area:
                self.part(groups[area], paint).merge(p)
                del self.parts[area, paint]
        lit = self.light(quick)
        meshes, blob, at = [], [], 0

        def put(a, kind):
            nonlocal at
            b = np.ascontiguousarray(a, dtype=kind).tobytes()
            b += b"\0" * (-len(b) % 4)
            blob.append(b)
            at += len(b)
            return at - len(b)

        total = 0
        for (area, paint), p in sorted(self.parts.items()):
            if p.count == 0:
                continue
            v, n, t, c, e, f = p.arrays()
            total += len(f)
            c = np.clip(c, 0, 1) ** (1.0 if paint in ("cloth", "bed", "rock") else 2.2)  # they are given as they look on a screen. For cloth and the sea bed they are data for the shader
            sky, lamp = lit[area, paint]
            if paint == "lamp":
                sky = np.where(e[:, 2] > 0.5, 1.0, 0.0)  # one that always burns says that it sees no sky
            u8 = lambda some: (np.clip(np.stack(some, 1), 0, 1) * 255).round().astype(np.uint8)
            col = u8([c[:, 0], c[:, 1], c[:, 2], e[:, 2]])
            own = u8([sky, np.sqrt(np.clip(lamp / 2.4, 0, 1)), e[:, 1], e[:, 0]])
            meshes.append({"where": area, "paint": paint, "points": len(v), "corners": int(f.size), "v": put(v, "<f4"), "n": put(n, "<f4"), "uv": put(t, "<f4"),
                           "colour": put(col, "u1"), "custom": put(own, "u1"), "index": put(f, "<i4")})
        head = json.dumps({"meshes": meshes}, separators=(",", ":")).encode()
        with open(stem + ".bin", "wb") as o:
            o.write(struct.pack("<4sI", b"TOWN", len(head)))
            o.write(head)
            o.write(b" " * (-(8 + len(head)) % 4))
            for b in blob:
                o.write(b)
        with open(stem + ".json", "w") as o:
            json.dump({"solids": self.solids, "spots": self.spots, "ways": self.ways, "links": self.links, **self.extra, **plan}, o, separators=(",", ":"))
        print("%d meshes, %d triangles, %d solid shapes, %d spots" % (len(meshes), total, sum(len(s) for s in self.solids.values()), len(self.spots)))
