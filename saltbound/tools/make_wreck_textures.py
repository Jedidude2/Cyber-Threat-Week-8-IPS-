"""Draw the shipwreck's paint: plates and rivets that can rust as much as you like, sea growth, and the name on the bow.

Usage:  python make_wreck_textures.py <folder of downloads> <output folder> <font file>

wreck_steel   red: how light the paint is, green: how long it holds on before it peels, blue: 1 minus the pen. One tile is 4 x 4 m.
wreck_growth  red: how light the weed is, green: how soon it grows there, blue: barnacles. One tile is 2.5 x 2.5 m.
wreck_name    white letters, mostly gone. The game chooses the colour.
Rows count upwards from the bottom of a plate, so rust runs the right way.
"""
import os
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi
import inkify as K


def even(a):
    """Spread the values out evenly from 0 to 1, so that asking for 30 percent rust gives 30 percent."""
    r = np.empty(a.size, np.float32)
    r[np.argsort(a, axis=None)] = np.linspace(0, 1, a.size, dtype=np.float32)
    return r.reshape(a.shape)


def noise(n, size, seed):
    rng = np.random.default_rng(seed)
    a = ndi.gaussian_filter(rng.random((n, n)).astype(np.float32), size, mode="wrap")
    return (a - a.mean()) / a.std()


def steel(src, n=1024, metres=4.0):
    px = n / metres
    a = K.load(os.path.join(src, "textures/rusty_metal_02/Diffuse.jpg"), n)[::-1]
    b = K.load(os.path.join(src, "textures/rusty_metal_04/Diffuse.jpg"), n)[::-1]
    whole = a[..., 2] - 0.55 * a[..., 0]   # orange has no blue in it
    flakes = K.luma(b)
    h = 0.62 * even(ndi.gaussian_filter(whole, 1.6, mode="wrap")) + 0.38 * even(ndi.gaussian_filter(flakes, 2.0, mode="wrap"))
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / px
    seam, rivet, shine = np.zeros((n, n), np.float32), np.zeros((n, n), np.float32), np.zeros((n, n), np.float32)

    def line(d, wide):
        return np.clip(1.4 - np.abs(d) * px / wide, 0, 1)

    def wrap(d):
        return (d + metres / 2) % metres - metres / 2
    wear = np.maximum(1 + 0.35 * noise(n, 14, 4), 0.4)
    for v, joints in ((0.0, (0.9, )), (1.35, (2.9, )), (2.7, (1.9, ))):
        d = wrap(y - v)
        seam = np.maximum(seam, line(d, 2.3 * wear))
        shine = np.maximum(shine, line(d - 0.018, 2.0) * 0.9)
        for s in (-0.055, 0.055):
            for k in range(int(metres / 0.125)):
                rx = k * 0.125 + (0.03 if s > 0 else 0.0)
                q = np.hypot(wrap(x - rx), wrap(y - v - s)) * px
                rivet = np.maximum(rivet, np.clip(1.3 - np.abs(q - 3.6) / 1.1, 0, 1) * (np.hypot(wrap(x - rx) - 0.004, wrap(y - v - s) + 0.005) * px > 2.2))
                shine = np.maximum(shine, np.clip(1.4 - np.hypot(wrap(x - rx) + 0.004, wrap(y - v - s) - 0.005) * px / 1.6, 0, 1))
        for j in joints:
            inside = (wrap(y - v) > 0) & (wrap(y - v) < 1.35)
            seam = np.maximum(seam, line(wrap(x - j), 2.0 * wear) * inside)
            for s in (-0.05, 0.05):
                for k in range(1, 11):
                    q = np.hypot(wrap(x - j - s), wrap(y - v - k * 0.122)) * px
                    rivet = np.maximum(rivet, np.clip(1.3 - np.abs(q - 3.6) / 1.1, 0, 1))
                    shine = np.maximum(shine, np.clip(1.4 - np.hypot(wrap(x - j - s) + 0.004, wrap(y - v - k * 0.122) - 0.005) * px / 1.6, 0, 1))
    # rust starts at the seams and the rivets, and runs down from them
    start = ndi.gaussian_filter(np.maximum(seam, rivet), 2.5, mode="wrap")
    run = start * np.clip(0.4 + 0.8 * noise(n, (0.1, 5), 8), 0, 2)
    down = np.zeros_like(run)
    for i in range(0, 150, 3):
        down += np.roll(run, -i, 0) * np.exp(-i / 55)
    h = even(h - 0.5 * down / down.max() - 0.25 * start / start.max() + 0.10 * noise(n, 40, 2))
    # paint: big soft patches in three tones, and streaks where water has run
    tone = 0.80 + 0.055 * np.tanh(3 * noise(n, 26, 5)) + 0.045 * np.tanh(3 * noise(n, 9, 6)) + 0.05 * np.tanh(2 * noise(n, (46, 2.2), 7))
    tone = np.clip(tone + 0.18 * shine, 0, 1)
    seen = K.luma(K.brush(a, 5, "wrap")) * 0.6 + K.luma(b) * 0.4
    flat = np.clip(seen / (ndi.gaussian_filter(seen, 50, mode="wrap") + 0.02) * 0.5, 0, 1).astype(np.float32)
    tx, ty = K.flow_field(flat, 3.0, "wrap")
    fine = 1 - K.pen(flat, tx, ty, 1.5, 4.0, 0.33, 10.0, "wrap")
    rng = np.random.default_rng(3)
    im = Image.new("L", (n, n), 0); d = ImageDraw.Draw(im)
    for _ in range(46):   # scratches
        cx, cy, t, l = rng.random() * n, rng.random() * n, rng.normal(0.4, 0.5), rng.uniform(12, 60)
        d.line([cx, cy, cx + l * np.cos(t), cy + l * np.sin(t)], fill=170, width=int(rng.integers(1, 3)))
    ink = np.maximum.reduce([np.clip(seam * 1.15, 0, 1), rivet * 0.95, fine * 0.35, np.asarray(im, np.float32) / 255 * 0.7])
    return np.dstack([tone, h, 1 - np.clip(ink, 0, 1)])


def growth(n=512, metres=2.5):
    px = n / metres
    rng = np.random.default_rng(21)
    cover = even(noise(n, 30, 1) + 0.7 * noise(n, 10, 2) + 0.45 * noise(n, 3.5, 3))
    blade = noise(n, (7, 1.3), 5) + 0.6 * noise(n, (12, 2.2), 6)
    tone = np.where(blade > 0.9, 1.0, np.where(blade > -0.2, 0.72, 0.42))
    im = Image.new("L", (n * 2, n * 2), 0); d = ImageDraw.Draw(im)
    where = even(noise(n, 22, 9))
    placed = []
    tries = 0
    while len(placed) < 520 and tries < 60000:
        tries += 1
        x, y = rng.random(2) * n
        if where[int(y), int(x)] < 0.62 and rng.random() > 0.02:
            continue
        r = rng.uniform(1.6, 4.6)
        if any((min(abs(x - a), n - abs(x - a)) ** 2 + min(abs(y - b), n - abs(y - b)) ** 2) < (r + c + 0.4) ** 2 for a, b, c in placed):
            continue
        placed.append((x, y, r))
    for x, y, r in placed:
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                X, Y = 2 * (x + ox), 2 * (y + oy)
                for q, c in ((r + 0.9, 90), (r, 255), (r * 0.42, 60)):
                    d.ellipse([X - 2 * q, Y - 2 * q, X + 2 * q, Y + 2 * q], fill=c)
    shell = np.asarray(im.resize((n, n), Image.LANCZOS), np.float32) / 255
    return np.dstack([tone, cover, shell])


def name(font, words="CORMORANT", w=1024, h=192):
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype(font, 178)
    x = 14.0
    gaps = (w - 28 - sum(d.textlength(c, font=f) for c in words)) / (len(words) - 1)
    rng = np.random.default_rng(6)
    left = {0: 0.34, 1: 0.95, 2: 0.42, 3: 0.24, 4: 0.93, 5: 0.40, 6: 0.90, 7: 0.30, 8: 0.86}   # how much of each letter has gone
    gone = np.zeros((h, w), np.float32)
    for i, c in enumerate(words):
        l = d.textlength(c, font=f)
        d.text((x, h / 2), c, font=f, fill=255, anchor="lm")
        gone[:, max(0, int(x - gaps / 2)):int(x + l + gaps / 2)] = left[i]
        x += l + gaps
    a = np.asarray(im, np.float32) / 255
    fog = ndi.gaussian_filter(rng.random((h, w)).astype(np.float32), (5, 3)); fog = even(fog + 0.35 * ndi.gaussian_filter(rng.random((h, w)).astype(np.float32), 1.3))
    gone = ndi.gaussian_filter(gone, (1, 9))
    a = a * np.clip((fog - gone) * 14 + 0.5, 0, 1)
    out = np.dstack([np.full((h, w, 3), 1.0, np.float32), a])
    return out


def put(path, a, **how):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(path, method=6, **how)
    print(os.path.basename(path), os.path.getsize(path) // 1024, "KB")


# what stands about inside her: name: (scan, size, options for tools/inkify.py)
THINGS = {
    "wreck_bed": ("old_bed_frame", 512, dict(gain=1.25)),
    "wreck_desk": ("metal_office_desk", 512, dict(gain=1.1)),
    "wreck_radio": ("vintage_radio_transceiver", 512, dict(part="transceiver_diff", gain=1.35, highlight=0.6)),
    "wreck_generator": ("portable_generator", 512, dict(gain=1.2, highlight=0.6)),
    "wreck_switchboard": ("utility_box_02", 512, dict(gain=1.1)),
    "wreck_shelves": ("steel_frame_shelves_03", 512, dict(part="shelves_03_diff", gain=1.1)),
    "wreck_tools": ("metal_tool_chest", 512, dict(gain=1.15)),
    "wreck_stove": ("electric_stove", 512, dict(gain=1.05)),
    "wreck_stool": ("metal_stool_01", 256, dict(gain=1.15)),
    "wreck_compressor": ("old_military_compressor", 512, dict(gain=1.35)),
    "wreck_suitcase": ("vintage_suitcase", 256, dict(part="suitcase_01", gain=1.3)),
    "wreck_extinguisher": ("korean_fire_extinguisher_01", 256, dict(part="body", gain=1.15)),
    "wreck_army_crate": ("wooden_military_crate", 512, dict(gain=1.15)),
}


def things(src, out):
    import concurrent.futures as cf
    import make_textures as M
    with cf.ThreadPoolExecutor(3) as ex:
        for line in ex.map(lambda k: thing(M, k, src, out), THINGS):
            print(line)


def thing(M, title, src, out):
    scan, size, opt = THINGS[title]
    opt = dict(opt)
    part = opt.pop("part", None)
    f = os.path.join(src, "models", scan)
    d = M.find(f, part, "_diff_1k.jpg")
    n = d.replace("_diff_", "_nor_gl_")
    r = K.inkify(K.load(d, 1024), K.load(n, 1024) if os.path.exists(n) else None, None, False, **opt)
    im = Image.fromarray((np.clip(r, 0, 1) * 255 + 0.5).astype(np.uint8)).resize((size, size), Image.LANCZOS)
    p = os.path.join(out, title + ".webp")
    im.save(p, quality=88, method=6)
    return "%s: %d KB" % (title, os.path.getsize(p) // 1024)


if __name__ == "__main__":
    src, out, font = sys.argv[1:4]
    if "things" in sys.argv[4:]:
        things(src, out)
        sys.exit()
    put(os.path.join(out, "wreck_steel.webp"), steel(src), quality=90)
    put(os.path.join(out, "wreck_growth.webp"), growth(), quality=88)
    put(os.path.join(out, "wreck_name.webp"), name(font), quality=80)
    things(src, out)
