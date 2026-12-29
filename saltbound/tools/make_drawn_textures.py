"""Draw the textures that don't come from scans: rope, palm leaf, and the pen strokes on the sea.

Usage:  python make_drawn_textures.py <output folder>
"""
import os
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
import inkify as K


def png(path, a):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(path, optimize=True)


def rope(n=128):
    """Three twisted strands. u runs along the rope, v goes round it."""
    v, u = np.mgrid[0:n, 0:n] / n
    rng = np.random.default_rng(3)
    ph = (u * 2 + v * 2) % 1.0
    bulge = np.sin(np.pi * ph)
    fibre = ndi.gaussian_filter(rng.random((n, n)), (0.6, 0.6), mode="wrap")
    fibre = (fibre - fibre.min()) / (fibre.max() - fibre.min())
    lines = 0.5 + 0.5 * np.sin(2 * np.pi * (u * 10 - v * 4 + 0.3 * fibre))
    base = np.array([0.74, 0.62, 0.43])
    tone = np.where(bulge > 0.72, 1.12, np.where(bulge > 0.42, 0.92, 0.70)) * (0.93 + 0.09 * (lines > 0.55))
    ink = np.clip((0.26 - bulge) / 0.08, 0, 1)
    ink = np.maximum(ink, 0.55 * (lines > 0.93) * (bulge < 0.8))
    return base * tone[..., None] * (1 - ink[..., None]) + K.INK * ink[..., None]


def leaf(w=256, h=64):
    """One leaflet. u runs base to tip, v across. Red is tone, green is ink, so the game can choose the colour."""
    v, u = np.mgrid[0:h, 0:w].astype(float)
    u /= w; v = v / h
    rng = np.random.default_rng(5)
    vein = 0.5 + 0.5 * np.sin(2 * np.pi * (v * 7 + 0.25 * np.sin(u * 9)))
    tone = 0.78 + 0.16 * (vein > 0.5) - 0.20 * (u < 0.16) + 0.10 * (np.abs(v - 0.5) < 0.30)
    mid = np.abs(v - 0.5 + 0.02 * np.sin(u * 14))
    tone = np.where(mid < 0.045, 1.12, tone)
    edge = np.clip((np.abs(v - 0.5) - 0.40) / 0.05, 0, 1)
    ribs = np.clip((0.085 - np.abs(mid - 0.085)) / 0.03, 0, 1) * (mid > 0.05) * 0.7
    nick = ndi.gaussian_filter(rng.random((h, w)), (1.0, 9)); nick = (nick - nick.mean()) / nick.std()
    ink = np.maximum.reduce([edge, ribs * (u > 0.05) * (u < 0.9), np.clip((nick - 1.5) * 1.6, 0, 1) * 0.8])
    return np.dstack([np.clip(tone * 0.8, 0, 1), ink, np.zeros_like(u)])


def sea(n=1024, metres=18.0, seed=12):
    """Small wind waves on an endless tile. Red: white crest strokes. Green: ink strokes. Blue: height."""
    rng = np.random.default_rng(seed)
    f = np.fft.fftfreq(n, metres / n) * 2 * np.pi
    kx, kz = np.meshgrid(f, f)
    k = np.hypot(kx, kz); k[0, 0] = 1
    wind = np.array([0.92, 0.39])
    c = (kx * wind[0] + kz * wind[1]) / k
    peak = 2 * np.pi / 2.7
    spec = np.exp(-1.1 * (peak / k) ** 2) / k ** 3.7 * (0.12 + np.abs(c) ** 3) * np.exp(-(k * 0.045) ** 2)
    spec[0, 0] = 0
    noise = rng.normal(size=(n, n)) + 1j * rng.normal(size=(n, n))
    H = np.sqrt(spec) * noise
    h = np.fft.ifft2(H).real
    dx, dz = np.fft.ifft2(-1j * kx / k * H).real, np.fft.ifft2(-1j * kz / k * H).real
    s = h.std(); h, dx, dz = h / s, dx / s, dz / s
    yy, xx = np.mgrid[0:n, 0:n].astype(float)      # pull points towards the crests, which sharpens them
    lam = 9.5
    h = ndi.map_coordinates(h, (yy + dz * lam, xx + dx * lam), order=1, mode="grid-wrap")
    calm = ndi.gaussian_filter(h, 3.0, mode="wrap")
    ridge = -ndi.gaussian_laplace(h, 4.2, mode="wrap"); ridge /= ridge.std()
    slope = ndi.gaussian_filter(h, 3.4, order=(0, 1), mode="wrap") * wind[0] + ndi.gaussian_filter(h, 3.4, order=(1, 0), mode="wrap") * wind[1]
    slope /= slope.std()
    tx, ty = K.flow_field(calm.astype(np.float32), 9.0, "wrap")
    high = ndi.gaussian_filter((calm > 0.15).astype(float), 5, mode="wrap")
    white = K.pull_along((ridge * high).astype(np.float32), tx, ty, 9.0, "wrap")
    dark = K.pull_along((slope - 0.35 * ridge).astype(np.float32), tx, ty, 8.0, "wrap")
    r = np.clip((white - np.percentile(white, 95.2)) * 3.2, 0, 1)
    g = np.clip((dark - np.percentile(dark, 94.0)) * 3.0, 0, 1)
    b = np.clip(0.5 + ndi.gaussian_filter(h, 5, mode="wrap") * 0.19, 0, 1)
    return np.dstack([r, g, b])


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    png(os.path.join(out, "rope.png"), rope())
    png(os.path.join(out, "leaf.png"), leaf())
    s = sea()
    png(os.path.join(out, "sea.png"), s)
    print({f: os.path.getsize(os.path.join(out, f)) // 1024 for f in ("rope.png", "leaf.png", "sea.png")}, "KB",
          "white %.3f ink %.3f" % (s[..., 0].mean(), s[..., 1].mean()))
