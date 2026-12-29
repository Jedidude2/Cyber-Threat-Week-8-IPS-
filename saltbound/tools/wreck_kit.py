"""Shapes for the shipwreck: sheets, walls with doors in them, pipes, ribs and boxes, each with its paint and its age.

Everything is in metres in the ship's own frame: x to starboard, y up from the keel, f forward from the stern.
Saved points use z = -f, so the bow points the way a Godot camera looks.
"""
import math
import numpy as np


def unit(v):
    v = np.asarray(v, float)
    n = np.linalg.norm(v)
    return v / n if n > 1e-12 else v


def turn(axis, deg):
    """A turn about one of the ship's axes: x (nose up is positive), y (to port is positive), z (starboard side up is positive)."""
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return {"x": np.array([[1, 0, 0], [0, c, -s], [0, s, c]]), "y": np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]),
            "z": np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])}[axis]


def at(x, y, f):
    return np.array([x, y, -f], float)


class Part:
    """One mesh: points, the way they face, where the picture goes, a paint colour and an age (0 new, 1 rusted through)."""

    def __init__(self):
        self.v, self.n, self.t, self.c, self.a, self.f = [], [], [], [], [], []
        self.count = 0

    def add(self, v, n, t, faces, color=(1, 1, 1), age=0.4):
        v = np.asarray(v, float).reshape(-1, 3)
        k = len(v)
        self.v.append(v)
        self.n.append(np.asarray(n, float).reshape(-1, 3))
        self.t.append(np.asarray(t, float).reshape(-1, 2))
        c = np.asarray(color, float)
        self.c.append(np.tile(c, (k, 1)) if c.ndim == 1 else c.reshape(-1, 3))
        a = np.asarray(age, float)
        self.a.append(np.full(k, float(a)) if a.ndim == 0 else a.reshape(-1))
        self.f.append(np.asarray(faces, int).reshape(-1, 3) + self.count)
        self.count += k

    def merge(self, other, m=None, move=(0, 0, 0), color=None):
        if other.count == 0:
            return self
        m = np.eye(3) if m is None else np.asarray(m, float)
        v, n, t, c, a, f = other.arrays()
        nn = n @ np.linalg.inv(m)   # copes with stretching
        nn /= np.linalg.norm(nn, axis=1, keepdims=True) + 1e-12
        if np.linalg.det(m) < 0:
            f = f[:, ::-1]
        self.add(v @ m.T + np.asarray(move, float), nn, t, f, c if color is None else color, a)
        return self

    def arrays(self):
        return (np.concatenate(self.v), np.concatenate(self.n), np.concatenate(self.t), np.concatenate(self.c), np.concatenate(self.a), np.concatenate(self.f))

    def triangles(self):
        return sum(len(f) for f in self.f)

    # ---------------------------------------------------------------- shapes

    def sheet(self, P, uv=None, color=(1, 1, 1), age=0.4, out=None, close=False, sharp=False, gone=None):
        """A curved sheet from a grid of points, P[i][j]. out: roughly which way it should face, a direction or a function of the points.
        gone: which squares to leave out."""
        P = np.asarray(P, float)
        nu, nv = P.shape[:2]
        du = np.empty_like(P); dv = np.empty_like(P)
        du[1:-1] = P[2:] - P[:-2]; du[0] = P[1] - P[0]; du[-1] = P[-1] - P[-2]
        if close:
            dv = np.roll(P, -1, 1) - np.roll(P, 1, 1)
            dv[:, 0] = P[:, 1] - P[:, -2]; dv[:, -1] = dv[:, 0]
        else:
            dv[:, 1:-1] = P[:, 2:] - P[:, :-2]; dv[:, 0] = P[:, 1] - P[:, 0]; dv[:, -1] = P[:, -1] - P[:, -2]
        n = np.cross(du, dv)
        ln = np.linalg.norm(n, axis=2, keepdims=True)
        n = n / np.maximum(ln, 1e-9)
        if uv is None:
            lu = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[:, nv // 2], axis=0), axis=1))])
            lv = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[nu // 2], axis=0), axis=1))])
            uv = np.stack(np.meshgrid(lu, lv, indexing="ij"), -1)
        i, j = np.meshgrid(np.arange(nu - 1), np.arange(nv - 1), indexing="ij")
        a = (i * nv + j).ravel()
        if gone is not None:
            a = a[~np.asarray(gone).ravel()]
        b = a + nv; c = b + 1; d = a + 1
        faces = np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])
        if out is not None:
            want = out(P) if callable(out) else np.broadcast_to(np.asarray(out, float), P.shape)
            if (n * want).sum() < 0:
                n, faces = -n, faces[:, ::-1]
        if np.ndim(color) == 3:
            color = np.asarray(color).reshape(-1, 3)
        if np.ndim(age) == 2:
            age = np.asarray(age).reshape(-1)
        if sharp:   # every square with its own corners, so it looks bent and not blown up
            v, t = P.reshape(-1, 3)[faces].reshape(-1, 3), np.asarray(uv, float).reshape(-1, 2)[faces].reshape(-1, 2)
            q = v.reshape(-1, 3, 3)
            fn = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); fn /= np.linalg.norm(fn, axis=1, keepdims=True) + 1e-12
            col = np.asarray(color)[faces].reshape(-1, 3) if np.ndim(color) == 2 else color
            ag = np.asarray(age)[faces].reshape(-1) if np.ndim(age) == 1 else age
            self.add(v, np.repeat(fn, 3, 0), t, np.arange(len(v)).reshape(-1, 3), col, ag)
        else:
            self.add(P, n, uv, faces, color, age)
        return self

    def flat(self, a, b, c, d, color=(1, 1, 1), age=0.4, cell=0.9, uv_at=None):
        """A flat four-sided plate, a to b to c to d the way a clock doesn't go, seen from its front. Cut into squares so light can change across it."""
        a, b, c, d = (np.asarray(p, float) for p in (a, b, c, d))
        nu = max(1, int(math.ceil(max(np.linalg.norm(b - a), np.linalg.norm(c - d)) / cell - 0.05)))
        nv = max(1, int(math.ceil(max(np.linalg.norm(d - a), np.linalg.norm(c - b)) / cell - 0.05)))
        u, w = np.meshgrid(np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1), indexing="ij")
        u, w = u[..., None], w[..., None]
        P = (1 - u) * (1 - w) * a + u * (1 - w) * b + u * w * c + (1 - u) * w * d
        n = unit(np.cross(b - a, d - a) + np.cross(c - b, d - c))
        x = unit(b - a); y = np.cross(n, x)
        o = a if uv_at is None else np.asarray(uv_at, float)
        uv = np.stack([(P - o) @ x, (P - o) @ y], -1)
        i, j = np.meshgrid(np.arange(nu), np.arange(nv), indexing="ij")
        k = (i * (nv + 1) + j).ravel(); l = k + nv + 1
        self.add(P, np.broadcast_to(n, P.shape), uv, np.concatenate([np.stack([k, l, l + 1], 1), np.stack([k, l + 1, k + 1], 1)]), color, age)
        return self

    def box(self, size, move=(0, 0, 0), m=None, color=(1, 1, 1), age=0.4, cell=1.0, skip="", uv_at=(0, 0)):
        """size is (x, y, z). skip: faces nobody sees, such as "-y" or "+x-x"."""
        h = np.asarray(size, float) / 2
        m = np.eye(3) if m is None else np.asarray(m, float)
        move = np.asarray(move, float)
        for ax in range(3):
            for s in (1, -1):
                if ("+" if s > 0 else "-") + "xyz"[ax] in skip:
                    continue
                n = np.zeros(3); n[ax] = s
                u = np.array([0, 0, 1.0]) if ax == 0 else np.array([1.0, 0, 0])
                w = np.array([0, 1.0, 0]) if ax != 1 else np.array([0, 0, 1.0])
                if np.dot(np.cross(u, w), n) < 0:
                    u = -u
                q = [m @ ((n + u * i + w * j) * h) + move for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
                mid = m @ (n * h) + move
                self.flat(*q, color=color, age=age, cell=cell, uv_at=mid - (m @ u) * uv_at[0] - (m @ w) * uv_at[1])
        return self

    def tube(self, path, r, sides=6, color=(1, 1, 1), age=0.4, loop=False, caps=True, squash=1.0):
        """A round pipe, rod or rope along a path. r can change from point to point."""
        path = [np.asarray(p, float) for p in path]
        if loop:
            path = path + [path[0]]
        rad = [r] * len(path) if np.ndim(r) == 0 else list(r) + ([r[0]] if loop else [])
        T = []
        for i in range(len(path)):
            if loop and i in (0, len(path) - 1):
                T.append(unit(path[1] - path[-2]))
            else:
                T.append(unit(path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]))
        ref = np.array([0, 1.0, 0]) if abs(T[0][1]) < 0.9 else np.array([1.0, 0, 0])
        side = unit(np.cross(ref, T[0]))
        P, d, L = [], 0.0, []
        for i, (p, t, q) in enumerate(zip(path, T, rad)):
            side = unit(side - t * np.dot(side, t))
            up = np.cross(t, side)
            ang = np.linspace(0, 2 * math.pi, sides + 1)
            P.append(p + q * (np.cos(ang)[:, None] * side + squash * np.sin(ang)[:, None] * up))
            if i:
                d += np.linalg.norm(p - path[i - 1])
            L.append(d)
        P = np.array(P)
        uv = np.stack(np.meshgrid(L, np.linspace(0, 2 * math.pi * max(rad), sides + 1), indexing="ij"), -1)
        mids = np.array(path)[:, None, :]
        self.sheet(P, uv, color, age, out=P - mids, close=True)
        if caps and not loop:
            for i, s in ((0, -1), (len(path) - 1, 1)):
                if rad[i] > 0.012:
                    ring = P[i][:-1]
                    k = len(ring)
                    o = np.arange(k)
                    f = np.stack([np.full(k, k), o, (o + 1) % k], 1)
                    fn = np.cross(ring[1] - ring[0], ring[2] - ring[1])
                    if np.dot(fn, T[i] * s) < 0:
                        f = f[:, ::-1]
                    self.add(np.vstack([ring, path[i]]), np.tile(T[i] * s, (k + 1, 1)), np.vstack([(ring - path[i])[:, :2], [[0, 0]]]), f, color, age)
        return self

    def lathe(self, profile, sides=12, m=None, move=(0, 0, 0), color=(1, 1, 1), age=0.4, sharp=30.0):
        """Spins a list of (radius, height) round the upright axis. Corners sharper than "sharp" degrees stay crisp."""
        m = np.eye(3) if m is None else np.asarray(m, float)
        prof = [np.asarray(p, float) for p in profile]
        runs, now = [], [prof[0]]
        for i in range(1, len(prof)):
            now.append(prof[i])
            if i < len(prof) - 1:
                a, b = unit(prof[i] - prof[i - 1]), unit(prof[i + 1] - prof[i])
                if np.dot(a, b) < math.cos(math.radians(sharp)):
                    runs.append(now); now = [prof[i]]
        runs.append(now)
        ang = np.linspace(0, 2 * math.pi, sides + 1)
        d = 0.0
        for run in runs:
            L = [d]
            for a, b in zip(run[:-1], run[1:]):
                d += np.linalg.norm(b - a); L.append(d)
            P = np.array([[[r * math.cos(q), y, r * math.sin(q)] for q in ang] for r, y in run])
            uv = np.stack(np.meshgrid(L, ang * max(max(p[0] for p in run), 0.01), indexing="ij"), -1)
            along = run[-1] - run[0]
            way = np.array([along[1], -along[0]])   # out of the side that has the metal behind it, going up the outside
            out = np.array([[[way[0] * math.cos(q), way[1], way[0] * math.sin(q)] for q in ang] for _ in run])
            part = Part()
            part.sheet(P, uv, color, age, out=out, close=True)
            self.merge(part, m, move)
        return self


class Solids:
    """What you bump into: boxes, and sheets of triangles for anything curved."""

    def __init__(self):
        self.boxes, self.tris = [], []

    def box(self, size, move, m=None):
        self.boxes.append((np.asarray(size, float), np.asarray(move, float), np.eye(3) if m is None else np.asarray(m, float)))

    def sheet(self, P, gone=None):
        P = np.asarray(P, float)
        a, b, c, d = P[:-1, :-1], P[1:, :-1], P[1:, 1:], P[:-1, 1:]
        for q in ([a, b, c], [a, c, d]):
            q = np.stack(q, 2)
            self.tris.append((q if gone is None else q[~np.asarray(gone)]).reshape(-1, 3, 3))


def wall(part, solid, o, u, w, wide, high, thick, holes=(), color=(1, 1, 1), back=None, age=0.4, cell=0.9, paint=None, sides=True):
    """A flat wall or deck with openings. o is one corner, u and w the way its width and height run, and u x w the way its front faces.
    holes: (from, bottom, to, top) in metres from that corner. back: a colour of its own for the other side.
    paint: function(points, front) -> colours, for walls with a coloured lower half."""
    o, u, w = np.asarray(o, float), unit(u), unit(w)
    n = np.cross(u, w)

    def cuts(size, k0, k1):
        c = {0.0, float(size)}
        for h in holes:
            c.update((max(0.0, min(size, h[k0])), max(0.0, min(size, h[k1]))))
        c = sorted(c)
        out = [c[0]]
        for a, b in zip(c[:-1], c[1:]):
            if b - a < 1e-6:
                continue
            k = max(1, int(math.ceil((b - a) / cell - 0.05)))
            out += [a + (b - a) * i / k for i in range(1, k + 1)]
        return np.array(out)

    U, W = cuts(wide, 0, 2), cuts(high, 1, 3)
    mu, mw = (U[:-1] + U[1:]) / 2, (W[:-1] + W[1:]) / 2
    full = np.ones((len(mu), len(mw)), bool)
    for h in holes:
        full &= ~((mu[:, None] > h[0]) & (mu[:, None] < h[2]) & (mw[None] > h[1]) & (mw[None] < h[3]))
    G = o + U[:, None, None] * u + W[None, :, None] * w
    uv = np.stack(np.meshgrid(U, W, indexing="ij"), -1)
    nv = len(W)
    i, j = np.nonzero(full)
    a = i * nv + j; b = a + nv
    f = np.concatenate([np.stack([a, b, b + 1], 1), np.stack([a, b + 1, a + 1], 1)])
    for s, col in ((1, color), (-1, back if back is not None else color)):
        P = G + n * thick / 2 * s
        c = paint(P, s > 0) if paint else col
        used = np.unique(f)
        new = np.full(len(U) * nv, -1); new[used] = np.arange(len(used))
        c2 = np.asarray(c, float)
        part.add(P.reshape(-1, 3)[used], np.tile(n * s, (len(used), 1)), uv.reshape(-1, 2)[used], new[f] if s > 0 else new[f][:, ::-1],
                 c2.reshape(-1, 3)[used] if c2.ndim > 1 else c2, age)
    if sides:
        pad = np.pad(full, 1)
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ii, jj = np.nonzero(full & ~pad[1 + di:pad.shape[0] - 1 + di, 1 + dj:pad.shape[1] - 1 + dj])
            for x, y in zip(ii, jj):
                if di:
                    p, q = G[x + (di > 0), y], G[x + (di > 0), y + 1]
                    m = u * di
                else:
                    p, q = G[x, y + (dj > 0)], G[x + 1, y + (dj > 0)]
                    m = w * dj
                t = n * thick / 2
                quad = [p - t, q - t, q + t, p + t]
                if np.dot(np.cross(quad[1] - quad[0], quad[2] - quad[0]), m) < 0:
                    quad.reverse()
                part.flat(*quad, color=color, age=min(1.0, float(np.mean(age)) + 0.15), cell=9.0)
    if solid is not None:   # join neighbouring squares into as few boxes as will do
        left = full.copy()
        for x in range(len(mu)):
            for y in range(len(mw)):
                if not left[x, y]:
                    continue
                y2 = y
                while y2 + 1 < len(mw) and left[x, y2 + 1]:
                    y2 += 1
                x2 = x
                while x2 + 1 < len(mu) and left[x2 + 1, y:y2 + 1].all():
                    x2 += 1
                left[x:x2 + 1, y:y2 + 1] = False
                size = (U[x2 + 1] - U[x], W[y2 + 1] - W[y], thick)
                mid = o + u * (U[x2 + 1] + U[x]) / 2 + w * (W[y2 + 1] + W[y]) / 2
                solid.box(size, mid, np.stack([u, w, n], 1))


def ring(mid, normal, r, steps=14, squash=1.0, start=0.0):
    n = unit(normal)
    a = unit(np.cross(n, [0, 1, 0] if abs(n[1]) < 0.9 else [1, 0, 0]))
    b = np.cross(n, a)
    return [np.asarray(mid, float) + r * (math.cos(t) * a + squash * math.sin(t) * b) for t in np.linspace(start, start + 2 * math.pi, steps, endpoint=False)]


def bend(points, r, steps=4):
    """Rounds the corners of a path, the way a pipe is bent."""
    pts = [np.asarray(p, float) for p in points]
    out = [pts[0]]
    for a, b, c in zip(pts[:-2], pts[1:-1], pts[2:]):
        la, lc = np.linalg.norm(a - b), np.linalg.norm(c - b)
        q = min(r, la * 0.48, lc * 0.48)
        p0, p1 = b + (a - b) / max(la, 1e-9) * q, b + (c - b) / max(lc, 1e-9) * q
        for t in np.linspace(0, 1, steps + 1):
            out.append((1 - t) ** 2 * p0 + 2 * t * (1 - t) * b + t * t * p1)
    out.append(pts[-1])
    return out
