"""Paints the skin of the two bodies and the clothes they start with.

Usage:  python paint_bodies.py <work folder> <game folder> [skin] [wear]
Everything is rolled off a tube, see make_bodies.py: the middle of each box is the front, and the edges meet at the back.
"""
import json
import os
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from scipy.spatial import cKDTree
import inkify as I
import make_bodies as MB
import make_people as M
import people_bake as B
import people_bones as PB
import people_kit as K
import paint_people as P
from paint_people import INK, Sewing, blend, creases, line, noise, save, step, within, box_of

SIZE = 2048


def bake(work, p):
    """The shape of a whole body, rolled out flat."""
    file = os.path.join(work, "body_%s_maps.npz" % p.name)
    if os.path.exists(file):
        return dict(np.load(file))
    d = np.load(os.path.join(work, p.name + "2.npz"))
    one = np.load(os.path.join(work, p.name + "1.npz"))
    v, n = K.to_game(d["v"]), K.to_game(d["n"])
    f = d["li"][d["start"][:, None] + np.arange(4)[None]]
    s = d["set"]
    m = B.smoother(f.ravel(), np.arange(len(f)) * 4, np.full(len(f), 4), len(v))
    near, mid = B.hollows(v, n, m, (6, 40))
    ao = one["ao"][cKDTree(K.to_game(one["v"])).query(v)[1]]
    middle = v[f].mean(1)
    k, x = p.k, 1
    h = lambda b: p.head(b + "R")
    spots = {
        "head": (np.isin(s, PB.HEAD) | (np.isin(s, [PB.CHEST]) & (middle[:, 1] > p.tall - 0.30)), MB.round_axis((0, p.tall - 0.29, -0.035), (0, p.tall + 0.012, -0.035), (0, 0, -1))),
        "torso": (np.isin(s, [PB.CHEST, PB.BELLY, PB.HIPS]), MB.round_axis((0, 0.80 * k, 0.0), (0, 1.52 * k, 0.0), (0, 0, -1))),
        "arm": (np.isin(s, [MB.R_UP, MB.R_FORE]), MB.round_bent([h("UpperArm"), h("Forearm"), h("Hand")], (0.9, 0.5, 0.2))),
        "hand": (np.isin(s, [10] + list(range(84, 104))), MB.round_axis(h("Hand"), p.tail("Middle3R"), (0.9, 0.5, 0.2))),
        "leg": (np.isin(s, [MB.R_THIGH, MB.R_SHIN]), MB.round_bent([h("Foot") - [0, 0.04, 0], h("Shin"), h("Thigh") + [0, 0.05, 0]], (0, 0, -1))),
        "foot": (np.isin(s, [13] + list(range(26, 46))), MB.round_axis(h("Foot") + [0, -0.02, 0.06], p.tail("ToesR"), (0, 1, 0))),
    }
    polys, face = [], []
    for name, (which, spot) in spots.items():
        i = np.where(which)[0]
        c = v[f[i]]
        a, up = spot(c.reshape(-1, 3))
        a, up = a.reshape(-1, 4), up.reshape(-1, 4)
        a = a[:, :1] + (a - a[:, :1] + np.pi) % (2 * np.pi) - np.pi
        l, b, r, t = MB.SKIN_BOX[name]
        out = np.linalg.norm(c.mean(1) - middle[i].mean(0) * [1, 0, 1] * 0, axis=1)
        axis_far = np.hypot(c[..., 0].mean(1), c[..., 2].mean(1) + 0.035) if name == "head" else out
        order = np.argsort(axis_far)                                     # what lies furthest out is drawn last
        for shift in (-2 * np.pi, 0, 2 * np.pi):
            q = np.stack([l + (r - l) * (0.5 + (a + shift) / (2 * np.pi)), b + (t - b) * up], -1)[order]
            ok = (q[..., 0].max(1) > l - 0.02) & (q[..., 0].min(1) < r + 0.02) & (q[..., 1].max(1) > b - 0.01) & (q[..., 1].min(1) < t + 0.01)
            q = np.clip(q[ok], [l - 0.018, b - 0.008], [r + 0.018, t + 0.008]) * [SIZE, -SIZE] + [0, SIZE]
            c2 = q.mean(1, keepdims=True)
            q = c2 + (q - c2) * 1.10
            polys += [[tuple(z) for z in y] for y in q.tolist()]
            face.append(i[order][ok])
    face = np.concatenate(face)
    maps = {}
    for title, a in (("near", near), ("mid", mid), ("ao", ao), ("px", v[:, 0]), ("py", v[:, 1]), ("pz", v[:, 2]), ("nx", n[:, 0]), ("ny", n[:, 1]), ("nz", n[:, 2])):
        maps[title] = B.picture(SIZE, polys, a[f].mean(1)[face])
    maps["set"] = B.picture(SIZE, polys, s[face], -1).astype(np.int16)
    inside = maps["set"] >= 0
    for key in maps:
        if key != "set":
            maps[key] = B.spread(ndi.gaussian_filter(B.spread(maps[key], inside), 0.8), inside)
    maps["inside"], maps["set"] = inside, B.spread(maps["set"], inside)
    np.savez(file, **maps)
    return maps


def face(p, maps):
    """What a face has besides its shape. Gives ink, warm spots and a painter for eyes and lips."""
    x, y, z = maps["px"], maps["py"], maps["pz"]
    s, inside = maps["set"], maps["inside"]
    front = (z < -0.05) & np.isin(s, PB.HEAD)
    man = p.name == "a"
    drawn, red = np.zeros(x.shape), np.zeros(x.shape)
    eyes = {}
    for side, number in ((1, 2), (-1, 3)):
        k = (s == number) & inside
        eyes[side] = (np.median(x[k]), np.median(y[k]))
    ex, ey = abs(eyes[1][0]) * 0.5 + abs(eyes[-1][0]) * 0.5, (eyes[1][1] + eyes[-1][1]) / 2
    # the line between the lips is where the front of the face dips in below the nose
    rows = np.arange(ey - 0.100, ey - 0.050, 0.0008)
    k = front & (np.abs(x) < 0.004)
    prof = np.array([z[k & (np.abs(y - r) < 0.0012)].min() if (k & (np.abs(y - r) < 0.0012)).any() else 0 for r in rows])
    dip = prof - ndi.gaussian_filter1d(prof, 9)
    mouth = rows[5:-5][np.argmax(dip[5:-5])]
    print("  %s: eyes at %.4f %.4f, mouth at %.4f" % (p.name, ex, ey, mouth))
    ax = np.abs(x)
    # brows: short strokes that lean outwards
    t = (ax - 0.010) / 0.040
    arch = ey + 0.0185 + 0.0045 * np.sin(np.clip(t, 0, 1) * 2.4) - 0.0045 * np.clip(t - 0.6, 0, 1)
    thick = (0.0042 if man else 0.0028) * np.clip(1.25 - t, 0.25, 1) * step(-0.05, 0.12, t) * step(1.05, 0.9, t)
    hairs = np.abs(((ax * 1000 * 0.8 - (y - arch) * 1000 * 0.75) % 1.6) / 1.6 - 0.5) * 2
    brow = step(1.15, 0.75, np.abs(y - arch) / np.maximum(thick, 1e-5)) * front * (thick > 1e-4)
    brow = brow * (0.62 + 0.38 * step(0.2, 0.6, hairs))
    drawn = np.maximum(drawn, brow * 0.95)
    # the mouth
    curve = mouth + 0.0016 * np.cos(np.clip(ax / 0.024, 0, 1) * 6.0) * (ax < 0.024) - 0.0010 * (ax / 0.024) ** 2
    drawn = np.maximum(drawn, line((y - curve) * 1000, 1.5 * np.clip(1.25 - ax / 0.026, 0, 1)) * front * (ax < 0.027) * 0.95)
    lips = step(1.12, 0.92, np.hypot(ax / 0.0245, (y - mouth + 0.0010) / (0.0098 if man else 0.0112))) * front
    drawn = np.maximum(drawn, line((y - mouth + 0.0170) * 1000, 1.0 * step(0.013, 0.006, ax)) * front * (ax < 0.012) * 0.55)
    # warm nose, cheeks and ears
    g = lambda cx, cy, w: np.exp(-((ax - cx) ** 2 + (y - cy) ** 2) / w ** 2) * front
    red = np.maximum(red, g(0.0, ey - 0.036, 0.013) * 0.9)
    red = np.maximum(red, g(0.040, ey - 0.032, 0.018) * 0.75)
    red = np.maximum(red, np.isin(s, [4, 5]) * 0.7)
    stubble = np.zeros(x.shape)
    if man:
        area = front & (y < mouth + 0.017) & (y > p.tall - 0.25) | (np.isin(s, PB.HEAD) & (y < ey - 0.03) & (z < 0) & (ax > 0.045) & (y > p.tall - 0.25))
        rng = np.random.default_rng(4)
        dots = (rng.random(x.shape) > 0.985).astype(float)
        stubble = np.clip(ndi.gaussian_filter(dots, 1.1) * 6, 0, 1) * area

    def paint(rgb):
        rgb = blend(rgb, [0.86, 0.50, 0.46] if man else [0.92, 0.44, 0.42], lips * (0.62 if man else 0.80))
        rgb = blend(rgb, [1.05, 0.86, 0.80], lips * step(0.0015, 0.0045, mouth - y) * step(0.010, 0.003, ax) * 0.5)
        rgb = blend(rgb, [0.45, 0.36, 0.33], stubble * 0.6)
        for side, number in ((1, 2), (-1, 3)):
            cx, cy = eyes[side]
            ball = ndi.gaussian_filter(((s == number) & inside).astype(np.float32), 1.5)
            on = step(0.35, 0.65, ball)
            dx, dy = (x - cx) * 1000, (y - cy) * 1000
            r = np.hypot(dx, dy * 1.02)
            rgb = blend(rgb, [1.13, 1.16, 1.16], on)
            iris = step(6.3, 5.7, r) * on
            rgb = blend(rgb, [0.33, 0.38, 0.36] if man else [0.40, 0.25, 0.16], iris)
            rgb = blend(rgb, [0.60, 0.72, 0.66] if man else [0.75, 0.48, 0.30], iris * step(0.5, -3.0, dy) * step(2.4, 3.4, r) * 0.8)
            rgb = blend(rgb, INK * 0.8, np.maximum(line(r - 5.9, 1.3), step(3.1, 2.5, r)) * on)
            rgb = blend(rgb, [1.5, 1.5, 1.45], step(1.5, 0.9, np.hypot(dx + 1.8, dy - 2.2)) * on)
            rgb = blend(rgb, [0.55, 0.50, 0.52], on * step(1.5, 5.5, dy) * 0.75)       # the lid throws a shadow
            rim = np.clip(ndi.gaussian_filter(on, 3.0) * (1 - ndi.gaussian_filter(on, 1.0)) * 4.2, 0, 1)
            rgb = blend(rgb, INK, np.clip(rim * np.where(dy > 0, 1.5, 0.65), 0, 1))
        return rgb
    return drawn, red, paint


def body_skin(work, game, p):
    maps = bake(work, p)
    drawn, red, painter = face(p, maps)
    n = maps
    limb = np.isin(maps["set"], [MB.R_SHIN, MB.R_THIGH])
    red = np.maximum(red, limb * np.exp(-((maps["py"] - p.head("ShinR")[1]) / 0.05) ** 2) * step(0.1, -0.5, n["nz"]) * 0.5)
    rgb = P.paint_skin(maps, drawn * 0.97, np.zeros_like(drawn), painter, np.clip(red, 0, 1), seed=7 if p.name == "a" else 9)
    save(os.path.join(game, "assets", "textures", "body_skin_%s.webp" % p.name), B.spread(rgb, maps["inside"]))


# ---------------------------------------------------------------- clothes

def cloth(size, box, seed, tint=(0.93, 0.94, 0.96), dark=(0.46, 0.45, 0.55), folds=1.0, weave=True, stretch=(3.0, 0.8)):
    """A piece of cloth with folds: gives the picture of the box, its ink, and where each spot is."""
    r, c = box_of(size, box)
    x, y = within(size, box)
    f = noise(size, 20, seed, stretch)[r, c]
    g = noise(size, 8, seed + 1, stretch)[r, c]
    deep = f * 0.7 + g * 0.3
    tone = I.soft_steps(np.clip(0.5 + (deep - 0.5) * 1.5 + 0.12, 0, 0.999), 5, 7.0)
    s = np.ones(x.shape + (3,)) * tint
    s = blend(s, dark, np.clip(0.72 - tone, 0, 1) * 1.1 * folds)
    s = blend(s, [1.12, 1.10, 1.06], np.clip(tone - 0.74, 0, 1) * 1.6 * folds)
    if weave:
        iy, ix = np.mgrid[0:x.shape[0], 0:x.shape[1]]
        s *= (0.965 + 0.05 * (0.5 + 0.25 * np.sin(ix * 1.25) + 0.25 * np.sin(iy * 1.25)))[..., None]
    ink = creases((0.5 - deep) * 6, 5.0, 0.10, 0.75, 6.0) * step(0.40, 0.55, noise(size, 24, seed + 2)[r, c]) * folds
    return s, ink, x, y, r, c


def body_wear(game):
    size = SIZE
    rgb = np.ones((size, size, 3)) * [0.8, 0.8, 0.8]
    sew = Sewing(size)
    WB = MB.WEAR_BOX

    def row(box, h):
        return (1 - (box[1] + (box[3] - box[1]) * h)) * size

    def col(box, u):
        return (box[0] + (box[2] - box[0]) * u) * size

    def put(r, c, s, ink):
        s = blend(s, [0.42, 0.40, 0.50], np.clip(ndi.gaussian_filter(ink, 5) * 1.2, 0, 1) * 0.45)
        rgb[r, c] = blend(s, INK * [1.1, 1.0, 1.3], np.clip(ink, 0, 1) * 0.92)

    def across(box, h, long=9, wide=2.6, ends=(0, 1)):
        yy = row(box, h)
        sew.stitches(np.array([(col(box, ends[0]), yy), (col(box, ends[1]), yy)]), long, wide, False)

    check = lambda a, b: np.maximum(line((a % 1 - 0.5) * 10, 1.5), line((b % 1 - 0.5) * 10, 1.5))
    # ---- shirt: u 0.5 is the front, y 0 to 1 is 0.80 to 1.52 of the way up
    box = WB["top"]
    s, ink, x, y, r, c = cloth(size, box, 21)
    s *= (1 - check(x * 40, y * 30) * 0.15)[..., None]
    plank = np.abs(x - 0.5) < 0.018
    s = blend(s, [1.08, 1.07, 1.05], plank * 0.45)
    ink = np.maximum(ink * (1 - plank * 0.7), np.maximum(line((np.abs(x - 0.5) - 0.019) * 1000, 2.6), line(np.abs(x - 0.5) * 1000, 0.0)) * 0.9)
    collar = 0.915 - 0.10 * np.exp(-((x - 0.5) / 0.055) ** 2)           # an open collar
    s = blend(s, [1.08, 1.07, 1.05], step(-0.002, 0.004, y - collar) * 0.4)
    ink = np.maximum(ink, line((y - collar) * 1000, 6.0) * 0.95)
    for u in (0.36, 0.64):                                               # two pockets with flaps
        px, py = np.abs(x - u) / 0.052, (y - 0.70) / 0.075
        edge = np.maximum(px, np.abs(py))
        ink = np.maximum(ink, line((edge - 1) * 60, 2.4) * 0.9)
        ink = np.maximum(ink, line((py - 0.45 + 0.25 * (1 - px)) * 60, 2.6) * (px < 1) * 0.9)
        s = blend(s, [1.07, 1.06, 1.04], (edge < 1) * 0.35)
    ink = np.maximum(ink, line((y - 0.868) * 1000, 2.6) * (np.abs(x - 0.5) > 0.24) * 0.8)            # the yoke at the back
    s = blend(s, [0.40, 0.38, 0.48], step(0.16, 0.08, y) * 0.35)
    for u in (0.25, 0.75):                                               # under the arms
        s = blend(s, [0.40, 0.38, 0.48], np.exp(-((x - u) / 0.05) ** 2 - ((y - 0.72) / 0.13) ** 2) * 0.6)
    put(r, c, s, ink)
    for h in (0.12, 0.205):
        across(box, h)
    for h in np.arange(0.18, 0.86, 0.115):                               # buttons
        q = np.array([col(box, 0.5), row(box, h)])
        yy, xx = np.mgrid[int(q[1]) - 14:int(q[1]) + 14, int(q[0]) - 14:int(q[0]) + 14]
        far = np.hypot(xx - q[0], yy - q[1])
        spot = rgb[yy[0, 0]:yy[-1, 0] + 1, xx[0, 0]:xx[0, -1] + 1]
        spot[:] = blend(blend(spot, INK, step(10.5, 9.5, far)), [1.0, 0.96, 0.86], step(7.5, 6.5, far))
    # ---- sleeves: y 0 is the shoulder and 1 the wrist
    box = WB["sleeve"]
    s, ink, x, y, r, c = cloth(size, box, 31, stretch=(2.6, 0.8))
    s *= (1 - check(x * 14, y * 22) * 0.16)[..., None]
    for at in (0.625, 0.715):
        ink = np.maximum(ink, line((y - at) * 1000, 6.5) * 0.95)
    s = blend(s, [1.07, 1.06, 1.04], (np.abs(y - 0.67) < 0.044) * 0.4)
    s = blend(s, [0.38, 0.36, 0.46], step(0.60, 0.625, y) * (y < 0.625) * 0.8 + step(0.10, 0.02, y) * 0.4)
    put(r, c, s, ink)
    across(box, 0.645)
    across(box, 0.70)
    # ---- trouser legs and shorts: y 0 is the ankle and 1 the hip, u 0.5 the front
    box = WB["legs"]
    s, ink, x, y, r, c = cloth(size, box, 41, (0.95, 0.94, 0.92), (0.46, 0.44, 0.44), stretch=(2.4, 1.0))
    knee = np.exp(-((y - 0.50) / 0.075) ** 2 - ((x - 0.5) / 0.16) ** 2)
    s = blend(s, [1.13, 1.12, 1.08], knee * 0.45)
    patch = np.maximum(np.abs(x - 0.52) / 0.10, np.abs(y - 0.53) / 0.055)
    s = blend(s, [0.80, 0.78, 0.74], (patch < 1) * 0.6)
    ink = np.maximum(ink * (1 - (patch < 1) * 0.6), line((patch - 1) * 50, 2.4) * 0.9)
    for u in (0.24, 0.76):                                               # the seams down the sides
        ink = np.maximum(ink, line((x - u) * 1000, 2.2) * 0.8)
    s = blend(s, [0.42, 0.40, 0.42], step(0.10, 0.0, y) * 0.5 + step(0.93, 1.0, y) * 0.3)
    ink = np.maximum(ink, np.maximum(line((y - 0.585) * 1000, 3.0), line((y - 0.10) * 1000, 3.0)) * 0.75)
    put(r, c, s, ink)
    for h in (0.075, 0.60, 0.61):
        across(box, h)
    for u in (0.225, 0.255, 0.745, 0.775):
        xx = col(box, u)
        sew.stitches(np.array([(xx, row(box, 0.02)), (xx, row(box, 0.98))]), 9, 2.2, False)
    q = np.array([(col(box, u), row(box, h)) for u, h in ((0.43, 0.48), (0.61, 0.48), (0.61, 0.58), (0.43, 0.58))])
    sew.stitches(q, 9, 2.6)
    # ---- the seat of the trousers, with a belt
    box = WB["seat"]
    s, ink, x, y, r, c = cloth(size, box, 47, (0.95, 0.94, 0.92), (0.46, 0.44, 0.44), stretch=(2.0, 1.0))
    ink = np.maximum(ink * 0.7, line((x - 0.5) * 1000, 5) * (y < 0.72) * 0.9)
    belt = step(0.745, 0.76, y)
    s = blend(s, [0.33, 0.27, 0.24], belt)
    ink = np.maximum(ink * (1 - belt), line((y - 0.75) * 100, 3.0) * 0.95)
    for u in (0.12, 0.30, 0.70, 0.88):
        s = blend(s, [0.92, 0.91, 0.89], (np.abs(x - u) < 0.012) * (y > 0.70))
        ink = np.maximum(ink, line((np.abs(x - u) - 0.013) * 1000, 4) * (y > 0.70) * 0.9)
    buckle = np.maximum(np.abs(x - 0.5) / 0.035, np.abs(y - 0.87) / 0.12)
    s = blend(s, [1.05, 0.92, 0.62], (buckle < 1) * (buckle > 0.55) * 1.0)
    ink = np.maximum(ink, line((buckle - 1) * 20, 3) * 0.9)
    put(r, c, s, ink)
    # ---- boots: u 0.5 is the top of the foot, 0 and 1 the sole. y 0 is the heel
    box = WB["boot"]
    s, ink, x, y, r, c = cloth(size, box, 51, (0.90, 0.86, 0.82), (0.42, 0.37, 0.35), 0.9, False, (1.6, 1.2))
    sole = step(0.30, 0.32, np.abs(x - 0.5))
    s = blend(s, [0.22, 0.20, 0.20], sole)
    ink = np.maximum(ink * (1 - sole), line((np.abs(x - 0.5) - 0.31) * 100, 1.4) * 0.95)
    ink = np.maximum(ink, line((y - 0.74 - 0.02 * np.cos((x - 0.5) * 9)) * 100, 1.6) * (1 - sole) * 0.9)
    tongue = np.abs(x - 0.5) / (0.060 + 0.02 * (0.7 - y))
    s = blend(s, [0.62, 0.58, 0.55], (tongue < 1) * (y < 0.70) * 0.8)
    ink = np.maximum(ink, line((tongue - 1) * 20, 2.4) * (y < 0.72) * 0.9)
    put(r, c, s, ink)
    for k, h in enumerate(np.arange(0.06, 0.70, 0.085)):                 # laces
        a, b = (0.425, 0.575) if k % 2 else (0.575, 0.425)
        sew.stitches(np.array([(col(box, a), row(box, h)), (col(box, b), row(box, h + 0.06))]), 200, 8, False, 0)
    # ---- gloves
    box = WB["glove"]
    s, ink, x, y, r, c = cloth(size, box, 61, (0.92, 0.89, 0.85), (0.48, 0.42, 0.40), 0.9, False, (1.6, 1.0))
    for u in (0.30, 0.70):
        ink = np.maximum(ink, line((x - u) * 100, 1.6) * 0.8)
    s = blend(s, [1.1, 1.08, 1.04], (np.abs(y - 0.50) < 0.06) * (np.abs(x - 0.5) < 0.18) * 0.5)
    ink = np.maximum(ink, line((y - 0.44) * 100, 2.0) * (np.abs(x - 0.5) < 0.18) * 0.8)
    put(r, c, s, ink)
    # ---- hair: locks that run down
    box = WB["hair"]
    r, c = box_of(size, box)
    x, y = within(size, box)
    lock = noise(size, 5, 71, (0.55, 7.0))[r, c]
    big = noise(size, 14, 72, (0.7, 4.0))[r, c]
    s = np.ones(x.shape + (3,)) * [0.95, 0.93, 0.92]
    s = blend(s, [0.45, 0.42, 0.45], np.clip(0.62 - I.soft_steps(np.clip(big, 0, 0.999), 4, 7.0), 0, 1) * 1.3)
    s = blend(s, [1.6, 1.5, 1.35], step(0.60, 0.72, lock) * 0.55)
    ink = creases((0.5 - lock) * 6, 2.6, 0.12, 0.7, 4.5)
    rgb[r, c] = blend(s, INK * 0.9, ink * 0.85)
    # ---- a palm leaf hat: y 1 is the middle of the crown, and the leaf runs out to the edge
    box = WB["straw"]
    r, c = box_of(size, box)
    x, y = within(size, box)
    s = np.ones(x.shape + (3,)) * [0.86, 0.72, 0.42]
    strip = np.abs((x * 44) % 1 - 0.5) * 2
    ring = np.abs((y * 15 + 0.5 * (np.floor(x * 44) % 2)) % 1 - 0.5) * 2
    s = blend(s, [1.0, 0.90, 0.60], step(0.35, 0.8, strip) * step(0.25, 0.7, ring) * 0.8)
    s = blend(s, [0.55, 0.40, 0.20], np.clip(0.55 - noise(size, 12, 81)[r, c], 0, 1) * 1.6)
    band = (y > 0.46) & (y < 0.54)
    s = blend(s, [0.62, 0.24, 0.16], band * 1.0)
    ink = np.maximum(np.maximum(line((strip - 0.05) * 10, 1.6), line((ring - 0.05) * 10, 1.8)) * 0.75 * ~band, np.maximum(line((y - 0.46) * 100, 0.9), line((y - 0.54) * 100, 0.9)))
    rgb[r, c] = blend(s, INK, ink * 0.9)
    # ---- the cap
    box = WB["cap"]
    s, ink, x, y, r, c = cloth(size, box, 91, (0.96, 0.95, 0.94), (0.48, 0.46, 0.5), 0.7)
    panel = np.abs((x * 6) % 1 - 0.5) * 2
    ink = np.maximum(ink * 0.5, line((panel - 0.02) * 10, 0.5) * (y > 0.52) * 0.9)
    ink = np.maximum(ink, line((y - 0.50) * 100, 1.4) * 0.95)
    s = blend(s, [0.55, 0.53, 0.55], step(0.50, 0.44, y) * 0.35)
    badge = np.maximum(np.abs(x - 0.5) / 0.055, np.abs(y - 0.63) / 0.085)
    s = blend(s, [1.25, 1.18, 0.98], (badge < 1) * 1.0)
    ink = np.maximum(ink * (badge > 1), line((badge - 1) * 20, 2.4) * 0.95)
    ink = np.maximum(ink, line((y - 0.61 - 0.018 * np.sin((x - 0.5) * 180)) * 100, 1.8) * (badge < 0.8) * 0.9)
    put(r, c, s, ink)
    for h in (0.12, 0.22, 0.32):
        across(box, h, 8, 2.2)
    # ---- the singlet
    box = WB["vest"]
    s, ink, x, y, r, c = cloth(size, box, 95, (0.93, 0.90, 0.83), (0.60, 0.55, 0.50), 0.9)
    s = blend(s, [0.72, 0.62, 0.48], np.clip(noise(size, 30, 96)[r, c] - 0.55, 0, 1) * 1.0)
    rib = np.abs((x * 90) % 1 - 0.5) * 2
    s *= (0.95 + 0.06 * step(0.2, 0.6, rib))[..., None]
    put(r, c, s, ink * 0.8)
    save(os.path.join(game, "assets", "textures", "body_wear.webp"), sew.on(rgb))


def body_gear(game):
    """Everything they do not wear from the start, in its own colours."""
    size = SIZE
    rgb = np.ones((size, size, 3)) * [0.3, 0.3, 0.3]
    sew = Sewing(size)
    G = MB.GEAR_BOX
    row = lambda box, h: (1 - (box[1] + (box[3] - box[1]) * h)) * size
    col = lambda box, u: (box[0] + (box[2] - box[0]) * u) * size

    def put(r, c, s, ink, warm=(0.2, 0.18, 0.24)):
        s = blend(s, warm, np.clip(ndi.gaussian_filter(ink, 5) * 1.2, 0, 1) * 0.45)
        rgb[r, c] = blend(s, INK * [0.8, 0.8, 0.9], np.clip(ink, 0, 1) * 0.92)

    def rubber(box, seed, tint=(0.155, 0.165, 0.19), light=(0.34, 0.37, 0.42)):
        s, ink, x, y, r, c = cloth(size, box, seed, tint, (0.07, 0.07, 0.09), 0.9, False, (2.2, 0.9))
        shine = step(0.60, 0.72, noise(size, 9, seed + 5, (2.6, 0.7))[r, c])
        return blend(s, light, shine * 0.55), ink, x, y, r, c

    def mesh_steel(x, y, r, c, across, up):
        """Rings of steel, linked in rows."""
        v = y * up
        u = x * across + 0.5 * (np.floor(v) % 2)
        far = np.hypot((u % 1 - 0.5) * 1.05, (v % 1 - 0.5) * 1.0)
        s = np.ones(x.shape + (3,)) * [0.20, 0.215, 0.24]
        s = blend(s, [0.66, 0.70, 0.75], 1 - step(0.07, 0.16, np.abs(far - 0.36)))
        s = blend(s, [0.97, 0.99, 1.0], (1 - step(0.03, 0.11, np.abs(far - 0.36))) * step(-0.05, 0.3, (v % 1 - 0.5) - (u % 1 - 0.5) * 0.6) * 0.9)
        tone = I.soft_steps(np.clip(noise(size, 24, 131, (1.6, 1.0))[r, c], 0, 0.999), 4, 7.0)
        return s * (0.62 + 0.62 * tone)[..., None]

    teal, orange = np.array([0.10, 0.52, 0.56]), np.array([0.96, 0.43, 0.13])
    # ---- wetsuit
    box = G["suit"]
    s, ink, x, y, r, c = rubber(box, 111)
    a = np.abs(x - 0.5)
    panel = step(0.0, 0.006, (0.155 + 0.05 * np.cos((y - 0.62) * 6)) - a) * (y > 0.66)
    stripe = np.abs(a - (0.155 + 0.05 * np.cos((y - 0.62) * 6))) < 0.012
    side = (np.abs(a - 0.25) < 0.045) * (y < 0.66)
    s = blend(s, teal, np.clip(side + panel * 0.0, 0, 1) * 0.92)
    s = blend(s, orange, stripe * (y > 0.66) * 0.95)
    ink = np.maximum(ink, np.maximum(line((np.abs(a - 0.25) - 0.045) * 1000, 3.0) * (y < 0.66), line((y - 0.66) * 1000, 3.0)) * 0.9)
    ink = np.maximum(ink, line((np.abs(a - (0.155 + 0.05 * np.cos((y - 0.62) * 6))) - 0.012) * 1000, 2.4) * (y > 0.66) * 0.9)
    zip_ = np.abs(x - 0.5) < 0.006
    s = blend(s, [0.75, 0.77, 0.80], zip_ * (y > 0.62) * (np.sin(y * 900) > 0))
    ink = np.maximum(ink, line((np.abs(x - 0.5) - 0.008) * 1000, 2.2) * (y > 0.62) * 0.9)
    put(r, c, s, ink)
    for name, knee in (("suit_arm", 0.52), ("suit_leg", 0.50)):
        box = G[name]
        s, ink, x, y, r, c = rubber(box, 115 if name == "suit_arm" else 118)
        band = np.abs(x - 0.5) < 0.045 if name == "suit_arm" else np.abs(np.abs(x - 0.5) - 0.25) < 0.035
        s = blend(s, orange if name == "suit_arm" else teal, band * 0.94)
        edge = np.abs(x - 0.5) - 0.045 if name == "suit_arm" else np.abs(np.abs(x - 0.5) - 0.25) - 0.035
        ink = np.maximum(ink, line(edge * 1000, 6.0) * 0.9)
        pad = np.maximum(np.abs(((x + 0.5) % 1 if name == "suit_arm" else x) - 0.5) / 0.16, np.abs(y - knee) / 0.10)
        s = blend(s, [0.23, 0.24, 0.27], (pad < 1) * (0.5 + 0.5 * (np.abs((y * 60) % 1 - 0.5) > 0.2)))
        ink = np.maximum(ink, line((pad - 1) * 30, 2.6) * 0.9)
        put(r, c, s, ink)
    # ---- shark suit
    box = G["steel"]
    r, c = box_of(size, box)
    x, y = within(size, box)
    s = mesh_steel(x, y, r, c, 34, 54)
    ink = np.maximum(line((np.abs(x - 0.5) - 0.012) * 1000, 6) * 0.9, line((y - 0.05) * 1000, 6) * 0.8)
    s = blend(s, [0.13, 0.14, 0.17], np.clip((np.abs(x - 0.5) < 0.012) + (y < 0.05), 0, 1))
    put(r, c, s, ink)
    # ---- life jacket
    box = G["jacket"]
    s, ink, x, y, r, c = cloth(size, box, 121, (0.97, 0.44, 0.13), (0.62, 0.20, 0.07), 0.9, True, (1.6, 0.9))
    for h in (0.40, 0.56, 0.72):
        ink = np.maximum(ink, line((y - h) * 1000, 5.0) * 0.9)
    ink = np.maximum(ink, line((x - 0.5) * 1000, 4.0) * 0.95)
    for h in (0.47, 0.64):
        strap = np.abs(y - h) < 0.018
        s = blend(s, [0.13, 0.13, 0.16], strap)
        clip = (np.abs(x - 0.5) < 0.035) & (np.abs(y - h) < 0.026)
        s = blend(s, [0.30, 0.31, 0.35], clip)
        ink = np.maximum(ink, line((np.maximum(np.abs(x - 0.5) / 0.035, np.abs(y - h) / 0.026) - 1) * 20, 2.6) * 0.9)
    for u in (0.36, 0.64):
        tape = np.maximum(np.abs(x - u) / 0.05, np.abs(y - 0.775) / 0.016) < 1
        s = blend(s, [0.92, 0.95, 0.96], tape)
    put(r, c, s, ink)
    # ---- old tyres, cut in strips and tied together with rope
    box = G["tyre"]
    r, c = box_of(size, box)
    x, y = within(size, box)
    s = np.ones(x.shape + (3,)) * [0.17, 0.17, 0.185]
    v = y * 16
    lug = np.abs((x * 22 + 0.5 * (np.floor(v) % 2) + (v % 1 - 0.5) * 0.5) % 1 - 0.5) * 2
    s = blend(s, [0.33, 0.33, 0.35], step(0.25, 0.5, lug) * step(0.12, 0.25, v % 1) * step(0.92, 0.8, v % 1) * 0.95)
    s = blend(s, [0.52, 0.48, 0.42], np.clip(noise(size, 10, 141, (2, 0.8))[r, c] - 0.58, 0, 1) * 1.8)
    ink = np.maximum(line((lug - 0.22) * 10, 1.6), line(((v + 0.5) % 1 - 0.5) * 10, 1.8)) * 0.85
    put(r, c, s, ink)
    for u in (0.20, 0.36, 0.64, 0.80):
        sew.stitches(np.array([(col(box, u), row(box, 0.02)), (col(box, u), row(box, 0.98))]), 16, 9, False, 0.8)
    # ---- backpack: u 0.5 is the back of it
    box = G["pack"]
    s, ink, x, y, r, c = cloth(size, box, 151, (0.42, 0.46, 0.30), (0.20, 0.22, 0.15), 1.0, True, (1.4, 1.0))
    lid = y > 0.765
    s = blend(s, [0.50, 0.53, 0.35], lid * 0.8)
    ink = np.maximum(ink, line((y - 0.765) * 1000, 7) * 0.95)
    pocket = np.maximum(np.abs(x - 0.5) / 0.13, np.abs(y - 0.34) / 0.20)
    s = blend(s, [0.48, 0.52, 0.34], (pocket < 1) * 0.8)
    ink = np.maximum(ink, np.maximum(line((pocket - 1) * 30, 2.6), line((y - 0.44) * 1000, 5) * (pocket < 1)) * 0.92)
    for u in (0.41, 0.59):
        strap = np.abs(x - u) < 0.014
        s = blend(s, [0.55, 0.38, 0.22], strap)
        ink = np.maximum(ink, line((np.abs(x - u) - 0.015) * 1000, 4) * 0.9)
        buckle = np.maximum(np.abs(x - u) / 0.024, np.abs(y - 0.66) / 0.030)
        s = blend(s, [0.86, 0.74, 0.44], (buckle < 1) * (buckle > 0.5))
        ink = np.maximum(ink, line((buckle - 1) * 20, 3) * 0.9)
    put(r, c, s, ink)
    # ---- small things
    for name, tint in (("mask", (0.96, 0.62, 0.12)), ("strap", (0.12, 0.125, 0.15)), ("bag_strap", (0.50, 0.36, 0.22))):
        box = G[name]
        s, ink, x, y, r, c = cloth(size, box, 161, tint, np.array(tint) * 0.45, 0.6, False, (2.0, 1.0))
        if name == "mask":
            s = blend(s, [0.11, 0.115, 0.14], (y < 0.42) * 1.0)
            ink = np.maximum(ink, line((y - 0.42) * 100, 3.0) * 0.95)
            s = blend(s, [1.0, 0.86, 0.50], line((y - 0.66) * 100, 9) * step(0.45, 0.6, noise(size, 12, 162, (3, 0.5))[r, c]) * 0.8)
        else:
            ink = np.maximum(ink, np.maximum(line((y - 0.12) * 100, 5), line((y - 0.88) * 100, 5)) * 0.8)
        put(r, c, s, ink)
    box = G["glass"]
    r, c = box_of(size, box)
    x, y = within(size, box)
    s = np.ones(x.shape + (3,)) * [0.10, 0.26, 0.32]
    s = blend(s, [0.35, 0.62, 0.68], step(0.3, 1.0, y) * 0.8)
    s = blend(s, [0.90, 0.97, 0.97], np.maximum(line((x + y * 0.5 - 0.55) * 10, 1.5), line((x + y * 0.5 - 0.82) * 10, 0.6)) * 0.85)
    rgb[r, c] = s
    # ---- the welder's helmet
    box = G["helmet"]
    s, ink, x, y, r, c = cloth(size, box, 171, (0.30, 0.32, 0.35), (0.13, 0.14, 0.17), 0.8, False, (1.0, 1.4))
    s = blend(s, [0.62, 0.36, 0.20], np.clip(noise(size, 9, 173)[r, c] - 0.60, 0, 1) * 2.4)
    s = blend(s, [0.62, 0.66, 0.70], step(0.62, 0.74, noise(size, 7, 174, (0.5, 3.0))[r, c]) * 0.5)
    glass = np.maximum(np.abs(x - 0.5) / 0.105, np.abs(y - 0.56) / 0.075)
    s = blend(s, [0.20, 0.21, 0.24], glass < 1.35)
    s = blend(s, [0.05, 0.16, 0.12], glass < 1.0)
    s = blend(s, [0.35, 0.70, 0.50], (glass < 0.92) * line((x * 2 + y - 1.50) * 10, 1.1) * 0.8)
    ink = np.maximum(ink * (glass > 1.35), np.maximum(line((glass - 1) * 20, 2.4), line((glass - 1.35) * 20, 2.6)) * 0.95)
    for u in (0.36, 0.64):
        for h in (0.44, 0.68):
            far = np.hypot((x - u) * 26, (y - h) * 24)
            s = blend(s, [0.75, 0.77, 0.8], step(0.42, 0.34, far))
            ink = np.maximum(ink, line((far - 0.42) * 10, 1.6) * 0.9)
    # a grin of teeth, painted on by whoever had it before
    tooth = np.abs((x * 34) % 1 - 0.5) * 2
    grin = (np.abs(x - 0.5) < 0.12) & (np.abs(y - 0.30 - 3.0 * (x - 0.5) ** 2) < 0.050 - 0.028 * (np.abs(x - 0.5) / 0.12))
    s = blend(s, [0.93, 0.90, 0.80], grin * 0.95)
    ink = np.maximum(ink * ~grin, np.maximum(line((tooth - 0.02) * 10, 1.4), line((y - 0.30 - 3.0 * (x - 0.5) ** 2) * 100, 0.9)) * grin * 0.95)
    put(r, c, s, ink)
    # ---- flippers
    box = G["fin"]
    s, ink, x, y, r, c = rubber(box, 181, (0.90, 0.72, 0.10), (1.0, 0.93, 0.50))
    for u in (0.32, 0.40, 0.50, 0.60, 0.68):
        ink = np.maximum(ink, line((x - u) * 100, 0.9) * (y > 0.15) * 0.9)
    s = blend(s, [0.12, 0.125, 0.15], (y < 0.13) + (np.abs(x - 0.5) > 0.30) * 0.85)
    put(r, c, s, ink, (0.45, 0.30, 0.05))
    # ---- mesh gloves: steel on the back, rubber on the palm
    box = G["mitt"]
    r, c = box_of(size, box)
    x, y = within(size, box)
    s = mesh_steel(x, y, r, c, 26, 34)
    palm = step(0.27, 0.30, np.abs(x - 0.5))
    s = blend(s, [0.14, 0.15, 0.18], palm)
    ink = line((np.abs(x - 0.5) - 0.285) * 100, 1.8) * 0.9
    put(r, c, s, ink)
    save(os.path.join(game, "assets", "textures", "body_gear.webp"), sew.on(rgb))


if __name__ == "__main__":
    work, game, *jobs = sys.argv[1:]
    if not jobs or "gear" in jobs:
        body_gear(game)
    if not jobs or "skin" in jobs:
        for name in "ab":
            body_skin(work, game, MB.Person(work, name))
    if not jobs or "wear" in jobs:
        body_wear(game)
