"""Decide where everything on the home island goes. Writes one JSON file that the scene builder reads.

Usage:  python plant_island.py <output.json>
"""
import json
import math
import sys
import numpy as np
import island as I

rng = np.random.default_rng(20)
OPEN = (-3.0, -5.0, 8.5)   # kept clear in the middle, so there is room to build a home
out = {}


def slope(x, z, e=0.5):
    return math.degrees(math.atan(math.hypot(float(I.height(x + e, z) - I.height(x - e, z)), float(I.height(x, z + e) - I.height(x, z - e))) / (2 * e)))


def ground_up(x, z, e=0.5):
    n = np.array([float(I.height(x - e, z) - I.height(x + e, z)), 2 * e, float(I.height(x, z - e) - I.height(x, z + e))])
    return n / np.linalg.norm(n)


def in_open(x, z, pad=0.0):
    return math.hypot(x - OPEN[0], z - OPEN[1]) < OPEN[2] + pad


def scatter(count, test, gap, others=(), tries=60000):
    got = []
    P = rng.uniform(-I.SIZE / 2 + 4, I.SIZE / 2 - 4, (tries, 2))
    H, S = I.height(P[:, 0], P[:, 1]), I.soil(P[:, 0], P[:, 1])
    for (x, z), h, s in zip(P, H, S):
        if len(got) >= count:
            break
        if not test(x, z, float(h), float(s)):
            continue
        if any((x - a) ** 2 + (z - b) ** 2 < g * g for a, b, g in others) or any((x - a) ** 2 + (z - b) ** 2 < gap * gap for a, b in got):
            continue
        got.append((float(x), float(z)))
    return got


def put(name, x, z, yaw=None, scale=1.0, sink=0.0, tilt=0.0, follow=0.0, lean=0.0):
    """tilt is random lean in degrees, follow is how much it takes the slope of the ground, 0 to 1."""
    up = ground_up(x, z) * follow + np.array([0, 1, 0]) * (1 - follow)
    up = up + np.array([rng.normal(), 0, rng.normal()]) * math.tan(math.radians(tilt)) * 0.7
    up /= np.linalg.norm(up)
    out.setdefault(name, []).append([round(float(v), 4) for v in (x, float(I.height(x, z)) - sink, z, yaw if yaw is not None else rng.uniform(0, 360), scale, *up, lean)])


wreck = (5.5, 17.5)   # where the container washed up
keep = [(*wreck, 5.0)]
lagoon = lambda x, z, r: math.hypot(x - I.LAGOON[0], z - I.LAGOON[1]) < r

palms = scatter(17, lambda x, z, h, s: 0.75 < h < 4.0 and s > 0.05 and not in_open(x, z, 1.0) and slope(x, z) < 24, 3.7, keep)
spit = scatter(3, lambda x, z, h, s: h > 0.45 and x > 20 and 6 < z < 26, 3.4)
for i, (x, z) in enumerate(palms + spit):
    put("palm_" + "abc"[i % 3], x, z, scale=rng.uniform(0.88, 1.1), tilt=2)
trunks = [(x, z, 0.9) for x, z in palms + spit]

young = scatter(15, lambda x, z, h, s: s > 0.35 and h > 0.9 and not in_open(x, z) and slope(x, z) < 28, 2.2, keep + trunks)
for x, z in young: put("palm_young", x, z, scale=rng.uniform(0.75, 1.15), sink=0.05)
saplings = scatter(9, lambda x, z, h, s: s > 0.7 and not in_open(x, z, 0.5), 2.6, keep + trunks)
for x, z in saplings: put("sapling", x, z, scale=rng.uniform(0.9, 1.5), tilt=4)
near = [(x, z, 0.7) for x, z in young + saplings]
low = scatter(52, lambda x, z, h, s: s > 0.6 and not in_open(x, z, -1.0), 0.9, keep + trunks + near)
for i, (x, z) in enumerate(low): put(["fern_a", "fern_b", "fern_c"][i % 3], x, z, scale=rng.uniform(0.9, 1.5), follow=0.6)
wide = scatter(46, lambda x, z, h, s: s > 0.55 and not in_open(x, z, -0.5), 0.9, keep + trunks + near + [(x, z, 0.7) for x, z in low])
for i, (x, z) in enumerate(wide): put(["broadleaf_a", "broadleaf_b"][i % 2], x, z, scale=rng.uniform(0.9, 1.45), follow=0.6)
tufts = scatter(1250, lambda x, z, h, s: s > 0.35 and rng.random() < 0.25 + 0.75 * s and I.noise(x / 2.3, z / 2.3, 91) > 0.36, 0.34, keep)
for i, (x, z) in enumerate(tufts): put(["grass_a", "grass_b"][i % 2], x, z, scale=rng.uniform(0.65, 1.35), follow=0.7)

hill = [(-22.5, -5.0, "a", 1.25), (-15.0, -14.5, "b", 1.1), (-24.0, -13.0, "a", 0.95), (-13.5, -3.5, "d", 1.3)]
for x, z, k, s in hill: put("boulder_" + k, x, z, scale=s, sink=0.35 * s, follow=0.5, tilt=6)
shore = scatter(13, lambda x, z, h, s: -0.9 < h < 0.35 and not lagoon(x, z, 13), 4.2, keep)
for i, (x, z) in enumerate(shore): put("boulder_" + "abcdcd"[i % 6], x, z, scale=rng.uniform(0.7, 1.35), sink=0.25, follow=0.5, tilt=9)
ring = scatter(9, lambda x, z, h, s: -0.5 < h < 0.35 and lagoon(x, z, 12), 2.6, keep)
for i, (x, z) in enumerate(ring): put("boulder_" + "cd"[i % 2], x, z, scale=rng.uniform(0.6, 1.2), sink=0.15, follow=0.5, tilt=9)
reef = scatter(26, lambda x, z, h, s: -8.0 < h < -1.3, 3.0)
for i, (x, z) in enumerate(reef): put("boulder_" + "abcd"[i % 4], x, z, scale=rng.uniform(0.7, 1.9), sink=0.3, follow=0.7, tilt=12)

for x, z, yaw in ((-16.0, 9.5, 24), (12.5, -17.5, 100), (-28.0, -3.5, 75)): put("driftwood", x, z, yaw, 1.0, 0.18, follow=1.0)
sticks = scatter(16, lambda x, z, h, s: 0.25 < h < 2.6, 2.4, keep + trunks)
for i, (x, z) in enumerate(sticks): put(["branch_a", "branch_b"][i % 2], x, z, scale=rng.uniform(0.9, 1.3), sink=0.02, follow=1.0)

put("container", *wreck, 208, 1.0, 0.42, follow=0.55, lean=5.0)
for name, x, z, yaw, sink, lean in (("barrel_red", 9.6, 13.0, 10, 0.12, 9), ("barrel_steel", 1.6, 16.0, 60, 0.18, 84), ("crate_wood", 2.4, 13.6, 130, 0.08, 4),
                                    ("tyre", -8.5, 11.6, 40, -0.10, 78), ("jerrycan_green", 3.2, 12.4, 200, 0.05, 6), ("crate_wood", 24.6, 12.0, 20, 0.12, 8),
                                    ("bucket", 8.3, 12.2, 0, 0.06, 12), ("lifebuoy", 21.8, 25.0, 70, -0.05, 80)):
    put(name, x, z, yaw, 1.0, sink, follow=0.8, lean=lean)

a = math.radians(I.MOUTH)
for side in (-1, 1):   # two buoys mark the way into the lagoon
    x = I.LAGOON[0] + 16.0 * math.cos(a) - side * 3.0 * math.sin(a); z = I.LAGOON[1] + 16.0 * math.sin(a) + side * 3.0 * math.cos(a)
    out.setdefault("buoy", []).append([round(x, 3), 0.0, round(z, 3), 40.0 * side, 0.8, 0, 1, 0, 0])

json.dump(out, open(sys.argv[1], "w"), separators=(",", ":"))
print({k: len(v) for k, v in out.items()})
