"""Makes the arms you see in front of you, and what they wear, as models that bend with their bones.

Usage:  python make_people.py <work folder from people_from_blender.py> <game folder> [arms] [grips] [bodies]
Shapes come from Blender's own Human Base Meshes. Clothes are laid over the skin, so they always fit, and one picture suits all.
"""
import itertools
import json
import os
import sys
import numpy as np
from scipy.interpolate import griddata
from scipy.spatial import cKDTree
import people_bones as PB
import people_grips as G
import people_kit as K
from people_kit import Piece, unit

FOUR = G.FOUR
SKIN, CLOTH, LEATHER, PLAIN = (1, 0, 0, 1), (0, 1, 0, 1), (0, 0, 1, 1), (0, 0, 0, 1)   # which of a person's colours a part takes


def links(polys, count):
    """Which points sit next to which."""
    from scipy.sparse import coo_matrix
    a = np.concatenate([p for p in polys])
    b = np.concatenate([p[1:] + p[:1] for p in polys])
    m = coo_matrix((np.ones(len(a) * 2), (np.r_[a, b], np.r_[b, a])), shape=(count, count)).tocsr()
    m.data[:] = 1
    return m


def rims(polys):
    """The open edges of a sheet, each as a closed loop of points in the order its faces run."""
    step = {}
    for p in polys:
        for a, b in zip(p, p[1:] + p[:1]):
            step[(a, b)] = 1
    after = {a: b for a, b in step if (b, a) not in step}
    out = []
    while after:
        a, b = after.popitem()
        loop = [a]
        while b != loop[0]:
            loop.append(b)
            b = after.pop(b)
        out.append(loop)
    return out


def rows(polys, start):
    """Counts rows of faces outwards from a line of points."""
    row, line, left, n = {}, set(start), set(range(len(polys))), 0
    while left:
        now = {i for i in left if line & set(polys[i])}
        if not now:
            break
        n += 1
        for i in now:
            row[i] = n
            line |= set(polys[i])
        left -= now
    return row


class Arm:
    """The right arm in the frame of its hand: wrist at 0, fingers along -z, thumb up, palm towards -x."""

    def __init__(self, src):
        self.src = src
        at = {n: (K.to_game(h), K.to_game(t), p) for n, (h, t, p) in PB.arm_bones(src.body).items()}
        wrist = at["Hand"][0]
        ahead = unit(np.mean([at[f + "1"][0] for f in FOUR], 0) - wrist)
        up = at["Index1"][0] - at["Little1"][0]
        up = unit(up - ahead * (up @ ahead))
        self.turn = np.stack([-np.cross(up, ahead), up, -ahead])
        self.wrist = wrist
        place = lambda x: (np.asarray(x) - wrist) @ self.turn.T
        at = {n: (place(h), place(t), p) for n, (h, t, p) in at.items()}
        elbow = at["Forearm"][0]
        # two more bones share out the twist of the forearm
        at["Twist"] = (elbow * 0.5, elbow * 0.25, "Forearm")
        at["Wrist"] = (np.zeros(3), at["Hand"][1] * 0.2, "Forearm")
        self.bones = K.Bones(at)
        self.v, self.n = place(src.v), src.n @ self.turn.T
        self.elbow, self.shoulder = elbow, at["UpperArm"][0]
        self.up_fore, self.up_upper = unit(elbow), unit(self.shoulder - elbow)
        self.long = np.linalg.norm(elbow)
        self._weights()
        self._cut()

    def _weights(self):
        b, src = self.bones, self.src
        w = np.zeros((len(self.v), len(b.names)))
        for n in b.names:
            if n + "R" in src.bone_names:
                w[:, b.at[n]] = src.w[:, src.bone_names.index(n + "R")]
        w[:, b.at["UpperArm"]] += np.clip(1 - w.sum(1), 0, 1)
        s = np.clip((self.v @ self.up_fore) / self.long, 0, 1)      # 0 at the wrist, 1 at the elbow
        k = np.clip((0.90 - s) / 0.78, 0, 1)
        fore = w[:, b.at["Forearm"]].copy()
        w[:, b.at["Forearm"]] = fore * np.clip(1 - 2 * k, 0, 1)
        w[:, b.at["Twist"]] = fore * (1 - np.abs(2 * k - 1))
        w[:, b.at["Wrist"]] = fore * np.clip(2 * k - 1, 0, 1)
        self.w = w / w.sum(1, keepdims=True)

    def _cut(self):
        """Which faces belong where."""
        src = self.src
        up = self.v @ self.up_fore
        mid = np.array([self.v[c].mean(0) for c in src.corner])
        above = (mid - self.elbow) @ self.up_upper
        self.faces = [i for i in np.where(np.isin(src.set, PB.ARM))[0] if src.set[i] != PB.UPPER_ARM or above[i] < 0.235]
        fine = ~np.isin(src.set, [PB.FOREARM, PB.UPPER_ARM])
        fine |= (src.set == PB.FOREARM) & (mid @ self.up_fore < 0.040)
        self.polys, self.uvs, home = src.polygons(self.faces, fine)
        self.home = np.array(home)
        self.set = src.set[self.home]
        self.mid = np.array([self.v[p].mean(0) for p in self.polys])
        self.up = self.mid @ self.up_fore
        self.island = self._islands()
        self.row = np.full(len(self.polys), 200)                     # rows of faces back from the first joint of each finger
        for f, (a, m, t, nail) in PB.FINGERS.items():
            mine = np.where(self.set == a)[0] if f != "Thumb" else np.where(self.set == m)[0]
            ahead = (m, t, nail) if f != "Thumb" else (t, nail)
            theirs = {p for i in np.where(np.isin(self.set, ahead))[0] for p in self.polys[i]}
            own = {p for i in mine for p in self.polys[i]}
            got = rows([self.polys[i] for i in mine], own & theirs)
            for k, i in enumerate(mine):
                self.row[i] = got.get(k, 100)
            self.row[np.isin(self.set, ahead)] = -1
        mine = np.where(self.set == PB.FOREARM)[0]                   # and up the arm from the wrist
        hand = {p for i in np.where(self.set == PB.HAND)[0] for p in self.polys[i]}
        got = rows([self.polys[i] for i in mine], hand & {p for i in mine for p in self.polys[i]})
        self.fore = np.full(len(self.polys), 0)
        for k, i in enumerate(mine):
            self.fore[i] = got[k]

    def _islands(self):
        """Which sheet of the flattened skin each face is on: 0 the back of the hand, 1 the palm, 2 the wrist, 3 the arm."""
        from scipy.sparse import coo_matrix
        from scipy.sparse.csgraph import connected_components
        c = np.concatenate([np.round(np.asarray(u) * 1e4).astype(np.int64) for u in self.uvs])
        _, spot = np.unique(c, axis=0, return_inverse=True)
        spot = spot.ravel()
        long = np.array([len(p) for p in self.polys])
        owner = np.repeat(np.arange(len(self.polys)), long)
        first = np.repeat(spot[np.r_[0, np.cumsum(long)[:-1]]], long)
        n, name = connected_components(coo_matrix((np.ones(len(spot)), (spot, first)), shape=(spot.max() + 1,) * 2))
        mine = name[spot[np.r_[0, np.cumsum(long)[:-1]]]]
        middle = np.array([np.mean(u, 0) for u in self.uvs])
        out = np.zeros(len(self.polys), int)
        for k in range(n):
            x, y = middle[mine == k].mean(0)
            out[mine == k] = 3 if x > 3 else (2 if self.set[mine == k][0] == PB.FOREARM else (0 if y > 0.5 else 1))
        del owner
        return out

    def take(self, which):
        k = np.where(which)[0]
        return [self.polys[i] for i in k], [self.uvs[i] for i in k]

    def fit(self, which, boxes):
        """Moves the sheets of a glove to their own boxes on another picture, all by the same scale. Gives a place for each face's corners."""
        k = np.where(which)[0]
        mine = {i: np.concatenate([hand_tile(self.uvs[j]) for j in k if self.island[j] == i]) for i in boxes}
        low, high = {i: q.min(0) for i, q in mine.items()}, {i: q.max(0) for i, q in mine.items()}
        scale = min(((b[2] - b[0]) / (high[i][0] - low[i][0]), (b[3] - b[1]) / (high[i][1] - low[i][1]))[x] for i, b in boxes.items() for x in (0, 1))
        move = {i: np.array([(b[0] + b[2]) / 2, (b[1] + b[3]) / 2]) - (low[i] + high[i]) / 2 * scale for i, b in boxes.items()}
        self.fitted = scale, move                                   # paint_people.py goes the other way with this
        return [hand_tile(self.uvs[j]) * scale + move[self.island[j]] for j in k], scale

    # the skin as a tube: how far out it is at any height up the arm and any way round it
    def axis(self, s):
        """The middle line of the arm and its direction, s metres up from the wrist."""
        s = np.asarray(s, float)
        k = np.clip((s - self.long + 0.05) / 0.10, 0, 1)
        k = k * k * (3 - 2 * k)
        way = self.up_fore + (self.up_upper - self.up_fore) * k[..., None]
        way /= np.linalg.norm(way, axis=-1, keepdims=True)
        p = np.where((s < self.long)[..., None], self.up_fore * s[..., None], self.elbow + self.up_upper * (s - self.long)[..., None])
        return p, way

    def frame(self, s):
        p, way = self.axis(s)
        back = np.array([1.0, 0, 0]) - way * way[..., :1]
        back /= np.linalg.norm(back, axis=-1, keepdims=True)
        return p, way, back, np.cross(way, back)                    # the last points to the little finger's side

    def _tube(self):
        k = np.unique(np.concatenate([self.polys[i] for i in np.where(np.isin(self.set, (PB.HAND, PB.FOREARM, PB.UPPER_ARM)))[0]]))
        q = self.v[k]
        s = q @ self.up_fore
        far = (q - self.elbow) @ self.up_upper
        s = np.where(s > self.long - 0.02, np.where(far > 0, self.long + far, s), s)
        for _ in range(8):                                           # walk each point to its own height on the bent line
            p, way, _, _ = self.frame(s)
            s = s + np.einsum("ij,ij->i", q - p, way) * 0.7
        p, way, back, side = self.frame(s)
        d = q - p
        a = np.arctan2(np.einsum("ij,ij->i", d, side), np.einsum("ij,ij->i", d, back))
        self.tube_points = np.concatenate([np.stack([s / 0.03, a + o], 1) for o in (-2 * np.pi, 0, 2 * np.pi)])
        self.tube_far = np.tile(np.linalg.norm(d, axis=1), 3)

    def radius(self, s, a):
        if not hasattr(self, "tube_far"):
            self._tube()
        a = (np.asarray(a) + np.pi) % (2 * np.pi) - np.pi
        return griddata(self.tube_points, self.tube_far, (np.asarray(s) / 0.03, a), method="linear", fill_value=0.045)

    def spot(self, s, a, far):
        """A place on the arm: height, way round, and distance out from the skin."""
        p, way, back, side = self.frame(s)
        r = self.radius(s, a) + far
        return p + (back * np.cos(a)[..., None] + side * np.sin(a)[..., None]) * r[..., None]

    def near_weights(self, v, only=None):
        """Weights for something laid over the skin, from the skin under it."""
        k = np.unique(np.concatenate(self.polys))
        if only is not None:
            k = k[only[k]]
        d, i = cKDTree(self.v[k]).query(v, k=6)
        near = 1 / np.maximum(d, 1e-4) ** 2
        w = np.einsum("ni,nib->nb", near, self.w[k][i])
        return w / w.sum(1, keepdims=True)


def grid(v, uv, closed=True):
    """A sheet of rows by columns. When closed, the last column stands where the first does and only its place on the picture differs."""
    r, c = v.shape[:2]
    f = []
    for i in range(r - 1):
        for j in range(c - 1):
            a, b, d, e = i * c + j, i * c + j + 1, (i + 1) * c + j + 1, (i + 1) * c + j
            f += [(a, b, d), (a, d, e)]
    f = np.array(f)
    p = v.reshape(-1, 3)
    same = np.arange(len(p))
    if closed:
        same = same.reshape(r, c)
        same[:, -1] = same[:, 0]
        same = same.ravel()
    n = K.normals(p, same[f])[same]
    return p, n, uv.reshape(-1, 2), f


def outward(p, f, middle):
    """Turns the faces round if they look inwards."""
    a, b, c = p[f[:, 0]], p[f[:, 1]], p[f[:, 2]]
    return f if (np.cross(b - a, c - a) * ((a + b + c) / 3 - middle((a + b + c) / 3))).sum() > 0 else f[:, ::-1]


def tube(arm, heights, far, box, colour, around=26, start=-np.pi, weight=None, span=2 * np.pi):
    """A sleeve: rows at these heights up the arm, "far" (rows by columns, or one for each row) out from the skin.
    box is its place on the picture: left, bottom, right, top."""
    a = start + span * np.arange(around + 1) / around
    s, far = (np.asarray(x, float) for x in (heights, far))
    s, far, a2 = np.broadcast_arrays(s[:, None] if s.ndim == 1 else s, far[:, None] if far.ndim == 1 else far, a[None])
    v = arm.spot(s, a2, far)
    along = np.r_[0, np.cumsum(np.linalg.norm(np.diff(v.mean(1), axis=0), axis=1) + np.abs(np.diff(far.mean(1))))]
    u = np.stack(np.broadcast_arrays(box[0] + (box[2] - box[0]) * np.arange(around + 1) / around,
                                     (box[1] + (box[3] - box[1]) * along / along[-1])[:, None]), -1)
    p, n, uv, f = grid(v, u, span > 6.28)
    g = outward(p, f, lambda q: arm.axis(q @ arm.up_fore)[0])
    if g is not f and (g != f).any():
        n = -n
    w = arm.near_weights(p) if weight is None else weight(p)
    return Piece(p, n, uv, colour, w, g)


# ---------------------------------------------------------------- where things go on the pictures

def hand_tile(u):
    """The bodies keep the right hand and the right arm on their own sheets. This puts both on one picture."""
    u = np.array(u, float)
    if u[..., 0].mean() < 3:
        return u - [2, 0]
    return np.stack([(u[..., 0] - 3 - 0.16) * 0.46 + 0.625, (u[..., 1] - 0.03) * 0.46 + 0.565], -1)


# ---------------------------------------------------------------- skin

def skin(arm):
    """Four parts, so that whatever is under clothes can be left out."""
    tip_cut = np.where(arm.set == 85, 3, 2)
    tips = arm.row < 200
    under = arm.row >= tip_cut + 1
    parts = {"SkinTips": tips & ~under, "SkinPalm": (np.isin(arm.set, (PB.HAND, 84)) | (tips & under)) | (arm.fore == 1),
             "SkinFore": (arm.fore > 1) & (arm.up < 0.150)}
    parts["SkinElbow"] = ~(parts["SkinTips"] | parts["SkinPalm"] | parts["SkinFore"])
    out = {}
    for name, k in parts.items():
        polys, uvs = arm.take(k)
        out[name] = K.fan(polys, [hand_tile(u) for u in uvs], arm.v, arm.n, arm.w, SKIN)
    return out


# ---------------------------------------------------------------- gloves

def shell(arm, which, thick, calm, rim_out=0.0010, rim_in=0.0045, lift=None):
    """Lays a glove over the hand. calm: how many times to smooth away the detail of the skin under it."""
    polys, uvs = arm.take(which)
    used = np.unique(np.concatenate(polys))
    m = links(polys, len(arm.v))[used][:, used]
    many = np.asarray(m.sum(1)).ravel()
    edge_loops = rims(polys)
    at = {p: i for i, p in enumerate(used)}
    edge = np.zeros(len(used), bool)
    for loop in edge_loops:
        edge[[at[p] for p in loop]] = True
    v = arm.v[used].copy()
    for _ in range(calm):
        to = (m @ v) / many[:, None]
        v = np.where(edge[:, None], v, v + (to - v) * 0.5)
    tri = np.array([(at[p[0]], at[p[i]], at[p[i + 1]]) for p in polys for i in range(1, len(p) - 1)])
    n = K.normals(v, tri)
    far = np.full(len(used), thick) if lift is None else thick + lift(arm.v[used])
    v = v + n * far[:, None]
    skin_v, skin_n = arm.v[used], arm.n[used]
    low = np.einsum("ij,ij->i", v - skin_v, skin_n)
    v += skin_n * np.maximum(far * 0.8 - low, 0)[:, None]
    n = K.normals(v, tri)
    p, q = arm.v.copy(), arm.n.copy()
    p[used], q[used] = v, n
    body = (polys, uvs)
    extra = []
    for loop in edge_loops:                                          # the cut edge, so you can see how thick the leather is
        k = [at[x] for x in loop]
        a, na, sk, sn = v[k], n[k], skin_v[k], skin_n[k]
        away = a - np.mean([v[at[x]] for f in polys if set(f) & set(loop) for x in f], 0)
        ahead = unit(np.cross(a - a.mean(0), np.roll(a, -1, 0) - a).sum(0))
        ahead = ahead if (away @ ahead).mean() > 0 else -ahead
        b = a + na * 0.0005 + ahead * rim_out
        c = sk + sn * 0.0002 - ahead * rim_in
        extra.append((loop, a, na, b, c, ahead))
    return p, q, body, extra


def finish_shell(arm, made, colour, uvs, hem=0.010):
    p, q, (polys, _), extra = made
    piece = K.fan(polys, uvs, p, q, arm.w, colour)
    for loop, a, na, b, c, ahead in extra:
        n = len(loop)
        # find where this edge is on the picture, and run the hem a little way past it
        corner = {}
        for poly, u in zip(polys, uvs):
            for i, x in enumerate(poly):
                corner[(x, poly[(i + 1) % len(poly)])] = (u[i], u[(i + 1) % len(poly)], np.mean(u, 0))
        v, nn, uv, w, f = [], [], [], [], []
        for i in range(n):
            j = (i + 1) % n
            u0, u1, mid = corner[(loop[i], loop[j])]
            out = (u0 + u1) / 2 - mid
            t = u1 - u0
            out = unit(out - t * (out @ t) / max(t @ t, 1e-12))
            k = len(v)
            side = [unit(ahead + na[x] * 0.8) for x in (i, j)]
            back = [unit(ahead - na[x] * 0.4) for x in (i, j)]
            v += [a[i], a[j], b[i], b[j], c[i], c[j]]
            nn += [na[i], na[j], side[0], side[1], back[0], back[1]]
            uv += [u0, u1, u0 + out * hem * 0.35, u1 + out * hem * 0.35, u0 + out * hem, u1 + out * hem]
            w += [arm.w[loop[i]], arm.w[loop[j]]] * 3
            f += [(k + 1, k, k + 2), (k + 1, k + 2, k + 3), (k + 3, k + 2, k + 4), (k + 3, k + 4, k + 5)]
        f = np.array(f)
        v = np.array(v)
        fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        if (fn * np.array(nn)[f].mean(1)).sum() < 0:
            f = f[:, ::-1]
        piece = piece + Piece(v, nn, uv, colour, w, f)
    return piece


def work_glove(arm):
    cut = np.where(arm.set == 85, 3, 2)
    which = (np.isin(arm.set, (PB.HAND, 84)) | ((arm.row > cut) & (arm.row < 200))) | ((arm.fore > 0) & (arm.fore < 3))
    uvs, _ = arm.fit(which, GEAR["glove"])
    piece = finish_shell(arm, shell(arm, which, 0.0022, 5), LEATHER, uvs)
    # the strap that pulls it tight, and its tab on the back of the wrist
    lift = 0.0022
    strap = tube(arm, [-0.0035, -0.004, -0.0025, 0.0125, 0.0140, 0.0135], [lift, lift + 0.0014, lift + 0.0019, lift + 0.0019, lift + 0.0014, lift], GEAR["strap"], LEATHER, 24)
    tab = tube(arm, [-0.0020, -0.0022, -0.0005, 0.0105, 0.0122, 0.0120], np.outer([0.0018, 0.0034, 0.0040, 0.0040, 0.0034, 0.0018], np.ones(9)) + lift, GEAR["tab"], LEATHER, 8, -0.35, span=1.5)
    return piece + strap + tab


# ---------------------------------------------------------------- sleeves

def folds(marks):
    """Creases in cloth. Each mark is a crease: height, way round, length, lean, width, depth. Lean 0 runs round the arm."""
    marks = np.array(marks, float)

    def at(s, a, r=0.043):
        out = np.zeros(np.broadcast(s, a).shape)
        for h, w, long, lean, wide, deep in marks:
            x = ((np.asarray(a) - w + np.pi) % (2 * np.pi) - np.pi) * r
            y = np.asarray(s) - h - 0.12 * long * (x / long) ** 2
            c, d = np.cos(lean), np.sin(lean)
            along, over = x * c + y * d, -x * d + y * c
            out += deep * np.exp(-(over / wide) ** 2) * np.clip(1.15 - (2 * along / long) ** 2, 0, 1)
        return out
    return at


SHIRT = folds([(0.176, 0.4, 0.13, 0.12, 0.0065, 0.0050), (0.190, 2.6, 0.12, -0.20, 0.0070, 0.0055), (0.197, -1.4, 0.13, 0.28, 0.0070, 0.0050), (0.208, 0.9, 0.12, -0.25, 0.0075, 0.0055),
               (0.216, -2.6, 0.12, 0.15, 0.0070, 0.0060), (0.226, -0.4, 0.13, 0.22, 0.0080, 0.0055), (0.233, 1.9, 0.11, -0.30, 0.0070, 0.0055), (0.246, 3.0, 0.13, 0.10, 0.0080, 0.0055),
               (0.250, -1.6, 0.12, -0.25, 0.0080, 0.0050), (0.262, 0.6, 0.14, 0.25, 0.0085, 0.0050), (0.182, -0.6, 0.05, 0.9, 0.0050, 0.0035), (0.240, 0.7, 0.06, 1.0, 0.0055, 0.0035),
               (0.285, 2.4, 0.13, 0.3, 0.0100, 0.0050), (0.310, -0.6, 0.14, -0.3, 0.0120, 0.0050), (0.350, 1.4, 0.14, 0.4, 0.0140, 0.0050), (0.400, -2.0, 0.15, -0.3, 0.0150, 0.0050)])


SLEEVE_ROLL = [(0.1400, 0.0012), (0.1262, 0.0018), (0.1228, 0.0048), (0.1246, 0.0088), (0.1320, 0.0106), (0.1450, 0.0108), (0.1570, 0.0100), (0.1612, 0.0082), (0.1622, 0.0052)]
SLEEVE_UP = [0.1675, 0.1735, 0.180, 0.187, 0.194, 0.201, 0.209, 0.217, 0.225, 0.234, 0.243, 0.253, 0.264, 0.277, 0.292, 0.312, 0.338, 0.370, 0.410, 0.460]


def sleeve_rows():
    """Height and distance from the skin of each row, for the painter."""
    return np.array([h for h, _ in SLEEVE_ROLL] + SLEEVE_UP), np.array([f for _, f in SLEEVE_ROLL] + [0.0048 + 0.0035 * min(1, k / 3) for k in range(len(SLEEVE_UP))])


def shirt_sleeve(arm):
    """A work shirt with the sleeve rolled up to below the elbow."""
    a = -np.pi + 2 * np.pi * np.arange(27) / 26
    wave = 0.0022 * np.sin(a + 0.6) + 0.0012 * np.sin(2 * a + 2.0)
    puff = 0.0010 * np.sin(3 * a + 1.0)
    roll, body = SLEEVE_ROLL, SLEEVE_UP
    s = np.array([h + wave for h, _ in roll] + [np.full(27, h) for h in body])
    far = np.array([f + puff * (f > 0.004) for _, f in roll] + [0.0048 + 0.0035 * min(1, k / 3) + SHIRT(np.full(27, h), a) for k, h in enumerate(body)])
    return tube(arm, s, far, GEAR["shirt"], CLOTH, 26)


def mesh_glove(arm):
    """Steel rings on the back, rubber on the palm, and a wide cuff."""
    which = (arm.row < 200) | np.isin(arm.set, (PB.HAND, 84)) | ((arm.fore > 0) & (arm.fore < 4))
    uvs, _ = arm.fit(which, SUIT["mitt"])
    piece = finish_shell(arm, shell(arm, which, 0.0030, 4), PLAIN, uvs)
    h = [0.0060, 0.0050, 0.0100, 0.0260, 0.0420, 0.0580, 0.0700, 0.0705, 0.0600]
    f = [0.0030, 0.0060, 0.0078, 0.0100, 0.0130, 0.0165, 0.0200, 0.0170, 0.0120]
    return piece + tube(arm, h, f, SUIT["cuff"], PLAIN, 24)


def suit_sleeve(arm, thick, box):
    """Neoprene to the wrist, with a few soft creases at the elbow."""
    h = np.array([0.0150, 0.0140, 0.0180, 0.035, 0.055, 0.075, 0.095, 0.115, 0.135, 0.152, 0.167, 0.180, 0.192, 0.204, 0.216, 0.228, 0.241, 0.256, 0.275, 0.300, 0.335, 0.375, 0.415, 0.460])
    a = -np.pi + 2 * np.pi * np.arange(27) / 26
    far = np.array([0.0006, thick * 0.8] + [thick] * (len(h) - 2))[:, None] + SHIRT(h[:, None], a[None]) * 0.28 * (h[:, None] > 0.15)
    return tube(arm, h, far, SUIT[box], PLAIN, 26)


def tyre_guard(arm):
    """A strip of old tyre tied round the forearm."""
    h, f = [0.0480, 0.0470], [0.0010, 0.0080]
    for k in range(9):
        at = 0.050 + k * 0.0158
        h += [at, at + 0.0105, at + 0.0115, at + 0.0150]
        f += [0.0125, 0.0125, 0.0085, 0.0085]
    h += [0.1930, 0.1940]
    f += [0.0080, 0.0010]
    return tube(arm, h, f, SUIT["tyre"], PLAIN, 24)


# ---------------------------------------------------------------- worn on the wrist

def hard(v, f, uv, colour, w, limit=38):
    """A Piece whose edges stay sharp where faces meet at more than "limit" degrees. uv is for each corner of each face."""
    v, f = np.asarray(v, float), np.asarray(f, int)
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    u = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-15)
    _, same = np.unique(np.round(v, 6), axis=0, return_inverse=True)
    same = same.ravel()
    touch = {}
    for i, t in enumerate(f):
        for x in t:
            touch.setdefault(same[x], []).append(i)
    c = np.cos(np.radians(limit))
    out = []
    for i, t in enumerate(f):
        for x in t:
            k = np.array(touch[same[x]])
            out.append(unit(n[k[u[k] @ u[i] >= c]].sum(0) + n[i] * 1e-6))
    return Piece(v[f].reshape(-1, 3), out, np.asarray(uv, float).reshape(-1, 2), colour, np.tile(w, (len(f) * 3, 1)), np.arange(len(f) * 3).reshape(-1, 3))


def lathe(profile, sides, box, wobble=None):
    """A turned shape standing on y = 0. profile: (radius, height) from the bottom. Gives points, faces and corner places on the picture."""
    v, f, u = [], [], []
    long = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.array(profile), axis=0), axis=1))]
    long = long / long[-1]
    for r, h in profile:
        for k in range(sides):
            a = 2 * np.pi * k / sides
            q = r * (wobble(a, h) if wobble else 1)
            v.append((q * np.cos(a), h, q * np.sin(a)))
    for i in range(len(profile) - 1):
        for k in range(sides):
            j = (k + 1) % sides
            a, b, c, d = i * sides + k, i * sides + j, (i + 1) * sides + j, (i + 1) * sides + k
            x0, x1 = box[0] + (box[2] - box[0]) * k / sides, box[0] + (box[2] - box[0]) * (k + 1) / sides
            y0, y1 = (box[1] + (box[3] - box[1]) * long[q] for q in (i, i + 1))
            f += [(a, d, c), (a, c, b)]
            u += [((x0, y0), (x0, y1), (x1, y1)), ((x0, y0), (x1, y1), (x1, y0))]
    return np.array(v), np.array(f), np.array(u)


def disc(r, h, sides, box):
    v = np.array([(r * np.cos(2 * np.pi * k / sides), h, r * np.sin(2 * np.pi * k / sides)) for k in range(sides)] + [(0, h, 0)])
    f = np.array([(sides, (k + 1) % sides, k) for k in range(sides)])
    place = lambda p: (box[0] + (box[2] - box[0]) * (0.5 + 0.5 * p[0] / r), box[1] + (box[3] - box[1]) * (0.5 - 0.5 * p[2] / r))
    return v, f, np.array([[place(v[x]) for x in t] for t in f])


def block(size, at, box, turn=np.eye(3)):
    x, y, z = np.array(size) / 2
    v = np.array([(a * x, b * y, c * z) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]) @ turn.T + at
    q = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    f = [t for a, b, c, d in q for t in ((a, b, c), (a, c, d))]
    l, b, r, t = box
    u = [((l, b), (r, b), (r, t)), ((l, b), (r, t), (l, t))] * 6
    return v, np.array(f), np.array(u)


def seat_on(arm, s, a, far):
    """Stands something on the arm: a place, and a turn that takes its y outwards and its z up the arm."""
    p = arm.spot(np.array([s]), np.array([a]), np.array([far]))[0]
    q, way, back, side = (x[0] for x in arm.frame(np.array([s])))
    out = back * np.cos(a) + side * np.sin(a)
    return p, np.stack([np.cross(out, way), out, way], 1)


def rigid(arm, bone):
    w = np.zeros(len(arm.bones.names))
    w[arm.bones.at[bone]] = 1
    return w


def watch(arm):
    """A chunky dive watch, face on the back of the wrist."""
    w, at = rigid(arm, "Wrist"), 0.0455
    strap = tube(arm, [at - 0.0105, at - 0.0115, at - 0.0100, at + 0.0100, at + 0.0115, at + 0.0105], [0.0002, 0.0022, 0.0034, 0.0034, 0.0022, 0.0002], GEAR["band"], PLAIN, 24,
                 weight=lambda p: np.tile(w, (len(p), 1)))
    p, turn = seat_on(arm, at, 0.0, 0.0012)
    out = strap
    notch = lambda a, h: 1 + 0.028 * (np.sin(a * 16) > 0) * (h > 0.0068)
    parts = [lathe([(0.0135, -0.002), (0.0192, 0.0005), (0.0202, 0.003), (0.0202, 0.0062), (0.0192, 0.0066), (0.0205, 0.0072), (0.0205, 0.0098), (0.0186, 0.0106), (0.0152, 0.0104), (0.0148, 0.0088)], 32, GEAR["case"], notch),
             disc(0.0150, 0.0088, 32, GEAR["dial"]),
             block((0.0052, 0.0048, 0.0060), (0.0, 0.0044, -0.0222), GEAR["steel"])]
    for x in (-1, 1):
        parts.append(block((0.0075, 0.0060, 0.0215), (x * 0.0196, 0.0018, 0.0), GEAR["steel"], K.about((0, 0, 1), -x * 0.42)))
    for v, f, u in parts:
        out = out + hard(v @ turn.T + p, f, u, PLAIN, w)
    return out


def cord(arm):
    """A plaited cord round the other wrist, with its knot."""
    w, at, sides = rigid(arm, "Wrist"), 0.0440, 40
    a = -np.pi + 2 * np.pi * np.arange(sides + 1) / sides
    plait = np.cos(a * 20)
    s, far = [], []
    for k, (h, f) in enumerate([(-0.0042, 0.0004), (-0.0050, 0.0022), (-0.0026, 0.0042), (0.0, 0.0036), (0.0026, 0.0042), (0.0050, 0.0022), (0.0042, 0.0004)]):
        bump = plait * (1 if h < 0 else -1) * (0.0009 if abs(h) > 0.001 else 0.0)
        s.append(at + h * (1 + 0.10 * plait * (1 if h < 0 else -1)) + 0.0015 * np.sin(a))
        far.append(f + bump + 0.0004)
    out = tube(arm, np.array(s), np.array(far), GEAR["cord"], PLAIN, sides, weight=lambda p: np.tile(w, (len(p), 1)))
    p, turn = seat_on(arm, at, 0.75, 0.0040)
    v, f, u = lathe([(0.0006, -0.0026), (0.0032, -0.0021), (0.0043, 0.0), (0.0032, 0.0021), (0.0006, 0.0026)], 8, GEAR["knot"])
    out = out + hard(v @ turn.T + p, f, u, PLAIN, w, 80)
    for lean, long in ((-0.35, 0.012), (0.55, 0.015)):
        t = turn @ K.about((0, 1, 0), lean) @ K.about((0, 0, 1), np.pi / 2 + 0.10)
        v, f, u = lathe([(0.0014, 0.0), (0.0015, long * 0.5), (0.0016, long * 0.84), (0.0021, long), (0.0004, long * 1.02)], 6, GEAR["knot"])
        out = out + hard(v @ t.T + p, f, u, PLAIN, w, 60)
    return out


# ---------------------------------------------------------------- everything on one picture each

GEAR = {  # left, bottom, right, top on the picture of gear
    "glove": {0: (0.012, 0.572, 0.508, 0.988), 1: (0.012, 0.145, 0.508, 0.561), 2: (0.012, 0.012, 0.508, 0.134)},
    "shirt": (0.52, 0.60, 0.985, 0.985), "strap": (0.52, 0.525, 0.985, 0.585), "tab": (0.52, 0.455, 0.66, 0.515), "band": (0.52, 0.375, 0.985, 0.440),
    "case": (0.52, 0.300, 0.985, 0.360), "dial": (0.70, 0.10, 0.88, 0.28), "steel": (0.90, 0.22, 0.98, 0.28), "cord": (0.52, 0.030, 0.985, 0.085), "knot": (0.52, 0.10, 0.68, 0.20),
}

SUIT = {  # and on the one of diving things and armour
    "mitt": {0: (0.012, 0.560, 0.500, 0.990), 1: (0.012, 0.120, 0.500, 0.550), 2: (0.012, 0.012, 0.500, 0.108)},
    "cuff": (0.52, 0.86, 0.985, 0.985), "wetsuit": (0.52, 0.56, 0.985, 0.84), "shark_suit": (0.52, 0.28, 0.985, 0.54), "tyre": (0.52, 0.015, 0.985, 0.26),
}


# ---------------------------------------------------------------- how the hand holds things

def grips(arm):
    k = np.unique(np.concatenate([arm.polys[i] for i in np.where(arm.set != PB.UPPER_ARM)[0]]))
    at = {p: i for i, p in enumerate(k)}
    tris = np.array([(at[p[0]], at[p[i]], at[p[i + 1]]) for p, s in zip(arm.polys, arm.set) if s != PB.UPPER_ARM for i in range(1, len(p) - 1)])
    v, n, w = arm.v[k], arm.n[k], arm.w[k]
    nail = unit(arm.n[np.unique(np.concatenate([arm.polys[i] for i in np.where(arm.set == 87)[0]]))].mean(0))
    hand = G.Hand(arm.bones, v, w, nail)
    hand.find_pad(n)
    out = {}
    flat = (np.eye(3), np.array([0.016, 0.002, 0.060]))              # seen from the middle of the palm, fingers along -z
    up = np.array([[0, 1.0, 0], [-1, 0, 0], [0, 0, 1]])              # the same with the palm up
    first = None
    for i, lean in enumerate((6, 22, 36)):                            # a little thinner than most handles, so that the fingers sink in and look closed
        pose, middle, way = G.wrap(hand, 0.0138, lean, tris, first=first)
        first = first or pose["Thumb"]
        out["hold_%d" % i] = (pose, G.frame(middle, way))
    small = {f: (a + 6, m + 14, t + 8) for f, (a, m, t) in G.LIKE.items()}
    pose, middle, way = G.wrap(hand, 0.0125, 14, tris, like=small, downs=(-0.072, -0.078, -0.084), first=first, thumb_at=0.024)
    out["fist"] = (pose, G.frame(middle, way))
    some = {"Index": (38, 50, 30), "Middle": (46, 54, 34), "Ring": (54, 54, 34), "Little": (62, 48, 32)}
    pose, middle, way = G.wrap(hand, 0.0225, 14, tris, like=some, downs=(-0.068, -0.076, -0.084), first=(24, -6, 8, 20, -8), thumb_at=0.034, thumb_like=(20, -4, 6, 18, 0), pull=(0.4, 1, 1))
    out["fore"] = (pose, G.frame(middle, way))
    wide = {"Index": (24, 42, 24), "Middle": (30, 46, 28), "Ring": (36, 46, 28), "Little": (42, 42, 26)}
    pose, middle, way = G.wrap(hand, 0.0350, 16, tris, like=wide, downs=(-0.070, -0.078, -0.086), first=(24, -6, 8, 20, -8), thumb_at=0.036, thumb_like=(20, -4, 6, 18, 0), pull=(0.5, 1, 1))
    out["thick"] = (pose, G.frame(middle, way))
    out["rest"] = ({"Index": (-2, 12, 20, 12), "Middle": (0, 19, 25, 14), "Ring": (4, 25, 28, 16), "Little": (14, 28, 28, 16), "Thumb": (10, 6, 8, 12, 0)}, flat)
    out["open"] = ({"Index": (-1, -4, -10, -6), "Middle": (0, -3, -12, -8), "Ring": (2, -2, -12, -8), "Little": (10, 0, -6, -5), "Thumb": (-4, -4, -4, -4, 0)}, flat)
    out["cradle"] = ({"Index": (-2, 8, 8, 6), "Middle": (0, 10, 8, 6), "Ring": (3, 12, 9, 6), "Little": (12, 14, 10, 6), "Thumb": (-6, -6, 4, 6, 0)}, (up, up @ np.array([0.022, 0.002, 0.066])))
    # finger and thumb: bend the finger the way it likes, then bring the thumb to it
    pose = {"Index": (-6, 40, 44, 16), "Middle": (-2, 52, 52, 28), "Ring": (4, 62, 56, 32), "Little": (18, 68, 52, 32)}
    p = hand.points(pose)
    pn = K.normals(p, tris)
    tip = hand.mine["Index"][hand.on["Index"][2]]
    low = p[tip] - hand.spot(pose, "Index3", hand.b.head[hand.b.at["Index3"]])
    back = hand.b.place(hand.turns(pose))[hand.b.at["Index3"]][:, :3] @ hand.side["Index"]
    pad = tip[pn[tip] @ -back > 0.75]
    spot = p[pad].mean(0) - back * 0.0025
    del low

    def meet(q, _):
        return (np.linalg.norm(q[hand.pad].mean(0) - spot) * 1000) ** 2 * 1.2
    pose["Thumb"], cost = G.thumb(hand, meet, [G.cloud(p[tip], pn[tip])], start=[(20, 10, 20, 20, 0), first], like=(20, 8, 14, 20, 0), tidy=(24, 22, 14, 18, 18))
    print("  pinch: thumb %.1f" % cost)
    out["pinch"] = (pose, (np.eye(3), -spot))
    book = {}
    for name, (pose, (turn, move)) in out.items():
        turns = hand.turns(pose)
        book[name] = {"seat": [round(float(x), 5) for x in [*K.quaternion(turn), *move]],
                      "turns": {b: [round(float(x), 5) for x in K.quaternion(t)] for b, t in turns.items()}}
    return hand, out, book


def arms(arm, out):
    parts = {**skin(arm), "work_gloves": work_glove(arm), "work_shirt": shirt_sleeve(arm), "Watch": watch(arm), "Cord": cord(arm),
             "mesh_gloves": mesh_glove(arm), "wetsuit": suit_sleeve(arm, 0.0035, "wetsuit"), "shark_suit": suit_sleeve(arm, 0.0055, "shark_suit"), "tyre_vest": tyre_guard(arm)}
    K.write_glb(os.path.join(out, "workshop", "models", "arm.glb"), arm.bones, parts)
    for n, p in parts.items():
        print("  %-14s %5d points %5d triangles" % (n, len(p.v), len(p.tris)))
    return parts


if __name__ == "__main__":
    work, game, *jobs = sys.argv[1:]
    jobs = jobs or ["grips", "arms"]
    source = K.Source(work, "a")
    right = Arm(source)
    if "grips" in jobs:
        _, _, book = grips(right)
        book["rest_frame"] = {"up_fore": right.up_fore.tolist(), "up_upper": right.up_upper.tolist(), "turn": [round(float(x), 6) for x in right.turn.ravel()]}
        with open(os.path.join(game, "workshop", "models", "grips.json"), "w") as f:
            json.dump(book, f, separators=(",", ":"))
    if "arms" in jobs:
        arms(right, game)
