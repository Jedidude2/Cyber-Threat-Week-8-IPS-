"""The things Container Town is full of: boards, containers, awnings, stalls and what is on them, lanterns, signs, pots and plants.

Every function puts one thing into a Town (town_kit.py). "area" says which part of the town it belongs to. Metres, and colours as they look on a screen.
"""
import math
import random
import numpy as np
from make_meshes import SEAMS
from make_boats import CLOTH
from paint_town import HIGH, SIGNS, WIDE as SHEET
from town_kit import Part, rot, unit

rng = random.Random(77)
UP = np.array([0, 1.0, 0])
STEEL, DARK, RUSTY = (0.46, 0.49, 0.50), (0.17, 0.18, 0.20), (0.46, 0.25, 0.16)
TARPS = [(0.80, 0.26, 0.20), (0.92, 0.66, 0.18), (0.14, 0.52, 0.56), (0.24, 0.40, 0.66), (0.93, 0.88, 0.76), (0.42, 0.58, 0.30), (0.86, 0.46, 0.20), (0.72, 0.36, 0.46)]
WARM = (1.0, 0.74, 0.36)
LONG, WIDE, TALL = 12.2, 2.44, 2.6


SMALL = {"market": "market_small", "terrace": "market_small", "stacks": "stacks_small", "garden": "garden_small", "yard": "yard_small", "bridge": "bridge_small"}


def small(area):
    """Where the little things of an area go. They are only drawn while you are near."""
    return SMALL.get(area, area)


def V(*p):
    return np.array(p if len(p) > 1 else p[0], float)


def tone(c, by=0.10):
    k = rng.uniform(1 - by, 1 + by)
    return tuple(min(max(x * k, 0), 1) for x in c)


def strip(k=None):
    """One board of the wood picture, from v to v."""
    k = rng.randrange(len(SEAMS) - 1) if k is None else k % (len(SEAMS) - 1)
    return 1 - (SEAMS[k + 1] - 2) / 1024, 1 - (SEAMS[k] + 2) / 1024


def turned(way):
    """A turn about the upright axis that brings +x round to this level direction."""
    return rot("y", math.degrees(math.atan2(-way[2], way[0])))


def axes(a, b, up=UP):
    """Axes for something that runs from a to b: its length, its top and its side."""
    x = unit(V(b) - V(a))
    z = unit(np.cross(x, up)) if abs(np.dot(x, up)) < 0.98 else unit(np.cross(x, (1.0, 0, 0)))
    return np.stack([x, np.cross(z, x), z], 1)


# ---------------------------------------------------------------- timber, steel and rope

def beam(t, area, a, b, wide=0.10, high=0.10, color=(0.85, 0.8, 0.75), paint="wood", up=UP, skip="", solid=False):
    a, b = V(a), V(b)
    m = axes(a, b, up)
    size = (np.linalg.norm(b - a), high, wide)
    v = strip()[0] if paint == "wood" else rng.random()
    t.part(area, paint).box(size, (a + b) / 2, m, uv=1 / 2.6 if paint != "steel" else 1.0, color=tone(color, 0.08), uv_at=(rng.random() * 3, v), skip=skip)
    if solid:
        t.solid(area, size, (a + b) / 2, m)


def rod(t, area, path, r=0.02, sides=5, color=STEEL, paint="scuffed", caps=False):
    t.part(area, paint).tube([V(p) for p in path], r, sides, 0.6, color, caps)


def hang(a, b, sag, n=8):
    a, b = V(a), V(b)
    return [a + (b - a) * q - UP * sag * 4 * q * (1 - q) for q in np.linspace(0, 1, n + 1)]


def rope(t, area, a, b, sag=0.0, r=0.012, color=(0.62, 0.50, 0.34), n=8):
    pts = hang(a, b, sag, n if sag else 1)
    t.part(area, "scuffed").tube(pts, r, 3, 2.0, color, False)
    return pts


def planks(t, area, x0, x1, z0, z1, y, along="x", wide=0.27, color=(1, 1, 1), seg=1.7, rough=0.006, thick=0.07, edge=True, gaps=0.012, wear=0.16):
    """A floor of boards. Only their tops, with something dark under the gaps, and a board round the edge."""
    p = t.part(area, "wood")
    A0, A1, B0, B1 = (x0, x1, z0, z1) if along == "x" else (z0, z1, x0, x1)
    n = max(1, round((B1 - B0) / wide))
    w = (B1 - B0) / n
    at = (lambda a, b, h: (a, h, b)) if along == "x" else (lambda a, b, h: (b, h, a))
    for i in range(n):
        b0, b1 = B0 + i * w + gaps / 2, B0 + (i + 1) * w - gaps / 2
        a = A0
        while a < A1 - 1e-4:
            ln = min(rng.uniform(2.6, 4.6), A1 - a)
            if A1 - a - ln < 0.7:
                ln = A1 - a
            v0, v1 = strip()
            c = tone(color, wear)
            lift = rng.uniform(-rough, rough)
            lean = rng.uniform(-rough, rough)
            u0 = rng.random() * 4
            k = max(1, round(ln / seg))
            for j in range(k):
                q0, q1 = a + ln * j / k, a + ln * (j + 1) / k - (0.008 if j == k - 1 else 0)
                pts = [at(q0, b0, y + lift - lean), at(q1, b0, y + lift - lean), at(q1, b1, y + lift + lean), at(q0, b1, y + lift + lean)]
                uv = [(u0 + (q0 - a) / 2.6, v0), (u0 + (q1 - a) / 2.6, v0), (u0 + (q1 - a) / 2.6, v1), (u0 + (q0 - a) / 2.6, v1)]
                if along == "x":
                    pts, uv = pts[::-1], uv[::-1]
                p.quad(*pts, uv=uv, color=c)
            a += ln
    t.part(area, "scuffed").quad((x0, y - 0.05, z1), (x1, y - 0.05, z1), (x1, y - 0.05, z0), (x0, y - 0.05, z0), color=(0.10, 0.08, 0.07))
    if edge:
        for a, b in (((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x1, z1), (x0, z1)), ((x0, z1), (x0, z0))):
            beam(t, area, (a[0], y - 0.09, a[1]), (b[0], y - 0.09, b[1]), 0.06, 0.17, tone((0.80, 0.74, 0.68)))


def plate(t, area, a, b, c, d, color, age=0.22, ridged=False, cell=2.6, uv_at=(0, 0)):
    """A flat sheet of steel, cut up so that light can change across it. Corners against the clock, seen from its front."""
    a, b, c, d = V(a), V(b), V(c), V(d)
    p = t.part(area, "steel").look(age=age, flat=0.0 if ridged else 1.0)
    nu = max(1, math.ceil(max(np.linalg.norm(b - a), np.linalg.norm(c - d)) / cell - 0.1))
    nv = max(1, math.ceil(max(np.linalg.norm(d - a), np.linalg.norm(c - b)) / cell - 0.1))
    lu, lv = np.linalg.norm(b - a), np.linalg.norm(d - a)
    P = [[(1 - u) * (1 - w) * a + u * (1 - w) * b + u * w * c + (1 - u) * w * d for w in np.linspace(0, 1, nv + 1)] for u in np.linspace(0, 1, nu + 1)]
    uv = np.array([[(uv_at[0] + lu * i / nu, uv_at[1] + lv * j / nv) for j in range(nv + 1)] for i in range(nu + 1)])
    p.grid(np.array(P), uv, color)
    p.look(age=0.22, flat=1.0)


def bar(t, area, size, at, color, m=None, age=0.25, skip="", ridged=False):
    """A box of painted steel."""
    p = t.part(area, "steel").look(age=age, flat=0.0 if ridged else 1.0)
    p.box(size, at, m, 1.0, color, (rng.random() * 4, rng.random() * 4), skip)
    p.look(age=0.22, flat=1.0)


# ---------------------------------------------------------------- containers

def container(t, area, x, y, z, color, long=LONG, m=None, skip="", age=None, doors=1, logo=None, solid=True, roof=True, dark=1.0, deep=WIDE, frame=True):
    """A closed container. x and z are the middle of its floor. skip: sides nobody sees, such as "-z". doors: the end they are at, 1, -1 or 0."""
    m = np.eye(3) if m is None else m
    o = V(x, y, z)
    c = tuple(q * dark for q in tone(color, 0.06))
    age = rng.uniform(0.08, 0.24) if age is None else age
    L2, W2, H = long / 2, deep / 2, TALL - 0.015
    put = lambda *p: o + m @ V(*p)
    f, i = 0.13, 0.045   # the frame, and how far the sheets sit behind it
    seed = (rng.random() * 30, rng.random() * 30)
    if "+z" not in skip:
        plate(t, area, put(-L2 + f, 0.14, W2 - i), put(L2 - f, 0.14, W2 - i), put(L2 - f, H - 0.1, W2 - i), put(-L2 + f, H - 0.1, W2 - i), c, age, True, 3.1, seed)
    if "-z" not in skip:
        plate(t, area, put(L2 - f, 0.14, -W2 + i), put(-L2 + f, 0.14, -W2 + i), put(-L2 + f, H - 0.1, -W2 + i), put(L2 - f, H - 0.1, -W2 + i), c, age, True, 3.1, seed)
    for s in (1, -1):
        if ("+x" if s > 0 else "-x") in skip:
            continue
        a, b = put(s * (L2 - i), 0.1, s * (W2 - f)), put(s * (L2 - i), 0.1, -s * (W2 - f))
        up = m @ V(0, H - 0.2, 0)
        plate(t, area, a, b, b + up, a + up, c, age, doors != s, 1.4, seed)
        if doors == s:
            for k in (-0.78, -0.36, 0.36, 0.78):
                rod(t, area, [put(s * (L2 + 0.02), 0.14, k * W2 * 0.92), put(s * (L2 + 0.02), H - 0.14, k * W2 * 0.92)], 0.022, 4, tone(STEEL))
            for k in (-0.57, 0.57):
                bar(t, area, (0.03, 0.05, 0.5), put(s * (L2 + 0.03), 1.05, k * W2 * 0.92), STEEL, m)
            bar(t, area, (0.03, H - 0.3, 0.03), put(s * (L2 - 0.02), H / 2, 0), DARK, m)
    if roof:
        plate(t, area, put(-L2 + 0.05, H - 0.03, W2 - 0.05), put(L2 - 0.05, H - 0.03, W2 - 0.05), put(L2 - 0.05, H - 0.03, -W2 + 0.05), put(-L2 + 0.05, H - 0.03, -W2 + 0.05), tuple(q * 0.9 for q in c), min(age + 0.10, 0.5), False, 3.1, seed)
    if frame:
        d = tuple(q * 0.86 for q in c)
        for sx in (-1, 1):
            for sz in (-1, 1):
                if ("+z" if sz > 0 else "-z") in skip and ("+x" if sx > 0 else "-x") in skip:
                    continue
                bar(t, area, (0.16, H, 0.16), put(sx * (L2 - 0.08), H / 2, sz * (W2 - 0.08)), d, m, age, "-y")
        for sz in (-1, 1):
            if ("+z" if sz > 0 else "-z") in skip:
                continue
            bar(t, area, (long - 0.3, 0.10, 0.09), put(0, H - 0.05, sz * (W2 - 0.045)), d, m, age, "+x-x")
            bar(t, area, (long - 0.3, 0.15, 0.09), put(0, 0.075, sz * (W2 - 0.045)), d, m, age + 0.1, "+x-x-y")
        for sx in (-1, 1):
            if ("+x" if sx > 0 else "-x") in skip:
                continue
            for y0, hi in ((H - 0.06, 0.12), (0.075, 0.15)):
                bar(t, area, (0.09, hi, deep - 0.3), put(sx * (L2 - 0.045), y0, 0), d, m, age, "+z-z")
    if logo and logo in SIGNS:
        s = -1 if "+z" in skip else 1
        x0, y0, x1, y1 = SIGNS[logo]
        h = 1.05
        sign(t, area, logo, put(-s * L2 * 0.30, H * 0.56, s * (W2 - i + 0.012)), m @ V(s, 0, 0), UP if m is None else m @ UP, h * (x1 - x0) / (y1 - y0), h, back=0, color=(0.92, 0.92, 0.92))
    if solid:
        t.solid(area, (long, TALL, deep), put(0, TALL / 2, 0), None if np.allclose(m, np.eye(3)) else m)


def panel(t, area, a, b, y0, y1, holes, color, age=0.24, thick=0.06, inside=None, ridged=True):
    """A container's side with holes in it, from a to b, each (x, z). You see its front when a is on your left. Another sheet is its back."""
    a, b = V(*a), V(*b)
    long = np.linalg.norm(b - a)
    way = (b - a) / long
    out = V(-way[1], way[0]) * -1
    cuts = sorted({0.0, long, *[h[0] for h in holes], *[h[1] for h in holes]})
    at = lambda s, h, o: V(a[0] + way[0] * s + out[0] * o, y0 + h, a[1] + way[1] * s + out[1] * o)
    H = y1 - y0
    for s0, s1 in zip(cuts[:-1], cuts[1:]):
        if s1 - s0 < 1e-4:
            continue
        rows = [(0.0, H)]
        for h in holes:
            if h[0] < (s0 + s1) / 2 < h[1]:
                rows = [r for lo, hi in rows for r in ((lo, min(hi, h[2])), (max(lo, h[3]), hi)) if r[1] - r[0] > 1e-3]
        for lo, hi in rows:
            plate(t, area, at(s0, lo, thick / 2), at(s1, lo, thick / 2), at(s1, hi, thick / 2), at(s0, hi, thick / 2), color, age, ridged, 1.6, (s0, lo))
            plate(t, area, at(s1, lo, -thick / 2), at(s0, lo, -thick / 2), at(s0, hi, -thick / 2), at(s1, hi, -thick / 2), inside or tuple(q * 0.8 + 0.12 for q in color), 0.02, ridged, 1.6, (s0, lo))
    m = turned((way[0], 0, way[1]))
    for h in holes:   # a frame round every hole
        c = tuple(q * 0.75 for q in color)
        w, tall = h[1] - h[0], h[3] - h[2]
        for s in (h[0], h[1]):
            bar(t, area, (0.07, tall + 0.07, 0.12), at(s, h[2] + tall / 2, 0), c, m)
        bar(t, area, (w + 0.14, 0.07, 0.12), at((h[0] + h[1]) / 2, h[3] + 0.0, 0), c, m)
        if h[2] > 0.2:
            bar(t, area, (w + 0.24, 0.06, 0.22), at((h[0] + h[1]) / 2, h[2] - 0.02, 0.05), c, m)


# ---------------------------------------------------------------- cloth

def awning(t, area, a, b, out, drop, colors, deep=1.8, sag=0.10, strips=None, posts=0.0, fringe=True, shade=True):
    """Striped cloth from the line a to b, sloping down and out. posts: how high the poles in front are, if there are any."""
    a, b, out = V(a), V(b), unit(V(out))
    long = np.linalg.norm(b - a)
    n = strips or max(3, round(long / 0.55))
    n += (n % 2 == 0) * (len(colors) == 2)
    p = t.part(area, "fabric")
    k = a + (b - a) / 2 + out * deep / 2 - UP * drop / 2
    long_way = unit(b - a)
    lean = unit(out * deep - UP * drop)
    if shade and not area.startswith("grow_"):
        t.shade((long, 0.02, math.hypot(deep, drop)), k, np.stack([long_way, np.cross(lean, long_way), lean], 1))
    def at(s, q):
        belly = sag * (4 * q * (1 - q) * 0.8 + 0.5 * math.sin(math.pi * s) * q)
        return a + (b - a) * s + out * deep * q - UP * (drop * q + belly)
    for i in range(n):
        c = tone(colors[i % len(colors)], 0.05)
        P = [[at((i + j) / n, q) for q in (0, 0.35, 0.7, 1.0)] for j in (0, 1)]
        uv = [[((i + j) * long / n * 0.7, q * deep * 0.7) for q in (0, 0.35, 0.7, 1.0)] for j in (0, 1)]
        p.grid(P, np.array(uv), c, both=True, up=UP)
        if fringe:
            e0, e1 = at(i / n, 1.0), at((i + 1) / n, 1.0)
            mid = (e0 + e1) / 2 - UP * 0.24
            q0, q1 = e0 - UP * 0.10, e1 - UP * 0.10
            for f in ([e0, q0, q1, e1], [e1, q1, q0, e0]):
                p.quad(*f, uv=((0, 0.2), (0, 0), (0.4, 0), (0.4, 0.2)), color=c)
            for f in ([q0, mid, q1, q1], [q1, mid, q0, q0]):
                p.quad(*f, uv=((0, 0.2), (0.2, 0), (0.4, 0.2), (0.4, 0.2)), color=c)
    if posts:
        for s in (0.02, 0.98):
            e = at(s, 0.98)
            beam(t, area, (e[0], e[1] - posts, e[2]), e + UP * 0.02, 0.07, 0.07)
        e0, e1 = at(0, 0.98), at(1, 0.98)
        beam(t, area, e0 - UP * 0.02, e1 - UP * 0.02, 0.05, 0.05)


def tarp(t, area, corners, color, sag=0.25, n=5, shade=True):
    """A sheet tied by its four corners."""
    a, b, c, d = (V(q) for q in corners)
    P = [[(1 - u) * (1 - w) * a + u * (1 - w) * b + u * w * c + (1 - u) * w * d - UP * sag * 16 * u * (1 - u) * w * (1 - w) for w in np.linspace(0, 1, n + 1)] for u in np.linspace(0, 1, n + 1)]
    t.part(area, "fabric").grid(np.array(P), None, color, both=True, up=UP)
    if shade and not area.startswith("grow_"):
        P = [[P[i][j] for j in (0, n // 2, n)] for i in (0, n // 2, n)]
        t.part("shade", "shade").grid(np.array(P), None, color, both=True, up=UP)


def hung(t, area, name, line, where, wide, high):
    """One piece of washing on a line of points."""
    line = [V(q) for q in line]
    far = np.concatenate([[0], np.cumsum([np.linalg.norm(q - p) for p, q in zip(line, line[1:])])])
    at = lambda d: V(*[np.interp(np.clip(d, 0, far[-1]), far, [q[k] for q in line]) for k in range(3)])
    a, b = at(where * far[-1] - wide / 2), at(where * far[-1] + wide / 2)
    x0, y0, x1, y1 = CLOTH[name]
    x0, y0, x1, y1 = (x0 + 1.5) / 1024, 1 - (y0 + 1.5) / 1024, (x1 - 1.5) / 1024, 1 - (y1 - 1.5) / 1024
    cols, rows = 3, 1 if name == "flags" else 4
    P = np.array([[a + (b - a) * i / cols - UP * high * j / rows for j in range(rows + 1)] for i in range(cols + 1)])
    uv = np.array([[(x0 + (x1 - x0) * i / cols, 1 - (y0 + (y1 - y0) * j / rows)) for j in range(rows + 1)] for i in range(cols + 1)])
    uv[..., 1] = 1 - uv[..., 1]
    shade = np.array([[(j / rows, i / cols, 1.0) for j in range(rows + 1)] for i in range(cols + 1)])
    t.part(area, "cloth").grid(P, uv, shade)


WASHING = {"shirt_red": (0.72, 0.76), "shirt_blue": (0.72, 0.76), "johns": (0.50, 1.0), "towel": (1.1, 0.9), "sock_a": (0.22, 0.42), "sock_b": (0.22, 0.42), "quilt": (1.5, 1.5), "dress": (0.62, 1.1)}


def washing(t, area, a, b, sag=0.25, names=None, count=5):
    pts = rope(t, area, a, b, sag, 0.008, (0.8, 0.8, 0.75), 10)
    names = names or [rng.choice(list(WASHING)) for _ in range(count)]
    long = np.linalg.norm(V(b) - V(a))
    need = sum(WASHING[n][0] for n in names)
    free = max(long - need, 0.2) / (len(names) + 1)
    x = free
    for n in names:
        w, h = WASHING[n]
        hung(t, area, n, pts, (x + w / 2) / long, w, h)
        x += w + free


def bunting(t, area, a, b, sag=0.5):
    pts = rope(t, area, a, b, sag, 0.008, (0.8, 0.8, 0.75), 12)
    long = sum(np.linalg.norm(q - p) for p, q in zip(pts, pts[1:]))
    n = max(1, round(long / 1.6))
    for i in range(n):
        hung(t, area, "flags", pts, (i + 0.5) / n, long / n, 0.42)


# ---------------------------------------------------------------- light

def lantern(t, area, at, color=WARM, r=0.11, strong=0.75, reach=7.5, cord=0.0, cage=True, always=False):
    """A lantern. "at" is its middle. cord: how far above it is hung from."""
    at = V(at)
    p = t.part(area, "lamp").look(flat=0.0 if always else 1.0)
    p.lathe([(r * 0.55, -r * 1.1), (r, -r * 0.5), (r, r * 0.5), (r * 0.55, r * 1.1)], 7 if r < 0.25 else 10, None, at, color, caps=not cage)
    p.look(flat=1.0)
    if cage:
        q = t.part(small(area) if r < 0.25 else area, "scuffed")
        q.lathe([(0.01, -r * 1.22), (r * 0.75, -r * 1.05)], 6, None, at, DARK, caps=False)
        q.lathe([(r * 1.25, r * 0.95), (0.01, r * 1.55)], 6, None, at, DARK, caps=False)
    if cord:
        rod(t, small(area), [at + UP * r * 1.4, at + UP * cord], 0.007, 3, DARK)
    if strong:
        lamps_of(t, area).append((at, strong, reach))


def lamps_of(t, area):
    return t.own.setdefault(area, []) if area.startswith("grow_") else t.lamps


def bulbs(t, area, a, b, sag=0.5, n=None, colors=(WARM,), strong=0.16, r=0.042, always=False):
    """A string of bulbs. Every second one is reckoned with for the light on the walls."""
    a, b = V(a), V(b)
    n = n or max(3, round(np.linalg.norm(b - a) / 0.75))
    pts = hang(a, b, sag, n)
    rod(t, small(area), pts[::2] + ([pts[-1]] if n % 2 else []), 0.008, 3, DARK)
    p = t.part(area, "lamp").look(flat=0.0 if always else 1.0)
    for i, q in enumerate(pts[1:-1]):
        o = q - UP * r * 1.5
        p.lathe([(0.003, -r * 1.3), (r, 0.0), (0.003, r * 1.5)], 4, None, o, colors[i % len(colors)], caps=False)
        if i % 3 == 1 and strong:
            lamps_of(t, area).append((o, strong * 2.2, 5.0))
    p.look(flat=1.0)


def flood(t, area, at, way, color=(1.0, 0.86, 0.60), strong=1.2, reach=11.0):
    """A lamp on a bracket that looks down."""
    at, way = V(at), unit(V(way))
    m = axes(at, at + way)
    bar(t, area, (0.18, 0.22, 0.34), at - way * 0.10, DARK, m)
    t.part(area, "lamp").box((0.03, 0.17, 0.29), at + way * 0.02, m, color=color)
    t.lamps.append((at + way * 0.12, strong, reach))


# ---------------------------------------------------------------- pictures

def sign(t, area, name, at, right, up=UP, w=None, h=None, back=0.03, color=(1, 1, 1), glow=0.0, both=False):
    """Something from the sheet of signs. "at" is its middle. back: how thick the board behind it is."""
    x0, y0, x1, y1 = SIGNS[name]
    if h is None and w is None:
        h = (y1 - y0) / 200
    w = h * (x1 - x0) / (y1 - y0) if w is None else w
    h = w * (y1 - y0) / (x1 - x0) if h is None else h
    at, r, u = V(at), unit(V(right)), unit(V(up))
    n = np.cross(r, u)
    uv = [((x0 + 1) / SHEET, 1 - (1 - (y1 - 1) / HIGH)), ((x1 - 1) / SHEET, (y1 - 1) / HIGH), ((x1 - 1) / SHEET, (y0 + 1) / HIGH), ((x0 + 1) / SHEET, (y0 + 1) / HIGH)]
    p = t.part(area, "signs").look(glow=glow)
    for s in ((1, -1) if both else (1,)):
        o = at + n * s * (back / 2 + 0.003)
        q = r * s
        p.quad(o - q * w / 2 - u * h / 2, o + q * w / 2 - u * h / 2, o + q * w / 2 + u * h / 2, o - q * w / 2 + u * h / 2, uv, color)
    p.look(glow=0.0)
    if back:
        t.part(area, "wood").box((w + 0.03, h + 0.03, back), at, np.stack([r, u, n], 1), 1 / 2.6, (0.72, 0.68, 0.62))


def window(t, area, at, right, kind="a", w=1.28, h=0.96, glow=0.8):
    sign(t, area, "win_" + kind, at, right, UP, w, h, 0, glow=glow)


def solar(t, area, at, turn=0.0, tilt=32.0, w=1.6, h=1.0):
    m = rot("y", turn) @ rot("x", tilt - 90)
    at = V(at)
    n = m @ V(0, 0, 1)
    sign(t, area, "solar", at, m @ V(1, 0, 0), m @ V(0, 1, 0), w, h, 0)
    bar(t, area, (w + 0.05, h + 0.05, 0.05), at - n * 0.03, (0.7, 0.72, 0.74), m, 0.1)
    for s in (-1, 1):
        a = at + m @ V(s * w * 0.4, h * 0.35, -0.04)
        rod(t, area, [a, (a[0], at[1] - h * 0.5 * math.sin(math.radians(tilt)) - 0.05, a[2])], 0.02, 4)


# ---------------------------------------------------------------- goods and gear

def crate(t, area, at, size=(0.8, 0.5, 0.6), turn=0.0, color=(0.95, 0.85, 0.72), top=None, solid=False, slats=True, fill=0.86):
    """A box of slats. top: what is in it, one of the heaps on the sheet, or a colour."""
    area = small(area)
    at, m = V(at), rot("y", turn)
    w, h, d = size
    p = t.part(area, "wood")
    n = max(2, round(h / 0.17))
    c = tone(color, 0.12)
    for i in range(n):
        y = h * (i + 0.5) / n
        v = strip()[0]
        for s in (-1, 1):
            hid = "" if top is not None and i == n - 1 else ("-z" if s > 0 else "+z")
            p.box((w, h / n - 0.018, 0.022), at + m @ V(0, y, s * (d / 2 - 0.011)), m, 1 / 2.6, tone(c, 0.08), (rng.random() * 3, v), "+x-x-y" + hid)
            hid = "" if top is not None and i == n - 1 else ("-x" if s > 0 else "+x")
            p.box((0.022, h / n - 0.018, d - 0.044), at + m @ V(s * (w / 2 - 0.011), y, 0), m, 1 / 2.6, tone(c, 0.08), (rng.random() * 3, v), "+z-z-y" + hid)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((0.05, h + 0.01, 0.05), at + m @ V(sx * (w / 2 - 0.045), h / 2, sz * (d / 2 - 0.045)), m, 1 / 2.6, tuple(q * 0.85 for q in c))
    if top is None:
        v0, v1 = strip()
        k = max(2, round(d / 0.2))
        for i in range(k):
            v0 = strip()[0]
            p.box((w + 0.02, 0.022, d / k - 0.014), at + m @ V(0, h + 0.008, (i + 0.5) * d / k - d / 2), m, 1 / 2.6, tone(c, 0.12), (rng.random() * 3, v0), "-y")
    else:
        pile(t, area, at + V(0, h * fill, 0), w - 0.06, d - 0.06, m, top, 0.10)
    if solid:
        t.solid(area.replace("_small", ""), size, at + V(0, h / 2, 0), m)


def pile(t, area, at, w, d, m, what, high=0.12):
    """The top of a heap: a low hill with a picture of goods on it."""
    area = small(area)
    x0, y0, x1, y1 = SIGNS[what]
    k = 0.96 * (x1 - x0)
    ox, oy = x0 + 2 + rng.random() * (x1 - x0) * 0.02, y0 + 2
    n = 4
    P, uv = [], []
    s = min(1.0, max(w, d) / 0.9)
    for i in range(n + 1):
        a, b = [], []
        for j in range(n + 1):
            u, q = i / n - 0.5, j / n - 0.5
            y = high * (1 - 4 * u * u) * (1 - 4 * q * q) + (0.02 * rng.uniform(-1, 1) if 0 < i < n and 0 < j < n else 0)
            a.append(V(at) + m @ V(u * w, y, q * d))
            b.append(((ox + k * s * w / max(w, d) * i / n) / SHEET, (oy + k * s * d / max(w, d) * j / n) / HIGH))
        P.append(a); uv.append(b)
    t.part(area, "signs").grid(np.array(P), np.array(uv), (1, 1, 1), up=UP)
    top = lambda u, q: V(at) + m @ V(u * w, high * (1 - 4 * u * u) * (1 - 4 * q * q), q * d)
    for i in range(max(4, round(w * d * 24))):
        u, q = rng.uniform(-0.36, 0.36), rng.uniform(-0.36, 0.36)
        morsel(t, area, top(u, q), what)


def morsel(t, area, at, what):
    """One tomato, cabbage, shell or fish, lying on top of the others."""
    area = small(area)
    p = t.part(area, "scuffed")
    a = rng.uniform(0, 360)
    if what == "heap_fish":
        c = tone(rng.choice([(0.56, 0.68, 0.74), (0.82, 0.38, 0.28), (0.88, 0.66, 0.28), (0.66, 0.72, 0.60)]), 0.1)
        m = rot("y", a) @ rot("z", 90 + rng.uniform(-8, 8)) @ np.diag([1.0, 1.0, 0.55])
        p.lathe([(0.055, -0.19), (0.012, -0.12), (0.052, 0.02), (0.040, 0.12), (0.004, 0.18)], 5, m, at + UP * 0.025, c, 1.0, False)
        return
    if what == "heap_shell":
        c, r = tone(rng.choice([(0.92, 0.82, 0.70), (0.82, 0.52, 0.42), (0.94, 0.92, 0.84), (0.62, 0.48, 0.44)]), 0.1), rng.uniform(0.04, 0.065)
        p.lathe([(r, -r * 0.2), (r * 0.7, r * 0.45), (0.003, r * 0.8)], 6, rot("y", a) @ rot("x", rng.uniform(-30, 30)), at + UP * r * 0.2, c, 1.0, False)
        return
    fruit = what == "heap_fruit"
    c = tone(rng.choice([(0.90, 0.56, 0.18), (0.84, 0.28, 0.18), (0.95, 0.78, 0.28), (0.68, 0.72, 0.28)] if fruit else [(0.40, 0.60, 0.28), (0.54, 0.70, 0.34), (0.30, 0.50, 0.24), (0.80, 0.34, 0.24), (0.90, 0.90, 0.80)]), 0.1)
    r = rng.uniform(0.042, 0.055) if fruit else rng.uniform(0.055, 0.085)
    p.lathe([(r * 0.92, -r * 0.35), (r, r * 0.1), (r * 0.72, r * 0.72), (0.003, r)], 6, rot("y", a), at + UP * r * 0.35, c, 1.0, False)


def barrel(t, area, at, color=(0.20, 0.42, 0.60), r=0.29, h=0.88, lying=None, solid=False, top=True, sides=12):
    """A drum. lying: the way it points if it is on its side."""
    area = small(area)
    at = V(at)
    if lying is None:
        m, o = np.eye(3), at
    else:
        m = axes(at, at + V(lying))
        m = np.stack([m[:, 1], m[:, 0], -m[:, 2]], 1)
        o = at + UP * r - m[:, 1] * h / 2
    c = tone(color, 0.06)
    p = t.part(area, "steel").look(age=rng.uniform(0.15, 0.42))
    for a, b in ((0, 0.32), (0.32, 0.64), (0.64, 1.0)):
        p.lathe([(r * 0.985, h * a + 0.012), (r * 0.985, h * b - 0.012)], sides, m, o, c, caps=False)
        p.lathe([(r * 1.02, h * b - 0.016), (r * 1.02, h * b)], sides, m, o, tuple(q * 0.8 for q in c), caps=False)
    if top:
        p.lathe([(r * 0.96, h - 0.02), (0.02, h - 0.02)], sides, m, o, tuple(q * 0.9 for q in c), caps=False)
        if lying is not None:
            p.lathe([(0.02, 0.01), (r * 0.98, 0.01)], sides, m, o, tuple(q * 0.9 for q in c), caps=False)
    p.look(age=0.22)
    if solid:
        t.solid(area.replace("_small", ""), (r * 1.8, h, r * 1.8) if lying is None else (r * 1.8, r * 1.8, h), at + UP * (h / 2 if lying is None else r), None if lying is None else turned(np.cross(V(lying), UP)))


def drum(t, area, at, color, long=1.1, way="x", r=0.29):
    """A drum that floats under the boards. Plain, because there are so many."""
    m = {"x": rot("z", 90), "z": rot("x", 90)}[way]
    p = t.part(area, "steel").look(age=rng.uniform(0.2, 0.45))
    p.lathe([(0.02, -long / 2), (r, -long / 2), (r, long / 2), (0.02, long / 2)], 8, m, at, tone(color, 0.06), caps=False)
    p.look(age=0.22)


def tub(t, area, at, r=0.34, h=0.42, color=(0.26, 0.46, 0.62), top="heap_fish", fill=0.84, solid=False):
    """A round tub of something."""
    area = small(area)
    at = V(at)
    p = t.part(area, "scuffed")
    c = tone(color, 0.08)
    p.lathe([(r * 0.82, 0), (r * 0.98, h - 0.05), (r * 1.06, h - 0.05), (r * 1.06, h), (r * 0.95, h), (r * 0.93, h * fill)], 11, None, at, c, 0.6, False)
    if top in SIGNS:
        x0, y0, x1, y1 = SIGNS[top]
        ang = np.linspace(0, 2 * math.pi, 12)[:-1]
        cx, cy, k = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) * 0.46
        P = [at + V(0, h * fill + 0.07, 0)] + [at + V(math.cos(a) * r * 0.94, h * fill, math.sin(a) * r * 0.94) for a in ang]
        uv = [(cx / SHEET, cy / HIGH)] + [((cx + k * math.cos(a)) / SHEET, (cy + k * math.sin(a)) / HIGH) for a in ang]
        f = [(0, i + 1, (i + 1) % 11 + 1) for i in range(11)]
        t.part(area, "signs").add(P, UP, uv, f, (1, 1, 1))
    elif top is not None:
        p.lathe([(r * 0.94, h * fill), (0.01, h * fill + 0.02)], 11, None, at, top, 0.6, False)
    if solid:
        t.solid(area.replace("_small", ""), (r * 1.8, h, r * 1.8), at + UP * h / 2)


def sack(t, area, at, size=0.42, color=(0.76, 0.66, 0.48), turn=0.0, open_with=None):
    area = small(area)
    at, m = V(at), rot("y", turn)
    p = Part()
    prof = [(0.40, 0.0), (0.52, 0.14), (0.54, 0.50), (0.40, 0.86), (0.20, 0.98), (0.30, 1.14)] if open_with is None else [(0.40, 0.0), (0.54, 0.16), (0.54, 0.62), (0.46, 0.84), (0.52, 0.90), (0.40, 0.86)]
    p.lathe([(r * size, y * size * 1.25) for r, y in prof], 8, None, (0, 0, 0), tone(color, 0.10), 0.7, open_with is None)
    t.part(area, "fabric").merge(p, m @ np.diag([1.0, 1.0, 0.8]), at)
    if open_with:
        t.part(area, "scuffed").lathe([(size * 0.42, size * 1.04), (0.01, size * 1.22)], 8, m @ np.diag([1.0, 1.0, 0.8]), at, open_with, 1.0, False)


def tyre(t, area, at, axis="z", r=0.42, color=(0.12, 0.12, 0.13)):
    area = small(area)
    w = 0.30 * r
    prof = [(r * 0.55, -w * 0.80), (r * 0.94, -w * 0.88), (r, 0.0), (r * 0.94, w * 0.88), (r * 0.55, w * 0.80)]
    m = {"x": rot("z", 90), "y": np.eye(3), "z": rot("x", 90)}[axis]
    t.part(area, "scuffed").lathe(prof, 11, m, at, color, 0.8, False)


def plant(t, area, at, size=0.4, pot=(0.74, 0.38, 0.24), leaf=(0.30, 0.54, 0.22), leaves=10, kind="bush", flowers=None):
    """A pot plant. kind: bush, tall or trailing."""
    area = small(area)
    at = V(at)
    s = size
    p = t.part(area, "scuffed")
    if pot is not None:
        p.lathe([(s * 0.30, 0), (s * 0.44, s * 0.66), (s * 0.50, s * 0.68), (s * 0.48, s * 0.82)], 7, None, at, tone(pot), 0.8, False)
        p.lathe([(s * 0.46, s * 0.74), (0.01, s * 0.76)], 7, None, at, (0.24, 0.17, 0.12), 0.8, False)
    top = at + UP * (s * 0.76 if pot is not None else 0)
    for i in range(leaves):
        a, q = i * 2.4 + rng.random(), rng.uniform(0.5, 1.0)
        d = V(math.cos(a), 0, math.sin(a))
        side = V(-d[2], 0, d[0]) * s * (0.20 if kind != "tall" else 0.12)
        if kind == "tall":
            mid, tip = top + d * s * q * 0.45 + UP * s * 1.9 * q, top + d * s * q * 1.3 + UP * s * (2.5 * q - 0.5)
        elif kind == "trailing":
            mid, tip = top + d * s * q * 0.75 + UP * s * 0.35, top + d * s * q * 0.95 - UP * s * 1.5 * q
        else:
            mid, tip = top + d * s * q * 0.60 + UP * s * (1.15 - q * 0.45), top + d * s * q * 1.25 + UP * s * (1.15 - q * 0.8)
        c = tone(leaf, 0.25)
        for f in ([top, mid + side, tip, mid - side], [top, mid - side, tip, mid + side]):
            p.quad(*f, uv=((0, 0), (0.1, 0), (0.1, 0.1), (0, 0.1)), color=c)
        if flowers and i % 2 == 0:
            p.lathe([(0.005, -0.03), (s * 0.13, 0.02), (0.005, 0.05)], 5, None, tip, tone(flowers, 0.1), 1.0, False)


def cat(t, area, at, turn=0.0, color=((0.90, 0.50, 0.20), (0.70, 0.34, 0.12), (0.98, 0.90, 0.80))):
    """Asleep, in a loaf."""
    area = small(area)
    from make_boats import cat as shape
    from meshkit import Mesh

    class Kit(dict):
        def __missing__(self, k):
            self[k] = Mesh()
            return self[k]
    b = Kit()
    shape(b, (0, 0, 0), 0)
    p = Part()
    for m in b.values():
        smooth(p, m, 60)
    t.part(area, "scuffed").merge(p, rot("y", turn), at)


def smooth(p, m, limit=40.0):
    """Takes over a mesh from meshkit.py, with soft edges where it bends less than this."""
    P = np.array(m.v, float)
    key = {}
    group = [key.setdefault(tuple(np.round(q, 4)), len(key)) for q in P]
    faces, normals = [], []
    for f in m.f:
        q = P[list(f)]
        n = sum((np.cross(q[i], q[(i + 1) % len(f)]) for i in range(len(f))), np.zeros(3))
        faces.append(f); normals.append(n)
    around = {}
    for i, f in enumerate(faces):
        for k in f:
            around.setdefault(group[k], []).append(i)
    unitn = [unit(n) for n in normals]
    lim = math.cos(math.radians(limit))
    v, nn, uv, col, tri = [], [], [], [], []
    for i, f in enumerate(faces):
        k0 = len(v)
        for j, k in enumerate(f):
            n = sum((normals[o] for o in around[group[k]] if np.dot(unitn[o], unitn[i]) >= lim), np.zeros(3))
            v.append(P[k]); nn.append(unit(n)); uv.append(m.t[i][j]); col.append(m.c[k])
        for j in range(1, len(f) - 1):
            tri.append((k0, k0 + j + 1, k0 + j))
    p.add(v, nn, uv, tri, np.clip(col, 0, 1))


def stool(t, area, at, h=0.46, color=(0.80, 0.42, 0.26)):
    area = small(area)
    at = V(at)
    t.part(area, "wood").lathe([(0.17, h - 0.04), (0.18, h)], 8, None, at, color, 1 / 2.6)
    for i in range(4):
        a = i * math.pi / 2 + 0.6
        rod(t, area, [at + V(math.cos(a) * 0.11, h - 0.03, math.sin(a) * 0.11), at + V(math.cos(a) * 0.17, 0, math.sin(a) * 0.17)], 0.017, 4, (0.45, 0.32, 0.22))


def table(t, area, at, size=(1.2, 0.74, 0.7), turn=0.0, color=(0.92, 0.84, 0.74), solid=True, cloth=None):
    at, m = V(at), rot("y", turn)
    w, h, d = size
    n = max(2, round(d / 0.2))
    for i in range(n):
        t.part(area, "wood").box((w, 0.035, d / n - 0.008), at + m @ V(0, h - 0.018, (i + 0.5) * d / n - d / 2), m, 1 / 2.6, tone(color, 0.1), (rng.random() * 3, strip()[0]))
    for sx in (-1, 1):
        for sz in (-1, 1):
            t.part(area, "wood").box((0.06, h - 0.03, 0.06), at + m @ V(sx * (w / 2 - 0.07), (h - 0.03) / 2, sz * (d / 2 - 0.07)), m, 1 / 2.6, tuple(q * 0.8 for q in color))
    if cloth:
        P = [[at + m @ V(sx * (w / 2 + 0.02) * a, h + 0.006 - (0.22 if b == 2 else 0) - (0.0 if b else 0), (d / 2 + 0.02) * (1 if b == 2 else [-1, 1][b])) for b in range(3)] for sx, a in ((-1, 1), (1, 1))]
        t.part(area, "fabric").grid(np.array(P), None, cloth, both=True, up=UP)
    if solid:
        t.solid(area, size, at + UP * h / 2, m)


def netting(t, area, corners, n=9, k=5, r=0.006, color=(0.12, 0.34, 0.30), sag=0.2, floats=False):
    """A fishing net hung up: thin lines both ways."""
    area = small(area)
    a, b, c, d = (V(q) for q in corners)
    at = lambda u, w: (1 - u) * (1 - w) * a + u * (1 - w) * b + u * w * c + (1 - u) * w * d - UP * sag * 4 * u * (1 - u) * (1 - w * 0.4)
    p = t.part(area, "scuffed")
    for i in range(n + 1):
        p.tube([at(min(max(i / n + (0.06 if j % 2 else -0.0), 0), 1), j / k) for j in range(k + 1)], r, 3, 1.0, color, False)
    for j in range(k + 1):
        p.tube([at(i / n, j / k) for i in range(n + 1)], r * (2.0 if j == 0 else 1.0), 3, 1.0, color, False)
    if floats:
        for i in range(0, n + 1, 2):
            p.lathe([(0.02, -0.07), (0.055, -0.03), (0.055, 0.03), (0.02, 0.07)], 6, None, at(i / n, 0), (0.92, 0.44, 0.16), 1.0)


def pot_trap(t, area, at, turn=0.0, color=(0.20, 0.46, 0.44)):
    """A crab pot."""
    area = small(area)
    at, m = V(at), rot("y", turn)
    w, h, d = 0.8, 0.40, 0.55
    c = [V(sx * w / 2, y, sz * d / 2) for y in (0, h) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for i, j in ((0, 1), (1, 2), (2, 3), (3, 0), (4, 5), (5, 6), (6, 7), (7, 4), (0, 4), (1, 5), (2, 6), (3, 7)):
        rod(t, area, [at + m @ c[i], at + m @ c[j]], 0.014, 3, (0.42, 0.36, 0.28))
    p = t.part(area, "scuffed")
    for k in range(1, 4):
        x = (k / 4 - 0.5) * w
        p.tube([at + m @ V(x, 0, d / 2), at + m @ V(x, h, d / 2), at + m @ V(x, h, -d / 2), at + m @ V(x, 0, -d / 2)], 0.006, 3, 1.0, color, False)
    for k in range(1, 3):
        y = k / 3 * h
        p.tube([at + m @ V(-w / 2, y, -d / 2), at + m @ V(w / 2, y, -d / 2), at + m @ V(w / 2, y, d / 2), at + m @ V(-w / 2, y, d / 2)], 0.006, 3, 1.0, color, False, True)


def tank(t, area, at, r=0.7, h=1.5, legs=0.6, color=(0.20, 0.34, 0.36), solid=False):
    """A water tank on legs."""
    at = V(at)
    p = t.part(area, "scuffed")
    y = legs
    for i in range(4):
        q = h / 4
        p.lathe([(r * 0.97, y + q * i), (r, y + q * i + q * 0.5), (r * 0.97, y + q * (i + 1))], 12, None, at, tone(color, 0.04), 0.5, False)
    p.lathe([(r * 0.97, y + h), (r * 0.30, y + h + 0.24), (r * 0.30, y + h + 0.32), (0.01, y + h + 0.32)], 12, None, at, color, 0.5, False)
    p.lathe([(0.01, y), (r * 0.97, y)], 12, None, at, color, 0.5, False)
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        beam(t, area, at + V(math.cos(a) * r * 0.75, 0, math.sin(a) * r * 0.75), at + V(math.cos(a) * r * 0.75, legs, math.sin(a) * r * 0.75), 0.09, 0.09)
    rod(t, area, [at + V(r * 0.6, legs, 0), at + V(r * 0.6, 0.1, 0), at + V(r * 1.2, 0.1, 0)], 0.025, 5, (0.55, 0.36, 0.20))
    if solid:
        t.solid(area, (r * 1.8, h + legs, r * 1.8), at + UP * (h + legs) / 2)


def dish(t, area, at, way, r=0.5, color=(0.80, 0.80, 0.76)):
    at, way = V(at), unit(V(way))
    m = axes(at, at + way)
    m = np.stack([m[:, 1], m[:, 0], -m[:, 2]], 1)
    p = t.part(area, "scuffed")
    prof = [(0.02, 0.0), (r * 0.5, r * 0.09), (r, r * 0.34)]
    p.lathe(prof, 12, m, at, color, 0.6, False)
    p.lathe([(a, b + 0.02) for a, b in prof[::-1]], 12, m, at, tuple(q * 0.85 for q in color), 0.6, False)
    rod(t, area, [at + m @ V(r * 0.7, r * 0.2, 0), at + way * r * 0.95], 0.012, 3, DARK)
    rod(t, area, [at, at - UP * 0.6 - way * 0.1], 0.03, 5)


def mast(t, area, at, h=6.0, arms=3, color=STEEL, lamp=None):
    """An aerial."""
    at = V(at)
    rod(t, area, [at, at + UP * h], 0.04, 5, color)
    for i in range(arms):
        y = h * (0.55 + 0.40 * i / max(arms - 1, 1))
        w = 0.9 - 0.2 * i
        a = i * 0.9
        d = V(math.cos(a), 0, math.sin(a)) * w
        rod(t, area, [at + UP * y - d, at + UP * y + d], 0.018, 3, color)
        for s in (-1, -0.5, 0.5, 1):
            rod(t, area, [at + UP * (y - 0.18) + d * s, at + UP * (y + 0.18) + d * s], 0.012, 3, color)
    if lamp:
        lantern(t, area, at + UP * (h + 0.1), lamp, 0.09, 0, cage=False)


def flag(t, area, foot, h, name, way=(1, 0, 0.3), size=1.3):
    """A flag on a pole. It is cloth, so it stands out in the wind a little bent."""
    foot, way = V(foot), unit(V(way))
    rod(t, area, [foot, foot + UP * h], 0.03, 5, (0.7, 0.66, 0.58))
    x0, y0, x1, y1 = SIGNS[name]
    side = np.cross(way, UP)
    n = 6
    P = np.array([[foot + UP * (h - 0.05 - q * size * 0.62) + way * size * i / n + side * 0.10 * size * math.sin(i * 1.3) * i / n - UP * 0.05 * (i / n) ** 2 * size for q in (0, 1)] for i in range(n + 1)])
    uv = np.array([[((x0 + 1 + (x1 - x0 - 2) * i / n) / SHEET, (y0 + 1 + (y1 - y0 - 2) * q) / HIGH) for q in (0, 1)] for i in range(n + 1)])
    t.part(area, "signs").grid(P, uv, (1, 1, 1), both=True)


def shelf(t, area, at, turn=0.0, w=1.6, h=1.7, d=0.32, things=True):
    """A rack with jars, tins and boxes."""
    area = small(area)
    at, m = V(at), rot("y", turn)
    for s in (-1, 1):
        t.part(area, "wood").box((0.04, h, d), at + m @ V(s * w / 2, h / 2, 0), m, 1 / 2.6, (0.75, 0.66, 0.56))
    for k in range(4):
        y = 0.12 + k * (h - 0.2) / 3
        t.part(area, "wood").box((w, 0.03, d), at + m @ V(0, y, 0), m, 1 / 2.6, tone((0.85, 0.76, 0.64)), (rng.random(), strip()[0]))
        if things:
            x = -w / 2 + 0.12
            while x < w / 2 - 0.12:
                r = rng.uniform(0.04, 0.09)
                hh = rng.uniform(0.10, 0.28)
                c = rng.choice([(0.75, 0.30, 0.22), (0.24, 0.44, 0.52), (0.88, 0.70, 0.30), (0.50, 0.60, 0.40), (0.86, 0.84, 0.76), (0.36, 0.30, 0.42)])
                o = at + m @ V(x + r, y + 0.015, rng.uniform(-0.04, 0.06))
                if rng.random() < 0.5:
                    t.part(area, "scuffed").lathe([(r, 0), (r, hh * 0.8), (r * 0.5, hh)], 6, None, o, c, 1.0, False)
                else:
                    t.part(area, "scuffed").box((r * 1.8, hh, r * 1.8), o + UP * hh / 2, m, 1.0, c, skip="-y-z")
                x += r * 2 + rng.uniform(0.01, 0.08)
