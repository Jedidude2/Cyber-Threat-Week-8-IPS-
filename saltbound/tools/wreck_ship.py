"""The freighter Cormorant, plate by plate: hull, decks, houses, crane and masts. tools/make_wreck.py puts it all together.

Local frame: x to starboard, y up from the keel, f forward from the stern. The inside is in tools/wreck_rooms.py.
"""
import math
import random
import numpy as np
from wreck_kit import Part, Solids, at, bend, ring, turn, unit, wall
from wreck_hull import BOW_START, DECK, POOP, SKIN, STERN_END, half, section, spaced

UP = np.array([0, 1.0, 0]); FWD = np.array([0, 0, -1.0]); STAR = np.array([1.0, 0, 0])

# paint
TOP = np.array([0.105, 0.150, 0.185])      # the hull above the waterline she was built for
RED = np.array([0.46, 0.135, 0.085])       # and below it
LINE = np.array([0.80, 0.76, 0.66])
HOUSE = np.array([0.84, 0.79, 0.65])
DECKRED = np.array([0.36, 0.175, 0.125])
CEIL = np.array([0.66, 0.65, 0.56])
YELLOW = np.array([0.80, 0.53, 0.12])
FUNNEL = np.array([0.62, 0.17, 0.10])
DARK = np.array([0.13, 0.13, 0.14])
HOLD = np.array([0.40, 0.23, 0.16])
GREEN = np.array([0.22, 0.40, 0.33])
CREAM = np.array([0.78, 0.74, 0.60])
STEEL = np.array([0.42, 0.44, 0.45])
WATERLINE = 4.7

TANK = 1.1       # the floor of the hold and the engine room
B_TOP = 12.4     # the roof of the deckhouse, and the floor of the bridge
ROOF = 14.95


class Ship:
    def __init__(self):
        self.parts, self.solids, self.spots = {}, {}, {}

    def part(self, where, paint="steel"):
        return self.parts.setdefault((where, paint), Part())

    def solid(self, where):
        return self.solids.setdefault(where, Solids())

    def spot(self, name, x, y, f, **more):
        self.spots[name] = dict(at=[float(x), float(y), float(-f)], **more)


def hull_paint(P):
    y = P[..., 1]
    c = np.where((y < WATERLINE)[..., None], RED, TOP)
    band = np.exp(-((y - WATERLINE) / 0.16) ** 8)[..., None]
    return c * (1 - band) + LINE * band


def hull_age(P, rng, base=0.40):
    f, y = -P[..., 2], P[..., 1]
    a = base + 0.10 * np.sin(f * 0.55 + 1.0) + 0.08 * np.sin(f * 1.7 + y) + 0.10 * (y < WATERLINE) + rng.normal(0, 0.03, f.shape)
    return np.clip(a, 0.05, 0.98)


def shell(s, where, f0, f1, top, n, rng, torn=None, inside=None, solid=True, step=1.0, gap=None):
    """The plating on both sides between two stations. torn: "front" or "back" for the end that was ripped apart.
    inside: [floor height, colour, name of the part] for the inner face. gap: a hole to swim through: which side, from, to, bottom and top."""
    keys = [f0, f1] + [f for f in (5.45, 5.55) if f0 < f < f1]
    keys = sorted(keys)
    fs = []
    for a, b in zip(keys[:-1], keys[1:]):
        k = max(1, int(round((b - a) / step)))
        fs += [a + (b - a) * i / k for i in range(k)]
    fs = np.array(fs + [f1])
    for side in (1, -1):
        jag = np.array([rng.uniform(-0.75, 0.75) + (0.7 if j % 2 else -0.5) for j in range(n + 1)])
        curl = np.array([rng.uniform(-0.55, 0.45) for _ in range(n + 1)])

        def grid(inset, start=0.0, rows=n):
            P = []
            for f in fs:
                p = spaced(section(f, top, inset), rows, start)
                P.append(np.stack([side * p[:, 0], p[:, 1], np.full(rows + 1, -f)], 1))
            P = np.array(P)
            if torn:   # pull the last few rings to a ragged line and bend the plates
                end = f1 if torn == "front" else f0
                near = np.clip(1 - np.abs(fs - end) / 3.2, 0, 1)
                j = np.linspace(0, 1, rows + 1) * n
                shift = np.interp(j, np.arange(n + 1), jag) * (1 if torn == "front" else -1)
                P[..., 2] -= near[:, None] * shift
                out = np.stack([np.sign(P[..., 0]) * np.minimum(np.abs(P[..., 0]) / 3, 1), (P[..., 1] - 4) / 9, np.zeros(P.shape[:2])], -1)
                P += out * (near[:, None] ** 3 * np.interp(j, np.arange(n + 1), curl))[..., None]
            return P
        def gone(G, k0=0):
            if gap is None or gap[0] != side:
                return None
            mid = (G[:-1, :-1] + G[1:, 1:]) / 2
            return (-mid[..., 2] > gap[1]) & (-mid[..., 2] < gap[2]) & (mid[..., 1] > gap[3]) & (mid[..., 1] < gap[4])
        P = grid(0.0)
        if gap and gap[0] == side:   # plates bent in round the hole
            g = gone(P)
            edge = [(i, j) for i in range(1, P.shape[0] - 1) for j in range(1, P.shape[1] - 1) if g[i - 1:i + 1, j - 1:j + 1].any() and not g[i - 1:i + 1, j - 1:j + 1].all()]
            mid = np.mean([P[i, j] for i, j in edge], axis=0)
            nr = random.Random(3)
            fins(s, where + "_out", [P[i, j] for i, j in edge], [unit((mid - P[i, j]) * 0.9 + np.array([-side * 1.1, 0, 0])) for i, j in edge], nr, 26, 0.55, TOP * 1.2)
        away = np.stack([np.full(P.shape[:2], side * 1.0), (P[..., 1] - 5) * 0.2, np.zeros(P.shape[:2])], -1)
        uv = np.stack([-P[..., 2], np.tile(np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[len(P) // 2], axis=0), axis=1))]), (len(P), 1))], -1)
        age = hull_age(P, rng)
        if torn:
            age = np.clip(age + 0.5 * np.clip(1 - np.abs(fs - (f1 if torn == "front" else f0)) / 3.5, 0, 1)[:, None], 0, 0.99)
        cuts = [0] + [int(np.argmin(np.abs(fs - k))) for k in (5.45, 5.55) if f0 < k < f1] + [len(fs) - 1]
        for a, b in zip(cuts[:-1], cuts[1:]):
            s.part(where + "_out").sheet(P[a:b + 1], uv[a:b + 1], hull_paint(P[a:b + 1]), age[a:b + 1], out=away[a:b + 1], sharp=(b - a == 1), gone=gone(P[a:b + 1]))
        if solid:
            if gap and gap[0] == side:
                s.solid(where).sheet(P, gone(P))
            else:
                s.solid(where).sheet(P[::2] if len(P) % 2 else np.concatenate([P[::2], P[-1:]]))
        if torn:   # the edge itself, bright rust
            Q = grid(SKIN)
            k = -1 if torn == "front" else 0
            s.part(where + "_out").sheet(np.array([P[k], Q[k]]), None, RED * 0.8, 0.97, out=(0, 0, -1 if torn == "front" else 1), sharp=True)
        if inside:
            for floor, colour, name in inside:
                keep = [i for i, f in enumerate(fs) if f >= 5.55]
                if floor >= DECK:
                    keep = list(range(len(fs)))
                Q = grid(SKIN, floor, max(4, n - 6))
                Q = Q[keep]
                c = colour(Q) if callable(colour) else colour
                a = np.clip(0.55 + rng.normal(0, 0.05, Q.shape[:2]), 0, 0.95)
                s.part(name).sheet(Q, np.stack([-Q[..., 2], Q[..., 1]], -1), c, a, out=np.stack([-np.sign(Q[..., 0]), np.zeros(Q.shape[:2]), np.zeros(Q.shape[:2])], -1), gone=gone(Q))


def deck(s, where, y, f0, f1, holes=(), top=DECKRED, below=CEIL, inside=True, edge=4.2, solid=True, age=0.5, thick=0.10, inset=SKIN, under=None):
    """A deck from side to side. The middle is flat plate with holes in it, and the sides follow the hull. holes: (x0, f0, x1, f1)."""
    p = s.part(where)
    so = s.solid(where.split("_")[0]) if solid else None
    q = [(h[0] + edge, h[1] - f0, h[2] + edge, h[3] - f0) for h in holes]
    if under:   # the ceiling belongs to another part, because it is indoors
        up, down = Part(), Part()
        wall(up, so, at(-edge, y - thick / 2, f0), STAR, FWD, 2 * edge, f1 - f0, thick, q, top, below, age)
        v, n, t, c, a, f = up.arrays()
        ceiling = n[f[:, 0], 1] < -0.5
        for faces, home in ((f[~ceiling], p), (f[ceiling], s.part(under))):
            used, new = np.unique(faces, return_inverse=True)
            home.add(v[used], n[used], t[used], new.reshape(-1, 3), c[used], a[used])
    else:
        wall(p, so, at(-edge, y - thick / 2, f0), STAR, FWD, 2 * edge, f1 - f0, thick, q, top, below, age)
    k = max(2, int(round((f1 - f0) / 1.0)))
    fs = np.linspace(f0, f1, k + 1)
    for side in (1, -1):
        w = np.array([max(half(f, y if y <= DECK else min(y, POOP), inset), edge + 0.02) for f in fs])
        for yy, col, way, home in ((y, top, 1, p), (y - thick, below, -1, s.part(under) if under else p)):
            P = np.array([[(side * (edge + (b - edge) * t), yy, -f) for t in (0, 1)] for f, b in zip(fs, w)])
            home.sheet(P, np.stack([P[..., 0] + edge, -P[..., 2] - f0], -1), col, age + 0.1, out=(0, way, 0))
        if so is not None:
            for a, b, wa, wb in zip(fs[:-1], fs[1:], w[:-1], w[1:]):
                m = (wa + wb) / 2
                so.box((m - edge + 0.15, thick, b - a), at(side * (edge + m + 0.15) / 2, y - thick / 2, (a + b) / 2))


def ribs(s, name, stations, floor, top, colour, rng, deep=0.17, wide=0.11, rows=10, missing=0.0):
    p = s.part(name)
    for f in stations:
        for side in (1, -1):
            if rng.random() < missing:
                continue
            a = spaced(section(f, top, SKIN), rows, floor)
            b = spaced(section(f, top, SKIN + deep), rows, floor)
            A = np.stack([side * a[:, 0], a[:, 1], np.full(rows + 1, -f)], 1)
            B = np.stack([side * b[:, 0], b[:, 1], np.full(rows + 1, -f)], 1)
            t = np.array([0, 0, 0.018])
            age = 0.62 + rng.uniform(-0.1, 0.15)
            for d in (1, -1):
                p.sheet(np.array([A + t * d, B + t * d]), None, colour, age, out=(0, 0, d))
            w = np.array([0, 0, wide / 2])
            p.sheet(np.array([B + w, B - w]), None, colour * 1.12, age - 0.08, out=(-side, 0, 0))


def beams(s, name, stations, y, reach, colour, holes=(), deep=0.20, age=0.6):
    """Deck beams, seen from below. reach(f) is how far they go to each side."""
    p = s.part(name)
    for f in stations:
        w = reach(f)
        runs = [(-w, w)]
        for h in holes:
            if h[1] - 0.02 < f < h[3] + 0.02:
                runs = [(-w, h[0]), (h[2], w)]
        for a, b in runs:
            if b - a < 0.1:
                continue
            mid = (a + b) / 2
            p.box((b - a, deep, 0.03), at(mid, y - deep / 2, f), color=colour, age=age, cell=1.2, skip="+y-y+x-x")
            p.box((b - a, 0.025, 0.12), at(mid, y - deep, f), color=colour * 1.1, age=age - 0.05, cell=1.2, skip="+x-x")


def rail(s, where, path, high=1.0, posts=1.5, bars=(0.36, 0.68, 1.0), colour=HOUSE, solid=True, age=0.45, lean=None, rng=None, r=0.022):
    """Pipe rails along a path. lean: a push for each post, for rails that something has fallen on."""
    p = s.part(where)
    pts = [np.asarray(q, float) for q in path]
    out = [pts[0]]
    for a, b in zip(pts[:-1], pts[1:]):
        k = max(1, int(round(np.linalg.norm(b - a) / posts)))
        out += [a + (b - a) * i / k for i in range(1, k + 1)]
    push = [np.zeros(3) if lean is None else np.asarray(lean(i, len(out)), float) for i in range(len(out))]
    for q, d in zip(out, push):
        p.tube([q, q + UP * high * 0.6 + d * 0.45, q + UP * high + d], r * 1.15, 5, colour, age, caps=False)
    for h in bars:
        p.tube([q + UP * high * h + d * h ** 1.5 for q, d in zip(out, push)], r if h < 1 else r * 1.25, 5, colour, age, caps=False)
    if solid:
        for a, b in zip(pts[:-1], pts[1:]):
            l = np.linalg.norm(b - a)
            z = unit(b - a)
            x = unit(np.cross(UP, z))
            s.solid(where.split("_")[0]).box((0.06, high, l), (a + b) / 2 + UP * high / 2, np.stack([x, np.cross(z, x), z], 1))


def ladder(s, where, a, b, side, wide=0.42, colour=HOUSE, step=0.32, age=0.5):
    """A straight ladder from a to b. side: the way its rungs run."""
    p = s.part(where)
    a, b, side = np.asarray(a, float), np.asarray(b, float), unit(side)
    for k in (-1, 1):
        p.tube([a + side * k * wide / 2, b + side * k * wide / 2], 0.024, 5, colour, age, caps=False)
    n = int(np.linalg.norm(b - a) / step)
    for i in range(1, n):
        q = a + (b - a) * i / n
        p.tube([q - side * wide / 2, q + side * wide / 2], 0.014, 4, colour, age, caps=False)


def porthole(s, where, mid, normal, r=0.24, colour=YELLOW * 0.55, glass="glass_dark"):
    n = unit(normal)
    m = np.stack([unit(np.cross(n, [0, 0, 1.0] if abs(n[2]) < 0.9 else [0, 1.0, 0])), n, np.zeros(3)], 1)
    m[:, 2] = np.cross(m[:, 0], n)
    s.part(where).lathe([(r * 0.82, 0.0), (r * 0.86, 0.035), (r * 1.12, 0.045), (r * 1.22, 0.02), (r * 1.25, -0.01)], 14, m, mid, colour, 0.5, 25)
    for i in range(6):
        a = i * math.pi / 3
        s.part(where).box((0.035, 0.03, 0.035), np.asarray(mid) + m @ np.array([r * 1.04 * math.cos(a), 0.05, r * 1.04 * math.sin(a)]), m, colour * 0.7, 0.5, 9, skip="-y")
    g = Part()
    pts = np.array(ring((0, 0.012, 0), (0, 1, 0), r * 0.84, 14))
    g.add(np.vstack([pts, [[0, 0.012, 0]]]), np.tile([0, 1.0, 0], (15, 1)), np.vstack([pts[:, [0, 2]], [[0, 0]]]), _fan(pts, (0, 1, 0)), (1, 1, 1), 0.3)
    s.part(where, glass).merge(g, m, mid)


def _fan(pts, up):
    k = len(pts)
    o = np.arange(k)
    f = np.stack([np.full(k, k), o, (o + 1) % k], 1)
    if np.dot(np.cross(pts[0], pts[1]), up) < 0:
        f = f[:, ::-1]
    return f


def vent(s, where, x, y, f, high=1.3, r=0.24, faces=0.0, colour=HOUSE, age=0.4, solid=True):
    """A cowl ventilator, the horn-shaped kind."""
    way = turn("y", faces) @ np.array([0, 0, -1.0])
    b = at(x, y, f)
    path = [b, b + UP * high * 0.7, b + UP * high * 0.92 + way * r * 0.35, b + UP * (high + r * 0.55) + way * r * 1.3]
    line = bend(path, r * 1.2, 4)
    s.part(where).tube(line, list(np.interp(np.linspace(0, 1, len(line)), [0, 0.1, 0.7, 0.88, 1.0], [r * 1.05, r, r, r * 1.25, r * 1.95])), 10, colour, age, caps=False)
    e = path[-1] + way * 0.01 + UP * 0.02
    s.part(where).tube([e - (way * 0.10 + UP * 0.03), e - (way * 0.09 + UP * 0.03)], r * 1.5, 10, DARK * 0.4, 0.2)
    s.part(where).lathe([(r * 1.5, 0), (r * 1.5, 0.04), (r, 0.06)], 10, None, b, colour * 0.8, 0.6)
    if solid:
        s.solid(where.split("_")[0]).box((r * 2, high, r * 2), b + UP * high / 2)


def bollards(s, where, x, y, f, along=(0, 0, 1.0), colour=DARK * 1.4):
    p = s.part(where)
    d = unit(along)
    for k in (-0.32, 0.32):
        p.lathe([(0.17, 0), (0.17, 0.42), (0.21, 0.46), (0.21, 0.52), (0.0, 0.54)], 10, None, at(x, y, f) + d * k, colour, 0.6)
    p.box((0.42 + 0.0, 0.05, 1.15) if abs(d[2]) > 0.5 else (1.15, 0.05, 0.42), at(x, y + 0.025, f), color=colour, age=0.7, cell=9)
    s.solid(where.split("_")[0]).box((0.42, 0.5, 1.0) if abs(d[2]) > 0.5 else (1.0, 0.5, 0.42), at(x, y + 0.25, f))


def fins(s, where, mids, outs, rng, count, longest=1.5, colour=RED * 0.8):
    """Strips of plate that were torn and bent when she broke. mids: where they grow from, outs: the way they point."""
    p = s.part(where)
    for _ in range(count):
        k = rng.randrange(len(mids))
        a, d = np.asarray(mids[k], float), unit(outs[k])
        side = unit(np.cross(d, rng.choice([(1, 0, 0), (0, 1, 0)]) + np.array([rng.uniform(-.4, .4)] * 3)))
        up = np.cross(side, d)
        l, w = rng.uniform(0.4, longest), rng.uniform(0.18, 0.75)
        c = rng.uniform(-1.6, 1.6)
        P = []
        for i, t in enumerate(np.linspace(0, 1, 5)):
            q = a + d * l * math.sin(c * t) / c + up * l * (1 - math.cos(c * t)) / c if abs(c) > 0.05 else a + d * l * t
            ww = w * (1 - 0.75 * t ** 1.5) * (1 + rng.uniform(-0.2, 0.2))
            P.append([q - side * ww / 2, q + side * ww * rng.uniform(-0.1, 0.1), q + side * ww / 2])
        P = np.array(P)
        n = np.cross(P[1, 0] - P[0, 0], P[0, 2] - P[0, 0]); n = unit(n) * 0.02
        for sgn in (1, -1):
            p.sheet(P + n * sgn, None, colour, 0.93, out=n * sgn, sharp=True)


# ---------------------------------------------------------------- the stern half

STAIR_B = (-0.80, 9.0, 0.80, 12.3)      # down from the deckhouse to the corridor: x0, f0, x1, f1
STAIR_E = (-3.35, 16.0, -1.75, 19.6)    # and from there to the engine room
CASING = (-3.40, 5.2, -1.20, 8.0)       # the shaft from the engine room up to the funnel
HATCH = (-3.3, 23.0, 3.3, 34.0)


def stern(s):
    rng, nrng = random.Random(7), np.random.default_rng(7)
    house = lambda P: np.where((P[..., 1] < 0)[..., None], HOUSE, HOUSE)

    def engine_paint(P):
        y = P[..., 1]
        return np.where((y < 3.4)[..., None], GREEN * 0.9, CREAM * 0.92)

    def crew_paint(P):
        y = P[..., 1]
        return np.where((y < DECK + 1.15)[..., None], GREEN, CREAM)
    shell(s, "stern", 0.0, 20.0, POOP, 21, nrng, inside=[(DECK, crew_paint, "crew")], gap=(-1, 13.6, 15.9, 7.6, 9.55))
    shell(s, "stern", 20.0, STERN_END, DECK, 18, nrng, torn="front", inside=[(TANK, HOLD, "hold")])
    # the inside of the engine room is the same plating lower down
    for side in (1, -1):
        P = []
        fs = np.linspace(5.6, 20.0, 15)
        for f in fs:
            p = spaced(section(f, DECK, SKIN), 12, TANK if half(f, TANK, SKIN) > 0.1 else 2.2)
            P.append(np.stack([side * p[:, 0], p[:, 1], np.full(13, -f)], 1))
        P = np.array(P)
        s.part("engine").sheet(P, np.stack([-P[..., 2], P[..., 1]], -1), engine_paint(P), 0.45, out=(-side, 0, 0))
    # transom, and the flat plate that closes the engine room at the back
    p = spaced(section(0.0, POOP), 9)
    P = np.array([[(x * k, y, 0.0) for x, y in p] for k in np.linspace(-1, 1, 7)])
    s.part("stern_out").sheet(P, None, hull_paint(P), 0.42, out=(0, 0, 1))
    s.solid("stern").sheet(P)
    p = spaced(section(5.6, DECK, SKIN), 9, 0.4)
    P = np.array([[(x * k, y, -5.62) for x, y in p] for k in np.linspace(-1, 1, 7)])
    s.part("engine").sheet(P, None, engine_paint(P), 0.5, out=(0, 0, -1))
    # rubbing strakes, two strong lines along the side
    for side in (1, -1):
        for y, f0, f1 in ((9.75, 0.0, 20.0), (7.25, 0.3, 37.0)):
            fs = np.linspace(f0, f1, 24)
            s.part("stern_out").tube([at(side * (half(f, y) + 0.03), y, f) for f in fs], 0.085, 5, TOP * 1.5, 0.62)
    # floors
    deck(s, "stern_in", TANK, 5.6, 20.0, top=DECKRED * 0.8, below=DARK, edge=0.35, age=0.65)
    deck(s, "stern_in", TANK, 20.0, STERN_END - 0.6, top=HOLD * 0.9, below=DARK, edge=4.2, age=0.7)
    deck(s, "stern_in", DECK, 0.3, 20.0, [STAIR_E, CASING], top=DECKRED * 0.9, below=CEIL, age=0.45, under="engine")
    deck(s, "stern_top", POOP, 0.05, 20.0, [STAIR_B, CASING], top=DECKRED, below=CEIL, age=0.42, inset=0.0, under="crew")
    deck(s, "stern_top", DECK, 20.0, STERN_END - 0.5, [HATCH], top=DECKRED, below=HOLD, age=0.6, inset=0.0, under="hold")
    fs = [f for f in np.arange(20.9, 37.6, 0.9)]
    ribs(s, "hold", fs, TANK, DECK - 0.1, HOLD * 1.05, rng, missing=0.05)
    ribs(s, "engine", np.arange(8.0, 19.8, 1.0), TANK, DECK - 0.1, CREAM * 0.8, rng, deep=0.15)
    beams(s, "hold", fs, DECK - 0.1, lambda f: half(f, 7.3, 0.15), HOLD * 1.1, [HATCH])
    beams(s, "engine", np.arange(8.0, 19.8, 1.0), DECK - 0.1, lambda f: half(f, 7.3, 0.15), CEIL * 0.95, [STAIR_E, CASING])
    beams(s, "crew", np.arange(12.9, 19.9, 1.0), POOP - 0.1, lambda f: 5.2, CEIL * 0.95, deep=0.11)
    for x in (-3.3, 3.3):   # girders beside the hatch
        s.part("hold").box((0.05, 0.42, 17.0), at(x, DECK - 0.31, 28.8), color=HOLD * 1.1, age=0.6, cell=1.2, skip="+y-y")
        s.part("hold").box((0.22, 0.04, 17.0), at(x, DECK - 0.53, 28.8), color=HOLD * 1.15, age=0.55, cell=1.2)
        for f in (22.8, 34.2):   # and the pillars that hold them up
            s.part("hold").tube([at(x, TANK, f), at(x, DECK - 0.5, f)], 0.10, 8, HOLD * 1.2, 0.6)
            s.solid("stern").box((0.18, DECK - TANK, 0.18), at(x, (DECK + TANK) / 2, f))
    outside(s, rng, nrng)


def outside(s, rng, nrng):
    """Everything above the decks of the stern half."""
    top, so = s.part("stern_top"), s.solid("stern")
    # the front of the raised part, facing the hatch
    wall(top, so, at(-5.42, DECK, 20.0), STAR, UP, 10.84, POOP - DECK, 0.08, (), HOUSE, CREAM, 0.40)
    for x in (-3.9, -1.6, 1.6, 3.9):
        porthole(s, "stern_top", at(x, DECK + 1.55, 20.05), FWD)
    # the deckhouse
    doorway = [(3.6 - 0.65, 0.02, 3.6 + 0.65, 2.07)]
    wall(top, so, at(3.6, POOP, 8.0), -STAR, UP, 7.2, B_TOP - POOP, 0.08, doorway, HOUSE, CREAM, 0.34)
    for side in (1, -1):
        o, u = (at(3.6, POOP, 8.0), FWD) if side > 0 else (at(-3.6, POOP, 20.0), -FWD)
        wall(top, so, o, u, UP, 12.0, B_TOP - POOP, 0.08, (), HOUSE, CREAM, 0.36)
        for f in (9.6, 11.6, 14.9, 16.8, 18.7):
            porthole(s, "stern_top", at(side * 3.65, POOP + 1.5, f), (side, 0, 0))
        for f in (4.0, 7.4, 10.4, 13.8, 16.2, 18.6):   # and in the hull below it
            if side > 0 or not 12.5 < f < 17:
                porthole(s, "stern_out", at(side * (half(f, DECK + 1.5) + 0.01), DECK + 1.5, f), (side, 0, 0))
    wall(top, so, at(-3.6, POOP, 20.0), STAR, UP, 7.2, B_TOP - POOP, 0.08, (), HOUSE, CREAM, 0.38)
    # its roof, which is also the floor of the bridge
    wall(top, so, at(-3.8, B_TOP - 0.05, 7.6), STAR, FWD, 7.6, 5.0, 0.10, (), DECKRED, CEIL, 0.45)
    wall(top, so, at(-4.35, B_TOP - 0.05, 12.6), STAR, FWD, 8.7, 7.3, 0.10, (), DECKRED * 1.05, CEIL, 0.40)
    # the bridge: windows all round
    sill, head = 1.02, 2.02
    h = ROOF - 0.05 - B_TOP
    front = [(0.35 + i * 1.36, sill, 0.35 + i * 1.36 + 1.14, head) for i in range(6)]
    wall(top, so, at(-4.2, B_TOP, 19.7), STAR, UP, 8.4, h, 0.09, front, HOUSE, CREAM * 0.9, 0.30)
    sides = [(0.45 + i * 1.62, sill, 0.45 + i * 1.62 + 1.32, head) for i in range(4)]
    wall(top, so, at(4.2, B_TOP, 12.7), FWD, UP, 7.0, h, 0.09, sides, HOUSE, CREAM * 0.9, 0.32)
    wall(top, so, at(-4.2, B_TOP, 19.7), -FWD, UP, 7.0, h, 0.09, sides, HOUSE, CREAM * 0.9, 0.32)
    back = [(4.2 - 2.2, 0.02, 4.2 - 0.95, 2.06), (4.7, sill, 6.0, head), (6.5, sill, 7.8, head)]
    wall(top, so, at(4.2, B_TOP, 12.7), -STAR, UP, 8.4, h, 0.09, back, HOUSE, CREAM * 0.9, 0.34)
    for (o, u, holes) in ((at(-4.2, B_TOP, 19.7), STAR, front), (at(4.2, B_TOP, 12.7), FWD, sides), (at(-4.2, B_TOP, 19.7), -FWD, sides), (at(4.2, B_TOP, 12.7), -STAR, back[1:])):
        n = np.cross(u, UP)
        for a, y0, b, y1 in holes:
            q = [o + u * a + UP * y0, o + u * b + UP * y0, o + u * b + UP * y1, o + u * a + UP * y1]
            s.part("stern_top", "glass").flat(*q, cell=9)
            s.part("stern_top").tube([q[0] + n * 0.05, q[1] + n * 0.05, q[2] + n * 0.05, q[3] + n * 0.05], 0.022, 4, DARK, 0.5, loop=True)
            so.box((b - a, y1 - y0, 0.06), sum(q) / 4, np.stack([u, UP, n], 1))
    wall(top, so, at(-4.55, ROOF - 0.05, 12.3), STAR, FWD, 9.1, 7.9, 0.10, (), DECKRED * 1.05, CEIL, 0.45)
    top.box((9.1, 0.16, 0.05), at(0, ROOF - 0.10, 20.22), color=HOUSE * 0.9, age=0.45, cell=1.2)
    # wings out to the ship's sides, on brackets
    for side in (1, -1):
        top.box((1.25, 0.09, 2.6), at(side * 4.95, B_TOP - 0.05, 17.6), color=DECKRED, age=0.5)
        so.box((1.25, 0.09, 2.6), at(side * 4.95, B_TOP - 0.05, 17.6))
        for f in (16.3, 18.9):
            top.box((1.25, 1.0, 0.06), at(side * 4.95, B_TOP + 0.5, f), color=HOUSE, age=0.4)
            so.box((1.25, 1.0, 0.08), at(side * 4.95, B_TOP + 0.5, f))
            top.tube([at(side * 3.62, B_TOP - 1.25, f), at(side * 5.5, B_TOP - 0.1, f)], 0.045, 5, HOUSE, 0.5)
        top.box((0.06, 1.0, 2.6), at(side * 5.55, B_TOP + 0.5, 17.6), color=HOUSE, age=0.42)
        so.box((0.08, 1.0, 2.6), at(side * 5.55, B_TOP + 0.5, 17.6))
    s.part("stern_top").tube([at(4.95, B_TOP + 0.02, 18.4), at(4.95, B_TOP + 1.25, 18.4)], 0.03, 5, HOUSE, 0.5)   # a searchlight on the starboard wing
    s.part("stern_top").lathe([(0.0, 0), (0.12, 0.02), (0.19, 0.12), (0.20, 0.30), (0.17, 0.31)], 12, turn("x", -95), at(4.95, B_TOP + 1.38, 18.3), DARK * 1.3, 0.4)
    # up on the roof: mast, radar, aerials
    mast = at(0.0, ROOF, 15.6)
    top.tube([mast, mast + UP * 3.0, mast + UP * 5.6 + FWD * -0.25], [0.13, 0.11, 0.06], 8, YELLOW, 0.42)
    for a in (-1, 1):
        top.tube([mast + STAR * a * 1.0, mast + UP * 3.2], 0.045, 5, YELLOW, 0.45)
    top.tube([mast + UP * 3.5 - STAR * 1.5, mast + UP * 3.5 + STAR * 1.5], 0.05, 5, YELLOW, 0.45)
    top.box((2.1, 0.16, 0.18), mast + UP * 2.62 + FWD * 0.55, turn("y", 24) @ turn("z", 3), HOUSE, 0.3)
    top.box((0.42, 0.30, 0.42), mast + UP * 2.36 + FWD * 0.55, None, HOUSE * 0.8, 0.4)
    top.box((0.5, 0.05, 0.8), mast + UP * 2.18 + FWD * 0.42, None, YELLOW, 0.5)
    for x, f, l, lean in ((-3.6, 13.2, 4.6, (0.25, 0, -0.1)), (3.5, 13.4, 3.4, (-0.5, 0, 0.5)), (-2.6, 19.0, 2.4, (0.1, 0, 0.2))):
        top.tube([at(x, ROOF, f), at(x, ROOF, f) + UP * l * 0.6 + np.array(lean) * 0.4, at(x, ROOF, f) + UP * l + np.array(lean) * l * 0.4], [0.02, 0.014, 0.006], 4, LINE, 0.3)
    # signal halyards from the crosstree
    for a in (-1.4, 1.4):
        top.tube([mast + UP * 3.5 + STAR * a, at(a * 2.1, ROOF + 0.1, 13.0)], 0.007, 3, LINE * 0.8, 0.2, caps=False)
    # the funnel on its casing
    x0, f0, x1, f1 = CASING
    slots = [(0.35 + i * 0.52, 3.05, 0.35 + i * 0.52 + 0.34, 4.05) for i in range(4)]
    cw, cl, ch = x1 - x0, f1 - f0, B_TOP - 0.1 - DECK
    wall(top, so, at(x0, DECK, f0), STAR, UP, cw, ch, 0.08, (), HOUSE, HOLD, 0.5)
    top_faces = [(at(x1, DECK, f0), FWD, cl), (at(x1, DECK, f1), -STAR, cw), (at(x0, DECK, f1), -FWD, cl)]
    for i, (o, u, w) in enumerate(top_faces):
        wall(top, so, o, -u if False else u, UP, w, ch, 0.08, slots[:4] if w > 2.5 else slots[:3], HOUSE, HOLD, 0.48)
    mid = at((x0 + x1) / 2, B_TOP - 0.1, (f0 + f1) / 2)
    top.box((cw + 0.16, 0.10, cl + 0.16), mid, color=DECKRED, age=0.5)
    so.box((cw + 0.16, 0.10, cl + 0.16), mid)
    rake = turn("x", -9)
    pts = np.linspace(0, 2 * math.pi, 19)
    rows = [(0.0, 1.0), (0.9, 1.0), (1.55, 1.0), (1.56, 1.0), (2.45, 1.0), (2.46, 1.0), (3.6, 1.0), (4.3, 1.0), (4.32, 1.05), (4.5, 1.05), (4.5, 0.92), (4.2, 0.9)]
    P = np.array([[rake @ np.array([0.82 * k * math.cos(a), y, 1.12 * k * math.sin(a)]) + mid + UP * 0.05 for a in pts] for y, k in rows])
    col = np.array([[LINE if 1.555 < y < 2.455 else (DARK * 0.7 if y > 3.7 else FUNNEL)] * 19 for y, _ in rows])
    away = P - np.array([[rake @ np.array([0, y, 0]) + mid] * 19 for y, _ in rows])
    away[-2:] *= -1
    top.sheet(P, np.stack([np.tile(pts * 1.0, (len(rows), 1)), np.tile(np.array([[y] for y, _ in rows]), (1, 19))], -1), col, 0.44, out=away, close=True)
    so.box((1.6, 4.6, 2.2), rake @ np.array([0, 2.3, 0]) + mid, rake)
    for x, z, r, l in ((-0.3, -0.35, 0.16, 5.1), (0.25, 0.1, 0.20, 5.25), (-0.1, 0.55, 0.11, 4.95)):
        top.tube([rake @ np.array([x, 4.0, z]) + mid, rake @ np.array([x, l, z]) + mid], r, 8, DARK, 0.7)
    top.lathe([(0.05, 0), (0.17, 0.12), (0.19, 0.34)], 9, turn("x", -60), rake @ np.array([0.95, 3.0, -0.3]) + mid, YELLOW * 0.7, 0.4)   # the whistle
    ladder(s, "stern_top", rake @ np.array([0, 0.1, 1.2]) + mid, rake @ np.array([0, 4.2, 1.2]) + mid, STAR)
    # outside stairs up to the bridge
    stairs(s, "stern_top", "stern", (3.85, 4.85), 4.5, POOP, 8.1, B_TOP, 12, HOUSE * 0.8, YELLOW)
    wall(top, so, at(3.65, B_TOP - 0.05, 8.1), STAR, FWD, 1.25, 1.35, 0.09, (), DECKRED, CEIL, 0.45)
    top.tube([at(4.7, POOP, 9.3), at(4.7, B_TOP - 0.1, 9.3)], 0.045, 6, HOUSE, 0.5)
    rail(s, "stern_top", [at(4.87, B_TOP, 8.15), at(4.87, B_TOP, 9.42), at(3.82, B_TOP, 9.42), at(3.82, B_TOP, 12.55)])
    rail(s, "stern_top", [at(3.75, B_TOP, 7.65), at(-0.4, B_TOP, 7.65)])
    rail(s, "stern_top", [at(-0.4, B_TOP, 7.65), at(-3.75, B_TOP, 7.65), at(-3.75, B_TOP, 12.55)], lean=lambda i, n: (-0.5 * max(0, math.sin(i * 1.1)), -0.15 * (i % 3), 0.2 * (i % 2)), solid=False)
    # a small steel house at the very stern for the emergency generator
    x0, f0, x1, f1 = 1.25, 0.75, 4.05, 3.45
    wall(top, so, at(x1, POOP, f0), FWD, UP, f1 - f0, 2.15, 0.06, (), HOUSE, CREAM, 0.42)
    wall(top, so, at(x0, POOP, f1), -FWD, UP, f1 - f0, 2.15, 0.06, (), HOUSE, CREAM, 0.42)
    wall(top, so, at(x1, POOP, f0), -STAR, UP, x1 - x0, 2.15, 0.06, (), HOUSE, CREAM, 0.42)
    wall(top, so, at(x0, POOP, f1), STAR, UP, x1 - x0, 2.15, 0.06, [(0.35, 0.02, 1.62, 1.98)], HOUSE, CREAM, 0.42)
    wall(top, so, at(x0 - 0.15, POOP + 2.18, f0 - 0.15), STAR, FWD, x1 - x0 + 0.3, f1 - f0 + 0.3, 0.07, (), DECKRED, CEIL, 0.5)
    top.tube(bend([at(3.5, POOP + 2.1, 1.4), at(3.5, POOP + 3.2, 1.4), at(3.5, POOP + 3.45, 0.95)], 0.15), 0.06, 7, DARK, 0.75)
    # the poop deck: rails, bollards, vents, winch
    e = lambda f: half(f, POOP) - 0.08
    star = [at(e(f), POOP, f) for f in (0.12, 2.5, 5.0, 8.5, 12.0, 16.0, 19.9)]
    rail(s, "stern_top", star)
    rail(s, "stern_top", [at(-e(0.12), POOP, 0.12), at(e(0.12), POOP, 0.12)])
    port = [at(-e(f), POOP, f) for f in (0.12, 1.6, 3.2)]
    rail(s, "stern_top", port, lean=lambda i, n: (-0.12 * i, 0, 0))
    rail(s, "stern_top", [at(-e(f), POOP, f) for f in (5.6, 8.5, 12.0)], solid=False, lean=lambda i, n: (-0.75 + 0.2 * math.sin(i * 2), -0.55, 0.15 * math.sin(i)))
    rail(s, "stern_top", [at(-e(f), POOP, f) for f in (16.4, 19.9)], solid=False, lean=lambda i, n: (-0.4 * i / n, -0.1, 0))
    for x, f in ((3.3, 4.0 + 13.8), (-3.9, 1.6)):
        pass
    bollards(s, "stern_top", -3.75, POOP, 2.3)
    bollards(s, "stern_top", 5.15, POOP, 13.6)
    bollards(s, "stern_top", -5.15, POOP, 14.2)
    vent(s, "stern_top", -1.7, POOP, 1.6, 1.2, 0.24, 200)
    vent(s, "stern_top", 0.35, POOP, 1.1, 0.9, 0.18, 150)
    vent(s, "stern_top", -3.0, B_TOP, 9.4, 1.1, 0.22, 30)
    vent(s, "stern_top", 2.6, B_TOP, 10.6, 1.0, 0.20, -20)
    # mooring winch
    w = at(-0.9, POOP, 3.7)
    for k in (-0.75, 0.75):
        top.box((0.10, 0.85, 0.75), w + STAR * k + UP * 0.42, color=GREEN * 0.9, age=0.5)
    top.tube([w + STAR * -1.05 + UP * 0.55, w + STAR * 1.05 + UP * 0.55], 0.055, 8, STEEL, 0.6)
    top.lathe([(0.42, -0.68), (0.42, -0.62), (0.22, -0.60), (0.25, 0.0), (0.22, 0.60), (0.42, 0.62), (0.42, 0.68), (0.0, 0.69)], 14, turn("z", 90), w + UP * 0.55, GREEN, 0.55)
    top.box((0.55, 0.45, 0.5), w + STAR * 0.35 + UP * 0.25 + FWD * -0.55, color=GREEN * 0.8, age=0.5)
    so.box((1.9, 0.95, 0.85), w + UP * 0.48)
    # bulwark along the hatch deck, and the hatch itself
    for side in (1, -1):
        for f0, f1 in (((20.05, 36.6),) if side > 0 else ((20.05, 25.2), (31.0, 36.2))):
            fs = np.linspace(f0, f1, max(3, int((f1 - f0) / 1.1)))
            sag = [0.35 * math.exp(-((f - 25.2) / 1.2) ** 2) + 0.3 * math.exp(-((f - 31.0) / 1.0) ** 2) if side < 0 else 0.0 for f in fs]
            A = np.array([[at(side * (half(f, DECK) + b * k), DECK - 0.05 + 1.05 * k - b * k * 0.4, f) for k in (0, 0.5, 1)] for f, b in zip(fs, sag)])
            for d in (1, -1):
                s.part("stern_top").sheet(A + STAR * side * 0.025 * d, None, TOP if d > 0 else HOUSE * 0.75, 0.5, out=(side * d, 0, 0))
            so.sheet(A)
            top.tube([q[2] for q in A], 0.075, 6, TOP * 1.6, 0.6)
            for f in fs[1:-1]:
                q = at(side * (half(f, DECK) - 0.03), DECK, f)
                tri = np.array([[q, q - STAR * side * 0.42, q + UP * 0.95], ])
                for d in (1, -1):
                    t = FWD * 0.014 * d
                    n = FWD * d
                    pts = tri[0] + t
                    fc = [[0, 1, 2]] if np.dot(np.cross(pts[1] - pts[0], pts[2] - pts[0]), n) > 0 else [[0, 2, 1]]
                    top.add(pts, np.tile(n, (3, 1)), pts[:, :2], fc, HOUSE * 0.7, 0.55)
    x0, f0, x1, f1 = HATCH
    for a, u, l in ((at(x0, DECK, f0), STAR, x1 - x0), (at(x1, DECK, f0), FWD, f1 - f0), (at(x1, DECK, f1), -STAR, x1 - x0), (at(x0, DECK, f1), -FWD, f1 - f0)):
        wall(top, so, a, u, UP, l, 0.85, 0.07, (), HOUSE * 0.62, HOLD, 0.6)
        for i in range(1, int(l / 1.1)):
            q = a + u * (i * 1.1) + UP * 0.4
            n = np.cross(u, UP)
            top.box((0.03 if abs(u[0]) > 0.5 else 0.22, 0.8, 0.22 if abs(u[0]) > 0.5 else 0.03), q + n * 0.13, color=HOUSE * 0.55, age=0.65, cell=9)
    crane(s, rng)
    boat(s, rng)


def stairs(s, where, body, xs, fa, ya, fb, yb, steps, colour, railing, dark=None):
    """Steps from (fa, ya) up or down to (fb, yb). You walk on a smooth ramp just under their noses."""
    p = s.part(where)
    x0, x1 = xs
    mid, w = (x0 + x1) / 2, x1 - x0
    a, b = at(mid, ya, fa), at(mid, yb, fb)
    along = unit(b - a)
    l = np.linalg.norm(b - a)
    n = unit(np.cross(STAR, along)); n = n if n[1] > 0 else -n
    for k in (-1, 1):
        p.box((0.05, 0.22, l + 0.12), (a + b) / 2 + STAR * k * (w / 2 - 0.025) - n * 0.09, np.stack([STAR, n, np.cross(STAR, n)], 1), colour, 0.5, 1.2)
    for i in range(1, steps + (0 if yb > ya else 0)):
        q = a + (b - a) * i / steps
        p.box((w - 0.1, 0.035, 0.24), q - UP * 0.02, color=colour * 0.95, age=0.55, cell=1.2)
    s.solid(body).box((w, 0.10, l + 0.05), (a + b) / 2 - n * 0.05, np.stack([STAR, n, np.cross(STAR, n)], 1))
    if railing is not None:
        for k in (-1, 1):
            o = STAR * k * (w / 2 + 0.0)
            p.tube([a + o + UP * 0.92, b + o + UP * 0.92], 0.026, 5, railing, 0.4, caps=False)
            p.tube([a + o + UP * 0.48, b + o + UP * 0.48], 0.018, 5, railing, 0.4, caps=False)
            for t in (0.02, 0.5, 0.98):
                q = a + (b - a) * t + o
                p.tube([q - UP * 0.05, q + UP * 0.92], 0.024, 5, railing, 0.45, caps=False)


def crane(s, rng):
    """A deck crane by the break, leaning, with its jib still reaching out over the gap."""
    p, so = s.part("stern_top"), s.solid("stern")
    foot = at(-1.6, DECK, 35.9)
    lean = turn("z", 11) @ turn("x", -9)
    q = lambda x, y, z: foot + lean @ np.array([x, y, z], float)
    p.tube([q(0, -0.2, 0), q(0, 3.4, 0)], [0.72, 0.66], 12, YELLOW, 0.45)
    so.box((1.25, 3.6, 1.25), q(0, 1.7, 0), lean)
    p.lathe([(0.95, 0), (0.95, 0.22), (0.7, 0.24)], 14, lean, q(0, 3.35, 0), YELLOW * 0.7, 0.6)
    turned = lean @ turn("y", -24)
    base = q(0, 3.6, 0)
    h = lambda x, y, z: base + turned @ np.array([x, y, z], float)
    p.box((1.9, 1.75, 2.5), h(0, 0.9, 0.35), turned, YELLOW, 0.42)                 # machinery house
    so.box((1.9, 1.75, 2.5), h(0, 0.9, 0.35), turned)
    p.box((1.0, 1.15, 0.95), h(1.35, 0.85, -0.45), turned, YELLOW * 0.95, 0.4)       # the driver's cab
    s.part("stern_top", "glass_dark").flat(h(0.95, 0.55, -0.93), h(1.75, 0.55, -0.93), h(1.75, 1.3, -0.93), h(0.95, 1.3, -0.93), cell=9)
    s.part("stern_top", "glass_dark").flat(h(1.86, 0.55, -0.82), h(1.86, 0.55, -0.1), h(1.86, 1.3, -0.1), h(1.86, 1.3, -0.82), cell=9)
    # the jib: four long rails and a zigzag
    up = math.radians(36)
    d = np.array([0, math.sin(up), -math.cos(up)]); v = np.array([0, math.cos(up), math.sin(up)])
    L, n = 15.0, 11
    j = lambda t, a, b: h(*(np.array([0, 0.6, -0.9]) + d * L * t + np.array([1, 0, 0]) * a * (0.62 - 0.40 * t) + v * b * (0.12 + 0.42 * math.sin(math.pi * min(t * 1.15, 1)) ** 0.7)))
    for a, b in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        p.tube([j(t, a, b) for t in np.linspace(0, 1, 7)], 0.055, 5, YELLOW, 0.4)
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        for a in (-1, 1):
            p.tube([j(t0, a, -1), j(t1, a, 1)], 0.026, 4, YELLOW, 0.45, caps=False)
            p.tube([j(t1, a, 1), j(t1, a, -1)], 0.026, 4, YELLOW, 0.45, caps=False)
        for b in (-1, 1):
            p.tube([j(t0, -1, b), j(t1, 1, b)], 0.024, 4, YELLOW, 0.45, caps=False)
    tip = j(1.0, 0, 0)
    p.lathe([(0.0, -0.10), (0.30, -0.10), (0.24, 0.0), (0.30, 0.10), (0.0, 0.10)], 12, turned @ turn("z", 90), tip, DARK * 1.3, 0.6)
    post = h(0, 4.4, 1.3)
    for a in (-0.7, 0.7):
        p.tube([h(a, 1.7, 1.4), post], 0.05, 5, YELLOW, 0.45)
        p.tube([h(a, 1.7, -0.4), post], 0.05, 5, YELLOW, 0.45)
    p.tube([post, tip], 0.018, 4, DARK, 0.3, caps=False)
    p.tube([post, j(0.62, 0, 1)], 0.018, 4, DARK, 0.3, caps=False)
    s.spots["crane_tip"] = dict(at=[float(x) for x in tip])


def boat(s, rng):
    """Davits on the high side, and the lifeboat that got half away on the low side."""
    p = s.part("stern_top")
    for f in (10.9, 15.0):
        b = at(4.75, POOP, f)
        p.tube(bend([b, b + UP * 1.9 - STAR * 0.05, b + UP * 2.75 + STAR * 0.55, b + UP * 2.65 + STAR * 1.35], 0.7, 4), [0.085] * 11 + [0.05], 7, HOUSE, 0.45)
        p.tube([b + UP * 2.6 + STAR * 1.3, b + UP * 1.1 + STAR * 1.42 + FWD * 0.2], 0.014, 4, LINE * 0.7, 0.2, caps=False)
    for f in (10.9, 15.0):
        b = at(-4.75, POOP, f)
        p.tube(bend([b, b + UP * 1.7 - STAR * 0.1, b + UP * 2.35 - STAR * 0.75, b + UP * 2.0 - STAR * 1.5], 0.7, 4), [0.085] * 11 + [0.05], 7, HOUSE, 0.45)
    # the boat hangs from one fall with her other end in the sea
    m = turn("x", 24) @ turn("z", 24) @ turn("y", 4)
    c = at(-6.9, POOP - 0.35, 12.6)
    L, n = 5.4, 12
    rows = []
    for t in np.linspace(0, 1, n):
        e = abs(2 * t - 1)
        w = 0.98 * (1 - e ** 2.6) ** 0.75 + 0.02
        k = 0.55 * e ** 3
        ang = np.linspace(0, math.pi, 9)
        rows.append([(-w * math.cos(a), k - 0.95 * (1 - 0.35 * e ** 4) * math.sin(a) ** 0.8 * (1 - k * 0.4), (t - 0.5) * L) for a in ang])
    P = np.array(rows)
    out = P - np.array([[(0, 0.1, z)] * 9 for z in (np.linspace(0, 1, n) - 0.5) * L])
    for d, colour in ((0.0, np.array([0.86, 0.36, 0.10])), (-0.05, HOUSE)):
        Q = P * np.array([1 + d, 1 + d, 1 + d * 0.3])
        s.part("stern_top").sheet((Q.reshape(-1, 3) @ m.T + c).reshape(Q.shape), None, colour, 0.28, out=((out if d == 0 else -out).reshape(-1, 3) @ m.T).reshape(Q.shape))
    for side in (0, -1):
        p.tube([m @ q + c for q in P[:, side]], 0.045, 5, LINE * 0.8, 0.3)
    for t in (0.28, 0.5, 0.72):
        z = (t - 0.5) * L
        p.box((1.75, 0.05, 0.24), m @ np.array([0, -0.22, z]) + c, m, HOUSE * 0.8, 0.3)
    p.tube([at(-4.75, POOP, 15.0) + UP * 2.0 - STAR * 1.5, m @ np.array([0, 0.45, -L / 2 + 0.25]) + c], 0.016, 4, LINE * 0.7, 0.2, caps=False)
    s.solid("stern").box((1.7, 0.9, 4.6), m @ np.array([0, -0.45, 0]) + c, m)


def screw(s):
    """Propeller, shaft and rudder."""
    p = s.part("stern_out")
    hub = at(0, 2.15, 4.3)
    p.tube([at(0, 2.15, 5.6), at(0, 2.15, 4.8)], [0.42, 0.34], 10, RED, 0.5)
    p.tube([at(0, 2.15, 4.8), at(0, 2.15, 4.2), at(0, 2.15, 3.85), at(0, 2.15, 3.6)], [0.27, 0.29, 0.22, 0.04], 10, YELLOW * 0.55, 0.55)
    for k in range(4):
        a = turn("z", 90 * k + 22)
        P = []
        for r in np.linspace(0.24, 1.55, 8):
            t = (r - 0.24) / 1.31
            w = 0.62 * math.sin(math.pi * (0.16 + 0.80 * t)) ** 0.8 * (1.0 if t < 0.98 else 0.35)
            tw = math.radians(62 - 40 * t)
            P.append([a @ np.array([c * w * math.cos(tw) + 0.16 * t, r, c * w * math.sin(tw) * 0.8]) + hub for c in np.linspace(-1, 1, 5)])
        P = np.array(P)
        n = unit(np.cross(P[-1, 2] - P[0, 2], P[3, 4] - P[3, 0])) * 0.022
        for d in (1, -1):
            p.sheet(P + n * d, None, YELLOW * 0.6, 0.62, out=n * d)
    s.solid("stern").box((2.2, 2.2, 0.5), hub)
    prof = [(0.0, 0.05), (0.35, 0.17), (0.9, 0.14), (1.95, 0.02)]
    m = turn("y", -16)
    pivot = at(0, 0, 2.55)
    for side in (1, -1):
        P = np.array([[pivot + m @ np.array([side * w, y, f]) for f, w in prof] for y in np.linspace(0.55, 4.35, 6)])
        p.sheet(P, None, RED, 0.6, out=m @ np.array([side, 0, 0]))
    for y in (0.55, 4.35):
        P = np.array([[pivot + m @ np.array([side * w, y, f]) for f, w in prof] for side in (1, -1)])
        p.sheet(P, None, RED, 0.6, out=(0, 1 if y > 2 else -1, 0))
    p.tube([pivot + UP * 4.3, pivot + UP * 5.2], 0.16, 8, RED * 0.8, 0.6)
    p.box((0.34, 0.28, 3.6), at(0, 0.32, 3.9), color=RED, age=0.6)
    s.solid("stern").box((0.34, 4.2, 1.9), pivot + m @ np.array([0, 2.4, 0.95]), m)


# ---------------------------------------------------------------- the bow half

HATCH1 = (-3.0, 45.0, 3.0, 53.2)


def bow(s):
    rng, nrng = random.Random(23), np.random.default_rng(23)
    shell(s, "bow", BOW_START, 56.0, DECK, 18, nrng, torn="back", inside=[(TANK, HOLD, "bow_in")])
    shell(s, "bow", 56.0, 70.4, POOP, 20, nrng, step=0.9)
    for side in (1, -1):
        for y, f0, f1 in ((7.25, 43.8, 68.6), (9.8, 56.0, 70.0)):
            fs = np.linspace(f0, f1, 22)
            s.part("bow_out").tube([at(side * (half(f, y) + 0.03), y, f) for f in fs], 0.085, 5, TOP * 1.5, 0.6)
    stem = [at(0, y, f) for f, y in ((63.2, 0.0), (65.0, 0.55), (68.0, 5.15), (70.45, 9.2), (70.85, 10.0), (71.3, 11.0))]
    s.part("bow_out").tube(stem, [0.16, 0.16, 0.13, 0.12, 0.10, 0.09], 8, TOP * 1.2, 0.55)
    deck(s, "bow_in", TANK, BOW_START + 0.6, 55.0, top=HOLD * 0.9, below=DARK, edge=2.0, age=0.7)
    deck(s, "bow_out", DECK, BOW_START + 0.7, 56.0, [HATCH1], top=DECKRED, below=HOLD, age=0.6, inset=0.0, under="bow_in")
    # the raised deck at the nose, which narrows to nothing
    fs = np.linspace(56.0, 70.2, 15)
    P = np.array([[(half(f, POOP, 0.02) * k, POOP, -f) for k in np.linspace(-1, 1, 9)] for f in fs])
    s.part("bow_out").sheet(P, P[..., [0, 2]], DECKRED, 0.5, out=(0, 1, 0))
    s.solid("bow").sheet(P)
    s.solid("bow").sheet(P - UP * 0.12)
    fs = np.arange(44.2, 55.0, 0.9)
    ribs(s, "bow_in", fs, TANK, DECK - 0.1, HOLD * 1.05, rng, missing=0.08)
    beams(s, "bow_in", fs, DECK - 0.1, lambda f: half(f, 7.3, 0.15), HOLD * 1.1, [HATCH1])
    p, so = s.part("bow_out"), s.solid("bow")
    # bulkheads: the end of the hold, and the front of the raised deck with a door hanging open on darkness
    fb = 55.0
    Q = spaced(section(fb, DECK, SKIN), 8, TANK)
    P = np.array([[(x * k, y, -fb) for x, y in Q] for k in np.linspace(-1, 1, 9)])
    s.part("bow_in").sheet(P, P[..., [0, 1]], HOLD, 0.6, out=(0, 0, 1))
    so.sheet(P)
    w = half(56.0, POOP) - 0.05
    wall(p, so, at(w, DECK, 56.0), -STAR, UP, 2 * w, POOP - DECK, 0.08, (), HOUSE, CREAM, 0.42)
    for x in (-2.6, 2.6):
        p.box((0.85, 1.85, 0.07), at(x, DECK + 1.05, 55.93), color=HOUSE * 0.72, age=0.5)
        for y in (0.45, 1.65):
            for k in (-0.36, 0.36):
                p.box((0.16, 0.05, 0.06), at(x + k, DECK + y, 55.86), turn("z", 30), DARK * 1.5, 0.5, 9)
    x0, f0, x1, f1 = HATCH1
    for a, u, l in ((at(x0, DECK, f0), STAR, x1 - x0), (at(x1, DECK, f0), FWD, f1 - f0), (at(x1, DECK, f1), -STAR, x1 - x0), (at(x0, DECK, f1), -FWD, f1 - f0)):
        wall(p, so, a, u, UP, l, 0.85, 0.07, (), HOUSE * 0.62, HOLD, 0.6)
    for side in (1, -1):   # bulwarks: along the hatch, then sweeping up round the nose
        for f0, f1, y, h in ((44.5, 55.9, DECK, 1.05), (59.0, 70.35, POOP, 1.1)):
            fs = np.linspace(f0, f1, 13)
            A = np.array([[at(side * (half(f, y) + (0.10 * k if y > 9 else 0)), y - 0.05 + h * k * (1 if y < 9 else min(1, 0.45 + (f - 59) * 0.25)), f + (0.55 * k * max(0, (f - 66) / 4.4) if y > 9 else 0)) for k in (0, 0.5, 1)] for f in fs])
            for d in (1, -1):
                p.sheet(A + STAR * side * 0.025 * d, None, TOP if d > 0 else HOUSE * 0.75, 0.48, out=(side * d, 0, 0))
            so.sheet(A)
            p.tube([q[2] for q in A], 0.075, 6, TOP * 1.6, 0.55)
    e = lambda f: half(f, POOP) - 0.08
    for side in (1, -1):
        rail(s, "bow_out", [at(side * e(f), POOP, f) for f in (56.1, 59.0)])
    rail(s, "bow_out", [at(-e(56.1), POOP, 56.1), at(-0.9, POOP, 56.1)])
    rail(s, "bow_out", [at(0.9, POOP, 56.1), at(e(56.1), POOP, 56.1)])
    ladder(s, "bow_out", at(0, DECK, 55.75), at(0, POOP + 0.9, 55.75), STAR, 0.5)
    # the foremast, with a boom that has come down
    m = at(0, POOP, 58.2)
    p.tube([m, m + UP * 6.0, m + UP * 9.2], [0.20, 0.17, 0.09], 9, YELLOW, 0.42)
    so.box((0.36, 7.0, 0.36), m + UP * 3.5)
    p.tube([m + UP * 6.2 - STAR * 1.7, m + UP * 6.2 + STAR * 1.7], 0.07, 6, YELLOW, 0.45)
    for a in (-1.6, 1.6):
        p.tube([m + UP * 6.2 + STAR * a, m + UP * 4.6], 0.03, 4, YELLOW, 0.45, caps=False)
        p.tube([m + UP * 6.2 + STAR * a, at(a * 1.9, POOP + 0.1, 57.0)], 0.013, 3, DARK, 0.3, caps=False)
    p.tube([m + UP * 8.9, at(0, POOP + 1.1, 70.6)], 0.014, 3, DARK, 0.3, caps=False)
    p.tube([m + UP * 1.1 + FWD * -0.3, m + UP * 0.4 + FWD * -6.5 + STAR * 2.4], [0.11, 0.07], 7, YELLOW, 0.48)
    p.box((0.7, 0.06, 0.7), m + UP * 6.8, None, YELLOW * 0.8, 0.5)
    p.lathe([(0.10, 0), (0.12, 0.05), (0.11, 0.26), (0.13, 0.30), (0.0, 0.36)], 9, None, m + UP * 6.85 + FWD * 0.2, LINE, 0.4)
    ladder(s, "bow_out", m + FWD * -0.26 + UP * 0.1, m + FWD * -0.22 + UP * 6.6, STAR, 0.38, YELLOW)
    # windlass, chain and anchors
    w = at(0, POOP, 63.2)
    p.tube([w - STAR * 1.5 + UP * 0.6, w + STAR * 1.5 + UP * 0.6], 0.075, 8, STEEL, 0.6)
    for x in (-0.95, 0.95):
        p.lathe([(0.46, -0.16), (0.46, -0.10), (0.30, -0.08), (0.30, 0.08), (0.46, 0.10), (0.46, 0.16), (0.0, 0.17)], 12, turn("z", 90), w + STAR * x + UP * 0.6, GREEN, 0.55)
        p.box((0.12, 0.8, 0.8), w + STAR * (x * 0.62) + UP * 0.4, None, GREEN * 0.9, 0.5)
    p.box((0.7, 0.6, 0.7), w + UP * 0.35 + FWD * -0.5, None, GREEN * 0.8, 0.5)
    so.box((2.6, 1.0, 1.1), w + UP * 0.5)
    for side in (1, -1):
        h = at(side * (half(66.0, 8.7) + 0.02), 8.7, 66.0)
        n = unit((side * 0.88, -0.30, -0.36))
        p.tube([h - n * 0.25, h + n * 0.05, h + n * 0.10], [0.30, 0.34, 0.26], 12, DARK * 1.5, 0.65)
        p.tube([h + n * 0.06, h + n * 0.105], 0.21, 12, DARK * 0.3, 0.2)
        chain(p, [w + STAR * side * 0.95 + UP * 0.95 + FWD * 0.2, at(side * 0.8, POOP + 0.12, 65.0), at(side * 0.95, POOP - 0.02, 65.7)], 0.05)
        p.lathe([(0.24, 0), (0.24, 0.08), (0.15, 0.09)], 10, None, at(side * 0.95, POOP, 65.75), DARK * 1.4, 0.6)
        if side > 0:
            anchor(p, h + n * 0.28 + UP * -0.35, np.stack([unit(np.cross(UP, n)), UP, n], 1), so)
    bollards(s, "bow_out", 2.3, POOP, 60.5)
    bollards(s, "bow_out", -2.3, POOP, 60.5)
    vent(s, "bow_out", 1.9, POOP, 57.2, 1.2, 0.24, 170)
    vent(s, "bow_out", -2.4, POOP, 57.6, 1.0, 0.2, 140)
    # the bracket where the bell hung, on the rail, with its bolt sheared off
    b = at(0.0, POOP, 56.15)
    for k in (-0.34, 0.34):
        p.tube([b + STAR * k, b + STAR * k + UP * 1.35], 0.05, 6, YELLOW * 0.8, 0.45)
    p.tube([b - STAR * 0.42 + UP * 1.35, b + STAR * 0.42 + UP * 1.35], 0.055, 6, YELLOW * 0.8, 0.45)
    # the name, on both sides
    for side in (1, -1):
        fs = np.linspace(61.2, 67.6, 15)
        P = np.array([[at(side * (half(f, y) + 0.018), y, f) for y in np.linspace(8.55, 9.5, 5)] for f in fs])
        u = np.linspace(0, 1, 15) if side > 0 else np.linspace(1, 0, 15)
        uv = np.stack(np.meshgrid(u, np.linspace(1, 0, 5), indexing="ij"), -1)
        s.part("bow_out", "name").sheet(P, uv, LINE, 0.3, out=(side, 0, 0))
        for f in (57.2, 58.8):
            porthole(s, "bow_out", at(side * (half(f, 8.9) + 0.01), 8.9, f), (side, 0, 0.0))
    s.spots["hawse"] = dict(at=[float(v) for v in at(-(half(66.0, 8.7) + 0.12), 8.65, 66.05)])


def link(p, a, b, side, r=0.042, colour=DARK * 1.5):
    """One link of a big chain."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a); w = np.linalg.norm(b - a)
    side = unit(np.asarray(side, float) - d * np.dot(side, d))
    mid = (a + b) / 2
    pts = []
    for t in np.linspace(0, 2 * math.pi, 8, endpoint=False):
        c, q = math.cos(t), math.sin(t)
        pts.append(mid + d * (w * 0.5 + r) * np.sign(c) * abs(c) ** 0.7 * 1.02 + side * w * 0.30 * np.sign(q) * abs(q) ** 0.8)
    p.tube(pts, r, 4, colour, 0.72, loop=True)


def chain(p, path, r=0.045, long=None):
    long = long or r * 5.2
    pts = [np.asarray(q, float) for q in path]
    d = np.concatenate([[0], np.cumsum([np.linalg.norm(b - a) for a, b in zip(pts[:-1], pts[1:])])])
    n = max(1, int(d[-1] / long))
    s = np.linspace(0, d[-1], n + 1)
    q = np.stack([np.interp(s, d, [v[k] for v in pts]) for k in range(3)], 1)
    for i in range(n):
        t = unit(q[i + 1] - q[i])
        a = unit(np.cross(t, [0.3, 0.2, 0.9])); b = np.cross(t, a)
        link(p, q[i], q[i + 1], a if i % 2 else b, r)


def anchor(p, c, m, so=None, colour=DARK * 1.5):
    """A stockless anchor. Its shank runs up (+y of m) and its flukes point up beside it."""
    q = lambda x, y, z: np.asarray(c, float) + m @ np.array([x, y, z], float)
    p.box((0.16, 1.5, 0.16), q(0, 0.35, 0), m, colour, 0.65)
    p.box((1.15, 0.26, 0.34), q(0, -0.42, 0), m, colour, 0.65)
    for k in (-1, 1):
        P = np.array([[q(k * 0.34 + w * t0, -0.36 + 1.02 * t, 0.05 + 0.18 * t) for w, t0 in ((-0.17, 1 - t * 0.8), (0, 1), (0.17, 1 - t * 0.8))] for t in np.linspace(0, 1, 4)])
        n = m @ np.array([0, 0, 0.055])
        for d in (1, -1):
            p.sheet(P + n * d, None, colour, 0.68, out=n * d)
    p.tube(ring(q(0, 1.12, 0), m[:, 0], 0.13, 8), 0.035, 5, colour, 0.65, loop=True)
    if so is not None:
        so.box((1.15, 1.7, 0.5), q(0, 0.2, 0), m)
