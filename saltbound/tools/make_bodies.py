"""Makes the two whole people, with everything they can wear, on one set of bones each.

Usage:  python make_bodies.py <work folder from people_from_blender.py> <game folder> <blender>
Skin is cut in parts so that whatever is under clothes can be left out. Clothes are laid over the skin of each body.
Everything is flattened as if it was rolled off a tube: the way round goes across the picture and the height goes up.
"""
import json
import os
import subprocess
import sys
import numpy as np
from scipy.spatial import cKDTree
import make_people as M
import people_bones as PB
import people_kit as K
from people_kit import Piece, unit

SKIN, CLOTH, LEATHER, PLAIN = M.SKIN, M.CLOTH, M.LEATHER, M.PLAIN
HANDS = [9, 10] + list(range(64, 104))
FEET = [13, 14] + list(range(25, 64))
R_FORE, L_FORE, R_UP, L_UP, R_THIGH, L_THIGH, R_SHIN, L_SHIN = 11, 12, 20, 21, 23, 24, 16, 15

# left, bottom, right, top on each of the two pictures. A little is left free on both sides, where the picture runs on round the back
SKIN_BOX = {"head": (0.02, 0.50, 0.62, 0.99), "torso": (0.02, 0.02, 0.62, 0.48), "arm": (0.66, 0.68, 0.98, 0.99), "hand": (0.66, 0.50, 0.98, 0.66), "leg": (0.66, 0.14, 0.98, 0.48), "foot": (0.66, 0.02, 0.98, 0.12)}
WEAR_BOX = {"top": (0.02, 0.62, 0.48, 0.99), "sleeve": (0.52, 0.80, 0.98, 0.99), "legs": (0.02, 0.22, 0.48, 0.60), "boot": (0.52, 0.60, 0.98, 0.78), "glove": (0.52, 0.48, 0.74, 0.58),
            "hair": (0.76, 0.40, 0.98, 0.58), "straw": (0.02, 0.02, 0.30, 0.20), "cap": (0.32, 0.02, 0.60, 0.20), "seat": (0.52, 0.40, 0.74, 0.47), "vest": (0.62, 0.02, 0.98, 0.38)}

# and on the third, for everything that is not worn from the start
GEAR_BOX = {"suit": (0.02, 0.62, 0.40, 0.98), "suit_arm": (0.44, 0.80, 0.70, 0.98), "suit_leg": (0.44, 0.60, 0.70, 0.78), "steel": (0.74, 0.60, 0.98, 0.98),
            "jacket": (0.02, 0.32, 0.40, 0.58), "tyre": (0.44, 0.32, 0.70, 0.56), "pack": (0.74, 0.32, 0.98, 0.56), "mask": (0.02, 0.18, 0.24, 0.28), "strap": (0.02, 0.10, 0.24, 0.15),
            "helmet": (0.28, 0.04, 0.54, 0.28), "fin": (0.58, 0.04, 0.76, 0.28), "mitt": (0.80, 0.04, 0.98, 0.28), "glass": (0.02, 0.02, 0.10, 0.07), "bag_strap": (0.12, 0.02, 0.24, 0.07)}


class Person:
    def __init__(self, work, name):
        self.name = name
        d = dict(np.load(os.path.join(work, name + "0.npz")))
        self.v, self.n = K.to_game(d["v"]), K.to_game(d["n"])
        self.f = [d["li"][s:s + t] for s, t in zip(d["start"], d["tot"])]
        self.set = d["set"]
        self.w, names = d["w"], [str(x) for x in d["bone_names"]]
        bones = {n: (K.to_game(h), K.to_game(t), p) for n, (h, t, p) in PB.body_bones(PB.Body(d)).items()}
        self.bones = K.Bones(bones)
        self.w = self.w[:, [names.index(n) for n in self.bones.names]]
        self.w = self.w / np.maximum(self.w.sum(1, keepdims=True), 1e-9)
        self.mid = np.array([self.v[f].mean(0) for f in self.f])
        self.fn = np.array([self.n[f].mean(0) for f in self.f])
        self.tall = self.v[:, 1].max()
        self.k = self.tall / 1.6844
        self.pieces, self.raw = {}, {}

    def head(self, bone):
        return self.bones.head[self.bones.at[bone]]

    def tail(self, bone):
        return self.bones.tail[self.bones.at[bone]]

    def up_the(self, bones):
        """How far along a chain of bones each face lies, 0 at the start of the first and 1 at the end of the last."""
        a, b = self.head(bones[0]), self.tail(bones[-1])
        return (self.mid - a) @ (b - a) / ((b - a) @ (b - a))

    # ------------------------------------------------ cutting and laying over
    def cut(self, which):
        faces = [self.f[i] for i in np.where(which)[0]]
        used = np.unique(np.concatenate(faces))
        at = {p: i for i, p in enumerate(used)}
        tri = np.array([(at[f[0]], at[f[i]], at[f[i + 1]]) for f in faces for i in range(1, len(f) - 1)])
        quads = [[at[x] for x in f] for f in faces]
        return used, quads, tri

    def shell(self, which, thick, calm=3, lift=None, even=14):
        """Clothes: the skin moved outwards and smoothed, with a turned-in edge."""
        used, quads, tri = self.cut(which)
        v, n = self.v[used].copy(), self.n[used]
        m = M.links(quads, len(used))
        many = np.asarray(m.sum(1)).ravel()
        loops = M.rims(quads)
        edge = np.zeros(len(used), bool)
        for loop in loops:
            edge[loop] = True
        for _ in range(calm):
            to = (m @ v) / many[:, None]
            v = np.where(edge[:, None], v, v + (to - v) * 0.6)
        n = K.normals(v, tri)
        far = np.full(len(used), thick) + (lift(self.v[used]) if lift is not None else 0.0)
        v = v + n * far[:, None]
        low = np.einsum("ij,ij->i", v - self.v[used], self.n[used])
        v += self.n[used] * np.maximum(far * 0.7 - low, 0)[:, None]
        w = self.w[used]
        tris = [tri]
        near = cKDTree(self.v)
        for loop in loops:                                               # a straight edge, turned in, back to the skin
            q = v[loop]
            for _ in range(even):
                q = (np.roll(q, 1, 0) + 2 * q + np.roll(q, -1, 0)) / 4
            i = near.query(q)[1]
            out = np.einsum("ij,ij->i", q - self.v[i], self.n[i])
            v[loop] = q + self.n[i] * np.maximum(far[loop] * 0.6 - out, 0)[:, None]
            k = len(v)
            c = self.v[i] + (q - self.v[i]) - self.n[i] * (out + 0.004)[:, None]
            v, w = np.concatenate([v, c]), np.concatenate([w, w[loop]])
            j = np.arange(len(loop))
            j2 = np.roll(j, -1)
            a, b = np.array(loop)[j], np.array(loop)[j2]
            tris.append(np.concatenate([np.stack([b, a, k + j], 1), np.stack([b, k + j, k + j2], 1)]))
        return v, np.concatenate(tris), w

    def add(self, name, v, tri, w, colour, spot, keep, box):
        """spot: gives (way round in radians, height from 0 to 1) for places. keep: how many triangles to leave."""
        self.raw[name] = dict(v=np.asarray(v), f=np.asarray(tri), w=np.asarray(w), colour=colour, spot=spot, keep=keep, box=box)

    def finish(self, thin):
        for name, r in self.raw.items():
            v, f = thin.get(name, (r["v"], r["f"]))
            d, i = cKDTree(r["v"]).query(v, k=3)
            near = 1 / np.maximum(d, 1e-5) ** 2
            w = np.einsum("ni,nib->nb", near, r["w"][i])
            w /= w.sum(1, keepdims=True)
            n = K.normals(v, f)
            c = v[f]                                                     # corners
            a, h = r["spot"](c.reshape(-1, 3))
            a, h = a.reshape(-1, 3), h.reshape(-1, 3)
            first = a[:, :1]
            a = first + (a - first + np.pi) % (2 * np.pi) - np.pi        # no triangle runs the long way round
            a -= 2 * np.pi * np.round(a.mean(1, keepdims=True) / (2 * np.pi))
            l, b, rr, t = r["box"]
            u = np.stack([l + (rr - l) * (0.5 + a / (2 * np.pi)), b + (t - b) * np.clip(h, 0, 1)], -1).reshape(-1, 2)
            key = np.concatenate([f.reshape(-1, 1), np.round(u * 4096).astype(int)], 1)
            _, one, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
            p = f.reshape(-1)[one]
            self.pieces[name] = Piece(v[p], n[p], u[one], r["colour"], w[p], inv.ravel().reshape(-1, 3))
        return self.pieces


def round_axis(a, b, front):
    """Rolls things off a tube from a (height 0) to b (height 1). The middle of the picture is where "front" points."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    way = b - a
    long = np.linalg.norm(way)
    way = way / long
    f = unit(np.asarray(front, float) - way * (np.asarray(front, float) @ way))
    s = np.cross(way, f)

    def spot(p):
        q = p - a
        return np.arctan2(q @ s, q @ f), q @ way / long
    return spot


def round_bent(points, front):
    """The same along a bent line, for a whole arm or leg."""
    p = np.asarray(points, float)
    parts = [round_axis(a, b, front) for a, b in zip(p, p[1:])]
    long = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]

    def spot(q):
        out_a, out_h = parts[0](q)
        out_h = out_h * (long[1] - long[0]) / long[-1]
        for i in range(1, len(parts)):
            a, h = parts[i](q)
            k = h > 0
            out_a = np.where(k, a, out_a)
            out_h = np.where(k, (long[i] + h * (long[i + 1] - long[i])) / long[-1], out_h)
        return out_a, out_h
    return spot


def mirror_front(side):
    return (0.25 * side, 0, -1.0)


def dress_up(p):
    s, mid, k = p.set, p.mid, p.k
    is_in = lambda *x: np.isin(s, x)
    y = mid[:, 1] / k
    right = mid[:, 0] > 0
    up_arm = np.where(right, p.up_the(["UpperArmR"]), p.up_the(["UpperArmL"]))
    fore = np.where(right, p.up_the(["ForearmR"]), p.up_the(["ForearmL"]))
    thigh = np.where(right, p.up_the(["ThighR"]), p.up_the(["ThighL"]))
    shin = np.where(right, p.up_the(["ShinR"]), p.up_the(["ShinL"]))
    head, arms, fores, hands = is_in(*PB.HEAD), is_in(R_UP, L_UP), is_in(R_FORE, L_FORE), is_in(*HANDS)
    thighs, shins, feet = is_in(R_THIGH, L_THIGH), is_in(R_SHIN, L_SHIN), is_in(*FEET)
    trunk = is_in(PB.CHEST, PB.BELLY, PB.HIPS)
    ends = hands & ~is_in(9, 10, 84, 80)                                # what a work glove leaves bare
    neck_line = p.head("Neck")[1] + 0.030 + 0.25 * (mid[:, 2] - p.head("Neck")[2])       # lower at the front
    trunk_spot = round_axis((0, 0.80 * k, 0.0), (0, 1.52 * k, 0.0), (0, 0, -1))
    head_spot = round_axis((0, p.tall - 0.29, -0.035), (0, p.tall + 0.012, -0.035), (0, 0, -1))
    limb = {}
    for side, x in (("R", 1), ("L", -1)):
        limb["arm" + side] = round_bent([p.head("UpperArm" + side), p.head("Forearm" + side), p.head("Hand" + side)], (0.9 * x, 0.5, 0.2))
        limb["hand" + side] = round_axis(p.head("Hand" + side), p.tail("Middle3" + side), (0.9 * x, 0.5, 0.2))
        limb["leg" + side] = round_bent([p.head("Foot" + side) - [0, 0.04, 0], p.head("Shin" + side), p.head("Thigh" + side) + [0, 0.05, 0]], (0, 0, -1))
        limb["foot" + side] = round_axis(p.head("Foot" + side) + [0, -0.02, 0.06], p.tail("Toes" + side), (0, 1, 0))
    # ---- skin
    def skin(name, which, spot, keep, box):
        used, _, tri = p.cut(which)
        p.add(name, p.v[used], tri, p.w[used], SKIN, spot, keep, SKIN_BOX[box])
    under_shirt = (trunk & (mid[:, 1] < neck_line)) | (arms & (up_arm < 1.2))
    skin("SkinHead", head | (trunk & ~under_shirt), head_spot, 2600, "head")
    skin("SkinTorso", trunk & under_shirt & (y > 0.90), trunk_spot, 700, "torso")
    skin("SkinHips", trunk & (y <= 0.90), trunk_spot, 200, "torso")
    for side, one in (("R", right), ("L", ~right)):
        skin("SkinArm" + side, arms & one, limb["arm" + side], 220, "arm")
        skin("SkinFore" + side, fores & one, limb["arm" + side], 200, "arm")
        skin("SkinFingers" + side, ends & one, limb["hand" + side], 640, "hand")
        skin("SkinPalm" + side, hands & ~ends & one, limb["hand" + side], 260, "hand")
        skin("SkinThigh" + side, thighs & one & (thigh > 0.60), limb["leg" + side], 110, "leg")         # only ever seen below shorts
        skin("SkinShin" + side, shins & one, limb["leg" + side], 260, "leg")
        skin("SkinFoot" + side, feet & one, limb["foot" + side], 560, "foot")
    # ---- clothes
    def wear(name, which, spot, keep, box, colour, *shell, **more):
        v, tri, w = p.shell(which, *shell, **more)
        p.add(name, v, tri, w, colour, spot, keep, WEAR_BOX.get(box) or GEAR_BOX[box])
    waist = 0.985
    loose = lambda v: 0.010 * np.clip((1.22 * k - v[:, 1]) / (0.25 * k), 0, 1) + 0.004 * np.sin(v[:, 0] * 40) * np.clip((1.2 * k - v[:, 1]) / 0.2, 0, 1)
    chest = trunk & (mid[:, 1] < neck_line - 0.018) & (y > 0.86)
    wear("work_shirt", chest | (arms & (up_arm < 0.16)), trunk_spot, 1100, "top", CLOTH, 0.012, 6, lift=loose)
    singlet = trunk & (y > 0.90) & (mid[:, 1] < neck_line - 0.045) & (np.abs(mid[:, 0]) < 0.135 * k)
    wear("singlet", singlet, trunk_spot, 600, "vest", PLAIN, 0.006, 4)
    cuff = lambda v: 0.0
    for side, one in (("R", right), ("L", ~right)):
        roll = lambda v, side=side: 0.007 * np.clip(1 - np.abs(((v - p.head("Forearm" + side)) @ unit(p.tail("Forearm" + side) - p.head("Forearm" + side))) - 0.055) / 0.028, 0, 1)
        wear("work_shirt_" + side, one & ((arms & (up_arm > 0.05)) | (fores & (fore < 0.36))), limb["arm" + side], 420, "sleeve", CLOTH, 0.011, 4, lift=roll)
        wear("work_gloves_" + side, one & ((hands & ~ends) | is_in(88, 92, 96, 100, 76, 72, 68, 64) & one | (fores & (fore > 0.86))), limb["hand" + side], 420, "glove", LEATHER, 0.0040, 1, even=3)
        flare = lambda v, side=side: 0.012 * np.clip((p.head("Thigh" + side)[1] - v[:, 1]) / 0.35, 0, 1)
        wear("work_trousers_" + side, one & (thighs | (shins & (shin < 0.93))), limb["leg" + side], 620, "legs", CLOTH, 0.012, 4, lift=flare)
        wear("shorts_" + side, one & (thighs & (thigh < 0.86)), limb["leg" + side], 300, "legs", CLOTH, 0.012, 4, lift=lambda v, side=side: 0.030 * np.clip((p.head("Thigh" + side)[1] - v[:, 1]) / 0.35, 0, 1))
        wear("boots_" + side, one & (feet | (shins & (shin > 0.60))), limb["foot" + side], 620, "boot", LEATHER, 0.009, 40, lift=lambda v: 0.006 * (v[:, 1] < 0.03) + 0.004 * (v[:, 1] > 0.16))
    seat = trunk & (y < waist) | (thighs & (thigh < 0.10))
    wear("legs_top", seat, round_axis((0, 0.78 * k, 0.0), (0, 1.0 * k, 0.0), (0, 0, -1)), 420, "seat", CLOTH, 0.012, 4)
    # ---- diving suits, and what keeps teeth out
    collar = trunk & (mid[:, 1] < neck_line + 0.012)
    for name, thick, body_box, arm_box, leg_box in (("wetsuit", 0.0045, "suit", "suit_arm", "suit_leg"), ("shark_suit", 0.0085, "steel", "steel", "steel")):
        wear(name, collar, trunk_spot, 900, body_box, PLAIN, thick, 2)
        for side, one in (("R", right), ("L", ~right)):
            wear(name + "_" + side, one & (arms | (fores & (fore < 0.93))), limb["arm" + side], 420, arm_box, PLAIN, thick, 2)
            wear(name + "_leg_" + side, one & (thighs | (shins & (shin < 0.95))), limb["leg" + side], 460, leg_box, PLAIN, thick, 2)
    vest = trunk & (y > 1.00) & (mid[:, 1] < neck_line - 0.035) & (np.abs(mid[:, 0]) < 0.150 * k)
    pads = lambda v: 0.012 * np.abs(np.sin((v[:, 1] / k - 1.0) * 26)) ** 0.5
    wear("life_jacket", vest, trunk_spot, 620, "jacket", PLAIN, 0.026, 6, lift=pads)
    tread = lambda v: 0.007 * (np.sin((v[:, 1] / k - 1.0) * 60) > -0.2)
    wear("tyre_vest", vest, trunk_spot, 620, "tyre", PLAIN, 0.012, 4, lift=tread)
    for side, one in (("R", right), ("L", ~right)):
        wear("tyre_vest_" + side, one & fores & (fore > 0.22) & (fore < 0.80), limb["arm" + side], 200, "tyre", PLAIN, 0.009, 3)
        wear("tyre_guards_" + side, one & ((shins & (shin > 0.10) & (shin < 0.86)) | (thighs & (thigh > 0.92))), limb["leg" + side], 300, "tyre", PLAIN, 0.011, 4)
        wear("mesh_gloves_" + side, one & (hands | (fores & (fore > 0.78))), limb["hand" + side], 760, "mitt", PLAIN, 0.0045, 1, lift=lambda v, side=side: 0.010 * np.clip(1 - np.linalg.norm(v - p.head("Forearm" + side) - (p.tail("Forearm" + side) - p.head("Forearm" + side)) * 0.78, axis=1) / 0.05, 0, 1))
        wear("flippers_" + side, one & feet, limb["foot" + side], 420, "fin", PLAIN, 0.007, 30)
    return p


def slab(rows, closed=True):
    """Rows of points, each the same length, joined into a skin."""
    rows = np.asarray(rows, float)
    n, c = rows.shape[:2]
    f = []
    for i in range(n - 1):
        for j in range(c if closed else c - 1):
            a, b = i * c + j, i * c + (j + 1) % c
            f += [(a, b, b + c), (a, b + c, a + c)]
    v = rows.reshape(-1, 3)
    f = np.array(f)
    n_ = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    return v, f if (n_ * (v[f].mean(1) - v.mean(0))).sum() > 0 else f[:, ::-1]


def gear(p):
    """A mask, a welder's helmet, a pack for the back, and blades for the flippers."""
    top, k = p.tall, p.k
    eyes = [p.v[np.unique(np.concatenate([p.f[i] for i in np.where(p.set == q)[0]]))] for q in (2, 3)]
    ey = np.concatenate(eyes)[:, 1].mean()
    front = np.concatenate(eyes)[:, 2].min()
    # ---- a dive mask: rings that go from the face out to the glass, and a strap round the head
    a = 2 * np.pi * np.arange(26) / 26
    oval = lambda wide, high, z, bow=0.0: np.stack([wide * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** 0.7, ey - 0.006 + high * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.75 - 0.010 * (np.abs(np.sin(a)) < 0.35) * (np.cos(a) < 0) * -1.0, z + bow * np.sin(a) ** 2], 1)
    v, f = slab([oval(0.066, 0.040, front + 0.010, 0.050), oval(0.072, 0.045, front - 0.006, 0.040), oval(0.074, 0.046, front - 0.024, 0.026), oval(0.070, 0.042, front - 0.030, 0.022), oval(0.064, 0.036, front - 0.027, 0.020)])
    turn_at = np.array([0, ey, 0.0])
    lump(p, "dive_mask", (v, f, lambda q: (np.arctan2(q[:, 0], q[:, 1] - ey), np.clip((front + 0.06 - q[:, 2]) / 0.09, 0, 1)), 400), PLAIN, "mask")
    g = oval(0.064, 0.036, front - 0.027, 0.020)
    v = np.concatenate([g, [[0, ey - 0.006, front - 0.027]]])
    f = np.array([(26, j, (j + 1) % 26) for j in range(26)])
    f = f if np.cross(v[f[0, 1]] - v[f[0, 0]], v[f[0, 2]] - v[f[0, 0]])[2] < 0 else f[:, ::-1]
    lump(p, "dive_mask_glass", (v, f, lambda q: ((q[:, 0] / 0.07) * np.pi * 0.98, np.clip((q[:, 1] - ey) / 0.09 + 0.55, 0, 1)), 60), PLAIN, "glass")
    skull = p.v[np.unique(np.concatenate([p.f[i] for i in np.where(np.isin(p.set, [17]) & (np.abs(p.mid[:, 1] - ey) < 0.03))[0]]))]
    r = np.abs(skull[:, 0]).max() + 0.013
    z0, z1 = front + 0.030, skull[:, 2].max() + 0.014
    b = np.linspace(-np.pi * 0.5, np.pi * 0.5, 15)
    band = lambda h, out: np.stack([(r + out) * np.sign(np.sin(b)) * np.abs(np.sin(b)) ** 0.6, np.full(15, ey + h) + 0.012 * np.cos(b), z0 + (z1 - z0 + out) * np.cos(b) ** 0.7], 1)
    v, f = slab([band(-0.012, 0.0), band(-0.012, 0.004), band(0.012, 0.004), band(0.012, 0.0)], False)
    middle = np.array([0, ey, (z0 + z1) / 2])
    f = f if (np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]) * (v[f].mean(1) - middle)).sum() > 0 else f[:, ::-1]
    lump(p, "dive_mask_strap", (v, f, lambda q: (np.arctan2(q[:, 0], q[:, 2] - z0), np.clip((q[:, 1] - ey) / 0.05 + 0.4, 0, 1)), 120), PLAIN, "strap")
    # ---- a welder's helmet: a bent shield down to the chin, closed over the top
    c = np.linspace(-1.75, 1.75, 17)
    zc = (front + z1) / 2 + 0.01
    deep = zc - front + 0.052
    rows = []
    for h, grow, back in ((top - 0.262, 0.78, 0.0), (top - 0.235, 0.96, 0.0), (top - 0.17, 1.04, 0.0), (top - 0.10, 1.05, 0.0), (top - 0.045, 1.02, 0.0), (top - 0.005, 0.86, 0.0), (top + 0.020, 0.55, 0.0), (top + 0.028, 0.05, 0.0)):
        rows.append(np.stack([(r + 0.030) * grow * np.sin(c), np.full(17, h), zc - deep * grow * np.cos(c)], 1))
    v, f = slab(rows, False)
    middle = np.array([0, top - 0.12, zc])
    f = f if (np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]) * (v[f].mean(1) - middle)).sum() > 0 else f[:, ::-1]
    inner = v - (v - middle) / np.linalg.norm(v - middle, axis=1, keepdims=True) * 0.005
    v, f = np.concatenate([v, inner]), np.concatenate([f, f[:, ::-1] + len(v)])
    lump(p, "welding_helmet", (v, f, lambda q: (np.arctan2(q[:, 0], zc - q[:, 2]), np.clip((q[:, 1] - top + 0.262) / 0.29, 0, 1)), 420), PLAIN, "helmet")
    # ---- a pack, with its lid and straps
    back = p.v[(np.abs(p.v[:, 1] - 1.22 * k) < 0.08) & (np.abs(p.v[:, 0]) < 0.08)][:, 2].max() + 0.014
    a = 2 * np.pi * np.arange(20) / 20
    square = lambda wide, thick, h, z: np.stack([wide * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** 0.45, np.full(20, h * k), z + thick * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.45], 1)
    zz = back + 0.075
    v, f = slab([square(0.02, 0.01, 0.955, zz), square(0.125, 0.060, 0.958, zz), square(0.142, 0.076, 0.985, zz), square(0.148, 0.080, 1.08, zz), square(0.146, 0.078, 1.20, zz), square(0.140, 0.074, 1.29, zz),
                 square(0.152, 0.086, 1.292, zz), square(0.152, 0.086, 1.345, zz), square(0.138, 0.074, 1.375, zz), square(0.09, 0.045, 1.39, zz), square(0.01, 0.01, 1.392, zz)])
    pack_spot = lambda q: (np.arctan2(q[:, 0], q[:, 2] - zz), np.clip((q[:, 1] / k - 0.955) / 0.437, 0, 1))
    lump(p, "backpack", (v, f, pack_spot, 460), PLAIN, "pack", "Chest")
    tree = cKDTree(p.v)
    for side, x in (("R", 1), ("L", -1)):
        way = np.array([(0.098, 1.33, back + 0.01), (0.098, 1.42, 0.02), (0.100, 1.40, -0.055), (0.102, 1.30, -0.11), (0.112, 1.18, -0.10), (0.140, 1.06, -0.03), (0.130, 1.02, back + 0.01)]) * [x, k, 1]
        t = np.linspace(0, len(way) - 1, 19)
        way = np.stack([np.interp(t, np.arange(len(way)), way[:, j]) for j in range(3)], 1)
        for _ in range(3):
            d, i = tree.query(way)
            way = p.v[i] * 0.75 + way * 0.25 + p.n[i] * 0.018 * 0.75
            way[1:-1] = (way[:-2] + 2 * way[1:-1] + way[2:]) / 4
        n = p.n[tree.query(way)[1]]
        ahead = np.gradient(way, axis=0)
        ahead /= np.linalg.norm(ahead, axis=1, keepdims=True)
        s = np.cross(ahead, n)
        s /= np.maximum(np.linalg.norm(s, axis=1, keepdims=True), 1e-9)
        v, f = slab(np.stack([way - s * 0.021, way - s * 0.019 + n * 0.007, way + s * 0.019 + n * 0.007, way + s * 0.021], 1), False)
        if (np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]) * np.repeat(n[:-1], 6, 0)).sum() < 0:
            f = f[:, ::-1]
        lump(p, "backpack_" + side, (v, f, lambda q: ((q[:, 0] * x - 0.105) / 0.03, np.clip((q[:, 1] / k - 1.0) / 0.45, 0, 1)), 110), PLAIN, "bag_strap", "Chest")
        # ---- a blade on each foot
        tip, heel = p.tail("Toes" + side), p.head("Foot" + side)
        ball = p.head("Toes" + side)
        flat = np.array([(ball[0], 0.020, ball[2] + 0.02), (tip[0], 0.018, tip[2]), (tip[0] + 0.01 * x, 0.014, tip[2] - 0.10), (tip[0] + 0.02 * x, 0.012, tip[2] - 0.21), (tip[0] + 0.02 * x, 0.016, tip[2] - 0.27)])
        rows = []
        for (cx, h, z), wide, thick in zip(flat, (0.050, 0.062, 0.092, 0.115, 0.098), (0.020, 0.014, 0.007, 0.005, 0.003)):
            u = np.linspace(-1, 1, 9)
            rib = 0.007 * (np.abs(u) > 0.8) + 0.005 * (np.abs(u) < 0.13)
            above = np.stack([cx + u * wide, h + thick + rib, np.full(9, z) + 0.02 * u ** 2], 1)
            below = np.stack([cx + u[::-1] * wide, np.full(9, h) - thick * 0.4, np.full(9, z) + 0.02 * u ** 2], 1)
            rows.append(np.concatenate([above, below]))
        v, f = slab(rows)
        lump(p, "flippers_blade_" + side, (v, f, round_axis((tip[0], 0.015, tip[2] + 0.04), (tip[0], 0.015, tip[2] - 0.28), (0, 1, 0)), 260), PLAIN, "fin", "Toes" + side)


def lump(p, name, build, colour, box, bone="Head"):
    """Things that are built from scratch and sit on one bone: (points, triangles, spot, how many)."""
    v, f, spot, keep = build
    w = np.zeros((len(v), len(p.bones.names)))
    w[:, p.bones.at[bone]] = 1
    p.add(name, v, f, w, colour, spot, keep, WEAR_BOX.get(box) or GEAR_BOX[box])


def turned(profile, sides, at, squash=(1, 1), wave=None):
    """Something turned on a lathe: rows of (radius, height), standing at "at"."""
    v, f = [], []
    for i, (r, h) in enumerate(profile):
        for j in range(sides):
            a = 2 * np.pi * j / sides
            q, dh = wave(a, r, h) if wave else (r, 0)
            v.append((at[0] + q * np.sin(a) * squash[0], at[1] + h + dh, at[2] - q * np.cos(a) * squash[1]))
    for i in range(len(profile) - 1):
        for j in range(sides):
            a, b, c, d = i * sides + j, i * sides + (j + 1) % sides, (i + 1) * sides + (j + 1) % sides, (i + 1) * sides + j
            f += [(a, c, b), (a, d, c)]
    return np.array(v), np.array(f)


def hair(p):
    """Hair and a beard: the skin of the head, moved out in locks."""
    top = p.tall
    m = p.mid
    y, z, x = (top - m[:, 1]) / 0.23, m[:, 2], np.abs(m[:, 0])          # y: 0 at the crown, 1 at the chin
    ears = np.isin(p.set, [4, 5])
    head = np.isin(p.set, PB.HEAD) & ~np.isin(p.set, [2, 3, 7, 8]) & ~ears
    spot = round_axis((0, top - 0.30, -0.035), (0, top + 0.03, -0.035), (0, 0, -1))
    under_hat = y > 0.34                                                 # what still shows below a hat
    face = -0.118 if p.name == "a" else -0.112
    if p.name == "a":
        cap = head & ((y < 0.20) | ((z > -0.075) & (y < 0.34)) | ((z > -0.012) & (y < 0.62)) | ((z > 0.02) & (y < 0.78)))
        locks = lambda v: 0.0045 * np.sin(np.arctan2(v[:, 0], v[:, 2]) * 13 + v[:, 1] * 60) + 0.008 * np.clip((v[:, 1] - top + 0.05) / 0.05, 0, 1) + 0.010 * np.clip((-v[:, 2] - 0.06) / 0.05, 0, 1) * (v[:, 1] > top - 0.06)
        for title, part, keep in (("Hair", cap & ~under_hat, 520), ("HairLow", cap & under_hat, 300)):
            v, f, w = p.shell(part, 0.011, 1, lift=locks, even=5)
            p.add(title, v, f, w, CLOTH, spot, keep, WEAR_BOX["hair"])
        jaw = head & (z < 0.0) & (y < 1.04) & ((y > 0.87) | ((x > 0.036) & (y > 0.735)) | ((x < 0.040) & (y > 0.715) & (y < 0.785)) | ((x > 0.055) & (z > -0.055) & (y > 0.55)))
        v, f, w = p.shell(jaw, 0.0045, 1, lift=lambda q: 0.0040 * np.clip((top - q[:, 1] - 0.19) / 0.03, 0, 1) + 0.0015 * np.sin(q[:, 0] * 260 + q[:, 1] * 90), even=6)
        p.add("Beard", v, f, w, CLOTH, spot, 420, WEAR_BOX["hair"])
    else:
        cap = head & ((y < 0.19) | ((z > -0.080) & (y < 0.32)) | ((z > -0.030) & (y < 0.50)) | ((z > 0.0) & (y < 0.80)))
        for title, part, keep in (("Hair", cap & ~under_hat, 460), ("HairLow", cap & under_hat, 240)):
            v, f, w = p.shell(part, 0.010, 2, lift=lambda q: 0.0022 * np.sin(np.arctan2(q[:, 0], q[:, 2]) * 17), even=6)
            p.add(title, v, f, w, CLOTH, spot, keep, WEAR_BOX["hair"])
        at = np.array([0, top - 0.085, 0.085])                            # a tail, tied at the back
        path = [(0.012, 0.0), (0.024, -0.004), (0.030, -0.020), (0.033, -0.050), (0.031, -0.090), (0.026, -0.130), (0.019, -0.165), (0.010, -0.190), (0.002, -0.200)]
        v, f = turned(path[::-1], 10, (0, 0, 0), (1, 0.8), lambda a, r, h: (r * (1 + 0.10 * np.sin(a * 5 + h * 40)), 0))
        v = v + at + np.stack([np.zeros(len(v)), np.zeros(len(v)), 0.035 * np.sin(np.clip(-v[:, 1] / 0.2, 0, 1) * 2.4)], 1)
        lump(p, "Tail", (v, f, round_axis(at - [0, 0.2, 0], at, (0, 0, 1)), 300), CLOTH, "hair")


def hats(p):
    top = p.tall
    skull = p.v[np.unique(np.concatenate([p.f[i] for i in np.where(np.isin(p.set, [17]) & (p.mid[:, 1] > top - 0.085))[0]]))]
    r = np.abs(skull[:, 0]).max() + 0.014
    long = (skull[:, 2].max() - skull[:, 2].min()) / 2 + 0.014
    at = (0, top - 0.070, (skull[:, 2].max() + skull[:, 2].min()) / 2)
    deep = long / r                                                      # heads are longer than they are wide
    wavy = lambda a, q, h: (q * (1 + 0.035 * np.sin(a * 3 + 1) * (q > r * 1.2)), (0.014 * np.sin(a * 2 + 0.6) - 0.02 * np.cos(a) ** 2) * np.clip((q - r) / 0.12, 0, 1) + 0.004 * np.sin(a * 9) * (q > r * 1.7))
    straw = [(r * 0.98, -0.004), (r * 1.25, -0.006), (r * 1.6, -0.014), (r * 2.05, -0.028), (r * 2.08, -0.024), (r * 1.6, -0.006), (r * 1.22, 0.004), (r * 1.04, 0.010), (r * 1.01, 0.040), (r * 0.93, 0.075), (r * 0.72, 0.094), (r * 0.35, 0.098), (r * 0.02, 0.099)]
    v, f = turned(straw, 24, at, (1, deep), wavy)
    flat = lambda q: (np.arctan2(q[:, 0] - at[0], -(q[:, 2] - at[2])), np.clip(1.0 - np.hypot(q[:, 0], (q[:, 2] - at[2]) / deep) / (r * 2.12), 0, 1))
    lump(p, "palm_hat", (v, f, flat, 560), PLAIN, "straw")
    crown = [(r * 1.0, -0.020), (r * 1.045, -0.022), (r * 1.05, 0.0), (r * 1.03, 0.035), (r * 0.93, 0.066), (r * 0.70, 0.088), (r * 0.35, 0.098), (r * 0.02, 0.100)]
    v, f = turned(crown, 22, at, (1, deep))
    a = np.linspace(-1.05, 1.05, 11)                                     # the peak
    rows = []
    for out, drop in ((1.0, -0.016), (1.32, -0.020), (1.60, -0.030), (1.62, -0.034), (1.30, -0.026), (1.0, -0.021)):
        q = r * (1.03 + (out - 1.0) * np.cos(a * 0.92))
        rows.append(np.stack([q * np.sin(a) * (1 - 0.10 * (out - 1)), at[1] + drop - 0.012 * np.abs(np.sin(a)) ** 2 * out, at[2] - q * np.cos(a) * deep], 1))
    rows = np.array(rows)
    k = len(v)
    c = rows.shape[1]
    g = []
    for i in range(len(rows) - 1):
        for j in range(c - 1):
            q = k + i * c + j
            g += [(q, q + c + 1, q + 1), (q, q + c, q + c + 1)]
    v, f = np.concatenate([v, rows.reshape(-1, 3)]), np.concatenate([f, np.array(g)[:, ::-1]])
    lump(p, "cap", (v, f, flat, 420), CLOTH, "cap")


def rest_of(p):
    """What body.gd has to know about these bones."""
    out = {"eyes": [0.0, float(p.v[np.concatenate([p.f[i] for i in np.where(np.isin(p.set, [2, 3]))[0]])][:, 1].mean()), float(p.v[np.concatenate([p.f[i] for i in np.where(np.isin(p.set, [2, 3]))[0]])][:, 2].min())]}
    return out


def thin(people, folder, blender):
    """Leaves out triangles where the shape does not need them, all in one go."""
    file, done = os.path.join(folder, "thin_in.npz"), os.path.join(folder, "thin_out.npz")
    data = {}
    for p in people:
        for n, r in p.raw.items():
            if len(r["f"]) > r["keep"]:
                data["%s|%s|v" % (p.name, n)], data["%s|%s|f" % (p.name, n)], data["%s|%s|k" % (p.name, n)] = r["v"], r["f"], np.array(r["keep"])
    np.savez(file, **data)
    here = os.path.dirname(os.path.abspath(__file__))
    subprocess.run([blender, "-b", "--factory-startup", "--python-exit-code", "1", "-P", os.path.join(here, "thin_people.py"), "--", file, done], check=True, stdout=subprocess.DEVNULL)
    d = np.load(done)
    out = {p.name: {} for p in people}
    for key in d.files:
        who, name, part = key.split("|")
        if part == "v":
            out[who][name] = (d[key], d["%s|%s|f" % (who, name)])
    return out


if __name__ == "__main__":
    work, game, blender = sys.argv[1:4]
    people = [Person(work, n) for n in "ab"]
    for p in people:
        dress_up(p)
        hair(p)
        hats(p)
        gear(p)
    small = thin(people, work, blender)
    for p in people:
        pieces = p.finish(small[p.name])
        K.write_glb(os.path.join(game, "workshop", "models", "body_%s.glb" % p.name), p.bones, pieces)
        with open(os.path.join(game, "workshop", "models", "body_%s.json" % p.name), "w") as f:
            json.dump(rest_of(p), f)
        print(p.name, sum(len(q.tris) for q in pieces.values()), {n: len(q.tris) for n, q in pieces.items()})
        np.savez(os.path.join(work, "body_%s_view.npz" % p.name), **{"%s_%s" % (n, k): x for n, q in pieces.items() for k, x in (("v", q.v), ("f", q.tris), ("u", q.uv), ("c", q.c[0]))})
