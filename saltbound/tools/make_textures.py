"""Ink every texture the game uses. Reads the downloaded scans, writes game/assets/textures.

Usage:  python make_textures.py <folder of downloads> <output folder> [name ...]
"""
import concurrent.futures as cf
import glob
import os
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
import inkify as K

# name: (scan, size, options). Options go to inkify, plus:
#   part   which texture set when a scan has several        alpha  cut-out mask file
#   hue    repaint the paint, leaving rust alone            normal=False  ignore the relief
MODELS = {
    "barrel_blue": ("Barrel_02", 512, {}),
    "barrel_red": ("Barrel_01", 512, {}),
    "barrel_steel": ("barrel_03", 512, dict(gain=0.9)),
    "jerrycan": ("metal_jerrycan", 512, {}),
    "jerrycan_green": ("metal_jerrycan_green", 512, dict(gain=1.25)),
    "tyre": ("old_tyre", 512, dict(gain=1.9, ink=0.8, fine=0.35)),
    "lifebuoy": ("lifebuoy", 512, dict(gain=1.05)),
    "toolbox": ("metal_toolbox", 512, dict(gain=1.05)),
    "crate_wood": ("wooden_crate_02", 1024, dict(gain=1.15)),
    "crate_yellow": ("plastic_crate_02", 512, {}),
    "crate_red": ("plastic_crate_01", 512, dict(gain=1.15)),
    "lantern": ("Lantern_01", 512, dict(gain=1.5, highlight=0.6)),
    "buoy": ("ocean_buoy", 1024, {}),
    "bucket": ("wooden_bucket_01", 512, dict(gain=1.2)),
    "boulder_a": ("namaqualand_boulder_03", 1024, dict(line=1.25, fine=0.5, calm=3.0, saturation=0.85, gain=1.1)),
    "boulder_b": ("namaqualand_boulder_04", 1024, dict(line=1.25, fine=0.5, calm=3.0, saturation=0.8, gain=1.1)),
    "boulder_c": ("namaqualand_boulder_05", 512, dict(line=1.2, fine=0.5, calm=3.0, saturation=0.85)),
    "boulder_d": ("namaqualand_boulder_06", 512, dict(line=1.2, fine=0.5, calm=3.0, saturation=0.8, gain=1.15)),
    "driftwood": ("dead_tree_trunk_02", 1024, dict(line=1.2, gain=1.1)),
    "branch": ("dry_branches_medium_01", 512, dict(gain=1.25)),
    "fern": ("fern_02", 512, dict(alpha="alpha_Alpha.png", ink=0.8, fine=0.3, gain=1.5, highlight=0.5, saturation=1.1)),
    "broadleaf": ("calathea_orbifolia_01", 512, dict(alpha="alpha_Alpha.png", ink=0.8, fine=0.35, gain=1.35, highlight=0.5)),
    "sapling_bark": ("pachira_aquatica_01", 512, dict(part="bark", gain=1.2)),
    "sapling_leaves": ("pachira_aquatica_01", 512, dict(part="leaves", alpha="alpha_leaves_alpha.png", ink=0.7, fine=0.3, gain=1.35)),
}
TILES = {
    "wood": ("weathered_brown_planks", 1024, dict(gain=1.28, fine=0.22, ink=0.72, calm=4.0, line=1.15)),
    "wood_grey": ("weathered_planks", 1024, dict(gain=1.35, fine=0.5)),
    "rust": ("rusty_metal_04", 1024, dict(fine=0.45, calm=3.0, line=1.2)),
    "hull": ("rusty_metal_05", 1024, dict(fine=0.4, calm=3.0, line=1.2)),
    "paint_red": ("rusty_painted_metal", 1024, dict(normal=False, fine=0.7, gain=1.1)),
    "paint_teal": ("rusty_painted_metal", 1024, dict(normal=False, fine=0.7, hue=(0.47, 0.42, 0.95))),
    "paint_yellow": ("rusty_painted_metal", 1024, dict(normal=False, fine=0.7, hue=(0.115, 0.95, 1.45))),
    "bark": ("palm_tree_bark", 512, dict(line=1.1, fine=0.5, gain=0.92, calm=3.0)),
    "sand": ("coast_sand_01", 1024, dict(line=1.1, fine=0.35, ink=0.55, calm=4.0, gain=1.45, saturation=0.95)),
    "soil": ("coast_sand_rocks_02", 1024, dict(line=1.2, fine=0.3, ink=0.7, calm=4.0, gain=1.55, saturation=1.1)),
    "thatch": ("thatch_roof_angled", 512, dict(line=1.25, fine=0.55, ink=0.75, calm=2.0, gain=1.9)),
    "tin": ("worn_corrugated_iron", 512, dict(line=1.0, fine=0.35, ink=0.5, calm=3.0, gain=1.25)),
    "cloth": ("denim_fabric", 512, dict(normal=False, fine=0.4, saturation=0.3, gain=1.5)),
}


def rgb_to_hsv(a):
    mx, mn = a.max(-1), a.min(-1)
    d = mx - mn + 1e-8
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6
    return h, d / (mx + 1e-8), mx


def hsv_to_rgb(h, s, v):
    i = np.floor(h * 6).astype(int) % 6
    f = h * 6 - np.floor(h * 6)
    p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    pick = [(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)]
    return np.stack([np.choose(i, [c[k] for c in pick]) for k in range(3)], -1)


def repaint(a, hue):
    """Swap the paint colour. Rust and bare metal are darker or browner, so they are left as they were."""
    h, s, v = rgb_to_hsv(a)
    ref_h, ref_v = np.median(h), np.median(v)
    near = np.clip(1 - np.abs(h - ref_h) / 0.035, 0, 1) * np.clip((v - ref_v * 0.55) / (ref_v * 0.2), 0, 1)
    near = ndi.gaussian_filter(near, 1.2, mode="wrap")[..., None]
    new = hsv_to_rgb(np.full_like(h, hue[0]), np.clip(s * 0 + hue[1] * (0.85 + 0.15 * s / (np.median(s) + 1e-6)), 0, 1),
                     np.clip(v * hue[2], 0, 1))
    return a * (1 - near) + new * near


def find(folder, part, tail):
    hits = [f for f in glob.glob(os.path.join(folder, "textures", "*" + tail)) if not part or part in os.path.basename(f)]
    return hits[0] if hits else None


def make(job):
    name, src, out = job
    tile = name in TILES
    scan, size, opt = (TILES if tile else MODELS)[name]
    opt = dict(opt)
    part, alpha, hue, use_n = opt.pop("part", None), opt.pop("alpha", None), opt.pop("hue", None), opt.pop("normal", True)
    if tile:
        f = os.path.join(src, "textures", scan)
        d, n, ao = f + "/Diffuse.jpg", f + "/nor_gl.jpg", f + "/AO.jpg"
    else:
        f = os.path.join(src, "models", scan)
        d, n, ao = find(f, part, "_diff_1k.jpg"), find(f, part, "_nor_gl_1k.jpg"), None
    a = K.load(d, 1024)
    if hue:
        a = repaint(a, hue)
    r = K.inkify(a, K.load(n, 1024) if use_n and n else None, K.load(ao, 1024, "L") if ao and use_n else None, tile, **opt)
    im = Image.fromarray((r * 255 + 0.5).astype(np.uint8))
    if alpha:
        m = Image.open(os.path.join(src, "models", scan, alpha)).convert("L").resize((1024, 1024), Image.LANCZOS)
        im.putalpha(m)
    if size != 1024:
        im = im.resize((size, size), Image.LANCZOS)
    p = os.path.join(out, name + ".webp")
    im.save(p, quality=92, method=6, exact=True)
    return f"{name}: {size}px, {os.path.getsize(p) // 1024} KB"


if __name__ == "__main__":
    src, out, *names = sys.argv[1:]
    os.makedirs(out, exist_ok=True)
    names = names or [*MODELS, *TILES]
    with cf.ProcessPoolExecutor(min(4, os.cpu_count() or 1)) as ex:
        for line in ex.map(make, [(n, src, out) for n in names]):
            print(line)
