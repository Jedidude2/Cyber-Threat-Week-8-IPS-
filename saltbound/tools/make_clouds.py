"""Take the clouds out of a photographed sky, so the game can light them for any hour of the day.

The picture that comes out holds no colour. Each channel is one thing the sky shader needs:
  red    how deep inside a cloud you are. A half is the edge, so the shader can make clouds grow and shrink
  green  how brightly the cloud is lit there, evened out so that the photo's own sun leaves no mark
  blue   the pen: 1 is bare paper and 0 is ink
Only the upper half of the sky is kept, because the sea covers the rest.

Usage:  python make_clouds.py panorama.jpg clouds.webp [--width 4096] [--ink 0.9] [--turn 0.0] [--grey]
"""
import argparse
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
import inkify as K

Image.MAX_IMAGE_PIXELS = None


def smooth01(x, lo, hi):
    t = np.clip((x - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def around(f, a, pad):
    """Run a filter as if the picture went right round."""
    b = np.concatenate([a[:, -pad:], a, a[:, :pad]], 1)
    return f(b)[:, pad:-pad]


def clouds(path, width=4096, grey=False, turn=0.0, reach=0.012):
    im = Image.open(path)
    im.draft("RGB", (width, width // 2))
    im = im.convert("RGB").resize((width, width // 2), Image.LANCZOS)
    a = np.asarray(im, np.float32)[: width // 4] / 255.0
    if turn:
        a = np.roll(a, int(round(turn * width)), 1)
    s = width / 4096.0
    pad = int(200 * s)
    a = np.concatenate([a[:, -pad:], a, a[:, :pad]], 1)
    r = max(4, int(round(9 * s)))
    p = K.brush(a, r, "nearest")
    lum = K.luma(p)
    if grey:
        # Cloud from edge to edge. The brighter thin places count as gaps, so it can still break up and close over.
        wide = ndi.gaussian_filter(lum, 170 * s)
        x = (lum - wide) / (ndi.gaussian_filter(np.abs(lum - wide), 170 * s) + 0.01)
        raw = smooth01(-ndi.gaussian_filter(x, 10 * s), -1.9, 1.3) * 0.62 + 0.34
    else:
        # Clear air is blue and cloud is grey, whatever the light does to either.
        b = (p[..., 2] - p[..., 0]) / (p[..., 2] + 0.02)
        rows = np.percentile(b, 92, axis=1)
        rows = ndi.gaussian_filter1d(np.maximum(rows, 0.16), 30 * s)
        x = b / rows[:, None]
        raw = 1.0 - smooth01(x, 0.30, 0.86)
    raw = ndi.gaussian_filter(raw, 1.6 * s)
    inside = raw > 0.5
    # drop crumbs too small to read as clouds
    lab, n = ndi.label(inside)
    if n:
        size = ndi.sum(inside, lab, np.arange(1, n + 1))
        inside = np.isin(lab, 1 + np.flatnonzero(size > 160 * s * s))
    d = ndi.distance_transform_edt(inside) - ndi.distance_transform_edt(~inside)
    far = reach * width
    field = 0.5 + 0.5 * np.clip(d / far, -1, 1)
    field = ndi.gaussian_filter(field, 1.2 * s)
    deep = np.clip(0.72 * field + 0.28 * np.where(inside, np.maximum(raw, 0.5), np.minimum(raw, 0.5)), 0, 1)

    # how brightly lit, against the cloud round about
    w = inside.astype(np.float32) + 1e-3
    big = 120 * s
    mean = ndi.gaussian_filter(lum * w, big) / ndi.gaussian_filter(w, big)
    dev = np.sqrt(ndi.gaussian_filter((lum - mean) ** 2 * w, big) / ndi.gaussian_filter(w, big)) + 0.012
    tone = np.clip(0.5 + (lum - mean) / dev * 0.24, 0, 1)
    # outside a cloud carry on with the tone of its nearest edge
    iy, ix = ndi.distance_transform_edt(~inside, return_distances=False, return_indices=True)
    tone = tone[iy, ix]
    tone = ndi.gaussian_filter(tone, 1.0 * s)

    # the pen, drawn just as make_sky.py draws it
    g = K.luma(K.brush(a, max(3, int(round(6 * s))), "nearest"))
    g = np.clip(g / (ndi.gaussian_filter(g, 50 * s) + 0.02) * 0.5, 0, 1)
    tx, ty = K.flow_field(g, 5.0 * s, "nearest")
    line = K.pen(g, tx, ty, 2.6 * s, 7.0 * s, 0.455, 16.0, "nearest", p=16.0)
    v = np.linspace(0, 1, a.shape[0])[:, None]
    fade = np.clip(v * 6, 0, 1) * np.clip((1 - v) * 9, 0, 1)
    line = 1 - (1 - line) * fade
    out = np.dstack([deep, tone, line])
    return np.clip(out[:, pad:-pad], 0, 1)


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("src"); ap.add_argument("dst")
    ap.add_argument("--width", type=int, default=4096)
    ap.add_argument("--grey", action="store_true", help="a sky that is cloud all over")
    ap.add_argument("--turn", type=float, default=0.0, help="spin it, 1.0 is once round")
    ap.add_argument("--quality", type=int, default=86)
    a = ap.parse_args()
    out = (clouds(a.src, a.width, a.grey, a.turn) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(out).save(a.dst, quality=a.quality, method=6)
