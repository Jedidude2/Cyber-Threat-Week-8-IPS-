"""Closes a hand round things. Works out how far each finger joint has to bend until skin touches what is held, without going
into it, while staying close to how fingers like to bend. Used by tools/make_people.py.

The hand is a right hand in its own frame: the wrist is at 0, fingers point along -z, the thumb is up (+y), the palm faces -x.
"""
import numpy as np
from scipy.optimize import minimize
import people_kit as K

FOUR = ("Index", "Middle", "Ring", "Little")


class Hand:
    """bones: a K.Bones for the arm in the hand's own frame. v, w: points and weights. nail: the way the thumb nail faces."""

    def __init__(self, bones, v, w, nail):
        self.b, self.v, self.w = bones, v, w
        self.main = w.argmax(1)
        self.nail = nail
        self.axis, self.side, self.mine, self.on = {}, {}, {}, {}
        for f in FOUR + ("Thumb",):
            i, j, k = (bones.at[f + n] for n in "123")
            way = K.unit(bones.head[k] - bones.head[i])
            if f == "Thumb":
                way = K.unit(bones.tail[k] - bones.head[j])
                back = K.unit(nail - way * np.dot(nail, way))
            else:
                back = self._back(bones.head[i], bones.head[j], bones.head[k], way)
            self.axis[f] = K.unit(np.cross(back, way))      # bending about this closes the finger
            self.side[f] = back                              # turning about this spreads the fingers
            self.mine[f] = np.where(np.isin(self.main, (i, j, k)))[0]
            self.on[f] = [np.where(self.main[self.mine[f]] == b)[0] for b in (i, j, k)]

    def find_pad(self, n):
        """The soft side of the thumb's tip, as places in its own list of points."""
        mine = self.mine["Thumb"]
        self.pad = np.array([k for k in range(len(mine)) if self.main[mine[k]] == self.b.at["Thumb3"] and n[mine[k]] @ -self.nail > 0.75])

    @staticmethod
    def _back(a, m, t, way):
        """Which way the back of a finger faces."""
        out = np.array([1.0, 0, 0])
        knee = m - (a + (t - a) * np.dot(m - a, t - a) / np.dot(t - a, t - a))   # a finger at rest is a little bent, outwards at the back
        if np.linalg.norm(knee) > 0.0015:
            out = K.unit(knee) * 0.5 + out * 0.5
        return K.unit(out - way * np.dot(out, way))

    def turn(self, f, p):
        """The three turns of one finger. p: spread, knuckle, middle, tip in degrees from the rest pose. The thumb also rolls: p has a fifth."""
        r = np.radians(p)
        first = K.about(self.side[f], r[0]) @ K.about(self.axis[f], r[1])
        if f == "Thumb":
            way = K.unit(self.b.tail[self.b.at["Thumb1"]] - self.b.head[self.b.at["Thumb1"]])
            first = K.about(way, r[4]) @ first
        return {f + "1": first, f + "2": K.about(self.axis[f], r[2]), f + "3": K.about(self.axis[f], r[3])}

    def turns(self, pose):
        out = {}
        for f, p in pose.items():
            out.update(self.turn(f, p))
        return out

    def points(self, pose, only=None):
        places = self.b.place(self.turns(pose))
        k = slice(None) if only is None else only
        return K.bend(self.v[k], self.w[k], places)

    def spot(self, pose, bone, where):
        """Where a point that rests at "where" ends up."""
        m = self.b.place(self.turns(pose))[self.b.at[bone]]
        return m[:, :3] @ np.asarray(where) + m[:, 3]


def rod(middle, way, radius):
    """How far points are from the skin of a round rod. Below 0 is inside."""
    way = K.unit(way)

    def far(p):
        d = p - middle
        return np.linalg.norm(d - np.outer(d @ way, way), axis=1) - radius
    return far


def finger(hand, f, far, spread, like=(58, 72, 40), pull=(0.25, 1.0, 1.0), touch=(0.0017, -0.0003, -0.0003), start=None):
    """Bends one finger round something. like: the bend it would choose. pull: how much each bone wants to touch."""
    mine, on = hand.mine[f], hand.on[f]

    def cost(p):
        d = far(hand.points({f: (spread, *p)}, mine))
        out = 0.0
        for k in range(3):
            g = np.sort(d[on[k]])[:4].mean() - touch[k]
            out += pull[k] * (g * 1000) ** 2 * (1.0 if g > 0 else 14.0)
        for a, b, s in zip(p, like, (26, 26, 20)):
            out += ((a - b) / s) ** 2 * 1.6
        out += (max(0, -p[0] - 8) ** 2 + max(0, p[0] - 88) ** 2 + max(0, p[1] - 100) ** 2 + max(0, p[2] - 72) ** 2 + max(0, 4 - p[1]) ** 2 + max(0, 4 - p[2]) ** 2) * 0.3
        return out
    best = None
    for s in ([start] if start is not None else [like, (like[0] - 20, like[1] + 15, like[2]), (like[0] + 15, like[1] - 15, like[2])]):
        r = minimize(cost, s, method="Nelder-Mead", options=dict(xatol=0.1, fatol=0.002, maxiter=260))
        if best is None or r.fun < best.fun:
            best = r
    return (spread, *best.x), best.fun


def thumb(hand, cost_of, others, start=(0, 10, 15, 20, 0), tidy=(16, 18, 20, 22, 14), like=(0, 10, 18, 25, 0), clear=0.0):
    """Moves the thumb. cost_of(points, pose) says how good a place is, others is what it must not go into."""
    mine = hand.mine["Thumb"]
    way = K.unit(hand.b.tail[hand.b.at["Thumb1"]] - hand.b.head[hand.b.at["Thumb1"]])

    def cost(p):
        pose = {"Thumb": tuple(p)}
        q = hand.points(pose, mine)
        out = cost_of(q, pose)
        for far in others:
            d = far(q) - clear
            out += (np.minimum(d, 0) * 1000).__pow__(2).sum() * 0.8
        for a, b, s in zip(p, like, tidy):
            out += ((a - b) / s) ** 2
        out += (max(0, -p[3] - 5) ** 2 + max(0, p[3] - 75) ** 2 + max(0, p[2] - 58) ** 2 + max(0, -p[2] - 8) ** 2) * 0.3
        return out + sum(max(0, abs(p[i]) - m) ** 2 for i, m in ((0, 46), (1, 40), (4, 34))) * 0.5
    best = None
    for s in ([start] if np.ndim(start[0]) == 0 else start):
        r = minimize(cost, s, method="Powell", options=dict(xtol=0.05, ftol=1e-4, maxiter=40))
        r = minimize(cost, r.x, method="Nelder-Mead", options=dict(xatol=0.1, fatol=0.003, maxiter=500))
        if best is None or r.fun < best.fun:
            best = r
    return tuple(best.x), best.fun


LIKE = {"Index": (48, 58, 30), "Middle": (58, 64, 40), "Ring": (66, 64, 40), "Little": (72, 56, 36)}
SPREAD = {"Index": -5, "Middle": -1, "Ring": 6, "Little": 22}


def lay(lean, tip):
    """Which way a handle runs through the hand. lean: how far its thumb end leans towards the fingers. tip: how far that end comes out of the palm."""
    way = K.about((1, 0, 0), -np.radians(lean)) @ np.array([0, 1.0, 0])
    return K.about(np.cross(way, (1, 0, 0)), np.radians(tip)) @ way


def wrap(hand, radius, lean, tris, outs=(-20, -14, -8, -2), downs=(-0.066, -0.072, -0.078, -0.084), like=LIKE, thumb_at=0.030, first=None, pull=(0.25, 1, 1), thumb_like=(18, 8, 14, 32, 0)):
    """The whole hand round a rod. Tries the rod in a few places in the palm and keeps the one the fingers like best."""
    palm = np.where(hand.main == hand.b.at["Hand"])[0]
    best = None
    for z in downs:
        for tip in outs:
            way = lay(lean, tip)
            low, high = -0.13, -0.01
            for _ in range(16):                                     # let it rest against the palm, with room for a glove
                x = (low + high) / 2
                if np.sort(rod(np.array([x, 0, z]), way, radius)(hand.v[palm]))[:6].mean() < 0.0008:
                    high = x
                else:
                    low = x
            middle = np.array([low, 0, z])
            far, pose, total = rod(middle, way, radius), {}, 0
            for f in FOUR:
                pose[f], cost = finger(hand, f, far, SPREAD[f], like=like[f], start=like[f], pull=pull)
                total += cost
            if best is None or total < best[0]:
                best = (total, pose, middle, way)
    total, pose, middle, way = best
    far = rod(middle, way, radius)
    p = hand.points(pose)
    n = K.normals(p, tris)
    k = np.concatenate([hand.mine[f] for f in ("Index", "Middle")])
    pad = hand.pad

    def cost_of(q, _):
        gap = np.sort(far(q[pad]))[:5].mean()
        return (gap * 1000) ** 2 * 1.5 + (((q[pad].mean(0) - middle) @ way - thumb_at) * 1000 / 7) ** 2
    pose["Thumb"], cost = thumb(hand, cost_of, [far, cloud(p[k], n[k])], start=[first] if first else [(18, 8, 14, 32, 0), (30, -14, 38, 46, -20)], like=thumb_like, tidy=(24, 22, 13, 18, 18))
    print("  rod %.1f mm, leaning %d: fingers %.1f, thumb %.1f" % (radius * 1000, lean, total, cost), {f: [int(round(x)) for x in q] for f, q in pose.items()})
    return pose, middle, way


def frame(middle, way):
    """Where the hand is, seen from the handle: the handle runs along z with its thumb end at -z, and the back of a right hand is at +x."""
    z = -K.unit(way)
    x = K.unit(np.array([1.0, 0, 0]) - z * z[0])
    m = np.stack([x, np.cross(z, x), z], 1)
    return m.T, -m.T @ middle


def cloud(points, normals, thick=0.012):
    """The same as rod(), for something made of points, such as the other fingers."""
    from scipy.spatial import cKDTree
    tree = cKDTree(points)

    def far(p):
        d, i = tree.query(p, k=3)
        s = np.einsum("nki,nki->nk", p[:, None] - points[i], normals[i])
        out = s.mean(1)
        return np.where(d[:, 0] > thick, 1.0, out)
    return far
