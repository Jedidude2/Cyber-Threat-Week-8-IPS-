"""Shapes for things under water, made from grids of points and from solid noise. Used by make_reef.py, plant_reef.py and make_sea_life.py.

Every piece is painted by colours in the mesh over one shared picture (reef.webp). The picture is a sheet of patches,
so each piece says which patch it wants. How much a point sways in the swell is hidden in the whole part of u:
0 stays still and 15 moves the most. The whole part of v says how much of its own colour it keeps when a copy is tinted:
0 takes all of the tint and 3 takes none. shaders/reef.gdshaderinc takes them apart again.
"""
import math
import numpy as np

# Patches of the shared picture, in fractions of its size: left, top, right, bottom
PATCH = {
    "polyp": (0.0, 0.0, 0.5, 0.5),        # little cups all over, for branching coral
    "brain": (0.5, 0.0, 1.0, 0.5),        # winding grooves
    "ridge": (0.0, 0.5, 0.5, 0.75),       # ridges that run along u: plates, shells, sponges
    "blade": (0.5, 0.5, 1.0, 0.625),      # a strap of kelp, base to tip
    "grass": (0.5, 0.625, 1.0, 0.6875),   # sea grass
    "frond": (0.5, 0.6875, 1.0, 0.75),    # brown weed with little floats
    "flesh": (0.0, 0.75, 0.25, 1.0),      # smooth, with a few long strokes
    "spots": (0.25, 0.75, 0.5, 1.0),      # the lips of a giant clam
    "pores": (0.5, 0.75, 0.75, 1.0),      # sponge
    "crust": (0.75, 0.75, 1.0, 1.0),      # dead coral and stones
}
PAD = 0.006  # keeps clear of the next patch when the picture is drawn small


def unit(v, axis=-1):
    v = np.asarray(v, float)
    n = np.linalg.norm(v, axis=axis, keepdims=True)
    return v / np.maximum(n, 1e-12)


def rgb(text):
    """A colour as it looks on a screen: "#e07a5f"."""
    return np.array([int(text[i:i + 2], 16) for i in (1, 3, 5)]) / 255.0


def mix(a, b, t):
    t = np.asarray(t, float)
    if np.ndim(a) and np.ndim(t) == np.ndim(a) and np.shape(t)[-1] != np.shape(a)[-1]:
        t = t[..., None]
    return np.asarray(a) * (1 - t) + np.asarray(b) * t


def ramp(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def turn(axis, angle):
    """A rotation matrix from an axis and an angle in radians."""
    x, y, z = unit(axis)
    c, s, k = math.cos(angle), math.sin(angle), 1 - math.cos(angle)
    return np.array([[c + x * x * k, x * y * k - z * s, x * z * k + y * s], [y * x * k + z * s, c + y * y * k, y * z * k - x * s], [z * x * k - y * s, z * y * k + x * s, c + z * z * k]])


def upright(up, spin=0.0):
    """Stands something along "up", turned round itself by "spin" radians."""
    y = unit(up)
    x = unit(np.cross([0.0, 0.0, 1.0] if abs(y[2]) < 0.9 else [1.0, 0.0, 0.0], y))
    z = np.cross(x, y)
    b = np.stack([x, y, z], 1)
    c, s = math.cos(spin), math.sin(spin)
    return b @ np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


class Piece:
    """A mesh in the making. Points are kept as rows, so big pieces are quick to put together."""

    def __init__(self):
        self.v, self.n, self.c, self.t, self.w, self.o, self.f = [], [], [], [], [], [], []
        self.count = 0

    def add(self, v, f, t, c, w=0.0, n=None, patch=None, own=0.0):
        """v points, f triangles facing out, t where on the patch (0 to 1), c colour, w sway 0 to 1, n normals.
        own: 0 takes the tint the game gives this copy, 1 keeps its own colour."""
        v = np.asarray(v, float).reshape(-1, 3)
        f = np.asarray(f, int).reshape(-1, 3)
        t = np.asarray(t, float).reshape(-1, 2).copy()
        c = np.broadcast_to(np.asarray(c, float), (len(v), 3)) if np.ndim(c) < 2 else np.asarray(c, float).reshape(-1, 3)
        w = np.broadcast_to(np.asarray(w, float), (len(v),)) if np.ndim(w) == 0 else np.asarray(w, float).reshape(-1)
        own = np.broadcast_to(np.asarray(own, float), (len(v),)) if np.ndim(own) == 0 else np.asarray(own, float).reshape(-1)
        if patch:
            l, u, r, d = PATCH[patch]
            t = np.clip(t, 0, 1) * (np.array([r - l, d - u]) - 2 * PAD) + np.array([l, u]) + PAD
        if n is None:
            n = smooth(v, f)
        self.v.append(v); self.n.append(np.asarray(n, float).reshape(-1, 3)); self.c.append(c); self.t.append(t); self.w.append(w); self.o.append(own)
        self.f.append(f + self.count)
        self.count += len(v)
        return self

    def grid(self, p, t, c, w=0.0, patch=None, round_=False, flip=False, n=None, own=0.0):
        """Skins a grid of points (rows, columns, 3). round_: the last column sits on the first."""
        p = np.asarray(p, float)
        a, b = p.shape[:2]
        i = np.arange(a * b).reshape(a, b)
        q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)
        f = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        if flip:
            f = f[:, ::-1]
        v = p.reshape(-1, 3)
        area = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1)
        f = f[area > 1e-9]
        t = np.asarray(t, float)
        cc = np.broadcast_to(np.asarray(c, float), (a, b, 3)) if np.ndim(c) < 3 else c
        ww = np.broadcast_to(np.asarray(w, float), (a, b)) if np.ndim(w) < 2 else w
        oo = np.broadcast_to(np.asarray(own, float), (a, b)) if np.ndim(own) < 2 else own
        return self.add(v, f, t.reshape(-1, 2), cc.reshape(-1, 3), ww.reshape(-1), n, patch, oo.reshape(-1))

    def tube(self, path, radius, sides, c, w=0.0, patch="polyp", along=(0, 1), rnd=1.0, tip=0.0, squash=1.0, own=0.0):
        """A rod along a path. rnd: how much of the patch goes round it. tip: a rounded end this many radii long."""
        path = np.asarray(path, float)
        r = np.broadcast_to(np.asarray(radius, float), (len(path),)).copy()
        k = len(path)
        c = np.broadcast_to(np.asarray(c, float), (k, 3)).copy() if np.ndim(c) < 2 else np.asarray(c, float).copy()
        w = np.broadcast_to(np.asarray(w, float), (k,)).copy()
        own = np.broadcast_to(np.asarray(own, float), (k,)).copy()
        s = np.linspace(along[0], along[1], k)
        if tip < 0:                                  # just a point on the end
            path = np.vstack([path, path[-1] - unit(path[-1] - path[-2]) * r[-1] * tip])
            r = np.append(r, 0.0)
            c, w, s, own = np.vstack([c, c[-1:]]), np.append(w, w[-1]), np.append(s, s[-1]), np.append(own, own[-1])
        if tip > 0:
            d = unit(path[-1] - path[-2])
            path = np.vstack([path, path[-1] + d * r[-1] * tip * 0.7, path[-1] + d * r[-1] * tip])
            r = np.append(r, [r[-1] * 0.62, 0.0])
            c, w, s, own = np.vstack([c, c[-1:], c[-1:]]), np.append(w, [w[-1], w[-1]]), np.append(s, [s[-1], s[-1]]), np.append(own, [own[-1], own[-1]])
        side, up = frames(path)
        a = np.linspace(0, 2 * np.pi, sides + 1)
        p = path[:, None] + r[:, None, None] * (np.cos(a)[None, :, None] * side[:, None] + np.sin(a)[None, :, None] * up[:, None] * squash)
        t = np.stack(np.broadcast_arrays(s[:, None], np.linspace(0, rnd, sides + 1)[None]), -1)
        return self.grid(p, t, np.repeat(c[:, None], sides + 1, 1), np.repeat(w[:, None], sides + 1, 1), patch, True, flip=True, own=np.repeat(own[:, None], sides + 1, 1))

    def ribbon(self, path, wide, across, c, w, patch, along=(0, 1), fold=0.0):
        """A flat blade along a path. across: which way its width goes, for each point or for all. fold: how much it cups."""
        path = np.asarray(path, float)
        k = len(path)
        across = np.broadcast_to(np.asarray(across, float), (k, 3))
        wide = np.broadcast_to(np.asarray(wide, float), (k,))
        d = np.gradient(path, axis=0)
        face = unit(np.cross(across, d))
        cols = [-1.0, 1.0] if fold == 0 else [-1.0, 0.0, 1.0]
        p = np.stack([path + across * wide[:, None] * x + face * wide[:, None] * fold * abs(x) for x in cols], 1)
        s = np.linspace(along[0], along[1], k)
        t = np.stack(np.broadcast_arrays(s[:, None], (np.array(cols)[None] * 0.5 + 0.5)), -1)
        c = np.broadcast_to(np.asarray(c, float), (k, 3)) if np.ndim(c) < 2 else np.asarray(c, float)
        w = np.broadcast_to(np.asarray(w, float), (k,))
        m = len(cols)
        return self.grid(p, t, np.repeat(c[:, None], m, 1), np.repeat(w[:, None], m, 1), patch, n=np.repeat(face[:, None], m, 1).reshape(-1, 3))

    def put(self, other, matrix=None, move=(0, 0, 0), tint=None, size=1.0):
        """Adds a copy of another piece, turned, moved and tinted."""
        v, n, c, t, w, o, f = other.whole() if isinstance(other, Piece) else other
        m = np.eye(3) if matrix is None else matrix
        self.v.append(v * size @ m.T + np.asarray(move, float)); self.n.append(n @ m.T)
        self.c.append(c if tint is None else c * np.asarray(tint)); self.t.append(t); self.w.append(w); self.o.append(o); self.f.append(f + self.count)
        self.count += len(v)
        return self

    def whole(self):
        return (np.concatenate(self.v), np.concatenate(self.n), np.concatenate(self.c), np.concatenate(self.t), np.concatenate(self.w), np.concatenate(self.o), np.concatenate(self.f))

    def triangles(self):
        return sum(len(f) for f in self.f)

    def save(self, path, sway=True):
        v, n, c, t, w, o, f = self.whole()
        c = np.clip(c, 0, 1)
        t = t.copy()
        if sway:
            t = np.clip(t, 0.001, 0.999) + np.stack([np.round(np.clip(w, 0, 1) * 15), np.round(np.clip(o, 0, 1) * 3)], 1)
        t[:, 1] = 1 - t[:, 1]
        used = np.unique(f)
        back = np.zeros(len(v), int); back[used] = np.arange(len(used))
        v, n, c, t, f = v[used], unit(n[used]), c[used], t[used], back[f] + 1
        with open(path, "w") as o:
            np.savetxt(o, np.hstack([v, c]), "v %.4f %.4f %.4f %.3f %.3f %.3f")
            np.savetxt(o, t, "vt %.5f %.5f")
            np.savetxt(o, n, "vn %.3f %.3f %.3f")
            o.write("s 1\n")
            np.savetxt(o, np.repeat(f, 3, 1), "f %d/%d/%d %d/%d/%d %d/%d/%d")
        return len(f)


def smooth(v, f):
    """Soft normals. Points in the same place share one, so seams don't show."""
    _, same = np.unique(np.round(v, 5), axis=0, return_inverse=True)
    same = same.ravel()
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    n = np.zeros((same.max() + 1, 3))
    for k in range(3):
        np.add.at(n, same[f[:, k]], fn)
    return unit(n[same])


def frames(path):
    """Two directions across a path at every point of it, without any twist."""
    d = np.gradient(path, axis=0) if len(path) > 2 else np.repeat(path[-1:] - path[:1], len(path), 0)
    d = unit(d)
    side = unit(np.cross([0.0, 1.0, 0.0] if abs(d[0][1]) < 0.9 else [1.0, 0.0, 0.0], d[0]))
    sides = []
    for t in d:
        side = unit(side - t * np.dot(side, t))
        sides.append(side)
    sides = np.array(sides)
    return sides, np.cross(d, sides)


def bend(a, b, sag, k=6):
    """A curve from a to b, pushed out in the middle by the vector sag."""
    t = np.linspace(0, 1, k)[:, None]
    return np.asarray(a) * (1 - t) + np.asarray(b) * t + np.asarray(sag) * 4 * t * (1 - t)


# ---------------------------------------------------------------- solid noise

def _hash(x, y, z, seed):
    n = (x * 374761393 + y * 668265263 + z * 2147483647 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    n = ((n ^ (n >> 16)) * 2246822519) & 0xFFFFFFFF
    return ((n ^ (n >> 15)) & 0xFFFF) / 65535.0


def noise(p, seed=0):
    """Smooth random lumps between 0 and 1, about one lump for each unit. p has three columns."""
    p = np.asarray(p, float)
    i = np.floor(p).astype(np.int64)
    f = p - i
    f = f * f * f * (f * (f * 6 - 15) + 10)
    x, y, z = i[..., 0], i[..., 1], i[..., 2]
    fx, fy, fz = f[..., 0], f[..., 1], f[..., 2]
    out = 0.0
    for dz, wz in ((0, 1 - fz), (1, fz)):
        for dy, wy in ((0, 1 - fy), (1, fy)):
            out = out + wz * wy * (_hash(x, y + dy, z + dz, seed) * (1 - fx) + _hash(x + 1, y + dy, z + dz, seed) * fx)
    return out


def lumps(p, octaves=3, seed=0):
    p = np.asarray(p, float)
    t, a, s = 0.0, 0.5, 0.0
    for i in range(octaves):
        t = t + a * noise(p * 2 ** i, seed + i * 7)
        s += a
        a *= 0.5
    return t / s


def flat3(x, z, y=0.5):
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float))
    return np.stack([x, np.full_like(x, y), z], -1)


# ---------------------------------------------------------------- solids to meshes

def skin(field, low, step):
    """Turns a block of numbers (below zero is inside) into a mesh: one point for each cell the surface passes through."""
    F = np.asarray(field)
    inside = F < 0
    nx, ny, nz = F.shape
    corners = np.stack([inside[a:nx - 1 + a, b:ny - 1 + b, c:nz - 1 + c] for a in (0, 1) for b in (0, 1) for c in (0, 1)])
    some = corners.any(0) & ~corners.all(0)
    total, count = np.zeros(some.shape + (3,)), np.zeros(some.shape)
    base = np.stack(np.meshgrid(np.arange(nx - 1), np.arange(ny - 1), np.arange(nz - 1), indexing="ij"), -1).astype(float)
    offs = [(a, b, c) for a in (0, 1) for b in (0, 1) for c in (0, 1)]
    at = lambda o: F[o[0]:nx - 1 + o[0], o[1]:ny - 1 + o[1], o[2]:nz - 1 + o[2]]
    for i, p in enumerate(offs):
        for j, q in enumerate(offs):
            if j <= i or sum(abs(a - b) for a, b in zip(p, q)) != 1:
                continue
            u, v = at(p), at(q)
            cut = (u < 0) != (v < 0)
            t = np.where(cut, u / np.where(cut, u - v, 1), 0)
            point = np.asarray(p, float) + (np.asarray(q, float) - np.asarray(p, float)) * t[..., None]
            total += point * cut[..., None]
            count += cut
    number = np.full(some.shape, -1)
    number[some] = np.arange(some.sum())
    verts = (base[some] + total[some] / count[some][:, None]) * step + np.asarray(low, float)
    faces = []
    for axis in range(3):
        a = np.moveaxis(inside, axis, 0)
        num = np.moveaxis(number, axis, 0)
        cross = a[:-1, 1:-1, 1:-1] != a[1:, 1:-1, 1:-1]
        going_in = a[:-1, 1:-1, 1:-1][cross]
        i, j, k = np.nonzero(cross)
        q = np.stack([num[i, j, k], num[i, j + 1, k], num[i, j + 1, k + 1], num[i, j, k + 1]], -1)
        flip = going_in if axis != 1 else ~going_in
        q[~flip] = q[~flip][:, ::-1]
        faces.append(q)
    q = np.concatenate(faces)
    q = q[(q >= 0).all(1)]
    # cut each square across its shorter side
    d1 = np.linalg.norm(verts[q[:, 0]] - verts[q[:, 2]], axis=1)
    d2 = np.linalg.norm(verts[q[:, 1]] - verts[q[:, 3]], axis=1)
    f = np.where((d1 <= d2)[:, None, None], q[:, [[0, 1, 2], [0, 2, 3]]], q[:, [[0, 1, 3], [1, 2, 3]]]).reshape(-1, 3)
    return verts, f


def blend(a, b, k):
    """Joins two solids with a soft fillet about k wide."""
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def carve(a, b, k):
    """Takes solid b out of solid a, with soft edges."""
    return -blend(-a, b, k)


def spread(points, gap, order=None):
    """Goes through points in order and keeps those at least "gap" (one for each point) from every one kept before. Returns which."""
    cell = max(float(np.max(gap)), 1e-6)
    home = {}
    keep = []
    for i in (order if order is not None else range(len(points))):
        p, g = points[i], gap[i]
        k = tuple(np.floor(p / cell).astype(int))
        ok = True
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    for j in home.get((k[0] + dx, k[1] + dy, k[2] + dz), ()):
                        if np.dot(points[j] - p, points[j] - p) < ((g + gap[j]) * 0.5) ** 2:
                            ok = False
                            break
                    if not ok: break
                if not ok: break
            if not ok: break
        if ok:
            keep.append(i)
            home.setdefault(k, []).append(i)
    return keep
