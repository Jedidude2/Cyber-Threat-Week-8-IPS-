"""The bones of a person, worked out from the shape of the body itself, so they fit any of the realistic bodies.

Used by tools/people_from_blender.py and tools/make_people.py. Positions are in Blender's axes: x left to right as you look
at the person (their right hand is at minus x), y towards their back, z up. Units are metres.
"""
import numpy as np

HAND, FOREARM, UPPER_ARM = 10, 11, 20   # the numbered patches the sculptor painted on the body, on its right side
FINGERS = {"Thumb": (84, 85, 86, 87), "Index": (88, 89, 90, 91), "Middle": (92, 93, 94, 95), "Ring": (96, 97, 98, 99), "Little": (100, 101, 102, 103)}
ARM = [HAND, FOREARM, UPPER_ARM] + [s for f in FINGERS.values() for s in f]
FOOT = [13] + list(range(26, 46))
SHIN, THIGH, HIPS, BELLY, CHEST = 16, 23, 18, 19, 1
HEAD = [17, 2, 3, 4, 5, 7, 8, 22]

# from the knuckle to the next joint, for a hand whose middle finger is 5.0 cm there
KNUCKLE = {"Index": 0.0455, "Middle": 0.0500, "Ring": 0.0460, "Little": 0.0350}
DEEP = {"Index": 0.0105, "Middle": 0.0105, "Ring": 0.0100, "Little": 0.0090}   # how far under the skin the knuckle joint is


def unit(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-12)


class Body:
    """One of the bodies at its simplest level."""

    def __init__(self, d):
        self.v, self.li, self.start, self.tot, self.set = d["v"], d["li"], d["start"], d["tot"], d["set"]

    def points(self, sets):
        k = np.where(np.isin(self.set, sets))[0]
        return set(np.concatenate([self.li[self.start[i]:self.start[i] + self.tot[i]] for i in k]))

    def ring(self, a, b):
        """The middle of the line where two patches meet."""
        k = sorted(self.points(np.atleast_1d(a)) & self.points(np.atleast_1d(b)))
        return self.v[k].mean(0)


def arm_bones(b):
    """name: (where it starts, where it ends, parent). The right arm."""
    wrist, elbow = b.ring(HAND, FOREARM), b.ring(FOREARM, UPPER_ARM)
    shoulder = b.ring(UPPER_ARM, CHEST)
    shoulder = elbow + unit(shoulder - elbow) * (np.linalg.norm(shoulder - elbow) + 0.012)
    hand_points = b.v[sorted(b.points([HAND]))]
    out = {"UpperArm": (shoulder, elbow, None), "Forearm": (elbow, wrist, "UpperArm")}
    size = np.linalg.norm(b.ring(93, 94) - b.ring(92, 93)) / 0.0321   # against the hand the numbers above were measured on
    back = None
    for f in ("Index", "Middle", "Ring", "Little"):
        a, m, t, nail = FINGERS[f]
        web, pip, dip = b.ring(HAND, a), b.ring(a, m), b.ring(m, [t, nail])
        end = b.v[sorted(b.points([t, nail]))]
        way = unit(dip - pip)
        tip = end[np.argmax((end - dip) @ way)]
        dorsal = unit(b.v[sorted(b.points([nail]))].mean(0) - (dip + tip) / 2)
        mcp = pip + unit(web - pip) * KNUCKLE[f] * size
        # slide the joint to its proper depth under the back of the hand
        up = unit(dorsal - way * np.dot(dorsal, way)) if back is None else back
        near = hand_points[np.linalg.norm(np.cross(hand_points - mcp, up), axis=1) < 0.009]
        top = ((near - mcp) @ up).max()
        mcp = mcp + up * (top - DEEP[f] * size)
        out[f + "1"] = (mcp, pip, "Hand")
        out[f + "2"] = (pip, dip, f + "1")
        out[f + "3"] = (dip, dip + unit(tip - dip) * (np.linalg.norm(tip - dip) * 0.95), f + "2")
    # the four knuckles stand evenly across the hand
    across = unit(out["Index1"][0] - out["Little1"][0])
    first, last = out["Little1"][0] @ across + 0.0019 * size, out["Index1"][0] @ across + 0.0023 * size
    for f, part in (("Little", 0.0), ("Ring", 0.32), ("Middle", 0.685), ("Index", 1.0)):
        h, t, p = out[f + "1"]
        out[f + "1"] = (h + across * (first + (last - first) * part - h @ across), t, p)
    out["Hand"] = (wrist, out["Middle1"][0], "Forearm")
    a, m, t, nail = FINGERS["Thumb"]
    mcp, ip = b.ring(a, m), b.ring(m, [t, nail])
    end = b.v[sorted(b.points([t, nail]))]
    tip = end[np.argmax((end - ip) @ unit(ip - mcp))]
    base = wrist + (mcp - wrist) * 0.42
    out["Thumb1"], out["Thumb2"], out["Thumb3"] = (base, mcp, "Hand"), (mcp, ip, "Thumb1"), (ip, ip + (tip - ip) * 0.95, "Thumb2")
    return out


def body_bones(b):
    """Everything: the spine, the head, both arms and both legs. Right side names end in R and left in L."""
    tall = b.v[:, 2].max()
    arm = arm_bones(b)
    knee, ankle = b.ring(THIGH, SHIN), b.ring(SHIN, 13)
    k = tall / 1.6844   # against the taller body
    hip = np.array([-0.092 * k, 0.004, 0.905 * k])
    ankle = ankle + np.array([0, -0.006, 0.012])
    toes = b.v[sorted(b.points(FOOT))]
    front = toes[:, 1].min()
    ball = np.array([ankle[0] + (toes[toes[:, 1] < front + 0.06, 0].mean() - ankle[0]) * 0.72, front + 0.075, 0.022])
    tip = np.array([toes[toes[:, 1] < front + 0.03, 0].mean(), front + 0.005, 0.014])
    shoulder = arm["UpperArm"][0]
    neck_low, neck_high = np.array([0, 0.022, 1.392 * k]), np.array([0, 0.002, 1.478 * k])
    bones = {
        "Hips": (np.array([0, 0.004, 0.945 * k]), np.array([0, 0.0, 1.03 * k]), None),
        "Spine": (np.array([0, 0.0, 1.03 * k]), np.array([0, 0.0, 1.17 * k]), "Hips"),
        "Chest": (np.array([0, 0.0, 1.17 * k]), neck_low, "Spine"),
        "Neck": (neck_low, neck_high, "Chest"),
        "Head": (neck_high, np.array([0, 0.0, tall]), "Neck"),
    }
    right = {"Shoulder": (np.array([shoulder[0] * 0.14, 0.002, shoulder[2] + 0.028]), shoulder, "Chest")}
    for n, (h, t, p) in arm.items():
        right[n] = (h, t, "Shoulder" if p is None else p)
    right["Thigh"] = (hip, knee, "Hips")
    right["Shin"] = (knee, ankle, "Thigh")
    right["Foot"] = (ankle, ball, "Shin")
    right["Toes"] = (ball, tip, "Foot")
    flip = np.array([-1.0, 1.0, 1.0])
    for n, (h, t, p) in right.items():
        bones[n + "R"] = (h, t, p if p in ("Chest", "Hips") else p + "R")
    for n, (h, t, p) in right.items():
        bones[n + "L"] = (h * flip, t * flip, p if p in ("Chest", "Hips") else p + "L")
    return bones
