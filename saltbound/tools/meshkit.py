"""A tiny mesh builder: boxes, lofts and tubes, saved as OBJ with vertex colour.

Axes match Godot: x right, y up, -z forward. Units are metres.
"""
import math
import numpy as np


def rot(axis, deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return {
        "x": np.array([[1, 0, 0], [0, c, -s], [0, s, c]]),
        "y": np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]),
        "z": np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]]),
    }[axis]


def unit(v):
    v = np.asarray(v, float)
    n = np.linalg.norm(v)
    return v / n if n > 1e-12 else v


class Mesh:
    def __init__(self):
        self.v, self.c, self.f, self.t, self.n = [], [], [], [], {}

    def add(self, verts, faces, uvs, color=(1, 1, 1)):
        """faces: vertex index tuples. uvs: one (u, v) per corner, same shape as faces."""
        base = len(self.v)
        self.v.extend(np.asarray(p, float) for p in verts)
        col = [color] * len(verts) if np.ndim(color) == 1 else color
        self.c.extend(tuple(float(x) for x in c) for c in col)
        self.f.extend(tuple(i + base for i in f) for f in faces)
        self.t.extend(tuple(tuple(map(float, uv)) for uv in f) for f in uvs)
        return base

    def merge(self, other, matrix=None, move=(0, 0, 0), color=None):
        m = np.eye(3) if matrix is None else matrix
        vs = [m @ p + np.asarray(move, float) for p in other.v]
        self.add(vs, other.f, other.t, [color] * len(vs) if color is not None else other.c)
        return self

    def loft(self, rings, us, vs, color=(1, 1, 1), caps=True, closed=True):
        """Skin a stack of rings. us: one u per ring. vs: one v per ring point (plus one when closed)."""
        n = len(rings[0])
        verts = [p for r in rings for p in r]
        faces, uvs = [], []
        for i in range(len(rings) - 1):
            for j in range(n if closed else n - 1):
                k = (j + 1) % n
                faces.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j))
                uvs.append(((us[i], vs[j]), (us[i], vs[j + 1]), (us[i + 1], vs[j + 1]), (us[i + 1], vs[j])))
        cols = color if np.ndim(color) == 2 else [color] * len(verts)
        cols = [c for c in cols]
        if caps and closed:
            for i, flip in ((0, True), (len(rings) - 1, False)):
                mid = np.mean(rings[i], axis=0)
                verts.append(mid)
                cols.append(cols[i * n])
                c = len(verts) - 1
                vm = 0.5 * (min(vs) + max(vs))
                for j in range(n):
                    k = (j + 1) % n
                    a, b = i * n + j, i * n + k
                    tri = (b, a, c) if flip else (a, b, c)
                    faces.append(tri)
                    uvs.append(((us[i], vm + 0.01), (us[i], vm - 0.01), (us[i] + 0.01, vm)))
        # make sure it faces outwards
        if closed:
            vol = 0.0
            for f in faces:
                p0 = np.asarray(verts[f[0]])
                for a, b in zip(f[1:-1], f[2:]):
                    vol += np.dot(p0, np.cross(verts[a], verts[b]))
            if vol < 0:
                faces = [tuple(reversed(f)) for f in faces]
                uvs = [tuple(reversed(u)) for u in uvs]
        return self.add(verts, faces, uvs, cols)

    def tube(self, path, radius, sides=8, u_scale=1.0, v_span=(0, 1), color=(1, 1, 1), caps=True, loop=False):
        """A round rod or rope along a path. radius can change per point."""
        path = [np.asarray(p, float) for p in path]
        rad = [radius] * len(path) if np.ndim(radius) == 0 else radius
        if loop:
            path, rad, caps = path + [path[0]], list(rad) + [rad[0]], False
        tang = []
        for i in range(len(path)):
            if loop and i in (0, len(path) - 1):
                tang.append(unit(path[1] - path[-2]))
            else:
                tang.append(unit(path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]))
        ref = np.array([0, 1, 0]) if abs(tang[0][1]) < 0.9 else np.array([1, 0, 0])
        side = unit(np.cross(ref, tang[0]))
        rings, us, d = [], [], 0.0
        for i, (p, t, r) in enumerate(zip(path, tang, rad)):
            side = unit(side - t * np.dot(side, t))
            up = np.cross(t, side)
            rings.append([p + r * (math.cos(a) * side + math.sin(a) * up)
                          for a in (2 * math.pi * k / sides for k in range(sides))])
            if i:
                d += np.linalg.norm(p - path[i - 1])
            us.append(d * u_scale)
        vs = [v_span[0] + (v_span[1] - v_span[0]) * k / sides for k in range(sides + 1)]
        return self.loft(rings, us, vs, color, caps)

    def box(self, size, at=(0, 0, 0), matrix=None, uv=1.0, color=(1, 1, 1), uv_at=(0, 0)):
        sx, sy, sz = (s / 2 for s in size)
        m = np.eye(3) if matrix is None else matrix
        verts, faces, uvs = [], [], []
        for ax, s in ((0, 1), (0, -1), (1, 1), (1, -1), (2, 1), (2, -1)):
            nrm = np.zeros(3); nrm[ax] = s
            a = np.array([0, 0, 1.0]) if ax == 0 else np.array([1.0, 0, 0])
            b = np.array([0, 1.0, 0]) if ax != 1 else np.array([0, 0, 1.0])
            quad = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
            half = np.array([sx, sy, sz])
            pts = [(nrm + a * i + b * j) * half for i, j in quad]
            st = [(float(np.dot(p, a)) * uv + uv_at[0], float(np.dot(p, b)) * uv + uv_at[1]) for p in pts]
            if np.dot(np.cross(pts[1] - pts[0], pts[2] - pts[0]), nrm) < 0:
                pts.reverse(); st.reverse()
            k = len(verts)
            verts += [m @ p + np.asarray(at, float) for p in pts]
            faces.append((k, k + 1, k + 2, k + 3)); uvs.append(tuple(st))
        return self.add(verts, faces, uvs, color)

    def triangles(self):
        return sum(len(f) - 2 for f in self.f)

    def save(self, path, smooth=35.0, soften=None, weld=True):
        """smooth: edges sharper than this many degrees stay hard. soften: function(point, normal) -> normal."""
        V = np.array(self.v)
        key = np.round(V, 5) if weld else np.arange(len(V))[:, None]
        _, group = np.unique(key, axis=0, return_inverse=True)
        group = group.ravel()
        fn = []
        for f in self.f:
            p = V[list(f)]
            nrm = np.zeros(3)
            for i in range(len(f)):  # Newell's method copes with bent quads
                a, b = p[i], p[(i + 1) % len(f)]
                nrm += np.array([(a[1] - b[1]) * (a[2] + b[2]), (a[2] - b[2]) * (a[0] + b[0]), (a[0] - b[0]) * (a[1] + b[1])])
            fn.append(nrm)
        fu = [unit(n) for n in fn]
        around = {}
        for i, f in enumerate(self.f):
            for idx in f:
                around.setdefault(group[idx], []).append(i)
        lim = math.cos(math.radians(smooth))
        vn, vn_id, vt, vt_id, lines = [], {}, [], {}, []
        for i, (f, uv) in enumerate(zip(self.f, self.t)):
            out = []
            for idx, st in zip(f, uv):
                n = np.zeros(3)
                for k in around[group[idx]]:
                    if np.dot(fu[i], fu[k]) >= lim:
                        n += fn[k]
                n = unit(n) if np.linalg.norm(n) > 1e-12 else fu[i]
                if soften:
                    n = unit(soften(V[idx], n))
                nk = tuple(np.round(n, 3)); tk = (round(st[0], 5), round(st[1], 5))
                if nk not in vn_id: vn_id[nk] = len(vn) + 1; vn.append(nk)
                if tk not in vt_id: vt_id[tk] = len(vt) + 1; vt.append(tk)
                out.append(f"{idx + 1}/{vt_id[tk]}/{vn_id[nk]}")
            for a, b in zip(out[1:-1], out[2:]):
                lines.append(f"f {out[0]} {a} {b}")
        with open(path, "w") as o:
            for p, c in zip(V, self.c):
                o.write("v %.4f %.4f %.4f %.3f %.3f %.3f\n" % (*p, *c))
            for t in vt: o.write("vt %.5f %.5f\n" % t)
            for n in vn: o.write("vn %.3f %.3f %.3f\n" % n)
            o.write("s 1\n" + "\n".join(lines) + "\n")
        return self.triangles()
