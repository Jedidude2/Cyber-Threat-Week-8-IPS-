"""Ink the scans that bench_scans.py cuts down, and draw the pictures that food, clay and coal are painted with.

Usage:  python bench_textures.py <folder of downloads> <output folder> [name ...]
"""
import os
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as ndi
import inkify as K
import make_textures as T

SCANS = {
    "hearth": ("stone_fire_pit", 512, dict(line=1.2, fine=0.45, calm=3.0, gain=1.5, saturation=1.0)),
    "pot": ("pot_enamel_01", 512, dict(gain=1.35)),
    "vice": ("bench_vice_01", 512, dict(gain=1.5)),
    "bench_hammer": ("cross_pein_hammer", 512, dict(gain=1.35)),
    "bench_saw": ("handsaw_wood", 512, dict(gain=1.35)),
    "bench_knife": ("fish_knife", 512, dict(gain=1.3)),
    "board": ("wooden_cutting_board", 512, dict(gain=1.1)),
    "barrel_open": ("wine_barrel_01", 512, dict(gain=1.35)),
}

CELL = 256   # one picture on the goods sheet
CELLS = {}   # name: (column, row). make_goods.py reads this


def cell(name, x, y):
    def keep(f):
        CELLS[name] = (x, y, f)
        return f
    return keep


def clouds(n, seed, wide):
    f = np.fft.fftfreq(n)[:, None] ** 2 + np.fft.fftfreq(n)[None] ** 2
    c = np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).standard_normal((n, n))) * np.exp(-f * (2 * np.pi * wide) ** 2 / 2)).real
    return c / c.std()


def tone(a, steps):
    """Cut a smooth picture into flat patches: steps is [(above, shade), ...] from low to high."""
    out = np.full(a.shape, steps[0][1], float)
    for low, shade in steps[1:]:
        out = np.where(a > low, shade, out)
    return out


def grey(a):
    return np.repeat(np.clip(a, 0, 1)[..., None], 3, axis=2)


def inked(rgb, ink):
    ink = np.clip(ink, 0, 1)[..., None]
    return rgb * (1 - ink) + K.INK * ink


def grid(n):
    v, u = np.mgrid[0:n, 0:n] / n
    return u, v


@cell("flesh", 0, 0)
def flesh(n):
    """Fish meat: flakes that bend back along the middle, with pale lines between them. u runs from head to tail."""
    u, v = grid(n)
    w = clouds(n, 3, 9) * 0.012
    k = (u + 0.20 * np.abs(v - 0.5) ** 0.8 + w) * 11.0
    f = np.abs((k % 1.0) - 0.5) * 2.0
    a = tone(clouds(n, 4, 12) + 1.2 * (0.5 - np.abs(v - 0.5)), [(-9, 0.88), (0.2, 0.94), (1.3, 0.99)])
    a = np.where(f > 0.80, 1.06, a)
    ink = np.clip((f - 0.55) / 0.05, 0, 1) * np.clip((0.70 - f) / 0.05, 0, 1) * 0.42
    mid = np.abs(v - 0.5 + 0.01 * np.sin(u * 30))
    ink = np.maximum(ink, np.clip((0.012 - mid) / 0.006, 0, 1) * 0.55)
    return inked(grey(a), ink)


@cell("skin", 0, 1)
def skin(n):
    """Scales in rows, dark along the back (v 0) and pale on the belly."""
    u, v = grid(n)
    k = 17
    row = np.floor(v * k)
    x = (u * k * 1.1 + 0.5 * (row % 2)) % 1.0
    y = (v * k) % 1.0
    r = np.hypot((x - 0.5) * 1.15, y - 0.05)
    a = 0.62 + 0.30 * np.clip(v * 1.7, 0, 1)
    a = a * np.where(y > 0.62, 0.90, 1.0) + 0.10 * ((x - 0.35) ** 2 + (y - 0.35) ** 2 < 0.02)
    ink = np.clip((np.abs(r - 0.80) - 0.02) / -0.06 + 0.4, 0, 1) * 0.55
    return inked(grey(a) * np.array([0.92, 0.98, 1.04]), ink)


@cell("coal", 1, 0)
def coal(n):
    u, v = grid(n)
    a = tone(clouds(n, 7, 14), [(-9, 0.30), (-0.2, 0.40), (0.9, 0.52), (1.7, 0.68)])
    c = np.abs(clouds(n, 8, 10))
    crack = np.clip((0.10 - c) / 0.05, 0, 1)
    c2 = np.abs(((v * 7 + clouds(n, 9, 16) * 0.10) % 1.0) - 0.5)
    crack = np.maximum(crack, np.clip((c2 - 0.44) / 0.03, 0, 1) * 0.9)
    return inked(grey(a) * np.array([0.98, 0.98, 1.05]), crack)


@cell("weave", 2, 0)
def weave(n):
    """Coarse cloth, threads over and under."""
    u, v = grid(n)
    k = 26
    x, y = u * k, v * k
    over = ((np.floor(x) + np.floor(y)) % 2) > 0
    across = np.where(over, np.abs((y % 1) - 0.5), np.abs((x % 1) - 0.5))
    a = np.where(across > 0.40, 0.70, np.where(across > 0.25, 0.90, 1.0))
    a = a * (1.0 - 0.09 * (clouds(n, 10, 18) > 0.7))
    return inked(grey(a), 0.35 * (across > 0.46))


@cell("husk", 3, 0)
def husk(n):
    """The hair on a coconut."""
    streak = ndi.gaussian_filter(np.random.default_rng(11).random((n, n)), (0.8, 13), mode="wrap")
    streak = (streak - streak.mean()) / streak.std()
    a = tone(streak, [(-9, 0.62), (-0.6, 0.80), (0.5, 0.95), (1.4, 1.10)])
    return inked(grey(a), np.clip((-streak - 1.25) * 1.6, 0, 1) * 0.8)


@cell("shell", 1, 1)
def shell(n):
    """A crab: spots, bumps and a shine."""
    a = tone(clouds(n, 12, 20), [(-9, 0.82), (0.0, 0.92), (1.1, 1.02)])
    dice = np.random.default_rng(13)
    im = Image.fromarray((np.clip(a, 0, 1.0) * 235).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for i in range(70):
        x, y, r = dice.uniform(0, n), dice.uniform(0, n), dice.uniform(1.5, 5.0)
        d.ellipse([x - r, y - r, x + r, y + r], fill=int(dice.choice([255, 255, 140, 120])))
    return grey(np.asarray(im.filter(ImageFilter.GaussianBlur(0.7))) / 255.0)


@cell("weed", 2, 1)
def weed(n):
    """A blade of kelp: a rib down the middle, veins, and a darker frilly edge. u runs along it."""
    u, v = grid(n)
    side = np.abs(v - 0.5) * 2
    veins = np.abs((((u * 13) + side * 2.2 + clouds(n, 14, 14) * 0.08) % 1.0) - 0.5)
    a = tone(clouds(n, 15, 15) - side, [(-9, 0.78), (-0.7, 0.92), (0.4, 1.06)])
    a = np.where(side < 0.10, 1.22, a)
    ink = np.clip((veins - 0.43) / 0.04, 0, 1) * 0.55 * (side > 0.12)
    ink = np.maximum(ink, np.clip((side - 0.90) / 0.06, 0, 1) * 0.8)
    ink = np.maximum(ink, np.clip((0.035 - np.abs(side - 0.13)) / 0.02, 0, 1) * 0.6)
    return inked(grey(a), ink)


@cell("steel", 3, 1)
def steel(n):
    """New metal: clean, with file marks and a few pits from the mould."""
    streak = ndi.gaussian_filter(np.random.default_rng(16).random((n, n)), (0.7, 22), mode="wrap")
    streak = (streak - streak.mean()) / streak.std()
    a = tone(clouds(n, 17, 22), [(-9, 0.80), (0.1, 0.90), (1.2, 1.0)]) + 0.07 * (streak > 1.2)
    pits = np.clip((clouds(n, 18, 2.4) - 2.5) * 2.0, 0, 1)
    return inked(grey(a), np.maximum(pits, 0.45 * np.clip((-streak - 1.9) * 2, 0, 1)))


@cell("tread", 1, 2)
def tread(n):
    """The outside of a tyre."""
    u, v = grid(n)
    zig = v * 5 + 0.22 * np.abs(((u * 9) % 1.0) - 0.5) * 2
    groove = np.abs((zig % 1.0) - 0.5) * 2
    cut = np.abs(((u * 18 + np.floor(zig) * 0.5) % 1.0) - 0.5) * 2
    a = tone(clouds(n, 19, 16), [(-9, 0.86), (0.3, 0.98), (1.3, 1.12)])
    ink = np.maximum(np.clip((groove - 0.80) / 0.06, 0, 1), np.clip((cut - 0.86) / 0.05, 0, 1) * 0.8)
    return inked(grey(a), ink * 0.9)


@cell("meat", 0, 2)
def meat(n):
    """The white of a coconut."""
    a = tone(clouds(n, 20, 24), [(-9, 0.93), (0.4, 1.0)])
    lines = np.clip((clouds(n, 21, 5) - 2.1) * 2, 0, 1) * 0.35
    return inked(grey(a), lines)


@cell("sand", 2, 2)
def sand(n):
    a = tone(clouds(n, 22, 12), [(-9, 0.86), (-0.2, 0.95), (1.0, 1.04)])
    grain = np.random.default_rng(23).standard_normal((n, n))
    grain = ndi.gaussian_filter(grain, 0.9, mode="wrap")
    grain /= grain.std()
    return inked(grey(a + 0.10 * (grain > 1.9)), np.clip((-grain - 2.0) * 1.8, 0, 1) * 0.7)


@cell("broth", 3, 2)
def broth(n):
    """Stew, seen from above."""
    im = Image.new("RGB", (n, n), (214, 128, 52))
    d = ImageDraw.Draw(im)
    dice = np.random.default_rng(24)
    for i in range(26):
        x, y, r = dice.uniform(0, n), dice.uniform(0, n), dice.uniform(5, 16)
        d.ellipse([x - r, y - r, x + r, y + r], outline=(248, 190, 96), width=2, fill=(228, 146, 62))
    for i in range(22):   # bits of green
        x, y, a = dice.uniform(0, n), dice.uniform(0, n), dice.uniform(0, 3.1)
        dx, dy = np.cos(a) * 9, np.sin(a) * 9
        d.line([x - dx, y - dy, x + dx, y + dy], fill=(40, 66, 30), width=6)
        d.line([x - dx, y - dy, x + dx, y + dy], fill=(96, 138, 52), width=3)
    return np.asarray(im.filter(ImageFilter.GaussianBlur(0.7))) / 255.0


@cell("hide", 0, 3)
def hide(n):
    """Leather, for the bellows."""
    c = np.abs(clouds(n, 25, 6))
    a = tone(clouds(n, 26, 18), [(-9, 0.80), (0.0, 0.92), (1.2, 1.05)])
    return inked(grey(a), np.clip((0.07 - c) / 0.05, 0, 1) * 0.5)


@cell("plain", 1, 3)
def plain(n):
    a = tone(clouds(n, 27, 26), [(-9, 0.90), (0.7, 0.97), (1.5, 1.03)])
    return inked(grey(a), np.clip((clouds(n, 28, 3) - 2.7) * 2, 0, 1) * 0.5)


@cell("grit", 2, 3)
def grit(n):
    """A grindstone: fine grey stone."""
    grain = ndi.gaussian_filter(np.random.default_rng(29).standard_normal((n, n)), 1.3, mode="wrap")
    grain /= grain.std()
    a = tone(clouds(n, 30, 16), [(-9, 0.84), (0.2, 0.93), (1.3, 1.0)]) - 0.09 * (grain > 1.4) + 0.06 * (grain < -1.6)
    return inked(grey(a), np.clip((grain - 2.4) * 2, 0, 1) * 0.6)


@cell("glint", 3, 3)
def glint(n):
    """Slanting streaks of light, for a pane of glass."""
    u, v = grid(n)
    d = u + v * 0.8
    a = np.full((n, n), 0.86)
    for at, wide in ((0.45, 0.10), (0.62, 0.035), (1.22, 0.07)):
        a = np.where(np.abs(d - at) < wide, 1.25, a)
    return np.clip(grey(a), 0, 1)


def goods(out):
    """All of them on one sheet."""
    big = np.zeros((CELL * 4, CELL * 4, 3))
    big[:] = 0.8
    for x, y, f in CELLS.values():
        big[y * CELL:(y + 1) * CELL, x * CELL:(x + 1) * CELL] = np.clip(f(CELL * 2).reshape(CELL, 2, CELL, 2, 3).mean((1, 3)), 0, 1)
    p = os.path.join(out, "goods.webp")
    Image.fromarray((big * 255 + 0.5).astype(np.uint8)).save(p, quality=90, method=6)
    return f"goods: {os.path.getsize(p) // 1024} KB"


def clay(out, n=1024):
    """Sun-baked clay with cracks and the marks of the hands that smoothed it. Joins up at the edges."""
    hand = clouds(n, 41, 26) + 0.4 * clouds(n, 42, 9)
    base = np.array([0.80, 0.52, 0.34])
    a = tone(hand, [(-9, 0.74), (-0.7, 0.86), (0.3, 0.97), (1.4, 1.10)])
    rgb = base * a[..., None]
    soot = np.clip(clouds(n, 43, 40) - 1.0, 0, 1)[..., None]
    rgb = rgb * (1 - soot * 0.35)
    c = np.minimum(np.abs(clouds(n, 44, 22)), np.abs(clouds(n, 45, 30)) * 1.3)
    ink = np.clip((0.045 - c) / 0.025, 0, 1) * (clouds(n, 46, 40) > -0.5)
    dabs = np.clip((clouds(n, 47, 4) - 2.2) * 1.6, 0, 1) * 0.7
    im = Image.fromarray((np.clip(inked(rgb, np.maximum(ink, dabs)), 0, 1) * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS)
    p = os.path.join(out, "clay.webp")
    im.save(p, quality=88, method=6)
    return f"clay: {os.path.getsize(p) // 1024} KB"


if __name__ == "__main__":
    src, out, *names = sys.argv[1:]
    T.MODELS.update(SCANS)
    if not names or "goods" in names:
        print(goods(out))
    if not names or "clay" in names:
        print(clay(out))
    for n in SCANS:
        if not names or n in names:
            print(T.make((n, src, out)))
