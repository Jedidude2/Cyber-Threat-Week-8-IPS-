"""Ink the textures for plants, rocks and new things adrift, and draw the ones that are made from nothing.

Usage:  python make_nature_textures.py <folder of downloads> <output folder> [name ...]
"""
import concurrent.futures as cf
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))   # so that it also runs with python -I
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
import inkify as K
import make_textures as T

# The same lists as in make_textures.py, which does the work.
MODELS = {
    "stone_a": ("rock_09", 256, dict(line=1.7, fine=0.30, calm=4.0, saturation=0.35, gain=2.0)),
    "stone_b": ("stone_01", 256, dict(line=1.7, fine=0.30, calm=4.0, saturation=0.30, gain=1.15)),
    "stone_c": ("rock_07", 512, dict(line=1.7, fine=0.35, calm=4.0, saturation=0.35, gain=1.9)),
}
TILES = {
    "sea_rock": ("dark_rock", 1024, dict(line=1.35, fine=0.35, ink=0.9, calm=4.0, saturation=0.9, gain=2.3)),
}


def net(path, n=256, mesh=4):
    """Fishing net, on an endless tile: thin cords that cross in diamonds, with a knot at each crossing."""
    v, u = np.mgrid[0:n, 0:n] / n * mesh
    rng = np.random.default_rng(4)
    wob = ndi.gaussian_filter(rng.random((n, n)), 9, mode="wrap"); wob = (wob - wob.mean()) / wob.std() * 0.035
    a, b = (u + v + wob) % 1.0, (u - v + wob) % 1.0
    da, db = np.minimum(a, 1 - a), np.minimum(b, 1 - b)
    knot = np.hypot(da, db)
    near = np.minimum(np.minimum(da, db), np.maximum(knot - 0.075, 0))
    alpha = np.clip((0.085 - near) / 0.02, 0, 1)
    ink = np.clip((near - 0.045) / 0.02, 0, 1)
    twist = 0.85 + 0.15 * np.sin(2 * np.pi * 9 * np.where(da < db, b, a))
    c = np.array([0.36, 0.60, 0.52]) * twist[..., None] * (1 - ink[..., None]) + K.INK * ink[..., None]
    im = Image.fromarray((np.dstack([c, alpha]) * 255 + 0.5).astype(np.uint8))
    im.save(path, optimize=True)
    return f"net: {n}px, {os.path.getsize(path) // 1024} KB"


DRAWN = {"net_shore": net}
T.MODELS.clear()
T.MODELS.update(MODELS)
T.TILES.clear()
T.TILES.update(TILES)


def make(job):
    name, src, out = job
    if name in DRAWN:
        return DRAWN[name](os.path.join(out, name + ".png"))
    return T.make(job)


if __name__ == "__main__":
    src, out, *names = sys.argv[1:]
    os.makedirs(out, exist_ok=True)
    with cf.ProcessPoolExecutor(2) as ex:
        for line in ex.map(make, [(n, src, out) for n in names or [*MODELS, *TILES, *DRAWN]]):
            print(line)
