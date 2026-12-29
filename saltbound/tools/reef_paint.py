"""Draws the pictures for everything under water.

  reef.webp       one sheet of patches for corals, weed, shells and sponges. The colours come from the meshes, so it is grey
  sea_fan.webp    the lace of a sea fan, with holes in it
  reef_rock.webp  coral rock, inked from a scan
  net.webp        the net of light that waves throw on the bottom

Usage:  python reef_paint.py <folder of downloads> <output folder> [name ...]
"""
import os
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from scipy.spatial import cKDTree
import inkify as K
from reef_kit import PATCH, ramp

rng = np.random.default_rng(8)


def even(a, low=0.0, high=1.0):
    a = a - a.min()
    return low + (high - low) * a / max(a.max(), 1e-9)


def cloud(h, w, size, wrap=True):
    a = ndi.gaussian_filter(rng.normal(size=(h, w)), size, mode="wrap" if wrap else "nearest")
    return (a - a.mean()) / a.std()


def inked(height, tone, deep=3.0, **how):
    """Paints a relief: height and tone are both 0 to 1. Comes back as a grey picture with ink in its hollows."""
    gx, gy = np.gradient(ndi.gaussian_filter(height, 1.0), axis=1), np.gradient(ndi.gaussian_filter(height, 1.0), axis=0)
    n = np.dstack([-gx * deep * 8, gy * deep * 8, np.ones_like(gx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    hollow = ndi.gaussian_filter(height, 9) - height
    ao = np.clip(1 - np.clip(hollow, 0, 1) * 2.2, 0.25, 1)
    light = np.clip(0.80 + 0.45 * (n[..., 0] * -0.4 + n[..., 1] * 0.7), 0.4, 1.2)
    a = (tone * light)[..., None] * np.array([1.0, 0.985, 0.955])
    opts = dict(paint=7, levels=5, ink=1.0, fine=0.5, highlight=0.45, saturation=1.0, contrast=1.05, line=1.3, calm=2.0)
    opts.update(how)
    return K.inkify(np.clip(a, 0, 1).astype(np.float32), (n * 0.5 + 0.5).astype(np.float32), ao.astype(np.float32), **opts)


def dots(h, w, gap, jitter=0.28):
    """Middles of little cups, packed like honeycomb but not too neatly."""
    ys = np.arange(-1, h / (gap * 0.866) + 2)
    pts = [((x + 0.5 * (int(y) % 2)) * gap, y * gap * 0.866) for y in ys for x in np.arange(-1, w / gap + 2)]
    return np.array(pts) + rng.normal(0, gap * jitter * 0.5, (len(pts), 2))


def polyp(h, w):
    gap = 37.0
    p = dots(h, w, gap)
    y, x = np.mgrid[0:h, 0:w].astype(float)
    wob = np.dstack([x + cloud(h, w, 9) * 1.6, y + cloud(h, w, 9) * 1.6])
    d, i = cKDTree(p).query(wob, k=2)
    size = rng.uniform(0.75, 1.15, len(p))[i[..., 0]]
    r = d[..., 0] / (gap * 0.5 * size)
    cup = np.exp(-((r - 0.52) / 0.20) ** 2) + 0.18 * np.exp(-(r / 0.16) ** 2)
    edge = np.clip((d[..., 1] - d[..., 0]) / (gap * 0.30), 0, 1)
    height = 0.55 * cup + 0.25 * edge + 0.05 * cloud(h, w, 3)
    tone = 0.86 + 0.14 * cup - 0.38 * np.exp(-(r / 0.27) ** 2) - 0.10 * (1 - edge)
    return inked(even(height), np.clip(tone, 0, 1), 2.0, line=0.95, fine=0.35, ink=0.75, gain=1.18)


def brain(h, w):
    """Winding ridges, grown by letting a pattern sharpen itself."""
    a = rng.normal(size=(h // 2, w // 2)) * 0.3
    for i in range(46):
        a = np.tanh(3.2 * (ndi.gaussian_filter(a, 4.3, mode="wrap") - ndi.gaussian_filter(a, 7.6, mode="wrap")) * 6)
    a = ndi.zoom(a, 2, order=1)
    a = ndi.gaussian_filter(a, 3.0)
    a = ndi.gaussian_filter(np.maximum(a, -0.35), 4.0)   # wide ridges and narrow grooves
    height = even(np.sqrt(even(a)))
    gx, gy = np.gradient(ndi.gaussian_filter(height, 5), axis=1), np.gradient(ndi.gaussian_filter(height, 5), axis=0)
    yy, xx = np.mgrid[0:h, 0:w]
    comb = np.sin((xx * gy - yy * gx) / (np.hypot(gx, gy) + 1e-6) * 0.55)          # fine teeth across the ridges
    tone = 0.70 + 0.28 * ramp(0.30, 0.80, height) - 0.06 * (comb > 0.3) * ramp(0.2, 0.5, height) * ramp(0.95, 0.7, height) - 0.12 * ramp(0.30, 0.05, height)
    return inked(height, np.clip(tone, 0, 1), 2.2, line=1.1, fine=0.35, ink=0.85, gain=1.12)


def ridge(h, w):
    y, x = np.mgrid[0:h, 0:w].astype(float)
    bend = cloud(h, w, (24, 90)) * 7
    f = 0.5 + 0.5 * np.sin((y + bend) / h * 2 * np.pi * 15 + cloud(h, w, (10, 40)) * 0.5)
    rings = 0.5 + 0.5 * np.sin((x + cloud(h, w, (60, 14)) * 10) / w * 2 * np.pi * 9)
    height = even(0.8 * f ** 0.8 + 0.25 * rings + 0.05 * cloud(h, w, 4))
    tone = 0.70 + 0.24 * f - 0.10 * (rings < 0.12) + 0.05 * rings
    return inked(height, np.clip(tone, 0, 1), 2.4, line=0.9, fine=0.4, ink=0.85, gain=1.15)


def strap(h, w, veins, crumple, rib):
    y, x = np.mgrid[0:h, 0:w].astype(float)
    v = np.abs(y / h - 0.5) * 2
    lines = 0.5 + 0.5 * np.sin(y / h * 2 * np.pi * veins + cloud(h, w, (6, 70)) * 0.5)
    folds = cloud(h, w, (h * 0.10, h * 0.055)) * crumple
    mid = np.exp(-(v / 0.10) ** 2) * rib
    height = even(0.30 * lines + 0.5 * folds + 0.9 * mid)
    tone = 0.80 + 0.10 * (lines > 0.5) + 0.12 * folds.clip(-1, 1) + 0.12 * mid - 0.10 * ramp(0.75, 1.0, v)
    a = inked(height, np.clip(tone, 0.2, 1), 2.4, line=1500.0 / (h * 6 + 400) * 0.85, fine=0.4, ink=0.8, gain=1.15)
    rim = ramp(0.90, 0.97, v)[..., None]
    return a * (1 - rim) + K.INK * rim


def flesh(h, w):
    y, x = np.mgrid[0:h, 0:w].astype(float)
    f = cloud(h, w, (6, 60))
    return inked(even(f), np.clip(0.90 + 0.05 * f, 0, 1), 0.9, fine=0.3, ink=0.55, line=0.9, highlight=0.2, gain=1.15)


def spots(h, w):
    p = dots(h, w, 74, 0.7)
    y, x = np.mgrid[0:h, 0:w].astype(float)
    d, i = cKDTree(p).query(np.dstack([x + cloud(h, w, 12) * 5, y + cloud(h, w, 12) * 5]))
    r = d / (13 * rng.uniform(0.5, 1.35, len(p))[i])
    tone = 0.70 + 0.30 * np.exp(-((r - 1.75) / 0.4) ** 2) - 0.58 * ramp(1.25, 0.95, r) + 0.05 * cloud(h, w, 20)
    return inked(even(cloud(h, w, 14)), np.clip(tone, 0.08, 1), 0.7, fine=0.3, ink=0.7, highlight=0.1, gain=1.15)


def pores(h, w):
    pts = rng.uniform(-20, max(h, w) + 20, (330, 2))
    y, x = np.mgrid[0:h, 0:w].astype(float)
    d, i = cKDTree(pts).query(np.dstack([x + cloud(h, w, 7) * 2, y + cloud(h, w, 7) * 2]))
    size = rng.choice([4.0, 6.0, 9.0], len(pts), p=[0.6, 0.3, 0.1])[i]
    r = d / size
    height = even(0.9 * ramp(0.4, 1.8, r) + 0.12 * cloud(h, w, 8))
    tone = 0.84 - 0.55 * ramp(1.0, 0.7, r) + 0.10 * np.exp(-((r - 1.5) / 0.4) ** 2) + 0.04 * cloud(h, w, 26)
    return inked(height, np.clip(tone, 0.1, 1), 2.4, fine=0.4, line=1.0, gain=1.18)


def crust(h, w, src):
    f = os.path.join(src, "textures", "coral_mud_01")
    a = K.load(f + "/Diffuse.jpg", 1024)
    g = K.luma(a)
    g = np.clip(0.74 + ndi.gaussian_filter(g - ndi.gaussian_filter(g, 90), 2.5) * 0.9, 0.05, 1)
    a = K.inkify((g[..., None] * np.array([1.0, 0.985, 0.955])).astype(np.float32), K.load(f + "/nor_gl.jpg", 1024), K.load(f + "/AO.jpg", 1024, "L"), True, line=1.6, fine=0.3, ink=0.7, calm=5.0, contrast=0.9, gain=1.1, highlight=0.3)
    return np.asarray(Image.fromarray((a * 255).astype(np.uint8)).resize((w, h), Image.LANCZOS), float) / 255


def sheet(src, size=1024):
    make = {"polyp": polyp, "brain": brain, "ridge": ridge, "flesh": flesh, "spots": spots, "pores": pores, "crust": lambda h, w: crust(h, w, src),
            "blade": lambda h, w: strap(h, w, 9, 1.0, 0.25), "grass": lambda h, w: strap(h, w, 5, 0.15, 0.3), "frond": lambda h, w: strap(h, w, 3, 0.6, 1.0)}
    out = np.zeros((size, size, 3))
    for name, (l, t, r, b) in PATCH.items():
        x0, y0, x1, y1 = (int(round(k * size)) for k in (l, t, r, b))
        a = np.clip(make[name]((y1 - y0) * 2, (x1 - x0) * 2), 0, 1)
        im = Image.fromarray((a * 255 + 0.5).astype(np.uint8)).resize((x1 - x0, y1 - y0), Image.LANCZOS)
        out[y0:y1, x0:x1] = np.asarray(im, float) / 255
        print("  ", name, "tone %.2f" % out[y0:y1, x0:x1].mean())
    return out


def lace(size=512):
    """A sea fan: ribs that split as they spread, and a fine net between them."""
    n = size * 2
    base = np.array([n * 0.5, n * 0.99])
    y, x = np.mgrid[0:n, 0:n].astype(float)

    def reach(px, py):
        """1 on the rim of the fan, less inside it."""
        qx, qy = (px - n * 0.5) / (n * 0.485), (py - n * 0.50) / (n * 0.485)
        a = np.arctan2(qx, -qy)
        lobed = 0.94 + 0.055 * np.sin(a * 7 + 1.0) + 0.035 * np.sin(a * 13 + 2) + 0.02 * np.sin(a * 29)
        low = np.clip((qy - 0.35) / 0.65, 0, 1)       # it narrows to a foot
        return np.maximum(np.hypot(qx, qy) / lobed, np.abs(qx) / np.maximum(0.06, 0.95 * (1 - low ** 1.3)) * (qy > 0.35))
    food = rng.uniform(0, 1, (9000, 2)) * n
    food = food[reach(food[:, 0], food[:, 1]) < 0.96]
    pts, parent, step = [base], [-1], 11.0
    left = food.copy()
    for turn in range(500):
        t = cKDTree(np.array(pts))
        d, i = t.query(left)
        pull = {}
        for f, k in zip(left, i):
            v = f - pts[k]
            pull.setdefault(k, []).append(v / (np.linalg.norm(v) + 1e-6))
        grown = 0
        for k, vs in pull.items():
            v = np.sum(vs, 0) / len(vs) + rng.normal(0, 0.10, 2)
            if parent[k] >= 0:                         # keep going much the same way
                v = v + 0.35 * (pts[k] - pts[parent[k]]) / step
            m = np.linalg.norm(v)
            if m < 0.05:
                continue
            p = pts[k] + v / m * step
            if t.query(p)[0] < step * 0.55:
                continue
            pts.append(p); parent.append(k); grown += 1
        left = left[cKDTree(np.array(pts)).query(left)[0] > step * 1.7]
        if not grown or not len(left):
            break
    pts, parent = np.array(pts), np.array(parent)
    load = np.ones(len(pts))
    for k in range(len(pts) - 1, 0, -1):
        load[parent[k]] += load[k]
    # the net: walls between cells that are longer away from the foot than across
    c = rng.uniform(0, 1, (int(n * n / 330), 2)) * n
    for k in range(3):                                 # even them out a little
        d, i = cKDTree(c).query(rng.uniform(0, n, (120000, 2)))
        s0 = np.bincount(i, minlength=len(c)) + 1e-9
        q = rng.uniform(0, n, (120000, 2)); _, i = cKDTree(c).query(q)
        s0 = np.bincount(i, minlength=len(c)) + 1e-9
        c = np.stack([np.bincount(i, q[:, 0], len(c)), np.bincount(i, q[:, 1], len(c))], 1) / s0[:, None]
    d, _ = cKDTree(c).query(np.dstack([x, y]), k=2)
    thread = ramp(5.2, 2.6, d[..., 1] - d[..., 0]) * (reach(x, y) < 0.985)
    im = Image.new("L", (n, n)); dr = ImageDraw.Draw(im)
    for k in np.argsort(load):
        if parent[k] < 0:
            continue
        wide = 3.0 + 1.15 * load[k] ** 0.47
        a, b, r = tuple(pts[k]), tuple(pts[parent[k]]), wide / 2
        dr.line([a, b], fill=255, width=int(round(wide)))
        dr.ellipse([b[0] - r, b[1] - r, b[0] + r, b[1] + r], fill=255)
    ribs = np.asarray(im, float) / 255
    mask = np.maximum(ribs, thread)
    lit = np.clip(ndi.gaussian_filter(ribs, 2.0) * 1.5 - 0.25, 0, 1)
    shade = np.clip(0.62 + 0.42 * lit - 0.42 * (ndi.gaussian_filter(ribs, 5.0) - ribs).clip(0, 1), 0.1, 1)
    edge = ribs * (1 - ndi.gaussian_filter(ribs, 1.6)) * 1.6
    shade = np.clip(shade - edge * 0.5, 0.08, 1)
    out = np.dstack([shade, shade * 0.98, shade * 0.95, mask])
    im = Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").resize((size, size), Image.LANCZOS)
    print("   lace: %d joints, covers %.2f" % (len(pts), (np.asarray(im)[..., 3] > 128).mean()))
    return im


def rock(src, size=1024):
    f = os.path.join(src, "textures", "coral_fort_wall_02")
    a = K.inkify(K.load(f + "/Diffuse.jpg", 1024), K.load(f + "/nor_gl.jpg", 1024), K.load(f + "/AO.jpg", 1024, "L"), True, line=1.35, fine=0.4, calm=3.0, gain=1.35, saturation=0.8)
    return Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).resize((size, size), Image.LANCZOS)


def net(size=512, metres=6.0):
    """Light bent by a rippled surface on its way to the bottom. The tile repeats."""
    n = 2048
    f = np.fft.fftfreq(n, metres / n) * 2 * np.pi
    kx, ky = np.meshgrid(f, f)
    k = np.hypot(kx, ky)
    band = np.exp(-((k - 6.6) / 2.4) ** 2)
    band[0, 0] = 0
    h = np.fft.fft2(rng.normal(size=(n, n))) * band
    sx, sy = np.fft.ifft2(1j * kx * h).real, np.fft.ifft2(1j * ky * h).real
    s = np.hypot(sx, sy).std()
    y, x = np.mgrid[0:n, 0:n] / n
    far = 0.0175
    u, v = (x + sx / s * far) % 1, (y + sy / s * far) % 1
    c = np.bincount(((np.floor(v * size).astype(int) % size) * size + np.floor(u * size).astype(int) % size).ravel(), minlength=size * size).reshape(size, size).astype(float)
    c = ndi.gaussian_filter(c, 0.9, mode="wrap")
    lo, hi = np.percentile(c, 30), np.percentile(c, 98.8)
    c = np.clip((c - lo) / (hi - lo), 0, 1) ** 0.8
    print("   net: mean %.2f, bright %.3f" % (c.mean(), (c > 0.6).mean()))
    return Image.fromarray((c * 255 + 0.5).astype(np.uint8))


if __name__ == "__main__":
    src, out, *names = sys.argv[1:]
    names = names or ["reef", "sea_fan", "reef_rock", "net"]
    for name in names:
        if name == "reef":
            im = Image.fromarray((np.clip(sheet(src), 0, 1) * 255 + 0.5).astype(np.uint8))
        elif name == "sea_fan":
            im = lace()
        elif name == "reef_rock":
            im = rock(src)
        else:
            im = net()
        p = os.path.join(out, name + ".webp")
        im.save(p, quality=90, method=6, exact=True)
        print(name, im.size, os.path.getsize(p) // 1024, "KB")
