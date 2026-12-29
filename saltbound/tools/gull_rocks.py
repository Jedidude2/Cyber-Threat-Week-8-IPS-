"""The shape of Gull rocks: sea stacks, an arch you can paddle through, a path up a ledge and a flat top.

The rock is worked out as a solid in a block of small cells, then skinned, and Blender cuts the skin down to game size.
Everything is in metres from the middle of the rocks. +z looks towards home.

Usage:  python gull_rocks.py <models folder> <workshop folder> <blender program>
Writes gull_rocks.obj (what you see and walk on), and gull_rocks.json with places for birds, foam, nets and treasure.
"""
import json
import math
import os
import subprocess
import sys
import tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from scipy import ndimage as ndi
import island as I

CELL = 0.30
LOW, HIGH = np.array([-34.0, -12.2, -27.0]), np.array([33.0, 19.6, 26.0])
TRIANGLES = 23000

# x, z, how far it leans for each metre up, sides, turn, how much wider in x, [(height, radius)...]
TOWER = dict(at=(-5.5, -5.5), lean=(0.035, -0.02), sides=7, turn=0.35, wide=1.12, top=17.4,
             shape=[(-12, 12.5), (-6, 8.6), (-1, 6.7), (1, 6.1), (5, 5.7), (9, 5.3), (12.5, 4.7), (15, 3.9), (17.4, 3.0)])
LEG = dict(at=(12.6, -4.2), lean=(-0.03, 0.03), sides=6, turn=0.8, wide=0.95, top=11.6,
           shape=[(-12, 10.0), (-6, 6.4), (-1, 4.7), (1, 4.2), (5, 3.7), (9, 3.2), (11.6, 2.5)])
TABLE = dict(at=(-16.5, 8.5), lean=(0, 0), sides=8, turn=0.15, wide=1.08, top=6.4,
             shape=[(-12, 12.5), (-6, 8.6), (-1, 6.7), (1, 6.1), (4, 5.6), (6.4, 5.2)])
NEEDLE = dict(at=(22.0, 6.0), lean=(0.10, 0.03), sides=5, turn=0.5, wide=1.0, top=12.6,
              shape=[(-12, 7.0), (-6, 4.4), (-1, 3.0), (1, 2.6), (5, 2.0), (9, 1.6), (12.6, 0.8)])
BACK = dict(at=(-20.0, -10.5), lean=(-0.05, -0.05), sides=6, turn=1.1, wide=1.0, top=8.6,
            shape=[(-12, 8.5), (-6, 5.6), (-1, 4.0), (1, 3.5), (5, 2.9), (8.6, 1.9)])
LOW_ONES = [dict(at=(9.5, 14.0), lean=(0, 0), sides=6, turn=0.2, wide=1.5, top=2.3, shape=[(-12, 7.0), (-5, 4.0), (0, 2.4), (2.3, 1.4)]),
            dict(at=(23.5, -13.0), lean=(0.04, 0), sides=5, turn=0.9, wide=1.1, top=5.2, shape=[(-12, 7.0), (-5, 4.4), (0, 2.8), (3, 2.2), (5.2, 1.2)]),
            dict(at=(-29.0, 1.5), lean=(0, 0), sides=5, turn=0.4, wide=1.0, top=3.2, shape=[(-12, 6.0), (-5, 3.6), (0, 2.1), (3.2, 1.0)])]
STACKS = [TOWER, LEG, TABLE, NEEDLE, BACK, *LOW_ONES]
SHELF = [3.0, 2.3, 2.6, 1.7, 1.9, 1.4, 1.4, 1.2]      # how far the shelf at the waterline sticks out from each

HOLE = dict(x=4.7, half=3.75, tall=7.4, z=-4.8, thick=1.9)      # the arch
PATH = dict(start=18.0, end=172.0, radius=5.95, half=1.0, low=0.75, high=6.42)     # degrees round the table, from +x towards +z


def grid():
    axes = [np.arange(a, b, CELL, dtype=np.float32) for a, b in zip(LOW, HIGH)]
    return axes, np.meshgrid(*axes, indexing="ij")


def blocks(x, y, z, size=(2.1, 1.25, 2.1), seed=3):
    """Rock breaks into blocks. For each point: a number from 0 to 1 that belongs to its block."""
    q = [x / size[0], y / size[1], z / size[2]]
    c = [np.floor(v).astype(np.int64) for v in q]
    near = np.full(x.shape, 9.0, np.float32)
    mine = np.zeros(x.shape, np.float32)
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            for k in (-1, 0, 1):
                a, b, d = c[0] + i, c[1] + j, c[2] + k
                h = [(I._hash(a * 7 + b * 157, d * 13 + b * 31, seed + s) - 0.5) * 0.8 + 0.5 for s in range(3)]
                far = (a + h[0] - q[0]) ** 2 + (b + h[1] - q[1]) ** 2 + (d + h[2] - q[2]) ** 2
                closer = far < near
                near = np.where(closer, far, near)
                mine = np.where(closer, I._hash(a * 7 + b * 157, d * 13 + b * 31, seed + 9), mine)
    return mine.astype(np.float32)


def beds(y, seed=5):
    """Layers of harder and softer rock, one on top of the other."""
    rng = np.random.default_rng(seed)
    edges, y0 = [], -14.0
    while y0 < 24:
        edges.append(y0); y0 += rng.uniform(0.9, 2.4)
    off = rng.uniform(-0.42, 0.42, len(edges) + 1)
    k = np.searchsorted(edges, y)
    return off[k].astype(np.float32)


def sided(s, x, y, z):
    """How far out a point is from the axis of a stack, measured on a shape with flat sides."""
    dx = (x - s["at"][0] - s["lean"][0] * y) / s["wide"]
    dz = z - s["at"][1] - s["lean"][1] * y
    rng = np.random.default_rng(int(s["at"][0] * 7 + s["at"][1] * 13) & 1023)
    far = np.zeros_like(x)
    for k in range(s["sides"]):
        a = s["turn"] + 2 * math.pi * (k + rng.uniform(-0.22, 0.22)) / s["sides"]
        far = np.maximum(far, (dx * math.cos(a) + dz * math.sin(a)) / rng.uniform(0.86, 1.05))
    return 0.72 * far + 0.28 * np.hypot(dx, dz)


def round_table(x, z):
    dx, dz = (x - TABLE["at"][0]) / TABLE["wide"], z - TABLE["at"][1]
    return np.hypot(dx, dz), np.degrees(np.arctan2(dz, dx)) % 360.0


def path_height(deg):
    t = np.clip((deg - PATH["start"]) / (PATH["end"] - PATH["start"]), 0, 1)
    t = np.interp(t, [0, 0.42, 0.54, 1.0], [0, 0.46, 0.46, 1.0])      # a landing half way up
    return PATH["low"] + (PATH["high"] - PATH["low"]) * t


def solid():
    """Less than nothing inside the rock, more outside, about in metres."""
    axes, (x, y, z) = grid()
    tilt = y + 0.05 * x - 0.03 * z
    layer = beds(tilt)
    f = np.full(x.shape, 99.0, np.float32)
    shelf = np.full((x.shape[0], x.shape[2]), 99.0, np.float32)
    fx, fz = x[:, 0, :], z[:, 0, :]
    for s, wide in zip(STACKS, SHELF):
        hs, rs = zip(*s["shape"])
        r = np.interp(y, hs, rs).astype(np.float32)
        d = np.maximum(sided(s, x, y, z) - r - layer * np.clip((y + 2) / 3, 0, 1), y - s["top"])
        f = np.minimum(f, d)
        shelf = np.minimum(shelf, sided(s, fx, np.zeros_like(fx) + 0.5, fz) - np.interp(0.5, hs, rs) - wide)
    # the arch: a wall between two stacks with a round-topped hole in it
    top = np.interp(x, [-2, 4, 12], [11.6, 10.3, 9.6])
    wall = np.maximum.reduce([np.abs(z - HOLE["z"] - 0.10 * (x - HOLE["x"])) - HOLE["thick"] - 0.05 * np.abs(y - 9), y - top, np.abs(x - 5) - 7.5])
    f = np.minimum(f, wall + layer * 0.8)

    near = np.abs(f) < 1.3
    b = np.full(x.shape, 0.5, np.float32)
    b[near] = blocks(x[near], y[near] + 0.05 * x[near], z[near])
    rho, deg = round_table(x, z)
    calm = np.clip(np.maximum((rho - 7.4) / 1.0, np.maximum(-(y - 0.3) / 1.0, (y - 9.0))), 0, 1)     # the table keeps its shape where people walk
    f = f - (b - 0.5) * 0.95 * np.where(y > -2, 1, 0.6) * (0.25 + 0.75 * calm)
    f = f + (I.fbm(x[:, :, :] / 3.1 + 0.31 * y, z / 3.1 - 0.27 * y, 2, 77).astype(np.float32) - 0.5) * 0.5 * (0.3 + 0.7 * calm)

    # the shelf that the waves cut, with a rough top
    slab = blocks(fx, np.zeros_like(fx) + 0.4, fz, (2.4, 9.0, 2.4), 8)
    level = 0.30 + 0.60 * slab + 0.10 * I.fbm(fx / 1.7, fz / 1.7, 2, 12)
    edge = shelf + (I.fbm(fx / 4.5, fz / 4.5, 3, 41) - 0.5) * 3.4
    under = np.where(y < 0.2, (y - 0.2) * 0.62, 0.0)      # gets wider as it goes down to the sea bed
    base = np.maximum(edge[:, None, :] + under, y - level[:, None, :])
    f = np.minimum(f, base.astype(np.float32))

    # the hole, and a deep channel through the shelf under it
    e = np.hypot((x - HOLE["x"] - 0.12 * (z + 4)) / HOLE["half"], np.maximum(y + 0.5, 0) / HOLE["tall"]) - 1.0
    e = e * 3.2 + (b - 0.5) * 0.5
    f = np.maximum(f, -np.maximum.reduce([e, -(y + 4.6) * 0.9, z - 5.5 + (b - 0.5), -14.0 - z]))

    # the path round the table, and its flat top
    want = path_height(deg)
    on = (deg > PATH["start"] - 14) & (deg < PATH["end"] + 6)
    out = np.abs(rho - PATH["radius"]) - PATH["half"]
    support = np.maximum(np.maximum(rho - PATH["radius"] - PATH["half"] - 0.35 - 0.5 * (b - 0.5), 4.0 - rho), y - want)
    f = np.where(on, np.minimum(f, support), f)
    clear = np.maximum(np.maximum(PATH["radius"] - PATH["half"] - rho, want - y), y - want - 2.6)
    f = np.where(on & (rho < 9.5), np.maximum(f, -clear), f)
    flat = np.maximum(rho - 5.0, np.abs(y - TABLE["top"] + 0.9) - 0.9 + 0.12 * (I.fbm(x / 2.2, z / 2.2, 2, 61) - 0.5))
    f = np.where((rho < 5.0) & (y > 5.2), np.maximum(np.minimum(f, flat), y - TABLE["top"] - 0.10 * (I.fbm(x / 2.2, z / 2.2, 2, 61).astype(np.float32) - 0.5)), f)
    return axes, f.astype(np.float32)


def skin(f):
    """One point in every cell the surface goes through, joined up. Returns points and four-sided faces."""
    ins = f < 0
    c = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    nx, ny, nz = (n - 1 for n in f.shape)
    count = sum(ins[i:nx + i, j:ny + j, k:nz + k].astype(np.int8) for i, j, k in c)
    on = (count > 0) & (count < 8)
    at = np.argwhere(on)
    number = np.full(on.shape, -1, np.int64)
    number[on] = np.arange(len(at))
    total, n = np.zeros((len(at), 3)), np.zeros(len(at))
    for a in c:
        for ax in range(3):
            if a[ax]:
                continue
            b = list(a); b[ax] = 1
            fa = f[at[:, 0] + a[0], at[:, 1] + a[1], at[:, 2] + a[2]]
            fb = f[at[:, 0] + b[0], at[:, 1] + b[1], at[:, 2] + b[2]]
            cross = (fa < 0) != (fb < 0)
            t = np.where(cross, fa / np.where(cross, fa - fb, 1), 0)
            p = np.array(a, float)[None] + np.eye(3)[ax][None] * t[:, None]
            total += p * cross[:, None]; n += cross
    points = LOW + CELL * (at + total / n[:, None])
    faces = []
    for ax in range(3):
        u, v = (ax + 1) % 3, (ax + 2) % 3
        s = [slice(1, -1)] * 3
        lo, hi = list(s), list(s)
        lo[ax], hi[ax] = slice(0, -1), slice(1, None)
        a, b = ins[tuple(lo)], ins[tuple(hi)]
        e = np.argwhere(a != b)
        inside_first = a[a != b]
        e = e + 1; e[:, ax] -= 1
        def cell(du, dv):
            q = e.copy(); q[:, u] += du; q[:, v] += dv
            return number[q[:, 0], q[:, 1], q[:, 2]]
        q = np.stack([cell(-1, -1), cell(0, -1), cell(0, 0), cell(-1, 0)], 1)
        q[~inside_first] = q[~inside_first][:, ::-1]
        faces.append(q)
    return points, np.concatenate(faces)


CUT = """
import bpy, sys
import numpy as np
src, out, want = sys.argv[sys.argv.index("--") + 1:]
d = np.load(src)
bpy.ops.wm.read_factory_settings(use_empty=True)
me = bpy.data.meshes.new("rock")
me.from_pydata(d["v"].tolist(), [], d["f"].tolist())
ob = bpy.data.objects.new("rock", me)
bpy.context.scene.collection.objects.link(ob)
bpy.context.view_layer.objects.active = ob
g = ob.vertex_groups.new(name="keep")
for i, w in enumerate(d["w"].tolist()):
    g.add([i], w, "REPLACE")
me.calc_loop_triangles()
m = ob.modifiers.new("cut", "DECIMATE")
m.ratio = float(want) / len(me.loop_triangles)
m.vertex_group = "keep"
m.vertex_group_factor = 1.0
m.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier=m.name)
me.calc_loop_triangles()
v = np.zeros(len(me.vertices) * 3); me.vertices.foreach_get("co", v)
f = np.zeros(len(me.loop_triangles) * 3, int); me.loop_triangles.foreach_get("vertices", f)
np.savez(out, v=v.reshape(-1, 3), f=f.reshape(-1, 3))
"""


def cut_down(points, faces, keep, want, blender):
    with tempfile.TemporaryDirectory() as t:
        src, out, code = (os.path.join(t, n) for n in ("in.npz", "out.npz", "cut.py"))
        np.savez(src, v=points, f=faces, w=keep)
        open(code, "w").write(CUT)
        r = subprocess.run([blender, "-b", "--python", code, "--", src, out, str(want)], capture_output=True, text=True)
        if not os.path.exists(out):
            raise SystemExit(r.stdout[-2000:] + r.stderr[-2000:])
        d = np.load(out)
        return d["v"], d["f"]


def save(path, V, F, C, smooth):
    """An OBJ with a colour for each point and hard edges where the rock turns sharply."""
    a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    n = np.cross(b - a, c - a)
    ln = np.linalg.norm(n, axis=1)
    good = ln > 1e-9
    F, n, ln = F[good], n[good], ln[good]
    u = n / ln[:, None]
    around = [[] for _ in range(len(V))]
    for i, t in enumerate(F):
        for k in t:
            around[k].append(i)
    lim = math.cos(math.radians(smooth))
    ids, normals, lines = {}, [], []
    for i, t in enumerate(F):
        w = []
        for k in t:
            near = [j for j in around[k] if np.dot(u[i], u[j]) >= lim]
            q = n[near].sum(0)
            q = q / (np.linalg.norm(q) + 1e-12)
            key = tuple(np.round(q, 2))
            if key not in ids:
                ids[key] = len(normals) + 1; normals.append(key)
            w.append(f"{k + 1}//{ids[key]}")
        lines.append("f " + " ".join(w))
    with open(path, "w") as o:
        for p, q in zip(V, C):
            o.write("v %.3f %.3f %.3f %.3f %.3f %.3f\n" % (*p, *q))
        for q in normals:
            o.write("vn %.2f %.2f %.2f\n" % q)
        o.write("s 1\n" + "\n".join(lines) + "\n")
    return len(F)


def sample(volume, p):
    q = ((p - LOW) / CELL).T
    return ndi.map_coordinates(volume, q, order=1, mode="nearest")


if __name__ == "__main__":
    models, workshop, blender = sys.argv[1:4]
    axes, f = solid()
    # leave out loose lumps
    lab, n = ndi.label(f < 0)
    size = ndi.sum(np.ones_like(f), lab, range(1, n + 1))
    for i, s in enumerate(size):
        if s < 3000:
            f[lab == i + 1] = 1.0
    ins = f < 0
    print("lumps", n, "solid share %.2f" % ins.mean())
    f[:, 0, :] = np.maximum(f[:, 0, :], 0.05)
    P, Q = skin(f)
    print("skin", len(P), "points", len(Q) * 2, "triangles")
    np.savez(os.path.join(tempfile.gettempdir(), "gull_skin.npz"), v=P, f=Q)

    ys = axes[1]
    thick = ndi.gaussian_filter(ins.astype(np.float32), 0.9 / CELL)          # more than half: a hollow. Less than half: an edge
    up = ins & ~np.roll(ins, -1, 1)                                         # the top cell of every ledge
    up[:, -1, :] = False
    perch = up * np.clip((ys[None, :, None] - 1.8) / 2.0, 0, 1) * np.clip((0.62 - thick) / 0.12, 0, 1)
    white = ndi.gaussian_filter(perch.astype(np.float32), (0.35 / CELL, 0.1, 0.35 / CELL)) * 2.4
    run = np.zeros_like(white)
    fade = math.exp(-CELL / 1.7)
    last = np.zeros_like(white[:, 0, :])
    for j in range(white.shape[1] - 1, -1, -1):                             # it runs down the rock from there
        last = np.maximum(white[:, j, :], last * fade)
        run[:, j, :] = last
    keep = np.where(P[:, 1] > -1.5, 1.0, 0.12)
    keep = np.where((P[:, 1] > 0.2) & (P[:, 1] < 7.5) & (np.hypot((P[:, 0] - TABLE["at"][0]) / 1.08, P[:, 2] - TABLE["at"][1]) < 8), 1.0, keep)
    V, F = cut_down(P, Q, keep, TRIANGLES, blender)
    R = np.clip(sample(run, V), 0, 1)
    B = np.clip(1.0 - (sample(thick, V) - 0.52) * 2.1, 0.42, 1.0)
    tris = save(os.path.join(models, "gull_rocks.obj"), V, F, np.stack([R, np.zeros_like(R), B], 1), 38)

    # places for birds: ledges with room to stand and open sky
    spots = []
    rng = np.random.default_rng(4)
    a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    nrm = np.cross(b - a, c - a); area = np.linalg.norm(nrm, axis=1); nrm /= area[:, None] + 1e-9
    good = np.flatnonzero((nrm[:, 1] > 0.86) & (area > 0.05))
    mid = (a + b + c) / 3
    clear = np.cumsum(ins[:, ::-1, :], 1)[:, ::-1, :]                       # how much rock is above each cell
    order = good[np.argsort(-mid[good, 1] - rng.uniform(0, 5, len(good)))]
    for i in order:
        p = mid[i]
        if p[1] < 2.4 or np.hypot((p[0] - TABLE["at"][0]) / 1.08, p[2] - TABLE["at"][1]) < 7.2:
            continue
        g = ((p + [0, 0.75, 0] - LOW) / CELL).round().astype(int)
        if clear[tuple(np.minimum(g, np.array(ins.shape) - 1))] > 0:
            continue
        if all(np.linalg.norm(p - q) > 0.85 for q in spots):
            spots.append(p)
        if len(spots) >= 70:
            break
    # the line where the rock meets the water, for foam
    j = int(round((0.0 - LOW[1]) / CELL))
    flat = ins[:, j - 1:j + 2, :].any(1)
    away = ndi.distance_transform_edt(~flat) * CELL - 0.5 * CELL - ndi.distance_transform_edt(flat) * CELL + 0.5 * CELL
    foam = {"step": 2 * CELL, "x": float(axes[0][0]), "z": float(axes[2][0]), "far": np.round(ndi.gaussian_filter(away, 1.0)[::2, ::2], 2).tolist()}
    # the height of the rock from above, for laying things on it
    top = np.where(ins.any(1), ys[ins.shape[1] - 1 - np.argmax(ins[:, ::-1, :], 1)], -12.0)
    info = {"perches": np.round(spots, 2).tolist(), "foam": foam, "top": {"step": CELL, "x": float(axes[0][0]), "z": float(axes[2][0]), "high": np.round(top, 2).tolist()}}
    json.dump(info, open(os.path.join(workshop, "gull_rocks.json"), "w"), separators=(",", ":"))
    print(f"gull_rocks: {tris} tris, {os.path.getsize(os.path.join(models, 'gull_rocks.obj')) // 1024} KB, {len(spots)} perches")
