"""Shapes the Reef garden out of solid noise and decides where everything under water goes.

Writes the rock as meshes (reef_garden_1 and so on), the ground under it for the physics (reef_garden_ground),
and one JSON file for each place, which workshop/build/reef.gd reads.

Usage:  BLENDER=<program> python plant_reef.py <models folder> <workshop folder> [garden] [home] [bed]
"""
import json
import math
import os
import subprocess
import sys
import tempfile
import numpy as np
from scipy import ndimage as ndi
from reef_kit import Piece, blend, carve, flat3, lumps, mix, noise, ramp, rgb, skin, smooth, spread, unit, upright

FLOOR = -11.0
STEP = 0.42                 # metres between points of the rock
HALF = 25.2                 # half the width of the garden's block
GULLIES = ((-135.0, 3.3), (62.0, 2.8), (-28.0, 2.6))     # which way each runs, in degrees from +x towards +z, and how wide
BOWL = -6.9                 # height of the sand in the middle
ARCH = (-135.0, 12.4)       # over the gully that points at home
CAVE = (112.0, 16.5)        # under the overhang
# x, z, how wide, how high its top is
BOMMIES = ((-20.0, 3.5, 2.5, -4.2), (-16.5, 15.0, 2.9, -3.4), (3.0, -20.5, 2.6, -3.9), (18.0, -13.5, 2.2, -5.2), (-8.5, -21.0, 1.9, -6.0), (9.5, 21.0, 2.3, -5.0),
           (1.4, 2.6, 1.8, -4.3), (-22.0, -8.5, 1.6, -7.4), (21.5, 8.0, 1.8, -6.6))


def turned(x, z, degrees):
    """Along and across a line that leaves the middle at this angle."""
    a = math.radians(degrees)
    return x * math.cos(a) + z * math.sin(a), -x * math.sin(a) + z * math.cos(a)


def gully_bed(along):
    return BOWL + (FLOOR - BOWL) * ramp(5.0, 19.0, along)


def across_gully(x, z, deg):
    along, across = turned(x, z, deg)
    return along, across + np.sin(along * 0.42 + deg) * 1.1


def land(x, z):
    """Height of the reef without caves: a ring of coral round a bowl of sand, cut by three gullies."""
    a, r = np.arctan2(z, x), np.hypot(x, z)
    wob = (lumps(flat3(x / 7 + 3, z / 7 + 8), 3, 2) - 0.5)
    r = r + wob * 5.0
    ca, sa = np.cos(a), np.sin(a)
    crest = -2.6 + 1.15 * np.cos(a - math.radians(-100)) + (lumps(flat3(ca * 2.2 + 9, sa * 2.2 + 4), 2, 5) - 0.5) * 2.6
    outer = 10.6 + 1.6 * np.cos(2 * a + 0.6)
    steep = 1.0 + 0.35 * np.sin(3 * a + 1.0)
    drop = np.clip((r - outer) / (9.0 * steep), 0, 1)
    fall = drop ** 0.85 + 0.055 * np.sin(drop * 14.0) * (1 - drop)          # ledges on the way down
    h = crest + (FLOOR - 0.4 - crest) * fall
    inner = np.clip((9.6 - r) / 3.6, 0, 1)
    h = h + (BOWL - 0.2 - h) * ramp(0, 1, inner)
    for deg, wide in GULLIES:
        along, across = across_gully(x, z, deg)
        wall = gully_bed(along) - 0.15 + np.clip(np.abs(across) - wide * 0.5, 0, None) * 2.6
        h = np.where(along > 3.0, np.minimum(h, wall), h)
    return h


def field():
    n = int(2 * HALF / STEP) + 1
    ny = int((FLOOR * -1 + 1.4) / STEP) + 2
    low = np.array([-HALF, FLOOR - 0.9, -HALF])
    x, y, z = np.meshgrid(low[0] + np.arange(n) * STEP, low[1] + np.arange(ny) * STEP, low[2] + np.arange(n) * STEP, indexing="ij")
    p = np.stack([x, y, z], -1)
    h = land(x[:, 0, :], z[:, 0, :])[:, None, :]
    slope = np.hypot(*np.gradient(h[:, 0, :], STEP))[:, None, :]
    d = (y - h) / np.sqrt(1 + np.minimum(slope, 3.0) ** 2)
    # bommies: pillars that are wider at the top than at the foot
    for bx, bz, wide, top in BOMMIES:
        q = np.hypot(x - bx, z - bz)
        e = np.clip((y - FLOOR) / (top - FLOOR), 0, 1.2)
        fat = wide * (0.66 + 0.42 * ramp(0.25, 0.80, e))
        pill = np.maximum(q - fat, y - (top - 0.55 * (q / wide) ** 2))
        d = blend(d, pill, 0.9)
    # the arch
    along, across = turned(x, z, ARCH[0])
    span = np.hypot((along - ARCH[1]) / 1.9, (y + 3.1 - 0.7 * np.cos(np.clip(across / 4.4, -1, 1) * math.pi / 2)) / 1.0) - 1.0
    span = np.maximum(span, (np.abs(across) - 5.2) / 1.5)
    d = blend(d, span * 1.05, 0.8)
    # a shelf that sticks out, and the hollow under it
    along, across = turned(x, z, CAVE[0])
    shelf = np.maximum(np.maximum(np.abs(across + 0.3 * np.sin(along)) - 5.0 + 0.16 * (along - 14.0).clip(0), np.abs(y + 5.9 - 0.10 * (along - 16)) - 0.95), along - 19.4)
    shelf = np.maximum(shelf, 10.0 - along)
    d = blend(d, shelf, 1.0)
    hollow = np.sqrt(((along - 16.2) / 5.6) ** 2 + ((y + 8.9) / 1.95) ** 2 + (across / 3.1) ** 2) - 1.0
    d = carve(d, hollow * 1.9, 0.6)
    # knobs, pits and ledges. The sand stays smooth
    sandy = (1 - ramp(5.0, 6.6, np.hypot(x, z))) * (1 - ramp(0.25, 0.9, y - BOWL))
    for deg, wide in GULLIES:
        al, ac = across_gully(x, z, deg)
        sandy = np.maximum(sandy, (1 - ramp(wide * 0.32, wide * 0.62, np.abs(ac))) * (al > 3.0) * (1 - ramp(0.4, 1.6, y - gully_bed(al))))
    rough = 1 - sandy
    d = d + rough * ((lumps(p / 2.6 + 5, 2, 31) - 0.5) * 1.5 + (lumps(p / 1.05 + 2, 2, 47) - 0.5) * 0.75)
    d = d + rough * 0.16 * np.sin(y * 5.2 + 3 * lumps(p / 4.0, 2, 9))
    # nothing pokes out of the water, and the rim fades into the sea bed
    d = np.maximum(d, y + 1.15)
    d = blend(d, y - (FLOOR - 0.35), 0.25)
    return d, low


def look_up(F, low, p):
    return ndi.map_coordinates(F, ((np.asarray(p) - low) / STEP).T, order=1, mode="nearest")


def ground_under(F, low):
    """The lowest place you could stand in every column: under the arch and the shelf, not on top of them."""
    solid = F < 0
    n, ny, m = F.shape
    need = int(math.ceil(1.9 / STEP))
    out = np.full((n, m), FLOOR - 0.5)
    done = np.zeros((n, m), bool)
    for j in range(1, ny):
        open_ = ~solid[:, j:min(ny, j + need), :].any(1) & solid[:, j - 1, :] & ~done
        a, b = F[:, j - 1, :], F[:, j, :]
        t = a / np.where(np.abs(a - b) > 1e-6, a - b, 1)
        out = np.where(open_, low[1] + (j - 1 + t) * STEP, out)
        done |= open_
    return out


# ---------------------------------------------------------------- planting

TINTS = {
    "staghorn_a": ("#f0bc50", "#8cbcf8", "#cf96f0", "#f6dc90", "#a8dc86", "#f0bc50"), "staghorn_b": ("#86b6ff", "#f2c66a", "#d9a2f6", "#ffe0a8"),
    "bush_coral": ("#ff72ae", "#ff9cc4", "#c388f4", "#ffc890", "#ff72ae"), "table_coral": ("#e6bf86", "#a8cc94", "#c6a8e6", "#e8a98c"),
    "brain_coral": ("#e6c64e", "#aad266", "#eea678", "#d4aee4"), "plate_coral": ("#dfb4f8", "#fccc7c", "#9adcbc", "#ffa796"),
    "tube_sponge": ("#bb74ee", "#ffd238", "#66a0ff", "#ff8c44"), "barrel_sponge": ("#e8966c", "#cc6a5a", "#b98ad0"),
    "carnation_coral": ("#ff4474", "#ff8444", "#cc48fc", "#ffa4d8", "#ffd64c"), "leather_coral": ("#faeab4", "#dce29c", "#f4ccac"),
    "anemone": ("#e48cf4", "#86ecbc", "#ffba6c", "#fa7898"), "clam": ("#3aa4ff", "#32dccc", "#a65efc", "#3cc06c"),
    "urchin": ("#6a4892", "#4c4056", "#8a3446"), "starfish": ("#4684ff", "#ff6434", "#d0465c", "#ffa4d8"), "sun_coral": ("#ffa430", "#ffc04a"),
    "sea_fan": ("#cc6cf4", "#ff6656", "#ffa648", "#fade5c", "#9660fc"),
}


class Garden:
    """Keeps track of what stands where, so nothing big grows into something else."""

    CELL = 1.5

    def __init__(self, seed):
        self.rng = np.random.default_rng(seed)
        self.out, self.taken, self.kelp_alone = {}, {}, []

    def free(self, q, g, squeeze=0.5):
        k = np.floor(q / self.CELL).astype(int)
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    for o, w in self.taken.get((k[0] + dx, k[1] + dy, k[2] + dz), ()):
                        if ((o - q) ** 2).sum() < ((g + w) * squeeze) ** 2:
                            return False
        return True

    def hold(self, q, g):
        """Keeps a place free. g is how wide."""
        self.taken.setdefault(tuple(np.floor(q / self.CELL).astype(int)), []).append((np.asarray(q, float), g))

    def pick(self, p, n, want, gap, count, size, title, follow=0.5, sink=0.02, small=False, tilt=0.12, face=None, tall=0.0):
        """Puts up to count copies of a piece on the points p (with normals n), best first. want: how much each point suits it.
        tall: how high the piece is. It is made to fit under the water, or left out."""
        rng = self.rng
        want = np.asarray(want, float) * rng.uniform(0.35, 1.0, len(p))
        order = np.argsort(-want)
        order = order[want[order] > 0.12][:count * 30]
        got = 0
        for i in order:
            if got >= count:
                break
            s = rng.uniform(*size)
            if tall:
                s = min(s, (-0.30 - p[i][1]) / tall)
                if s < size[0] * 0.8:
                    continue
            if not self.free(p[i], gap * s, 0.42 if small else 0.5):
                continue
            self.hold(p[i], gap * s)
            up = unit(n[i] * follow + np.array([0, 1.0, 0]) * (1 - follow) + rng.normal(0, tilt, 3) * np.array([1, 0.3, 1]))
            spin = rng.uniform(0, 2 * math.pi) if face is None else face(n[i], up)
            self.put(title if isinstance(title, str) else title[int(rng.integers(len(title)))], p[i] - up * sink * s, upright(up, spin), s)
            got += 1
        return got

    def put(self, title, at, turn_, size, tint=None):
        rng = self.rng
        if tint is None:
            c = rgb(TINTS[title][int(rng.integers(len(TINTS[title])))]) if title in TINTS else np.ones(3)
            c = np.clip(c * rng.uniform(0.88, 1.06) + rng.normal(0, 0.02, 3), 0, 1)
        else:
            c = rgb(tint) if isinstance(tint, str) else np.asarray(tint)
        self.out.setdefault(title, []).append([round(float(v), 3) for v in (*at, *quat(turn_), size, *c)])


def quat(m):
    """x, y, z, w from a rotation matrix."""
    t = np.trace(m)
    if t > 0:
        s = math.sqrt(t + 1) * 2
        return ((m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s, 0.25 * s)
    i = int(np.argmax(np.diag(m)))
    j, k = (i + 1) % 3, (i + 2) % 3
    s = math.sqrt(max(1 + m[i, i] - m[j, j] - m[k, k], 1e-9)) * 2
    q = [0, 0, 0, 0]
    q[i], q[j], q[k], q[3] = 0.25 * s, (m[j, i] + m[i, j]) / s, (m[k, i] + m[i, k]) / s, (m[k, j] - m[j, k]) / s
    return tuple(q)


def points(v, f, n, each, rng):
    """Random points spread evenly over a mesh: about "each" for a square metre."""
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1) * 0.5
    k = rng.choice(len(f), int(area.sum() * each), p=area / area.sum())
    r = np.sqrt(rng.random(len(k)))[:, None]; s = rng.random(len(k))[:, None]
    w = np.stack([1 - r, r * (1 - s), r * s], 1)[..., 0]
    return (v[f[k]] * w[..., None]).sum(1), unit((n[f[k]] * w[..., None]).sum(1)), area.sum()


def edge_on(n, up):
    """Turns a flat fan so that it stands out from the slope like a flag, with its faces to the current."""
    out = unit(n * np.array([1, 0, 1]) + np.array([1e-6, 0, 0]))
    face = unit(np.cross(out, up))
    b = upright(up, 0.0)
    return math.atan2(np.dot(face, b[:, 0]), np.dot(face, b[:, 2]))


def thinned(v, f, want):
    """Hands the mesh to Blender, which leaves out triangles where the shape does not need them."""
    with tempfile.TemporaryDirectory() as d:
        np.savez(d + "/in.npz", v=v, f=f)
        here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "thin_mesh.py")
        r = subprocess.run([os.environ.get("BLENDER", "blender"), "-b", "--python", here, "--", d + "/in.npz", d + "/out.npz", str(want)], capture_output=True, text=True)
        if not os.path.exists(d + "/out.npz"):
            raise SystemExit(r.stdout[-2000:] + r.stderr[-2000:])
        out = np.load(d + "/out.npz")
        return out["v"], out["f"]


def garden(models, workshop):
    F, low = field()
    v, f = skin(F, low, STEP)
    f = f[(v[f][:, :, 1] > FLOOR - 0.30).any(1)]
    f = f[(np.abs(v[f][:, :, [0, 2]]) < HALF - STEP * 1.5).all((1, 2))]
    v, f = thinned(v, f, 30000)
    f = f[(v[f][:, :, 1] > FLOOR - 0.10).any(1)]      # leave out what is under the sea bed
    n = smooth(v, f)
    # shade: how much rock is close by in front of each point, and overhead
    ao = np.zeros(len(v))
    for far in (0.5, 1.0, 2.0, 3.4):
        ao += np.clip(look_up(F, low, v + n * far) / far, 0, 1) * 0.25
    roof = np.min([look_up(F, low, v + n * 0.3 + np.array([0, h, 0])) for h in (0.9, 1.8, 2.8)], 0)
    shade = np.clip(0.18 + 1.05 * ao, 0, 1) * (0.30 + 0.70 * ramp(-0.4, 0.8, roof))
    x, y, z = v.T
    r = np.hypot(x, z)
    level = ramp(0.80, 0.95, n[:, 1])
    sand = level * np.maximum(1 - ramp(5.4, 7.2, r), 1 - ramp(-10.75, -10.2, y))
    for deg, wide in GULLIES:
        al, ac = across_gully(x, z, deg)
        sand = np.maximum(sand, ramp(0.6, 0.9, n[:, 1]) * (1 - ramp(wide * 0.45, wide * 0.75, np.abs(ac))) * (al > 3) * (1 - ramp(0.4, 1.4, y - gully_bed(al))))
    grow = np.clip(0.20 + 0.75 * lumps(v / 3.1 + 40, 2, 77) + 0.15 * ramp(-9, -3, y) - 0.25 * (1 - ramp(0.1, 0.3, shade)), 0, 1) * (1 - sand)
    c = np.stack([grow, sand, shade], 1)
    uv = np.stack([0.5 + 1.5 * (lumps(v / 5.5 + 70, 2, 91) - 0.5) + 0.10 * (1 - ramp(0.2, 0.7, n[:, 1])), 0.5 + 1.6 * (lumps(v / 4.5 + 130, 2, 17) - 0.5)], 1)
    uv = np.clip(uv, 0.01, 0.99)
    # save it in nine squares, so the ones behind you cost nothing
    mid = v[f].mean(1)
    parts = 3
    ix = np.clip(((mid[:, 0] + HALF) / (2 * HALF) * parts).astype(int), 0, parts - 1)
    iz = np.clip(((mid[:, 2] + HALF) / (2 * HALF) * parts).astype(int), 0, parts - 1)
    total = 0
    for i in range(parts * parts):
        m = Piece()
        m.add(v, f[(ix * parts + iz) == i], uv, c, 0, n)
        total += m.save(os.path.join(models, "reef_garden_%d.obj" % (i + 1)), sway=False)
    # a plain copy, a little smaller, that only throws shadows
    sv, sf = thinned(v - n * 0.14, f, 6500)
    m = Piece()
    m.add(sv, sf, np.zeros((len(sv), 2)), 1.0)
    m.save(os.path.join(models, "reef_garden_shade.obj"), sway=False)
    # what the physics uses to lift out anyone who gets under the ground: a coarse sheet, a little below the real one
    G = ndi.minimum_filter(ground_under(F, low), 3) - 0.25
    k = 3
    g = G[::k, ::k]
    gx, gz = np.meshgrid(low[0] + np.arange(g.shape[0]) * STEP * k, low[2] + np.arange(g.shape[1]) * STEP * k, indexing="ij")
    m = Piece()
    m.grid(np.stack([gx, g, gz], -1), np.zeros(g.shape + (2,)), 1.0, flip=True)
    m.save(os.path.join(models, "reef_garden_ground.obj"), sway=False)
    print("garden rock: %d triangles, ground %d, highest %.2f" % (total, m.triangles(), v[:, 1].max()))

    # ------------------------------------------------ planting
    P = Garden(5)
    rng = P.rng
    marks = mark(F, low, P, v, f, n)                     # first, so that nothing grows on them
    p, pn, area = points(v, f, n, 26, rng)
    y, r = p[:, 1], np.hypot(p[:, 0], p[:, 2])
    up = pn[:, 1]
    roof = np.min([look_up(F, low, p + pn * 0.3 + np.array([0, h, 0])) for h in (0.8, 1.6, 2.6)], 0)
    lit = ramp(0.0, 0.8, roof)                         # open water overhead
    zone = lumps(p / 4.2 + 60, 2, 12)                    # which kinds like which part of the reef
    zone2 = lumps(p / 3.0 + 90, 2, 21)
    in_bowl = (1 - ramp(5.0, 6.3, r)) * (1 - ramp(0.35, 0.8, y - BOWL))
    gully = np.zeros(len(p))
    for deg, wide in GULLIES:
        al, ac = across_gully(p[:, 0], p[:, 2], deg)
        gully = np.maximum(gully, (al > 3) * (1 - ramp(wide * 0.5, wide * 0.75, np.abs(ac))) * (1 - ramp(1.6, 2.4, y - gully_bed(al))))
    bare = np.maximum(np.maximum(in_bowl, gully), 1 - ramp(-10.8, -10.3, y))       # sand
    # keep the way through the arch free
    al, ac = turned(p[:, 0], p[:, 2], ARCH[0])
    way_in = (np.abs(ac) < 2.4) & (np.abs(al - ARCH[1]) < 4.0) & (y > -7.0) & (up > -0.2)
    ok = (1 - bare) * ~way_in * (y < -1.5)
    flat, wall, under = ramp(0.55, 0.85, up), (1 - ramp(0.45, 0.75, up)) * ramp(-0.35, 0.05, up), 1 - ramp(-0.45, -0.15, up)
    high, deep = ramp(-7.5, -3.5, y), 1 - ramp(-8.0, -4.0, y)
    counts = {}

    def place(title, want, gap, count, size, **more):
        k = title if isinstance(title, str) else title[0]
        counts[k] = counts.get(k, 0) + P.pick(p, pn, want, gap, count, size, title, **more)
    # the big ones first
    place("table_coral", ok * flat * lit * high * ramp(0.42, 0.62, zone), 1.45, 40, (0.9, 2.1), follow=0.25, sink=0.10)
    place("barrel_sponge", ok * ramp(0.35, 0.7, up) * deep * lit, 1.2, 16, (0.9, 1.7), follow=0.35, sink=0.08)
    place("brain_coral", ok * flat * lit * (1 - ramp(0.40, 0.55, zone)), 0.95, 70, (0.6, 2.2), follow=0.6, sink=0.12)
    place("sea_fan", ok * wall * (1 - ramp(-5.0, -3.0, y)) * ramp(-0.3, 0.3, roof), 0.80, 64, (0.8, 1.7), follow=0.55, sink=0.02, face=edge_on)
    place(("staghorn_a", "staghorn_b"), ok * flat * lit * high * (1 - ramp(0.40, 0.52, zone2)), 0.66, 170, (1.0, 2.0), follow=0.45, sink=0.05)
    place("plate_coral", ok * ramp(0.15, 0.5, up) * (1 - ramp(0.7, 0.95, up)) * lit * ramp(0.40, 0.55, zone2), 0.75, 110, (0.8, 2.0), follow=0.6, sink=0.03)
    place("leather_coral", ok * flat * lit * ramp(0.46, 0.56, zone2), 0.66, 60, (0.8, 1.9), follow=0.4, sink=0.03)
    place("tube_sponge", ok * ramp(0.1, 0.5, up) * (1 - ramp(-5, -3, y)), 0.60, 70, (0.8, 1.7), follow=0.35, sink=0.03)
    place("carnation_coral", ok * np.maximum(wall, 0.5 * flat) * (1 - ramp(-5.5, -3.5, y)), 0.50, 130, (0.8, 1.9), follow=0.75, sink=0.03)
    place("sun_coral", under * (y < -2.0), 0.42, 70, (0.9, 1.8), follow=1.0, sink=0.0, tilt=0.05)
    place("carnation_coral", under * (y < -2.0), 0.5, 40, (0.7, 1.4), follow=1.0, sink=0.0, tilt=0.05)
    place("bush_coral", ok * ramp(0.3, 0.7, up) * lit, 0.38, 420, (0.9, 2.1), follow=0.7, sink=0.03, small=True)
    place("anemone", ok * flat * lit * (1 - ramp(-3.0, -2.2, y)), 0.8, 14, (0.9, 1.5), follow=0.6, sink=0.03, small=True)
    place("urchin", ok * ramp(0.2, 0.6, up), 0.40, 46, (0.7, 1.2), follow=0.9, small=True)
    place("starfish", np.maximum(ok * ramp(0.3, 0.6, up), bare * 0.6) * (y < -3), 0.4, 40, (0.8, 1.3), follow=1.0, sink=0.0, small=True, tilt=0.0)
    place("brown_weed", ok * flat * ramp(0.50, 0.62, lumps(p / 5 + 20, 2, 61)), 0.45, 60, (0.7, 1.3), follow=0.5, small=True)
    # on the sand, close to the walls
    edge = bare * ramp(0.75, 0.9, up)
    foot = np.min([look_up(F, low, p + np.array([math.cos(a) * 1.1, 0.7, math.sin(a) * 1.1])) for a in np.arange(0, 6.28, 0.785)], 0)
    place("clam", edge * (1 - ramp(0.2, 1.0, foot)) * (r < 20), 1.0, 7, (0.85, 1.4), follow=0.8, sink=0.05)
    place("rubble", np.maximum(edge * (1 - ramp(0.0, 0.9, foot)), 0.3 * ok * flat), 0.7, 70, (0.7, 1.3), follow=0.9, sink=0.0, small=True, tilt=0.03)
    place("sea_grass", edge * ramp(0.55, 0.66, lumps(p / 3.5 + 7, 2, 5)) * (r < 9), 0.22, 150, (0.7, 1.15), follow=0.6, small=True)
    counts["kelp"] = kelp_forest(P)
    marks["kelp"] = P.kelp_alone
    json.dump({"pieces": P.out, "marks": marks}, open(os.path.join(workshop, "reef_garden.json"), "w"), separators=(",", ":"))
    print("garden plants:", counts, "over %d square metres" % area)
    print("marks:", {k: v for k, v in marks.items() if k != "kelp"})


FOREST = (27.0, -2.0, 11.0, 17.0)       # middle and half sizes of the kelp forest


def kelp_forest(P):
    """On the sea bed at the sunny side of the reef. Paths of open water run through it. The single plants along its edge can be cut."""
    rng = P.rng
    cx, cz, hx, hz = FOREST
    q = rng.uniform(-1, 1, (2600, 2)) * np.array([hx, hz]) * 1.05 + np.array([cx, cz])
    e = np.hypot((q[:, 0] - cx) / hx, (q[:, 1] - cz) / hz) + (lumps(flat3(q[:, 0] / 5, q[:, 1] / 5), 2, 3) - 0.5) * 0.7
    path = np.abs(q[:, 1] - cz - 3.0 * np.sin(q[:, 0] * 0.22)) < 1.5
    path |= np.abs(q[:, 0] - cx - 2.0 * np.sin(q[:, 1] * 0.30)) < 1.2
    ok = (e < 1.0) & ~path & (np.hypot(q[:, 0], q[:, 1]) > 20.5)
    q, e = q[ok], e[ok]
    pts = np.stack([q[:, 0], np.full(len(q), FLOOR), q[:, 1]], 1)
    keep = spread(pts, np.full(len(pts), 1.75))
    alone = []
    for i in sorted(keep, key=lambda i: -e[i]):       # the outermost ones that stand clear of each other
        if len(alone) < 16 and all(np.linalg.norm(pts[i] - pts[j]) > 4.0 for j in alone):
            alone.append(i)
    P.kelp_alone = [[round(float(c), 2) for c in (*pts[i], rng.uniform(0, 360), rng.uniform(0.86, 1.04))] for i in alone]
    for i in keep:
        P.hold(pts[i], 0.5)
        if i not in alone:
            P.put("kelp" if rng.random() < 0.6 else "kelp_b", pts[i], upright([rng.normal(0, 0.03), 1, rng.normal(0, 0.03)], rng.uniform(0, 6.28)), rng.uniform(0.82, 1.03), mix(np.array([1.0, 0.92, 0.80]), np.array([0.82, 0.96, 0.86]), rng.random()) * rng.uniform(0.86, 1.0))
    # stones, urchins and low weed on the floor of the forest
    m = rng.uniform(-1, 1, (900, 2)) * np.array([hx, hz]) * 1.15 + np.array([cx, cz])
    m = m[np.hypot(m[:, 0], m[:, 1]) > 21.5]
    fp = np.stack([m[:, 0], np.full(len(m), FLOOR), m[:, 1]], 1)
    fn, one = np.repeat([[0.0, 1.0, 0.0]], len(fp), 0), np.ones(len(fp))
    P.pick(fp, fn, one, 1.6, 34, (0.4, 1.5), ("sea_stone_a", "sea_stone_b", "sea_stone_c"), follow=0.3, sink=0.12, tilt=0.25)
    P.pick(fp, fn, one, 0.45, 55, (0.8, 1.5), "brown_weed", small=True)
    P.pick(fp, fn, one, 0.4, 22, (0.8, 1.2), "urchin", small=True)
    P.pick(fp, fn, one, 0.4, 10, (0.9, 1.3), "starfish", small=True, sink=0.0, tilt=0.0)
    return len(keep)


def drop_to(F, low, x, z, top=-1.0):
    """The first rock or sand below a place."""
    for y in np.arange(top, FLOOR - 0.2, -0.05):
        if look_up(F, low, np.array([[x, y, z]]))[0] < 0.0:
            return max(float(y) + 0.02, FLOOR)
    return FLOOR


def mark(F, low, P, v, f, n):
    """Empty spots for other builders. name: [x, y, z, which way its -z looks (degrees round, then up)]"""
    out = {}
    p, pn, _ = points(v, f, n, 6, np.random.default_rng(3))
    r, y, up = np.hypot(p[:, 0], p[:, 2]), p[:, 1], pn[:, 1]
    al, ac = turned(p[:, 0], p[:, 2], ARCH[0])
    clear = ~((np.abs(ac) < 3.0) & (al > 6.0))            # not in the way through the arch
    roomy = np.min([look_up(F, low, p + pn * k) / k for k in (0.8, 1.6, 3.0)], 0)

    def at(rr, deg):
        return rr * math.cos(math.radians(deg)), rr * math.sin(math.radians(deg))

    def note(name, q, wide, face=0.0, tip=0.0):
        out[name] = [round(float(k), 3) for k in (*q, face, tip)]
        P.hold(np.asarray(q, float), wide)

    def put(name, spot, top=-1.0, lift=0.0, wide=1.0):
        x, z = spot
        note(name, (x, drop_to(F, low, x, z, top) + lift, z), wide)

    def seek(name, count, suits, apart, wide, face=False):
        """The best places for something, well away from each other."""
        order = np.argsort(-suits)
        got = []
        for i in order[:4000]:
            if len(got) == count or suits[i] <= 0:
                break
            if all(np.linalg.norm(p[i] - q) > apart for q in got):
                got.append(p[i])
                g = unit(pn[i] * np.array([1, 0.6, 1]))
                note(name + str(len(got)), p[i] + (g * 0.10 if face else 0), wide, math.degrees(math.atan2(-g[0], -g[2])) if face else 0.0, math.degrees(math.asin(np.clip(g[1], -1, 1))) if face else 0.0)
    put("TreasureSpot1", at(13.6, CAVE[0]), -8.6)
    put("TreasureSpot2", at(4.9, 160.0), -5.6)
    put("TreasureSpot3", at(17.5, GULLIES[1][0]), -8.4)
    put("NestSpot1", (-1.2, -3.9), -5.6, wide=2.6)
    put("RaySpot1", (-3.6, 0.6), -5.6, wide=2.0)
    put("RaySpot2", at(23.4, -165.0), -9.5, wide=2.0)
    put("RaySpot3", at(23.4, 88.0), -9.5, wide=2.0)
    for i, (rr, deg, h) in enumerate(((3.4, -75, -4.6), (13.5, -100, -3.0), (15.5, 172, -4.0), (17.5, -20, -6.4), (18.0, 95, -4.4), (13.0, -135, -5.2))):
        x, z = at(rr, deg)
        note("FishSpot%d" % (i + 1), (x, max(h, drop_to(F, low, x, z, h) + 1.0), z), 0.0)
    seek("EelHole", 3, clear * (roomy > 0.75) * (y < -4.6) * (y > -9.2) * (1 - np.abs(up) * 2.2) * (r > 5) * (r < 20), 13.0, 1.4, True)
    seek("StoneSpot", 3, clear * (roomy > 0.8) * (y < -3.2) * (y > -8.8) * (up - 0.86) * (r > 7) * (r < 19), 11.0, 0.9)
    return out


def home(models, workshop):
    """The lagoon, the way into it and the shallows all round the home island, in the island's own coordinates."""
    import island
    P = Garden(11)
    rng = P.rng
    q = rng.uniform(-60, 60, (150000, 2))
    y = island.height(q[:, 0], q[:, 1])
    ok = (y < -0.55) & (y > -10.7)
    q, y = q[ok], y[ok]
    e = 0.35
    slope = np.stack([-(island.height(q[:, 0] + e, q[:, 1]) - island.height(q[:, 0] - e, q[:, 1])) / (2 * e), np.ones(len(q)),
                      -(island.height(q[:, 0], q[:, 1] + e) - island.height(q[:, 0], q[:, 1] - e)) / (2 * e)], 1)
    p, n = np.stack([q[:, 0], y, q[:, 1]], 1), unit(slope)
    lx, lz = p[:, 0] - island.LAGOON[0], p[:, 2] - island.LAGOON[1]
    d = np.hypot(lx, lz)
    along, across = turned(lx, lz, island.MOUTH)
    pool = d < 9.6
    way = (along > 2.0) & (along < 34) & (np.abs(across) < 2.7 + 0.05 * along)       # the mouth stays open
    middle = d < 4.5                                                              # and so does the middle, for big fish
    fine = ~way & ~middle
    gate = fine * (~pool) * np.exp(-((along - 24) / 8.0) ** 2) * np.exp(-((np.abs(across) - 7.5) / 5.0) ** 2)       # both sides of the way in, the first thing you swim past
    zone, zone2, wide = lumps(p / 4.5 + 60, 2, 12), lumps(p / 3.2 + 90, 2, 21), lumps(p / 13.0 + 20, 2, 33)
    patch = np.maximum(ramp(0.52, 0.62, wide) * ramp(0.46, 0.58, zone), np.clip(gate * 2.2, 0, 1) * ramp(0.24, 0.40, zone)) * ~pool      # coral stands in patches, with sand between
    east = pool * ramp(-1.0, 3.0, lx * 0.8 - lz * 0.6)                                 # coral on one bank of the lagoon, grass on the other
    reef = fine * np.maximum(patch * (y < -1.6), east * 0.9 * (y < -0.95))
    bank = fine * east * (y < -0.95) * (0.35 + ramp(0.36, 0.56, zone2))
    counts = {}

    def place(title, want, gap, count, size, **more):
        k = title if isinstance(title, str) else title[0]
        counts[k] = counts.get(k, 0) + P.pick(p, n, want, gap, count, size, title, **more)
    stones = ("sea_stone_a", "sea_stone_b", "sea_stone_c")
    # the bank of the lagoon first
    place("anemone", bank * (y < -1.2) * (d < 7.6), 2.4, 3, (1.1, 1.4), follow=0.5, sink=0.03, tall=0.4)
    place(stones, bank, 0.9, 12, (0.3, 0.8), follow=0.3, sink=0.2, tilt=0.25, tall=0.75)
    place("brain_coral", bank, 0.95, 16, (0.5, 1.2), follow=0.4, sink=0.12, tall=0.55)
    place(("staghorn_a", "staghorn_b"), bank, 0.60, 34, (0.8, 1.6), follow=0.3, sink=0.05, tall=0.66)
    place("plate_coral", bank * (y < -1.3), 0.75, 12, (0.7, 1.3), follow=0.4, sink=0.03, tall=0.7)
    place("leather_coral", bank, 0.62, 12, (0.7, 1.4), follow=0.4, sink=0.03, tall=0.4)
    place("tube_sponge", bank * (y < -1.4), 0.6, 9, (0.7, 1.2), follow=0.3, sink=0.03, tall=0.75)
    place("carnation_coral", bank * (y < -1.4), 0.5, 14, (0.7, 1.3), follow=0.4, sink=0.03, tall=0.6)
    place("clam", bank * (y < -1.5), 1.1, 2, (0.8, 1.1), follow=0.7, sink=0.05, tall=0.5)
    place("bush_coral", bank, 0.38, 90, (0.7, 1.7), follow=0.5, sink=0.03, small=True, tall=0.3)
    place("rubble", bank, 0.7, 26, (0.7, 1.3), follow=0.9, sink=0.0, small=True, tilt=0.03)
    # then the slopes outside
    out = reef * ~pool
    place(stones, np.maximum(out, 0.35 * fine * ~pool * (y < -1.5)), 1.3, 80, (0.35, 1.6), follow=0.3, sink=0.22, tilt=0.25, tall=0.75)
    place("table_coral", out * (y < -2.4) * (y > -7), 1.4, 26, (0.8, 1.9), follow=0.15, sink=0.10, tall=0.75)
    place("barrel_sponge", out * (y < -4.5), 1.2, 9, (0.9, 1.6), follow=0.3, sink=0.08, tall=0.95)
    place("brain_coral", out, 1.0, 60, (0.5, 1.9), follow=0.5, sink=0.12, tall=0.55)
    place("sea_fan", out * (y < -3.0), 0.8, 40, (0.7, 1.5), follow=0.3, sink=0.02, tall=1.3, face=edge_on)
    place(("staghorn_a", "staghorn_b"), out * ramp(0.38, 0.52, zone2), 0.66, 120, (0.8, 1.9), follow=0.35, sink=0.05, tall=0.72)
    place("plate_coral", out, 0.75, 70, (0.7, 1.8), follow=0.5, sink=0.03, tall=0.7)
    place("leather_coral", out * (1 - ramp(0.45, 0.6, zone2)), 0.66, 40, (0.7, 1.7), follow=0.4, sink=0.03, tall=0.4)
    place("tube_sponge", out * (y < -2.0), 0.6, 44, (0.7, 1.6), follow=0.3, sink=0.03, tall=0.75)
    place("carnation_coral", out * (y < -2.2), 0.5, 64, (0.7, 1.7), follow=0.5, sink=0.03, tall=0.6)
    place("anemone", out * (y < -2.0) * (y > -7), 0.8, 8, (0.9, 1.4), follow=0.5, sink=0.03, tall=0.4)
    place("bush_coral", out, 0.40, 260, (0.8, 2.0), follow=0.6, sink=0.03, small=True, tall=0.3)
    place("clam", out * (y < -2.0), 1.1, 6, (0.8, 1.3), follow=0.7, sink=0.05, tall=0.5)
    place("urchin", fine * ~pool * (y < -2.5) * np.maximum(patch, 0.3), 0.6, 30, (0.7, 1.2), follow=0.9, small=True)     # none where people wade
    place("starfish", fine * (0.5 + reef), 0.8, 50, (0.8, 1.3), follow=1.0, sink=0.0, small=True, tilt=0.0)
    place("rubble", np.maximum(out * 0.8, 0.25 * fine), 0.7, 60, (0.7, 1.3), follow=0.9, sink=0.0, small=True, tilt=0.03)
    place("brown_weed", fine * (y > -4.5) * (y < -0.8) * ramp(0.50, 0.60, lumps(p / 5 + 5, 2, 61)), 0.5, 110, (0.6, 1.3), follow=0.5, small=True, tall=0.6)
    meadow = fine * (1 - np.clip(reef * 3, 0, 1)) * np.maximum(pool * ramp(-1.5, 1.0, -(lx * 0.8 - lz * 0.6)), ~pool * ramp(0.50, 0.58, lumps(p / 9.0 + 77, 2, 71)))
    place("sea_grass", meadow * (y > -3.4) * (y < -0.85), 0.42, 720, (1.0, 1.7), follow=0.5, small=True, tall=0.55)
    place("sea_grass_long", meadow * (y < -3.0) * (y > -9), 0.55, 420, (1.0, 1.6), follow=0.4, small=True, tall=1.0)
    # kelp where it is deep, a little way from where the raft starts
    kelp = ~pool * (y < -8.2) * (np.abs(across) > 5.0) * np.exp(-((along - 30) / 9.0) ** 2) * np.exp(-((np.abs(across) - 14.0) / 6.0) ** 2) * ramp(0.42, 0.55, lumps(p / 6.0 + 9, 2, 44))
    order = np.argsort(-kelp * rng.uniform(0.5, 1.0, len(p)))
    stand = []
    for i in order[:3000]:
        if len(stand) < 26 and kelp[i] > 0.05 and all(np.linalg.norm(p[i] - p[j]) > 1.8 for j in stand) and P.free(p[i], 0.6):
            stand.append(i)
    alone = []
    for i in stand:
        size = (-0.35 - p[i][1]) / 9.75
        if len(alone) < 7 and all(np.linalg.norm(p[i] - p[j]) > 3.6 for j in alone):
            alone.append(i)
            P.kelp_alone.append([round(float(c), 2) for c in (*p[i], rng.uniform(0, 360), size)])
        else:
            P.put("kelp" if rng.random() < 0.6 else "kelp_b", p[i], upright([rng.normal(0, 0.03), 1, rng.normal(0, 0.03)], rng.uniform(0, 6.28)), size * rng.uniform(0.92, 1.0),
                  mix(np.array([1.0, 0.92, 0.80]), np.array([0.82, 0.96, 0.86]), rng.random()) * rng.uniform(0.86, 1.0))
    counts["kelp"] = len(stand)
    json.dump({"pieces": P.out, "marks": {"kelp": P.kelp_alone}}, open(os.path.join(workshop, "reef_home.json"), "w"), separators=(",", ":"))
    print("home plants:", counts)


def bed(models, workshop):
    """Patches for the open sea bed, 12 m across, each a small garden of its own. scripts/sea_floor.gd lays them out."""
    made = {}
    for k, name in enumerate(("stones", "heads", "meadow", "grove", "rubble", "sponges", "heads", "stones")):
        P = Garden(100 + k)
        rng = P.rng
        a, r = rng.uniform(0, 6.28, 9000), 6.0 * np.sqrt(rng.random(9000))
        p = np.stack([np.cos(a) * r, np.full(9000, 0.0), np.sin(a) * r], 1)
        n = np.repeat([[0.0, 1.0, 0.0]], 9000, 0)
        spots = rng.uniform(-3.6, 3.6, (3, 2))
        near = np.exp(-np.min([np.hypot(p[:, 0] - c[0], p[:, 2] - c[1]) for c in spots], 0) ** 2 / 3.4) + 0.05      # things stand together, round two or three spots
        stones, upper = ("sea_stone_a", "sea_stone_b", "sea_stone_c"), {}

        def on_stone(title, count, size, gap, **more):
            """On top of the stones that are there already."""
            rows = [q for s_ in stones for q in P.out.get(s_, []) if q[7] > 0.7]
            if not rows:
                return
            pts, nrm = [], []
            for s_ in stones:
                v, vn = stone_points(s_)
                for q in P.out.get(s_, []):
                    if q in rows:
                        m = matrix(q[3:7])
                        pts.append((v * q[7]) @ m.T + np.array(q[:3])); nrm.append(vn @ m.T)
            pts, nrm = np.vstack(pts), np.vstack(nrm)
            keep = pts[:, 1] > 0.25
            floor, P.taken = P.taken, upper                   # the stone itself is not in the way
            P.pick(pts[keep], nrm[keep], ramp(-0.1, 0.5, nrm[keep][:, 1]), gap, count, size, title, small=True, **more)
            P.taken = floor
        if name == "stones":
            P.pick(p, n, near, 1.0, 10, (0.4, 2.3), stones, follow=0.3, sink=0.2, tilt=0.3)
            on_stone("brown_weed", 9, (0.8, 1.5), 0.5, follow=0.6)
            on_stone("bush_coral", 12, (0.8, 1.7), 0.4, follow=0.8)
            on_stone("urchin", 5, (0.8, 1.2), 0.4, follow=0.9)
            on_stone("carnation_coral", 5, (0.8, 1.5), 0.5, follow=0.7)
            P.pick(p, n, near, 0.6, 5, (0.7, 1.2), "rubble", small=True, sink=0.0, tilt=0.02)
        if name == "heads":
            P.pick(p, n, near, 0.95, 8, (1.0, 2.7), stones, follow=0.3, sink=0.25, tilt=0.2)
            on_stone("brain_coral", 5, (0.6, 1.5), 1.0, follow=0.6, sink=0.12)
            on_stone(("staghorn_a", "staghorn_b"), 9, (0.9, 1.7), 0.66, follow=0.5, sink=0.05)
            on_stone("plate_coral", 6, (0.8, 1.7), 0.8, follow=0.6)
            on_stone("sea_fan", 4, (0.8, 1.4), 0.8, follow=0.4, face=edge_on)
            on_stone("bush_coral", 18, (0.8, 1.8), 0.4, follow=0.8)
            on_stone("anemone", 1, (1.0, 1.3), 0.8, follow=0.6)
            on_stone("carnation_coral", 6, (0.9, 1.6), 0.5, follow=0.7)
            P.pick(p, n, near + 0.3, 1.0, 2, (1.1, 1.7), "table_coral", sink=0.08, tilt=0.05)
            P.pick(p, n, near, 0.7, 5, (0.8, 1.3), "rubble", small=True, sink=0.0, tilt=0.02)
        if name == "meadow":
            P.pick(p, n, (r < 5.7) * ramp(0.38, 0.55, lumps(p / 3.0 + 7, 2, 5)), 0.62, 110, (1.0, 1.7), "sea_grass_long", small=True)
            P.pick(p, n, near, 1.5, 3, (0.3, 0.9), stones, follow=0.3, sink=0.2, tilt=0.3)
            P.pick(p, n, r < 5.5, 2.0, 4, (0.9, 1.4), "starfish", small=True, sink=0.0, tilt=0.0)
        if name == "grove":
            P.pick(p, n, near, 1.0, 6, (0.4, 1.5), stones, follow=0.3, sink=0.2, tilt=0.3)
            P.pick(p, n, r < 5.0, 1.9, 8, (0.84, 1.04), ("kelp", "kelp_b"), tilt=0.02)
            P.pick(p, n, near, 0.6, 8, (0.8, 1.5), "brown_weed", small=True)
            P.pick(p, n, near, 0.7, 4, (0.8, 1.2), "urchin", small=True)
        if name == "rubble":
            P.pick(p, n, near, 0.7, 14, (0.8, 1.5), "rubble", small=True, sink=0.0, tilt=0.02)
            P.pick(p, n, near, 0.7, 7, (0.8, 1.5), "leather_coral")
            P.pick(p, n, near, 0.7, 5, (0.7, 1.2), "tube_sponge")
            P.pick(p, n, near, 1.0, 2, (0.9, 1.3), "clam", sink=0.05)
            P.pick(p, n, r < 5.5, 1.4, 6, (0.9, 1.4), "starfish", small=True, sink=0.0, tilt=0.0)
        if name == "sponges":
            P.pick(p, n, near, 1.0, 6, (0.6, 1.9), stones, follow=0.3, sink=0.2, tilt=0.3)
            P.pick(p, n, near + 0.2, 1.0, 5, (0.9, 1.7), "barrel_sponge", sink=0.08, tilt=0.06)
            P.pick(p, n, near + 0.2, 0.6, 9, (0.8, 1.6), "tube_sponge")
            on_stone("sea_fan", 4, (0.8, 1.5), 0.8, follow=0.4, face=edge_on)
            on_stone("carnation_coral", 7, (0.9, 1.7), 0.5, follow=0.7)
            P.pick(p, n, near, 0.6, 5, (0.8, 1.4), "sea_grass_long", small=True)
        made["%s_%d" % (name, k + 1)] = P.out
    json.dump(made, open(os.path.join(workshop, "reef_bed.json"), "w"), separators=(",", ":"))
    print("bed patches:", {k: sum(len(x) for x in v.values()) for k, v in made.items()})


def stone_points(title):
    import make_reef
    make, seed, more = make_reef.PIECES[title]
    v, n, c, t, w, o, f = make(np.random.default_rng(seed), False, **more).whole()
    p, pn, _ = points(v, f, n, 120, np.random.default_rng(1))
    return p, pn


def matrix(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


if __name__ == "__main__":
    models, workshop, *what = sys.argv[1:]
    if not what or "garden" in what:
        garden(models, workshop)
    if not what or "home" in what:
        home(models, workshop)
    if not what or "bed" in what:
        bed(models, workshop)
