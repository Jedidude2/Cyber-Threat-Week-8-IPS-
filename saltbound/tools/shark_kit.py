"""The workshop for sharks. It adds to fish_kit.py what a shark has and other fish don't: a mouth under the head that opens
into a real throat with rows of teeth, gills that stand open, stiff fins with some thickness, and a lid that closes over the eye.

Everything is in lengths of the shark, the same as in fish_kit.py. x is 0 at the nose and 1 at the tip of the tail.
A place on the skin is x and a turn round the body: 0 is the middle of the belly and 180 the top of the back.

Vertex colours, for shaders/shark.gdshader: green says what a bit is (see fish_kit.py), red how much the jaw carries it along,
or in a fin how far it is from the root. Blue is 1 on the free edge of a gill, on the gums, at the point of a tooth, and at the
top of an eye, and in a fin it runs from the front to the back.
"""
import copy
import json
import math
import os
import numpy as np
from PIL import Image
import fish_kit
if os.environ.get("DRAFT"):                                        # a rough picture in a quarter of the time
    fish_kit.SS = 1
from fish_kit import (EYE, FAR, FIN, INK, IN_MOUTH, PECTORAL, PELVIC, SKIN, SS, TAIL, TOOTH, Fish, Spots, chance, curve, inside, loop,
                      near_line, noise, path, smooth, unit, view)


def on_skin(p, draw):
    """Lets draw(q) paint with places measured round the skin, so that shapes stay true on the back and the belly."""
    q = copy.copy(p)
    q.wy = p.round + (p.wy - p.y)
    q.y = p.round
    draw(q)
    p.rgb = q.rgb


def shade(p, amount, where=1.0):
    """Darker below 1 and lighter above it, by an amount that changes from dot to dot."""
    w = np.broadcast_to(np.asarray(where, float), p.x.shape)
    p.rgb = np.clip(p.rgb * (1 + (amount - 1) * w)[..., None], 0, 1)


class Shark(Fish):
    """snout: x of the middle of the mouth, in front. corner: (x, turn) where the jaws meet. arch: 2 is a round mouth, more is squarer.
    origin: which x sits at z = 0 in the game. dense: how much of the picture the head gets."""

    def __init__(self, name, long, top, low, wide, end, snout, corner, arch=2.2, origin=0.5, dense=0.42, places=None, nl=7, nu=10, warp=None,
                 opens=42.0, lifts=14.0, gum=0.006, inside_colour=(0.50, 0.11, 0.12), size=(1024, 640), body_high=320, **more):
        super().__init__(name, long, top, low, wide, end, size=size, body_high=body_high, around=(nl, nu), **more)
        self.snout, self.arch, self.origin, self.dense, self.warp, self.gum = snout, arch, origin, dense, warp, gum
        self.xc, self.ac = corner[0], math.radians(corner[1])
        self.xs = np.array(places)
        y, _ = self.section(np.array(self.xc), np.array(self.ac))
        self.jaw = dict(corner=(self.xc, float(y)), opens=opens, lifts=lifts, lips=0.0, inside=inside_colour, lip_colour=None)
        self.gill_lines, self.bites = [], []

    # ---- where things are

    def squeeze(self, e):
        e = np.asarray(e, float)
        return (1 - self.dense) * e + self.dense * (1 - np.exp(-e / 0.16)) / (1 - math.exp(-1 / 0.16))

    def at_skin(self, x, turn, out=0.0):
        """A place on the skin as (x, y, out), pushed outwards a little if you like."""
        a = math.radians(turn)
        q = lambda xx, aa: np.array([xx, *(float(k) for k in self.section(np.array(xx), np.array(aa)))])
        p = q(x, a)
        if out:
            d = 1e-3
            n = unit(np.cross(q(x, min(a + d, math.pi)) - q(x, max(a - d, 0)), q(x + d, a) - q(max(x - d, 0), a)))
            p = p + n * out * (1 if n[2] >= 0 else -1)
        return p

    def round_at(self, x, turn):
        """How far round the skin that is from the middle of the side, for painting with on_skin."""
        a = np.linspace(0, math.pi, 121)
        y, o = self.section(np.full(121, float(x)), a)
        run = np.concatenate([[0], np.cumsum(np.hypot(np.diff(y), np.diff(o)))])
        return float(np.interp(math.radians(turn), a, run) - np.interp(math.pi / 2, a, run))

    def lip_x(self, a):
        """x of the line of the mouth at a turn round the body."""
        return self.snout + (self.xc - self.snout) * (np.clip(np.abs(a) / self.ac, 0, 1)) ** self.arch

    def lip_line(self, n=24):
        """The line of the mouth, for painting with on_skin."""
        return [(float(self.lip_x(a)), self.round_at(self.lip_x(a), math.degrees(a))) for a in np.linspace(0, self.ac, n)]

    def gill(self, x, high, low, lean=0.0, lift=0.0042):
        """A slit from one turn round the body up to another."""
        self.gill_lines.append((x, high, low, lean, lift))
        return self

    def foil(self, name, root, tip, thick, kind=FIN, cols=8, rows=5, **more):
        """A stiff fin that is thickest near its front edge and at its root."""
        self.fin(name, root, tip, kind=kind, cols=cols, rows=rows, **more)
        self.fins[-1].thick = thick
        return self

    def bite(self, count, size, shape, upper=True, rows=2, lean=0.0, sizes=None, reach=0.94):
        """Teeth all along a jaw. shape: points of the outline of one, from its near side to its far side, 1 wide and 1 tall."""
        self.bites.append((count, size, shape, upper, rows, lean, curve(sizes if sizes else 1.0), reach))
        return self

    # ---- putting it together

    def add(self, pts, uv, colour, faces, facing=None, normals=None, group=None):
        pts = np.array(pts, float)
        if self.warp:
            pts = self.warp(pts)
        pts[:, 0] += 0.5 - self.origin
        super().add(pts, uv, colour, faces, facing, normals, group)

    def build(self):
        self.pack()
        nl, nu = self.around
        xs = self.xs
        ic = int(np.argmin(np.abs(xs - self.xc)))
        xs[ic] = self.xc
        low_a = self.ac * np.linspace(0, 1, nl + 1)
        high_a = self.ac + (math.pi - self.ac) * np.linspace(0, 1, nu + 1)
        lip = self.lip_x(low_a)

        def skin(xx, aa, red, blue=None):
            """xx and aa are tables of the same shape."""
            y, o = self.section(xx, aa)
            pts, uv = [], []
            for i in range(xx.shape[0]):
                for j in range(xx.shape[1]):
                    f = self.skin_place(xx[i, j], np.array([aa[i, j]]))[0]
                    pts.append((xx[i, j], y[i, j], o[i, j]))
                    uv.append(self.on("body", self.squeeze(xx[i, j] / self.end), 1 - f))
            col = [(r, SKIN, 0.0) for r in np.broadcast_to(red, xx.shape).ravel()]
            faces = self.grid(*xx.shape)
            self.add(pts, uv, col, faces, (1, 0, 0), group="skin")
            self.add([(x, yy, -oo) for x, yy, oo in pts], uv, col, faces, (-1, 0, 0), group="skin")
            return np.array(pts).reshape(*xx.shape, 3)

        # the back and the sides, all the way along
        side = skin(np.repeat(xs[:, None], nu + 1, 1), np.repeat(high_a[None], len(xs), 0), 0.0)
        # under the snout, back to the line of the mouth
        fore = xs[:ic + 1]
        under = skin(fore[:, None] * (lip / self.xc)[None], np.repeat(low_a[None], ic + 1, 0), 0.0)
        # the jaw and the belly
        aft = xs[ic:]
        fade = 1 - smooth(self.xc, self.xc + 0.11, aft)
        s = low_a / self.ac
        drop = np.where(aft[:, None] <= self.xc + 1e-6, 1.0, (1 - smooth(self.xc, self.xc + 0.085, aft))[:, None] * (1 - s[None] ** 2) ** 0.6)
        belly = skin(aft[:, None] - (self.xc - lip)[None] * fade[:, None], np.repeat(low_a[None], len(aft), 0), drop)
        # the tip of the nose
        ring = np.concatenate([under[0, :-1], side[0]])
        shape = list(ring) + [q * [1, 1, -1] for q in ring[::-1][1:-1]]
        mid = np.mean(shape, 0) - [0.0008, 0, 0]
        uv = [self.on("body", 0.0, 1 - self.skin_place(xs[0], np.array([a]))[0]) for a in np.concatenate([low_a[:-1], high_a])]
        uv = uv + uv[::-1][1:-1]
        n = len(shape)
        self.add(shape + [mid], uv + [self.on("body", 0, 0.5)], [(0, SKIN, 0)] * (n + 1), [(i, (i + 1) % n, n) for i in range(n)], (0, 0, -1), group="skin")

        self.build_throat(under[-1], belly[0], low_a)
        for g in self.gill_lines:
            self.build_gill(*g)
        for e in self.eyes:
            self.build_eye(*e)
        for fin in self.fins:
            self.build_fin(fin)
        for extra in self.extras:
            extra(self)
        self.finish()

    extras = ()

    def build_throat(self, upper, lower, turns):
        """The gums, the roof and the floor of the mouth, and the teeth."""
        L = self.jaw
        xc, yc = L["corner"]
        far = np.array([xc + 0.050, yc + 0.004, 0.0])
        rows = (0.0, 0.10, 0.26, 0.60, 1.0)
        for up, line in ((True, upper), (False, lower)):
            full = np.concatenate([line[::-1] * [1, 1, -1], line[1:]])
            m = len(full)
            pts, uv, col = [], [], []
            for t in rows:
                for k, q in enumerate(full):
                    c = abs(2 * k / (m - 1) - 1)                   # 0 in the middle, 1 at the corners
                    end = far + [0, 0, q[2] * 0.42]
                    p = q + (end - q) * t
                    arch = math.sin(math.pi * min(t * 1.15, 1.0)) * (1 - c ** 2.5)
                    p[1] += (0.020 if up else -0.004) * arch
                    if 0 < t < 0.2:                                # a fat rim for the teeth to stand on
                        p[1] += (-self.gum if up else self.gum) * 0.7 * (1 - c ** 4)
                    pts.append(p)
                    uv.append(self.on("mouth", 0.03 + 0.94 * t, (0.52 + 0.45 * k / (m - 1)) if up else (0.03 + 0.45 * k / (m - 1))))
                    col.append((0.0 if up else 1.0 - t ** 2, IN_MOUTH, (1 - smooth(0.12, 0.5, t)) * (1 - c ** 6)))
            self.add(pts, uv, col, self.grid(len(rows), m), (0, -1 if up else 1, 0), group="roof" if up else "floor")
        for count, size, shape, up, many, lean, sizes, reach in self.bites:
            line = upper if up else lower
            full = path(np.concatenate([line[::-1] * [1, 1, -1], line[1:]]))
            for row in range(many):
                for i in range(count):
                    q = 0.5 + (i + 0.5 * (row % 2) - (count - 1) / 2) / count * reach
                    if not 0.02 < q < 0.98:
                        continue
                    h = size * float(sizes(1 - abs(2 * q - 1))) * (1 - 0.18 * row)
                    here, ahead = full(q), unit(full(min(q + 0.01, 1)) - full(max(q - 0.01, 0)))
                    far_way = unit(np.array([far[0] - here[0], 0, -here[2] * 0.6]))
                    here = here + far_way * (0.0022 + row * size * 0.62) + [0, (-self.gum if up else self.gum) * 0.5, 0]
                    way = unit(np.array([0.10 + 0.30 * row, -1.0 if up else 1.0, -here[2] * (1.5 + 3 * row)]))
                    out = unit(np.cross(ahead, way))
                    if np.dot(out, far_way) > 0:
                        out = -out
                    turn = 1.0 if q > 0.5 else -1.0                # every tooth leans to the corner on its own side
                    pts, uv, col = [], [], []
                    for a, b in shape:
                        a = (a - 0.5) * turn
                        pts.append(here + ahead * (a + lean * b * turn) * h * 0.92 + way * b * h)
                        uv.append(self.on("tooth", 0.5 + a * 0.9, 0.06 + 0.88 * b))
                        col.append((0.0 if up else 1.0, TOOTH, b))
                    mid = np.mean(pts, 0) + out * h * 0.17
                    k = len(pts)
                    pts.append(mid)
                    uv.append(self.on("tooth", 0.5, 0.40))
                    col.append((0.0 if up else 1.0, TOOTH, 0.40))
                    self.add(pts, uv, col, [(j, (j + 1) % k, k) for j in range(k)], normals=np.array([unit((p - mid) * 0.8 + out * h * 0.6)[[2, 1, 0]] for p in pts]))

    def build_gill(self, x, high, low, lean, lift):
        """A flap whose back edge stands off the skin, with the dark of the slit behind it."""
        turns = np.linspace(high, low, 9)
        s = np.linspace(-1, 1, 9)
        bow = 0.0035 * (1 - s ** 2)
        pts, uv, col = [], [], []
        for t, k, b in zip(turns, s, bow):
            at = x + b + lean * k
            e = lift * (1 - abs(k) ** 3)
            for dx, out, blue in ((-0.0150, 0.0002, 0.0), (-0.0055, e * 0.62, 0.35), (0.0, e, 1.0), (0.0004, -0.0012, 0.0)):
                pts.append(self.at_skin(at + dx, t, out))
                f = self.skin_place(at + dx, np.array([math.radians(t)]))[0]
                uv.append(self.on("body", self.squeeze((at + dx) / self.end), 1 - f) if out >= 0 else self.on("mouth", 0.97, 0.5))
                col.append((0.0, SKIN, blue))
        faces = self.grid(9, 4)
        self.add(pts, uv, col, faces, (1, 0, 0), group="gill%.3f" % x)
        self.add([(a, b, -c) for a, b, c in pts], uv, col, faces, (-1, 0, 0), group="gill-%.3f" % x)

    def build_eye(self, x, y, r, bulge, sides, forward, up):
        at = len(self.v)
        super().build_eye(x, y, r, bulge, sides, forward, up)
        for i in (at, at + 1):                                     # blue runs up the eye, for the lid
            y0 = self.v[i][:, 1]
            self.c[i][:, 2] = (y0 - y0.min()) / max(np.ptp(y0), 1e-9)

    def build_fin(self, fin):
        thick = getattr(fin, "thick", 0.0)
        if thick <= 0:
            return super().build_fin(fin)
        k = np.linspace(0, 1, fin.rows + 1) ** 0.9
        u = np.repeat(fin.cu[None], len(k), 0)
        v = k[:, None] * fin.cv[None]
        P = np.stack(fin.at(self, u, v), -1)
        R = np.stack(fin.at(self, u, 0 * v), -1)
        far = np.linalg.norm(P - R, axis=-1) / FAR
        n = unit(np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0)))
        foil = np.sqrt(np.clip(u, 0, 1)) * (1 - u) * 2.6 * (u > 0) * (u < 1)
        t = thick * np.minimum(foil, 1.0) * (1 - 0.86 * v ** 1.1)
        uv = [self.on(fin.like or fin.name, a, b) for a, b in zip(u.ravel(), v.ravel())]
        col = [(min(d, 1.0), fin.kind, a) for d, a in zip(far.ravel(), u.ravel())]
        faces = self.grid(*u.shape)
        for s in (1, -1):
            q = (P + n * (t * s)[..., None]).reshape(-1, 3)
            way = n.mean((0, 1))[[2, 1, 0]] * s
            self.add(q, uv, col, faces, way, group="%s%d" % (fin.name, s))
            if fin.both:
                self.add(q * [1, 1, -1], uv, col, faces, way * [-1, 1, 1], group="%s%d other" % (fin.name, s))

    # ---- the picture

    def pack(self):
        """Gives every part its own patch of the picture. The body goes across the top, and the rest in rows below it."""
        w, h = self.size
        self.spots_for = {"body": (0, 0, w, self.body_high)}
        want = [(f.name, *(f.size or (120, 90))) for f in self.fins if not f.like] + [("eye", 92, 92), ("mouth", 132, 76), ("tooth", 32, 32)] + list(self.more)
        rows, y = [], self.body_high                               # [top, height, how much of it is used]
        for title, pw, ph in sorted(want, key=lambda r: -r[2]):
            row = next((r for r in rows if r[1] >= ph and r[2] + pw <= w), None)
            if row is None:
                row = [y, ph, 0]
                rows.append(row)
                y += ph
            if y > h:
                raise SystemExit(f"{self.name}: no room in the picture for {title} ({y} of {h})")
            self.spots_for[title] = (row[2], row[0], pw, ph)
            row[2] += pw

    def body_spots(self):
        """The same as for any fish, but the head gets more of the picture than the tail."""
        u, v = self.table("body")
        e = np.linspace(0, 1, 600)
        xs = np.interp(u[0], self.squeeze(e), e) * self.end
        f = 1 - v[:, 0]
        a = np.linspace(0, math.pi, 121)
        yy, oo, rr = np.zeros(u.shape), np.zeros(u.shape), np.zeros(u.shape)
        tall = np.zeros(len(xs))
        last = None
        for i, x in enumerate(xs):
            if last is not None and x == last:
                yy[:, i], oo[:, i], rr[:, i], tall[i] = yy[:, i - 1], oo[:, i - 1], rr[:, i - 1], tall[i - 1]
                continue
            last = x
            y, o = self.section(np.full(121, x), a)
            run = np.concatenate([[0], np.cumsum(np.hypot(np.diff(y), np.diff(o)))])
            k = run / max(run[-1], 1e-9)
            yy[:, i], oo[:, i] = np.interp(f, k, y), np.interp(f, k, o)
            rr[:, i] = f * run[-1] - np.interp(math.pi / 2, a, run)
            tall[i] = run[-1]
        _, _, w, h = self.spots_for["body"]
        step = np.maximum(np.gradient(xs) * SS, tall / h)
        px = np.repeat(np.maximum(step, 0.00022)[None], u.shape[0], 0)
        s = Spots("body", np.repeat(xs[None], u.shape[0], 0), yy, oo, rr, 1 - v, None, px)
        s.turn = np.zeros(u.shape)
        return s

    def picture(self):
        art = super().picture()

        def put(patch, rgb):
            x, y, pw, ph = self.spots_for[patch]
            small = rgb.reshape(ph, SS, pw, SS, 3).mean((1, 3))
            art[y:y + ph, x:x + pw] = np.clip(small, 0, 1)
        # the mouth: pale gums, then flesh that gets darker down the throat. The lower half of it is the roof
        u, v = self.table("mouth")
        deep = np.asarray(self.jaw["inside"], float)
        gums = np.array([0.86, 0.62, 0.58])
        c = gums + (deep * 1.25 - gums) * smooth(0.10, 0.20, u + 0.02 * np.sin(v * 60))[..., None]
        c = c * (1 - 0.96 * smooth(0.30, 0.86, u))[..., None]
        ribs = (np.mod(u * 11, 1) < 0.20) & (u > 0.22) & (v > 0.5)
        c = np.where(ribs[..., None], c * 0.62, c)
        tongue = np.hypot((u - 0.42) / 0.24, (v - 0.27) / 0.13)
        c = np.where((tongue < 1)[..., None], c * 1.35 + 0.05, c)
        c = np.where((np.abs(u - 0.205) < 0.012)[..., None], c * 0.45, c)
        put("mouth", c)
        # one tooth: ivory, darker at the root, with a sawn edge
        u, v = self.table("tooth")
        c = np.where((v < 0.16 + 0.04 * np.sin(u * 20))[..., None], np.array([0.80, 0.62, 0.52]), np.array([0.985, 0.965, 0.90]))
        c = np.where(((np.abs(u - 0.5) < 0.05) & (v > 0.2) & (v < 0.62))[..., None], c * 0.87, c)
        put("tooth", c)
        return art

    def sockets(self, p):
        """Shade round the eyes, with a pale rim to the lid and an ink line."""
        for x, y, r, *_ in self.eyes:
            d = np.hypot(p.wx - x, p.wy - y) - r
            p.tone(0.70, smooth(r * 1.5, r * 0.4, d))
            p.tone(1.35, p.soft(np.abs(d - r * 0.30) - r * 0.10))
            p.fill(INK, p.soft(np.abs(d) - r * 0.16))
            if self.iris.get("brow"):
                b = self.iris["brow"]
                p.stroke([(x - r * 1.9, y + r * 0.25), (x - r * 0.5, y + r * 1.35), (x + r * 1.7, y + r * 0.95)], r * b, thin=(0.2, 1.0, 0.1))


class Dense(Fish):
    """A fish whose head gets more than its share of the picture, because that is the end you see from close by."""
    dense = 0.45
    squeeze = Shark.squeeze
    body_spots = Shark.body_spots

    def on(self, patch, u, v):
        return super().on(patch, float(self.squeeze(u)) if patch == "body" else u, v)


# ---------------------------------------------------------------- paint all sharks share

def countershade(f, p, back, side, belly, edge, wob=0.010, band=0.030):
    """Dark above and white below. edge: the height of the line between them along the body, as (x, y)."""
    line = curve(edge)(p.x)
    w = wob * noise(p.x, p.y, 0.060, 11) + wob * 0.45 * noise(p.x, p.y, 0.017, 12) + wob * 0.2 * noise(p.x, p.y, 0.007, 13)
    y = p.y + w
    p.fill(belly)
    p.fill(np.asarray(side) * 0.55 + np.asarray(belly) * 0.45, p.soft(line - band * 0.30 - y))
    p.fill(side, p.soft(line - y))
    p.fill(np.asarray(side) * 0.45 + np.asarray(back) * 0.55, p.soft(line + band - y - 0.3 * w))
    p.fill(back, p.soft(line + band * 2.1 - y - 0.6 * w))
    return line


def shagreen(p, where, strength=0.19, seed=21):
    """The nap of the skin: fine strokes that run from head to tail, and soft blotches."""
    shade(p, 1 + 0.07 * noise(p.x, p.round, 0.045, seed), where)
    shade(p, 1 + 0.05 * noise(p.x, p.round, 0.012, seed + 1), where)
    a, b = p.x / 0.011, p.round / 0.0034
    row = np.floor(b)
    a = a + chance(row, 0, seed) * 9
    cell = np.floor(a)
    some = chance(row, cell, seed + 1) < 0.34
    d = np.maximum(np.abs(b - row - 0.5) * 0.0034 - 0.00042, (np.abs(a - cell - 0.5) - 0.40) * 0.011)
    p.tone(1 - strength, p.soft(d) * some * where)
    some = chance(row, cell, seed + 2) < 0.16
    p.tone(1 + strength * 0.4, p.soft(d) * some * where)


def slits(f, p):
    """The dark behind each gill."""
    def draw(q):
        for x, high, low, lean, _ in f.gill_lines:
            t = np.linspace(high, low, 9)
            s = np.linspace(-1, 1, 9)
            pts = [(x + 0.0035 * (1 - k * k) + lean * k + 0.0016, f.round_at(x, a)) for k, a in zip(s, t)]
            d, _ = near_line(q.wx, q.wy, path(pts)(np.linspace(0, 1, 24)), 0.02)
            behind = q.x > np.interp(q.y, *np.array(sorted((b, a) for a, b in pts)).T)
            q.tone(0.62, (behind & (d < 0.0060)) * 1.0)
            q.tone(1.16, (~behind & (d < 0.0050)) * 1.0)
            q.stroke(pts, 0.0036, thin=(0.35, 1.0, 0.3), flat=True)
    on_skin(p, draw)


def mouth_line(f, p, furrow=0.0, wide=0.0038):
    """Ink along the lips, a fold at the corner and a shaded chin."""
    lips = f.lip_line()

    def draw(q):
        d, _ = near_line(q.wx, q.wy, lips, 0.05)
        q.tone(0.80, smooth(0.011, 0.002, d))
        q.stroke(lips, wide, thin=(1.0, 1.0, 0.7), flat=True)
        (x, y), (xb, yb) = lips[-1], lips[-4]
        if furrow > 0:                                             # the fold that runs forward from the corner
            q.stroke([(x, y), (x - furrow * 0.5, y + 0.006), (x - furrow, y + 0.0085)], wide * 0.8, thin=(1, 0.8, 0.1))
        q.stroke([(x, y), (x + 0.006, y - 0.003), (x + 0.010, y - 0.010)], wide * 0.8, thin=(1, 0.8, 0.1))
    on_skin(p, draw)


def pores(f, p, seed=3, count=90, reach=0.05, colour=None):
    """The little pits on a shark's snout that feel the electricity of a heartbeat."""
    dice = np.random.default_rng(seed)
    spots = []
    for _ in range(count):
        x = 0.006 + reach * dice.uniform(0, 1) ** 0.8
        t = dice.uniform(35, 160)
        spots.append((x, f.round_at(x, t), dice.uniform(0.0006, 0.0013)))
    p.dots(spots, 0.0015, INK if colour is None else colour)


def scar(p, pts, wide=0.0030, pale=(0.86, 0.80, 0.76)):
    """An old wound: a pale welt with a dark edge."""
    on_skin(p, lambda q: (q.stroke([(x + 0.0012, y - 0.0016) for x, y in pts], wide * 1.5, thin=(0.1, 1, 0.1), strength=0.55), q.stroke(pts, wide, pale, thin=(0.1, 1, 0.1), strength=0.85)))


def bite_scar(p, x, y, r=0.022, turn=0.0, teeth=9, pale=(0.86, 0.80, 0.76)):
    """The half moon another shark leaves."""
    def draw(q):
        for side in (0, 1):
            for i in range(teeth):
                a = turn + math.pi * (0.14 + 0.72 * i / (teeth - 1)) + side * math.pi
                c, s = math.cos(a), math.sin(a) * 0.72
                q.stroke([(x + r * c, y + r * s), (x + r * 0.76 * c, y + r * 0.76 * s)], 0.0036, pale, thin=(1, 0.2), strength=0.8)
    on_skin(p, draw)


def fin_paint(p, base, dark, rays=0.10, seed=31):
    """A shark's fin is skin all over: no bones to see, only a darker front edge and a thin, ragged back edge."""
    p.fill(base)
    shade(p, 1 + 0.08 * noise(p.x + p.out, p.y, 0.040, seed))
    p.fill(dark, smooth(0.16, 0.02, p.along) * 0.55)
    p.tone(1.10, smooth(0.10, 0.18, p.along) * smooth(0.42, 0.28, p.along))
    l = p.along * 34
    k = np.floor(l)
    d = (np.abs(l - k - 0.5) - 0.13) * p.spread / 34
    on = (chance(k, np.floor(p.up * 5 + chance(k, 1) * 5), seed) < 0.40)
    p.tone(1 - rays * 2.2, p.soft(d) * on * smooth(0.10, 0.30, p.along))
    p.tone(0.86, smooth(0.86, 0.99, p.along) * (0.6 + 0.4 * np.sin(p.up * 60)))
    p.root(wide=0.016, strength=0.40)


# ---------------------------------------------------------------- saving and looking

def posed(f, gape=0.0):
    """The shark as shaders/shark.gdshader opens its mouth, for looking at it here."""
    g = copy.copy(f)
    v, n, c = f.V.copy(), f.N.copy(), f.C
    L = f.long
    kind = c[:, 1]
    tooth = np.abs(kind - TOOTH) < 0.03
    gum = np.abs(kind - IN_MOUTH) < 0.03
    lower = c[:, 0] > 0.5
    size = max([b[1] for b in f.bites], default=0.0) * L
    shut = 1 - float(smooth(0.02, 0.32, gape))
    v[:, 1] += np.where(tooth, np.where(lower, -1, 1) * c[:, 2] * size * shut * 1.1, 0)
    jut = np.where(tooth & ~lower, 1.0, np.where(gum & ~lower, c[:, 2], 0.0)) * gape
    v[:, 1] -= jut * 0.0075 * L
    v[:, 2] -= jut * 0.0045 * L
    cx, cy = f.jaw["corner"]
    h = np.array([cy * L, (cx - f.origin) * L])
    fin = kind > 0.35
    a = np.where(~fin & (c[:, 0] > 0), -gape * math.radians(f.jaw["opens"]) * c[:, 0],
                 gape * math.radians(f.jaw["lifts"]) * (1 - smooth(h[1] - 0.06 * L, h[1] + 0.05 * L, v[:, 2])))
    ry, rz = v[:, 1] - h[0], v[:, 2] - h[1]
    v[:, 1], v[:, 2] = h[0] + ry * np.cos(a) - rz * np.sin(a), h[1] + ry * np.sin(a) + rz * np.cos(a)
    g.V, g.N, g.jaw = v, n, None
    return g


def save(f, folder, name=None):
    """Builds it and writes its model, its picture and its numbers. folder is the one with project.godot in it."""
    f.build()
    name = name or f.name
    with open(f"{folder}/assets/models/{name}.obj", "w") as o:
        for p, c in zip(f.V, f.C):
            o.write("v %.4f %.4f %.4f %.3f %.3f %.3f\n" % (*p, *c))
        for t in f.T:
            o.write("vt %.4f %.4f\n" % tuple(t))
        for n in f.N:
            o.write("vn %.2f %.2f %.2f\n" % tuple(n))
        o.write("s 1\n")
        for a, b, c in f.F + 1:
            o.write(f"f {a}/{a}/{a} {b}/{b}/{b} {c}/{c}/{c}\n")
    art = f.picture()
    Image.fromarray((art * 255 + 0.5).astype(np.uint8)).save(f"{folder}/assets/textures/{name}.webp", quality=86, method=6)
    os.makedirs(f"{folder}/workshop/danger", exist_ok=True)
    L = f.long
    origin = getattr(f, "origin", 0.5)
    m = dict(f.moves, long=L, nose=round(-origin * L, 4), shader=getattr(f, "shader", "shark"))
    if f.jaw:
        cx, cy = f.jaw["corner"]
        m["hinge"] = [0.0, round(cy * L, 5), round((cx - origin) * L, 5)]
        m["opens"], m["lifts"] = f.jaw["opens"], f.jaw["lifts"]
        if isinstance(f, Shark):
            m["tooth"] = round(max([b[1] for b in f.bites], default=0.0) * L, 5)
            mid = f.section(np.array(f.snout), np.array(0.0))
            m["mouth"] = [0.0, round((float(mid[0]) + cy) * 0.5 * L, 4), round(((f.snout + cx) * 0.5 - f.origin) * L, 4)]
    for fin in f.fins:
        if fin.kind == PECTORAL:
            x, y, o = fin.at(f, np.array([0.35]), np.array([0.0]))
            m["shoulder"] = [round(float(o[0]) * L, 5), round(float(y[0]) * L, 5), round((float(x[0]) - origin) * L, 5)]
    lo, hi = f.V.min(0), f.V.max(0)
    m["box"] = [round(float(q), 4) for q in (*lo, *(hi - lo))]
    json.dump(m, open(f"{folder}/workshop/danger/{name}.json", "w"), indent="\t")
    size = os.path.getsize(f"{folder}/assets/textures/{name}.webp") / 1024
    print(f"{name:14s} {len(f.F):5d} triangles   picture {f.size[0]} x {f.size[1]}, {size:.0f} KB   high {hi[1]:.3f} low {lo[1]:.3f} nose {lo[2]:.3f} tail {hi[2]:.3f}")
    return art


def look(f, art, file, wide=760, high=420, head=0.30):
    """One picture of one shark: its side, from in front with the mouth open, from below, and its head close up."""
    shut, wide_open = posed(f), posed(f, 1.0)

    def close(g, turn, tilt, w, h, reach=head):
        near = copy.copy(g)
        keep = (g.V[g.F][:, :, 2].max(1) < f.V[:, 2].min() + reach * f.long)
        near.F = g.F[keep]
        used = np.unique(near.F)
        there = np.full(len(g.V), -1)
        there[used] = np.arange(len(used))
        near.V, near.N, near.T, near.C, near.F = g.V[used], g.N[used], g.T[used], g.C[used], there[near.F]
        return view(near, art, turn, tilt, w, h)
    half = wide // 2
    top = np.concatenate([view(shut, art, 0, 0, wide, high), close(shut, 0, 0, wide, high)], 1)
    low = np.concatenate([close(wide_open, -52, -10, half, high), close(wide_open, -90, -6, half, high), view(shut, art, 0, -89, half, high), view(shut, art, 38, 24, half, high)], 1)
    Image.fromarray((np.clip(np.concatenate([top, low], 0), 0, 1) * 255).astype(np.uint8)).save(file)


def look_small(f, art, file, wide=620, high=380):
    """One picture of anything that is not a shark: its side, from in front with its mouth open, from in front and from above."""
    rows = [view(f, art, 0, 0, wide, high), view(f, art, -42, 16, wide, high, gape=1.0 if f.jaw else 0.0)]
    low = [view(f, art, -90, 0, wide // 2, high), view(f, art, 0, 89, wide // 2, high), view(f, art, 40, 30, wide, high)]
    Image.fromarray((np.clip(np.concatenate([np.concatenate(rows, 1), np.concatenate(low, 1)], 0), 0, 1) * 255).astype(np.uint8)).save(file)
