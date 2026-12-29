"""Paints the pictures for people and their clothes, from the shapes in people_bake.py.

Usage:  python paint_people.py <work folder> <game folder> [skin] [gear] [suit]
Skin, cloth and leather are painted pale, because each person's own colours go over them. See scripts/looks.gd.
"""
import os
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
import inkify as I
import make_people as M
import people_bake as B
import people_bones as PB
import people_kit as K
from people_kit import unit

BIG = int(os.environ.get("BIG", 2048))                                                            # painted at twice the size, so the pen lines come out smooth
INK = np.array([0.075, 0.060, 0.070])


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(size, grain, seed, stretch=(1, 1)):
    """Soft blotches between 0 and 1."""
    rng = np.random.default_rng(seed)
    a = ndi.gaussian_filter(rng.standard_normal((size, size)).astype(np.float32), (grain * stretch[1], grain * stretch[0]), mode="wrap")
    return np.clip(0.5 + a / (a.std() + 1e-9) * 0.22, 0, 1)


def blend(rgb, colour, amount):
    return rgb + (np.asarray(colour) - rgb) * amount[..., None]


def line(far, wide):
    """Ink where "far" (metres from the line) is less than half of "wide"."""
    return 1 - step(0.32, 0.68, np.abs(far) / np.maximum(wide, 1e-6))


def pull(a, k):
    """Smears marks along the way they run, at half the size, which is much quicker."""
    h, w = a.shape
    small = a[:h // 2 * 2, :w // 2 * 2].reshape(h // 2, 2, w // 2, 2).mean((1, 3)).astype(np.float32)
    out = I.pull_along(small, *I.flow_field(ndi.gaussian_filter(small, 1.0), 3.0, "nearest"), k / 2, "nearest")
    return ndi.zoom(out, (h / out.shape[0], w / out.shape[1]), order=1)


def creases(a, soft, low, high, wide):
    """A pen line along the bottom of every crease. "a" is how deep each spot lies, and lines are thicker (up to "wide" pixels) where
    it is deeper than its surroundings by more than "low", up to "high"."""
    a = a.astype(np.float32)
    gy, gx = (ndi.gaussian_filter(a, soft, order=o) for o in ((1, 0), (0, 1)))
    yy, xy, xx = (ndi.gaussian_filter(a, soft, order=o) for o in ((2, 0), (1, 1), (0, 2)))
    half = np.sqrt(((xx - yy) / 2) ** 2 + xy ** 2)
    curve = (xx + yy) / 2 - half                                       # the strongest bend, below 0 along a crease
    ex, ey = xy, curve - xx
    flip = np.abs(curve - yy) > np.abs(curve - xx)
    ex, ey = np.where(flip, curve - yy, ex), np.where(flip, xy, ey)
    long = np.hypot(ex, ey) + 1e-12
    far = np.abs((gx * ex + gy * ey) / long) / np.maximum(-curve, 1e-9)   # pixels from the bottom
    much = np.clip((-curve * soft * soft - low) / (high - low), 0, 1)
    much = ndi.gaussian_filter(much, soft * 0.8)
    return (1 - step(0.32, 0.68, far / np.maximum(wide * much ** 0.7, 1e-3))) * step(0.02, 0.12, much)


def save(path, rgb, size=1024):
    im = Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8))
    im.resize((size, size), Image.LANCZOS).save(path, quality=88, method=6)
    print("  %s  %d kB" % (os.path.basename(path), os.path.getsize(path) // 1024))


# ---------------------------------------------------------------- skin

class Finger:
    """Where the spots of one finger are, seen from one of its joints: along it, round it, and out from it."""

    def __init__(self, arm, maps, bone):
        b = arm.bones
        i = b.at[bone]
        self.head = b.head[i]
        self.axis = unit(b.tail[i] - self.head)
        root = bone.rstrip("123")
        first = {"Thumb": 84, "Index": 88, "Middle": 92, "Ring": 96, "Little": 100}[root]
        numbers = maps["set"].ravel()
        sets = [first, first + 1, first + 2, first + 3] + ([PB.HAND] if bone.endswith("1") or bone == "Thumb2" else [])
        k = np.flatnonzero(np.isin(numbers, sets) & maps["inside"].ravel())
        p = np.stack([maps[c].ravel()[k] for c in ("px", "py", "pz")], -1) - self.head
        near = np.einsum("ij,ij->i", p, p) < 0.030 ** 2
        self.k, p = k[near], p[near]
        nail = np.flatnonzero(numbers == first + 3)
        back = np.array([maps[c].ravel()[nail].mean() for c in ("nx", "ny", "nz")])
        self.back = unit(back - self.axis * (back @ self.axis))
        self.side = np.cross(self.axis, self.back)
        up, side = p @ self.back, p @ self.side
        self.along = p @ self.axis
        self.round = np.arctan2(side, up)                              # 0 on the back, half a turn on the inside
        self.far = np.hypot(up, side)
        self.mine = (self.far < 0.022) & (np.abs(self.along) < 0.02)

    def on(self, sheet, values):
        """Puts marks on the whole picture, wherever they are darker than what is there."""
        flat = sheet.ravel()
        flat[self.k] = np.maximum(flat[self.k], values)


def knuckle(f, marks, reach=1.0, inside=False):
    """Wrinkles across a finger. marks: (place along, bow, width, how far round) in millimetres and radians."""
    out = np.zeros(f.along.shape)
    a = f.round if not inside else np.pi - np.abs(f.round)
    for at, bow, wide, far in marks:
        x = np.clip(np.abs(a) / (far * reach), 0, 1.4)
        w = wide * np.clip(1.10 - x ** 4, 0, 1)
        out = np.maximum(out, line(f.along * 1000 - at - bow * x ** 2, w) * (w > 0.12))
    return out * f.mine


def paint_skin(maps, drawn, drawn_soft, nails, red, seed=3, freckles=True):
    """Neutral skin from the shape, with whatever creases were drawn by hand."""
    size = maps["ao"].shape[0]
    mm = lambda k: maps[k] * 1000
    wobble = noise(size, 14, seed) - 0.5
    ao = np.clip((maps["ao"] - 0.25) / 0.60, 0, 1)
    dip = step(-0.35, 1.1, mm("mid") + 0.15) * 0.62 + step(-0.02, 0.24, mm("near")) * 0.42
    shade = np.clip(1.08 - 0.62 * dip - 0.75 * (1 - ao), 0, 1)
    shade = I.soft_steps(np.clip(shade + wobble * 0.10, 0, 0.999), 5, 7.0)
    rgb = np.ones((size, size, 3)) * [0.965, 0.935, 0.91]
    rgb = blend(rgb, [0.66, 0.43, 0.39], np.clip(0.95 - shade, 0, 1) * 1.05)
    rgb = blend(rgb, [0.98, 0.735, 0.68], np.clip(red + wobble * 0.3 * (red > 0.02), 0, 1) * 0.80)
    # paint patches: big soft strokes in slightly warmer and cooler colours
    patch = I.soft_steps(noise(size, 26, seed + 1, (1.7, 1)), 4, 8.0) - 0.5
    rgb *= 1 + patch[..., None] * np.array([0.07, 0.09, 0.12])
    # raised edges catch the light
    scale = size / 2048
    top = creases(-mm("mid"), 9 * scale, 0.05, 0.35, 13 * scale) * step(0.35, 0.6, noise(size, 9 * scale, seed + 2)) + step(0.12, 0.30, -mm("near") - 0.12) * 0.35
    rgb = blend(rgb, [1.10, 1.07, 1.02], np.clip(ndi.gaussian_filter(top, 1.2), 0, 1) * 0.65)
    if freckles:
        rng = np.random.default_rng(seed)
        spots = np.zeros((size, size), np.float32)
        ys, xs = np.where(maps["inside"])
        for k in rng.integers(0, len(ys), 420):
            spots[ys[k], xs[k]] = rng.uniform(0.3, 1.0) * 45
        spots = np.clip(ndi.gaussian_filter(spots, 2.4), 0, 1)
        rgb = blend(rgb, [0.70, 0.48, 0.38], spots * 0.42)
    rgb = nails(rgb)
    # ink: the creases of the shape itself, thin, then the ones drawn by hand
    thin = creases(mm("near"), 5.0 * scale, 0.030, 0.16, 5.5 * scale) * step(0.30, 0.42, noise(size, 12 * scale, seed + 7))
    ink = np.maximum(thin * 0.80, drawn)
    ink = ink * (0.84 + 0.16 * step(0.3, 0.5, noise(size, 5, seed + 5)))
    warm = np.clip(ndi.gaussian_filter(ink, 8) * 1.25 + drawn_soft, 0, 1)                                        # a warm edge beside each line
    rgb = blend(rgb, [0.60, 0.33, 0.27], warm * 0.62)
    return blend(rgb, INK * [1.7, 1.0, 0.95], np.clip(ink, 0, 1) * 0.94)


def hand_marks(arm, maps):
    """The creases, nails and warm spots of a hand that works."""
    size = maps["ao"].shape[0]
    drawn, soft, red = (np.zeros((size, size), np.float32) for _ in range(3))
    p = np.stack([maps["px"], maps["py"], maps["pz"]], -1).astype(np.float32)
    n = np.stack([maps["nx"], maps["ny"], maps["nz"]], -1).astype(np.float32)
    inside = maps["inside"]
    px = 1000 * np.median(np.linalg.norm(np.diff(p[::4], axis=1), axis=-1)[inside[::4, 1:] & inside[::4, :-1]])   # millimetres to a pixel
    glow = lambda at, wide: np.exp(-(((p - at) ** 2).sum(-1)) / wide ** 2)
    for name in M.FOUR + ("Thumb",):
        thumb = name == "Thumb"
        small = 0.86 if name == "Little" else 1.0
        f = Finger(arm, maps, name + ("3" if thumb else "2"))
        f.on(drawn, knuckle(f, [(-4.6, 3.4, 0.80, 1.10), (-1.5, 1.2, 1.05, 1.30), (1.7, -1.0, 0.95, 1.25), (4.8, -3.2, 0.70, 1.00)], small))
        f.on(red, np.exp(-(f.along / 0.0085) ** 2) * step(-0.2, 0.9, np.cos(f.round)) * f.mine * 0.95)
        f.on(drawn, knuckle(f, [(-1.7, 0.6, 1.10, 1.25), (1.2, 0.5, 0.95, 1.10)], small, True))
        f = Finger(arm, maps, name + ("2" if thumb else "3"))
        if not thumb:
            f.on(drawn, knuckle(f, [(-1.8, 1.2, 0.75, 1.05), (1.0, -0.6, 0.90, 1.15)], small))
            f.on(red, np.exp(-(f.along / 0.006) ** 2) * step(-0.2, 0.9, np.cos(f.round)) * f.mine * 0.7)
            f.on(drawn, knuckle(f, [(-0.6, 0.6, 1.10, 1.20)], small, True))
            f = Finger(arm, maps, name + "1")                          # the big knuckle, and the crease where the finger joins the palm
            f.on(red, np.exp(-((f.along + 0.001) / 0.011) ** 2 - (f.round / 0.85) ** 2) * (f.far < 0.03) * 0.95)
            f.on(drawn, knuckle(f, [(-3.6, 2.6, 0.55, 0.65), (3.2, -1.8, 0.60, 0.70)], small) * 0.75)
        red = np.maximum(red, glow(arm.bones.tail[arm.bones.at[name + "3"]], 0.0135) * 0.85)
    palm = step(0.25, 0.75, -n[..., 0]) * step(0.004, -0.02, p[..., 2])
    red = np.maximum(red, palm * 0.45)
    # nails: set numbers mark them, so their outline is where the number changes
    is_nail = np.isin(maps["set"], (87, 91, 95, 99, 103)) & inside
    smooth_nail = ndi.gaussian_filter(is_nail.astype(np.float32), 5.0) > 0.5
    edge = (ndi.distance_transform_edt(smooth_nail) - ndi.distance_transform_edt(~smooth_nail)) * px              # millimetres in from the outline
    tips = np.zeros((size, size), np.float32)
    for number, bone in {87: "Thumb3", 91: "Index3", 95: "Middle3", 99: "Ring3", 103: "Little3"}.items():
        i = arm.bones.at[bone]
        far = p @ unit(arm.bones.tail[i] - arm.bones.head[i]).astype(np.float32)
        low, high = np.percentile(far[(maps["set"] == number) & inside], [1, 99])
        near = ((p - arm.bones.tail[i]) ** 2).sum(-1) < 0.025 ** 2
        tips = np.where(near, (far - low) / (high - low), tips)        # 0 at the root of the nail, 1 at its edge

    def nails(rgb):
        on = step(-0.1, 0.35, edge)
        rgb = blend(rgb, [1.00, 0.84, 0.78], on)
        rgb = blend(rgb, [1.10, 1.00, 0.93], on * step(0.34, 0.26, tips + (edge < 1.4) * 0.12) * 0.7)   # the moon
        rgb = blend(rgb, [1.12, 1.06, 0.95], on * step(0.78, 0.84, tips))
        shine = step(0.9, 1.6, edge) * step(0.75, 0.55, np.abs(tips - 0.55) / 0.4) * step(0.46, 0.56, noise(size, 9, 77, (0.35, 2.4)))
        rgb = blend(rgb, [1.2, 1.17, 1.12], on * shine * 0.55)
        return blend(rgb, INK * [1.6, 1, 1], np.maximum(line(edge, 1.05) * 0.92, line((tips - 0.81) * 12, 0.40) * (edge > 0.2) * 0.40) * (edge > -1.5))

    # the backs of the hands: long thin strokes beside the tendons, and a soft vein or two
    back = step(0.35, 0.7, n[..., 0]) * (maps["set"] == PB.HAND) * inside
    for name, end, bow in (("Index", 0.62, 1.6), ("Middle", 0.70, 1.0), ("Ring", 0.60, -1.0), ("Little", 0.55, -1.5)):
        a, b = arm.bones.head[arm.bones.at[name + "1"]].astype(np.float32), arm.bones.head[arm.bones.at["Hand"]].astype(np.float32)
        way = b - a
        t = np.clip((p - a) @ way / (way @ way), 0, 1)
        far = ((p - a - t[..., None] * way) @ np.cross(unit(way), [1, 0, 0]).astype(np.float32)) * 1000
        for off, w, lo, hi in ((2.7, 0.95, 0.12, end), (-2.6, 0.60, 0.20, end - 0.22)):
            taper = step(lo, lo + 0.14, t) * step(hi, hi - 0.25, t)
            drawn = np.maximum(drawn, line(far - off - bow * np.sin(t * 3), w * taper) * (taper > 0.1) * back * 0.72)
        soft = np.maximum(soft, np.exp(-((far - 4.2) / 2.4) ** 2) * step(0.05, 0.2, t) * step(0.8, 0.45, t) * back * 0.42)
    # an old scar across the back of the hand, and one beside the thumb
    for a, b, w in (((0.020, 0.012, -0.050), (0.020, -0.008, -0.066), 1.5), ((0.018, 0.050, -0.040), (0.018, 0.040, -0.052), 1.1)):
        a, b = np.array(a, np.float32), np.array(b, np.float32)
        q, way = p - a, b - a
        q = q - n * np.einsum("ijk,ijk->ij", q, n)[..., None]
        t = np.clip(q @ way / (way @ way), 0, 1)
        far = np.linalg.norm(q - t[..., None] * way, axis=-1) * 1000
        soft = np.maximum(soft, (line(far, w * 2.4) - line(far, w)) * 0.75 * (n[..., 0] > 0.3))
    # hair on the forearm: short fine strokes that run down towards the hand
    rng = np.random.default_rng(12)
    ys, xs = np.where(inside & (maps["set"] == PB.FOREARM) & (n[..., 0] > -0.1))
    im = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(im)
    gz, gx = np.gradient(maps["pz"])
    for k in rng.integers(0, len(ys), 380):
        y, x = ys[k], xs[k]
        w = -np.array([gx[y, x], gz[y, x]])                             # towards the hand
        w = w / (np.linalg.norm(w) + 1e-12)
        turn = rng.normal(0.25, 0.4)
        w = np.array([w[0] * np.cos(turn) - w[1] * np.sin(turn), w[0] * np.sin(turn) + w[1] * np.cos(turn)])
        long = rng.uniform(12, 30)
        mid = np.array([x, y]) + w * long * 0.5 + np.array([-w[1], w[0]]) * rng.uniform(-3, 3)
        d.line([(x, y), tuple(mid), (x + w[0] * long, y + w[1] * long)], fill=int(rng.uniform(90, 180)), width=2)
    drawn = np.maximum(drawn, np.asarray(im, np.float32) / 255 * step(0.0, 0.5, n[..., 0]) * inside * 0.55)
    return drawn, np.clip(soft, 0, 1), nails, np.clip(red, 0, 1)


def arm_skin(arm, maps, out):
    drawn, soft, nails, red = hand_marks(arm, maps)
    rgb = paint_skin(maps, drawn, soft, nails, red)
    inside = maps["inside"]
    rgb = B.spread(rgb, inside)
    save(os.path.join(out, "assets", "textures", "arm_skin.webp"), rgb)


def hand_maps(work, arm):
    file = os.path.join(work, "hand_maps.npz")
    if not os.path.exists(file):
        def place(x, way):
            x = K.to_game(x)
            return x @ arm.turn.T if way else (x - arm.wrist) @ arm.turn.T
        np.savez(file, **B.bake(work, "a", PB.ARM, place, lambda u, t: M.hand_tile(u), BIG))
    maps = dict(np.load(file))
    much = maps["ao"].shape[0] // BIG                                   # BIG=1024 is quicker, for trying things
    return {k: v[::much, ::much] for k, v in maps.items()}


# ---------------------------------------------------------------- gloves, sleeve, watch and cord

def box_of(size, box):
    """Rows and columns of a box on the picture."""
    l, b, r, t = box
    return slice(int((1 - t) * size), int((1 - b) * size)), slice(int(l * size), int(r * size))


def within(size, box):
    """How far across and up every spot of a box is, from 0 to 1."""
    rows, cols = box_of(size, box)
    x = (np.arange(cols.start, cols.stop) + 0.5 - box[0] * size) / ((box[2] - box[0]) * size)
    y = ((1 - box[1]) * size - np.arange(rows.start, rows.stop) - 0.5) / ((box[3] - box[1]) * size)
    return np.meshgrid(x, y)


def edges_of(uvs):
    """The outlines of a set of flat polygons, as loops of points."""
    step_to = {}
    key = lambda q: (round(q[0] * 2e4), round(q[1] * 2e4))
    where = {}
    for u in uvs:
        k = [key(q) for q in u]
        for i, a in enumerate(k):
            where[a] = u[i]
            step_to[(a, k[(i + 1) % len(k)])] = 1
    after = {}
    for a, b in step_to:
        if (b, a) not in step_to:
            after.setdefault(a, []).append(b)
    loops = []
    while after:
        a = next(iter(after))
        loop = [a]
        while loop[-1] in after:
            b = after[loop[-1]].pop()
            if not after[loop[-1]]:
                del after[loop[-1]]
            if b == loop[0]:
                break
            loop.append(b)
        if len(loop) > 8:
            loops.append(np.array([where[k] for k in loop]))
    return loops


def along(points, gap, closed=True):
    """Even steps along a line of points: places and directions."""
    p = np.asarray(points, float)
    if closed:
        p = np.concatenate([p, p[:1]])
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    at = np.arange(0, d[-1], gap)
    q = np.stack([np.interp(at, d, p[:, k]) for k in (0, 1)], 1)
    ahead = np.stack([np.interp(at + gap * 0.5, d, p[:, k]) - np.interp(np.maximum(at - gap * 0.5, 0), d, p[:, k]) for k in (0, 1)], 1)
    return q, ahead / np.maximum(np.linalg.norm(ahead, axis=1, keepdims=True), 1e-9)


class Sewing:
    """Draws seams and stitches: one sheet for the thread and one for the ink."""

    def __init__(self, size):
        self.size = size
        self.thread, self.ink = Image.new("L", (size, size), 0), Image.new("L", (size, size), 0)
        self.t, self.i = ImageDraw.Draw(self.thread), ImageDraw.Draw(self.ink)

    def stitches(self, points, long, wide, closed=True, gap=0.55):
        """points in pixels."""
        q, w = along(points, long * (1 + gap), closed)
        for a, d in zip(q, w):
            b, c = a - d * long / 2, a + d * long / 2
            e = d * wide * 0.45
            self.i.line([tuple(b - e), tuple(c + e)], fill=235, width=max(int(round(wide * 2.0)), 1))
            self.t.line([tuple(b), tuple(c)], fill=255, width=max(int(round(wide)), 1))

    def seam(self, points, wide, closed=True, dark=255):
        p = [tuple(x) for x in points] + ([tuple(points[0])] if closed else [])
        self.i.line(p, fill=dark, width=max(int(round(wide)), 1), joint="curve")

    def on(self, rgb, thread=(1.0, 0.94, 0.78)):
        t, i = (ndi.gaussian_filter(np.asarray(x, np.float32) / 255, 0.7) for x in (self.thread, self.ink))
        return blend(blend(rgb, INK * [1.6, 1.1, 0.9], i * 0.88), thread, t * 0.92)


def leather_grain(size, seed):
    a = np.abs(noise(size, 2.6, seed) - 0.5) * 2 + np.abs(noise(size, 4.4, seed + 1) - 0.5) * 2
    return np.clip(a / 0.7, 0, 1)                                      # low along a net of fine lines, like hide


def arm_gear(arm, maps, out):
    size, px = BIG, BIG / 2048
    rgb = np.ones((size, size, 3)) * [0.80, 0.78, 0.76]
    sew = Sewing(size)
    # ---- the leather glove, painted from the shape of the hand under it
    cut = np.where(arm.set == 85, 3, 2)
    which = (np.isin(arm.set, (PB.HAND, 84)) | ((arm.row > cut) & (arm.row < 200))) | ((arm.fore > 0) & (arm.fore < 3))
    uvs, _ = arm.fit(which, M.GEAR["glove"])
    islands = arm.island[np.where(which)[0]]
    scale, move = arm.fitted
    ys, xs = np.mgrid[0:size, 0:size]
    u, v = (xs + 0.5) / size, 1 - (ys + 0.5) / size
    cover = Image.new("L", (size, size), 0)
    draw = ImageDraw.Draw(cover)
    look = np.zeros((2, size, size))
    for i, box in M.GEAR["glove"].items():
        r, c = box_of(size, (0, box[1] - 0.008, 0.514, box[3] + 0.008))
        look[0][r, c] = (1 - (v[r, c] - move[i][1]) / scale) * size - 0.5
        look[1][r, c] = (u[r, c] - move[i][0]) / scale * size - 0.5
    m = {k: ndi.map_coordinates(maps[k].astype(np.float32), look, order=1, mode="nearest") for k in ("near", "mid", "ao", "px", "py", "pz", "nx", "ny", "nz")}
    for poly in uvs:
        draw.polygon([(x * size, (1 - y) * size) for x, y in poly], fill=255)
    cover = np.asarray(cover) > 0
    here = np.zeros((size, size), bool)
    here[:, :int(0.514 * size)] = True
    a = np.median(np.hypot(*(np.diff(m[k][:, :900], axis=1)[cover[:, 1:900]] for k in ("py", "pz")))) * 1000
    mm = 1 / a                                                          # pixels to a millimetre
    rng_soft = noise(size, 18 * px, 41)
    wear = step(0.05, 0.75, -m["mid"] * 1000 - 0.25) * 0.7 + step(0.42, 0.62, noise(size, 11 * px, 42, (1.8, 0.7))) * 0.30
    palm = step(0.2, 0.7, -m["nx"])
    dirt = np.clip(step(-0.3, 1.0, m["mid"] * 1000) * 0.7 + (1 - np.clip((m["ao"] - 0.25) / 0.6, 0, 1)) * 0.9 + palm * step(0.5, 0.66, noise(size, 20 * px, 43)) * 0.35, 0, 1)
    dirt = I.soft_steps(np.clip(dirt + (rng_soft - 0.5) * 0.25, 0, 0.999), 4, 7.0)
    hide = np.ones((size, size, 3)) * [0.93, 0.90, 0.86]
    hide = blend(hide, [1.14, 1.12, 1.07], np.clip(wear, 0, 1) * 0.62)
    hide = blend(hide, [0.50, 0.44, 0.41], dirt * 0.85)
    grain = leather_grain(size, 44)
    hide *= (0.93 + 0.09 * step(0.05, 0.35, grain))[..., None]
    patch = I.soft_steps(noise(size, 24 * px, 45, (1.5, 1)), 4, 8.0) - 0.5
    hide *= 1 + patch[..., None] * 0.16
    # wrinkles: where stretched noise crosses its middle, in the places a glove creases
    crease = np.zeros((size, size))
    for k, (gx, gy, cut_at) in enumerate(((3.4, 0.8, 0.50), (0.9, 2.6, 0.50))):
        q = noise(size, 11 * px, 50 + k, (gx, gy))
        g = np.hypot(*np.gradient(q)) + 1e-6
        crease = np.maximum(crease, line(np.abs(q - cut_at) / g, 3.4 * px) * step(0.52, 0.62, noise(size, 22 * px, 60 + k)))
    bends = np.clip(step(0.030, 0.012, np.abs(m["pz"] + 0.004)) + step(-0.074, -0.086, m["pz"]) * 0.8 + palm * 0.55 + step(0.030, 0.045, m["py"]) * 0.8, 0, 1)
    crease *= bends
    crease = np.maximum(crease, creases(m["near"] * 1000, 5.0 * px, 0.04, 0.16, 5.5 * px) * 0.9)
    ink = crease * cover * 0.86
    hide = blend(hide, [0.42, 0.33, 0.28], np.clip(ndi.gaussian_filter(ink, 7 * px) * 1.3, 0, 1) * 0.55)
    hide = blend(hide, INK * [1.6, 1.0, 0.9], ink)
    rgb[here] = hide[here]
    for i in M.GEAR["glove"]:                                           # seams and stitches round every sheet
        for loop in edges_of([u for u, k in zip(uvs, islands) if k == i]):
            p = np.stack([loop[:, 0] * size, (1 - loop[:, 1]) * size], 1)
            p = np.stack([ndi.gaussian_filter1d(p[:, k], 1.2, mode="wrap") for k in (0, 1)], 1)
            middle = np.stack([np.roll(p, -1, 0)[:, 1] - np.roll(p, 1, 0)[:, 1], -(np.roll(p, -1, 0)[:, 0] - np.roll(p, 1, 0)[:, 0])], 1)
            middle /= np.maximum(np.linalg.norm(middle, axis=1, keepdims=True), 1e-9)
            test = np.clip((p + middle * 6 * px).astype(int), 0, size - 1)
            inward = middle if cover[test[:, 1], test[:, 0]].mean() > 0.5 else -middle
            sew.seam(p, 1.0 * mm)
            if i != 2:
                sew.stitches(p + inward * 2.3 * mm, 2.1 * mm, 0.75 * mm)
                sew.stitches(p + inward * 4.3 * mm, 2.1 * mm, 0.75 * mm)
            else:
                sew.stitches(p + inward * 2.3 * mm, 2.1 * mm, 0.75 * mm)
    # panels sewn on: over the knuckles, down the back between the tendons, and on the heel of the palm
    from scipy.spatial import cKDTree
    pick = cover & here
    pick[::2] = False
    pick[:, ::2] = False
    yy, xx = np.where(pick)
    spots = np.stack([m["px"], m["py"], m["pz"]], -1)[yy, xx]
    top_sheet = yy < (1 - M.GEAR["glove"][0][1]) * size
    outer = (m["nx"][yy, xx] > 0.15) & top_sheet
    inner = ~top_sheet & (m["nx"][yy, xx] < 0) & (yy < (1 - M.GEAR["glove"][1][1]) * size)
    trees = {k: (cKDTree(spots[o][:, 1:]), np.stack([xx, yy], 1)[o]) for k, o in ((True, outer), (False, inner))}

    def trace(points, back, closed=True):
        q, _ = along(np.array(points, float), 0.0012, closed)
        tree, where = trees[back]
        d, k = tree.query(q, k=4)
        p = where[k].mean(1).astype(float)
        p = p[d[:, 0] < 0.004]
        if len(p) < 4:
            return None
        return np.stack([ndi.gaussian_filter1d(p[:, j], 1.6, mode="wrap" if closed else "nearest") for j in (0, 1)], 1)

    b = arm.bones
    k = [b.head[b.at[f + "1"]] for f in M.FOUR]
    band = [(k[0][1] + 0.010, k[0][2] + 0.004)] + [(q[1], q[2] - 0.004) for q in k] + [(k[3][1] - 0.008, k[3][2] + 0.002), (k[3][1] - 0.007, k[3][2] + 0.017)] + [(q[1], q[2] + 0.016) for q in k[::-1]] + [(k[0][1] + 0.010, k[0][2] + 0.017)]
    pad = [(0.024, -0.020), (0.006, -0.012), (-0.014, -0.012), (-0.030, -0.022), (-0.034, -0.044), (-0.026, -0.060), (-0.010, -0.064), (0.004, -0.058), (0.012, -0.044), (0.022, -0.034)]
    shade_on = Image.new("L", (size, size), 0)
    for points, back in ((band, True), (pad, False)):
        p = trace(points, back)
        if p is None:
            continue
        ImageDraw.Draw(shade_on).polygon([tuple(x) for x in p], fill=255)
        sew.seam(p, 1.0 * mm)
        middle = p.mean(0)
        inward = (middle - p) / np.maximum(np.linalg.norm(middle - p, axis=1, keepdims=True), 1e-9)
        sew.stitches(p + inward * 2.0 * mm, 2.1 * mm, 0.75 * mm)
    on = ndi.gaussian_filter(np.asarray(shade_on, np.float32) / 255, 1.0)
    rgb *= (1 + on * 0.10)[..., None] * (1 + on[..., None] * np.array([0.02, 0.0, -0.03]))
    under = np.clip(ndi.gaussian_filter(on, 5 * px) - on, 0, 1)
    rgb = blend(rgb, [0.40, 0.33, 0.30], under * 1.0)
    for j in range(3):
        a, c = (k[j] + k[j + 1]) / 2, b.head[b.at["Hand"]]
        p = trace([((a + (c - a) * t)[1], (a + (c - a) * t)[2]) for t in (0.28, 0.42, 0.56, 0.70)], True, False)
        if p is not None:
            sew.seam(p, 1.3 * mm, False)
            for side in (-1, 1):
                d = np.gradient(p, axis=0)
                d = np.stack([-d[:, 1], d[:, 0]], 1) / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
                sew.stitches(p + d * side * 1.8 * mm, 1.7 * mm, 0.6 * mm, False)
    # ---- strap and tab
    for name in ("strap", "tab"):
        r, c = box_of(size, M.GEAR[name])
        x, y = within(size, M.GEAR[name])
        s = np.ones(x.shape + (3,)) * [0.90, 0.87, 0.83] * (0.90 + 0.12 * step(0.05, 0.35, grain[r, c]))[..., None]
        s = blend(s, [0.48, 0.42, 0.40], np.clip(step(0.30, 0.02, y) + step(0.70, 0.98, y), 0, 1) * 0.75 + step(0.5, 0.7, noise(size, 10 * px, 71)[r, c]) * 0.25)
        s = blend(s, [1.12, 1.10, 1.05], line((y - 0.50) * 10, 4.2) * step(0.45, 0.6, noise(size, 8 * px, 72, (2.2, 0.6))[r, c]) * 0.6)
        rgb[r, c] = blend(s, INK * 1.4, np.maximum(line((y - 0.16) * 100, 5.0), line((y - 0.84) * 100, 5.0)) * 0.9)
        left, right = c.start, c.stop
        for h in (0.32, 0.68):
            yy = r.start + (1 - h) * (r.stop - r.start)
            sew.stitches(np.array([(left, yy), (right, yy)]), 9 * px, 3.4 * px, False)
    r, c = box_of(size, M.GEAR["tab"])
    x, y = within(size, M.GEAR["tab"])
    w, h = (c.stop - c.start), (r.stop - r.start)
    far = np.hypot((x - 0.80) * w, (y - 0.5) * h) / px
    for off, color, wide in ((17, INK * 1.3, None), (14.5, [0.72, 0.60, 0.36], None), (8.5, INK * 1.6, None), (6.5, [0.90, 0.80, 0.52], None)):
        rgb[r, c] = blend(rgb[r, c], np.array(color), step(off + 0.8, off - 0.8, far))
    # ---- the rolled sleeve
    r, c = box_of(size, M.GEAR["shirt"])
    x, y = within(size, M.GEAR["shirt"])
    heights, far_out = M.sleeve_rows()
    up = np.r_[0, np.cumsum(np.hypot(np.diff(heights), np.diff(far_out)))]
    up = up / up[-1]
    s_at, off_at = np.interp(y, up, heights), np.interp(y, up, far_out)
    a = -np.pi + 2 * np.pi * x
    roll = step(up[8] + 0.004, up[8] - 0.004, y)                        # the part that is turned back
    h = M.SHIRT(s_at, a) * (1 - roll) * 1000
    pxw = 2 * np.pi * 0.047 / x.shape[1] * 1000                         # millimetres to a pixel round the arm
    deep = ndi.gaussian_filter(h, 5 * px, mode=("nearest", "wrap"))
    wide = ndi.gaussian_filter(h, 26 * px, mode=("nearest", "wrap"))
    low = np.clip((wide - deep) / 1.6, 0, 1)
    high = np.clip((deep - wide) / 1.6, 0, 1)
    rn = noise(size, 16 * px, 81)[r, c]
    cloth = np.ones(x.shape + (3,)) * [0.93, 0.94, 0.96]
    tone = I.soft_steps(np.clip(0.80 - low * 0.75 + (rn - 0.5) * 0.35, 0, 0.999), 5, 7.0)
    cloth = blend(cloth, [0.46, 0.45, 0.55], np.clip(0.78 - tone, 0, 1) * 1.15)
    cloth = blend(cloth, [1.14, 1.12, 1.08], np.clip(high * 1.1, 0, 1) * step(0.35, 0.6, noise(size, 7 * px, 82, (2.0, 0.7))[r, c]) * 0.75)
    iy, ix = np.mgrid[0:x.shape[0], 0:x.shape[1]]
    weave = 0.5 + 0.25 * np.sin(ix * 2 * np.pi / (5.0 * px)) + 0.25 * np.sin(iy * 2 * np.pi / (5.0 * px))
    cloth *= (0.955 + 0.075 * weave)[..., None]
    check = np.maximum(line(((a / (2 * np.pi) * 14) % 1 - 0.5) * 10, 1.6), line(((s_at / 0.024) % 1 - 0.5) * 10, 1.6))
    cloth *= (1 - check * 0.17)[..., None]
    folds = creases(-h, 7 * px, 0.10, 1.0, 8.5 * px) * (1 - roll)
    q = noise(size, 9 * px, 83, (3.2, 0.7))[r, c]
    little = line(np.abs(q - 0.5) / (np.hypot(*np.gradient(q)) + 1e-6), 2.8 * px) * step(0.56, 0.64, noise(size, 20 * px, 84)[r, c])
    ink = np.maximum(folds * 0.92, little * 0.62)
    cloth = blend(cloth, [0.40, 0.38, 0.50], np.clip(ndi.gaussian_filter(ink, 6 * px) * 1.2, 0, 1) * 0.5)
    ink = np.maximum(ink, line((y - up[8] - 0.006) * 100, 1.5) * 0.95)   # under the roll
    cloth = blend(cloth, [0.36, 0.34, 0.44], step(up[8] + 0.05, up[8] + 0.004, y) * (1 - roll) * 0.75)
    ink = np.maximum(ink, line((y - up[1] - 0.002) * 100, 0.8) * 0.7)
    rgb[r, c] = blend(cloth, INK * [1.1, 1.0, 1.3], ink)
    for at in (up[4] + 0.004, up[7] - 0.01):
        yy = r.start + (1 - at) * (r.stop - r.start)
        q = np.linspace(0, 2 * np.pi, 60)
        sew.stitches(np.stack([np.linspace(c.start, c.stop, 60), yy + 1.5 * px * np.sin(q)], 1), 9 * px, 3.0 * px, False)
    # ---- the watch
    r, c = box_of(size, M.GEAR["band"])
    x, y = within(size, M.GEAR["band"])
    s = np.ones(x.shape + (3,)) * [0.17, 0.18, 0.21]
    rib = np.abs((x * 46) % 1 - 0.5) * 2
    s = blend(s, [0.36, 0.38, 0.43], step(0.30, 0.65, rib) * step(0.12, 0.2, y) * step(0.88, 0.8, y))
    s = blend(s, INK * 0.6, np.maximum(line((rib - 0.12) * 10, 2.2) * step(0.10, 0.2, y) * step(0.90, 0.8, y), np.maximum(line((y - 0.13) * 100, 4), line((y - 0.87) * 100, 4))) * 0.9)
    s = blend(s, [0.55, 0.58, 0.62], np.maximum(line((y - 0.23) * 100, 3.5), line((y - 0.77) * 100, 3.5)) * step(0.4, 0.6, noise(size, 9 * px, 91)[r, c]) * 0.6)
    rgb[r, c] = s
    r, c = box_of(size, M.GEAR["case"])
    x, y = within(size, M.GEAR["case"])
    s = np.ones(x.shape + (3,)) * [0.60, 0.62, 0.66]
    s = blend(s, [0.86, 0.88, 0.90], step(0.35, 0.7, noise(size, 6 * px, 92, (4, 0.4))[r, c]) * 0.6)
    bezel = step(0.60, 0.62, y)
    tooth = np.abs((x * 32) % 1 - 0.5) * 2
    s = blend(s, [0.16, 0.20, 0.27], bezel * step(0.80, 0.78, y) * 0.9 + step(0.80, 0.82, y) * 0.92)
    s = blend(s, INK * 0.7, line((tooth - 0.1) * 10, 2.0) * step(0.47, 0.50, y) * step(0.80, 0.78, y) * 0.9)
    marks = (np.abs((x * 12 + 0.5) % 1 - 0.5) < 0.085) & (y > 0.83) & (y < 0.95)
    s = blend(s, [0.95, 0.93, 0.82], marks * 1.0)
    for h in (0.12, 0.33, 0.47, 0.81):
        s = blend(s, INK, line((y - h) * 100, 2.6) * 0.92)
    rgb[r, c] = s
    r, c = box_of(size, M.GEAR["dial"])
    x, y = within(size, M.GEAR["dial"])
    dx, dy = (x - 0.5) * 2, (y - 0.5) * 2
    far, turn = np.hypot(dx, dy), np.arctan2(dx, dy)
    s = np.ones(x.shape + (3,)) * [0.075, 0.20, 0.25]
    s = blend(s, [0.11, 0.33, 0.38], step(0.9, 0.2, far) * 0.9)
    lume = np.array([0.80, 0.93, 0.70])
    five = np.abs((turn / (2 * np.pi) * 12 + 0.5) % 1 - 0.5) / 12 * 2 * np.pi * far
    minute = np.abs((turn / (2 * np.pi) * 60 + 0.5) % 1 - 0.5) / 60 * 2 * np.pi * far
    s = blend(s, [0.80, 0.86, 0.84], (minute < 0.012) * (far > 0.84) * (far < 0.92) * 0.8)
    s = blend(s, INK * 0.4, step(0.105, 0.085, np.hypot(five, far - 0.68)))
    s = blend(s, lume, step(0.082, 0.062, np.hypot(five, far - 0.68)))
    for angle, long, wide in ((-0.95, 0.44, 0.075), (1.15, 0.66, 0.055)):
        ax, ay = np.sin(angle), np.cos(angle)
        t, o = dx * ax + dy * ay, np.abs(dx * ay - dy * ax)
        w = wide * np.clip(1.15 - t / long * 0.6, 0.35, 1.1)
        s = blend(s, INK * 0.3, (step(w + 0.045, w + 0.02, o) * (t > -0.08) * (t < long + 0.04)))
        s = blend(s, lume if long < 0.5 else [0.95, 0.95, 0.90], (step(w, w - 0.02, o) * (t > -0.04) * (t < long)))
    s = blend(s, [0.92, 0.40, 0.20], step(0.02, 0.012, np.abs(dx * np.cos(3.6) - dy * np.sin(3.6))) * ((dx * np.sin(3.6) + dy * np.cos(3.6)) > -0.18) * ((dx * np.sin(3.6) + dy * np.cos(3.6)) < 0.72))
    s = blend(s, [0.75, 0.76, 0.78], step(0.085, 0.07, far))
    s = blend(s, [1.0, 1.0, 1.0], step(0.06, 0.0, np.abs(dx + dy * 0.6 + 0.55)) * step(0.95, 0.85, far) * 0.22)       # light on the glass
    s = blend(s, INK * 0.5, step(0.93, 0.97, far))
    rgb[r, c] = s
    r, c = box_of(size, M.GEAR["steel"])
    x, y = within(size, M.GEAR["steel"])
    s = np.ones(x.shape + (3,)) * [0.66, 0.68, 0.72]
    rgb[r, c] = blend(s, [0.90, 0.92, 0.94], line((x + y - 0.9) * 10, 2.4) * 0.8)
    # ---- the cord
    r, c = box_of(size, M.GEAR["cord"])
    x, y = within(size, M.GEAR["cord"])
    s = np.ones(x.shape + (3,)) * [0.80, 0.23, 0.13]
    half = y > 0.5
    lean = np.where(half, 1, -1) * (np.abs(y - 0.5) * 2 - 0.5) * 0.55
    strand = np.abs((x * 20 + lean + half * 0.5) % 1 - 0.5) * 2
    s = blend(s, [0.98, 0.52, 0.25], step(0.35, 0.8, strand) * step(0.05, 0.2, np.abs(y - 0.5)) * 0.8)
    s = blend(s, [0.40, 0.08, 0.07], step(0.30, 0.05, strand) * 0.8)
    rgb[r, c] = blend(s, INK, np.maximum(line((strand - 0.05) * 10, 2.4), line((y - 0.5) * 100, 9)) * 0.9)
    r, c = box_of(size, M.GEAR["knot"])
    x, y = within(size, M.GEAR["knot"])
    s = np.ones(x.shape + (3,)) * [0.84, 0.28, 0.15]
    strand = np.abs((x * 3 + y * 3) % 1 - 0.5) * 2
    s = blend(s, [0.98, 0.52, 0.25], step(0.5, 0.9, strand) * 0.7)
    rgb[r, c] = blend(s, INK, line((strand - 0.06) * 10, 2.2) * 0.85)
    save(os.path.join(out, "assets", "textures", "arm_gear.webp"), sew.on(rgb))


def rings(u, v):
    """Steel rings, linked in rows. u and v count them across and up."""
    x = u + 0.5 * (np.floor(v) % 2)
    a, b = x % 1 - 0.5, v % 1 - 0.5
    far = np.hypot(a * 1.05, b)
    s = np.ones(u.shape + (3,)) * [0.17, 0.18, 0.205]
    s = blend(s, [0.62, 0.66, 0.71], 1 - step(0.08, 0.16, np.abs(far - 0.36)))
    return blend(s, [0.97, 0.99, 1.0], (1 - step(0.04, 0.11, np.abs(far - 0.36))) * step(0.0, 0.3, b - a * 0.6) * 0.9)


def arm_suit(arm, maps, out):
    """Diving things and armour for the arms."""
    size, px = BIG, BIG / 2048
    rgb = np.ones((size, size, 3)) * [0.14, 0.15, 0.17]
    sew = Sewing(size)
    S = M.SUIT
    # ---- the steel mesh glove
    which = (arm.row < 200) | np.isin(arm.set, (PB.HAND, 84)) | ((arm.fore > 0) & (arm.fore < 4))
    uvs, _ = arm.fit(which, S["mitt"])
    islands = arm.island[np.where(which)[0]]
    scale, move = arm.fitted
    ys, xs = np.mgrid[0:size, 0:size]
    u, v = (xs + 0.5) / size, 1 - (ys + 0.5) / size
    look = np.zeros((2, size, size))
    for i, box in S["mitt"].items():
        r, c = box_of(size, (0, box[1] - 0.008, 0.506, box[3] + 0.006))
        look[0][r, c] = (1 - (v[r, c] - move[i][1]) / scale) * size - 0.5
        look[1][r, c] = (u[r, c] - move[i][0]) / scale * size - 0.5
    m = {k: ndi.map_coordinates(maps[k].astype(np.float32), look, order=1, mode="nearest") for k in ("near", "mid", "ao", "py", "pz")}
    here = np.zeros((size, size), bool)
    here[:, :int(0.506 * size)] = True
    here[int((1 - 0.112) * size):, :] = True
    back = v > S["mitt"][0][1] - 0.006
    dark = np.clip((1 - np.clip((m["ao"] - 0.25) / 0.6, 0, 1)) * 0.9 + step(-0.2, 0.9, m["mid"] * 1000) * 0.4, 0, 1)
    steel = rings(u * size / (19 * px), v * size / (17 * px))
    tone = I.soft_steps(np.clip(noise(size, 22 * px, 201), 0, 0.999), 4, 7.0)
    steel = blend(steel * (0.72 + 0.5 * tone)[..., None], [0.07, 0.075, 0.09], dark * 0.75)
    hide = np.ones((size, size, 3)) * [0.16, 0.17, 0.195]
    dots = np.hypot((u * size / (15 * px) + 0.5 * (np.floor(v * size / (13 * px)) % 2)) % 1 - 0.5, (v * size / (13 * px)) % 1 - 0.5)
    hide = blend(hide, [0.36, 0.38, 0.43], step(0.34, 0.24, dots) * 0.9)
    hide = blend(hide, [0.05, 0.05, 0.065], np.maximum(dark * 0.7, line((dots - 0.34) * 10, 1.0) * 0.6))
    glove = np.where(back[..., None], steel, hide)
    ink = creases(m["near"] * 1000, 5.0 * px, 0.05, 0.18, 5.0 * px) * 0.9
    glove = blend(glove, INK * 0.7, ink)
    rgb[here] = glove[here]
    mm = 1 / np.median(np.abs(np.diff(m["pz"][int(0.2 * size):int(0.4 * size), int(0.1 * size):int(0.4 * size)], axis=0))) / 1000
    mm = float(np.clip(mm, 2, 12))
    for i in S["mitt"]:
        for loop in edges_of([q for q, k in zip(uvs, islands) if k == i]):
            p = np.stack([loop[:, 0] * size, (1 - loop[:, 1]) * size], 1)
            sew.seam(p, 1.6 * mm)
    # ---- the cuff
    r, c = box_of(size, S["cuff"])
    x, y = within(size, S["cuff"])
    s = np.ones(x.shape + (3,)) * [0.17, 0.18, 0.205]
    s = blend(s, [0.95, 0.42, 0.13], (y > 0.62) & (y < 0.80))
    s = blend(s, [0.36, 0.38, 0.43], step(0.55, 0.7, noise(size, 9 * px, 211, (2.5, 0.8))[r, c]) * 0.5)
    ink = np.maximum(line((y - 0.62) * 100, 2.4), line((y - 0.80) * 100, 2.4)) * 0.9
    rgb[r, c] = blend(s, INK * 0.7, ink)
    for h in (0.12, 0.52):
        yy = r.start + (1 - h) * (r.stop - r.start)
        sew.stitches(np.array([(c.start, yy), (c.stop, yy)]), 10 * px, 3 * px, False)
    # ---- the wetsuit sleeve: across is the way round (the middle is the back of the arm), up is towards the shoulder
    heights = np.array([0.0150, 0.0180, 0.055, 0.095, 0.135, 0.167, 0.192, 0.216, 0.241, 0.275, 0.335, 0.415, 0.460])
    r, c = box_of(size, S["wetsuit"])
    x, y = within(size, S["wetsuit"])
    grain = noise(size, 1.4 * px, 221)[r, c]
    tone = I.soft_steps(np.clip(noise(size, 20 * px, 222, (1.4, 1.0))[r, c], 0, 0.999), 5, 7.0)
    s = np.ones(x.shape + (3,)) * [0.150, 0.160, 0.185]
    s = blend(s, [0.27, 0.29, 0.335], np.clip(tone - 0.5, 0, 1) * 1.5)
    s = blend(s, [0.065, 0.07, 0.085], np.clip(0.5 - tone, 0, 1) * 1.6)
    s *= (0.93 + 0.14 * grain)[..., None]
    at = 0.5 + 0.055 * np.sin(y * 3.0 + 0.4)
    for off, wide, color in ((0.0, 0.052, (0.95, 0.42, 0.13)), (0.085, 0.018, (0.10, 0.55, 0.58))):
        edge = np.abs(x - at - off) - wide
        s = blend(s, np.array(color) * 1.0, step(0.003, -0.003, edge) * (0.90 + 0.1 * tone))
        s = blend(s, INK * 0.7, line(edge * 1000, 5.5) * 0.92)
    a = -np.pi + 2 * np.pi * x
    h = np.interp(y, np.linspace(0, 1, 40), np.interp(np.linspace(0, 1, 40), np.linspace(0, 1, len(heights)), np.linspace(0.015, 0.46, len(heights))))
    fold = M.SHIRT(h, a) * 1000 * (h > 0.15)
    ink = creases(-fold, 7 * px, 0.10, 1.0, 7.0 * px) * 0.9
    ink = np.maximum(ink, line((y - 0.045) * 1000, 6) * 0.9)
    seam = 0.5 + 0.40 + 0.01 * np.sin(y * 9)
    ink = np.maximum(ink, line((x - seam) * 1000, 5) * 0.8)
    s = blend(s, [0.42, 0.45, 0.51], np.clip(ndi.gaussian_filter(ink, 6 * px) * 1.3, 0, 1) * 0.35)
    rgb[r, c] = blend(s, INK * 0.6, ink)
    for off in (-0.012, 0.012):
        q = np.linspace(0, 1, 50)
        sew.stitches(np.stack([c.start + (0.90 + off + 0.01 * np.sin(q * 9)) * (c.stop - c.start), r.start + (1 - q) * (r.stop - r.start)], 1), 7 * px, 2.4 * px, False)
    # ---- the shark suit sleeve
    r, c = box_of(size, S["shark_suit"])
    x, y = within(size, S["shark_suit"])
    s = rings(x * 52, y * 60)
    tone = I.soft_steps(np.clip(noise(size, 24 * px, 231, (1.5, 1.0))[r, c], 0, 0.999), 5, 7.0)
    s = s * (0.62 + 0.66 * tone)[..., None]
    fold = M.SHIRT(0.015 + 0.445 * y, a[:x.shape[0], :x.shape[1]] if a.shape == x.shape else -np.pi + 2 * np.pi * x) * 1000 * (0.015 + 0.445 * y > 0.15)
    ink = creases(-fold, 8 * px, 0.10, 1.0, 9.0 * px) * 0.85
    s = blend(s, [0.13, 0.14, 0.165], (y < 0.05) * 1.0)
    ink = np.maximum(ink, line((y - 0.05) * 1000, 7) * 0.95)
    rgb[r, c] = blend(s, INK * 0.6, ink)
    # ---- old tyre
    r, c = box_of(size, S["tyre"])
    x, y = within(size, S["tyre"])
    v2 = y * 9.4 - 0.2
    lug = np.abs((x * 13 + 0.5 * (np.floor(v2) % 2) + (v2 % 1 - 0.5) * 0.45) % 1 - 0.5) * 2
    s = np.ones(x.shape + (3,)) * [0.125, 0.125, 0.14]
    top = step(0.20, 0.36, lug) * step(0.08, 0.18, v2 % 1) * step(0.80, 0.70, v2 % 1)
    s = blend(s, [0.31, 0.31, 0.335], top)
    s = blend(s, [0.50, 0.49, 0.50], top * step(0.58, 0.68, noise(size, 8 * px, 241, (2.0, 0.7))[r, c]) * 0.8)
    s = blend(s, [0.55, 0.47, 0.36], np.clip(noise(size, 15 * px, 242)[r, c] - 0.60, 0, 1) * 1.8)
    ink = np.maximum(line((lug - 0.20) * 10, 1.6), np.maximum(line((v2 % 1 - 0.09) * 10, 1.1), line((v2 % 1 - 0.80) * 10, 1.1))) * 0.9
    rgb[r, c] = blend(s, INK * 0.5, ink)
    for h in (0.22, 0.27, 0.72, 0.77):                                  # rope that ties it on
        yy = r.start + (1 - h) * (r.stop - r.start)
        sew.stitches(np.array([(c.start, yy), (c.stop, yy)]), 17 * px, 15 * px, False, 0.25)
    save(os.path.join(out, "assets", "textures", "arm_suit.webp"), sew.on(rgb))


if __name__ == "__main__":
    work, game, *jobs = sys.argv[1:]
    arm = M.Arm(K.Source(work, "a"))
    maps = hand_maps(work, arm)
    if not jobs or "skin" in jobs:
        arm_skin(arm, maps, game)
    if not jobs or "gear" in jobs:
        arm_gear(arm, maps, game)
    if not jobs or "suit" in jobs:
        arm_suit(arm, maps, game)
