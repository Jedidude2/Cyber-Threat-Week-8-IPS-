"""Build the shipwreck: the two halves of the freighter Cormorant, the bank she lies on, and the light that finds its way inside.

  python make_wreck.py <folder of downloaded models> <output folder> [quick] [again]
The first time it has to run inside Blender, which cuts the scanned models down (they are kept in "wreck_cache" beside the downloads):
  blender -b --python make_wreck.py -- <folder of downloaded models> <output folder> [quick] [again]
It needs a C compiler for tools/rays.c. "quick" leaves the light out, and "again" keeps the light of the last time, for small changes.

Writes wreck.bin (every mesh) and wreck.json (where everything goes). game/workshop/build/wreck.gd turns them into scenes.
Light is worked out here, once, for every corner of every mesh, because a browser can't do it while you play:
  how much sky reaches it, what the lamps along the cable give it and when they come on, and what the open hatch adds.
"""
import ctypes
import json
import math
import os
import struct
import subprocess
import sys
import tempfile
import time
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wreck_rooms as rooms  # noqa: E402
import wreck_ship as ship  # noqa: E402
from wreck_kit import Part, turn, unit  # noqa: E402

CENTRE = np.array([150.0, 0.0, -78.0])
HEADING = 42.4                                                    # the bow points this far to the left of -z
STERN_LEAN, STERN_PITCH = 12.0, -3.5                              # starboard side up, broken end down
BOW_LEAN, BOW_PITCH, BOW_TURN = -12.0, 23.0, 10.0
SEA_LEVEL = 8.7                                                   # how high the water stands on her, 12 m from the stern
SEE_THROUGH = ("glass", "glass_dark", "name", "lamp", "weed", "daylight")     # these don't stop light

F = turn("y", HEADING) @ np.array([0, 0, -1.0])


def placing():
    """Where each half goes: a turn and a move, from the ship's own frame into the world."""
    m = turn("y", HEADING) @ turn("x", STERN_PITCH) @ turn("z", STERN_LEAN)
    a = CENTRE - F * 23.0
    stern = (m, a - m @ np.array([0, SEA_LEVEL, -12.0]))
    broken = m @ np.array([0, 0, -38.0]) + stern[1]
    m2 = turn("y", HEADING + BOW_TURN) @ turn("x", BOW_PITCH) @ turn("z", BOW_LEAN)
    b = np.array([broken[0], -10.95, broken[2]]) + F * 7.2 + np.array([-0.6, 0, 0.4])
    bow = (m2, b - m2 @ np.array([0, 0, -43.0]))
    return {"stern": stern, "bow": bow}


PLACE = placing()


def owner(where):
    """Which half a mesh belongs to. Anything else is placed straight in the world."""
    if where.startswith("bow"):
        return "bow"
    if where.startswith(("sea", "loose_")):
        return None
    return "bow" if where == "move_LootCrate4" else "stern"


def to_world(where, v):
    o = owner(where)
    return v if o is None else v @ PLACE[o][0].T + PLACE[o][1]


# ---------------------------------------------------------------- the bank

def wave(x, z, seed):
    r = np.random.default_rng(seed)
    out = np.zeros_like(x)
    for k in range(7):
        a, l, p = r.uniform(0, 2 * math.pi), r.uniform(5, 26), r.uniform(0, 6.28)
        out += np.sin((x * math.cos(a) + z * math.sin(a)) * 2 * math.pi / l + p) * l / 26
    return out / 3


def bank_height(x, z):
    """The sand and rubble she ran onto. Never higher than the floors inside her."""
    x, z = np.asarray(x, float), np.asarray(z, float)
    h = np.full(np.broadcast(x, z).shape, -11.5)
    p = np.stack([x - CENTRE[0], z - CENTRE[2]], -1)
    along = p[..., 0] * F[0] + p[..., 1] * F[2] + 35.0             # metres from the stern
    across = p[..., 0] * -F[2] + p[..., 1] * F[0]                  # and to starboard
    ripple = wave(x, z, 5)

    def mound(f, a, lf, la, top):
        d = np.sqrt(((along - f) / lf) ** 2 + ((across - a) / la) ** 2)
        return -11.5 + (top + 11.5) * np.clip(1 - d, 0, 1) ** 1.25 * (1 + 0.0 * d)
    for f, a, lf, la, top in ((14, 0, 34, 24, -7.2), (30, -4, 24, 20, -8.6), (22, 9, 22, 13, -7.3), (45, 2, 16, 15, -9.4), (50, -7, 13, 10, -9.6), (8, -9, 14, 9, -8.0)):
        h = np.maximum(h, mound(f, a, lf, la, top))
    h += 0.38 * ripple * np.clip((h + 11.4) / 1.5, 0, 1)
    for half, (lo, hi) in {"stern": (-1.5, 38.5), "bow": (42.0, 72.0)}.items():   # keep out of the ship, and scour a hollow round the screw
        m, t = PLACE[half]
        inv = m.T
        for y0 in (0.55,):
            w = np.stack([x, h, z], -1) - t
            l = w @ inv.T
            f = -l[..., 2]
            wide = np.interp(f, [lo, 5.5, 9, 14, 20, 50, 56, 62, 66], [2.6, 2.6, 3.4, 4.9, 5.4, 5.4, 5.0, 2.2, 0.8])
            edge = np.clip((np.abs(l[..., 0]) - wide) / 2.2, 0, 1)
            inside = (f > lo) & (f < hi)
            limit = y0 + 3.0 * edge ** 1.4
            over = np.where(inside, np.maximum(l[..., 1] - limit, 0), 0)
            h = h - over / max(m[1, 1], 0.5)
    m, t = PLACE["stern"]
    s = m @ np.array([0, 1.0, -3.0]) + t
    d = np.hypot(x - s[0], z - s[2])
    h -= 1.5 * np.exp(-(d / 4.5) ** 2)
    out = np.hypot((along - 32) / 54, across / 40)
    return np.where(out > 1, np.minimum(h, -11.6), h) - 0.6 * np.clip((out - 0.86) / 0.14, 0, 1)


def bank(s):
    n = 74
    a, c = np.linspace(-24, 90, int(n * 1.35)), np.linspace(-42, 42, n)
    A, C = np.meshgrid(a, c, indexing="ij")
    x = CENTRE[0] + F[0] * (A - 35) - F[2] * C
    z = CENTRE[2] + F[2] * (A - 35) + F[0] * C
    y = bank_height(x, z)
    P = np.stack([x, y, z], -1)
    p = s.part("sea_bank", "bank")
    q = Part()
    grey = np.clip(0.93 + 0.12 * wave(x * 2.3, z * 2.3, 9), 0.7, 1.1)[..., None]
    q.sheet(P, np.stack([x, z], -1), np.concatenate([0 * grey, 0 * grey, grey], -1), 0.0, out=(0, 1, 0))
    v, nn, t, col, ag, f = q.arrays()
    keep = (v[f][:, :, 1].max(1) > -11.12)
    used, new = np.unique(f[keep], return_inverse=True)
    p.add(v[used], nn[used], t[used], new.reshape(-1, 3), col[used], ag[used])
    s.solid("sea").tris.append(v[f[keep]])


# ---------------------------------------------------------------- light

def tracer():
    """The part written in C, compiled into a folder of its own."""
    lib = os.path.join(tempfile.mkdtemp(prefix="rays"), "rays.so")
    here = os.path.dirname(os.path.abspath(__file__))
    subprocess.run([os.environ.get("CC", "cc"), "-O3", "-march=native", "-ffast-math", "-shared", "-fPIC", "-o", lib, os.path.join(here, "rays.c"), "-lm"], check=True)
    c = ctypes.CDLL(lib)
    c.pile_make.restype = ctypes.c_void_p
    c.pile_make.argtypes = [ctypes.c_void_p, ctypes.c_int]
    c.pile_free.argtypes = [ctypes.c_void_p]
    c.pile_trace.argtypes = [ctypes.c_void_p] * 4 + [ctypes.c_int, ctypes.c_int, ctypes.c_void_p]
    return c


class Light:
    """Follows rays from every corner of every mesh, and lets light bounce from one to the next."""
    c = None

    def __init__(self, s, meshes, open_hatch):
        V, self.home = [], []
        for i, m in enumerate(meshes):
            if m["paint"] in SEE_THROUGH or (open_hatch and m["where"] == "hatch") or m["where"].startswith(("move_", "loose_")):
                continue
            V.append(m["world"][m["f"]])
            self.home.append(np.stack([np.full(len(m["f"]), i), np.arange(len(m["f"]))], 1))
        self.home = np.concatenate(self.home)
        Light.c = Light.c or tracer()
        tris = np.ascontiguousarray(np.concatenate(V).reshape(-1, 9), np.float32)
        self.pile = self.c.pile_make(tris.ctypes.data, len(tris))

    def follow(self, o, d, reach, any_hit=False):
        o, d = np.ascontiguousarray(o, np.float32), np.ascontiguousarray(d, np.float32)
        r = np.ascontiguousarray(np.broadcast_to(reach, len(o)), np.float32)
        hit = np.empty(len(o), np.int32)
        self.c.pile_trace(self.pile, o.ctypes.data, d.ctypes.data, r.ctypes.data, len(o), int(any_hit), hit.ctypes.data)
        return hit

    def trace(self, points, normals, rays, seed, reach=60.0):
        """For each point: which triangle each ray hit, or -1 for the open."""
        rng = np.random.default_rng(seed)
        n = len(points)
        i = np.arange(rays) + 0.5
        r, ph = np.sqrt(i / rays), i * 2.39996
        base = np.stack([r * np.cos(ph), r * np.sin(ph), np.sqrt(np.maximum(1 - r * r, 0.0025))], 1)
        spin = rng.uniform(0, 2 * math.pi, n)
        a = np.cross(normals, np.where(np.abs(normals[:, 1:2]) < 0.9, [[0, 1.0, 0]], [[1.0, 0, 0]]))
        a /= np.linalg.norm(a, axis=1, keepdims=True) + 1e-9
        b = np.cross(normals, a)
        ca, sa = np.cos(spin)[:, None], np.sin(spin)[:, None]
        a, b = a * ca + b * sa, b * ca - a * sa
        hit = np.empty((n, rays), np.int32)
        o = points + normals * 0.03
        for k in range(rays):
            hit[:, k] = self.follow(o, a * base[k, 0] + b * base[k, 1] + normals * base[k, 2], reach)
        return hit

    def seen(self, points, normals, lamp):
        """How brightly a lamp shines straight on each of these points."""
        d = lamp - points
        l = np.linalg.norm(d, axis=1)
        out = np.zeros(len(points))
        face = (normals * d).sum(1) / np.maximum(l, 0.05)
        near = np.nonzero((l < 11.0) & (face > -0.15))[0]
        if len(near) == 0:
            return out
        o = points[near] + normals[near] * 0.03
        v = lamp - o
        q = np.linalg.norm(v, axis=1)
        clear = self.follow(o, v / q[:, None], np.maximum(q - 0.22, 0.001), True) < 0
        l, face = l[near], face[near]
        out[near] = clear * (0.25 + 0.75 * np.maximum(face, 0.0)) / (0.55 + l ** 2) * (1 - (l / 11.0) ** 2) ** 2
        return out


def borrow(meshes, path):
    """For small changes: every point takes the light that the nearest one of the same part had the last time."""
    from scipy.spatial import cKDTree
    b = open(path, "rb").read()
    k = struct.unpack("<I", b[4:8])[0]
    head = json.loads(b[8:8 + k]); start = (8 + k + 3) // 4 * 4
    old = {(d["where"], d["paint"]): d for d in head["meshes"]}
    get = lambda at, kind, wide, count: np.frombuffer(b, kind, count * wide, start + at).reshape(-1, wide)
    for m in meshes:
        d = old.get((m["where"], m["paint"]))
        if d is None:
            m["sky"], m["lamp"], m["when"], m["hatch"] = [np.full(len(m["v"]), x) for x in (0.35, 0.0, 0.0, 0.0)]
            continue
        n = d["points"]
        tree = cKDTree(np.hstack([get(d["v"], "<f4", 3, n), get(d["n"], "<f4", 3, n) * 0.4]))
        far, i = tree.query(np.hstack([m["v"], m["n"] * 0.4]))
        c, u = get(d["colour"], "u1", 4, n)[i] / 255.0, get(d["custom"], "u1", 4, n)[i] / 255.0
        m["sky"], m["lamp"], m["when"], m["hatch"] = c[:, 3], u[:, 0] ** 2, u[:, 1], u[:, 3] ** 2
        if (far > 0.05).any():
            print("   %s %s: %d of %d points are new" % (m["where"], m["paint"], (far > 0.05).sum(), len(far)))
    return meshes


def bake(s, quick, last=None):
    meshes = []
    for (where, paint), part in s.parts.items():
        if part.count == 0:
            continue
        v, n, t, c, a, f = part.arrays()
        o = owner(where)
        meshes.append(dict(where=where, paint=paint, v=v, n=n, t=t, c=c, a=a, f=f, world=to_world(where, v), wn=n if o is None else n @ PLACE[o][0].T))
    print("%d triangles in %d meshes" % (sum(len(m["f"]) for m in meshes), len(meshes)))
    for m in sorted(meshes, key=lambda m: -len(m["f"])):
        print("   %-10s %-14s %6d triangles %6d points" % (m["where"], m["paint"], len(m["f"]), len(m["v"])))
    if last:
        return borrow(meshes, last)
    if quick:
        for m in meshes:
            k = len(m["v"])
            indoors = m["where"] in ("engine", "hold", "crew", "lobby", "bridge", "bow_in", "stern_in")
            m["sky"] = np.full(k, 0.35 if indoors else 1.0); m["lamp"] = np.zeros(k); m["when"] = np.zeros(k); m["hatch"] = np.zeros(k)
        return meshes
    t0 = time.time()
    light = Light(s, meshes, False)
    lit = [m for m in meshes if m["paint"] not in ("glass", "name") and not m["where"].startswith("loose_")]
    P = np.concatenate([m["world"] for m in lit]); N = np.concatenate([m["wn"] for m in lit])
    indoor = np.concatenate([np.full(len(m["v"]), m["where"] in ("engine", "hold", "crew", "lobby", "bridge", "bow_in", "stern_in", "hatch", "fall") or m["where"].startswith("move_")) for m in lit])
    # points that share a place and a direction are worked out once
    key = np.round(np.concatenate([P, N * 0.4], 1) / 0.02).astype(np.int64)
    _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
    back = back.ravel()
    p, n, ind = P[first], N[first], indoor[first]
    hit = np.full((len(p), 40), -2, np.int32)
    hit[ind] = light.trace(p[ind], n[ind], 40, 1)
    hit[~ind, :14] = light.trace(p[~ind], n[~ind], 14, 2)
    print("   rays took %.0f s for %d points" % (time.time() - t0, len(p)))
    # each triangle's light is the average of its corners
    start = {id(m): k for m, k in zip(lit, np.cumsum([0] + [len(m["v"]) for m in lit[:-1]]))}
    corner = np.zeros((len(light.home), 3), np.int64)
    for i, m in enumerate(meshes):
        which = np.nonzero(light.home[:, 0] == i)[0]
        if len(which):
            corner[which] = back[start[id(m)] + m["f"][light.home[which, 1]]]
    count = (hit > -2).sum(1)

    def settle(direct, bounce=0.5, times=4):
        """Light that arrives straight, then what comes back off the walls."""
        now = direct.copy()
        for _ in range(times):
            face = now[corner].mean(1)
            face = np.append(face, [0.0, 0.0])        # for rays that hit nothing
            got = face[np.where(hit >= 0, hit, len(face) - 1)].sum(1) / count
            now = direct + bounce * got
        return now
    sky = settle((hit == -1).sum(1) / count, 0.42)
    lamps = np.zeros(len(p)); when = np.zeros(len(p)); total = np.zeros(len(p))
    for (x, along, strong) in s.lamps:
        w = to_world("stern", np.array(x))
        d = light.seen(p, n, w) * strong
        if d.max() <= 0:
            continue
        b = settle(d, 0.55, 3)
        lamps += b; when += b * along; total += b
    when = np.where(total > 1e-6, when / np.maximum(total, 1e-6), 1.0)
    extra = np.zeros(len(p))
    if any(m["where"] == "hatch" for m in meshes):   # the hold once more, with its cover gone
        near = np.concatenate([np.full(len(m["v"]), m["where"] in ("hold", "stern_in")) for m in lit])[first]
        o = Light(s, meshes, True)
        h2 = o.trace(p[near], n[near], 40, 1)
        keep = hit.copy(); hit[near] = np.where(h2 >= 0, 0, h2)
        extra[near] = np.maximum((h2 == -1).sum(1) / 40.0 - (keep[near] == -1).sum(1) / 40.0, 0)
        hit[:] = keep
        extra = settle(extra, 0.42) * near
    print("   light took %.0f s" % (time.time() - t0))
    for m in meshes:
        k = len(m["v"])
        if id(m) in start:
            q = back[start[id(m)]:start[id(m)] + k]
            m["sky"], m["lamp"], m["when"], m["hatch"] = sky[q], lamps[q], when[q], extra[q]
        else:
            loose = m["where"].startswith("loose_")   # carried from room to room, so it gets something in between
            m["sky"], m["lamp"], m["when"], m["hatch"] = np.full(k, (0.16 if m["where"] == "loose_fall" else 0.35) if loose else 1.0), np.zeros(k), np.zeros(k), np.zeros(k)
    return meshes


# ---------------------------------------------------------------- saving

def save(s, meshes, out):
    blobs, table, at = [], [], 0

    def put(a):
        nonlocal at
        b = a.tobytes()
        b += b"\0" * (-len(b) % 4)
        blobs.append(b); here = at; at += len(b)
        return here
    b8 = lambda a: np.clip(np.round(np.asarray(a) * 255), 0, 255).astype(np.uint8)
    for m in meshes:
        col = np.concatenate([b8(np.clip(m["c"], 0, 1)), b8(np.clip(m["sky"], 0, 1))[:, None]], 1)
        # square roots, because the eye can tell dark steps apart better than bright ones
        cus = np.stack([b8(np.sqrt(np.clip(m["lamp"] * 1.0, 0, 1))), b8(m["when"]), b8(m["a"]), b8(np.sqrt(np.clip(m["hatch"], 0, 1)))], 1)
        f = m["f"][:, ::-1]   # Godot goes round the other way
        table.append(dict(where=m["where"], paint=m["paint"], points=len(m["v"]), corners=int(f.size), v=put(m["v"].astype("<f4")), n=put(m["n"].astype("<f4")),
                          uv=put(m["t"].astype("<f4")), colour=put(col), custom=put(cus), index=put(f.astype("<i4").ravel())))
    solids = {}
    for where, so in s.solids.items():
        tris = np.concatenate(so.tris) if so.tris else np.zeros((0, 3, 3))
        solids[where] = dict(boxes=[dict(size=[round(float(v), 4) for v in a], at=[round(float(v), 4) for v in b], turn=[round(float(v), 6) for v in m.ravel()]) for a, b, m in so.boxes],
                             points=int(tris.shape[0] * 3), tris=put(tris[:, ::-1].astype("<f4").reshape(-1, 3)))
    head = json.dumps(dict(meshes=table, solids=solids)).encode()
    with open(os.path.join(out, "wreck.new"), "wb") as o:
        o.write(struct.pack("<4sI", b"WREK", len(head))); o.write(head); o.write(b" " * (-(8 + len(head)) % 4))
        for b in blobs:
            o.write(b)
    os.replace(os.path.join(out, "wreck.new"), os.path.join(out, "wreck.bin"))
    plan = dict(place={k: dict(turn=[float(v) for v in m.ravel()], move=[float(v) for v in t]) for k, (m, t) in PLACE.items()}, spots=s.spots, lamps=[dict(at=[float(v) for v in x], along=float(a), strong=float(b)) for x, a, b in s.lamps],
                cable=s.cable, hinges=s.hinges)
    json.dump(plan, open(os.path.join(out, "wreck.json"), "w"), indent=1)
    roof(os.path.join(out, "../../shaders/wreck_roof.gdshaderinc"))
    print("saved %.1f MB, %d boxes" % (os.path.getsize(os.path.join(out, "wreck.bin")) / 1e6, sum(len(v["boxes"]) for v in solids.values())))


def roof(path):
    """Tells the sea where it is indoors, so that it can be dark there."""
    rows = []
    for half, (x, f0, f1, y) in {"stern": (5.35, 0.3, 19.96, 9.97), "bow": (5.2, 43.4, 56.6, 7.45)}.items():
        m, t = PLACE[half]
        inv = np.hstack([m.T, (-m.T @ t)[:, None]])
        c = ", ".join("%.6f" % v for v in np.vstack([inv, [0, 0, 0, 1]]).T.ravel())
        rows.append("	p = (mat4(%s) * vec4(at, 1.0)).xyz;\n	in_here = max(in_here, step(abs(p.x), %.2f) * step(%.2f, -p.z) * step(-p.z, %.2f) * step(p.y, %.2f));\n"
                    % (", ".join("vec4(%s)" % ", ".join("%.6f" % v for v in col) for col in np.vstack([inv, [0, 0, 0, 1]]).T), x, f0, f1, y))
    with open(path, "w") as o:
        o.write("// Is this bit of sea inside the shipwreck? Written by tools/make_wreck.py, so don't change it here.\n\nfloat wreck_roof(vec3 at) {\n"
                "	if (abs(at.x - 150.0) > 45.0 || abs(at.z + 78.0) > 45.0) {\n		return 0.0;\n	}\n	float in_here = 0.0;\n	vec3 p;\n%s	return in_here;\n}\n" % "".join(rows))


if __name__ == "__main__":
    src, out, *more = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    os.makedirs(out, exist_ok=True)
    s = ship.Ship()
    s.lamps, s.cable, s.hinges = [], {}, {}
    ship.stern(s)
    ship.screw(s)
    ship.bow(s)
    rooms.fill(s, src, PLACE, bank_height)
    bank(s)
    save(s, bake(s, "quick" in more, os.path.join(out, "wreck.bin") if "again" in more else None), out)
