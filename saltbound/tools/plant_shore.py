"""Shrubs, crab holes, shells and what the tide left behind on the home island. Writes one JSON file for the scene builder.

Usage:  python plant_shore.py <island_plants.json> <output.json>
The trees, rocks and grass come from plant_island.py. This goes round them, and leaves the middle open to build on.
"""
import json
import math
import sys
import numpy as np
import island as I

rng = np.random.default_rng(64)
OPEN = (-3.0, -5.0, 9.3)      # nothing in here, it is where people build
SIZES = {"palm": 1.3, "boulder": 1.25, "container": 5.2, "driftwood": 1.6, "palm_young": 0.9, "sapling": 0.8, "barrel": 1.0, "crate": 1.0, "tyre": 0.8, "bucket": 0.6, "lifebuoy": 0.8, "jerrycan": 0.7}
there = json.load(open(sys.argv[1]))
used = []
for name, rows in there.items():
    size = max((s for k, s in SIZES.items() if name.startswith(k)), default=0)
    if size:
        used += [(r[0], r[2], size * (r[4] if name.startswith("boulder") else 1)) for r in rows]
out = {}


def height(x, z):
    return float(I.height(x, z))


def soil(x, z):
    return float(I.soil(x, z))


def pool(x, z):
    return math.hypot(x - I.LAGOON[0], z - I.LAGOON[1])


def ground_up(x, z, e=0.4):
    n = np.array([height(x - e, z) - height(x + e, z), 2 * e, height(x, z - e) - height(x, z + e)])
    return n / np.linalg.norm(n)


def put(name, x, z, yaw=None, scale=1.0, sink=0.0, follow=0.0, lean=0.0):
    up = ground_up(x, z) * follow + np.array([0, 1, 0]) * (1 - follow)
    up /= np.linalg.norm(up)
    out.setdefault(name, []).append([round(float(v), 3) for v in (x, height(x, z) - sink, z, yaw if yaw is not None else rng.uniform(0, 360), scale, *up, lean)])


def free(x, z, gap, far=True):
    if far and math.hypot(x - OPEN[0], z - OPEN[1]) < OPEN[2] + gap * 0.5:
        return False
    return all(math.hypot(x - a, z - b) > g + gap * 0.5 for a, b, g in used)


def clumps(name, middles, each, apart, test, sizes, wide=1.5, sink=0.03, follow=0.3, takes=0.5):
    """Plants grow in company: find a middle that suits them, then put a few round it, the biggest inside."""
    starts, tries = [], 0
    while len(starts) < middles and tries < 20000:
        tries += 1
        x, z = rng.uniform(-36, 36, 2)
        if test(x, z, height(x, z), soil(x, z)) and free(x, z, 1.0) and all(math.hypot(x - a, z - b) > apart for a, b in starts):
            starts.append((x, z))
    for x0, z0 in starts:
        got, tries = 0, 0
        while got < each and tries < 200:
            tries += 1
            far = rng.uniform(0, wide) * (0.4 + 0.6 * got / each)
            a = rng.uniform(0, 6.283)
            x, z = x0 + far * math.cos(a), z0 + far * math.sin(a)
            if not test(x, z, height(x, z), soil(x, z)) or not free(x, z, takes):
                continue
            big = sizes[1] + (sizes[0] - sizes[1]) * min(far / wide, 1) * rng.uniform(0.6, 1.1)
            put(name, x, z, scale=big, sink=sink, follow=follow)
            used.append((x, z, takes * big))
            got += 1


def scatter(name, count, test, gap, sizes, sink=0.0, follow=1.0, clear=0.2, names=None):
    got, tries = [], 0
    while len(got) < count and tries < 30000:
        tries += 1
        x, z = rng.uniform(-40, 40, 2)
        if test(x, z, height(x, z), soil(x, z)) and free(x, z, clear) and all(math.hypot(x - a, z - b) > gap for a, b in got):
            got.append((x, z))
            put(names[len(got) % len(names)] if names else name, x, z, scale=rng.uniform(*sizes), sink=sink, follow=follow)
    return got


sea = lambda x, z: pool(x, z) > 13.5
clumps("pandanus", 7, 1, 9.0, lambda x, z, h, s: 0.80 < h < 2.0 and sea(x, z) and s < 0.75, (0.92, 1.18), 0.5, 0.05, 0.0, 0.9)
clumps("banana", 2, 4, 14.0, lambda x, z, h, s: 1.7 < h < 3.3 and s > 0.8 and x < 6, (0.80, 1.12), 2.0, 0.05, 0.0, 0.7)
clumps("hibiscus", 6, 3, 7.5, lambda x, z, h, s: 1.35 < h < 3.4 and s > 0.6, (0.72, 1.10), 1.7, 0.05, 0.1, 0.75)
clumps("sea_lettuce", 9, 5, 6.0, lambda x, z, h, s: 0.85 < h < 1.65 and s < 0.75, (0.62, 1.20), 2.0, 0.05, 0.5, 0.62)
clumps("spinifex", 6, 6, 6.0, lambda x, z, h, s: 0.70 < h < 1.45 and s < 0.45, (0.7, 1.15), 1.7, 0.03, 0.4, 0.36)
clumps("nest_fern", 7, 2, 5.0, lambda x, z, h, s: h > 1.5 and s > 0.7, (0.75, 1.2), 1.1, 0.03, 0.5, 0.5)
clumps("taro", 4, 5, 5.0, lambda x, z, h, s: 0.40 < h < 1.25 and 8.5 < pool(x, z) < 14.5, (0.62, 1.05), 1.6, 0.05, 0.2, 0.42)
clumps("reeds", 4, 6, 5.0, lambda x, z, h, s: -0.16 < h < 0.22 and pool(x, z) < 12.5, (0.7, 1.1), 1.7, 0.0, 0.0, 0.30)
clumps("vine", 8, 1, 6.0, lambda x, z, h, s: 0.55 < h < 1.05 and s < 0.3, (0.9, 1.2), 0.5, 0.0, 1.0, 0.8)
palms = [(r[0], r[2]) for k in ("palm_a", "palm_b", "palm_c") for r in there[k]]
for x, z in [palms[i] for i in rng.permutation(len(palms))[:12]]:
    a, r = rng.uniform(0, 6.283), rng.uniform(1.2, 2.6)
    x, z = x + r * math.cos(a), z + r * math.sin(a)
    if height(x, z) > 0.4 and free(x, z, 0.5):
        put("old_frond", x, z, scale=rng.uniform(0.85, 1.15), follow=1.0)
        used.append((x, z, 0.8))
scatter("crab_hole", 30, lambda x, z, h, s: 0.34 < h < 0.98 and s < 0.12, 1.5, (0.8, 1.3))
scatter("shell", 54, lambda x, z, h, s: 0.05 < h < 0.80 and s < 0.1, 0.8, (0.9, 1.6), names=["shell_cone", "shell_fan", "shell_fan", "shell_spire"])
scatter("starfish_shore", 10, lambda x, z, h, s: -0.45 < h < 0.04, 2.5, (0.85, 1.35))
strolls = scatter("hermit", 8, lambda x, z, h, s: 0.22 < h < 0.80 and s < 0.1, 5.0, (1, 1))
# the line of weed the last high tide left, all the way round on the sea side
for deg in np.arange(0, 360, 2.3):
    a = math.radians(deg)
    r = 45.0
    while r > 8 and height(-2 + r * math.cos(a), -3 + r * math.sin(a)) < 0.36:
        r -= 0.12
    r += rng.uniform(-0.2, 0.2)
    x, z = -2 + r * math.cos(a), -3 + r * math.sin(a)
    if sea(x, z) and free(x, z, 0.3) and rng.random() < 0.74:
        n = ground_up(x, z)
        put("weed_line", x, z, -math.degrees(math.atan2(-n[0], n[2])) + rng.uniform(-16, 16) if abs(n[0]) + abs(n[2]) > 0.01 else None, rng.uniform(0.75, 1.2), 0.0, 1.0)
json.dump(out, open(sys.argv[2], "w"), separators=(",", ":"))
print({k: len(v) for k, v in out.items()})
