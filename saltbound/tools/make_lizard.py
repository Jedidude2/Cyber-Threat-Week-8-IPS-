"""A lizard, one metre long. shaders/lizard.gdshader makes it walk, and paints it as a small skink or a big monitor.

Usage:  python make_lizard.py <output.json>
Nose towards -z, feet at y = 0. The numbers are laid out like those of make_crabs.py.
"""
import json
import math
import sys
import numpy as np
from make_crabs import Shape, v3, unit

BODY, LEG, EYE, TONGUE = 0, 1, 2, 3


def lizard():
    m = Shape()
    back, belly, dark = (0.60, 0.50, 0.36), (0.90, 0.82, 0.64), (0.04, 0.04, 0.04)
    # where along it, half as wide, half as high, how high its middle is
    rows = [(-0.300, .010, .008, .070), (-0.278, .022, .016, .071), (-0.245, .031, .024, .074), (-0.212, .034, .026, .074), (-0.175, .025, .023, .068), (-0.110, .040, .031, .060), (-0.020, .049, .034, .054),
            (0.070, .046, .032, .052), (0.140, .034, .027, .050), (0.210, .023, .021, .046), (0.330, .016, .016, .036), (0.480, .010, .010, .022), (0.600, .006, .006, .012), (0.700, .0015, .0015, .008)]
    n, rings = 8, []
    for z, w, h, y in rows:
        ring = []
        for k in range(n):
            a = 2 * math.pi * (k + 0.5) / n
            m.v.append(v3(w * math.cos(a), y + h * math.sin(a), z))
            m.c.append(back if math.sin(a) > -0.3 else belly)
            m.part.append((BODY, (z + 0.3))); m.joint.append((v3(0, 0, 0), 0))
            ring.append(len(m.v) - 1)
        rings.append(ring)
    for r0, r1 in zip(rings[:-1], rings[1:]):
        for k in range(n):
            j = (k + 1) % n
            m.f += [(r0[k], r1[k], r1[j]), (r0[k], r1[j], r0[j])]
    m.f += [(rings[0][0], rings[0][k], rings[0][k + 1]) for k in range(1, n - 1)]
    for s in (-1, 1):
        c = v3(s * 0.027, 0.086, -0.246)
        r = 0.0085
        pts = [c + v3(s * r * 0.7, r * 0.3, 0)] + [c + v3(0, r * math.sin(a), r * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 6, endpoint=False)]
        m.add(pts, [(0, 1 + k, 1 + (k + 1) % 6) if s < 0 else (0, 1 + (k + 1) % 6, 1 + k) for k in range(6)], dark, (EYE, 0.05))
        for z, turn, phase in ((-0.105, -24, 0.0 if s < 0 else 0.5), (0.125, 26, 0.5 if s < 0 else 0.0)):
            a = math.radians(turn)
            out = v3(s * math.cos(a), 0, math.sin(a))
            hip = v3(s * 0.030, 0.052, z)
            knee = hip + out * 0.052 + v3(0, 0.016, 0)
            foot = v3(hip[0] + out[0] * 0.088, 0.007, hip[2] + out[2] * 0.088 - 0.016)
            m.tube([hip, knee, foot], [0.0150, 0.0125, 0.0080], 5, [back] * 3, [(LEG, 0), (LEG, 0.55), (LEG, 1)], (hip, phase))
            for t in (-34, 0, 34):          # toes
                q = math.radians(t) + (0.35 * s)
                tip = foot + v3(math.sin(q) * 0.030, -0.005, -math.cos(q) * 0.030)
                side = v3(math.cos(q), 0, math.sin(q)) * 0.0045
                m.add([foot - side, foot + side, tip], [(0, 1, 2), (0, 2, 1)], back, (LEG, 1), (hip, phase))
    t0 = v3(0, 0.064, -0.302)               # the tongue only shows when it comes out
    m.add([t0 + v3(-0.003, 0, 0), t0 + v3(0.003, 0, 0), t0 + v3(0.003, 0, -0.045), t0 + v3(0.011, 0, -0.070), t0 + v3(0, 0, -0.052), t0 + v3(-0.011, 0, -0.070), t0 + v3(-0.003, 0, -0.045)],
          [(0, 1, 2), (0, 2, 6), (6, 2, 4), (2, 3, 4), (6, 4, 5)], (0.30, 0.12, 0.30), (TONGUE, 0))
    return m.done(1.0)


if __name__ == "__main__":
    out = {"lizard": lizard()}
    json.dump(out, open(sys.argv[1], "w"), separators=(",", ":"))
    print({k: (len(v["at"]) // 3, len(v["index"]) // 3) for k, v in out.items()}, "points and triangles")
