"""The workshop the fish are made in. make_fish.py uses it for the fish people collect.

A fish is a body skinned over a few curves, fins that are sheets between a root line and a tip line, eyes, a mouth that
opens, and a picture. The picture is painted by a function that knows, for every dot, where on the fish that dot sits.

All shapes are in lengths of the fish. x is 0 at the tip of the nose and 1 at the end of the tail. y is up from the middle
line of the body. In the game the nose points to -z and the middle of the body is at 0.

TO ADD A FISH, copy one from make_fish.py and change it:

    def my_fish():
        f = Fish("my_fish", long=0.70,                          # metres, nose to tail
                 top=[(0, 0), (.1, .08), (.4, .14), (.85, .04)],    # the line of the back from the side: (x, y)
                 low=[(0, -.01), (.1, -.07), (.4, -.12), (.85, -.04)],  # the line of the belly
                 wide=[(0, .01), (.2, .06), (.85, .006)],        # half the thickness, seen from above
                 end=.85)                                       # where the body stops, inside the tail fin
        f.eye(.12, .05, .018)                                   # where and how big
        f.mouth(corner=(.09, -.02), tip=-.004)                  # from the tip of the nose to the corner. It opens from there
        f.fin("tail", root=[(.84, .045), (.84, -.045)], tip=[(1, .14), (.95, 0), (1, -.14)], kind=TAIL)
        f.fin("side", root=[(.28, .0), (.29, -.04)], tip=[(.45, .04), (.42, -.08)], kind=PECTORAL, out=(40, 20))
        def paint(p):                                           # called for the body and once for each fin
            p.fill((.6, .5, .4))
            if p.part == "body": p.scales(.03); p.gill([...])
            else: p.rays(12)
        f.paint = paint
        return f

and then:  python my_script.py ../game --look /tmp/look.png       (or  save(f, folder)  from a script of your own)
It writes  assets/models/fish_<name>.obj, assets/textures/fish_<name>.webp and workshop/fish/<name>.json. The next
./build.sh import  turns the three into the scene  scenes/catch/fish_<name>.tscn, ready for LiveFish. See workshop/build/fish.gd.

Colours go in the way a paint program shows them, 0 to 1.
"""
import json
import math
import os
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
from scipy.interpolate import PchipInterpolator

INK = np.array([0.045, 0.042, 0.055])
SS = 2  # painted this many times larger, then shrunk

# What a bit of the fish is. Goes in the green of the vertex colour, and shaders/fish.gdshaderinc moves each its own way.
SKIN, IN_MOUTH, TOOTH, SPINE, FIN, TAIL, PELVIC, PECTORAL, EYE = 0.0, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 1.0
FAR = 0.4  # red in a fin is how far it is from its root, and 1 is this many lengths of the fish


# ---------------------------------------------------------------- curves

def curve(pts):
    """A smooth line through (x, y) points that never swings past them. A plain number is a flat line."""
    if np.ndim(pts) == 0:
        return lambda x: np.full(np.shape(x), float(pts))
    p = np.array(sorted(pts), float)
    f = PchipInterpolator(p[:, 0], p[:, 1])
    return lambda x: f(np.clip(x, p[0, 0], p[-1, 0]))


def path(pts):
    """A smooth line through points in the order given. Ask it for places from 0 to 1."""
    p = np.asarray(pts, float)
    if len(p) == 1:
        return lambda u: np.broadcast_to(p[0], np.shape(u) + p[0].shape)
    if len(p) == 2:
        return lambda u: p[0] + (p[1] - p[0]) * np.clip(np.asarray(u, float), 0, 1)[..., None]
    f = PchipInterpolator(np.linspace(0, 1, len(p)), p, axis=0)
    return lambda u: f(np.clip(u, 0, 1))


def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


# ---------------------------------------------------------------- the paint table

_grain = {}


def noise(x, y, size, seed=0):
    """Soft blotches about this big, from -1 to 1."""
    if seed not in _grain:
        _grain[seed] = np.random.default_rng(seed + 100).uniform(-1, 1, (64, 64))
    at = np.stack([np.ravel(np.asarray(y, float) / size + 31.7 + seed * 7.3), np.ravel(np.asarray(x, float) / size + 17.3)])
    return ndi.map_coordinates(_grain[seed], at, order=3, mode="grid-wrap").reshape(np.shape(x)) * 1.25


def chance(a, b, seed=0):
    """A number from 0 to 1 that looks random but is always the same for the same pair."""
    q = np.sin(np.asarray(a) * 12.9898 + np.asarray(b) * 78.233 + seed * 37.719) * 43758.5453
    return q - np.floor(q)


def near_line(x, y, pts, reach):
    """How far each dot is from a line, and how far along the line the nearest place is, 0 to 1. Dots out of reach say 9."""
    p = np.asarray(pts, float)
    d, t = np.full(x.shape, 9.0), np.zeros(x.shape)
    lo, hi = p.min(0) - reach, p.max(0) + reach
    box = (x > lo[0]) & (x < hi[0]) & (y > lo[1]) & (y < hi[1])
    if not box.any():
        return d, t
    bx, by = x[box], y[box]
    best, at = np.full(bx.shape, 9.0), np.zeros(bx.shape)
    seg = p[1:] - p[:-1]
    long = np.maximum(np.hypot(seg[:, 0], seg[:, 1]), 1e-9)
    run, total = 0.0, long.sum()
    for a, s, l in zip(p[:-1], seg, long):
        k = np.clip(((bx - a[0]) * s[0] + (by - a[1]) * s[1]) / (l * l), 0, 1)
        e = np.hypot(bx - a[0] - k * s[0], by - a[1] - k * s[1])
        m = e < best
        best = np.where(m, e, best)
        at = np.where(m, (run + k * l) / total, at)
        run += l
    d[box], t[box] = best, at
    return d, t


def inside(x, y, pts):
    p = np.asarray(pts, float)
    odd = np.zeros(x.shape, bool)
    for a, b in zip(p, np.roll(p, -1, 0)):
        if a[1] == b[1]:
            continue
        cross = (a[1] > y) != (b[1] > y)
        odd ^= cross & (x < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0])
    return odd


def loop(pts, n=72):
    """A smooth closed line through some points."""
    p = np.asarray(pts, float)
    q = np.concatenate([p[-3:], p, p[:3]])
    f = PchipInterpolator(np.arange(len(q)) - 3, q, axis=0)
    return f(np.linspace(0, len(p), n, endpoint=False))


def maze(size=256, wave=14, seed=1, stretch=(1.0, 1.0), steps=26):
    """A pattern like the ones that grow on real fish: stripes that wander, split and join. An endless tile, -1 to 1."""
    f = np.fft.fftfreq(size)
    fy, fx = np.meshgrid(f, f, indexing="ij")
    r = np.hypot(fx * stretch[0], fy * stretch[1]) * wave
    ring = np.exp(-((r - 1.0) / 0.30) ** 2) - 0.25 * np.exp(-(r / 0.35) ** 2)
    a = np.random.default_rng(seed).normal(size=(size, size))
    for _ in range(steps):
        a = np.fft.ifft2(np.fft.fft2(a) * ring).real
        a = np.tanh(a / a.std() * 1.6)
    return a


def tile(pattern, x, y):
    """Reads an endless tile. x and y count tiles."""
    n = pattern.shape[0]
    return ndi.map_coordinates(pattern, np.stack([np.ravel(y) * n, np.ravel(x) * n]), order=1, mode="grid-wrap").reshape(np.shape(x))


class Spots:
    """Every dot of one patch of the picture, and where it sits on the fish.

    part        "body", or the name of the fin
    x, y, out   where it is, in lengths of the fish
    round       body: how far round the skin from the middle of the side, up is positive
    up          body: 0 at the belly, 1 at the back. Fins: 0 at the root, 1 at the tip
    along       fins: 0 at the front of the fin, 1 at the back of it
    px          how big one dot of the finished picture is
    wx, wy      x and y with a slight wobble. Lines drawn with these look drawn by hand
    """

    def __init__(self, part, x, y, out, round_, up, along, px, spread=None, edge=None, seed=0):
        self.part, self.x, self.y, self.out, self.round, self.up, self.along, self.px = part, x, y, out, round_, up, along, px
        self.spread = spread  # fins: how wide the whole fin is here, for the thickness of rays
        self.edge = edge      # fins: 1 along the rim, even where the rim is cut in between spines
        self.wx = x + 0.0030 * noise(x, y, 0.055, 1) + 0.0010 * noise(x, y, 0.016, 2)
        self.wy = y + 0.0030 * noise(x, y, 0.055, 3) + 0.0010 * noise(x, y, 0.016, 4)
        self.rgb = np.zeros(x.shape + (3,)) + 0.5

    def soft(self, d):
        """1 where d is below nothing, 0 above, with an edge one dot wide."""
        return np.clip(0.5 - np.asarray(d) / self.px, 0, 1)

    def fill(self, colour, where=1.0):
        c = np.asarray(colour, float)
        w = np.broadcast_to(np.asarray(where, float), self.x.shape)[..., None]
        self.rgb = self.rgb * (1 - w) + c * w
        return self

    def tone(self, amount, where=1.0):
        """Darker below 1, lighter above it."""
        w = np.broadcast_to(np.asarray(where, float), self.x.shape)[..., None]
        self.rgb = np.clip(self.rgb * (1 + (amount - 1) * w), 0, 1)
        return self

    def shape(self, pts, colour=None, ink=0.0035, ink_colour=INK, flat=False, tone=None):
        """A filled patch with an ink line round it. Returns how far each dot is outside it (minus is inside)."""
        p = np.asarray(pts, float) if flat else loop(pts)
        d, _ = near_line(self.wx, self.wy, np.concatenate([p, p[:1]]), 0.05)
        d = np.where(inside(self.wx, self.wy, p), -d, d)
        if colour is not None:
            self.fill(colour, self.soft(d))
        if tone is not None:
            self.tone(tone, self.soft(d))
        if ink > 0:
            self.fill(ink_colour, self.soft(np.abs(d) - ink * 0.5 * (1.0 + 0.45 * noise(self.x, self.y, 0.04, 5))))
        return d

    def stroke(self, pts, wide, colour=INK, thin=(0.25, 1.0, 0.15), strength=1.0, flat=False):
        """A pen stroke through some points. thin is how wide it is at the start, middle and end."""
        p = np.asarray(pts, float) if flat or len(pts) < 3 else path(pts)(np.linspace(0, 1, 28))
        d, t = near_line(self.wx, self.wy, p, wide + 0.01)
        w = np.interp(t, np.linspace(0, 1, len(thin)), thin) * wide * 0.5 * (1.0 + 0.30 * noise(self.x, self.y, 0.03, 6))
        self.fill(colour, self.soft(d - w) * strength)
        return self

    def dots(self, places, size, colour, ink=0.0, ink_colour=INK, flesh=True):
        """Round spots. places is a list of (x, y) or (x, y, size), measured round the skin so they stay round on the back."""
        down = self.round if flesh and self.round is not None else self.y
        for q in places:
            r = (q[2] if len(q) > 2 else size) * 0.5
            m = (np.abs(self.x - q[0]) < r * 1.6 + 0.01) & (np.abs(down - q[1]) < r * 1.6 + 0.01)
            if not m.any():
                continue
            d = np.full(self.x.shape, 9.0)
            d[m] = np.hypot(self.wx[m] - q[0], (down + self.wy - self.y)[m] - q[1]) - r
            if ink > 0:
                self.fill(ink_colour, self.soft(d - ink))
            self.fill(colour, self.soft(d))
        return self

    def scales(self, size=0.03, strength=0.5, where=1.0, wide=0.0016, light=0.0, dark=0.0, colour=INK, bulge=0.42, tall=1.0, gaps=0.5):
        """Rows of scales: a curved pen line at the back of each, stronger in some places than in others."""
        a, b = self.x / size, self.round / (size * 0.62 * tall)
        row = np.floor(b)
        q = 2 * (b - row) - 1
        g = a + 0.5 * np.mod(row, 2) - bulge * (1 - q * q) + 0.05 * noise(self.x, self.y, 0.03, 7)
        i = np.floor(g)
        f = g - i
        some = np.clip(chance(row, i, 3) * 1.5 + 0.25, 0, 1) * np.clip(0.75 + gaps * noise(self.x, self.y, 0.09, 8) * 1.6, 0, 1)
        some = some * np.broadcast_to(np.asarray(where, float), self.x.shape)
        if light > 0:
            self.tone(1 + light, some * smooth(0.55, 0.62, f) * (1 - smooth(0.88, 0.94, f)) * (np.abs(q) < 0.8))
        if dark > 0:
            self.tone(1 - dark, some * (1 - smooth(0.10, 0.30, f)))
        d = np.minimum(f, 1 - f) * size
        self.fill(colour, self.soft(d - wide * (0.45 + 0.75 * (1 - q * q))) * some * strength)
        return self

    def hatch(self, where, gap=0.012, turn=60.0, strength=0.8, colour=INK, most=0.55):
        """Pen strokes side by side. They get thicker where "where" is stronger and fade to nothing where it is 0."""
        a = math.radians(turn)
        down = self.round if self.round is not None else self.y
        l = (self.x * math.cos(a) + down * math.sin(a)) / gap + 0.25 * noise(self.x, self.y, 0.05, 9)
        k = np.floor(l)
        run = (-self.x * math.sin(a) + down * math.cos(a)) / gap
        w = np.clip(np.asarray(where, float) * (0.75 + 0.5 * chance(k, 1, 4)), 0, 1) * most
        w = w * (0.75 + 0.25 * np.sin(run * 0.55 + k * 2.4))
        d = (np.abs(l - k - 0.5) * 2 - w) * gap * 0.5
        self.fill(colour, self.soft(d) * strength * (w > 0.06))
        return self

    def rays(self, count, wide=0.0022, strength=0.85, colour=INK, split=0.55, start=0.0, stop=1.0, dark=0.16, reach=0.97):
        """The bones of a fin: ink lines from the root, each splitting in two near the rim, with every other gap a touch darker."""
        u = (self.along - start) / (stop - start)
        ok = (u > -0.001) & (u < 1.001)
        l = u * count
        k = np.floor(l)
        gap = self.spread * (stop - start) / count
        self.tone(1 - dark, ok * smooth(0.10, 0.30, np.abs(l - k - 0.5)) * (1 - 0.6 * self.up))
        fork = np.clip((self.up - split) / max(1 - split, 0.01), 0, 1) * 0.30 if split < 1 else 0.0
        near = np.abs(np.abs(l - np.round(l)) - fork) * gap
        w = wide * 0.5 * (1.15 - 0.75 * self.up) * (0.85 + 0.3 * chance(np.round(l), 2))
        self.fill(colour, self.soft(near - w) * ok * strength * (1 - smooth(reach - 0.12, reach, self.edge)))
        return self

    def rim(self, colour, wide, soft_edge=None):
        """A band along the outer edge of a fin."""
        d = (1 - self.edge) * self.high
        self.fill(colour, self.soft(d - wide) if soft_edge is None else 1 - smooth(wide, wide + soft_edge, d))
        return self

    def root(self, colour=INK, wide=0.02, strength=0.5):
        """Shade where a fin joins the body."""
        self.fill(colour, (1 - smooth(0, wide, self.up * self.high)) * strength)
        return self

    def gill(self, pts, wide=0.007, light=0.18, shade=0.24):
        """The edge of the gill cover: a fat pen line, light in front of it and shade behind."""
        p = path(pts)(np.linspace(0, 1, 30))
        d, t = near_line(self.wx, self.wy, p, 0.06)
        behind = self.x > np.interp(self.y, *np.array(sorted(zip(p[:, 1], p[:, 0]))).T)
        ends = np.sin(np.pi * np.clip(t, 0.02, 0.98)) ** 0.5
        self.tone(1 - shade, (behind & (d < 0.03 * ends)) * 1.0)
        self.tone(1 + light, (~behind & (d < 0.013 * ends)) * 1.0)
        self.fill(INK, self.soft(d - wide * 0.5 * (0.35 + 0.65 * ends)))
        return self


# ---------------------------------------------------------------- the fish

class Fin:
    def __init__(self, name, root, tip, kind, cols, rows, spines, notch, ribbon, out, bow, curl, size, both, like, last):
        self.name, self.kind, self.rows, self.out, self.bow, self.size, self.both, self.like = name, kind, rows, out, bow, size, both, like
        self.root, self.tip = path(root), path(tip)
        self.curl = curve(curl) if curl is not None else None
        # columns: (place along the root, how much of the ray's length is there)
        if spines:
            cut = notch if np.ndim(notch) else [notch] * spines
            c = []
            for i in range(spines):
                u = i / max(spines - 1, 1) if last else i / spines
                step = 1.0 / (spines - 1 if last else spines)
                if ribbon > 0:
                    c += [(max(u - ribbon * step, 0.0), 1.0), (min(u + ribbon * step, 1.0), 1.0)]
                else:
                    c.append((u, 1.0))
                if i < spines - 1 or not last:
                    c.append((u + 0.55 * step, 1.0 - cut[i]))
            if not last:
                c.append((1.0, 1.0))
            self.cols = c
        else:
            self.cols = [(u, 1.0) for u in np.linspace(0, 1, cols + 1)]
        self.cu, self.cv = np.array(self.cols).T

    def flat(self, u, v):
        """In the plane of the root and tip lines."""
        r, t = self.root(u), self.tip(u)
        d = t - r
        v = np.asarray(v, float)[..., None]
        p = d * v
        if self.curl is not None:
            p = p + np.stack([-d[..., 1], d[..., 0]], -1) * self.curl(u)[..., None] * 4 * v * (1 - v)
        return r, p

    def at(self, fish, u, v):
        """x, y and out for places on the fin."""
        r, p = self.flat(u, v)
        if self.out is None:
            q = r + p
            return q[..., 0], q[..., 1], (self.bow * np.sin(np.pi * np.asarray(u)) * np.asarray(v) ** 1.5 if self.bow else np.zeros(np.shape(u)))
        a, b = self.root(0.0), self.root(1.0)
        k = unit(b - a)                                   # along the root
        n = np.array([k[1], -k[0]])                       # away from it, towards the tip
        if np.dot(n, self.tip(0.5) - self.root(0.5)) < 0:
            n = -n
        turn = np.radians(self.out[0] + (self.out[1] - self.out[0]) * np.asarray(v, float))
        along, away = p @ k, p @ n
        q = r + along[..., None] * k + (away * np.cos(turn))[..., None] * n
        out = fish.skin_out(r[..., 0], r[..., 1]) * 0.93 + away * np.sin(turn) + self.bow * np.sin(np.pi * np.asarray(u)) * np.asarray(v)
        return q[..., 0], q[..., 1], out


class Fish:
    def __init__(self, name, long, top, low, wide, end, belly=2.0, back=2.0, middle=0.5, rings=17, around=(4, 5), size=(512, 512),
                 body_high=256, bunch=1.4, moves=None):
        """belly and back: 2 is round, less makes a sharper ridge, more makes it boxy. They can be lists of (x, number).
        middle: how high the widest part is, 0 belly to 1 back. around: strips from belly to mouth line, and from there to the back.
        bunch: more puts more of the rings in the head. moves: numbers for the shader, see DIALS."""
        self.name, self.long, self.end = name, long, end
        self.top, self.low, self.wide = curve(top), curve(low), curve(wide)
        self.belly, self.back, self.middle = curve(belly), curve(back), curve(middle)
        self.rings, self.around, self.size, self.body_high, self.bunch = rings, around, size, body_high, bunch
        self.fins, self.eyes, self.jaw, self.toothy, self.paint = [], [], None, [], None
        self.moves = dict(DIALS, **(moves or {}))
        self.iris = dict(colour=(0.85, 0.65, 0.25), pupil=0.55, ring=(0.1, 0.1, 0.1), slit=1.0)
        self.v, self.t, self.c, self.f, self.groups = [], [], [], [], []

    # ---- shape

    def section(self, x, a):
        """The skin at x, a turn of a round the body: 0 is the belly and pi the back. Gives y and how far out."""
        t, b, w, m = self.top(x), self.low(x), self.wide(x), self.middle(x)
        mid = b + (t - b) * m
        c = np.abs(np.cos(a))
        s = np.abs(np.sin(a))
        lower = np.asarray(a) < math.pi / 2
        k = 2.0 / np.where(lower, self.belly(x), self.back(x))
        return np.where(lower, mid - (mid - b) * c ** k, mid + (t - mid) * c ** k), w * s ** k

    def turn_at(self, x, y):
        """How far round the body the skin is at this height."""
        x, y = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float))
        a = np.linspace(0, math.pi, 161)
        out = np.zeros(x.shape)
        for i in np.ndindex(x.shape):
            h, _ = self.section(np.full(161, x[i]), a)
            out[i] = np.interp(y[i], np.maximum.accumulate(h) + np.arange(161) * 1e-9, a)
        return out

    def skin_out(self, x, y):
        x, y = np.asarray(x, float), np.asarray(y, float)
        if x.size > 400:  # work out a few and fill in between
            pick = np.linspace(0, x.shape[-1] - 1, min(x.shape[-1], 80)).astype(int)
            row = self.skin_out(x.reshape(-1, x.shape[-1])[0, pick], y.reshape(-1, y.shape[-1])[0, pick])
            return np.broadcast_to(np.interp(np.arange(x.shape[-1]), pick, row), x.shape)
        return self.section(x, self.turn_at(x, y))[1]

    def eye(self, x, y, r, bulge=0.45, sides=12, forward=0.12, up=0.10, pupil=0.55, colour=(0.85, 0.65, 0.25), ring=(0.10, 0.10, 0.12), slit=1.0, brow=0.0):
        """pupil: how much of the eye is black. slit below 1 makes the pupil taller than it is wide. brow: a heavy line over it."""
        self.eyes.append((x, y, r, bulge, sides, forward, up))
        self.iris = dict(colour=colour, pupil=pupil, ring=ring, slit=slit, brow=brow)
        return self

    def mouth(self, corner, tip=0.0, throat=0.12, opens=38.0, lifts=8.0, lips=0.0, lip_colour=None, high=0.4, inside=(0.52, 0.10, 0.10), sag=0.0):
        """corner: (x, y) where the jaws meet. tip: y of the gap at the front. opens and lifts: degrees the jaw drops and the head rises.
        lips: how thick, 0 for none. sag bends the line of the mouth down in the middle."""
        self.jaw = dict(corner=corner, tip=tip, throat=throat, opens=opens, lifts=lifts, lips=lips, high=high, inside=inside, sag=sag, lip_colour=lip_colour)
        return self

    def teeth(self, count, size, upper=True, start=0.08, stop=1.0, lean=0.0, sizes=None, inset=0.90, wide=0.42):
        """A row on each side, from the corner of the mouth (0) to the middle of the front (1). sizes: list of (place, times)."""
        self.toothy.append((count, size, upper, start, stop, lean, curve(sizes if sizes else 1.0), inset, wide))
        return self

    def fin(self, name, root, tip, kind=FIN, cols=8, rows=2, spines=0, notch=0.35, ribbon=0.0, out=None, bow=0.0, curl=None, size=None, both=None, like=None, last=True):
        """root and tip: points from front to back, the same ray at the same place along both.
        spines: how many stand out, with the skin between them cut back by notch. ribbon: how wide each is.
        out: for fins on the sides, degrees they stand out from the body at the root and the tip. curl: bends the rays, (place, how much).
        size: dots in the picture. like: use the picture of another fin."""
        both = kind in (PELVIC, PECTORAL) if both is None else both
        if out is None and both:
            out = (35, 25)
        self.fins.append(Fin(name, root, tip, kind, cols, rows, spines, notch, ribbon, out, bow, curl, size, both, like, last))
        return self

    def mouth_y(self, x):
        cx, cy = self.jaw["corner"]
        s = np.clip(np.asarray(x) / cx, 0, 1)
        return self.jaw["tip"] + (cy - self.jaw["tip"]) * s ** 1.15 - self.jaw["sag"] * np.sin(np.pi * s)

    def lip_turn(self, x):
        """Where the line of the mouth runs round the body. Behind the corner it eases up to the middle of the side."""
        x = np.asarray(x, float)
        half = math.pi / 2
        if self.jaw is None:
            return np.full(x.shape, half)
        cx, cy = self.jaw["corner"]
        a = self.turn_at(np.minimum(x, cx), self.mouth_y(np.minimum(x, cx)))
        return a + (half - a) * smooth(cx, cx + 0.22, x)

    # ---- putting it together

    def add(self, pts, uv, colour, faces, facing=None, normals=None, group=None):
        """pts: (x, y, out). facing: roughly which way the outside of this piece points, as (out, y, x).
        Normals are worked out later. Pieces with the same group are smoothed into one."""
        pts = np.asarray(pts, float)
        faces = np.asarray(faces, int)
        real = np.stack([pts[:, 2], pts[:, 1], pts[:, 0] - 0.5], 1) * self.long
        fn = np.cross(real[faces[:, 1]] - real[faces[:, 0]], real[faces[:, 2]] - real[faces[:, 0]])
        ok = np.linalg.norm(fn, axis=1) > 1e-13
        if facing is not None and np.dot(fn[ok].sum(0), facing) < 0:
            faces = faces[:, ::-1]
        base = sum(len(v) for v in self.v)
        self.groups.append((group or "piece %d" % len(self.v), base, len(pts), normals))
        self.v.append(real)
        self.t.append(np.asarray(uv, float))
        self.c.append(np.asarray(colour, float))
        self.f.append(faces[ok] + base)

    @staticmethod
    def grid(rows, cols):
        f = []
        for i in range(rows - 1):
            for j in range(cols - 1):
                a, b, c, d = i * cols + j, i * cols + j + 1, (i + 1) * cols + j + 1, (i + 1) * cols + j
                f += [(a, b, c), (a, c, d)]
        return f

    def places(self):
        """Where the rings go: closer together at the head, with one right at the corner of the mouth."""
        x = self.end * np.linspace(0, 1, self.rings) ** self.bunch
        if self.jaw:
            cx = self.jaw["corner"][0]
            x[np.argmin(np.abs(x - cx))] = cx
        return np.sort(x)

    def build(self):
        self.pack()
        xs = self.places()
        nl, nu = self.around
        lip = self.lip_turn(xs)
        cx = self.jaw["corner"][0] if self.jaw else -1.0
        gap = 0.0015 if self.jaw else 0.0
        rings = {}
        for lower in (True, False):
            steps = np.linspace(0, 1, (nl if lower else nu) + 1)
            pts, uv, col = [], [], []
            for x, a in zip(xs, lip):
                turn = a * steps if lower else a + (math.pi - a) * steps
                y, out = self.section(np.full(turn.shape, x), turn)
                f = self.skin_place(x, turn)
                drop = np.zeros(turn.shape)
                if lower and self.jaw:
                    drop = np.ones(turn.shape) if x <= cx else (1 - smooth(cx, cx + self.jaw["throat"], x)) * (1 - (steps ** 2)) ** 0.6
                puff = smooth(0.02, 0.0, abs(x - self.breath)) * np.sin(turn) if self.breath else 0 * turn
                pts += list(zip(np.full(turn.shape, x), y, out))
                uv += [self.on("body", x / self.end, 1 - q) for q in f]
                col += [(d, SKIN, p) for d, p in zip(drop, puff)]
            faces = self.grid(len(xs), len(steps))
            rings[lower] = (np.array(pts).reshape(len(xs), len(steps), 3), uv)
            self.add(pts, uv, col, faces, (1, 0, 0), group="skin")
            self.add([(x, y, -o) for x, y, o in pts], uv, col, faces, (-1, 0, 0), group="skin")
            # the tip of the nose
            nose = [p for p in pts[:len(steps)]]
            shape = nose + [(x, y, -o) for x, y, o in nose[::-1]]
            mid = np.mean(shape, 0)
            fan = [(i, (i + 1) % len(shape), len(shape)) for i in range(len(shape))]
            self.add(shape + [tuple(mid)], [uv[i] for i in range(len(steps))] + [uv[i] for i in range(len(steps))][::-1] + [uv[len(steps) // 2]],
                     [(1.0 if lower and self.jaw else 0.0, SKIN, 0)] * (len(shape) + 1), fan, (0, 0, -1), group="skin")
        if self.jaw:
            self.build_mouth(xs[xs <= cx + 1e-9], rings)
        for e in self.eyes:
            self.build_eye(*e)
        for fin in self.fins:
            self.build_fin(fin)
        self.finish()

    breath = 0.0

    def skin_place(self, x, turn):
        """How far round the skin from the belly, 0 to 1, for turns round the body at x."""
        a = np.linspace(0, math.pi, 121)
        y, o = self.section(np.full(121, x), a)
        run = np.concatenate([[0], np.cumsum(np.hypot(np.diff(y), np.diff(o)))])
        return np.interp(turn, a, run / max(run[-1], 1e-9))

    def build_mouth(self, xs, rings):
        """The roof and the floor of the mouth, the lips and the teeth."""
        j, n = self.jaw, len(xs)
        for lower in (True, False):
            lipline = rings[lower][0][:n, -1 if lower else 0]
            pts, uv, col = [], [], []
            across = np.array([1.0, 0.55, 0.0, -0.55, -1.0])
            for i, (x, y, o) in enumerate(lipline):
                s = x / xs[-1]
                room = abs((self.low(x) if lower else self.top(x)) - y) * j["high"] * (1 - s ** 3) * smooth(-0.15, 0.25, s)
                for a in across:
                    pts.append((x, y + (-room if lower else room) * (1 - a * a), o * a))
                    uv.append(self.on("mouth", 0.04 + 0.92 * s, 0.25 + 0.21 * a if lower else 0.75 + 0.21 * a))
                    col.append((1.0 if lower else 0.0, IN_MOUTH, s))
            self.add(pts, uv, col, self.grid(n, 5), (0, 1 if lower else -1, 0))
            if j["lips"] > 0:
                line = [tuple(p) for p in lipline[::-1]] + [(x, y, -o) for x, y, o in lipline[1:]]
                line[n - 1] = (lipline[0][0] - j["lips"] * 0.4, lipline[0][1], 0.0)
                self.tube(line, [j["lips"] * (0.35 + 0.65 * math.sin(math.pi * k / (len(line) - 1)) ** 0.7) for k in range(len(line))], "lip", 1.0 if lower else 0.0, SKIN,
                          (0, -j["lips"] * 0.55 if lower else j["lips"] * 0.55, 0))
        for count, size, upper, start, stop, lean, sizes, inset, wide in self.toothy:
            side = rings[not upper][0][:n, 0 if upper else -1]
            line = path(np.concatenate([side[::-1] * [1, 1, inset], [[side[0][0] + 0.002, side[0][1], 0.0]]]))
            for m in (1, -1):
                for q in np.linspace(start, stop, count):
                    if m < 0 and q > 0.999:
                        continue
                    here, ahead = line(q), unit(line(min(q + 0.02, 1.0)) - line(max(q - 0.02, 0.0)))
                    h = size * float(sizes(q))
                    way = unit(np.array([-lean, -1.0 if upper else 1.0, 0.10]))
                    out = unit(np.cross(ahead, way))
                    b = here - way * h * 0.18
                    p = [b - ahead * h * wide, b + ahead * h * wide * 0.8, b + out * h * 0.30, b - out * h * 0.22, here + way * h]
                    p = [(x, y, o * m) for x, y, o in p]
                    r = 0.0 if upper else 1.0
                    self.add(p, [self.on("tooth", *t) for t in ((0.1, 0.05), (0.9, 0.05), (0.5, 0.05), (0.5, 0.05), (0.5, 0.95))], [(r, TOOTH, 0)] * 5,
                             [(0, 2, 4), (2, 1, 4), (1, 3, 4), (3, 0, 4)], normals=self.about(p))

    def about(self, p):
        p = np.asarray(p, float)
        q = p - p.mean(0)
        return unit(np.stack([q[:, 2], q[:, 1] * 0.3, q[:, 0]], 1))

    def tube(self, line, thick, patch, red, kind, shift=(0, 0, 0), sides=5, blue=0.0, reds=None):
        """A round rod along a line of (x, y, out)."""
        line = np.asarray(line, float) + shift
        n = len(line)
        side = np.array([0.0, 1.0, 0.0])
        pts, uv, col = [], [], []
        for i in range(n):
            t = unit(line[min(i + 1, n - 1)] - line[max(i - 1, 0)])
            side = unit(side - t * np.dot(side, t))
            other = np.cross(t, side)
            for k in range(sides + 1):
                a = 2 * math.pi * k / sides
                pts.append(tuple(line[i] + thick[i] * (math.cos(a) * side + math.sin(a) * other)))
                uv.append(self.on(patch, i / (n - 1), k / sides))
                col.append((reds[i] if reds is not None else red, kind, blue))
        self.add(pts, uv, col, self.grid(n, sides + 1), normals=unit(np.array([(p[2] - line[i // (sides + 1)][2], p[1] - line[i // (sides + 1)][1], p[0] - line[i // (sides + 1)][0]) for i, p in enumerate(pts)])))

    def build_eye(self, x, y, r, bulge, sides, forward, up):
        a = float(self.turn_at(x, y))
        d = 1e-3
        at = lambda xx, aa: np.array([xx, *(float(q) for q in self.section(np.array(xx), np.array(aa)))])
        here = at(x, a)
        n = unit(np.cross(at(x, a + d) - at(x, a - d), at(x + d, a) - at(x - d, a)))
        if n[2] < 0:
            n = -n
        n = unit(n + np.array([-forward, up, 0.55]))
        s = unit(np.cross(np.array([0.0, 1.0, 0.0]), n))
        t = np.cross(n, s)
        here = here - n * r * 0.10
        pts, uv, nor = [here + n * r * bulge], [self.on("eye", 0.5, 0.5)], [n]
        steps = ((0.42, 0.90), (0.76, 0.58), (1.0, 0.0), (1.10, -0.30))
        for q, h in steps:
            for k in range(sides):
                b = 2 * math.pi * k / sides
                way = math.cos(b) * s + math.sin(b) * t
                pts.append(here + way * r * q + n * r * bulge * h)
                uv.append(self.on("eye", 0.5 - 0.5 * math.cos(b) * q / 1.1, 0.5 - 0.5 * math.sin(b) * q / 1.1))
                nor.append(unit(n + way * q * 0.95))
        f = [(0, 1 + k, 1 + (k + 1) % sides) for k in range(sides)]
        for i in range(len(steps) - 1):
            for k in range(sides):
                p, q = 1 + i * sides + k, 1 + i * sides + (k + 1) % sides
                f += [(p, p + sides, q + sides), (p, q + sides, q)]
        for m in (1, -1):
            self.add([(p[0], p[1], p[2] * m) for p in pts], uv, [(0, EYE, 0)] * len(pts), f, (m, 0, 0),
                     normals=np.array([(q[2] * m, q[1], q[0]) for q in nor]))

    def build_fin(self, fin):
        k = np.linspace(0, 1, fin.rows + 1)
        u = np.repeat(fin.cu[None], len(k), 0)
        v = k[:, None] * fin.cv[None]
        x, y, o = fin.at(self, u, v)
        rx, ry, ro = fin.at(self, u, 0 * v)
        far = np.sqrt((x - rx) ** 2 + (y - ry) ** 2 + (o - ro) ** 2) / FAR
        uv = [self.on(fin.like or fin.name, a, b) for a, b in zip(u.ravel(), v.ravel())]
        col = [(min(d, 1.0), fin.kind, a) for d, a in zip(far.ravel(), u.ravel())]
        pts = np.stack([x.ravel(), y.ravel(), o.ravel()], 1)
        faces = self.grid(*u.shape)
        self.add(pts, uv, col, faces, (1, 0, 0))
        if fin.both:
            self.add(pts * [1, 1, -1], uv, col, faces, (-1, 0, 0))

    def finish(self):
        """Joins the pieces, works out the normals, and turns every face the way its normals point."""
        v, f = np.concatenate(self.v), np.concatenate(self.f)
        fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        names = {}
        group = np.concatenate([np.full(k, names.setdefault(g, len(names))) for g, _, k, _ in self.groups])
        key = np.concatenate([np.round(v / self.long, 5), group[:, None]], 1)
        _, same = np.unique(key, axis=0, return_inverse=True)
        same = same.ravel()
        total = np.zeros((same.max() + 1, 3))
        for k in range(3):
            np.add.at(total, same[f[:, k]], fn)
        n = unit(total[same])
        for _, at, k, given in self.groups:
            if given is not None:
                n[at:at + k] = given
        wrong = np.einsum("ij,ij->i", fn, n[f].sum(1)) < 0
        f[wrong] = f[wrong][:, ::-1]
        self.V, self.N, self.T, self.C, self.F = v, n, np.concatenate(self.t), np.concatenate(self.c), f

    # ---- the picture

    def pack(self):
        """Gives every part its own patch of the picture: the body across the top, the rest in rows below it."""
        w, h = self.size
        s = w / 512.0
        want = [("body", w, self.body_high)]
        rest = [(f.name, *(f.size or (int(120 * s), int(84 * s)))) for f in self.fins if not f.like]
        rest += [("eye", int(24 + 32 * s), int(24 + 32 * s))]
        if self.jaw:
            rest += [("mouth", int(40 + 32 * s), int(28 + 18 * s)), ("tooth", 16, 16)]
            if self.jaw["lips"] > 0:
                rest += [("lip", int(40 + 32 * s), int(16 + 8 * s))]
        rest += self.more
        self.spots_for = {"body": (0, 0, w, self.body_high)}
        floor = np.full(w, self.body_high)  # how far down each column of dots is used
        for title, pw, ph in sorted(rest, key=lambda r: -r[2]):
            y, x = min((int(floor[x:x + pw].max()), x) for x in range(0, w - pw + 1, 2))
            if y + ph > h:
                raise SystemExit(f"{self.name}: no room in the picture for {title} ({y + ph} of {h})")
            self.spots_for[title] = (x, y, pw, ph)
            floor[x:x + pw] = y + ph

    more = ()
    EDGE = 3  # dots round each patch that only repeat its rim, so neighbours never bleed in

    def on(self, patch, u, v):
        x, y, w, h = self.spots_for[patch]
        e = self.EDGE
        return ((x + e + float(u) * (w - 2 * e)) / self.size[0], 1.0 - (y + e + float(v) * (h - 2 * e)) / self.size[1])

    def table(self, patch):
        """u and v for every dot of a patch, painted SS times larger."""
        _, _, w, h = self.spots_for[patch]
        e = self.EDGE
        u = np.clip(((np.arange(w * SS) + 0.5) / SS - e) / (w - 2 * e), 0, 1)
        v = np.clip(((np.arange(h * SS) + 0.5) / SS - e) / (h - 2 * e), 0, 1)
        return np.meshgrid(u, v)

    def body_spots(self):
        u, v = self.table("body")
        xs = u[0] * self.end
        f = 1 - v[:, 0]
        a = np.linspace(0, math.pi, 121)
        yy, oo, rr = np.zeros(u.shape), np.zeros(u.shape), np.zeros(u.shape)
        for i, x in enumerate(xs):
            y, o = self.section(np.full(121, x), a)
            run = np.concatenate([[0], np.cumsum(np.hypot(np.diff(y), np.diff(o)))])
            k = run / max(run[-1], 1e-9)
            yy[:, i], oo[:, i] = np.interp(f, k, y), np.interp(f, k, o)
            rr[:, i] = f * run[-1] - np.interp(math.pi / 2, a, run)
        return Spots("body", u * self.end, yy, oo, rr, 1 - v, None, self.end / self.spots_for["body"][2])

    def fin_spots(self, fin):
        u, v = self.table(fin.name)
        x, y, o = fin.at(self, u, v)
        _, _, w, h = self.spots_for[fin.name]
        d = 1e-3
        a, b = fin.at(self, np.clip(u + d, 0, 1), v), fin.at(self, np.clip(u - d, 0, 1), v)
        spread = np.sqrt(sum((p - q) ** 2 for p, q in zip(a, b))) / np.maximum(np.clip(u + d, 0, 1) - np.clip(u - d, 0, 1), 1e-6)
        a, b = fin.at(self, u, np.clip(v + d, 0, 1)), fin.at(self, u, np.clip(v - d, 0, 1))
        high = np.sqrt(sum((p - q) ** 2 for p, q in zip(a, b))) / np.maximum(np.clip(v + d, 0, 1) - np.clip(v - d, 0, 1), 1e-6)
        edge = np.clip(v / np.maximum(np.interp(u, fin.cu, fin.cv), 0.02), 0, 1)
        s = Spots(fin.name, x, y, o, None, v, u, float(np.clip(np.median(np.maximum(spread / w, high / h)), 0.0004, 0.01)), spread, edge)
        s.high = high
        return s

    def picture(self):
        w, h = self.size
        art = np.zeros((h * SS, w * SS, 3))

        def put(patch, rgb):
            x, y, pw, ph = self.spots_for[patch]
            art[y * SS:(y + ph) * SS, x * SS:(x + pw) * SS] = rgb
        body = self.body_spots()
        self.paint(body)
        self.sockets(body)
        art[:] = body.rgb.mean((0, 1))
        put("body", body.rgb)
        for fin in self.fins:
            if not fin.like:
                s = self.fin_spots(fin)
                self.paint(s)
                put(fin.name, s.rgb)
        put("eye", self.eye_picture())
        if self.jaw:
            u, v = self.table("mouth")
            deep = np.asarray(self.jaw["inside"], float)
            c = deep * (1.15 - 0.95 * smooth(0.2, 1.0, u))[..., None]
            tongue = np.hypot((u - 0.30) / 0.34, (v - 0.25) / 0.12)
            c = np.where((tongue < 1)[..., None], np.clip(deep * 1.7 + 0.10, 0, 1), c)
            c = np.where((np.abs(tongue - 1) < 0.12)[..., None], INK, c)
            ribs = (v > 0.5) & (np.mod(u * 9, 1) < 0.22)
            put("mouth", np.where(ribs[..., None], c * 0.6, c))
            u, v = self.table("tooth")
            put("tooth", np.where((v < 0.30)[..., None], np.array([0.80, 0.70, 0.52]), np.array([0.97, 0.95, 0.87])))
            if self.jaw["lips"] > 0:
                u, v = self.table("lip")
                c = np.asarray(self.jaw["lip_colour"] or (0.7, 0.6, 0.5), float)
                lit = 0.72 + 0.28 * (np.abs(v - 0.30) < 0.16) + 0.30 * (np.abs(v - 0.27) < 0.05) * (np.abs(u - 0.5) < 0.40)
                lines = (np.mod(u * 26 + 0.3 * np.sin(v * 9), 1) < 0.10) & (v > 0.45)
                put("lip", np.clip(np.where(lines[..., None], INK, c * lit[..., None]), 0, 1))
        for title, _, _ in self.more:
            u, v = self.table(title)
            put(title, self.extra(title, u, v))
        art = art.reshape(h, SS, w, SS, 3).mean((1, 3))
        return np.clip(art, 0, 1)

    extra = None

    def sockets(self, p):
        """Ink and shade round the eyes, painted on the skin."""
        for x, y, r, *_ in self.eyes:
            d = np.hypot(p.wx - x, p.wy - y) - r
            p.tone(0.62, smooth(r * 0.85, r * 0.25, d))
            p.fill(INK, p.soft(np.abs(d) - r * 0.13))
            if self.iris.get("brow"):
                b = self.iris["brow"]
                p.stroke([(x - r * 1.45, y + r * 0.55), (x - r * 0.4, y + r * 1.22), (x + r * 1.35, y + r * 1.02)], r * b, thin=(0.3, 1.0, 0.2))

    def eye_picture(self):
        u, v = self.table("eye")
        i = self.iris
        dx, dy = (u - 0.5) * 2.2, (v - 0.5) * 2.2  # 1 is the rim of the eye
        r = np.hypot(dx, dy)
        px = 2.2 * 1.3 / self.spots_for["eye"][2]
        soft = lambda d: np.clip(0.5 - d / px, 0, 1)[..., None]
        c = np.zeros(u.shape + (3,)) + np.asarray(i["colour"], float)
        c = c * (0.62 + 0.38 * np.clip((r - i["pupil"]) / max(0.92 - i["pupil"], 0.05) * 1.5, 0, 1)[..., None])
        c = np.where((dy < -0.18)[..., None], c * 0.80, c)  # shade under the brow
        flecks = 0.5 + 0.5 * np.sin(np.arctan2(dy, dx) * 17 + 2 * np.sin(np.arctan2(dy, dx) * 5))
        c = c * (1 - 0.22 * (flecks > 0.72) * (r > i["pupil"]))[..., None]
        c = c * (1 - soft(np.abs(r - 0.90) - 0.045)) + np.asarray(i["ring"], float) * soft(np.abs(r - 0.90) - 0.045)
        p = np.hypot(dx / i["slit"], dy) - i["pupil"]
        gold = np.clip(np.asarray(i["colour"], float) * 1.35 + 0.12, 0, 1)
        c = c * (1 - soft(np.abs(p) - 0.075)) + gold * soft(np.abs(p) - 0.075)
        c = c * (1 - soft(p)) + np.array([0.012, 0.012, 0.020]) * soft(p)
        c = c * (1 - soft(0.95 - r)) + INK * soft(0.95 - r)
        return c


# ---------------------------------------------------------------- saving

## Numbers for the shader that go with each fish. shaders/fish.gdshaderinc says what each one does.
DIALS = {
    "sway": [0.012, -0.060, 0.130, 0.95],  # how far the body swings: at the nose, then the two numbers that grow it to the tail, and how many waves fit along it
    "beat": 1.0,         # how fast its tail beats next to other fish
    "row": 0.0,          # how much it paddles with its side fins
    "flutter": 1.0,      # how loose its fins are
    "shine": 0.35,       # wet glint
    "silver": 0.0,       # flash of a silver side
    "wing": [0.0, 0.0],  # for rays: how far the edges of the disc rise, and how many waves run along them
}


def save(fish, folder):
    """Builds a fish and writes its three files. folder is the game's own folder, the one with project.godot in it."""
    fish.build()
    name = "fish_" + fish.name
    with open(f"{folder}/assets/models/{name}.obj", "w") as o:
        for p, c in zip(fish.V, fish.C):
            o.write("v %.5f %.5f %.5f %.3f %.3f %.3f\n" % (*p, *c))
        for t in fish.T:
            o.write("vt %.5f %.5f\n" % tuple(t))
        for n in fish.N:
            o.write("vn %.3f %.3f %.3f\n" % tuple(n))
        o.write("s 1\n")
        for a, b, c in fish.F[:, ::1] + 1:
            o.write(f"f {a}/{a}/{a} {b}/{b}/{b} {c}/{c}/{c}\n")
    art = fish.picture()
    Image.fromarray((art * 255 + 0.5).astype(np.uint8)).save(f"{folder}/assets/textures/{name}.webp", quality=88, method=6)
    os.makedirs(f"{folder}/workshop/fish", exist_ok=True)
    m = {k: v for k, v in fish.moves.items()}
    m["long"] = fish.long
    if fish.jaw:
        cx, cy = fish.jaw["corner"]
        m["hinge"] = [0.0, round(cy * fish.long, 5), round((cx - 0.5) * fish.long, 5)]
        m["opens"] = fish.jaw["opens"]
        m["lifts"] = fish.jaw["lifts"]
    for f in fish.fins:
        if f.kind == PECTORAL:
            x, y, o = f.at(fish, np.array([0.35]), np.array([0.0]))
            m["shoulder"] = [round(float(o[0]) * fish.long, 5), round(float(y[0]) * fish.long, 5), round((float(x[0]) - 0.5) * fish.long, 5)]
    lo, hi = fish.V.min(0), fish.V.max(0)
    m["box"] = [round(float(q), 4) for q in (*lo, *(hi - lo))]
    json.dump(m, open(f"{folder}/workshop/fish/{fish.name}.json", "w"), indent="\t")
    size = os.path.getsize(f"{folder}/assets/textures/{name}.webp") / 1024
    print(f"{fish.name:14s} {len(fish.F):5d} triangles   picture {fish.size[0]} x {fish.size[1]}, {size:.0f} KB")
    return art


# ---------------------------------------------------------------- a quick look, without the game

def view(fish, art, turn=0.0, tilt=0.0, wide=640, high=360, zoom=0.86, gape=0.0, back=(0.55, 0.66, 0.68), roll=0.0):
    """Draws the fish the way the game does, near enough: three steps of light and a pen line round it. Nose to the left at turn 0."""
    v, n, c = fish.V.copy(), fish.N.copy(), fish.C
    if gape > 0 and fish.jaw:
        cx, cy = fish.jaw["corner"]
        h = np.array([cy * fish.long, (cx - 0.5) * fish.long])
        kind = c[:, 1]
        jaw = np.where(kind < 0.45, c[:, 0], 0.0)
        fore = smooth(h[1], h[1] - 0.05 * fish.long, v[:, 2]) * (jaw <= 0)
        a = np.radians(-jaw * fish.jaw["opens"] + fore * fish.jaw["lifts"]) * gape
        ry, rz = v[:, 1] - h[0], v[:, 2] - h[1]
        v[:, 1], v[:, 2] = h[0] + ry * np.cos(a) - rz * np.sin(a), h[1] + ry * np.sin(a) + rz * np.cos(a)
    a, b = math.radians(turn), math.radians(tilt)
    # the camera looks at its right side: nose (-z) to the left means the camera is at -x. Mirror so that both read well.
    right, up, to = np.array([0, 0, 1.0]), np.array([0, 1.0, 0]), np.array([-1.0, 0, 0])
    ry = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
    right, to = ry @ right, ry @ to
    up2 = up * math.cos(b) - to * math.sin(b)
    to = to * math.cos(b) + up * math.sin(b)
    up = up2
    m = np.stack([right, up, to])
    p, q = v @ m.T, n @ m.T
    s = zoom * min(high / (np.ptp(p[:, 1]) + 1e-9), wide / (np.ptp(p[:, 0]) + 1e-9))
    mid = (p.max(0) + p.min(0)) * 0.5
    sx, sy = (p[:, 0] - mid[0]) * s + wide / 2, high / 2 - (p[:, 1] - mid[1]) * s
    deep = np.full((high, wide), -1e9)
    out = np.zeros((high, wide, 3)) + np.asarray(back)
    light = unit(np.array([-0.45, 0.70, 0.55]))
    th, tw = art.shape[:2]
    for f in fish.F:
        x, y = sx[f], sy[f]
        x0, x1, y0, y1 = max(int(x.min()), 0), min(int(x.max()) + 2, wide), max(int(y.min()), 0), min(int(y.max()) + 2, high)
        if x0 >= x1 or y0 >= y1:
            continue
        area = (x[1] - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (y[1] - y[0])
        if abs(area) < 1e-9:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        w1 = ((gx - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (gy - y[0])) / area
        w2 = ((x[1] - x[0]) * (gy - y[0]) - (gx - x[0]) * (y[1] - y[0])) / area
        w0 = 1 - w1 - w2
        ok = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6)
        z = w0 * p[f[0], 2] + w1 * p[f[1], 2] + w2 * p[f[2], 2]
        ok &= z > deep[y0:y1, x0:x1]
        if not ok.any():
            continue
        t = w0[..., None] * fish.T[f[0]] + w1[..., None] * fish.T[f[1]] + w2[..., None] * fish.T[f[2]]
        nn = unit(w0[..., None] * q[f[0]] + w1[..., None] * q[f[1]] + w2[..., None] * q[f[2]])
        nn = np.where(nn[..., 2:3] < 0, -nn, nn)
        px = art[np.clip(((1 - t[..., 1]) * th).astype(int), 0, th - 1), np.clip((t[..., 0] * tw).astype(int), 0, tw - 1)]
        l = nn @ light
        fin = 0.35 < fish.C[f[0], 1] < 0.95
        if fin:
            l = np.maximum(l, 0.35)
        lit = 0.52 + 0.33 * smooth(-0.02, 0.06, l) + 0.27 * smooth(0.52, 0.58, l)
        col = np.clip(px * lit[..., None], 0, 1)
        if fish.C[f[0], 1] > 0.95:
            col = np.where((nn @ unit(np.array([-0.25, 0.42, 0.87])) > 0.985)[..., None], 1.0, col)
        out[y0:y1, x0:x1][ok] = col[ok]
        deep[y0:y1, x0:x1][ok] = z[ok]
    d = np.where(deep < -1e8, -fish.long, deep)
    step = fish.long * 0.030
    line = np.zeros(d.shape, bool)
    for ax in (0, 1):
        g = np.abs(np.diff(d, axis=ax)) > step
        line |= np.pad(g, ((0, 1), (0, 0)) if ax == 0 else ((0, 0), (0, 1))) | np.pad(g, ((1, 0), (0, 0)) if ax == 0 else ((0, 0), (1, 0)))
    out[line] = INK
    return out


def look(fishes, file, wide=640, high=360):
    """One picture of some fish that have been saved: each from the side, from the front, from above and with its mouth open."""
    rows = []
    for fish, art in fishes:
        rows.append(np.concatenate([
            view(fish, art, 0, 0, wide, high),
            view(fish, art, -38, 12, wide * 3 // 4, high, gape=1.0 if fish.jaw else 0.0),
            np.concatenate([view(fish, art, -90, 0, wide * 3 // 8, high // 2), view(fish, art, 0, 89, wide * 3 // 8, high - high // 2)], 0)], 1))
    Image.fromarray((np.clip(np.concatenate(rows, 0), 0, 1) * 255).astype(np.uint8)).save(file)
