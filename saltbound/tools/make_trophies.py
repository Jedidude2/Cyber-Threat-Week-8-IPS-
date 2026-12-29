"""Build what goes with the treasure and can't be scanned: the ship's bell, bottles with maps in them, coins and small finds, and the sand round a hole.

Usage:  python make_trophies.py <models folder> <textures folder> <a serif font file> [name ...]
"""
import math
import os
import random
import sys
import numpy as np
from meshkit import Mesh, rot, unit
from make_things import boards, lash, lathe, pole, ring

BRASS = (0.93, 0.68, 0.26)
PAPER = (0.88, 0.78, 0.58)
CORK = (0.74, 0.54, 0.34)


def spun(m, profile, sides, color=(1, 1, 1), inwards=False):
    """Like lathe, but its picture is a sheet wrapped once round it: across is down the side, up and down is all the way round."""
    rings, far = [], [0.0]
    for i, (r, y) in enumerate(profile):
        if i:
            far.append(far[-1] + math.hypot(r - profile[i - 1][0], y - profile[i - 1][1]))
        rings.append([np.array([r * math.cos(a), y, r * math.sin(a)]) for a in (2 * math.pi * k / sides for k in range(sides + 1))])
    part = Mesh()
    part.loft(rings, [f / far[-1] for f in far], [k / sides for k in range(sides + 1)], color, caps=False, closed=False)
    # which way does it face?
    a, b, c = (np.asarray(part.v[i]) for i in part.f[0][:3])
    out = np.dot(np.cross(b - a, c - a), a * np.array([1, 0, 1])) > 0
    if out == inwards:
        part.f = [tuple(reversed(f)) for f in part.f]
        part.t = [tuple(reversed(t)) for t in part.t]
    return m.merge(part)


# ---------------------------------------------------------------- the bell

BELL = [(0.018, 0.334), (0.060, 0.330), (0.098, 0.316), (0.122, 0.294), (0.134, 0.264), (0.1405, 0.244), (0.1445, 0.240), (0.1445, 0.232), (0.1415, 0.227), (0.147, 0.180), (0.156, 0.125),
        (0.170, 0.082), (0.1755, 0.079), (0.178, 0.070), (0.1755, 0.064), (0.186, 0.044), (0.203, 0.022), (0.212, 0.010), (0.211, 0.001), (0.200, 0.000)]


def bell():
    """Hangs from its crown. The middle of the lip is at height 0."""
    m = Mesh()
    spun(m, BELL, 30)
    spun(m, [(0.200, 0.000), (0.176, 0.045), (0.152, 0.110), (0.138, 0.200), (0.118, 0.270), (0.060, 0.300), (0.004, 0.304)], 24, (0.42, 0.36, 0.30), inwards=True)
    for x in (-1, 1):   # the crown it hangs by
        m.tube([(0.030 * x, 0.326, 0), (0.036 * x, 0.350, 0), (0.026 * x, 0.378, 0), (0.0, 0.388, 0)], [0.013, 0.011, 0.011, 0.011], 7, 0.3, color=(0.9, 0.9, 0.9))
    return m, 40


def bell_clapper():
    m = Mesh()
    m.tube([(0, 0.0, 0), (0, -0.14, 0), (0, -0.205, 0)], [0.008, 0.009, 0.013], 7, 0.5, color=(0.45, 0.42, 0.40))
    part = Mesh()
    lathe(part, [(0.003, -0.262), (0.022, -0.256), (0.031, -0.236), (0.028, -0.214), (0.010, -0.202)], 10, (0.45, 0.42, 0.40))
    m.merge(part)
    return m, 45


def bell_rope():
    """The plaited rope you ring it by."""
    m = Mesh()
    pts = [(0.004 * math.sin(t * 9), -0.262 - 0.115 * t, 0.004 * math.cos(t * 7)) for t in np.linspace(0, 1, 7)]
    m.tube(pts, [0.008, 0.012, 0.013, 0.013, 0.013, 0.012, 0.009], 6, 6.0)
    lash(m, (0, -0.300, 0), (0, 1, 0), 0.011, 3, 0.006)
    lash(m, (0, -0.372, 0), (0, 1, 0), 0.010, 4, 0.006)
    return m, 100


def bell_picture(path, font, w=512, h=1024):
    """Brass gone brown and green in the sea, rubbed bright on the high places, with the ship's name cut into it."""
    from PIL import Image, ImageDraw, ImageFont, ImageFilter
    from ink_treasure import smooth
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    blot = smooth(31, h, 7)[:, :w] * 0.55 + smooth(32, h, 19)[:, :w] * 0.30 + smooth(33, h, 60)[:, :w] * 0.15
    step = np.round(np.clip(blot, 0, 1) * 5) / 5
    c = np.array([0.80, 0.56, 0.22]) * (0.72 + 0.42 * step)[..., None]
    green = np.clip((smooth(34, h, 9)[:, :w] * 0.7 + smooth(35, h, 33)[:, :w] * 0.3 - 0.56) / 0.05, 0, 1)
    c = c * (1 - 0.75 * green[..., None]) + np.array([0.30, 0.52, 0.42]) * (0.75 * green)[..., None]
    pen = Image.new("L", (h * 2, w * 2), 0)   # lying down: x runs round the bell, y runs down its side
    d = ImageDraw.Draw(pen)
    far = [0.0]
    for a, b in zip(BELL, BELL[1:]):
        far.append(far[-1] + math.hypot(a[0] - b[0], a[1] - b[1]))
    for i in (4, 5, 7, 8, 11, 12, 14, 16):   # lines beside the raised bands
        y = far[i] / far[-1] * w * 2
        d.line([(0, y), (h * 2, y)], fill=190, width=5)
    big = ImageFont.truetype(font, 128)
    small = ImageFont.truetype(font, 62)
    for side in (0.25, 0.75):   # once on each side
        x, y = h * 2 * side, (far[8] + far[11]) / 2 / far[-1] * w * 2
        for words, f, dy in (("CORMORANT", big, -28), ("1974", small, 66)):
            box = d.textbbox((0, 0), words, font=f)
            d.text((x - (box[2] - box[0]) / 2 - box[0], y + dy - (box[3] - box[1]) / 2 - box[1]), words, font=f, fill=255)
    ink = np.asarray(pen.filter(ImageFilter.GaussianBlur(1.0)).resize((h, w), Image.LANCZOS)).astype(np.float32) / 255
    ink = np.rot90(ink[:, ::-1], 1)   # so that it reads the right way round on the bell
    ink = ink * (0.55 + 0.45 * (smooth(36, h, 40)[:, :w] > 0.32))
    light = np.roll(ink, (0, 2), (0, 1))
    c = np.clip(c + (np.clip(light - ink, 0, 1) * 0.35)[..., None], 0, 1) * (1 - 0.88 * ink)[..., None]
    dice = np.random.default_rng(4)
    scratch = Image.new("L", (w * 2, h * 2), 0)
    d = ImageDraw.Draw(scratch)
    for i in range(70):
        x, y, a, long = dice.uniform(0, w * 2), dice.uniform(0, h * 2), dice.normal(1.3, 0.5), dice.uniform(14, 90)
        d.line([(x, y), (x + math.cos(a) * long, y + math.sin(a) * long)], fill=int(dice.choice([90, 130, 200])), width=int(dice.choice([2, 3, 4])))
    s = np.asarray(scratch.filter(ImageFilter.GaussianBlur(0.8)).resize((w, h), Image.LANCZOS)).astype(np.float32) / 255
    c = c * (1 - 0.6 * s)[..., None]
    Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).save(path, quality=88, method=6)
    print("bell picture %d KB" % (os.path.getsize(path) // 1024))


# ---------------------------------------------------------------- a bottle with a map in it

def map_bottle():
    """Stands on its base. Its cork is a mesh of its own."""
    m = Mesh()
    lathe(m, [(0.002, 0.018), (0.024, 0.004), (0.034, 0.000), (0.0385, 0.006), (0.0390, 0.160), (0.0375, 0.182), (0.0285, 0.212), (0.0175, 0.234), (0.0150, 0.262),
              (0.0150, 0.286), (0.0185, 0.288), (0.0185, 0.300), (0.0150, 0.302)], 14, caps=False)
    return m, 45


def cork():
    m = Mesh()
    lathe(m, [(0.0120, 0.276), (0.0140, 0.300), (0.0150, 0.318), (0.0135, 0.322)], 10, CORK)
    return m, 45


def map_roll():
    """The map as it sits in the bottle."""
    m = Mesh()
    rings = []
    for y in (0.020, 0.075, 0.130, 0.186):
        r = 0.0185 + 0.0015 * math.sin(y * 40)
        rings.append([np.array([(r + 0.0022 * k / 12) * math.cos(a), y + 0.004 * math.sin(a * 2 + y * 9), (r + 0.0022 * k / 12) * math.sin(a)]) for k, a in enumerate(np.linspace(0, 2 * math.pi, 12, endpoint=False))])
    m.loft(rings, [0, 0.3, 0.6, 0.9], [k / 12 for k in range(13)], PAPER)
    m.tube(ring((0, 0.104, 0), (0.1, 1, 0.05), 0.0212, 12), 0.0022, 4, 6.0, color=(0.62, 0.20, 0.14), loop=True)
    return m, 50


# ---------------------------------------------------------------- small finds

def coin_on(m, at, tilt=0.0, spin=0.0, radius=0.0150, sides=12, color=(1, 1, 1), plain=False):
    part = Mesh()
    t = radius * 0.10
    lathe(part, [(radius, -t * 1.3), (radius, t * 1.3)] if plain else
          [(radius * 0.80, -t), (radius * 0.86, -t * 1.5), (radius, -t * 1.3), (radius, t * 1.3), (radius * 0.86, t * 1.5), (radius * 0.80, t)], sides, color)
    return m.merge(part, rot("y", spin) @ rot("x", tilt), at)


def coin():
    m = Mesh()
    coin_on(m, (0, 0, 0), sides=18)
    # a worn head on one side, a ship on the other
    m.tube([(-0.0015, 0.0012, 0.0050), (0.0010, 0.0016, 0.0015), (0.0004, 0.0016, -0.0035), (-0.0018, 0.0012, -0.0065)], [0.0030, 0.0040, 0.0042, 0.0022], 6, 3.0)
    return m, 40


def coin_heap():
    """Coins in a chest, heaped against its sides. The middle of the heap is at the origin."""
    m, dice = Mesh(), random.Random(12)
    dome = []
    for t in np.linspace(0, 1, 6):
        r = 0.05 + 0.95 * t
        dome.append([np.array([0.205 * r * math.cos(a) * (1.0 - 0.05 * math.sin(a * 3)), 0.055 * (1 - t ** 1.7) - 0.012, 0.100 * r * math.sin(a)]) for a in np.linspace(0, 2 * math.pi, 16, endpoint=False)])
    m.loft(dome, [0, 0.2, 0.4, 0.6, 0.8, 1.0], [k / 16 for k in range(17)], (0.42, 0.36, 0.30), caps=True)
    for i in range(74):
        a, r = dice.uniform(0, 2 * math.pi), math.sqrt(dice.random())
        x, z = 0.200 * r * math.cos(a), 0.096 * r * math.sin(a)
        y = 0.055 * (1 - r ** 1.7) - 0.004 + dice.uniform(0, 0.008)
        shade = dice.uniform(0.75, 1.1)
        coin_on(m, (x, y, z), dice.gauss(0, 24), dice.uniform(0, 360), 0.0165, 9, (shade, shade * dice.uniform(0.92, 1.0), shade * dice.uniform(0.7, 1.0)), True)
    return m, 40


def coins_few():
    """Three old coins, for the picture in your bag and for lying in the sand."""
    m = Mesh()
    coin_on(m, (0.000, 0.0022, 0.000), 2, 10, 0.016, 16)
    coin_on(m, (0.019, 0.0040, 0.009), 14, 70, 0.016, 16, (0.92, 0.88, 0.80))
    coin_on(m, (-0.006, 0.0078, 0.014), -12, 140, 0.016, 16, (1.06, 1.04, 1.0))
    return m, 40


def gold_ring():
    m = Mesh()
    m.tube(ring((0, 0.0112, 0), (0, 0, 1), 0.0100, 18), 0.0017, 7, 3.0, color=(1, 1, 1), loop=True)
    m.tube([(0, 0.0205, 0), (0, 0.0232, 0)], [0.0030, 0.0046], 7, 3.0)
    return m, 60


def ring_stone():
    m = Mesh()
    lathe(m, [(0.0030, 0.0226), (0.0050, 0.0246), (0.0034, 0.0268)], 7, (0.80, 0.10, 0.14), 3.0)
    return m, 20


def medal():
    """A round medal, lying down with its face up."""
    m = Mesh()
    lathe(m, [(0.0165, -0.0012), (0.0190, -0.0016), (0.0205, 0.0), (0.0190, 0.0016), (0.0165, 0.0010)], 20, (1, 1, 1))
    for k in range(5):   # a star
        a = math.radians(90 + 72 * k)
        p = [np.array([0.0135 * math.cos(a), 0.0014, -0.0135 * math.sin(a)]), np.array([0.0052 * math.cos(a + 0.628), 0.0014, -0.0052 * math.sin(a + 0.628)]),
             np.array([0.0, 0.0034, 0.0]), np.array([0.0052 * math.cos(a - 0.628), 0.0014, -0.0052 * math.sin(a - 0.628)])]
        m.add(p, [(0, 1, 2), (0, 2, 3)], [((0, 0), (0.1, 0), (0.1, 0.1)), ((0, 0), (0.1, 0.1), (0, 0.1))], (1.1, 1.08, 1.0))
    m.tube(ring((0, 0, -0.0225), (0, 1, 0), 0.0032, 9), 0.0010, 5, 3.0, loop=True)
    return m, 35


def medal_ribbon():
    m = Mesh()
    for x, w, c in ((-0.0085, 0.0045, (0.13, 0.24, 0.52)), (-0.0030, 0.0035, (0.92, 0.88, 0.78)), (0.0030, 0.0055, (0.72, 0.16, 0.14)), (0.0078, 0.0035, (0.92, 0.88, 0.78)), (0.0118, 0.0038, (0.13, 0.24, 0.52))):
        pts = [(-0.0240, 0.0006), (-0.0330, 0.0030), (-0.0440, 0.0016), (-0.0560, 0.0024)]
        for side in (1, -1):
            v = [np.array([x + s * w / 2, y + 0.0004 * side, z]) for z, y in pts for s in (-1, 1)]
            f = [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) if side < 0 else (i * 2, i * 2 + 2, i * 2 + 3, i * 2 + 1) for i in range(3)]
            m.add(v, f, [((0, i / 3), (0.1, i / 3), (0.1, i / 3 + 0.3), (0, i / 3 + 0.3)) for i in range(3)], c)
    return m, 20


def shark_tooth():
    """Lies flat. The point is towards -z."""
    m = Mesh()
    side = [(0.0, -0.0270), (0.0032, -0.0160), (0.0075, -0.0050), (0.0125, 0.0020), (0.0140, 0.0050), (0.0128, 0.0095), (0.0060, 0.0088), (0.0, 0.0066)]
    edge = [np.array([x, 0, z]) for x, z in side] + [np.array([-x, 0, z]) for x, z in reversed(side[1:-1])]
    n = len(edge)
    for up in (1, -1):
        mid = [np.array([p[0] * 0.45, up * (0.0040 if p[2] > 0.0 else 0.0032), p[2] * 0.72 - 0.001]) for p in edge]
        v = edge + mid + [np.array([0, up * 0.0048, 0.001])]
        cols = [(0.93, 0.92, 0.86) if p[2] < 0.001 else (0.60, 0.50, 0.38) for p in edge] * 2 + [(0.86, 0.83, 0.74)]
        f = []
        for i in range(n):
            j = (i + 1) % n
            f += [(i, j, n + j, n + i), (n + i, n + j, 2 * n)]
        if up > 0:
            f = [tuple(reversed(q)) for q in f]
        m.add(v, f, [tuple((float(v[i][0]) * 20, float(v[i][2]) * 20) for i in q) for q in f], cols)
    fix = m.f
    a, b, c = (m.v[i] for i in fix[0][:3])
    if np.cross(b - a, c - a)[1] < 0:
        m.f = [tuple(reversed(q)) for q in m.f]
        m.t = [tuple(reversed(q)) for q in m.t]
    return m, 50


# ---------------------------------------------------------------- the sand round a hole

def sand_lip():
    """Thrown up sand all round a hole. The hole is 1.0 m across."""
    m, dice = Mesh(), random.Random(3)
    n = 40
    wave = [dice.uniform(-1, 1) for _ in range(12)]

    def wob(a, k):
        return sum(wave[(i + k) % 12] * math.sin(a * (i + 2) + i * 1.7 + k) / (i + 2) for i in range(6))
    rings = []
    for r, y, w in ((0.395, -0.10, 0.02), (0.430, 0.012, 0.03), (0.475, 0.062, 0.045), (0.545, 0.058, 0.07), (0.640, 0.024, 0.11), (0.760, -0.035, 0.16)):
        rings.append([np.array([(r + w * wob(a, 0)) * math.cos(a), y * (1.0 + 0.55 * wob(a, 3)) if y > 0 else y, (r + w * wob(a, 0)) * math.sin(a)]) for a in np.linspace(0, 2 * math.pi, n, endpoint=False)])
    cols = [c for y in (0.55, 0.80, 1.0, 1.04, 1.0, 1.0) for c in [(0.0, 0.5, y)] * n]
    part = Mesh()
    part.loft(rings, [0, 0.1, 0.2, 0.3, 0.4, 0.5], [k / n for k in range(n + 1)], np.array(cols), caps=False)
    a, b, c = (np.asarray(part.v[i]) for i in part.f[2 * n][:3])
    if np.cross(b - a, c - a)[1] < 0:
        part.f = [tuple(reversed(f)) for f in part.f]
        part.t = [tuple(reversed(t)) for t in part.t]
    m.merge(part)
    return m, 70


def sand_heap():
    """What came out of it. 1 m across and 0.32 m high at full size."""
    m, dice = Mesh(), random.Random(9)
    n = 26
    wave = [dice.uniform(-1, 1) for _ in range(14)]

    def wob(a, k):
        return sum(wave[(i + k) % 14] * math.sin(a * (i + 1) + i * 2.1 + k) / (i + 1.5) for i in range(7))
    rings = []
    for r, y in ((0.52, -0.06), (0.44, 0.045), (0.34, 0.135), (0.235, 0.220), (0.130, 0.285), (0.045, 0.315)):
        rings.append([np.array([r * (1 + 0.16 * wob(a, 0)) * math.cos(a), y * (1.0 + 0.10 * wob(a, 4)), r * (1 + 0.16 * wob(a, 0)) * math.sin(a)]) for a in np.linspace(0, 2 * math.pi, n, endpoint=False)])
    m.loft(rings, [0, 0.1, 0.2, 0.3, 0.4, 0.5], [k / n for k in range(n + 1)], (0.0, 0.5, 1.0), caps=True)
    for i in range(16):   # clods that rolled down
        a, r = dice.uniform(0, 6.28), dice.uniform(0.40, 0.66)
        s = dice.uniform(0.018, 0.045)
        part = Mesh()
        lathe(part, [(s * 0.5, -s * 0.5), (s, 0.0), (s * 0.6, s * 0.6)], 6, (0.0, 0.5, dice.uniform(0.85, 1.05)))
        m.merge(part, rot("x", dice.uniform(-30, 30)), (r * math.cos(a), s * 0.3, r * math.sin(a)))
    return m, 60


THINGS = {
    "bell": bell, "bell_clapper": bell_clapper, "bell_rope": bell_rope, "map_bottle": map_bottle, "cork": cork, "map_roll": map_roll,
    "coin": coin, "coin_heap": coin_heap, "coins_few": coins_few, "gold_ring": gold_ring, "ring_stone": ring_stone, "medal": medal, "medal_ribbon": medal_ribbon,
    "shark_tooth": shark_tooth, "sand_lip": sand_lip, "sand_heap": sand_heap,
}

if __name__ == "__main__":
    models, textures, font, *names = sys.argv[1:]
    if not names or "bell_picture" in names:
        bell_picture(os.path.join(textures, "bell.webp"), font)
    for name in THINGS:
        if not names or name in names:
            mesh, smooth_at = THINGS[name]()
            path = os.path.join(models, name + ".obj")
            print("%s: %d tris, %d KB" % (name, mesh.save(path, smooth_at), os.path.getsize(path) // 1024))
