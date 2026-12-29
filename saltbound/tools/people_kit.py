"""Shared by the scripts that make people: reading the bodies, bending them with their bones, and writing .glb files.

Everything here is in the game's axes: x right, y up, -z forward, metres. All bones rest without any turn of their own,
so the turn of a bone is simply how far it has moved from the rest pose. scripts/arm.gd counts on that.
"""
import json
import os
import struct
import numpy as np
import people_bones as PB

unit = PB.unit


def to_game(v):
    """From Blender's axes, with the person turned to face -z."""
    v = np.asarray(v, float)
    return np.stack([-v[..., 0], v[..., 2], v[..., 1]], -1)


def about(axis, angle):
    """A turn of so many radians about an axis."""
    x, y, z = unit(axis)
    c, s = np.cos(angle), np.sin(angle)
    k = 1 - c
    return np.array([[c + x * x * k, x * y * k - z * s, x * z * k + y * s], [y * x * k + z * s, c + y * y * k, y * z * k - x * s],
                     [z * x * k - y * s, z * y * k + x * s, c + z * z * k]])


def between(a, b):
    """The smallest turn that takes one direction to another."""
    a, b = unit(a), unit(b)
    ax = np.cross(a, b)
    s = np.linalg.norm(ax)
    return np.eye(3) if s < 1e-9 else about(ax, np.arctan2(s, a @ b))


def quaternion(m):
    """x, y, z, w"""
    t = np.trace(m)
    q = np.array([m[2, 1] - m[1, 2], m[0, 2] - m[2, 0], m[1, 0] - m[0, 1], 0.0])
    if t > 0:
        s = np.sqrt(t + 1) * 2
        return np.array([q[0] / s, q[1] / s, q[2] / s, s / 4])
    i = int(np.argmax(np.diag(m)))
    j, k = (i + 1) % 3, (i + 2) % 3
    s = np.sqrt(max(1 + m[i, i] - m[j, j] - m[k, k], 1e-12)) * 2
    out = np.zeros(4)
    out[i], out[j], out[k], out[3] = s / 4, (m[j, i] + m[i, j]) / s, (m[k, i] + m[i, k]) / s, (m[k, j] - m[j, k]) / s
    return out


class Bones:
    """An ordered set of bones, parents first."""

    def __init__(self, bones):
        order = []
        while len(order) < len(bones):
            for n, (h, t, p) in bones.items():
                if n not in order and (p is None or p in order):
                    order.append(n)
        self.names = order
        self.at = {n: i for i, n in enumerate(order)}
        self.head = np.array([bones[n][0] for n in order])
        self.tail = np.array([bones[n][1] for n in order])
        self.parent = [self.at[bones[n][2]] if bones[n][2] else -1 for n in order]

    def place(self, turns, move=None):
        """turns: name -> 3 x 3. Gives a 3 x 4 for every bone, which takes the rest pose to the new one."""
        out = np.zeros((len(self.names), 3, 4))
        for i, n in enumerate(self.names):
            r = turns.get(n, np.eye(3))
            p = self.parent[i]
            local = np.concatenate([r, (self.head[i] - r @ self.head[i])[:, None]], 1)
            if move and n in move:
                local[:, 3] += move[n]
            if p < 0:
                out[i] = local
            else:
                out[i, :, :3] = out[p, :, :3] @ local[:, :3]
                out[i, :, 3] = out[p, :, :3] @ local[:, 3] + out[p, :, 3]
        return out


def bend(v, w, places):
    """Moves points with their bones. w has a column for each bone."""
    m = np.einsum("nb,bij->nij", w, places)
    return np.einsum("nij,nj->ni", m[:, :, :3], v) + m[:, :, 3]


def turn_with(n, w, places):
    m = np.einsum("nb,bij->nij", w, places)
    out = np.einsum("nij,nj->ni", m[:, :, :3], n)
    return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)


def normals(v, tris):
    """Smooth, by area."""
    a, b, c = v[tris[:, 0]], v[tris[:, 1]], v[tris[:, 2]]
    fn = np.cross(b - a, c - a)
    out = np.zeros_like(v)
    for k in range(3):
        np.add.at(out, tris[:, k], fn)
    return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)


def split_quads(f):
    f = np.asarray(f)
    return np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]])


# ---------------------------------------------------------------- the bodies, at two levels of detail

def merge(p, uv, faces):
    """One corner list for each different pair of point and place on the picture."""
    key = np.concatenate([p[:, None].astype(np.int64), np.round(uv * 1e5).astype(np.int64)], 1)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    return first, inv.ravel()[faces]


class Source:
    """One of the bodies as people_from_blender.py wrote it down. Level 1 has four faces for every one of level 0."""

    def __init__(self, folder, name):
        self.base = dict(np.load(os.path.join(folder, name + "0.npz")))
        self.fine = dict(np.load(os.path.join(folder, name + "1.npz")))
        b = self.base
        self.body = PB.Body(b)
        self.count, self.edges = len(b["v"]), b["edges"]
        self.edge = {(min(x, y), max(x, y)): i for i, (x, y) in enumerate(self.edges.tolist())}
        self.v, self.n, self.ao = to_game(self.fine["v"]), to_game(self.fine["n"]), self.fine["ao"]
        w = b["w"]
        middle = np.array([w[b["li"][s:s + t]].mean(0) for s, t in zip(b["start"], b["tot"])])
        self.w = np.concatenate([w, (w[self.edges[:, 0]] + w[self.edges[:, 1]]) / 2, middle])
        self.bone_names = [str(x) for x in b["bone_names"]]
        self.set = b["set"]
        self.corner = [b["li"][s:s + t].tolist() for s, t in zip(b["start"], b["tot"])]
        self.uv = [b["uv"][s:s + t] for s, t in zip(b["start"], b["tot"])]

    def polygons(self, faces, fine):
        """Cuts the faces you ask for into polygons: four small ones where "fine" is true, and one that still meets them without a
        gap everywhere else. Gives lists of points, their places on the picture, and which face each came from."""
        near = np.zeros(len(self.edges), bool)
        ids = {}
        for i in faces:
            c = self.corner[i]
            ids[i] = [self.edge[(min(a, b), max(a, b))] for a, b in zip(c, c[1:] + c[:1])]
            if fine[i]:
                near[ids[i]] = True
        polys, uvs, home = [], [], []
        m = self.count
        for i in faces:
            c, u, e = self.corner[i], self.uv[i], ids[i]
            n = len(c)
            half = [(u[k] + u[(k + 1) % n]) / 2 for k in range(n)]
            if fine[i]:
                mid, um = m + len(self.edges) + i, u.mean(0)
                for k in range(n):
                    polys.append([c[k], m + e[k], mid, m + e[k - 1]])
                    uvs.append([u[k], half[k], um, half[k - 1]])
                    home.append(i)
            else:
                p, q = [], []
                for k in range(n):
                    p.append(c[k]); q.append(u[k])
                    if near[e[k]]:
                        p.append(m + e[k]); q.append(half[k])
                first = next((k for k, x in enumerate(p) if x >= m), 0)     # begin at a split side, or its triangles would be flat
                polys.append(p[first:] + p[:first]); uvs.append(q[first:] + q[:first]); home.append(i)
        return polys, uvs, home


class Piece:
    """A part of a model: points, normals, places on the picture, colours, weights and triangles."""

    def __init__(self, v, n, uv, c, w, tris):
        self.v, self.n, self.uv = np.asarray(v, float), np.asarray(n, float), np.asarray(uv, float)
        self.c = np.broadcast_to(np.asarray(c, float), (len(self.v), 4)).copy() if np.ndim(c) == 1 else np.asarray(c, float)
        self.w, self.tris = np.asarray(w, float), np.asarray(tris, int).reshape(-1, 3)

    def __add__(self, o):
        k = len(self.v)
        return Piece(np.concatenate([self.v, o.v]), np.concatenate([self.n, o.n]), np.concatenate([self.uv, o.uv]),
                     np.concatenate([self.c, o.c]), np.concatenate([self.w, o.w]), np.concatenate([self.tris, o.tris + k]))


def fan(polys, uvs, points, norms, weight, colour=(1, 1, 1, 1)):
    """Polygons to a Piece."""
    p = np.concatenate([np.asarray(x) for x in polys])
    u = np.concatenate([np.asarray(x) for x in uvs])
    f, k = [], 0
    for x in polys:
        f += [(k, k + i, k + i + 1) for i in range(1, len(x) - 1)]
        k += len(x)
    first, tris = merge(p, u, np.array(f))
    return Piece(points[p[first]], norms[p[first]], u[first], colour, weight[p[first]], tris)


# ---------------------------------------------------------------- writing .glb

def write_glb(path, bones, pieces):
    """pieces: name -> Piece. bones: a Bones. Every bone rests straight, so only its place is written."""
    data, views, access = bytearray(), [], []

    def put(a, kind, target=None, span=False):
        a = np.ascontiguousarray(a)
        while len(data) % 4:
            data.append(0)
        view = {"buffer": 0, "byteOffset": len(data), "byteLength": a.nbytes}
        if target:
            view["target"] = target
        data.extend(a.tobytes())
        views.append(view)
        code = {np.dtype("<f4"): 5126, np.dtype("<u2"): 5123, np.dtype("<u4"): 5125, np.dtype("u1"): 5121}[a.dtype]
        x = {"bufferView": len(views) - 1, "componentType": code, "count": len(a), "type": kind}
        if span:
            x["min"], x["max"] = a.min(0).tolist(), a.max(0).tolist()
        access.append(x)
        return len(access) - 1

    nodes, meshes = [], []
    n = len(bones.names)
    for i, name in enumerate(bones.names):
        p = bones.parent[i]
        at = bones.head[i] - (bones.head[p] if p >= 0 else 0)
        nodes.append({"name": name, "translation": [float(x) for x in at]})
        kids = [k for k in range(n) if bones.parent[k] == i]
        if kids:
            nodes[-1]["children"] = kids
    undo = np.tile(np.eye(4), (n, 1, 1))
    undo[:, 3, :3] = -bones.head            # written column by column
    skin = {"inverseBindMatrices": put(undo.astype("<f4").reshape(n, 16), "MAT4"), "joints": list(range(n)), "name": "Bones"}
    for name, q in pieces.items():
        order = np.argsort(-q.w, 1)[:, :4]
        w = np.take_along_axis(q.w, order, 1)
        w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
        part = {"POSITION": put(q.v.astype("<f4"), "VEC3", 34962, True), "NORMAL": put(q.n.astype("<f4"), "VEC3", 34962),
                "TEXCOORD_0": put(np.stack([q.uv[:, 0], 1 - q.uv[:, 1]], 1).astype("<f4"), "VEC2", 34962),
                "COLOR_0": put(q.c.astype("<f4"), "VEC4", 34962),
                "JOINTS_0": put(order.astype("<u2"), "VEC4", 34962), "WEIGHTS_0": put(w.astype("<f4"), "VEC4", 34962)}
        meshes.append({"name": name, "primitives": [{"attributes": part, "indices": put(q.tris.astype("<u4").ravel(), "SCALAR", 34963)}]})
        nodes.append({"name": name, "mesh": len(meshes) - 1, "skin": 0})
    roots = [i for i in range(n) if bones.parent[i] < 0] + list(range(n, len(nodes)))
    doc = {"asset": {"version": "2.0", "generator": "tools/make_people.py"}, "scene": 0, "scenes": [{"nodes": roots}], "nodes": nodes,
           "meshes": meshes, "skins": [skin], "accessors": access, "bufferViews": views, "buffers": [{"byteLength": len(data)}]}
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    data += b"\0" * (-len(data) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(text) + 8 + len(data)))
        f.write(struct.pack("<I4s", len(text), b"JSON") + text)
        f.write(struct.pack("<I4s", len(data), b"BIN\0") + bytes(data))
