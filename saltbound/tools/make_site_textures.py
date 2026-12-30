"""Draw what the new places wear: blocks of stone under whitewash, and the painted numbers and words.

Usage:  python make_site_textures.py <output folder> <font file>

site_stone   red: how light the stone is, green: how long the whitewash holds on, blue: 1 minus the pen. One tile is 4 x 4 m.
site_signs   white letters with bits missing. The mesh chooses the colour. Where each one is stands in SIGNS in make_sites.py.
Rows of site_stone count upwards from the bottom.
"""
import os
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi


def even(a):
    r = np.empty(a.size, np.float32)
    r[np.argsort(a, axis=None)] = np.linspace(0, 1, a.size, dtype=np.float32)
    return r.reshape(a.shape)


def noise(h, w, size, seed):
    a = ndi.gaussian_filter(np.random.default_rng(seed).random((h, w)).astype(np.float32), size, mode="wrap")
    return (a - a.mean()) / a.std()


def stone(n=1024, metres=4.0):
    px = n / metres
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / px
    warp = 0.012 * noise(n, n, 18, 1), 0.012 * noise(n, n, 18, 2)
    X, Y = x + warp[0], y + warp[1]
    rows = 9
    high = metres / rows
    row = np.floor(Y / high).astype(int) % rows
    rng = np.random.default_rng(5)
    tone, joint = np.zeros((n, n), np.float32), np.full((n, n), 9.0, np.float32)
    joint = np.minimum(joint, np.minimum(Y % high, high - Y % high))
    for r in range(rows):
        cuts, at = [], rng.uniform(0, 0.4)
        start = at
        while at < start + metres - 0.42:
            cuts.append(at); at += rng.uniform(0.62, 1.05)
        cuts.append(start + metres)
        inside = row == r
        shift = (X - start) % metres
        k = np.searchsorted(np.array(cuts) - start, shift, side="right") - 1
        light = rng.uniform(0.25, 0.85, len(cuts) + 2)
        edges = np.array(cuts) - start
        near = np.minimum(np.abs(shift - edges[np.clip(k, 0, len(edges) - 1)]), np.abs(edges[np.clip(k + 1, 0, len(edges) - 1)] - shift))
        tone = np.where(inside, light[k], tone)
        joint = np.where(inside, np.minimum(joint, near), joint)
    grain = noise(n, n, 1.4, 7) * 0.09 + noise(n, n, 5, 8) * 0.08
    tone = np.clip(tone + grain + 0.10 * noise(n, n, 40, 9), 0, 1)
    seam = np.clip(1.5 - joint * px / 2.4 / np.maximum(1 + 0.4 * noise(n, n, 12, 10), 0.4), 0, 1)
    crack = np.clip(1.0 - np.abs(noise(n, n, 22, 11) + 0.25 * noise(n, n, 4, 12)) * 9, 0, 1) * (noise(n, n, 60, 13) > 0.7)
    pits = np.clip((noise(n, n, 1.9, 14) - 2.35) * 2, 0, 1)
    pen = np.clip(np.maximum.reduce([seam * 0.92, crack * 0.8, pits * 0.8]), 0, 1)
    holds = even(noise(n, n, 26, 15) + 0.55 * noise(n, n, 7, 16) + 0.25 * noise(n, n, 2, 17) - 0.8 * np.clip(1 - joint * px / 9, 0, 1) - 0.25 * (tone - 0.5))
    return np.dstack([tone, holds, 1 - pen])


def signs(font, w=1024, h=512):
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    big = ImageFont.truetype(font, 250)
    for i, t in enumerate("123457"):
        d.text(((i + 0.5) * w / 8, h * 0.25), t, font=big, fill=255, anchor="mm")
    for x in (0.815, 0.935):                               # this way up
        c, y0, y1, q = x * w, h * 0.07, h * 0.43, w * 0.045
        d.polygon([(c, y0), (c + q, y0 + q * 1.3), (c + q * 0.42, y0 + q * 1.3), (c + q * 0.42, y1), (c - q * 0.42, y1), (c - q * 0.42, y0 + q * 1.3), (c - q, y0 + q * 1.3)], fill=255)

    def word(t, box, size):
        x0, y0, x1, y1 = box
        f = ImageFont.truetype(font, size)
        while d.textlength(t, font=f) > (x1 - x0) * w * 0.95:
            size -= 4
            f = ImageFont.truetype(font, size)
        d.text(((x0 + x1) / 2 * w, (y0 + y1) / 2 * h), t, font=f, fill=255, anchor="mm")
    word("SB - 147", (0.0, 0.5, 0.5, 0.75), 150)
    word("PUMP No. 7", (0.5, 0.5, 1.0, 0.75), 120)
    word("KEEP CLEAR", (0.0, 0.75, 0.5, 1.0), 120)
    word("FRESH WATER", (0.5, 0.75, 1.0, 1.0), 120)
    a = np.asarray(im, np.float32) / 255
    fog = even(noise(h, w, 9, 3) + 0.6 * noise(h, w, 2.2, 4))
    a = a * np.clip((fog - 0.10) * 12 + 0.5, 0, 1)
    return np.dstack([np.ones((h, w, 3), np.float32), a])


def put(path, a, **how):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(path, method=6, **how)
    print(os.path.basename(path), os.path.getsize(path) // 1024, "KB")


if __name__ == "__main__":
    out, font = sys.argv[1:3]
    put(os.path.join(out, "site_stone.webp"), stone(), quality=86)
    put(os.path.join(out, "site_signs.webp"), signs(font), quality=80)
