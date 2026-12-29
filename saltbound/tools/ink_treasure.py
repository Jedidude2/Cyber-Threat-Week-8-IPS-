"""Ink the pictures on the treasure, the chest, the spade and the old stump, and draw the paper that maps are made of.

Usage:  python ink_treasure.py <folder of downloads> <game/assets/textures> [name ...]
"""
import concurrent.futures as cf
import os
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
import make_textures as T

# name: (scan, size, options), the same as MODELS in make_textures.py
SCANS = {
    "compass": ("seadogs_compass", 512, dict(gain=1.45, highlight=0.55, saturation=1.35, fine=0.4, ink=0.8)),
    "watch": ("vintage_pocket_watch", 512, dict(gain=1.35, highlight=0.6, saturation=1.5, fine=0.4, ink=0.8, calm=1.5)),
    "bronze_shark": ("bronze_shark_statue", 512, dict(gain=1.9, highlight=0.55, saturation=1.35, fine=0.35, ink=0.75)),
    "goblet": ("brass_goblets", 512, dict(part="goblet_01", gain=1.7, highlight=0.6, saturation=1.25, fine=0.35, ink=0.75)),
    "dagger": ("ornate_medieval_dagger", 512, dict(gain=1.5, highlight=0.6, saturation=1.3, fine=0.45, ink=0.8)),
    "marble_head": ("marble_bust_01", 512, dict(gain=1.18, highlight=0.35, saturation=0.9, fine=0.5, ink=0.9, line=1.25)),
    "spider_shell": ("lambis_shell", 512, dict(gain=1.12, highlight=0.4, saturation=1.35, fine=0.4, ink=0.8)),
    "chest": ("treasure_chest", 1024, dict(gain=1.5, highlight=0.5, saturation=1.25, fine=0.45, line=1.1)),
    "spade": ("rusted_spade_01", 512, dict(gain=1.4, highlight=0.4, saturation=1.15, fine=0.5)),
    "old_stump": ("tree_stump_01", 512, dict(gain=1.35, line=1.2, fine=0.5, calm=3.0, saturation=0.85)),
}


def smooth(seed, size, cells):
    """Soft blots, 0 to 1, that run on past the edges."""
    r = np.random.default_rng(seed).random((cells, cells))
    r = np.pad(r, 2, mode="wrap")
    z = ndi.zoom(r, size / cells, order=3)
    o = int(2 * size / cells)
    z = z[o:o + size, o:o + size]
    return (z - z.min()) / (z.max() - z.min())


def paper(path, size=1024):
    """Old paper: stained by the sea, darker towards the edges, creased where it was folded, with torn sides."""
    h, w = size * 3 // 4, size
    blot = smooth(3, w, 5)[:h] * 0.5 + smooth(4, w, 13)[:h] * 0.3 + smooth(5, w, 40)[:h] * 0.2
    grain = np.random.default_rng(8).random((h, w))
    grain = ndi.gaussian_filter(grain, (0.6, 2.2)) + ndi.gaussian_filter(np.random.default_rng(9).random((h, w)), (2.2, 0.6))
    grain = (grain - grain.mean()) / grain.std()
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    edge = np.minimum(np.minimum(x, w - x), np.minimum(y, h - y)) + (smooth(6, w, 30)[:h] - 0.5) * 40
    c = np.ones((h, w, 3)) * np.array([0.905, 0.815, 0.625])
    c *= (0.86 + 0.20 * np.round(blot * 5) / 5)[..., None]
    c *= (1 + 0.012 * grain)[..., None]
    c = c * (1 - 0.35 * np.clip(1 - edge / 90, 0, 1)[..., None] * np.array([0.6, 0.9, 1.3]))
    # tide marks, where it has been wet and dried
    ring = smooth(12, w, 4)[:h]
    for level in (0.36, 0.63):
        d = np.abs(ring - level)
        c *= 1 - 0.16 * np.exp(-(d / 0.006) ** 2)[..., None] - 0.05 * (ring < level)[..., None] * np.array([0.3, 0.6, 1.0])
    # creases
    for at, along in ((w * 0.333, True), (w * 0.667, True), (h * 0.5, False)):
        d = (x if along else y) - at - (smooth(int(at), w, 9)[:h] - 0.5) * 3.0
        c *= 1 - 0.24 * np.exp(-(d / 1.3) ** 2)[..., None]
        c += 0.10 * np.exp(-((d - 3.2) / 1.7) ** 2)[..., None]
    # the torn edge
    tear = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y)) - 9 - (smooth(21, w, 60)[:h] - 0.5) * 16 - (smooth(22, w, 11)[:h] - 0.5) * 10
    alpha = np.clip(tear + 0.5, 0, 1)
    c *= 1 - 0.55 * np.exp(-(np.clip(tear, 0, None) / 2.4) ** 2)[..., None]
    im = np.dstack([np.clip(c, 0, 1), alpha])
    Image.fromarray((im * 255 + 0.5).astype(np.uint8)).save(path, quality=88, method=6)
    return f"map_paper: {w}x{h}, {os.path.getsize(path) // 1024} KB"


if __name__ == "__main__":
    src, out, *names = sys.argv[1:]
    names = names or [*SCANS, "map_paper"]
    T.MODELS.update(SCANS)
    jobs = [(n, src, out) for n in names if n in SCANS]
    if "map_paper" in names:
        print(paper(os.path.join(out, "map_paper.webp")))
    with cf.ProcessPoolExecutor(2) as ex:
        for line in ex.map(T.make, jobs):
            print(line, flush=True)
