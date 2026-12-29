"""Turn a photo-scanned texture into an inked, cel-painted one.

This is the heart of the Saltbound look: the shapes and wear come from real scans,
the finish comes from this filter. Three layers, painted in order:

  1. Paint     flatten the photo into brushy patches, then step the brightness
  2. Highlight light strokes along raised edges (read from the normal map)
  3. Ink       dark strokes in cracks, seams and edges, thicker where it is darker

Usage:  python inkify.py in.jpg out.png [--normal n.jpg] [--ao ao.jpg] [--tile] [--size 1024]
"""
import argparse
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

INK = np.array([0.055, 0.050, 0.062])  # warm blue-black, never pure black


def load(path, size=None, mode="RGB"):
    im = Image.open(path).convert(mode)
    if size and im.size != (size, size):
        im = im.resize((size, size), Image.LANCZOS)
    return np.asarray(im, dtype=np.float32) / 255.0


def luma(rgb):
    return rgb @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)


def brush(rgb, r, mode, sharp=9.0):
    """Painterly smoothing. Eight wedge-shaped brushes look outward from each pixel and the
    calmest ones win, so colour flattens into patches but edges stay crisp."""
    n = 8
    y, x = np.mgrid[-r:r + 1, -r:r + 1].astype(np.float32)
    rad = np.hypot(x, y)
    ang = np.arctan2(y, x)
    base = np.exp(-(rad / (0.55 * r)) ** 2 / 2) * (rad <= r + 0.5)
    h, w = rgb.shape[:2]
    pad = 0 if mode == "wrap" else r
    src = np.pad(rgb, ((pad, pad), (pad, pad), (0, 0)), mode="edge") if pad else rgb
    H, W = src.shape[:2]
    fs = np.fft.rfft2(np.dstack([src, src * src]), axes=(0, 1))
    num = np.zeros_like(src); den = np.zeros(src.shape[:2] + (1,), np.float32)
    for i in range(n):
        d = np.angle(np.exp(1j * (ang - 2 * np.pi * i / n)))
        k = base * np.exp(-(d / (np.pi / n * 1.1)) ** 2 / 2)
        k[r, r] = base[r, r] / n
        k /= k.sum()
        full = np.zeros((H, W), np.float32)
        full[:2 * r + 1, :2 * r + 1] = k
        full = np.roll(full, (-r, -r), (0, 1))
        m = np.fft.irfft2(fs * np.conj(np.fft.rfft2(full))[..., None], s=(H, W), axes=(0, 1)).astype(np.float32)
        sd = np.sqrt(np.clip(m[..., 3:] - m[..., :3] ** 2, 0, None)).sum(-1, keepdims=True)
        wgt = 1.0 / (1e-4 + (sd * 40) ** sharp)
        num += m[..., :3] * wgt; den += wgt
    out = num / den
    return out[pad:pad + h, pad:pad + w] if pad else out


def flow_field(g, sigma, mode):
    """Direction the grain runs at every pixel, so strokes follow planks, cracks and seams."""
    gx = ndi.gaussian_filter(g, 1.0, order=(0, 1), mode=mode)
    gy = ndi.gaussian_filter(g, 1.0, order=(1, 0), mode=mode)
    e, f, k = (ndi.gaussian_filter(v, sigma, mode=mode) for v in (gx * gx, gx * gy, gy * gy))
    lam = 0.5 * (e + k + np.sqrt((e - k) ** 2 + 4 * f * f))
    tx, ty = lam - e, -f
    ln = np.hypot(tx, ty)
    flat = ln < 1e-9
    return np.where(flat, 1.0, tx / (ln + 1e-12)), np.where(flat, 0.0, ty / (ln + 1e-12))


def pull_along(d, tx, ty, sigma, mode):
    """Average along the grain. Dots fade out and broken marks join into pen strokes."""
    m = "grid-wrap" if mode == "wrap" else "nearest"
    yy, xx = np.mgrid[0:d.shape[0], 0:d.shape[1]].astype(np.float32)
    total, weight = d.copy(), 1.0
    steps = int(np.ceil(2 * sigma))
    for sign in (1.0, -1.0):
        px, py, vx, vy = xx.copy(), yy.copy(), tx * sign, ty * sign
        for i in range(1, steps + 1):
            px += vx; py += vy
            nx = ndi.map_coordinates(tx, (py, px), order=0, mode=m)
            ny = ndi.map_coordinates(ty, (py, px), order=0, mode=m)
            flip = np.where(nx * vx + ny * vy < 0, -1.0, 1.0)
            vx, vy = nx * flip, ny * flip
            w = np.exp(-(i * i) / (2 * sigma * sigma))
            total += w * ndi.map_coordinates(d, (py, px), order=1, mode=m)
            weight += w
    return total / weight


def soft_steps(x, levels, sharp):
    """Posterise, but with a short ramp between steps so it reads as paint, not banding."""
    s = x * levels
    f = np.floor(s)
    t = s - f - 0.5
    return (f + 0.5 + 0.5 * np.tanh(t * sharp) / np.tanh(0.5 * sharp)) / levels


def pen(g, tx, ty, width, stroke, eps, phi, mode, p=12.0):
    """Extended difference of Gaussians, pulled along the grain: strokes with thick and thin."""
    a = ndi.gaussian_filter(g, width, mode=mode)
    b = ndi.gaussian_filter(g, width * 1.6, mode=mode)
    d = pull_along(((1 + p) * a - p * b).astype(np.float32), tx, ty, stroke, mode)
    return np.where(d >= eps, 1.0, 1.0 + np.tanh(phi * (d - eps)))


def inkify(rgb, normal=None, ao=None, tile=False, paint=7, levels=5, ink=1.0, fine=0.6,
           highlight=0.4, saturation=1.2, contrast=1.15, line=1.0, gain=1.0, calm=2.0):
    """ink: strength of the big seams, fine: strength of small pen marks, line: pen width,
    calm: how much photo noise to ignore before inking (higher gives fewer marks)."""
    mode = "wrap" if tile else "nearest"
    s = rgb.shape[0] / 1024.0
    painted = brush(rgb, max(3, int(round(paint * s))), mode)

    # what the pen sees: the calmed photo with exposure evened out, plus shape from the normal map
    seen = luma(brush(rgb, max(2, int(round(calm * 2 * s))), mode)) * 0.7 + luma(rgb) * 0.3
    local = ndi.gaussian_filter(seen, 60 * s, mode=mode) + 0.02
    flat = np.clip(seen / local * 0.5, 0, 1)
    if ao is not None:
        flat = flat * (0.5 + 0.5 * ao)
    hi = 0.0
    if normal is not None:
        nx = ndi.gaussian_filter(normal[..., 0] * 2 - 1, 1.4 * s, mode=mode)
        ny = ndi.gaussian_filter(normal[..., 1] * 2 - 1, 1.4 * s, mode=mode)
        curve = np.gradient(nx, axis=1) - np.gradient(ny, axis=0)
        curve /= np.percentile(np.abs(curve), 99) + 1e-6
        hi = np.clip((curve - 0.4) * 2.0, 0, 1)
        flat = flat * (1 - 0.55 * np.clip((-curve - 0.30) * 1.8, 0, 1))

    # 1. paint
    lp = np.clip(luma(painted), 1e-3, 1)
    ls = soft_steps(np.clip((lp - 0.5) * contrast + 0.5, 0, 1), levels, 7.0)
    p = painted * (0.35 + 0.65 * (ls / lp))[..., None]
    grey = luma(p)[..., None]
    p = np.clip(grey + (p - grey) * saturation, 0, 1) * gain

    # 2. raised edges catch the light
    tx, ty = flow_field(flat, 3.0 * s, mode)
    if normal is not None and highlight > 0:
        hi = pull_along(np.asarray(hi, np.float32), tx, ty, 2.5 * s, mode)
        p = p + (1 - p) * (hi * highlight)[..., None] * np.array([1.0, 0.95, 0.84])

    # 3. ink: a fine pen for wear and grain, a fat pen for seams and deep cracks
    thin = pen(flat, tx, ty, 1.5 * s * line, 4.0 * s, 0.36, 10.0, mode)
    fat = pen(flat, tx, ty, 2.8 * s * line, 5.0 * s, 0.33, 10.0, mode)
    keep = np.minimum(1 - (1 - thin) * fine, 1 - (1 - fat) * ink)
    keep = np.clip(keep, 0, 1)[..., None]
    return np.clip(p * keep + INK * (1 - keep), 0, 1)


def save(path, rgb, alpha=None):
    a = (np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8)
    if alpha is not None:
        a = np.dstack([a, (np.clip(alpha, 0, 1) * 255 + 0.5).astype(np.uint8)])
    Image.fromarray(a).save(path)


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("src"); ap.add_argument("dst")
    ap.add_argument("--normal"); ap.add_argument("--ao")
    ap.add_argument("--tile", action="store_true"); ap.add_argument("--size", type=int, default=1024)
    a = ap.parse_args()
    save(a.dst, inkify(load(a.src, a.size),
                       load(a.normal, a.size) if a.normal else None,
                       load(a.ao, a.size, "L") if a.ao else None, a.tile))
