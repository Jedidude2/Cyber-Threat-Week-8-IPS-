"""Draws the canvas, the paper and the pointer that the bag screen is made of, and the sack that dropped goods lie in.

Usage:  python tools/make_bag_art.py
Writes  game/assets/textures/ui_*.webp  and  game/assets/models/sack_*.obj

The canvas and the paper are nine-patches: their corners stay as they are and the middle repeats, so they fit any size.
Everything that repeats does so every STEP pixels, stitches included. workshop/build/bag.gd knows the margins.
"""
import math, os, random
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "game", "assets")
INK = np.array([0.040, 0.050, 0.070])
rng = np.random.default_rng(7)


def noise(size, cell, seed, octaves=3):
    """Soft blotches that repeat every "size" pixels."""
    r = np.random.default_rng(seed)
    out = np.zeros((size, size))
    amp = 1.0
    for o in range(octaves):
        n = max(int(round(size / cell)) * 2 ** o, 1)
        z = ndi.zoom(r.random((n, n)), size / n, order=3, mode="grid-wrap", grid_mode=True)
        out += amp * z[:size, :size]
        amp *= 0.5
    out -= out.min()
    return out / out.max()


def over(rgb, a, colour, amount):
    """Lays a colour over the picture where "amount" says so."""
    m = np.clip(amount, 0, 1)[..., None]
    na = m[..., 0] + a * (1 - m[..., 0])
    out = (np.asarray(colour) * m + rgb * a[..., None] * (1 - m)) / np.maximum(na, 1e-6)[..., None]
    return out, na


def save(rgb, a, name):
    im = np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)])
    Image.fromarray((im * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, "textures", name + ".webp"), quality=92, method=6)
    print(name, im.shape)


def tile_to(img, size, margin):
    """Repeats a square tile over a bigger square so that it starts at the margin."""
    n = img.shape[0]
    i = (np.arange(size) - margin) % n
    return img[np.ix_(i, i)]


def wobble(n, step, amount, seed):
    """A line that wanders a little and comes back to where it began after "step" pixels."""
    r = np.random.default_rng(seed)
    t = np.arange(n) / step * 2 * math.pi
    w = np.zeros(n)
    for k in range(1, 9):
        w += np.sin(t * k + r.random() * 6.28) * r.normal() / k ** 0.8
    return w / np.abs(w).max() * amount


def edge_distance(size, margin, step, amount, seed, corner):
    """How far inside a hand drawn box with round corners each pixel is."""
    y, x = np.mgrid[0:size, 0:size].astype(float)
    s = [wobble(size, step, amount, seed + i) for i in range(4)]
    left, right = x - 4 - s[0][:, None], size - 5 - x - s[1][:, None]
    top, bottom = y - 4 - s[2][None, :], size - 5 - y - s[3][None, :]
    dx, dy = np.minimum(left, right), np.minimum(top, bottom)
    d = np.minimum(dx, dy)
    cx, cy = corner - dx, corner - dy
    round_ = corner - np.hypot(np.maximum(cx, 0), np.maximum(cy, 0))
    return np.where((cx > 0) & (cy > 0), round_, d)


def hatch(size, gap, step, breaks_seed):
    """Pen strokes on the slant, which repeat with the rest."""
    y, x = np.mgrid[0:size, 0:size].astype(float)
    k = round(step / gap)
    l = (x + y) / step * k + 0.10 * np.sin(x / step * 2 * math.pi * 3) + 0.06 * np.sin(y / step * 2 * math.pi * 5)
    f = np.abs(l - np.floor(l) - 0.5) * 2
    line = 1 - np.clip((f - 0.26) / 0.14, 0, 1)
    b = tile_to(noise(step, 26, breaks_seed, 2), size, 0)
    return line * np.clip((b - 0.36) * 9, 0, 1)


def canvas():
    size, margin, step = 512, 72, 368
    # the weave: threads over and under, a slub here and there
    y, x = np.mgrid[0:step, 0:step].astype(float)
    n = 92
    warp = np.sin(x / step * 2 * math.pi * n)
    weft = np.sin(y / step * 2 * math.pi * n)
    weave = np.where(np.sin(x / step * math.pi * n) * np.sin(y / step * math.pi * n) > 0, warp, weft) * 0.5 + 0.5
    slub = noise(step, 9, 3, 1)
    big, small = noise(step, 130, 11, 3), noise(step, 40, 12, 3)
    tone = 0.93 + 0.075 * (weave - 0.5) + 0.05 * (slub - 0.5) + 0.16 * (big - 0.5) + 0.05 * (small - 0.5)
    tone = np.round(tone * 26) / 26 * 0.55 + tone * 0.45  # flat patches, as if it was painted
    tone = tile_to(tone, size, margin)
    base = np.array([0.475, 0.405, 0.290])
    rgb = base[None, None] * tone[..., None]
    damp = np.clip((tile_to(big, size, margin) - 0.60) * 5, 0, 1)
    rgb = rgb * (1 - 0.10 * damp[..., None] * np.array([0.6, 0.9, 1.2]))
    d = edge_distance(size, margin, step, 2.6, 21, 26)
    a = np.clip(d + 0.5, 0, 1)
    # the hem is folded over: lighter, with a shadow where it ends
    hem = np.clip((40 - d) / 1.5, 0, 1)
    rgb = rgb * (1 + 0.13 * hem[..., None])
    shadow = np.clip(1 - np.abs(d - 44) / 6, 0, 1) * (d > 40)
    rgb = rgb * (1 - 0.42 * shadow[..., None])
    rgb, _ = over(rgb, np.ones_like(a), INK, 0.60 * np.clip(1 - np.abs(d - 40.5) / 1.2, 0, 1))
    # pen strokes in the shade under the hem, along the top and the left
    yy, xx = np.mgrid[0:size, 0:size].astype(float)
    near = np.clip((66 - d) / 20, 0, 1) * (d > 41) * np.clip((np.maximum(size - xx - yy, 0)) / 60, 0, 1)
    h = hatch(size, 7.7, step, 5)
    rgb, _ = over(rgb, np.ones_like(a), INK, 0.42 * h * near)
    # a few creases
    im = Image.new("L", (step * 2, step * 2), 0)
    dr = ImageDraw.Draw(im)
    r = random.Random(5)
    for _ in range(16):
        x0, y0, an, ln = r.random() * step, r.random() * step, r.uniform(-0.5, 0.5) + (1.57 if r.random() < 0.3 else 0), r.uniform(10, 42)
        for ox in (0, step):
            for oy in (0, step):
                dr.line([(x0 + ox) , (y0 + oy), (x0 + ox + math.cos(an) * ln), (y0 + oy + math.sin(an) * ln)], fill=r.randint(70, 150), width=1)
    crease = np.asarray(im, float)[step // 2:step // 2 + step, step // 2:step // 2 + step] / 255.0
    inside = d > 56
    rgb, _ = over(rgb, np.ones_like(a), INK, 0.55 * tile_to(crease, size, margin) * inside)
    # two rows of stitches: 16 to a repeat
    rgb = stitches(rgb, d, size, margin, step, 17.0, 23.0)
    rgb = stitches(rgb, d, size, margin, step, 30.0, 23.0, 11.5)
    rgb, a = over(rgb, a, INK, np.clip((7.5 - d) / 1.0, 0, 1) * a)
    save(rgb, a, "ui_canvas")


def stitches(rgb, d, size, margin, step, deep, pitch, shift=0.0, colour=(0.90, 0.84, 0.68), wide=4.2, part=0.62):
    """A row of thread this deep inside the edge, with ink round each stitch."""
    y, x = np.mgrid[0:size, 0:size].astype(float)
    along = np.where(np.minimum(x, size - 1 - x) < np.minimum(y, size - 1 - y), y, x) - margin + shift
    f = np.abs(((along / pitch) % 1.0) - 0.5) * pitch
    half = pitch * part * 0.5
    r = np.hypot(np.maximum(f - (half - wide * 0.5), 0), d - deep)
    skip = np.clip(1 - np.abs(np.minimum(x, size - 1 - x) - np.minimum(y, size - 1 - y)) / 9.0, 0, 1) * (np.minimum(x, size - 1 - x) < 62)
    keep = 1 - np.round(skip)
    rgb, _ = over(rgb, np.ones(d.shape), INK, 0.85 * keep * np.clip(wide * 0.5 + 2.0 - r, 0, 1))
    rgb, _ = over(rgb, np.ones(d.shape), colour, keep * np.clip(wide * 0.5 + 0.3 - r, 0, 1))
    return rgb


def paper():
    size, margin, step = 320, 48, 224
    big, small, grain = noise(step, 90, 31, 3), noise(step, 22, 32, 3), noise(step, 3, 33, 1)
    tone = 0.97 + 0.09 * (big - 0.5) + 0.03 * (small - 0.5) + 0.03 * (grain - 0.5)
    tone = tile_to(tone, size, margin)
    base = np.array([0.905, 0.850, 0.715])
    rgb = base[None, None] * tone[..., None]
    stain = np.clip((tile_to(small, size, margin) - 0.62) * 5, 0, 1) * np.clip((tile_to(big, size, margin) - 0.42) * 4, 0, 1)
    rgb = rgb * (1 - 0.07 * stain[..., None] * np.array([0.4, 0.9, 1.6]))
    d = edge_distance(size, margin, step, 3.6, 51, 10)
    ragged = tile_to(noise(step, 7, 35, 2), size, margin) * 3.0
    d = d - ragged
    a = np.clip(d + 0.5, 0, 1)
    worn = np.clip((26 - d) / 26, 0, 1) ** 1.6
    rgb = rgb * (1 - 0.30 * worn[..., None] * np.array([0.55, 0.85, 1.25]))
    specks = (tile_to(np.random.default_rng(8).random((step, step)), size, margin) > 0.9988).astype(float)
    specks = ndi.gaussian_filter(specks, 0.8) * 3
    rgb, _ = over(rgb, np.ones_like(a), INK, 0.5 * specks)
    rgb, a = over(rgb, a, INK, np.clip((4.6 - d) / 1.0, 0, 1) * a)
    save(rgb, a, "ui_paper")


def slot():
    """One pocket: dark inside, a lit rim at the bottom, a row of thread round it."""
    size = 192
    y, x = np.mgrid[0:size, 0:size].astype(float)
    d = edge_distance(size, 0, size, 2.0, 71, 26)
    a = np.clip((d + 0.5), 0, 1)
    weave = 0.5 + 0.5 * np.sin(x / size * 2 * math.pi * 44) * np.sin(y / size * 2 * math.pi * 44)
    tone = 0.94 + 0.10 * (weave - 0.5) + 0.20 * (noise(size, 70, 72, 3) - 0.5)
    rgb = np.array([0.120, 0.190, 0.205])[None, None] * tone[..., None]
    deep = np.clip((58 - d) / 58, 0, 1) * np.clip((size * 1.0 - x * 0.7 - y * 1.15) / size + 0.35, 0, 1)
    rgb = rgb * (1 - 0.55 * deep[..., None])
    rgb = rgb * (1 + 0.45 * np.clip((y - size * 0.62) / size, 0, 1)[..., None])
    h = hatch(size, 13.7, size, 6)
    rgb, _ = over(rgb, np.ones_like(a), INK, 0.55 * h * np.clip(deep * 1.9 - 0.35, 0, 1))
    rgb, a = over(rgb, a, INK, np.clip((9.0 - d) / 1.4, 0, 1) * a)
    im = Image.fromarray((np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)]) * 255).astype(np.uint8), "RGBA").resize((128, 128), Image.LANCZOS)
    im.save(os.path.join(OUT, "textures", "ui_slot.webp"), quality=94, method=6)
    print("ui_slot")


def frame():
    """The gold line round whatever you are on, inked on both sides. A nine-patch as well, 34 in from the edge."""
    size = 256
    d = edge_distance(size, 0, size, 3.0, 91, 44)
    y, x = np.mgrid[0:size, 0:size].astype(float)
    swell = 1.0 + 0.16 * np.sin(x / size * 2 * math.pi * 2 + 1.0) * np.sin(y / size * 2 * math.pi * 2 + 2.0) # the pen presses harder here and there
    wide = 20.0 * swell
    ink = np.clip(d + 0.5, 0, 1) * np.clip(wide - d + 0.5, 0, 1)
    gold = np.clip(d - 5.0, 0, 1) * np.clip(wide - 4.6 - d, 0, 1)
    tone = 0.94 + 0.14 * noise(size, 40, 92, 2)
    rgb = np.tile(INK, (size, size, 1))
    rgb = rgb * (1 - gold[..., None]) + (np.array([0.98, 0.72, 0.26])[None, None] * tone[..., None]) * gold[..., None]
    im = Image.fromarray((np.dstack([np.clip(rgb, 0, 1), ink]) * 255).astype(np.uint8), "RGBA").resize((128, 128), Image.LANCZOS)
    im.save(os.path.join(OUT, "textures", "ui_frame.webp"), quality=94, method=6)
    print("ui_frame")


def bag_sign():
    """A stuffed canvas bag, for the corner of the screen when nothing more fits in yours."""
    k = 8
    im = Image.new("RGBA", (96 * k, 96 * k), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    ink = tuple(int(c * 255) for c in INK) + (255,)
    def blob(points, fill, line=4.0):
        # a soft shape through these points
        p = np.array(points, float) * k
        n = len(p)
        out = []
        for i in range(n):
            a, b, c, d = p[i - 1], p[i], p[(i + 1) % n], p[(i + 2) % n]
            for t in np.linspace(0, 1, 12, endpoint=False):
                out.append(tuple(0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t ** 3)))
        dr.polygon(out, fill=fill)
        dr.line(out + out[:2], fill=ink, width=int(line * k), joint="curve")
    blob([(30, 26), (34, 12), (48, 8), (62, 12), (66, 26), (57, 24), (55, 17), (48, 15), (41, 17), (39, 24)], (120, 92, 52, 255), 3.4) # the strap
    blob([(17, 36), (30, 24), (48, 21), (66, 24), (79, 36), (85, 58), (80, 80), (64, 88), (48, 89), (32, 88), (16, 80), (11, 58)], (150, 124, 82, 255), 4.4)
    blob([(18, 34), (32, 25), (48, 22), (64, 25), (78, 34), (80, 48), (66, 56), (48, 59), (30, 56), (16, 48)], (176, 148, 100, 255), 3.6) # the flap
    for x in (33, 63):
        dr.rounded_rectangle([(x - 5) * k, 50 * k, (x + 5) * k, 68 * k], 2 * k, fill=(98, 66, 34, 255), outline=ink, width=int(2.6 * k))
        dr.rectangle([(x - 3.2) * k, 59 * k, (x + 3.2) * k, 63.5 * k], fill=(250, 190, 74, 255), outline=ink, width=int(1.6 * k))
    for i in range(7): # pen strokes down the shaded side
        x, y = 70 + i * 1.6, 62 + i * 3.0
        dr.line([(x * k, y * k), ((x + 7) * k, (y - 5) * k)], fill=(58, 42, 26, 255), width=int(1.3 * k))
    im = im.resize((96, 96), Image.LANCZOS)
    im.save(os.path.join(OUT, "textures", "ui_bag.webp"), quality=94, method=6)
    print("ui_bag")


def pointer():
    """An arrow cut out of paper, with a bold ink line, 64 across. Its tip is at 6, 5."""
    k = 8
    im = Image.new("RGBA", (64 * k, 64 * k), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    shape = [(6, 5), (9, 47), (19.5, 38.5), (27, 56), (36.5, 51.5), (29, 34.5), (43, 32.5)]
    big = [(x * k, y * k) for x, y in shape]
    ink = tuple(int(c * 255) for c in INK) + (255,)
    for i in range(len(big)):
        dr.line([big[i], big[(i + 1) % len(big)]], fill=ink, width=9 * k)
        x, y = big[i]
        dr.ellipse([x - 4.5 * k, y - 4.5 * k, x + 4.5 * k, y + 4.5 * k], fill=ink)
    dr.polygon(big, fill=(250, 190, 74, 255))
    for i in range(5): # pen strokes down the shaded side
        dr.line([((14 + i * 2.4) * k, (30 + i * 4.6) * k), ((20 + i * 2.6) * k, (27 + i * 4.6) * k)], fill=(120, 74, 20, 255), width=int(1.4 * k))
    im = im.resize((64, 64), Image.LANCZOS)
    im.save(os.path.join(OUT, "textures", "ui_pointer.webp"), lossless=True)
    print("ui_pointer")


def sack():
    """A sack with its neck tied. A lathe with soft folds, and a cord round the neck."""
    rows = [(0.00, 0.000), (0.004, 0.105), (0.03, 0.158), (0.09, 0.186), (0.15, 0.183), (0.21, 0.158), (0.262, 0.112), (0.292, 0.062), (0.312, 0.040), (0.332, 0.052), (0.365, 0.082), (0.392, 0.094), (0.386, 0.070), (0.35, 0.030)]
    sides = 18
    r = random.Random(3)
    lumps = [(r.random() * 6.28, r.uniform(0.05, 0.2), r.uniform(0.010, 0.024)) for _ in range(9)]
    verts, uvs, faces = [], [], []
    for j, (y, rad) in enumerate(rows):
        for i in range(sides + 1):
            t = i / sides * 2 * math.pi
            fold = 0.0
            if 0.20 < y:
                fold = math.sin(t * 9 + 0.6) * 0.20 * rad * min((y - 0.20) / 0.09, 1.0)
            bump = sum(h * math.exp(-((math.remainder(t - a, 2 * math.pi) / 0.55) ** 2) - ((y - hy) / 0.06) ** 2) for a, hy, h in lumps) if rad > 0.09 and y < 0.3 else 0.0
            q = rad + fold + bump
            verts.append((math.cos(t) * q * 1.06, y - 0.17, math.sin(t) * q * 0.96))
            uvs.append((i / sides * 2.0, j / (len(rows) - 1) * 1.3))
    w = sides + 1
    for j in range(len(rows) - 1):
        for i in range(sides):
            a, b, c, d = j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i
            faces.append((a, c, b)); faces.append((a, d, c))
    write_obj("sack_cloth", verts, uvs, faces)
    # the cord: two turns and two loose ends
    path = []
    for i in range(0, 41):
        t = i / 40 * 4 * math.pi
        path.append((math.cos(t) * 0.050, 0.306 - 0.17 + (i / 40 - 0.5) * 0.020, math.sin(t) * 0.050))
    end = path[-1]
    path += [(end[0] + 0.022, end[1] - 0.012, end[2] + 0.010), (end[0] + 0.045, end[1] - 0.045, end[2] + 0.022), (end[0] + 0.052, end[1] - 0.085, end[2] + 0.028)]
    v, u, f = tube(path, 0.0095, 6)
    v2, u2, f2 = tube([(0.050, 0.137, 0.004), (0.074, 0.120, -0.030), (0.090, 0.078, -0.050), (0.092, 0.046, -0.058)], 0.0085, 6)
    n = len(v)
    write_obj("sack_rope", v + v2, u + u2, f + [(a + n, b + n, c + n) for a, b, c in f2])


def tube(path, radius, sides):
    verts, uvs, faces = [], [], []
    p = np.array(path, float)
    up = np.array([0.0, 1.0, 0.0])
    long = 0.0
    for i in range(len(p)):
        way = p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]
        way /= np.linalg.norm(way)
        side = np.cross(way, up)
        side = side / max(np.linalg.norm(side), 1e-6)
        over_ = np.cross(side, way)
        if i:
            long += np.linalg.norm(p[i] - p[i - 1])
        for k in range(sides + 1):
            t = k / sides * 2 * math.pi
            verts.append(tuple(p[i] + (side * math.cos(t) + over_ * math.sin(t)) * radius))
            uvs.append((long * 6.0, k / sides))
    w = sides + 1
    for i in range(len(p) - 1):
        for k in range(sides):
            a, b, c, d = i * w + k, i * w + k + 1, (i + 1) * w + k + 1, (i + 1) * w + k
            faces.append((a, b, c)); faces.append((a, c, d))
    return verts, uvs, faces


def roll():
    """A rolled bandage, standing on its side, for the left hand."""
    verts, uvs, faces = [], [], []
    sides, half, rad = 16, 0.026, 0.024
    for side in (-1, 1):
        for i in range(sides + 1):
            t = i / sides * 2 * math.pi
            verts.append((math.cos(t) * rad, math.sin(t) * rad, side * half)); uvs.append((i / sides * 0.5, 0.0 if side < 0 else 0.2))
    w = sides + 1
    for i in range(sides):
        faces.append((i, i + 1, w + i + 1)); faces.append((i, w + i + 1, w + i))
    for side in (-1, 1): # the ends go in a little, like a coil does
        base = len(verts)
        verts.append((0, 0, side * (half - 0.005))); uvs.append((0.3, 0.3))
        for i in range(sides + 1):
            t = i / sides * 2 * math.pi
            verts.append((math.cos(t) * rad, math.sin(t) * rad, side * half)); uvs.append((0.3 + 0.05 * math.cos(t), 0.3 + 0.05 * math.sin(t)))
        for i in range(sides):
            faces.append((base, base + 1 + i, base + 2 + i) if side > 0 else (base, base + 2 + i, base + 1 + i))
    # the loose end, hanging down
    b = len(verts)
    for (y, z_out) in ((0.0, 0.0), (-0.05, 0.004), (-0.11, -0.004)):
        for side in (-1, 1):
            verts.append((rad + z_out, y, side * half * 0.96)); uvs.append((0.6 + y * 2, 0.0 if side < 0 else 0.2))
    for i in range(2):
        a = b + i * 2
        faces += [(a, a + 1, a + 3), (a, a + 3, a + 2), (a, a + 3, a + 1), (a, a + 2, a + 3)]
    write_obj("bandage_roll", verts, uvs, faces)


def write_obj(name, verts, uvs, faces):
    """Works out which way each corner faces and writes it."""
    v = np.array(verts, float)
    normal = np.zeros_like(v)
    for a, b, c in faces:
        n = np.cross(v[b] - v[a], v[c] - v[a])
        for k in (a, b, c):
            normal[k] += n
    key = {}
    for i, p in enumerate(np.round(v, 5)): # corners in the same place share a normal, or the seam would show
        key.setdefault(tuple(p), []).append(i)
    for same in key.values():
        if len(same) > 1:
            total = normal[same].sum(0)
            if np.linalg.norm(total) > 0.3 * sum(np.linalg.norm(normal[i]) for i in same):
                normal[same] = total
    normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-9)
    with open(os.path.join(OUT, "models", name + ".obj"), "w") as f:
        f.write("# made by tools/make_bag_art.py\n")
        for p in v: f.write("v %.4f %.4f %.4f\n" % tuple(p))
        for t in uvs: f.write("vt %.4f %.4f\n" % (t[0], 1 - t[1]))
        for n in normal: f.write("vn %.3f %.3f %.3f\n" % tuple(n))
        for a, b, c in faces: f.write("f %d/%d/%d %d/%d/%d %d/%d/%d\n" % (a + 1, a + 1, a + 1, b + 1, b + 1, b + 1, c + 1, c + 1, c + 1))
    print(name, len(verts), "corners", len(faces), "faces")


if __name__ == "__main__":
    canvas(); paper(); slot(); frame(); bag_sign(); pointer(); sack(); roll()
