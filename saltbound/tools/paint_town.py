"""Paint the signs, windows, doors, posters and heaps of goods of Container Town, all in one picture.

Usage:  python paint_town.py <output folder>

SIGNS says where each one is. make_town.py cuts them out of the picture again. Where nothing is painted it is see-through.
"""
import math
import os
import random
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from paint_boats import CORAL, CREAM, INK, MUSTARD, NAVY, SAGE, SKY, TEAL, WHITE, WINE, boarded, font, weather, write

WIDE, HIGH = 2048, 1024
SIGNS = {
    "ship_old": (0, 0, 1008, 112), "ship_new": (1008, 0, 2048, 176), "port": (0, 112, 504, 176), "kelpway": (504, 112, 1008, 176),
    "market": (0, 176, 768, 368), "nan": (768, 176, 1152, 368), "tug": (1152, 176, 1536, 368), "berth": (1536, 176, 2048, 368),
    "stacks": (0, 368, 256, 496), "garden": (256, 368, 512, 496), "lift": (512, 368, 768, 496), "hold": (768, 368, 1088, 496), "office": (1088, 368, 1472, 496),
    "fish": (1472, 368, 1728, 496), "maps": (1728, 368, 2048, 496),
    "tea": (0, 496, 192, 592), "noodles": (192, 496, 448, 592), "rope": (448, 496, 704, 592), "ice": (704, 496, 832, 592), "mind": (832, 496, 1088, 592),
    "cat": (1088, 496, 1344, 592), "tidebox": (1344, 496, 1696, 592), "ombo": (1696, 496, 2048, 592),
    "win_a": (0, 592, 256, 784), "win_b": (256, 592, 512, 784), "win_c": (512, 592, 704, 784), "win_d": (704, 592, 960, 784), "band": (960, 592, 1472, 784),
    "shutter": (1472, 592, 1728, 784), "solar": (1728, 592, 2048, 784),
    "door_a": (0, 784, 112, 1024), "door_b": (112, 784, 224, 1024), "heap_fish": (224, 784, 416, 976), "heap_fruit": (416, 784, 608, 976), "heap_veg": (608, 784, 800, 976),
    "heap_shell": (800, 784, 992, 976), "post_a": (992, 784, 1120, 960), "post_b": (1120, 784, 1248, 960), "post_c": (1248, 784, 1376, 960), "menu": (1376, 784, 1536, 992),
    "chart": (1536, 784, 1792, 960), "flag_a": (1792, 784, 1920, 864), "flag_b": (1920, 784, 2048, 864), "flag_c": (1792, 864, 1920, 944), "clock": (1920, 864, 2000, 944),
    "weed": (224, 976, 992, 1024), "drip": (1536, 960, 2048, 1024),
}
SEE_THROUGH = ("ship_old", "ship_new", "port", "kelpway", "tidebox", "ombo", "win_c", "weed", "drip", "clock")


def into(b, x0, y0, x1, y1):
    return (b[0] + (b[2] - b[0]) * x0, b[1] + (b[3] - b[1]) * y0, b[0] + (b[2] - b[0]) * x1, b[1] + (b[3] - b[1]) * y1)


def ints(b):
    return tuple(int(v) for v in b)


def letters(im, b, text, colour, seed, holes=0.30, name="label", drips=0):
    """Paint straight on steel, with bits of it gone. Only the letters are there."""
    w, h = b[2] - b[0], b[3] - b[1]
    a = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(a)
    write(d, (w * 0.01, h * 0.04, w * 0.99, h * (0.96 if not drips else 0.72)), text, 255, name)
    rng = np.random.default_rng(seed)
    if drips:
        m = np.asarray(a) > 128
        r = random.Random(seed)
        for _ in range(drips):
            x = r.randrange(8, w - 8)
            col = np.nonzero(m[:, x])[0]
            if len(col):
                y = int(col[-1])
                long = r.uniform(0.05, 0.26) * h
                t = r.uniform(4, 9)
                d.line((x, y - 6, x, y + long), fill=255, width=int(t))
                d.ellipse((x - t * 0.7, y + long - t, x + t * 0.7, y + long + t), fill=255)
    from scipy import ndimage as ndi
    n = ndi.gaussian_filter(rng.standard_normal((h, w)), (9, 4)) + 0.6 * ndi.gaussian_filter(rng.standard_normal((h, w)), 2.5) * 0.4
    n = (n - n.min()) / (n.max() - n.min())
    m = (np.asarray(a) > 128) & (n > np.quantile(n, holes * 0.55))
    fill = np.zeros((h, w, 4), np.uint8)
    tone = 0.90 + 0.16 * (ndi.gaussian_filter(rng.standard_normal((h, w)), (3, 30)) * 60).clip(-1, 1)
    fill[..., :3] = (np.array(colour)[None, None] * tone[..., None]).clip(0, 255)
    fill[..., 3] = m * 255
    im.paste(Image.fromarray(fill), b[:2])


def window(d, b, rng, kind):
    x0, y0, x1, y1 = b
    w, h = x1 - x0, y1 - y0
    frame = {"a": (214, 200, 168), "b": (96, 120, 122), "d": (176, 78, 56)}[kind]
    d.rectangle(b, fill=frame, outline=INK, width=8)
    q = into(b, 0.09, 0.11, 0.91, 0.89)
    d.rectangle(q, fill=(70, 96, 108), outline=INK, width=6)
    d.polygon(((q[0], q[1]), (q[0] + w * 0.34, q[1]), (q[0], q[1] + h * 0.56)), fill=(110, 142, 152))
    d.polygon(((q[0] + w * 0.46, q[1]), (q[0] + w * 0.56, q[1]), (q[0] + w * 0.16, q[3]), (q[0] + w * 0.06, q[3])), fill=(96, 126, 138))
    if kind == "a":   # curtains
        for s in (0, 1):
            pts = [(q[0] if s == 0 else q[2], q[1])]
            for i in range(7):
                t = i / 6
                x = q[0] + (0.30 - 0.12 * t + 0.02 * math.sin(i * 2)) * (q[2] - q[0])
                pts.append((x if s == 0 else q[0] + q[2] - x, q[1] + (q[3] - q[1]) * t))
            pts.append((q[0] if s == 0 else q[2], q[3]))
            d.polygon(pts, fill=(226, 172, 90), outline=INK, width=4)
            for i in range(3):
                x = q[0] + (0.05 + 0.07 * i) * (q[2] - q[0])
                x = x if s == 0 else q[0] + q[2] - x
                d.line((x, q[1] + 6, x - 4, q[3] - 6), fill=(178, 122, 54), width=5)
        d.rectangle((q[0] + w * 0.36, q[3] - h * 0.20, q[0] + w * 0.46, q[3]), fill=(190, 96, 66), outline=INK, width=4)   # a pot plant on the sill
        for i in range(7):
            a = -math.pi * (0.1 + 0.8 * i / 6)
            d.line((q[0] + w * 0.41, q[3] - h * 0.20, q[0] + w * 0.41 + 44 * math.cos(a), q[3] - h * 0.20 + 62 * math.sin(a)), fill=(74, 118, 62), width=10)
    elif kind == "b":   # a crooked blind
        for i in range(8):
            y = q[1] + i * (q[3] - q[1]) * 0.085
            d.polygon(((q[0], y), (q[2], y + 14), (q[2], y + 28), (q[0], y + 13)), fill=(220, 206, 172), outline=(110, 98, 80))
        d.line((q[2] - 40, q[1], q[2] - 44, q[3] - 20), fill=INK, width=3)
    else:   # four panes, one of them gone and boarded
        d.rectangle((q[0], (q[1] + q[3]) / 2, (q[0] + q[2]) / 2, q[3]), fill=(170, 128, 84))
        for i in range(3):
            y = (q[1] + q[3]) / 2 + (q[3] - q[1]) / 2 * (i + 1) / 3
            d.line((q[0], y, (q[0] + q[2]) / 2, y), fill=INK, width=4)
        d.line(((q[0] + q[2]) / 2, q[1], (q[0] + q[2]) / 2, q[3]), fill=INK, width=16)
        d.line((q[0], (q[1] + q[3]) / 2, q[2], (q[1] + q[3]) / 2), fill=INK, width=16)
        d.line(((q[0] + q[2]) / 2, q[1], (q[0] + q[2]) / 2, q[3]), fill=frame, width=9)
        d.line((q[0], (q[1] + q[3]) / 2, q[2], (q[1] + q[3]) / 2), fill=frame, width=9)


def heap(d, b, rng, kind):
    """A tub of something, from above."""
    x0, y0, x1, y1 = b
    base = {"fish": (196, 220, 228), "fruit": (150, 84, 40), "veg": (70, 98, 48), "shell": (196, 176, 142)}[kind]
    d.rectangle(b, fill=base)
    if kind == "fish":
        for _ in range(160):
            x, y, r = rng.uniform(x0, x1), rng.uniform(y0, y1), rng.uniform(6, 18)
            d.polygon([(x + r * math.cos(a + rng.random()), y + r * math.sin(a + rng.random())) for a in (0, 1.6, 3.1, 4.7)], fill=rng.choice([(226, 240, 244), (176, 206, 218), (244, 250, 250)]))
        for i in range(24):
            x, y, a, r = rng.uniform(x0 + 30, x1 - 30), y0 + (y1 - y0) * (i + 0.5) / 24, rng.uniform(-0.5, 0.5) + math.pi * rng.randrange(2), rng.uniform(62, 84)
            c = rng.choice([(118, 152, 170), (206, 92, 74), (226, 170, 70), (150, 170, 140), (170, 178, 186)])
            u, v = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
            body = [(x + u[0] * r * s + v[0] * r * k, y + u[1] * r * s + v[1] * r * k) for s, k in ((1, 0), (0.6, 0.26), (0, 0.32), (-0.6, 0.10), (-1.0, 0.30), (-0.92, 0), (-1.0, -0.30), (-0.6, -0.10), (0, -0.32), (0.6, -0.26))]
            d.polygon(body, fill=c, outline=INK, width=5)
            d.line([body[1], (x + u[0] * r * 0.1, y + u[1] * r * 0.1 ), body[9]], fill=tuple(int(q * 0.7) for q in c), width=4)
            ex, ey = x + u[0] * r * 0.72, y + u[1] * r * 0.72
            d.ellipse((ex - 6, ey - 6, ex + 6, ey + 6), fill=WHITE, outline=INK, width=3)
    elif kind == "shell":
        for _ in range(90):
            x, y, r, a = rng.uniform(x0, x1), rng.uniform(y0, y1), rng.uniform(18, 32), rng.uniform(0, 6.3)
            c = rng.choice([(232, 206, 176), (206, 130, 108), (240, 232, 214), (168, 128, 102), (120, 100, 98)])
            fan = [(x, y)] + [(x + r * math.cos(a + t), y + r * math.sin(a + t)) for t in np.linspace(-0.9, 0.9, 7)]
            d.polygon(fan, fill=c, outline=INK, width=4)
            for t in (-0.45, 0, 0.45):
                d.line((x, y, x + r * 0.9 * math.cos(a + t), y + r * 0.9 * math.sin(a + t)), fill=tuple(int(q * 0.72) for q in c), width=3)
    else:
        some = [(222, 142, 46), (206, 74, 48), (238, 196, 70), (170, 178, 70)] if kind == "fruit" else [(92, 138, 62), (124, 164, 78), (70, 112, 52), (196, 84, 58), (226, 226, 200)]
        for _ in range(110 if kind == "fruit" else 80):
            x, y, r = rng.uniform(x0, x1), rng.uniform(y0, y1), rng.uniform(20, 30) if kind == "fruit" else rng.uniform(22, 42)
            c = rng.choice(some)
            d.ellipse((x - r, y - r, x + r, y + r), fill=c, outline=INK, width=5)
            d.arc((x - r * 0.65, y - r * 0.65, x + r * 0.65, y + r * 0.65), 190, 280, fill=tuple(min(int(q * 1.25), 255) for q in c), width=6)
            if kind == "veg":
                for t in range(4):
                    d.arc((x - r * (0.8 - 0.16 * t), y - r * (0.8 - 0.16 * t), x + r * (0.8 - 0.16 * t), y + r * (0.8 - 0.16 * t)), t * 80, t * 80 + 150, fill=tuple(int(q * 0.7) for q in c), width=4)


def signs():
    s = 2
    im = Image.new("RGBA", (WIDE * s, HIGH * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    rng = random.Random(12)
    at = {k: tuple(v * s for v in b) for k, b in SIGNS.items()}

    letters(im, at["ship_old"], "CERTAIN ARRIVAL", (214, 214, 204), 3, 0.62)
    letters(im, at["ship_new"], "Container Town", (246, 196, 74), 5, 0.06, "marker", 26)
    letters(im, at["port"], "PORT OF NOWHERE", (206, 208, 200), 8, 0.5)
    letters(im, at["kelpway"], "KELPWAY", (240, 240, 232), 9, 0.4)
    letters(im, at["tidebox"], "tidebox", (240, 240, 232), 10, 0.35, "marker")
    letters(im, at["ombo"], "OMBO", (238, 226, 190), 11, 0.42)

    b = at["market"]
    boarded(d, b, (178, 62, 46), rng, 4, 40)
    write(d, into(b, 0.04, 0.10, 0.96, 0.68), "WATERLINE MARKET", (250, 224, 150))
    write(d, into(b, 0.12, 0.72, 0.88, 0.90), "everything is fresh, most of it is dry", WHITE, "label")
    b = at["nan"]
    boarded(d, b, (236, 196, 84), rng, 3)
    write(d, into(b, 0.06, 0.08, 0.94, 0.62), "NAN'S KITCHEN", (150, 44, 36))
    write(d, into(b, 0.10, 0.68, 0.90, 0.88), "you catch it, she knows", INK, "label")
    b = at["tug"]
    boarded(d, b, (70, 96, 108), rng, 3)
    write(d, into(b, 0.06, 0.08, 0.94, 0.62), "TUG'S YARD", (250, 206, 90))
    write(d, into(b, 0.08, 0.68, 0.92, 0.88), "if it sank, it was like that before", WHITE, "label")
    b = at["berth"]
    boarded(d, b, (240, 232, 208), rng, 3, 40)
    write(d, into(b, 0.05, 0.08, 0.95, 0.66), "VISITORS", (30, 84, 112))
    write(d, into(b, 0.08, 0.70, 0.92, 0.90), "tie up here and wipe your feet", (150, 60, 40), "label")
    b = at["stacks"]
    boarded(d, b, (62, 128, 124), rng, 2)
    write(d, into(b, 0.06, 0.12, 0.94, 0.62), "THE STACKS", WHITE)
    write(d, into(b, 0.12, 0.66, 0.88, 0.88), "people sleep here", (246, 222, 160), "label")
    b = at["garden"]
    boarded(d, b, (92, 128, 70), rng, 2)
    write(d, into(b, 0.06, 0.12, 0.94, 0.62), "GARDEN", (250, 240, 200))
    write(d, into(b, 0.10, 0.66, 0.90, 0.88), "ask before you pick", (250, 240, 200), "label")
    b = at["lift"]
    boarded(d, b, (226, 164, 44), rng, 2)
    write(d, into(b, 0.06, 0.10, 0.94, 0.60), "GOODS LIFT", INK)
    write(d, into(b, 0.06, 0.64, 0.94, 0.88), "eight people or one cow", INK, "label")
    b = at["hold"]
    boarded(d, b, (42, 38, 44), rng, 2, 40)
    write(d, into(b, 0.05, 0.08, 0.95, 0.64), "THE HOLD", (226, 90, 62))
    write(d, into(b, 0.12, 0.68, 0.88, 0.90), "after dark, no questions", (214, 206, 190), "label")
    b = at["office"]
    boarded(d, b, (226, 226, 214), rng, 2)
    write(d, into(b, 0.05, 0.10, 0.95, 0.60), "HARBOUR OFFICE", NAVY)
    write(d, into(b, 0.12, 0.66, 0.88, 0.88), "by invitation", (150, 44, 36), "label")
    b = at["fish"]
    boarded(d, b, (78, 132, 160), rng, 2)
    write(d, into(b, 0.06, 0.10, 0.94, 0.60), "FRESH FISH", WHITE)
    write(d, into(b, 0.08, 0.66, 0.92, 0.88), "today's, mostly", (250, 224, 150), "label")
    b = at["maps"]
    boarded(d, b, (234, 214, 164), rng, 2)
    write(d, into(b, 0.06, 0.08, 0.94, 0.62), "PIP'S MAPS", (52, 84, 120))
    write(d, into(b, 0.10, 0.66, 0.90, 0.88), "very nearly to scale", (150, 60, 40), "label")
    b = at["tea"]
    boarded(d, b, (150, 66, 60), rng)
    write(d, into(b, 0.10, 0.12, 0.90, 0.88), "TEA", (250, 224, 150))
    b = at["noodles"]
    boarded(d, b, (236, 226, 196), rng, 2)
    write(d, into(b, 0.05, 0.12, 0.95, 0.88), "HOT NOODLES", (186, 58, 40))
    b = at["rope"]
    boarded(d, b, (172, 132, 86), rng, 2)
    write(d, into(b, 0.05, 0.12, 0.95, 0.62), "ROPE & NET", INK)
    write(d, into(b, 0.05, 0.66, 0.95, 0.90), "knots extra", INK, "label")
    b = at["ice"]
    boarded(d, b, (222, 238, 242), rng)
    write(d, into(b, 0.12, 0.12, 0.88, 0.88), "ICE", (30, 108, 156))
    b = at["mind"]
    boarded(d, b, (238, 200, 60), rng)
    write(d, into(b, 0.05, 0.10, 0.95, 0.58), "MIND THE GAP", INK)
    write(d, into(b, 0.05, 0.62, 0.95, 0.90), "it is full of sea", INK, "label")
    b = at["cat"]
    boarded(d, b, (236, 230, 210), rng)
    write(d, into(b, 0.05, 0.10, 0.95, 0.56), "CAT NOT FOR SALE", (160, 44, 36))
    write(d, into(b, 0.05, 0.60, 0.95, 0.90), "stop asking him", INK, "label")

    for k in "abd":
        window(d, at["win_" + k], rng, k)
    b = at["win_c"]   # a porthole
    cx, cy, r = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2, (b[2] - b[0]) / 2 - 6
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(150, 120, 66), outline=INK, width=9)
    d.ellipse((cx - r * 0.74, cy - r * 0.74, cx + r * 0.74, cy + r * 0.74), fill=(72, 104, 118), outline=INK, width=8)
    d.pieslice((cx - r * 0.66, cy - r * 0.66, cx + r * 0.66, cy + r * 0.66), 190, 280, fill=(120, 154, 164))
    for i in range(8):
        a = i * math.pi / 4 + 0.2
        d.ellipse((cx + r * 0.87 * math.cos(a) - 9, cy + r * 0.87 * math.sin(a) - 9, cx + r * 0.87 * math.cos(a) + 9, cy + r * 0.87 * math.sin(a) + 9), fill=(196, 164, 98), outline=INK, width=3)
    b = at["band"]   # the windows of the bridge: a dark band
    d.rectangle(b, fill=(30, 40, 48))
    n = 4
    for i in range(n):
        q = into(b, (i + 0.05) / n, 0.08, (i + 0.95) / n, 0.92)
        d.rectangle(q, fill=(52, 74, 86), outline=INK, width=8)
        d.polygon(((q[0] + 10, q[1] + 10), (q[0] + 120, q[1] + 10), (q[0] + 10, q[1] + 190)), fill=(98, 130, 142))
        d.polygon(((q[0] + 160, q[1] + 10), (q[0] + 196, q[1] + 10), (q[0] + 60, q[3] - 10), (q[0] + 24, q[3] - 10)), fill=(80, 108, 120))
    b = at["shutter"]
    d.rectangle(b, fill=(150, 156, 156))
    for i in range(15):
        y = b[1] + (b[3] - b[1]) * i / 15
        d.rectangle((b[0], y, b[2], y + 9), fill=(196, 202, 200))
        d.line((b[0], y + 22, b[2], y + 22), fill=(70, 74, 76), width=4)
    write(d, into(b, 0.10, 0.30, 0.90, 0.72), "shut", (188, 66, 48))
    d.rectangle((b[0], b[1], b[2] - 1, b[3] - 1), outline=INK, width=8)
    b = at["solar"]
    x0, y0, x1, y1 = b
    d.rectangle(b, fill=(196, 200, 204))
    for i in range(6):
        for j in range(4):
            q = (x0 + 14 + (x1 - x0 - 22) * i / 6, y0 + 14 + (y1 - y0 - 22) * j / 4, x0 + 6 + (x1 - x0 - 22) * (i + 1) / 6, y0 + 6 + (y1 - y0 - 22) * (j + 1) / 4)
            k = rng.uniform(0.85, 1.2)
            d.rectangle(q, fill=tuple(int(c * k) for c in (30, 52, 104)))
            d.polygon(((q[0], q[1]), (q[0] + 40, q[1]), (q[0], q[1] + 54)), fill=tuple(int(c * k) for c in (62, 92, 152)))
            for m in (0.33, 0.66):
                d.line((q[0] + (q[2] - q[0]) * m, q[1], q[0] + (q[2] - q[0]) * m, q[3]), fill=(120, 140, 176), width=2)
    d.rectangle((x0, y0, x1 - 1, y1 - 1), outline=INK, width=6)

    b = at["door_a"]   # planks, once blue
    boarded(d, b, (72, 118, 140), rng, 0, 30)
    for i in range(1, 4):
        x = b[0] + (b[2] - b[0]) * i / 4
        d.line((x, b[1], x, b[3]), fill=(28, 48, 60), width=5)
    for y in (0.12, 0.88):
        q = into(b, 0.06, y - 0.03, 0.94, y + 0.03)
        d.rectangle(q, fill=(96, 144, 162), outline=INK, width=4)
    q = into(b, 0.24, 0.20, 0.76, 0.44)
    d.rectangle(q, fill=(226, 176, 96), outline=INK, width=7)
    d.line(((q[0] + q[2]) / 2, q[1], (q[0] + q[2]) / 2, q[3]), fill=INK, width=6)
    q = into(b, 0.76, 0.54, 0.90, 0.60)
    d.ellipse(q, fill=(214, 176, 84), outline=INK, width=4)
    b = at["door_b"]   # a ship's door with its wheel
    d.rectangle(b, fill=(150, 146, 128))
    d.rounded_rectangle(into(b, 0.06, 0.03, 0.94, 0.97), 46, fill=(176, 170, 148), outline=INK, width=8)
    cx, cy = (b[0] + b[2]) / 2, b[1] + (b[3] - b[1]) * 0.55
    d.ellipse((cx - 50, cy - 50, cx + 50, cy + 50), outline=INK, width=16)
    d.ellipse((cx - 47, cy - 47, cx + 47, cy + 47), outline=(190, 70, 48), width=9)
    for a in (0.3, 1.87, 3.44, 5.01):
        d.line((cx, cy, cx + 46 * math.cos(a), cy + 46 * math.sin(a)), fill=INK, width=8)
    d.ellipse((cx - 36, b[1] + 60, cx + 36, b[1] + 132), fill=(226, 176, 96), outline=INK, width=8)
    for y in (0.12, 0.34, 0.76, 0.92):
        d.rectangle(into(b, 0.0, y - 0.02, 0.16, y + 0.02), fill=(110, 104, 90), outline=INK, width=4)
    for k in ("fish", "fruit", "veg", "shell"):
        t = Image.new("RGBA", (at["heap_" + k][2] - at["heap_" + k][0], at["heap_" + k][3] - at["heap_" + k][1]))
        heap(ImageDraw.Draw(t), (0, 0) + t.size, rng, k)
        im.paste(t, at["heap_" + k][:2])

    b = at["post_a"]
    boarded(d, b, (232, 214, 168), rng, 0, 10)
    write(d, into(b, 0.08, 0.06, 0.92, 0.24), "LOST", (170, 44, 36))
    d.ellipse(into(b, 0.26, 0.32, 0.74, 0.62), fill=(222, 136, 60), outline=INK, width=6)
    d.polygon((into(b, 0.28, 0.40, 0, 0)[:2], into(b, 0.30, 0.26, 0, 0)[:2], into(b, 0.44, 0.34, 0, 0)[:2]), fill=(222, 136, 60), outline=INK, width=5)
    d.polygon((into(b, 0.72, 0.40, 0, 0)[:2], into(b, 0.70, 0.26, 0, 0)[:2], into(b, 0.56, 0.34, 0, 0)[:2]), fill=(222, 136, 60), outline=INK, width=5)
    for x in (0.40, 0.60):
        q = into(b, x - 0.03, 0.43, x + 0.03, 0.47)
        d.ellipse(q, fill=INK)
    write(d, into(b, 0.08, 0.68, 0.92, 0.80), "one cat", INK, "label")
    write(d, into(b, 0.08, 0.82, 0.92, 0.94), "do not return", INK, "label")
    b = at["post_b"]
    boarded(d, b, (56, 92, 110), rng, 0, 10)
    d.pieslice(into(b, 0.12, 0.46, 0.88, 1.10), 180, 360, fill=(214, 88, 58), outline=INK, width=6)
    for i in range(5):
        a = math.pi * (1.1 + 0.2 * i)
        cx, cy = (b[0] + b[2]) / 2, b[1] + (b[3] - b[1]) * 0.78
        d.line((cx + 100 * math.cos(a), cy + 100 * math.sin(a), cx + 134 * math.cos(a), cy + 134 * math.sin(a)), fill=(250, 214, 120), width=9)
    write(d, into(b, 0.08, 0.05, 0.92, 0.22), "DANCE", (250, 224, 150))
    write(d, into(b, 0.08, 0.82, 0.92, 0.95), "full moon, deck 2", WHITE, "label")
    b = at["post_c"]
    boarded(d, b, (238, 236, 224), rng, 0, 10)
    write(d, into(b, 0.08, 0.05, 0.92, 0.20), "NOTICE", INK)
    for i in range(7):
        y = b[1] + (b[3] - b[1]) * (0.28 + 0.08 * i)
        d.line((b[0] + 24, y, b[2] - rng.uniform(26, 90), y), fill=(90, 90, 96), width=6)
    d.ellipse(into(b, 0.58, 0.78, 0.86, 0.95), outline=(186, 52, 42), width=8)
    b = at["menu"]
    d.rectangle(b, fill=(128, 88, 56), outline=INK, width=6)
    boarded(d, ints(into(b, 0.05, 0.04, 0.95, 0.96)), (40, 50, 48), rng, 0, 0)
    chalk = (240, 238, 226)
    for i, (text, c) in enumerate((("TODAY", (250, 214, 120)), ("fish soup", chalk), ("soup of fish", chalk), ("fish", chalk), ("no soup", (236, 130, 96)))):
        write(d, into(b, 0.12, 0.08 + 0.17 * i, 0.88, 0.22 + 0.17 * i), text, c, "marker" if i == 0 else "label")
    b = at["chart"]
    boarded(d, b, (226, 206, 160), rng, 0, 14)
    for i in range(9):
        x, y, r = rng.uniform(b[0] + 50, b[2] - 50), rng.uniform(b[1] + 50, b[3] - 50), rng.uniform(16, 40)
        d.polygon([(x + r * rng.uniform(0.7, 1.2) * math.cos(a), y + r * rng.uniform(0.6, 1.1) * math.sin(a)) for a in np.linspace(0, 6.0, 9)], fill=(150, 160, 96), outline=INK, width=4)
    x, y = b[0] + 40, b[3] - 60
    for i in range(9):
        nx, ny = x + rng.uniform(24, 48), y - rng.uniform(-10, 40)
        d.line((x, y, nx - 12, ny + 6), fill=(178, 52, 42), width=6)
        x, y = nx, ny
    d.line((x - 14, y - 14, x + 14, y + 14), fill=(178, 52, 42), width=8)
    d.line((x - 14, y + 14, x + 14, y - 14), fill=(178, 52, 42), width=8)
    b = at["flag_a"]
    d.rectangle(b, fill=(38, 92, 120))
    d.rectangle(into(b, 0, 0.62, 1, 1), fill=(236, 222, 184))
    d.ellipse(into(b, 0.34, 0.18, 0.66, 0.70), fill=(240, 190, 70), outline=INK, width=4)
    b = at["flag_b"]
    d.rectangle(b, fill=(190, 62, 46))
    d.polygon((into(b, 0, 0, 0, 0)[:2], into(b, 0.55, 0.5, 0, 0)[:2], into(b, 0, 1, 0, 0)[:2]), fill=(240, 226, 190), outline=INK, width=4)
    b = at["flag_c"]
    d.rectangle(b, fill=(240, 226, 190))
    for i in range(3):
        d.rectangle(into(b, i / 3 + 0.02, 0, i / 3 + 0.18, 1), fill=(62, 128, 124))
    b = at["clock"]
    d.ellipse((b[0] + 4, b[1] + 4, b[2] - 4, b[3] - 4), fill=(240, 236, 218), outline=INK, width=9)
    cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
    for i in range(12):
        a = i * math.pi / 6
        d.line((cx + 54 * math.cos(a), cy + 54 * math.sin(a), cx + 64 * math.cos(a), cy + 64 * math.sin(a)), fill=INK, width=5)
    d.line((cx, cy, cx + 30, cy - 22), fill=INK, width=8)
    d.line((cx, cy, cx - 8, cy - 50), fill=INK, width=6)

    for name, n, colours in (("weed", 150, [(58, 84, 44), (84, 104, 50), (44, 62, 44), (106, 112, 66)]), ("drip", 70, [(112, 52, 24), (84, 38, 20), (140, 70, 30)])):
        b = at[name]
        h = b[3] - b[1]
        d.rectangle((b[0], b[1], b[2], b[1] + h * (0.34 if name == "weed" else 0.03)), fill=colours[0])
        for _ in range(n):
            x, long, w = rng.uniform(b[0] + 12, b[2] - 12), h * rng.uniform(0.35, 0.98) * (1 if name == "weed" else rng.uniform(0.4, 1)), rng.uniform(5, 13) if name == "weed" else rng.uniform(3, 11)
            d.polygon(((x - w, b[1]), (x + w, b[1]), (x + rng.uniform(-3, 3), b[1] + long)), fill=rng.choice(colours))

    a = np.asarray(im).copy()
    rgb = weather(Image.fromarray(a[..., :3]), 9, 0.14)
    out = np.dstack([np.asarray(rgb), a[..., 3]])
    # the colour goes on under the see-through part, or its edges would be dark from afar
    from scipy import ndimage as ndi
    for k in SEE_THROUGH:
        x0, y0, x1, y1 = at[k]
        q = out[y0:y1, x0:x1]
        none = q[..., 3] == 0
        if none.any() and not none.all():
            i = ndi.distance_transform_edt(none, return_distances=False, return_indices=True)
            q[..., :3] = q[i[0], i[1], :3]
    return Image.fromarray(out).resize((WIDE, HIGH), Image.LANCZOS)


def chart():
    """Pip's chart of the whole sea. The places are where they are in game/scripts/places.gd."""
    w, h = 1024, 683
    im = Image.new("RGBA", (w * 2, h * 2))
    d = ImageDraw.Draw(im)
    rng = random.Random(5)
    boarded(d, (0, 0, w * 2, h * 2), (222, 204, 160), rng, 6, 0)
    at = lambda x, z: (430 + z * -2.3, 700 + x * 1.72)   # north is to the right, because the board is wide
    d.rectangle((40, 40, w * 2 - 40, h * 2 - 40), outline=(120, 74, 44), width=9)
    for i in range(1, 9):
        d.line((40 + i * 218, 46, 40 + i * 218, h * 2 - 46), fill=(190, 172, 130), width=3)
    for i in range(1, 6):
        d.line((46, 40 + i * 214, w * 2 - 46, 40 + i * 214), fill=(190, 172, 130), width=3)
    places = [("home", -24, -44, 46, "HOME"), ("wreck", 150, -78, 30, "the wreck"), ("bar", -130, 70, 34, "sandbar"), ("reef", 75, 75, 30, "reef garden"), ("rocks", 30, -205, 26, "gull rocks"), ("light", 158, -318, 16, "drowned light"),
              ("plane", 236, -214, 16, "a PLANE"), ("pump", 64, -372, 16, "pump"), ("arch", -118, -236, 22, "the arch"), ("gone", -58, -424, 24, "sometimes here")]
    route = [at(-24, -44), at(60, -150), at(90, -300), at(170, -400), at(250, -470)]
    for (ax, ay), (bx, by) in zip(route[:-1], route[1:]):
        n = int(math.hypot(bx - ax, by - ay) / 46)
        for i in range(n):
            q = i / n
            d.line((ax + (bx - ax) * q, ay + (by - ay) * q, ax + (bx - ax) * (q + 0.55 / n), ay + (by - ay) * (q + 0.55 / n)), fill=(186, 52, 40), width=11)
    for kind, x, z, r, name in places:
        cx, cy = at(x, z)
        r *= 1.35
        green = {"home": (126, 156, 84), "bar": (232, 206, 130), "gone": (232, 206, 130), "reef": (212, 120, 104)}.get(kind, (150, 140, 124))
        d.polygon([(cx + r * rng.uniform(0.75, 1.15) * math.cos(a), cy + r * rng.uniform(0.7, 1.05) * math.sin(a)) for a in np.linspace(0, 5.9, 12)], fill=green, outline=INK, width=7)
        if kind == "home":
            d.line((cx, cy + 10, cx + 8, cy - 46), fill=(110, 74, 44), width=12)
            for a in (0.3, 1.0, 2.0, 2.8):
                d.line((cx + 8, cy - 46, cx + 8 + 44 * math.cos(a), cy - 46 - 26 * math.sin(a) + 12), fill=(66, 112, 58), width=14)
        write(d, (cx - 190, cy + r + 4, cx + 190, cy + r + 62), name, (44, 58, 84), "marker")
    cx, cy = at(262, -476)
    d.ellipse((cx - 74, cy - 74, cx + 74, cy + 74), fill=(28, 24, 26), outline=(84, 56, 38), width=16)   # the hole, or a knot in the wood
    write(d, (cx - 230, cy - 170, cx + 230, cy - 84), "US", (186, 52, 40), "marker")
    write(d, (1010, 70, 1980, 210), "THE WHOLE SEA", (44, 58, 84), "marker")
    write(d, (1250, 206, 1960, 268), "by Pip. all of it. twice", (44, 58, 84), "label")
    write(d, (70, 1236, 470, 1310), "Pip", (186, 52, 40), "marker"); write(d, (1560, 1240, 1960, 1306), "also Pip", (186, 52, 40), "marker")
    for x, y in ((640, 1210), (1240, 420), (560, 330)):   # a beast or two
        for k in range(3):
            d.arc((x + k * 70, y - 34, x + 62 + k * 70, y + 34), 180, 360, fill=(40, 104, 108), width=13)
        d.ellipse((x - 44, y - 40, x - 4, y - 4), fill=(40, 104, 108)); d.ellipse((x - 34, y - 32, x - 24, y - 22), fill=WHITE)
    cx, cy = 240, 250   # which way is which
    for k in range(4):
        a = k * math.pi / 2
        d.polygon(((cx + 92 * math.cos(a), cy + 92 * math.sin(a)), (cx + 20 * math.cos(a + 0.8), cy + 20 * math.sin(a + 0.8)), (cx + 20 * math.cos(a - 0.8), cy + 20 * math.sin(a - 0.8))), fill=(186, 52, 40) if k == 0 else (44, 58, 84), outline=INK, width=4)
    write(d, (cx + 96, cy - 34, cx + 170, cy + 34), "N", (186, 52, 40), "marker")
    return weather(im.convert("RGB"), 4, 0.2).resize((w, h), Image.LANCZOS)


if __name__ == "__main__":
    out = sys.argv[1]
    chart().save(os.path.join(out, "town_chart.webp"), quality=82, method=6)
    im = signs()
    im.save(os.path.join(out, "town_signs.webp"), quality=86, method=6, exact=True)
    print("signs", os.path.getsize(os.path.join(out, "town_signs.webp")) // 1024, "kB")
