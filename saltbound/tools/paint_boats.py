"""Paint the pictures the three trading boats wear: old painted planks, their signs, and sail, clothes and washing.

Usage:  python paint_boats.py <folder of downloads> <output folder> [planks] [signs] [cloth]

make_boats.py holds the places of every sign and every piece of cloth.
"""
import math
import os
import random
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import inkify as K
from make_boats import CLOTH, SIGNS
from make_textures import hsv_to_rgb, rgb_to_hsv

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "game", "assets", "fonts")
INK = (16, 14, 19)
CREAM, CORAL, TEAL, MUSTARD, NAVY, SAGE, SKY, WINE, WHITE = (238, 226, 196), (205, 88, 62), (62, 138, 134), (222, 150, 48), (44, 62, 96), (124, 152, 104), (112, 160, 196), (138, 48, 52), (246, 243, 232)


def font(size, name="marker"):
    return ImageFont.truetype(os.path.join(FONTS, name + ".woff2"), size)


def write(d, box, text, fill, name="marker", size=0, turn=None):
    """Words in the middle of a box, as big as fits."""
    x0, y0, x1, y1 = box
    s = size or int((y1 - y0) * 1.1)
    while s > 6:
        f = font(s, name)
        a = d.textbbox((0, 0), text, font=f)
        if a[2] - a[0] <= x1 - x0 and a[3] - a[1] <= y1 - y0:
            break
        s -= 1
    d.text(((x0 + x1) / 2 - (a[0] + a[2]) / 2, (y0 + y1) / 2 - (a[1] + a[3]) / 2), text, font=f, fill=fill)


# ---------------------------------------------------------------- planks

def planks(src):
    folder = os.path.join(src, "textures", "blue_painted_planks")
    a = K.load(folder + "/Diffuse.jpg", 1024)
    n, ao = K.load(folder + "/nor_gl.jpg", 1024), K.load(folder + "/AO.jpg", 1024, "L")
    h, s, v = rgb_to_hsv(a)
    paint = np.clip((s - 0.10) / 0.12, 0, 1) * np.clip(1 - np.abs(h - np.median(h)) / 0.09, 0, 1)
    paint = K.ndi.gaussian_filter(paint, 1.0, mode="wrap")[..., None]
    even = v / np.median(v)
    blue = hsv_to_rgb(np.full_like(h, 0.575), np.full_like(h, 0.64), np.clip(0.54 * even ** 0.8, 0, 1))
    cream = hsv_to_rgb(np.full_like(h, 0.115), np.full_like(h, 0.17), np.clip(0.86 * even ** 0.6, 0, 1))
    bare = a * np.array([1.15, 0.98, 0.84])
    out = np.zeros((1024, 1024, 3), np.float32)
    seams = [113, 287, 460, 625, 799, 968, 113 + 1024]
    for which, colour, ink, moved in ((0, blue, 0.75, 0), (3, cream, 0.50, 430)):   # the three boards that kept most of their paint, used twice
        r = K.inkify((bare * (1 - paint) + colour * paint).astype(np.float32), n, ao, True, gain=1.12, fine=0.22, ink=ink, calm=3.5, line=1.1, saturation=1.1)
        r = np.roll(np.concatenate([r, r], 0), moved, 1)
        for i in range(3):
            j = which + i
            top, low = seams[i], seams[i + 1]
            strip = Image.fromarray((r[top:low] * 255 + 0.5).astype(np.uint8))
            y0, y1 = round(j * 1024 / 6), round((j + 1) * 1024 / 6)
            out[y0:y1] = np.asarray(strip.resize((1024, y1 - y0), Image.LANCZOS), np.float32) / 255
    # a line of ink along each seam, and two nails at each end of a board
    for j in range(7):
        y = min(round(j * 1024 / 6), 1023)
        for k, dark in ((-3, 0.55), (-2, 0.25), (-1, 0.12), (0, 0.12), (1, 0.25), (2, 0.6)):
            out[(y + k) % 1024] *= dark if 0 <= y + k < 1024 or j in (0, 6) else 1.0
    return Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8))


# ---------------------------------------------------------------- signs

def boarded(d, box, base, rng, rows=0, wear=26):
    """A painted board: brush strokes, a frame of ink and chips along the edge."""
    x0, y0, x1, y1 = box
    d.rectangle(box, fill=base)
    for _ in range((x1 - x0) * (y1 - y0) // 900):
        x, y = rng.uniform(x0, x1), rng.uniform(y0, y1)
        k = rng.uniform(0.88, 1.10)
        d.line((x, y, x + rng.uniform(20, 90), y + rng.uniform(-1, 1)), fill=tuple(int(min(c * k, 255)) for c in base), width=rng.randint(1, 4))
    for i in range(1, rows):
        y = y0 + (y1 - y0) * i / rows
        d.line((x0, y, x1, y), fill=tuple(int(c * 0.35) for c in base), width=3)
    for _ in range(wear):
        side = rng.randrange(4)
        x = rng.uniform(x0, x1) if side < 2 else (x0 if side == 2 else x1)
        y = rng.uniform(y0, y1) if side >= 2 else (y0 if side == 0 else y1)
        r = rng.uniform(3, 11)
        d.ellipse((x - r * 1.4, y - r, x + r * 1.4, y + r), fill=(96, 70, 52))
    d.rectangle((x0, y0, x1 - 1, y1 - 1), outline=INK, width=7)


def signs(src):
    s = 2
    im = Image.new("RGB", (1024 * s, 512 * s), (90, 80, 70))
    d = ImageDraw.Draw(im)
    rng = random.Random(4)
    at = {k: tuple(v * s for v in box) for k, box in SIGNS.items()}
    into = lambda box, x0, y0, x1, y1: (box[0] + (box[2] - box[0]) * x0, box[1] + (box[3] - box[1]) * y0, box[0] + (box[2] - box[0]) * x1, box[1] + (box[3] - box[1]) * y1)

    b = at["patience"]
    boarded(d, b, (232, 222, 198), rng, 2)
    write(d, into(b, 0.05, 0.10, 0.95, 0.66), "PATIENCE", (28, 66, 110))
    write(d, into(b, 0.2, 0.72, 0.8, 0.90), "of no fixed address", (120, 58, 40), "label")

    b = at["thread"]
    boarded(d, b, (56, 112, 110), rng, 2)
    write(d, into(b, 0.05, 0.10, 0.95, 0.72), "Loose Thread", (247, 226, 170))
    x0, y0, x1, y1 = into(b, 0.08, 0.80, 0.90, 0.84)
    for i in range(30):   # a row of stitches that comes undone at the end
        a, c = i / 30, (i + 0.6) / 30
        dy = lambda t: 26 * max(0, t - 0.8) / 0.2 * math.sin(t * 26)
        d.line((x0 + (x1 - x0) * a, y0 - dy(a), x0 + (x1 - x0) * c, y0 - dy(c)), fill=(232, 110, 76), width=6)

    b = at["finders"]
    boarded(d, b, (226, 164, 44), rng, 0, 60)
    write(d, into(b, 0.04, 0.12, 0.96, 0.88), "FINDERS KEEPERS", INK)

    b = at["fish"]   # a blackboard
    d.rectangle(b, fill=(116, 78, 50))
    q = into(b, 0.05, 0.06, 0.95, 0.94)
    boarded(d, tuple(int(v) for v in q), (44, 58, 56), rng, 0, 0)
    chalk = (240, 238, 226)
    write(d, into(b, 0.10, 0.10, 0.90, 0.32), "WE BUY FISH", chalk)
    write(d, into(b, 0.12, 0.36, 0.88, 0.50), "dead or alive", (250, 214, 120))
    fx, fy = (b[0] + b[2]) / 2, b[1] + (b[3] - b[1]) * 0.64
    pts = [(fx - 104 + 2 * i, fy - 34 * math.sin(math.pi * min(i / 84, 1.0)) ** 0.8) for i in range(85)]
    d.line(pts, fill=chalk, width=5)
    d.line([(x, 2 * fy - y) for x, y in pts], fill=chalk, width=5)
    d.line([(fx + 64, fy), (fx + 108, fy - 34), (fx + 96, fy), (fx + 108, fy + 34), (fx + 64, fy)], fill=chalk, width=5)
    d.ellipse((fx - 82, fy - 12, fx - 70, fy), fill=chalk)
    d.arc((fx - 70, fy - 22, fx - 30, fy + 22), 300, 60, fill=chalk, width=4)
    write(d, into(b, 0.10, 0.78, 0.90, 0.90), "alive is better", chalk, "label")

    b = at["tailor"]
    boarded(d, b, (240, 224, 184), rng, 3)
    write(d, into(b, 0.10, 0.08, 0.90, 0.36), "TAILOR", (176, 62, 48))
    write(d, into(b, 0.10, 0.42, 0.62, 0.55), "mends", (40, 70, 92), "label")
    write(d, into(b, 0.10, 0.58, 0.62, 0.71), "hems", (40, 70, 92), "label")
    write(d, into(b, 0.10, 0.74, 0.62, 0.88), "opinions", (40, 70, 92), "label")
    cx, cy, r = b[0] + (b[2] - b[0]) * 0.78, b[1] + (b[3] - b[1]) * 0.62, 46
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(58, 132, 130), outline=INK, width=6)
    d.ellipse((cx - r + 12, cy - r + 12, cx + r - 12, cy + r - 12), outline=(36, 90, 90), width=4)
    for px, py in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        d.ellipse((cx + px * 12 - 6, cy + py * 12 - 6, cx + px * 12 + 6, cy + py * 12 + 6), fill=INK)
    d.line((cx - 12, cy - 12, cx + 12, cy + 12), fill=(236, 120, 84), width=5)
    d.line((cx + 12, cy - 12, cx - 12, cy + 12), fill=(236, 120, 84), width=5)

    b = at["junk"]
    boarded(d, b, (196, 74, 48), rng, 0, 40)
    white = (250, 240, 214)
    write(d, into(b, 0.08, 0.08, 0.92, 0.30), "WE BUY", white)
    write(d, into(b, 0.08, 0.32, 0.92, 0.50), "JUNK", (250, 206, 90))
    write(d, into(b, 0.08, 0.55, 0.92, 0.72), "WE SELL", white)
    write(d, into(b, 0.08, 0.74, 0.92, 0.92), "ANTIQUES", (250, 206, 90))

    b = at["cat"]
    boarded(d, b, (236, 230, 210), rng, 2)
    write(d, into(b, 0.06, 0.12, 0.94, 0.48), "DO NOT FEED THE CAT", (160, 44, 36))
    write(d, into(b, 0.06, 0.56, 0.94, 0.88), "He has had his tea. He is lying.", INK, "label")

    b = at["rego"]
    d.rectangle(b, fill=(235, 226, 204))
    write(d, into(b, 0.06, 0.10, 0.94, 0.90), "PT 407", INK)

    b = at["dial"]   # the face of the scales
    d.rectangle(b, fill=(214, 88, 58))
    cx, cy, r = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2, (b[2] - b[0]) / 2 - 8
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(246, 242, 226), outline=INK, width=8)
    for i in range(24):
        a = math.radians(-90 + i * 15)
        q = 0.78 if i % 3 else 0.68
        d.line((cx + r * q * math.cos(a), cy + r * q * math.sin(a), cx + r * 0.9 * math.cos(a), cy + r * 0.9 * math.sin(a)), fill=INK, width=3 if i % 3 else 6)
    write(d, (cx - 40, cy + 18, cx + 40, cy + 52), "kilos", (130, 50, 40), "label")
    a = math.radians(-90 + 105)
    d.line((cx - 16 * math.cos(a), cy - 16 * math.sin(a), cx + r * 0.72 * math.cos(a), cy + r * 0.72 * math.sin(a)), fill=(190, 40, 30), width=8)
    d.ellipse((cx - 9, cy - 9, cx + 9, cy + 9), fill=INK)

    b = at["solar"]
    x0, y0, x1, y1 = b
    d.rectangle(b, fill=(196, 200, 204))
    nx, ny = 6, 4
    for i in range(nx):
        for j in range(ny):
            q = (x0 + 14 + (x1 - x0 - 22) * i / nx, y0 + 14 + (y1 - y0 - 22) * j / ny, x0 + 6 + (x1 - x0 - 22) * (i + 1) / nx, y0 + 6 + (y1 - y0 - 22) * (j + 1) / ny)
            k = rng.uniform(0.85, 1.2)
            d.rectangle(q, fill=tuple(int(c * k) for c in (30, 52, 104)))
            d.polygon(((q[0], q[1]), (q[0] + 46, q[1]), (q[0], q[1] + 60)), fill=tuple(int(c * k) for c in (62, 92, 152)))
            for m in (0.33, 0.66):
                d.line((q[0] + (q[2] - q[0]) * m, q[1], q[0] + (q[2] - q[0]) * m, q[3]), fill=(120, 140, 176), width=2)
    d.rectangle((x0, y0, x1 - 1, y1 - 1), outline=INK, width=6)

    b = at["radio"]
    x0, y0, x1, y1 = b
    d.rectangle(b, fill=(52, 54, 60))
    for cx in (x0 + 56, x1 - 56):
        d.ellipse((cx - 46, (y0 + y1) / 2 - 46, cx + 46, (y0 + y1) / 2 + 46), fill=(24, 24, 28), outline=(180, 182, 186), width=6)
        d.ellipse((cx - 18, (y0 + y1) / 2 - 18, cx + 18, (y0 + y1) / 2 + 18), fill=(92, 94, 100))
    d.rectangle((x0 + 108, y0 + 16, x1 - 108, y0 + 48), fill=(246, 192, 92), outline=INK, width=3)
    d.line((x0 + 146, y0 + 18, x0 + 146, y0 + 46), fill=(200, 40, 30), width=4)
    d.rectangle((x0 + 108, y0 + 60, x1 - 108, y0 + 110), fill=(80, 82, 90), outline=INK, width=3)
    for i in range(3):
        d.rectangle((x0 + 112 + i * 12, y0 + 98, x0 + 121 + i * 12, y0 + 108), fill=(214, 214, 208))
    d.rectangle((x0, y0, x1 - 1, y1 - 1), outline=INK, width=4)

    b = at["cold"]
    boarded(d, b, (238, 243, 240), rng, 0, 0)
    write(d, into(b, 0.05, 0.14, 0.95, 0.86), "ICE COLD DRINKS", (26, 108, 158))

    b = at["plate"]
    boarded(d, b, (240, 200, 52), rng, 0, 20)
    write(d, into(b, 0.06, 0.10, 0.94, 0.52), "DO NOT TOUCH", INK)
    write(d, into(b, 0.06, 0.58, 0.94, 0.90), "I touched it. Look at me now.", INK, "label")

    b = at["quilt"]   # a door mat
    d.rectangle(b, fill=(150, 104, 62))
    for y in range(b[1], b[3], 5):
        d.line((b[0], y, b[2], y), fill=(128, 86, 50) if y % 10 else (168, 120, 74), width=2)
    d.rectangle((b[0] + 14, b[1] + 14, b[2] - 15, b[3] - 15), outline=(70, 44, 30), width=8)
    tmp = Image.new("L", (b[3] - b[1], b[2] - b[0]), 0)
    t = ImageDraw.Draw(tmp)
    write(t, (30, 36, tmp.width - 30, tmp.height / 2 - 6), "bare feet", 255)
    write(t, (30, tmp.height / 2 + 6, tmp.width - 30, tmp.height - 36), "welcome", 255)
    tmp = tmp.rotate(90, expand=True)
    im.paste(Image.new("RGB", tmp.size, (52, 34, 26)), (b[0], b[1]), tmp)

    im = weather(im, 9, 0.16)
    return im.resize((1024, 512), Image.LANCZOS)


def weather(im, seed, much):
    """Light and dark clouds of dirt, and scratches, so that nothing looks printed yesterday."""
    a = np.asarray(im, np.float32) / 255
    r = np.random.default_rng(seed)
    h, w = a.shape[:2]
    low = K.ndi.gaussian_filter(r.standard_normal((h, w)), 40)
    fine = K.ndi.gaussian_filter(r.standard_normal((h, w)), (1.0, 6.0))
    a *= (1 + much * low / low.std() * 0.5)[..., None]
    a *= (1 - much * np.clip(fine / fine.std() - 1.7, 0, 1.2))[..., None]
    return Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))


# ---------------------------------------------------------------- cloth

class Cloth:
    """Paints one thing at a time at twice the size, with ink round it, and leaves the rest clear."""

    def __init__(self, src):
        self.s = 2
        n = 1024 * self.s
        self.im = Image.new("RGB", (n, n), INK)
        self.mask = Image.new("L", (n, n), 0)
        weave = K.load(os.path.join(HERE, "..", "game", "assets", "textures", "cloth.webp"), 1024, "L")
        self.weave = np.tile(np.clip(weave / np.median(weave), 0.6, 1.25), (self.s, self.s))
        self.rng = random.Random(11)

    def pattern(self, size, colour, kind, second=WHITE, scale=1.0):
        im = Image.new("RGB", size, colour)
        d = ImageDraw.Draw(im)
        w, h = size
        step = int(46 * scale)
        if kind == "stripes":
            for x in range(0, w, step):
                d.rectangle((x, 0, x + step * 0.42, h), fill=second)
        elif kind == "bands":
            for y in range(0, h, step):
                d.rectangle((0, y, w, y + step * 0.42), fill=second)
        elif kind == "checks":
            half = tuple((a + b) // 2 for a, b in zip(colour, second))
            for x in range(0, w, step):
                d.rectangle((x, 0, x + step // 2, h), fill=half)
            for y in range(0, h, step):
                for x in range(0, w, step):
                    d.rectangle((x, y, x + step // 2, y + step // 2), fill=second)
                    d.rectangle((x + step // 2, y, x + step, y + step // 2), fill=half)
        elif kind == "dots":
            for j, y in enumerate(range(0, h + step, step)):
                for x in range(-step, w + step, step):
                    q = x + (step // 2 if j % 2 else 0)
                    r = step * 0.17
                    d.ellipse((q - r, y - r, q + r, y + r), fill=second)
        elif kind == "flowers":
            for j, y in enumerate(range(10, h + step, int(step * 1.25))):
                for x in range(-step, w + step, int(step * 1.35)):
                    q, r = x + (step // 2 if j % 2 else 0), step * 0.15
                    for a in range(5):
                        px, py = q + r * 1.25 * math.cos(a * 1.257), y + r * 1.25 * math.sin(a * 1.257)
                        d.ellipse((px - r, py - r, px + r, py + r), fill=second)
                    d.ellipse((q - r * 0.7, y - r * 0.7, q + r * 0.7, y + r * 0.7), fill=MUSTARD)
        return im

    def shape(self, name, points, fill, holes=(), line=9):
        """One flat shape. The points run from 0 to 1 across its place."""
        x0, y0, x1, y1 = (v * self.s for v in CLOTH[name])
        w, h = x1 - x0, y1 - y0
        m = Image.new("L", (w, h), 0)
        d = ImageDraw.Draw(m)
        pts = [(x * (w - 1), y * (h - 1)) for x, y in points]
        d.polygon(pts, fill=255)
        for hole in holes:
            d.polygon([(x * (w - 1), y * (h - 1)) for x, y in hole], fill=0)
        inner = m.filter(ImageFilter.MinFilter(line if line % 2 else line + 1))
        # ink that runs thick and thin
        r = np.random.default_rng(len(name))
        wob = K.ndi.gaussian_filter(r.standard_normal((h, w)), 9)
        soft = np.asarray(m.filter(ImageFilter.GaussianBlur(line * 0.45)), np.float32) / 255
        paint = (soft > 0.86 + 0.07 * np.clip(wob / wob.std(), -1.5, 1.5)) & (np.asarray(inner) > 0) if line else np.asarray(m) > 0
        part = np.asarray(fill, np.float32).copy()
        part[~paint] = INK
        self.im.paste(Image.fromarray(part.astype(np.uint8)), (x0, y0), m)
        self.mask.paste(m, (x0, y0), m)
        return ImageDraw.Draw(self.im), (x0, y0, w, h)

    def stitch(self, d, points, colour, width=5, gap=22):
        for p, q in zip(points, points[1:]):
            long = math.hypot(q[0] - p[0], q[1] - p[1])
            n = max(int(long / gap), 1)
            for i in range(n):
                a, c = (i + 0.2) / n, (i + 0.72) / n
                d.line((p[0] + (q[0] - p[0]) * a, p[1] + (q[1] - p[1]) * a, p[0] + (q[0] - p[0]) * c, p[1] + (q[1] - p[1]) * c), fill=colour, width=width)

    def patch(self, box, turn, colour, kind, second, name="sail", thread=CREAM):
        """A square of something else, sewn on."""
        x0, y0, w, h = box
        rng = self.rng
        im = self.pattern((w, h), colour, kind, second, 0.8).convert("RGBA")
        m = Image.new("L", (w, h), 0)
        j = lambda: rng.uniform(0, 16)
        pts = [(j(), j()), (w - 1 - j(), j()), (w - 1 - j(), h - 1 - j()), (j(), h - 1 - j())]
        ImageDraw.Draw(m).polygon(pts, fill=255)
        d = ImageDraw.Draw(im)
        d.line(pts + pts[:1], fill=INK, width=9)
        mid = (w / 2, h / 2)
        inner = [(p[0] + (mid[0] - p[0]) * 0.13, p[1] + (mid[1] - p[1]) * 0.13) for p in pts]
        self.stitch(d, inner + inner[:1], thread, 5, 24)
        im.putalpha(m)
        im = im.rotate(turn, expand=True, resample=Image.BICUBIC)
        # keep it inside its own place
        sx0, sy0, sx1, sy1 = (v * self.s for v in CLOTH[name])
        whole = Image.new("RGBA", (sx1 - sx0, sy1 - sy0), (0, 0, 0, 0))
        whole.paste(im, (x0, y0), im)
        self.im.paste(whole.convert("RGB"), (sx0, sy0), whole.split()[3])

    def done(self):
        a = np.asarray(self.im, np.float32) / 255
        a = a * (0.55 + 0.45 * self.weave)[..., None]
        r = np.random.default_rng(2)
        low = K.ndi.gaussian_filter(r.standard_normal(a.shape[:2]), 50)
        a *= (1 + 0.05 * low / low.std())[..., None]
        im = Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS)
        im.putalpha(self.mask.resize((1024, 1024), Image.LANCZOS))
        return im


def curve(points, steps=8):
    """A soft line through the points."""
    out = []
    n = len(points)
    for i in range(n):
        p0, p1, p2, p3 = (np.array(points[(i + k) % n], float) for k in (-1, 0, 1, 2))
        for t in np.linspace(0, 1, steps, endpoint=False):
            out.append(tuple(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)))
    return [(min(max(x, 0.0), 1.0), min(max(y, 0.0), 1.0)) for x, y in out]


SHIRT = [(0.30, 0.02), (0.40, 0.07), (0.60, 0.07), (0.70, 0.02), (0.84, 0.07), (0.99, 0.40), (0.84, 0.47), (0.76, 0.33), (0.77, 0.97), (0.23, 0.98), (0.24, 0.33), (0.16, 0.47), (0.01, 0.40), (0.16, 0.07)]
JOHNS = [(0.12, 0.01), (0.88, 0.01), (0.90, 0.30), (0.97, 0.95), (0.70, 0.99), (0.52, 0.36), (0.47, 0.36), (0.30, 0.98), (0.03, 0.95), (0.10, 0.30)]
SOCK = [(0.12, 0.01), (0.62, 0.01), (0.62, 0.60), (0.97, 0.82), (0.90, 0.98), (0.45, 0.97), (0.14, 0.80)]
DRESS = [(0.30, 0.01), (0.38, 0.10), (0.62, 0.10), (0.70, 0.01), (0.84, 0.06), (0.97, 0.24), (0.84, 0.30), (0.74, 0.22), (0.70, 0.42), (0.98, 0.95), (0.74, 0.99), (0.50, 0.95), (0.26, 0.99), (0.02, 0.95), (0.30, 0.42), (0.26, 0.22), (0.16, 0.30), (0.03, 0.24), (0.16, 0.06)]


def cloth(src):
    c = Cloth(src)
    s = c.s
    size = lambda n: ((CLOTH[n][2] - CLOTH[n][0]) * s, (CLOTH[n][3] - CLOTH[n][1]) * s)
    full = [(0, 0), (1, 0), (1, 1), (0, 1)]

    # the sail: canvas in strips, a great many patches and one very big button
    w, h = size("sail")
    base = c.pattern((w, h), (236, 222, 188), "plain")
    d = ImageDraw.Draw(base)
    for i in range(9):   # every strip of canvas is a little different
        k = c.rng.uniform(0.90, 1.05)
        d.rectangle((0, h * i / 9, w, h * (i + 1) / 9), fill=tuple(int(min(v * k, 255)) for v in (236, 222, 188)))
    d, (x0, y0, w, h) = c.shape("sail", full, base, line=11)
    for i in range(1, 9):
        y = y0 + h * i / 9
        d.line((x0 + 6, y, x0 + w - 6, y + c.rng.uniform(-6, 6)), fill=INK, width=5)
        c.stitch(d, [(x0 + 10, y + 13), (x0 + w - 10, y + 13)], (176, 120, 70), 4, 26)
    for box, turn, colour, kind, second in (
            ((60, 1640, 330, 280), 4, TEAL, "dots", CREAM), ((520, 1730, 420, 250), -5, CORAL, "checks", CREAM), ((830, 1480, 270, 330), 7, NAVY, "stripes", CREAM),
            ((90, 1230, 230, 340), -6, MUSTARD, "flowers", WHITE), ((380, 1420, 260, 220), 9, SKY, "bands", WHITE), ((60, 760, 300, 260), 5, SAGE, "checks", WHITE),
            ((760, 640, 340, 240), -7, WINE, "dots", (240, 190, 150)), ((130, 380, 250, 270), -4, SKY, "flowers", WHITE), ((700, 250, 260, 270), 8, MUSTARD, "stripes", CREAM),
            ((420, 110, 270, 220), -8, CORAL, "plain", CREAM), ((60, 60, 230, 210), 6, NAVY, "dots", WHITE), ((900, 60, 230, 170), -5, TEAL, "bands", CREAM)):
        c.patch(box, turn, colour, kind, second, thread=CREAM if colour != MUSTARD else WINE)
    d = ImageDraw.Draw(c.im)
    cx, cy, r = x0 + 610, y0 + 1080, 285
    d.ellipse((cx - r - 8, cy - r - 8, cx + r + 8, cy + r + 8), fill=INK)
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(214, 78, 52))
    d.ellipse((cx - r + 16, cy - r + 14, cx + r - 22, cy + r - 30), fill=(232, 104, 70))
    d.ellipse((cx - r + 58, cy - r + 58, cx + r - 58, cy + r - 58), fill=INK)
    d.ellipse((cx - r + 66, cy - r + 66, cx + r - 66, cy + r - 66), fill=(214, 78, 52))
    c.stitch(d, [(cx + (r - 34) * math.cos(a), cy + (r - 34) * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 41)], CREAM, 7, 24)
    for px, py in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        d.ellipse((cx + px * 68 - 36, cy + py * 68 - 36, cx + px * 68 + 36, cy + py * 68 + 36), fill=INK)
    for q in (-1, 1):
        d.line((cx - 68 * q, cy - 68, cx + 68 * q, cy + 68), fill=INK, width=34)
        d.line((cx - 68 * q, cy - 68, cx + 68 * q, cy + 68), fill=(250, 226, 160), width=22)

    d, (x0, y0, w, h) = c.shape("shirt_red", SHIRT, c.pattern(size("shirt_red"), (192, 58, 44), "checks", (60, 34, 40), 0.8))
    d.line((x0 + w * 0.5, y0 + h * 0.08, x0 + w * 0.5, y0 + h * 0.96), fill=INK, width=4)
    for i in range(5):
        d.ellipse((x0 + w * 0.5 + 6, y0 + h * (0.18 + 0.16 * i) - 5, x0 + w * 0.5 + 16, y0 + h * (0.18 + 0.16 * i) + 5), fill=CREAM)
    c.patch((int(w * 0.30), int(h * 0.62), 78, 74), 8, SKY, "plain", CREAM, "shirt_red")

    d, (x0, y0, w, h) = c.shape("shirt_blue", SHIRT, c.pattern(size("shirt_blue"), (78, 122, 160), "bands", (232, 230, 216), 0.9))
    c.patch((int(w * 0.52), int(h * 0.60), 84, 80), -7, MUSTARD, "plain", CREAM, "shirt_blue", WINE)

    d, (x0, y0, w, h) = c.shape("johns", JOHNS, c.pattern(size("johns"), (226, 214, 188), "plain"))
    d.line((x0 + w * 0.5, y0 + 6, x0 + w * 0.5, y0 + h * 0.34), fill=INK, width=4)
    d.line((x0 + w * 0.12, y0 + h * 0.045, x0 + w * 0.88, y0 + h * 0.045), fill=(170, 60, 50), width=9)
    c.patch((int(w * 0.60), int(h * 0.56), 70, 80), 5, CORAL, "dots", CREAM, "johns")

    wavy = [(0.02, 0.01), (0.98, 0.01), (0.985, 0.5), (0.97, 0.98), (0.5, 0.965), (0.03, 0.985), (0.015, 0.5)]
    c.shape("towel", wavy, c.pattern(size("towel"), (238, 230, 208), "bands", (62, 140, 138), 1.5))
    c.shape("sock_a", SOCK, c.pattern(size("sock_a"), (226, 146, 52), "bands", (120, 44, 50), 0.7))
    c.shape("sock_b", SOCK, c.pattern(size("sock_b"), (92, 132, 92), "dots", (240, 230, 204), 0.7))

    # a quilt: five by five squares of everything he ever cut
    w, h = size("quilt")
    q = Image.new("RGB", (w, h), CREAM)
    kinds = [(CORAL, "dots", CREAM), (NAVY, "stripes", CREAM), (MUSTARD, "plain", CREAM), (SAGE, "checks", WHITE), (SKY, "flowers", WHITE), (WINE, "plain", CREAM), (CREAM, "dots", CORAL), (TEAL, "bands", CREAM)]
    for i in range(5):
        for j in range(5):
            colour, kind, second = kinds[(i * 3 + j * 5 + i * j) % len(kinds)]
            q.paste(c.pattern((w // 5 + 1, h // 5 + 1), colour, kind, second, 0.55), (w * i // 5, h * j // 5))
    d, (x0, y0, w, h) = c.shape("quilt", wavy, q)
    for i in range(1, 5):
        d.line((x0 + w * i / 5, y0 + 8, x0 + w * i / 5, y0 + h - 14), fill=INK, width=4)
        d.line((x0 + 8, y0 + h * i / 5, x0 + w - 8, y0 + h * i / 5), fill=INK, width=4)

    d, (x0, y0, w, h) = c.shape("dress", DRESS, c.pattern(size("dress"), (206, 118, 96), "flowers", (250, 236, 210), 0.9))
    d.line((x0 + w * 0.31, y0 + h * 0.42, x0 + w * 0.69, y0 + h * 0.42), fill=INK, width=9)

    # flags on a string
    w, h = size("flags")
    n = 8
    im = Image.new("RGB", (w, h), CREAM)
    for i, (colour, kind, second) in enumerate(kinds):
        im.paste(c.pattern((w // n + 1, h), colour, kind, second, 0.5), (w * i // n, 0))
    for i in range(n):
        c.shape("flags", [((i + 0.06) / n, 0.02), ((i + 0.94) / n, 0.02), ((i + 0.5) / n, 0.97)], im, line=7)
    return c.done()


if __name__ == "__main__":
    src, out, *names = sys.argv[1:]
    for name, make in (("planks", planks), ("signs", signs), ("cloth", cloth)):
        if names and name not in names:
            continue
        p = os.path.join(out, f"boat_{name}.webp")
        im = make(src)
        im.save(p, quality=90, method=6)
        print(p, im.size, os.path.getsize(p) // 1024, "KB")
