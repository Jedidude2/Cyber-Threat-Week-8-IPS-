#!/usr/bin/env python3
"""Makes the people of Container Town out of the two bodies that tools/make_people.py made: how they are built, their faces,
what they wear and what they carry. Each of them becomes one mesh with one paint, so that twenty of them cost what one player costs.

    python tools/make_folk.py                 writes game/workshop/models/folk.bin and folk.json, for workshop/build/residents.gd
    python tools/make_folk.py look nan tug    draws some of them, plainly, to /tmp/folk_look.png

The colours of every corner are written into the mesh. Its last number says which picture is under them: 0 skin, 1 clothes, 2 gear,
3 plain cloth. The second UV is the pattern on the cloth, and how old or freckled a face is.
Who they are is in tools/folk_people.py."""
import json, struct, sys, pathlib, zlib
import numpy as np

HERE = pathlib.Path(__file__).resolve().parent
MODELS = HERE.parent / "game/workshop/models"
SKIN, WEAR, GEAR, CLOTH = 0.0, 1.0, 2.0, 3.0
WOOD = (0.135, 0.938, 0.095, 0.03)      # u, v, how wide, how high, on the picture of gear
STRANDS = (0.775, 0.43, 0.20, 0.16)     # hair, on the picture of clothes
STRAW = (0.03, 0.905, 0.25, 0.065)
A = np.array


# ------------------------------------------------------------------ reading the bodies

def read(path):
    d = path.read_bytes()
    n = struct.unpack("<I", d[12:16])[0]
    j, bin_ = json.loads(d[20:20 + n]), d[28 + n:]

    def acc(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        t = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
        c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        return np.frombuffer(bin_, t, a["count"] * c, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c)

    s = j["skins"][0]
    names = [j["nodes"][i]["name"] for i in s["joints"]]
    at = -acc(s["inverseBindMatrices"]).reshape(-1, 4, 4)[:, 3, :3]
    up = [-1] * len(names)
    for k, i in enumerate(s["joints"]):
        for c in j["nodes"][i].get("children", []):
            if c in s["joints"]:
                up[s["joints"].index(c)] = k
    parts = {}
    for node in j["nodes"]:
        if "mesh" not in node:
            continue
        p = j["meshes"][node["mesh"]]["primitives"][0]
        q = p["attributes"]
        parts[node.get("name", j["meshes"][node["mesh"]]["name"])] = dict(p=acc(q["POSITION"]).astype(float), n=acc(q["NORMAL"]).astype(float), uv=acc(q["TEXCOORD_0"]).astype(float),
            c=acc(q["COLOR_0"]).astype(float)[:, :3], b=acc(q["JOINTS_0"]).astype(int), w=acc(q["WEIGHTS_0"]).astype(float), t=acc(p["indices"]).reshape(-1, 3).astype(int))
    return dict(names=names, up=up, at=at.astype(float), parts=parts, eyes=A(json.loads(path.with_suffix(".json").read_text())["eyes"]))


BODIES = {k: read(MODELS / f"body_{k}.glb") for k in "ab"}
GRIPS = json.loads((MODELS / "grips.json").read_text())


def rgb(h):
    """A colour from its hex, or as it is."""
    return A([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]) if isinstance(h, str) else A(h, float)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def normals(p, t):
    """Smooth ones, across the seams of the picture as well."""
    f = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    _, same = np.unique(np.round(p, 4), axis=0, return_inverse=True)
    same = same.reshape(-1)
    n = np.zeros((same.max() + 1, 3))
    for k in range(3):
        np.add.at(n, same[t[:, k]], f)
    return unit(n[same])


# ------------------------------------------------------------------ somebody being made

class Somebody:
    def __init__(self, body, look):
        self.body, self.look, self.from_ = body, look, BODIES[body]
        self.eye = self.from_["eyes"]
        self.bone = {n: i for i, n in enumerate(self.from_["names"])}
        self.ground = len(self.bone)
        self.bits = []
        self.guest = False

    def J(self, name):
        return self.from_["at"][self.bone[name]]

    def part(self, name):
        return self.from_["parts"][name]

    # -------------------------------------------------- pieces

    def add(self, p, t, uv, colour, kind, b=None, w=None, n=None, pattern=0.0, mark=0.0, face=False, real=False):
        p = A(p, float)
        m = len(p)
        c = np.broadcast_to(rgb(colour), (m, 3)).copy()
        if isinstance(b, str):
            b, w = np.full((m, 4), self.bone[b]), np.tile([1.0, 0, 0, 0], (m, 1))
        elif b is None:
            b, w = np.full((m, 4), self.ground), np.tile([1.0, 0, 0, 0], (m, 1))
        t = A(t, int).reshape(-1, 3)
        if n is None: # the outside is on the outside
            q = p[t] - p.mean(0)
            size = np.linalg.det(q).sum()
            if abs(size) < 0.25 * np.abs(np.linalg.det(q)).sum(): # not closed: away from the middle of the body
                f = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
                size = (f * (p[t].mean(1) * A([1, 0, 1]))).sum()
            if size < 0:
                t = t[:, ::-1]
        else: # each side the way it was told to face
            f = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
            wrong = (f * A(n)[t].sum(1)).sum(1) < 0
            t = np.where(wrong[:, None], t[:, ::-1], t)
        self.bits.append(dict(p=p, t=t, n=normals(p, t) if n is None else n, uv=A(uv, float), c=c, k=np.full(m, kind), q=np.stack([np.broadcast_to(pattern, (m,)), np.broadcast_to(mark, (m,))], 1).astype(float), b=A(b, int), w=A(w, float), face=face, real=real))
        return self.bits[-1]

    def take(self, name, cloth=(1, 1, 1), leather=(1, 1, 1), kind=WEAR, plain=False, pattern=0.0, out=0.0, where=None, mark=0.0, grow=None):
        """A part of the body or its clothes, in these colours. plain: without its own picture. out: metres further from the skin."""
        s = self.part(name)
        p, n, t = s["p"].copy(), s["n"], s["t"]
        if where is not None:
            keep = where(p)
            t = t[keep[t].all(1)]
        if out:
            p = p + normals(p, s["t"]) * out
        if grow is not None: # about its own middle
            middle = (p.min(0) + p.max(0)) / 2
            p = middle + (p - middle) * A(grow)
        skin, cloth, leather = [rgb(x) ** 2.2 for x in (self.look["skin"], cloth, leather)]
        c = s["c"]
        if self.guest: # only which of their own colours it is, 10 and up: skin, hair, shirt, leather, trousers
            what = 11.0 if name in ("Hair", "HairLow", "Beard", "Tail") else (14.0 if name.startswith(("work_trousers", "shorts", "legs_top")) else 12.0)
            pattern = np.where(c[:, 0] > 0.5, 10.0, np.where(c[:, 1] > 0.5, what, np.where(c[:, 2] > 0.5, 13.0, 0.0)))[np.unique(t)]
            skin = cloth = leather = A([1.0, 1, 1])
        tint = (c[:, :1] * skin + c[:, 1:2] * cloth + c[:, 2:3] * leather + np.maximum(1 - c.sum(1, keepdims=True), 0)) ** (1 / 2.2)
        uv = s["uv"]
        if plain:
            tint, uv, kind = np.broadcast_to(cloth ** (1 / 2.2), p.shape).copy(), self.wrap(p), CLOTH
        used = np.unique(t)
        new = np.full(len(p), -1)
        new[used] = np.arange(len(used))
        bit = self.add(p[used], new[t], uv[used], (1, 1, 1), kind, s["b"][used], s["w"][used], n[used] if not (out or grow is not None) else None, pattern, mark, face=name in ("SkinHead", "Hair", "HairLow", "Beard", "Tail", "cap", "palm_hat", "dive_mask"))
        bit["c"] = tint[used]
        return bit

    @staticmethod
    def wrap(p, r=0.16):
        """Round the body from the middle of the front to the middle of the back on both sides, so that there is no seam. One is a quarter of a metre."""
        return np.stack([np.abs(np.arctan2(p[:, 0], -p[:, 2] + 1e-6)) * r / 0.25, -p[:, 1] / 0.25], 1)

    def cling(self, p, names=("wetsuit", "shark_suit"), many=3):
        """The bones that the nearest bits of these parts hang on."""
        q = np.concatenate([self.part(n)["p"] for n in names])
        b = np.concatenate([self.part(n)["b"] for n in names])
        w = np.concatenate([self.part(n)["w"] for n in names])
        full = np.zeros((len(p), len(self.bone)))
        for i, x in enumerate(p):
            d = np.linalg.norm(q - x, axis=1)
            for j in np.argsort(d)[:many]:
                full[i, b[j]] += w[j] / (d[j] + 0.01)
        return self.four(full)

    @staticmethod
    def four(full):
        b = np.argsort(-full, axis=1)[:, :4]
        w = np.take_along_axis(full, b, 1)
        return b, w / w.sum(1, keepdims=True)

    def grid(self, rows, colour, kind=CLOTH, closed=False, both=False, **more):
        """A sheet from rows of points. closed: the last of each row joins the first. both: it has a back as good as its front."""
        P = A(rows, float)
        if both:
            self.grid(P, colour, kind, closed, **more)
            bit = self.bits[-1]
            self.bits.append(dict(bit, p=bit["p"] - bit["n"] * 0.003, n=-bit["n"], t=bit["t"][:, ::-1]))
            return self.bits[-1]
        r, c = P.shape[:2]
        if closed:
            P = np.concatenate([P, P[:, :1]], 1)
            c += 1
        t = []
        for i in range(r - 1):
            for j in range(c - 1):
                a = i * c + j
                t += [(a, a + 1, a + c), (a + 1, a + c + 1, a + c)]
        p = P.reshape(-1, 3)
        u = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[r // 2], axis=0), axis=1))]) / 0.25
        v = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[:, 0], axis=0), axis=1))]) / 0.25
        uv = more.pop("uv", None)
        if uv is None:
            uv = np.stack(np.meshgrid(u, v), -1).reshape(-1, 2)
        else: # a spot on one of the pictures: u, v, wide, high
            uv = A(uv)[:2] + np.stack(np.meshgrid(np.linspace(0, 1, c), np.linspace(0, 1, r)), -1).reshape(-1, 2) * A(uv)[2:]
        return self.add(p, t, uv, colour, kind, **more)

    def tube(self, points, r, colour, sides=8, flat=1.0, side=(1, 0, 0), ends=True, **more):
        """Along a line of points. r may differ from point to point. flat squashes it across "side"."""
        P = A(points, float)
        r = np.broadcast_to(A(r, float), (len(P),))
        way = unit(np.gradient(P, axis=0))
        x = unit(np.cross(way, np.cross(A(side, float) + 1e-6, way)))
        y = np.cross(way, x)
        a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
        rows = P[:, None] + (np.cos(a)[None, :, None] * x[:, None] + np.sin(a)[None, :, None] * flat * y[:, None]) * r[:, None, None]
        if ends:
            rows = np.concatenate([np.repeat(P[:1, None], sides, 1), rows, np.repeat(P[-1:, None], sides, 1)])
        if "w" in more and more["w"] is not None and not isinstance(more.get("b"), str): # given for each point
            k = sides + 1
            for q in ("b", "w"):
                v = A(more[q])
                if ends:
                    v = np.concatenate([v[:1], v, v[-1:]])
                more[q] = np.repeat(v, k, 0)
        return self.grid(rows, colour, closed=True, **more)

    def ring(self, middle, rx, rz, r, colour, tilt=0.0, sides=6, many=18, turn=None, **more):
        """A band that goes round. turn: a matrix for one that does not lie flat."""
        a = np.linspace(0, 2 * np.pi, many, endpoint=False)
        c = np.stack([np.sin(a) * rx, np.zeros(many), -np.cos(a) * rz], 1)
        out = np.stack([np.sin(a), np.zeros(many), -np.cos(a)], 1)
        q = np.linspace(0, 2 * np.pi, sides, endpoint=False)
        r = np.broadcast_to(A(r, float), (2,)) # across, and high
        rows = c[None] + np.cos(q)[:, None, None] * r[0] * out[None] + np.sin(q)[:, None, None] * r[1] * A([0, 1, 0])
        rows = np.concatenate([rows, rows[:1]])
        rows = rows @ self.about(tilt).T
        if turn is not None:
            rows = rows @ A(turn).T
        return self.grid(rows + A(middle), colour, closed=True, **more)

    @staticmethod
    def about(tilt, axis=0):
        c, s = np.cos(tilt), np.sin(tilt)
        return A([[1, 0, 0], [0, c, -s], [0, s, c]]) if axis == 0 else (A([[c, 0, s], [0, 1, 0], [-s, 0, c]]) if axis == 1 else A([[c, -s, 0], [s, c, 0], [0, 0, 1]]))

    def ball(self, middle, size, colour, many=10, turn=None, **more):
        size = np.broadcast_to(A(size, float), (3,))
        a, b = np.linspace(0, np.pi, many // 2 + 2), np.linspace(0, 2 * np.pi, many, endpoint=False)
        rows = np.stack([np.sin(a)[:, None] * np.sin(b), np.cos(a)[:, None] * np.ones(many), -np.sin(a)[:, None] * np.cos(b)], -1) * size
        if turn is not None:
            rows = rows @ A(turn).T
        return self.grid(rows + A(middle), colour, closed=True, **more)

    def box(self, middle, size, colour, turn=None, **more):
        """Six sides with corners of their own, so that they stay sharp."""
        p, t, n = [], [], []
        for axis in range(3):
            for s in (-1, 1):
                k = len(p)
                x, y = [i for i in range(3) if i != axis]
                for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    q = np.zeros(3)
                    q[axis], q[x], q[y] = s, a, b
                    p.append(q)
                    m = np.zeros(3)
                    m[axis] = s
                    n.append(m)
                t += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
        p, n = A(p) * A(size, float) / 2, A(n)
        uv = more.pop("uv", None)
        one = A([[0, 0], [1, 0], [1, 1], [0, 1]] * 6, float)
        uv = one * 0.6 if uv is None else A(uv)[:2] + one * A(uv)[2:]
        if turn is not None:
            p, n = p @ A(turn).T, n @ A(turn).T
        return self.add(p + A(middle), t, uv, colour, more.pop("kind", CLOTH), n=n, **more)

    def disc(self, middle, r, colour, way=(0, 0, -1), thick=0.006, many=12, **more):
        way = unit(A(way, float))
        return self.tube([A(middle) - way * thick / 2, A(middle) + way * thick / 2], r, colour, sides=many, side=(0, 1, 0) if abs(way[1]) < 0.9 else (1, 0, 0), **more)

    # -------------------------------------------------- clothes that hang

    def girth(self, y, names=("wetsuit",)):
        """Half as wide and half as deep as the body is at this height."""
        q = np.concatenate([self.part(n)["p"] for n in names])
        q = q[np.abs(q[:, 1] - y) < 0.03]
        return A([np.abs(q[:, 0]).max(), np.abs(q[:, 2]).max()]) if len(q) else A([0.15, 0.12])

    def skirt(self, top, bottom, colour, wide=1.0, gap=0.0, only_front=0.0, flare=0.06, out=0.0, rings=6, many=26, **more):
        """Round the hips and down, moving with the legs. gap: open at the front, in radians. only_front: this many radians of it, for an apron."""
        rows, b, w = [], [], []
        a = np.linspace(gap / 2, 2 * np.pi - gap / 2, many) if not only_front else np.linspace(-only_front / 2, only_front / 2, many)
        hip, knee, ankle = self.J("Hips")[1] - 0.02, self.J("ShinR")[1], self.J("FootR")[1]
        for y in np.linspace(top, bottom, rings):
            k = max(top - y, 0.0) / 0.5
            close = self.girth(max(y, 0.82)) + 0.010 # the body itself, down to the hips, and then straight down
            hips = self.girth(0.84) + 0.012
            close = np.maximum(close, hips) if y < 0.90 else close
            rx, rz = close * (1 + (wide - 1) * min(k * 4, 1)) + flare * k + out
            wave = 1 + (0.05 * np.cos(a * 7) * min(k * 1.4, 1.0) if not only_front else 0.0)
            x, z = np.sin(a) * rx * wave, -np.cos(a) * rz * wave
            rows.append(np.stack([x, np.full(many, y), z + 0.004], 1))
            leg = 0.86 * smooth(hip, knee + 0.05, A(y))
            low = 0.75 * smooth(knee + 0.04, ankle, A(y))
            right = smooth(-0.10, 0.10, x)
            full = np.zeros((many, len(self.bone)))
            full[:, self.bone["Hips"]] = 1 - leg
            for side, r in (("R", right), ("L", 1 - right)):
                full[:, self.bone["Thigh" + side]] = leg * (1 - low) * r
                full[:, self.bone["Shin" + side]] = leg * low * r
            up = smooth(hip, hip + 0.12, A(y))
            full[:, self.bone["Spine"]] = (1 - leg) * up
            full[:, self.bone["Hips"]] *= 1 - up
            q, v = self.four(full)
            b.append(q)
            w.append(v)
        return self.grid(rows, colour, b=np.concatenate(b), w=np.concatenate(w), closed=False, **more)

    def front(self, x, y, out=0.012, names=("work_shirt", "wetsuit")):
        """The point on the front of somebody dressed, this far out."""
        z = 0.0
        for n in names:
            q = self.part(n)["p"]
            near = np.hypot(q[:, 0] - x, q[:, 1] - y) < 0.045
            if near.any():
                z = min(z, q[near, 2].min())
        return A([x, y, z - out])

    def sheet_on_front(self, x0, x1, y0, y1, colour, out=0.012, nx=7, ny=6, narrow=0.0, **more):
        rows = []
        for y in np.linspace(y1, y0, ny):
            k = (y - y0) / (y1 - y0) * narrow
            rows.append([self.front(x, y, out) for x in np.linspace(x0 + k, x1 - k, nx)])
        rows = A(rows)
        rows[:, :, 2] = np.minimum(rows[:, :, 2], np.median(rows[:, :, 2], axis=1, keepdims=True) + 0.03)
        p = rows.reshape(-1, 3)
        b, w = self.cling(p)
        return self.grid(rows, colour, b=b, w=w, **more)

    # -------------------------------------------------- what hands hold

    def handle(self, how, side):
        """Where the handle of a thing is when a hand at rest has hold of it: a turn and a place. Its thumb end is at -z."""
        q = A(GRIPS[how]["seat"], float)
        x, y, z, w = q[:4] / np.linalg.norm(q[:4])
        R = A([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
        T = A(GRIPS["rest_frame"]["turn"], float).reshape(3, 3)
        B = (R @ T).T # handle = hand * inverse(seat * to_arm)
        o = -B @ q[4:7]
        if side == "L":
            F = np.diag([-1.0, 1, 1])
            B, o = F @ B @ F, F @ o
        return B, o + self.J("Hand" + side)

    def held(self, how, side, make):
        """make(self) adds things measured from the handle. They end up in that hand."""
        B, o = self.handle(how, side)
        first = len(self.bits)
        make(self)
        for bit in self.bits[first:]:
            bit["p"], bit["n"] = bit["p"] @ B.T + o, bit["n"] @ B.T
            bit["b"], bit["w"] = np.full((len(bit["p"]), 4), self.bone["Hand" + side]), np.tile([1.0, 0, 0, 0], (len(bit["p"]), 1))
            bit["real"] = True

    # -------------------------------------------------- their build

    def finish(self, build, face):
        f = self.from_
        names, up, J = f["names"], f["up"], f["at"]
        g = lambda k, d=1.0: build.get(k, d)
        s = g("tall")
        M = []
        for i, n in enumerate(names):
            if n in ("Hips", "Spine", "Chest"):
                m = np.diag([g("wide"), g("back"), g("deep", g("wide"))])
            elif n.startswith("Neck"):
                m = np.diag([g("neck"), g("neck_long", g("back")), g("neck")])
            elif n == "Head":
                m = np.eye(3) * g("head")
            elif n.startswith("Shoulder"):
                m = np.diag([g("shoulders", g("wide")), 1.0, g("wide")])
            elif n.startswith(("UpperArm", "Forearm", "Thigh", "Shin")):
                arm = n.startswith(("UpperArm", "Forearm"))
                child = {"UpperArm": "Forearm", "Forearm": "Hand", "Thigh": "Shin", "Shin": "Foot"}[n[:-1]] + n[-1]
                a = unit(J[names.index(child)] - J[i])
                thick, long = g("arms" if arm else "legs", g("wide")), g("arm_long" if arm else "leg_long")
                m = thick * (np.eye(3) - np.outer(a, a)) + long * np.outer(a, a)
            elif n.startswith(("Foot", "Toes")):
                m = np.eye(3) * g("feet")
            else:
                m = np.eye(3) * g("hands")
            M.append(m * s)
        N = np.zeros_like(J)
        for i in range(len(names)): # parents come first
            if up[i] < 0:
                N[i] = 0
            else:
                N[i] = N[up[i]] + M[up[i]] @ (J[i] - J[up[i]])
        foot = names.index("FootR")
        N[:, 1] += J[foot][1] * g("feet") * s - N[foot][1] # the soles on the ground
        N[names.index("Hips")][0] = 0
        M.append(np.eye(3))
        J0, N0 = np.vstack([J, np.zeros(3)]), np.vstack([N, np.zeros(3)])
        M = A(M)
        out = []
        belly, bum = g("belly", 0.0), g("bum", 0.0)
        for bit in self.bits:
            p = bit["p"]
            if bit["face"]:
                p = self.features(p, face)
            if belly or bum:
                body = np.isin(bit["b"], [self.bone[x] for x in ("Hips", "Spine", "Chest", "ThighR", "ThighL")])
                w = (bit["w"] * body).sum(1)
                hips = self.J("Hips")[1]
                ahead = smooth(0.02, -0.10, p[:, 2])
                k = np.exp(-((p[:, 1] - hips - 0.10) / 0.13) ** 2) * w
                p = p.copy()
                p[:, 2] -= belly * k * ahead
                p[:, 0] *= 1 + belly * 2.2 * k
                p[:, 2] += bum * np.exp(-((p[:, 1] - hips + 0.03) / 0.10) ** 2) * w * (1 - ahead)
            q = np.zeros_like(p)
            m = np.zeros_like(p)
            for k in range(4):
                b = bit["b"][:, k]
                w = bit["w"][:, k:k + 1]
                by = np.eye(3)[None] if bit["real"] else M[b] # what they hold does not grow with them
                q += w * (N0[b] + np.einsum("nij,nj->ni", np.broadcast_to(by, (len(p), 3, 3)), p - J0[b]))
                m += w * np.einsum("nij,nj->ni", np.broadcast_to(np.linalg.inv(by).transpose(0, 2, 1), (len(p), 3, 3)), bit["n"])
            if belly or bum or bit["face"]:
                m = m + (normals(p, bit["t"]) - normals(bit["p"], bit["t"]))
            out.append(dict(bit, p=q, n=unit(m)))
        out.sort(key=lambda bit: bool((bit["b"][:, 0] == self.ground).all())) # what stands on the ground comes last, it is a mesh of its own
        n = 0
        all_ = {k: np.concatenate([b[k] for b in out]) for k in ("p", "n", "uv", "c", "k", "q", "b", "w")}
        t = []
        for b in out:
            t.append(b["t"] + n)
            n += len(b["p"])
        all_["t"] = np.concatenate(t)
        all_["joints"] = N0
        ground = [bool((b["b"][:, 0] == self.ground).all()) for b in out]
        all_["own"] = sum(len(b["p"]) for b, g in zip(out, ground) if not g)
        all_["own_t"] = sum(len(b["t"]) for b, g in zip(out, ground) if not g)
        all_["eyes"] = N0[self.bone["Head"]] + M[self.bone["Head"]] @ (self.eye - J[self.bone["Head"]])
        return all_

    def features(self, p, face):
        """Moves the nose, jaw, cheeks and so on about. Amounts are in metres, or parts of one for the widths."""
        e = self.eye[1]
        p = p.copy()
        x, y, z = p.T
        near = lambda c, r: np.exp(-(((A([np.abs(x), y, z]).T - A(c)) / A(r)) ** 2).sum(1))
        d = np.zeros_like(p)
        if "nose" in face:
            k = near((0, e - 0.036, -0.158), (0.020, 0.024, 0.03))
            d += k[:, None] * A([0, -0.35, -1.0]) * face["nose"]
        if "nose_wide" in face:
            k = near((0, e - 0.044, -0.150), (0.030, 0.016, 0.03))
            d[:, 0] += k * x * face["nose_wide"]
        if "chin" in face:
            k = near((0, e - 0.122, -0.125), (0.032, 0.024, 0.04))
            d += k[:, None] * A([0, -0.5, -0.9]) * face["chin"]
        if "cheeks" in face:
            k = near((0.052, e - 0.052, -0.095), (0.026, 0.028, 0.045))
            d += k[:, None] * np.stack([np.sign(x) * 0.8, 0 * x, 0 * x - 0.6], 1) * face["cheeks"]
        if "brow" in face:
            k = near((0.028, e + 0.022, -0.140), (0.036, 0.013, 0.03))
            d[:, 2] -= k * face["brow"]
        if "ears" in face:
            k = near((0.10, e - 0.012, 0.0), (0.022, 0.035, 0.035))
            d[:, 0] += k * np.sign(x) * face["ears"]
            d[:, 1] += k * (y - (e - 0.012)) * face["ears"] * 14
        p += d
        low = smooth(e - 0.02, e - 0.12, p[:, 1]) * smooth(e - 0.22, e - 0.14, p[:, 1])
        p[:, 0] *= 1 + face.get("jaw", 0) * low
        p[:, 1] += np.where(p[:, 1] < e, (p[:, 1] - e) * face.get("long", 0), 0) * smooth(e - 0.24, e - 0.12, p[:, 1])
        p[:, 0] *= 1 + face.get("wide", 0) * smooth(e - 0.20, e - 0.10, p[:, 1])
        return p


# ------------------------------------------------------------------ drawing them plainly, to look at

def look(who, out, high=560):
    from PIL import Image
    pics = {}
    for k, f in ((SKIN, None), (WEAR, "body_wear"), (GEAR, "body_gear")):
        if f:
            pics[k] = np.asarray(Image.open(HERE.parent / f"game/assets/textures/{f}.webp").convert("RGB")) / 255
    wide = high * 5 // 9
    sheet = np.full((high, wide * 3 * len(who), 3), 0.75)
    for i, (m, body) in enumerate(who):
        pics[SKIN] = np.asarray(Image.open(HERE.parent / f"game/assets/textures/body_skin_{body}.webp").convert("RGB")) / 255
        for j, turn in enumerate((0.0, 0.9, 2.5)):
            c, s = np.cos(turn), np.sin(turn)
            R = A([[c, 0, s], [0, 1, 0], [-s, 0, c]])
            p, n = m["p"] @ R.T, m["n"] @ R.T
            size = (high - 20) / 2.05
            X, Y, Z = -p[:, 0] * size + wide / 2, high - 10 - p[:, 1] * size, p[:, 2]
            z = np.full((high, wide), 1e9)
            pic = np.full((high, wide, 3), 0.75)
            for a, b, d in m["t"]:
                x0, x1 = int(max(min(X[a], X[b], X[d]), 0)), int(min(max(X[a], X[b], X[d]) + 1, wide - 1))
                y0, y1 = int(max(min(Y[a], Y[b], Y[d]), 0)), int(min(max(Y[a], Y[b], Y[d]) + 1, high - 1))
                area = (X[b] - X[a]) * (Y[d] - Y[a]) - (X[d] - X[a]) * (Y[b] - Y[a])
                if x1 < x0 or y1 < y0 or abs(area) < 1e-9:
                    continue
                gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
                u = ((gx - X[a]) * (Y[d] - Y[a]) - (X[d] - X[a]) * (gy - Y[a])) / area
                v = ((X[b] - X[a]) * (gy - Y[a]) - (gx - X[a]) * (Y[b] - Y[a])) / area
                q = z[y0:y1 + 1, x0:x1 + 1]
                deep = Z[a] + u * (Z[b] - Z[a]) + v * (Z[d] - Z[a])
                ok = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (deep < q)
                if not ok.any():
                    continue
                q[ok] = deep[ok]
                u, v = u[ok][:, None], v[ok][:, None]
                uv = m["uv"][a] * (1 - u - v) + m["uv"][b] * u + m["uv"][d] * v
                tint = m["c"][a] * (1 - u - v) + m["c"][b] * u + m["c"][d] * v
                nn = m_n(n, a, b, d, u, v)
                k = m["k"][a]
                if k == CLOTH:
                    uv = A([0.147, 0.42]) + A([0.205, 0.117]) * np.abs(np.mod(uv * 0.5, 1) * 2 - 1)
                    tex = pics[WEAR]
                else:
                    tex = pics[k]
                g = tex[np.clip((uv[:, 1] * 1024).astype(int), 0, 1023), np.clip((uv[:, 0] * 1024).astype(int), 0, 1023)]
                light = np.clip(nn @ unit(A([-0.5, 0.7, -0.8])), 0, 1)[:, None] * 0.55 + 0.5
                pic[y0:y1 + 1, x0:x1 + 1][ok] = np.clip(g * tint * light, 0, 1)
            sheet[:, (i * 3 + j) * wide:(i * 3 + j + 1) * wide] = pic
    Image.fromarray((sheet * 255).astype("u1")).save(out)


def m_n(n, a, b, d, u, v):
    q = unit(n[a] * (1 - u - v) + n[b] * u + n[d] * v)
    return np.where(q[:, 2:] > 0, -q, q)


# ------------------------------------------------------------------ writing them down

def main():
    sys.path.insert(0, str(HERE))
    from folk_people import PEOPLE
    if len(sys.argv) > 1 and sys.argv[1] == "look":
        look([(PEOPLE[w](), PEOPLE[w].body) for w in sys.argv[2:]], "/tmp/folk_look.png")
        return
    data, book = bytearray(), {"people": {}}

    def put(a, t, fine=0):
        at = len(data)
        a = np.round(A(a, float) * fine) / fine if fine else a # round numbers pack far better
        data.extend(np.ascontiguousarray(a, t).tobytes())
        return [at, len(data) - at]

    for who in PEOPLE:
        m = PEOPLE[who]()
        colour = np.concatenate([np.clip(m["c"], 0, 1), m["k"][:, None] / 3.0], 1)
        book["people"][who] = {
            "body": PEOPLE[who].body, "corners": len(m["p"]), "own": m["own"], "own_t": m["own_t"], "p": put(m["p"], "<f4", 8192), "n": put(m["n"], "<f4", 256), "uv": put(m["uv"], "<f4", 4096), "uv2": put(m["q"], "<f4", 64),
            "c": put(colour, "<f4", 255), "b": put(m["b"], "<i4"), "w": put(m["w"], "<f4", 256), "t": put(m["t"][:, ::-1], "<i4"),
            "joints": [[round(float(x), 5) for x in j] for j in m["joints"]], "eyes": [round(float(x), 4) for x in m["eyes"]], "fixed": m["own"] < len(m["p"]), **PEOPLE[who].more}
        print("%-10s %5d corners %5d triangles, eyes at %.2f m" % (who, len(m["p"]), len(m["t"]), m["eyes"][1]))
    book["names"] = BODIES["a"]["names"] + ["Ground"]
    book["up"] = BODIES["a"]["up"] + [-1]
    assert BODIES["a"]["names"] == BODIES["b"]["names"] and BODIES["a"]["up"] == BODIES["b"]["up"]
    book["size"] = len(data)
    packed = zlib.compress(bytes(data), 9)
    (MODELS / "folk.bin").write_bytes(packed)
    (MODELS / "folk.json").write_text(json.dumps(book, separators=(",", ":")))
    print("%.2f MB, packed %.2f MB" % (len(data) / 1e6, len(packed) / 1e6))


if __name__ == "__main__":
    main()
