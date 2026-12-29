"""The gull, the tern and the wader. Every point has two places: one for flying, one for standing. shaders/bird.gdshader moves between them.

Usage:  python make_birds.py <output.json>
The scene builder turns the numbers into meshes, because an OBJ file has no room for the second place.
Metres, nose towards -z. The flying bird has its middle at the origin, the standing one has its feet there.
"""
import json
import math
import sys
import numpy as np

BODY, WING, HEAD, LEG = 0.0, 1.0, 2.0, 3.0


def v3(*p):
    return np.array(p, float)


class Bird:
    def __init__(self):
        self.fly, self.stand, self.normal, self.colour, self.uv, self.part, self.index = [], [], [], [], [], [], []

    def point(self, fly, stand, normal, colour, uv=(0, 0), part=(BODY, 0)):
        self.fly.append(fly); self.stand.append(stand); self.normal.append(normal / (np.linalg.norm(normal) + 1e-9))
        self.colour.append(colour); self.uv.append(uv); self.part.append(part)
        return len(self.fly) - 1

    def face(self, *k):
        for a, b in zip(k[1:-1], k[2:]):
            self.index += [k[0], a, b]


def frame(points, i):
    n = len(points)
    t = np.array(points[min(i + 1, n - 1)]) - np.array(points[max(i - 1, 0)])
    t /= np.linalg.norm(t)
    side = v3(1, 0, 0)
    up = np.cross(side, t)
    return side, up if up[1] > 0 or abs(t[1]) > 0.7 else -up


def bird(kind):
    b = Bird()
    gull, wader = kind == "gull", kind == "wader"
    white, black = (0.95, 0.95, 0.92), (0.07, 0.07, 0.08)
    grey = {"gull": (0.50, 0.56, 0.61), "tern": (0.68, 0.73, 0.77), "wader": (0.52, 0.42, 0.32)}[kind]
    beak = {"gull": (0.95, 0.68, 0.10), "tern": (0.96, 0.42, 0.10), "wader": (0.13, 0.11, 0.10)}[kind]
    foot = {"gull": (0.93, 0.62, 0.20), "tern": (0.80, 0.16, 0.10), "wader": (0.20, 0.18, 0.16)}[kind]
    slim = {"gull": 1.0, "tern": 0.80, "wader": 0.98}[kind]
    tall = 0.075 if wader else 0.0      # long legs

    # the body, from the root of the tail to the front of the head: (place), (half height, half width), flying and standing
    fly = [((0, .016, .215), (.016, .030)), ((0, .008, .135), (.043, .050)), ((0, -.004, .025), (.066, .070)), ((0, -.004, -.080), (.064, .068)), ((0, .006, -.155), (.048, .050)),
           ((0, .016, -.205), (.037, .036)), ((0, .023, -.240), (.040, .035)), ((0, .026, -.274), (.037, .033)), ((0, .019, -.305), (.021, .018))]
    stand = [(0, .152, .185), (0, .168, .112), (0, .188, .018), (0, .218, -.062), (0, .262, -.100), (0, .300, -.112), (0, .334, -.122), (0, .350, -.150), (0, .345, -.186)]
    stand = [(x, y + tall, z) for x, y, z in stand]
    sides = 8
    rings = []
    for i, ((p, (h, w)), q) in enumerate(zip(fly, stand)):
        fs, fu = frame([k[0] for k in fly], i)
        ss, su = frame(stand, i)
        if i >= 6:
            su = v3(0, 1, 0.12)
        ring = []
        part = HEAD if i >= 6 else BODY
        for k in range(sides):
            a = 2 * math.pi * (k + 0.5) / sides
            c, s = math.cos(a), math.sin(a)
            up = s > 0
            w1, h1 = (w * slim, h * slim) if i < 6 else (w * (0.94 if gull else 0.82), h * (0.94 if gull else 0.82))
            colour = white
            if i < 4 and s > 0.75:
                colour = grey
            if wader and s > (0.2 if i > 4 else 0.3) and i > 3:
                colour = tuple(x * (1.10 if k % 2 else 0.86) for x in grey)     # a speckled neck and a brown cap
            if kind == "tern" and i in (6, 7, 8) and s > 0.3:
                colour = black          # the black cap
            if not gull and i < 6:
                colour = tuple(x * 0.97 for x in colour)
            n = fs * c / max(w1, .01) + fu * s / max(h1, .01)
            ring.append(b.point(v3(*p) + fs * c * w1 + fu * s * h1, v3(*q) + ss * c * w1 + su * s * h1, n, colour, (i / 8, k / sides), (part, 0)))
        rings.append(ring)
    for r0, r1 in zip(rings[:-1], rings[1:]):
        for k in range(sides):
            j = (k + 1) % sides
            b.face(r0[k], r0[j], r1[j], r1[k])

    # the beak
    long = {"gull": 0.055, "tern": 0.062, "wader": 0.098}[kind]
    thick = {"gull": 0.0115, "tern": 0.0072, "wader": 0.0066}[kind]
    f0, s0 = v3(0, .015, -.300), v3(0, .341 + tall, -.181)
    base = []
    for x, y in ((0, 1), (1, 0), (0, -1), (-1, 0)):
        base.append(b.point(f0 + v3(x * thick * 0.75, y * thick, 0), s0 + v3(x * thick * 0.75, y * thick, 0), v3(x, y, 0), beak, part=(HEAD, 0)))
    mid = []
    for x, y in ((0, 1), (1, 0), (0, -1), (-1, 0)):
        c = (0.86, 0.16, 0.10) if gull and y < 0 else beak
        mid.append(b.point(f0 + v3(x * thick * 0.55, y * thick * 0.95, -long * 0.66), s0 + v3(x * thick * 0.55, y * thick * 0.95, -long * 0.66), v3(x, y, 0), c, part=(HEAD, 0)))
    tip = b.point(f0 + v3(0, -thick * 0.75, -long), s0 + v3(0, -thick * 0.75, -long), v3(0, 0, -1), beak if gull else black, part=(HEAD, 0))
    for k in range(4):
        j = (k + 1) % 4
        b.face(base[k], base[j], mid[j], mid[k])
        b.face(mid[k], mid[j], tip)
    # eyes
    for s in (-1, 1):
        for r, c, lift in ((0.0088, (0.90, 0.80, 0.30) if gull else black, 0.0), (0.0055, black, 0.0016)):
            fc, sc = v3(s * (0.0325 * (0.94 if gull else 0.82) + lift), .033, -.281), v3(s * (0.0325 * (0.94 if gull else 0.82) + lift), .357 + tall, -.158)
            ids = [b.point(fc + v3(0, r * math.sin(a), r * math.cos(a)), sc + v3(0, r * math.sin(a), r * math.cos(a)), v3(s, 0.1, -0.1), c, part=(HEAD, 0)) for a in np.linspace(0, 2 * math.pi, 6, endpoint=False)]
            b.face(*ids)

    # the tail: a fan for the gull, a fork for the tern
    ends = [(-0.075, .300), (-0.040, .330), (0.0, .335), (0.040, .330), (0.075, .300)] if gull or wader else [(-0.050, .400), (-0.030, .300), (0.0, .262), (0.030, .300), (0.050, .400)]
    root = [b.point(v3(x * 0.42, .018, .190), v3(x * 0.42, .154 + tall, .160), v3(0, 1, 0), grey if wader else white, (0.8, 0.5)) for x, _ in ends]
    out = [b.point(v3(x, .014, z), v3(x * 0.55, .132 + tall - (z - .30) * 0.20, .185 + (z - .19) * 0.98), v3(0, 1, 0), grey if wader else white, (1.0, 0.5)) for x, z in ends]
    for i in range(4):
        b.face(root[i], root[i + 1], out[i + 1], out[i])

    # the wings. s: metres out from the shoulder, then the front and back edges
    if gull:
        shape = [(0.0, -.095, .088), (.10, -.125, .084), (.20, -.150, .074), (.30, -.166, .056), (.40, -.140, .056), (.50, -.092, .066), (.60, -.022, .076), (.67, .050, .066)]
        wrist, full = 0.30, 0.67
    elif wader:
        shape = [(0.0, -.085, .078), (.08, -.112, .070), (.16, -.132, .056), (.23, -.142, .040), (.32, -.112, .036), (.41, -.060, .044), (.50, .012, .058), (.57, .084, .090)]
        wrist, full = 0.23, 0.57
    else:
        shape = [(0.0, -.080, .062), (.09, -.108, .054), (.18, -.130, .042), (.26, -.142, .026), (.36, -.116, .020), (.46, -.066, .030), (.56, .006, .048), (.65, .092, .100)]
        wrist, full = 0.26, 0.65
    shoulder = 0.046 * slim
    for side in (-1, 1):
        rows = []
        for s, front, rear in shape:
            t = s / full
            row = []
            for j, c in enumerate((0.0, 0.30, 0.72, 1.0)):
                z = front + (rear - front) * c
                arch = 0.020 * (1 - t) * math.sin(math.pi * min(c * 1.25 + 0.05, 1.0))
                f = v3(side * (shoulder + s), 0.036 + arch, z)
                # folded: from the shoulder back past the tail, the back edge of the wing uppermost
                u = t ** 0.85
                line = v3(0, .236 + tall - .100 * u + .012 * math.sin(math.pi * u), -.060 + (.330 if wader else .400) * u)
                high, low = 0.030 * (1 - u) + 0.006 + 0.014 * math.sin(math.pi * u), -0.062 * math.sin(math.pi * min(u * 0.80 + 0.16, 1)) - 0.002
                y = low + (high - low) * c
                wide = 0.070 * slim * (1 - u ** 1.6) + 0.007
                bulge = 0.014 * math.sin(math.pi * c) + 0.004
                g = line + v3(side * (wide * (1 - 0.30 * c) + bulge), y, y * 0.25)
                colour = grey
                if t > (0.72 if gull else 0.70 if wader else 0.86):
                    colour = black if not wader else tuple(x * 0.62 for x in grey)
                elif wader and j == 2 and t < 0.66:
                    colour = white       # a pale bar along the wing
                elif gull and c == 1.0 and t < 0.7:
                    colour = white       # the pale back edge
                if gull and t > 0.97:
                    colour = white       # a white spot at the very tip
                row.append(b.point(f, g, v3(0, 1, -0.1), colour, (t, c), (WING, s)))
            rows.append(row)
        for r0, r1 in zip(rows[:-1], rows[1:]):
            for j in range(3):
                q = (r0[j], r1[j], r1[j + 1], r0[j + 1])
                b.face(*(q if side > 0 else q[::-1]))

    # legs, tucked up under the tail or stood on
    for side in (-1, 1):
        top_f, top_s = v3(side * .020, -.036, .10), v3(side * .026, .140 + tall, .030)
        kn_f, kn_s = v3(side * .018, -.034, .155), v3(side * .029, .070 + tall * 0.6, .046)
        an_f, an_s = v3(side * .016, -.020, .215), v3(side * .031, .006, .024)
        rows = []
        for pf, ps, r in ((top_f, top_s, .0085), (kn_f, kn_s, .0052), (an_f, an_s, .0045)):
            rows.append([b.point(pf + v3(r * math.cos(a), r * math.sin(a), 0), ps + v3(r * math.cos(a), 0, r * math.sin(a)), v3(math.cos(a), 0, math.sin(a)), foot, part=(LEG, 0)) for a in (0.5, 2.6, 4.7)])
        for r0, r1 in zip(rows[:-1], rows[1:]):
            for k in range(3):
                b.face(r0[k], r0[(k + 1) % 3], r1[(k + 1) % 3], r1[k])
        toes = [(0, .030), (-.026, -.030), (0, -.040), (.026, -.030)]
        ids = [b.point(an_f + v3(x * 0.3, 0, .010 - z * 0.7), v3(side * .031 + x, .003, .012 + z), v3(0, 1, 0), foot, part=(LEG, 0)) for x, z in toes]
        b.face(*ids)

    # every triangle the right way round, in the order the game wants
    for i in range(0, len(b.index), 3):
        x, y, z = b.index[i:i + 3]
        n = np.cross(b.fly[y] - b.fly[x], b.fly[z] - b.fly[x])
        if np.dot(n, b.normal[x] + b.normal[y] + b.normal[z]) > 0:
            b.index[i + 1], b.index[i + 2] = z, y
    scale = {"gull": 1.0, "tern": 0.66, "wader": 0.50}[kind]
    flat = lambda rows, k=5: [round(float(x), k) for r in rows for x in r]
    return {"fly": flat(np.array(b.fly) * scale), "stand": flat(np.array(b.stand) * scale), "normal": flat(b.normal, 3), "colour": flat(b.colour, 3), "uv": flat(b.uv, 3),
            "part": flat([(p, s * scale) for p, s in b.part], 4), "index": b.index, "wrist": wrist * scale, "shoulder": shoulder * scale, "neck": round(0.20 * scale, 4), "lift": round((0.200 + tall) * scale, 4)}


if __name__ == "__main__":
    out = {k: bird(k) for k in ("gull", "tern", "wader")}
    json.dump(out, open(sys.argv[1], "w"), separators=(",", ":"))
    print({k: (len(v["fly"]) // 3, len(v["index"]) // 3) for k, v in out.items()}, "points and triangles")
