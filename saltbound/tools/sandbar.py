"""The sandbar: a long thin crescent of bright sand with one palm, and where everything on it goes.

Everything is in metres from its middle. The hollow side of the crescent looks towards home.
Usage:  python sandbar.py <models folder> <output.json>
"""
import json
import math
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from scipy.spatial import Delaunay
import island as I
from meshkit import Mesh, unit

FLOOR = -11.0
HOME = unit(np.array([130.0, -70.0]))      # which way home is, x and z
MIDDLE, ROUND = 20.0, 31.0                 # the crescent is a piece of a circle this big, whose middle is this far towards home
POOLS = [(-50, -1.2, 1.8), (-56, 1.9, 1.5), (-44, 2.9, 1.2), (-62, -0.6, 1.1)]     # degrees round the crescent, metres out from its spine, size


def turned(x, z):
    """Towards home, and across."""
    return x * HOME[0] + z * HOME[1], -x * HOME[1] + z * HOME[0]


def back(a, b):
    return a * HOME[0] - b * HOME[1], a * HOME[1] + b * HOME[0]


def on_spine(deg, out=0.0):
    """A place on the crescent: degrees round from its middle, and metres towards the open sea."""
    t = math.radians(deg)
    return back(MIDDLE - (ROUND + out) * math.cos(t), (ROUND + out) * math.sin(t))


def smooth_max(a, b, k):
    d = np.clip(0.5 + 0.5 * (a - b) / k, 0, 1)
    return b + (a - b) * d + k * d * (1 - d)


def height(x, z):
    x, z = np.asarray(x, float), np.asarray(z, float)
    wx = x + (I.fbm(x / 13 + 7, z / 13, 2, 201) - 0.5) * 5.0
    wz = z + (I.fbm(x / 13 - 3, z / 13 + 9, 2, 211) - 0.5) * 5.0
    a, b = turned(wx, wz)
    deg = np.degrees(np.arctan2(b, MIDDLE - a))
    out = np.hypot(a - MIDDLE, b) - ROUND
    crest = np.interp(deg, [-84, -74, -60, -40, -18, 4, 26, 44, 60, 70, 76, 84, 92], [-1.0, 0.10, 0.55, 0.80, 1.28, 1.00, 0.72, 0.92, 0.70, 0.15, -0.40, 0.46, -1.0])
    wide = np.interp(deg, [-84, -74, -45, -18, 26, 44, 70, 76, 84, 92], [3.0, 3.8, 6.6, 8.6, 6.4, 7.0, 3.8, 3.2, 4.0, 2.6])
    past = np.radians(np.maximum(np.maximum(-84 - deg, deg - 92), 0)) * ROUND       # beyond the two ends
    far = np.hypot(out, past)
    sea_side = out > 0
    e = far / wide
    slope = np.where(sea_side, 0.15, 0.13)
    more = np.maximum(far - wide, 0)
    sand = np.where(e < 1, np.maximum(crest, 0) * (1 - e ** 1.6), -(slope * more + 0.0085 * more ** 2)) + np.minimum(crest, 0)
    # the flat of shallow sand it stands on
    r = np.hypot(a - 7.0, b * 0.94) + (I.fbm(x / 17, z / 17, 2, 221) - 0.5) * 9.0
    flat = -1.55 - 0.5 * (I.fbm(x / 9, z / 9, 3, 231) - 0.5) - 9.6 * I.step(25.0, 54.0, r)
    h = smooth_max(sand, flat, 0.9)
    h = h + (I.fbm(x / 4.2, z / 4.2, 3, 241) - 0.5) * 0.22 * np.clip((h + 2.0) / 2.0, 0.2, 1)
    for d, o, size in POOLS:
        px, pz = on_spine(d, o)
        q = np.hypot((x - px) * (0.75 + 0.1 * d % 0.5), z - pz) + (I.fbm(x / 1.5, z / 1.5, 2, 251) - 0.5) * 2.4
        bowl = np.where(q < size * 1.1, -0.36 + 0.27 * (q / size) ** 2, -0.033 + 0.30 * (q - size * 1.1))
        h = np.minimum(h, bowl)
    h = h + 0.08 * np.tanh(h / 0.16)
    return np.maximum(h, FLOOR)


def green(x, z):
    """A little green on the hummock by the palm. 0 is sand."""
    px, pz = on_spine(-17, 1.0)
    q = np.hypot((np.asarray(x) - px) / 1.3, np.asarray(z) - pz)
    return np.clip((3.6 - q) / 2.4 + (I.fbm(np.asarray(x) / 1.7, np.asarray(z) / 1.7, 2, 261) - 0.5) * 1.6, 0, 1) * 0.62


def mesh():
    """Small triangles by the water's edge, big ones in the deep."""
    rng = np.random.default_rng(7)
    pts = []
    for lo, hi, step in ((-1.1, 9, 0.95), (-2.6, -1.1, 1.7), (-10.9, -2.6, 3.0)):
        g = np.arange(-66, 66, step)
        X, Z = np.meshgrid(g, g)
        X = X + rng.uniform(-0.3, 0.3, X.shape) * step; Z = Z + rng.uniform(-0.3, 0.3, Z.shape) * step
        H = height(X, Z)
        ok = (H >= lo) & (H < hi)
        pts.append(np.stack([X[ok], Z[ok]], 1))
    ring = []
    for t in np.linspace(0, 2 * math.pi, 90, endpoint=False):      # where it meets the sea bed
        far = 20.0
        while far < 66 and float(height(math.cos(t) * far, math.sin(t) * far)) > FLOOR + 0.02:
            far += 0.5
        ring.append((math.cos(t) * far, math.sin(t) * far))
    p = np.concatenate([*pts, np.array(ring)])
    tri = Delaunay(p).simplices
    y = height(p[:, 0], p[:, 1])
    y[-len(ring):] = FLOOR
    a, b, c = p[tri[:, 0]], p[tri[:, 1]], p[tri[:, 2]]
    turn = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
    tri[turn > 0] = tri[turn > 0][:, ::-1]           # facing up
    tri = tri[y[tri].max(1) > FLOOR + 0.001]
    e = 1.3
    hollow = np.clip(((height(p[:, 0] + e, p[:, 1]) + height(p[:, 0] - e, p[:, 1]) + height(p[:, 0], p[:, 1] + e) + height(p[:, 0], p[:, 1] - e)) / 4 - y) * 2.0, 0, 0.5)
    m = Mesh()
    soil = green(p[:, 0], p[:, 1]) * (y > 0.5)
    m.add([(q[0], h, q[1]) for q, h in zip(p, y)], [tuple(t) for t in tri], [((0, 0),) * 3] * len(tri), [(s, 0, 1 - d) for s, d in zip(soil, hollow)])
    return m


out = {}


def ground_up(x, z, e=0.4):
    n = np.array([float(height(x - e, z) - height(x + e, z)), 2 * e, float(height(x, z - e) - height(x, z + e))])
    return n / np.linalg.norm(n)


def put(name, x, z, yaw=0.0, scale=1.0, sink=0.0, follow=0.0, lean=0.0):
    up = ground_up(x, z) * follow + np.array([0, 1, 0]) * (1 - follow)
    up /= np.linalg.norm(up)
    out.setdefault(name, []).append([round(float(v), 3) for v in (x, float(height(x, z)) - sink, z, yaw, scale, *up, lean)])


def plan():
    rng = np.random.default_rng(31)
    towards = math.degrees(math.atan2(-HOME[1], HOME[0]))       # turning a thing this far points its +x towards home
    put("palm_lean", *on_spine(-17, 0.5), towards + 14, 1.0, 0.0)
    put("umbrella", *on_spine(7, 0.2), towards - 150, 1.25, 0.05)
    put("cooler", *on_spine(3.9, -0.8), towards + 70, 1.12, 0.03, 0.8)
    put("dinghy", *on_spine(39, -2.6), towards + 128, 1.0, 0.0, 0.7)
    put("driftwood_b", *on_spine(-33, 3.4), towards + 60, 1.0, 0.03, 0.9)
    put("driftwood_b", *on_spine(58, 1.6), towards + 160, 0.8, 0.03, 0.9)
    used = [on_spine(d, 0) for d in (-17, 7, 39)]

    def scatter(name, count, low, high, gap, sizes, spread=(-80, 90), reach=9.0, sink=0.0, follow=1.0, names=None, near=None):
        got, tries = [], 0
        while len(got) < count and tries < 6000:
            tries += 1
            if near:
                q = near[rng.integers(len(near))]
                x, z = q[0] + rng.normal(0, 1.7), q[1] + rng.normal(0, 1.7)
            else:
                x, z = on_spine(rng.uniform(*spread), rng.uniform(-reach, reach))
            h = float(height(x, z))
            if not low < h < high or any(math.hypot(x - a, z - b) < gap for a, b in got) or any(math.hypot(x - a, z - b) < 2.2 for a, b in used):
                continue
            got.append((x, z))
            put(names[len(got) % len(names)] if names else name, x, z, rng.uniform(0, 360), rng.uniform(*sizes), sink, follow)
        return got

    scatter("crab_hole", 34, 0.32, 1.0, 1.1, (0.7, 1.25))
    scatter("shell", 46, 0.05, 0.75, 0.6, (0.8, 1.5), names=["shell_cone", "shell_fan", "shell_fan", "shell_spire"])
    scatter("starfish_shore", 9, -0.55, 0.05, 1.6, (0.8, 1.3), sink=0.0)
    pools = [on_spine(d, o) for d, o, s in POOLS]
    for (x, z), (_, _, size) in zip(pools, POOLS):
        for i in range(5):
            t = rng.uniform(0, 6.28)
            put("boulder_" + "cd"[i % 2], x + math.cos(t) * size * 1.35, z + math.sin(t) * size * 1.35, rng.uniform(0, 360), rng.uniform(0.35, 0.75), 0.12, 0.5)
        put("starfish_shore", x + rng.uniform(-0.4, 0.4), z + rng.uniform(-0.4, 0.4), rng.uniform(0, 360), rng.uniform(0.8, 1.1), 0.0, 1.0)
    # the line of weed the last high tide left on the sea side
    for d in np.arange(-62, 66, 1.5):
        o = 0.0
        while float(height(*on_spine(d, o))) > 0.36 and o < 12:
            o += 0.12
        if o > 1.0 and rng.random() < 0.8:
            x, z = on_spine(d + rng.uniform(-0.6, 0.6), o + rng.uniform(-0.25, 0.25))
            put("weed_line", x, z, -math.degrees(math.atan2(HOME[1], HOME[0])) + 90 - d + rng.uniform(-14, 14), rng.uniform(0.75, 1.25), 0.0, 1.0)
    hummock = [on_spine(-17, 1.0), on_spine(-13, 1.6), on_spine(-21, -0.4)]
    scatter("spinifex", 15, 0.8, 2.0, 0.55, (0.7, 1.2), near=hummock, follow=0.4)
    scatter("sea_lettuce", 5, 0.75, 2.0, 1.1, (0.55, 0.95), near=hummock, follow=0.4, sink=0.04)
    scatter("sea_lettuce", 8, 0.62, 2.0, 1.0, (0.40, 0.70), near=[on_spine(24, 0.5), on_spine(50, 0.0)], follow=0.4, sink=0.04)
    for d, o, yaw in ((-26, 1.0, 0), (-8, 2.4, 80), (31, 0.4, 200)):
        put("vine", *on_spine(d, o), yaw, 1.0, 0.0, 1.0)
    spots = {"TreasureSpot1": on_spine(-19, 2.6), "TreasureSpot2": on_spine(50, 0.4)}
    marks = {k: [round(float(x), 3), round(float(height(x, z)), 3), round(float(z), 3)] for k, (x, z) in spots.items()}
    perches = []
    for d in np.arange(40, 90, 3.4):
        for o in (-1.6, 0.9, 2.4):
            x, z = on_spine(d + rng.uniform(-1.2, 1.2), o + rng.uniform(-0.6, 0.6))
            h = float(height(x, z))
            if h > 0.12:
                perches.append([round(float(x), 2), round(h, 2), round(float(z), 2)])
    return {"things": out, "marks": marks, "perches": perches}


if __name__ == "__main__":
    models, where = sys.argv[1:3]
    m = mesh()
    tris = m.save(os.path.join(models, "sandbar.obj"), 180)
    p = plan()
    json.dump(p, open(where, "w"), separators=(",", ":"))
    g = np.linspace(-60, 60, 241); X, Z = np.meshgrid(g, g); H = height(X, Z)
    gx, gz = np.gradient(H, 0.5)
    steep = np.degrees(np.arctan(np.hypot(gx, gz)))
    print(f"sandbar: {tris} tris, {os.path.getsize(os.path.join(models, 'sandbar.obj')) // 1024} KB, dry {(H > 0).sum() * 0.25:.0f} square metres, highest {H.max():.2f}, steepest above water {steep[H > -0.5].max():.0f}, below {steep.max():.0f}")
    print({k: len(v) for k, v in p["things"].items()}, len(p["perches"]))
    if len(sys.argv) > 3:       # a map, to look at
        from PIL import Image
        c = np.zeros((*H.shape, 3))
        c[H < 0] = np.array([0.1, 0.45, 0.5]) * np.clip(1 + H[H < 0] / 12, 0.2, 1)[:, None] + np.clip(1 + H[H < 0] / 2.5, 0, 1)[:, None] * 0.25
        c[H >= 0] = np.array([0.95, 0.85, 0.65]) * (0.75 + 0.2 * H[H >= 0])[:, None]
        Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).resize((723, 723)).save(sys.argv[3])
