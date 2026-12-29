"""Turn a photographed sky (equirectangular) into a painted, inked one.

Only the upper half is kept, because the sea covers the rest.
Usage:  python make_sky.py panorama.jpg sky.jpg [--width 4096] [--ink 0.35]
"""
import argparse
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
import inkify as K

Image.MAX_IMAGE_PIXELS = None


def sky(path, width=4096, ink=0.35, levels=9):
    im = Image.open(path)
    im.draft("RGB", (width, width // 2))
    im = im.convert("RGB").resize((width, width // 2), Image.LANCZOS)
    a = np.asarray(im, np.float32)[: width // 4] / 255.0
    pad = 128
    a = np.concatenate([a[:, -pad:], a, a[:, :pad]], 1)  # wrap east to west
    p = K.brush(a, 9, "nearest")
    lum = K.luma(p)
    step = K.soft_steps(np.clip(lum, 0, 1), levels, 4.0)
    p = p * (0.45 + 0.55 * step / np.clip(lum, 1e-3, 1))[..., None]
    grey = K.luma(p)[..., None]
    p = np.clip(grey + (p - grey) * 1.25, 0, 1)
    g = K.luma(K.brush(a, 6, "nearest"))
    g = np.clip(g / (ndi.gaussian_filter(g, 50) + 0.02) * 0.5, 0, 1)
    tx, ty = K.flow_field(g, 5.0, "nearest")
    line = K.pen(g, tx, ty, 2.6, 7.0, 0.455, 16.0, "nearest", p=16.0)
    # clouds stretch near the top of the picture, so ease the ink off there and at the horizon
    v = np.linspace(0, 1, a.shape[0])[:, None]
    fade = np.clip(v * 6, 0, 1) * np.clip((1 - v) * 9, 0, 1)
    keep = (1 - (1 - line) * ink * fade)[..., None]
    tint = np.array([0.10, 0.15, 0.24])
    out = p * keep + tint * (1 - keep)
    return np.clip(out[:, pad:-pad], 0, 1)


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("src"); ap.add_argument("dst")
    ap.add_argument("--width", type=int, default=4096); ap.add_argument("--ink", type=float, default=0.35)
    a = ap.parse_args()
    out = (sky(a.src, a.width, a.ink) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(out).save(a.dst, quality=90)
