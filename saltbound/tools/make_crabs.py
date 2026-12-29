"""Crabs. Each point knows which part of the crab it is on, so that shaders/crab.gdshader can make it walk.

Usage:  python make_crabs.py <output.json>
Metres. The crab looks towards -z and walks sideways, along x. Its feet are at y = 0.
"""
import json
import math
import random
import sys
import numpy as np

BODY, LEG, CLAW, EYE, SHELL = 0, 1, 2, 3, 4


def v3(*p):
    return np.array(p, float)


def unit(v):
    return v / (np.linalg.norm(v) + 1e-9)


class Shape:
    def __init__(self):
        self.v, self.c, self.part, self.joint, self.f = [], [], [], [], []

    def add(self, verts, faces, colour, part, joint=(0, 0, 0)):
        """part: (which part, how far out along it from 0 to 1). joint: (where it is hinged, its place in the step)."""
        o = len(self.v)
        n = len(verts)
        self.v += [np.asarray(p, float) for p in verts]
        self.c += [colour] * n if np.ndim(colour) == 1 else list(colour)
        self.part += [part] * n if np.ndim(part) == 1 else list(part)
        self.joint += [joint] * n
        self.f += [tuple(i + o for i in t) for t in faces]

    def tube(self, path, radii, sides, colours, part, joint, flat=1.0):
        verts, cols, parts, faces = [], [], [], []
        side = None
        n = len(path)
        for i, p in enumerate(path):
            t = unit(path[min(i + 1, n - 1)] - path[max(i - 1, 0)])
            ref = v3(0, 1, 0) if abs(t[1]) < 0.9 else v3(0, 0, 1)
            side = unit(np.cross(ref, t)) if side is None else unit(side - t * np.dot(side, t))
            up = np.cross(t, side)
            for k in range(sides):
                a = 2 * math.pi * (k + 0.5) / sides
                verts.append(p + radii[i] * (math.cos(a) * side * flat + math.sin(a) * up))
                cols.append(colours[i]); parts.append(part[i])
        for i in range(n - 1):
            for k in range(sides):
                j = (k + 1) % sides
                a, b, c, d = i * sides + k, i * sides + j, (i + 1) * sides + j, (i + 1) * sides + k
                faces += [(a, b, c), (a, c, d)]
        for i, flip in ((0, 1), (n - 1, 0)):
            if radii[i] > 0.002:
                ring = [i * sides + k for k in range(sides)]
                faces += [(ring[0], ring[k + flip], ring[k + 1 - flip]) for k in range(1, sides - 1)]
        self.add(verts, faces, cols, parts, joint)

    def done(self, scale):
        v = np.array(self.v)
        f = np.array(self.f)
        n = np.zeros_like(v)
        a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
        g = np.cross(b - a, c - a)
        for k in range(3):
            np.add.at(n, f[:, k], g)
        n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
        flat = lambda rows, k=5: [round(float(x), k) for r in rows for x in r]
        return {"at": flat(v * scale), "normal": flat(n, 3), "colour": flat(self.c, 3), "part": flat(self.part, 3),
                "joint": flat([(j[0][0] * scale, j[0][1] * scale, j[0][2] * scale, j[1]) if np.ndim(j[0]) else (0, 0, 0, 0) for j in self.joint]),
                "index": [int(i) for t in f for i in (t[0], t[2], t[1])]}


def outline(a, w, d, back):
    """The rim of the shell: broad across the front, narrower behind. Angle 0 is +x, and -z is the front."""
    c, s = math.cos(a), math.sin(a)
    e = 2 / 3.4
    x, z = w * abs(c) ** e * (1 if c > 0 else -1), d * abs(s) ** e * (1 if s > 0 else -1)
    return x * (1 - back * max(z / d + 0.2, 0) / 1.2), z


def crab(kind):
    m, rng = Shape(), random.Random(4)
    ghost = kind == "ghost"
    top, spot, belly = ((0.86, 0.74, 0.54), (0.60, 0.46, 0.32), (0.95, 0.90, 0.80)) if ghost else ((0.20, 0.27, 0.22), (0.62, 0.66, 0.46), (0.74, 0.66, 0.56))
    claw, tips = ((0.96, 0.91, 0.82), (0.99, 0.97, 0.92)) if ghost else ((0.62, 0.17, 0.12), (0.93, 0.86, 0.76))
    leg, foot = ((0.90, 0.78, 0.60), (0.74, 0.58, 0.40)) if ghost else ((0.42, 0.16, 0.12), (0.15, 0.15, 0.14))
    w, d, back = (0.074, 0.056, 0.22) if ghost else (0.078, 0.066, 0.30)
    lift, high = (0.050, 0.060) if ghost else (0.028, 0.040)

    # the shell
    n = 14
    layers = [(0.60, 0.0, belly), (0.92, 0.22, belly), (1.0, 0.46, top), (0.93, 0.74, top), (0.66, 0.95, top)]
    rings = []
    for k, y, c in layers:
        for i in range(n):
            x, z = outline(2 * math.pi * i / n, w * k, d * k, back)
            m.v.append(v3(x, lift + high * y, z))
            m.c.append(spot if (i * 5 + int(y * 10)) % 4 == 0 and y > 0.5 else c)
            m.part.append((BODY, 0)); m.joint.append((v3(0, 0, 0), 0))
        rings.append([len(m.v) - n + i for i in range(n)])
    for r0, r1 in zip(rings[:-1], rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            m.f += [(r0[i], r1[i], r1[j]), (r0[i], r1[j], r0[j])]
    for ring, y, up, c in ((rings[-1], lift + high * 1.02, 1, top), (rings[0], lift - 0.004, 0, belly)):
        m.v.append(v3(0, y, 0)); m.c.append(c); m.part.append((BODY, 0)); m.joint.append((v3(0, 0, 0), 0))
        o = len(m.v) - 1
        for i in range(n):
            j = (i + 1) % n
            m.f.append((ring[i], o, ring[j]) if up else (ring[j], o, ring[i]))

    # eyes, on stalks
    tall = 0.044 if ghost else 0.018
    for s in (-1, 1):
        at = v3(s * (0.026 if ghost else 0.038), lift + high * 0.62, -d * 0.93)
        up = v3(s * 0.006, tall, -0.003)
        j = (at, 0)
        m.tube([at, at + up * 0.6], [0.0042, 0.0036], 4, [top, top], [(EYE, 0), (EYE, 0.6)], j)
        c, r, l = at + up, 0.0082 if ghost else 0.0070, 0.0135 if ghost else 0.0080
        pts = [c + v3(0, l, 0), c + v3(0, -l * 0.9, 0)] + [c + v3(r * math.cos(a), 0.0, r * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 6, endpoint=False)]
        m.add(pts, [(0, 2 + (k + 1) % 6, 2 + k) for k in range(6)] + [(1, 2 + k, 2 + (k + 1) % 6) for k in range(6)], (0.05, 0.04, 0.05), (EYE, 1.0), j)

    # four pairs of legs: up to the knee, down to a sharp toe
    for s in (-1, 1):
        for i, (z, turn, long) in enumerate(((-0.030, -34, 0.92), (-0.010, -8, 1.08), (0.012, 18, 1.08), (0.030, 46, 0.92))):
            a = math.radians(turn)
            out = v3(s * math.cos(a), 0, math.sin(a))
            hip = v3(s * w * 0.80, lift + high * 0.32, z)
            r = long * (0.150 if ghost else 0.158)
            knee_up = 0.058 if ghost else 0.040
            path = [hip, hip + out * r * 0.44 + v3(0, knee_up, 0), hip + out * r * 0.74 + v3(0, knee_up * 0.45, 0), v3(0, 0, 0)]
            toe = hip + out * r
            path[3] = v3(toe[0], 0.0, toe[2])
            thick = [0.0085, 0.0098, 0.0060, 0.0012] if ghost else [0.0105, 0.0135, 0.0078, 0.0014]
            m.tube(path, thick, 4, [leg, leg, foot, foot], [(LEG, 0.0), (LEG, 0.44), (LEG, 0.78), (LEG, 1.0)], (hip, ((i + (s > 0)) % 2) * 0.5 + i * 0.06), flat=0.62)

    # and two claws, one of them bigger
    for s, big in ((-1, 0.78), (1, 1.18)):
        base = v3(s * w * 0.72, lift + high * 0.30, -d * 0.62)
        j = (base, 0.5 if s > 0 else 0.0)
        elbow = base + v3(s * 0.042, 0.004, -0.026)
        wrist = base + v3(s * 0.018, -0.006, -0.062)
        m.tube([base, elbow, wrist], [0.0085, 0.0125 * big, 0.0095 * big], 5, [leg, claw, claw], [(CLAW, 0), (CLAW, 0.5), (CLAW, 0.8)], j)
        # the hand and its fixed finger, then the finger that moves
        way = unit(v3(-s * 0.55, -0.10, -0.83))
        side = unit(np.cross(way, v3(0, 1, 0)))
        up = np.cross(side, way)
        hand = [wrist - way * 0.004, wrist + way * 0.016 * big, wrist + way * 0.034 * big, wrist + way * 0.052 * big - up * 0.004 * big, wrist + way * 0.072 * big - up * 0.001 * big]
        m.tube(hand, [0.0080 * big, 0.0185 * big, 0.0165 * big, 0.0085 * big, 0.0012], 6, [claw, claw, claw, tips, tips], [(CLAW, 1)] * 5, j, flat=0.62)
        thumb = [wrist + way * 0.034 * big + up * 0.010 * big, wrist + way * 0.052 * big + up * 0.017 * big, wrist + way * 0.070 * big + up * 0.008 * big]
        m.tube(thumb, [0.0078 * big, 0.0062 * big, 0.0010], 5, [claw, tips, tips], [(CLAW, 1), (CLAW, 1.3), (CLAW, 1.6)], j, flat=0.62)
    return m.done(1.22 if ghost else 1.30)


def hermit():
    """A hermit crab in a borrowed turban shell. It walks forward, with its house on its back."""
    m = Shape()
    red, pale, dark = (0.80, 0.33, 0.16), (0.97, 0.74, 0.50), (0.42, 0.14, 0.10)
    house = [(0.90, 0.80, 0.64), (0.93, 0.86, 0.72), (0.62, 0.40, 0.26)]
    # the shell: a coil that gets fatter towards its mouth
    turns, steps, sides = 3.2, 9, 7
    n = int(turns * steps)
    path, rad, cols = [], [], []
    axis = unit(v3(0.15, 0.62, 0.95))         # from the mouth back and up to the point
    p1 = unit(np.cross(axis, v3(0, 1, 0))); p2 = np.cross(axis, p1)
    for i in range(n + 1):
        t = i / n
        g = t ** 1.2
        a = turns * 2 * math.pi * t + 0.8
        path.append(v3(0, 0.030, 0.012) + axis * 0.070 * (1 - g) + (p1 * math.cos(a) + p2 * math.sin(a)) * 0.021 * g)
        rad.append(max(0.0245 * g, 0.0012)); cols.append(house[int(t * 26) % 3])
    m.tube(path, rad, sides, cols, [(SHELL, 0)] * (n + 1), (v3(0, 0, 0), 0))
    # what sticks out at the front
    mouth = v3(0, 0.026, -0.022)
    m.tube([mouth + v3(0, 0, 0.02), mouth + v3(0, 0.002, -0.014)], [0.016, 0.011], 6, [dark, red], [(CLAW, 0), (CLAW, 0.4)], (mouth, 0))
    for s in (-1, 1):
        at = mouth + v3(s * 0.007, 0.008, -0.012)
        j = (mouth, 0)
        m.tube([at, at + v3(s * 0.003, 0.018, -0.006)], [0.0022, 0.0018], 4, [pale, pale], [(EYE, 0), (EYE, 0.7)], j)
        c = at + v3(s * 0.0035, 0.021, -0.007)
        pts = [c + v3(0, 0.0045, 0), c + v3(0, -0.004, 0)] + [c + v3(0.0036 * math.cos(a), 0, 0.0036 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 5, endpoint=False)]
        m.add(pts, [(0, 2 + (k + 1) % 5, 2 + k) for k in range(5)] + [(1, 2 + k, 2 + (k + 1) % 5) for k in range(5)], (0.05, 0.04, 0.05), (EYE, 1.0), j)
        big = 1.25 if s < 0 else 0.85
        w = mouth + v3(s * 0.014, -0.006, -0.020)
        m.tube([mouth + v3(s * 0.008, -0.004, -0.004), w, w + v3(-s * 0.003, -0.002, -0.020 * big), w + v3(-s * 0.007, -0.002, -0.036 * big)], [0.0045, 0.0066, 0.0095 * big, 0.0010], 5,
               [red, red, red, pale], [(CLAW, 0.3), (CLAW, 0.7), (CLAW, 1), (CLAW, 1)], (mouth, 0.5 if s > 0 else 0.0), flat=0.8)
        for i, turn in enumerate((-38, 4)):
            a = math.radians(turn)
            out = v3(s * math.cos(a), 0, math.sin(a) * 1.0 - 0.15)
            hip = mouth + v3(s * 0.010, -0.002, 0.002 + i * 0.006)
            toe = hip + out * 0.052
            m.tube([hip, hip + out * 0.026 + v3(0, 0.014, 0), v3(toe[0], 0, toe[2])], [0.0038, 0.0042, 0.0008], 4, [red, pale, dark], [(LEG, 0), (LEG, 0.5), (LEG, 1)], (hip, ((i + (s > 0)) % 2) * 0.5))
    return m.done(1.25)


if __name__ == "__main__":
    out = {"ghost": crab("ghost"), "rock": crab("rock"), "hermit": hermit()}
    json.dump(out, open(sys.argv[1], "w"), separators=(",", ":"))
    print({k: (len(v["at"]) // 3, len(v["index"]) // 3) for k, v in out.items()}, "points and triangles")
