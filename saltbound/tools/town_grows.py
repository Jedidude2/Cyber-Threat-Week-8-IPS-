"""What Container Town gains from the jobs you do: twenty-one things, each a mesh of its own that the game shows once it is earned.

make_town.py calls grows(). Every thing goes to an area called "grow_<name>". Town.GROWS in game/scripts/town.gd has the names.
"""
import math
import random
import numpy as np
import town_things as Q
from town_kit import rot, unit
from town_things import DARK, STEEL, TARPS, UP, V, WARM, bar, beam, rod, rope, sign, tone

rng = random.Random(19)
OAK = (0.74, 0.62, 0.50)


def anchor(t, name, at):
    """Where a thing stands. It grows out of this point when it is new."""
    t.extra.setdefault("grow_at", {})[name] = [round(float(q), 2) for q in at]
    return "grow_" + name


def grows(t, M):
    """M: the module make_town, for its levels and colours."""
    D, L, town = M.D, M.L, M.M

    # ---- a locker turned on its end, with a chimney. Fish hang in it
    a = anchor(t, "smokehouse", (-85.2, town, 17.1))
    x, z, green = -85.2, 17.05, (0.34, 0.42, 0.40)
    for q in (-0.28, 0, 0.28):
        bar(t, a, (1.3, 0.12, 0.2), (x, town + 0.08, z + q), (0.40, 0.36, 0.32))
    for s in (-1, 1):
        bar(t, a, (0.06, 2.1, 1.0), (x + s * 0.68, town + 1.2, z), green, age=0.4)
    bar(t, a, (1.4, 2.1, 0.06), (x, town + 1.2, z - 0.5), green, age=0.4)
    bar(t, a, (1.5, 0.07, 1.14), (x, town + 2.28, z), (0.30, 0.36, 0.34), age=0.5)
    m = rot("y", 58)
    bar(t, a, (1.36, 2.0, 0.05), V(x - 0.68, town + 1.2, z + 0.5) + m @ V(0.68, 0, 0), (0.38, 0.46, 0.44), m, 0.4)
    rod(t, a, [(x + 0.3, town + 2.3, z - 0.15), (x + 0.3, town + 3.7, z - 0.15)], 0.11, 8, (0.28, 0.22, 0.20))
    t.part(a, "scuffed").lathe([(0.24, 0), (0.003, 0.18)], 8, None, (x + 0.3, town + 3.82, z - 0.15), (0.28, 0.22, 0.20), caps=False)
    for j in range(3):
        y, zz = town + 1.35 + 0.32 * j, z - 0.28 + 0.26 * j
        rod(t, a, [(x - 0.62, y, zz), (x + 0.62, y, zz)], 0.012, 4, STEEL)
        for i in range(6):
            t.part(a, "scuffed").lathe([(0.004, -0.17), (0.05, -0.06), (0.04, 0.06), (0.012, 0.12), (0.05, 0.16)], 5, None, (x - 0.5 + 0.2 * i, y - 0.17, zz), tone((0.80, 0.50, 0.22), 0.1), caps=False)
    t.part(a, "lamp").look(flat=0.0).box((0.9, 0.12, 0.5), (x, town + 0.32, z), color=(1.0, 0.42, 0.10)); t.part(a, "lamp").look(flat=1.0)
    t.own.setdefault(a, []).append((V(x, town + 0.6, z + 0.7), 1.0, 4.0))
    t.solid(a, (1.4, 2.3, 1.1), (x, town + 1.15, z), shade=False)

    # ---- tubs of live fish on the quay
    a = anchor(t, "fish_tubs", (-48.7, town, 26.9))
    for i, (x, z, r, c) in enumerate(((-49.4, 27.1, 0.56, (0.24, 0.44, 0.62)), (-48.1, 27.2, 0.50, (0.80, 0.36, 0.24)), (-48.75, 26.25, 0.46, (0.88, 0.70, 0.28)))):
        t.part(a, "scuffed").lathe([(r * 0.86, 0), (r, 0.58), (r * 1.07, 0.58), (r * 1.07, 0.66), (r * 0.94, 0.66), (r * 0.92, 0.52)], 14, None, (x, town, z), c, caps=False)
        t.part(a, "scuffed").lathe([(r * 0.93, 0.53), (0.003, 0.535)], 14, None, (x, town, z), (0.18, 0.44, 0.48), caps=False)
        for k in range(3):
            g = k * 2.1 + i
            Q.morsel(t, a, V(x + math.cos(g) * r * 0.45, town + 0.53, z + math.sin(g) * r * 0.45), "heap_fish")
        rod(t, a, [(x + r * 0.7, town, z + r * 0.75), (x + r * 0.7, town + 1.15, z + r * 0.75), (x + r * 0.2, town + 1.15, z + r * 0.2), (x + r * 0.2, town + 0.7, z + r * 0.2)], 0.02, 5, (0.62, 0.40, 0.24))
        t.solid(a, (r * 1.9, 0.66, r * 1.9), (x, town + 0.33, z), shade=False)
    sign(t, a, "fish", (-48.7, town + 1.65, 27.8), (1, 0, 0), h=0.5, both=True)
    rod(t, a, [(-48.7, town, 27.8), (-48.7, town + 1.5, 27.8)], 0.03, 5, OAK)

    # ---- Tug's arch out of scrap, over the way to the Hold
    a = anchor(t, "scrap_arch", (-18.0, town, 22.8))
    P = lambda q: V(-18.0, town + 3.35 * max(math.sin(math.pi * q), 0) ** 0.62, 22.85 - 1.62 * math.cos(math.pi * q))
    n = 13
    for i in range(n):
        p, q = P(i / n), P((i + 1) / n)
        bar(t, a, (np.linalg.norm(q - p) + 0.18, rng.uniform(0.10, 0.24), rng.uniform(0.22, 0.42)), (p + q) / 2, tone(rng.choice(M.CONTAINERS + [STEEL, M.RUST]), 0.1), Q.axes(p, q, (1.0, 0, 0)) @ rot("x", rng.uniform(-25, 25)), 0.5)
    for i, q in enumerate((0.18, 0.36, 0.5, 0.66, 0.84)):
        o = P(q) + V(0, 0.22, 0)
        if i % 2:
            Q.tyre(t, a, o, "x", 0.30)
        else:
            t.part(a, "steel").look(age=0.4).lathe([(0.10, -0.05), (0.30, -0.05), (0.30, 0.05), (0.10, 0.05), (0.10, -0.05)], 9, rot("z", 90), o, tone((0.86, 0.62, 0.22)), caps=False); t.part(a, "steel").look(age=0.22)
    Q.lantern(t, a, P(0.5) - UP * 0.55, WARM, 0.16, 0.0, 0, 0.45)
    t.own.setdefault(a, []).append((P(0.5) - UP * 0.55, 1.1, 7.0))
    for s in (-1, 1):
        t.solid(a, (0.4, 2.2, 0.32), (-18.0, town + 1.1, 22.85 + s * 1.62), shade=False)

    # ---- a bell by the berth, and you can ring it
    a = anchor(t, "bell_post", (-46.2, town, 27.0))
    x, z = -46.2, 27.0
    beam(t, a, (x, town, z), (x, town + 2.5, z), 0.18, 0.18, OAK); beam(t, a, (x, town + 2.35, z), (x + 0.8, town + 2.35, z), 0.12, 0.12, OAK); beam(t, a, (x, town + 1.8, z), (x + 0.45, town + 2.3, z), 0.08, 0.08, OAK)
    p = t.part(a, "scuffed")
    p.lathe([(0.24, 0), (0.20, 0.06), (0.15, 0.20), (0.13, 0.32), (0.05, 0.38), (0.003, 0.39)], 12, None, (x + 0.75, town + 1.88, z), (0.84, 0.64, 0.28), caps=False)
    p.lathe([(0.003, 0.24), (0.19, 0.02), (0.235, 0.0)], 12, None, (x + 0.75, town + 1.88, z), (0.46, 0.32, 0.14), caps=False)
    rope(t, a, (x + 0.75, town + 1.95, z), (x + 0.75, town + 1.25, z), 0, 0.014)
    p.lathe([(0.02, -0.05), (0.04, 0), (0.02, 0.05)], 6, None, (x + 0.75, town + 1.2, z), (0.82, 0.30, 0.22))
    t.solid(a, (0.2, 2.5, 0.2), (x, town + 1.25, z), shade=False)

    # ---- a stall with tea and scones in the middle of the landing
    a = anchor(t, "tea_stall", (-50.4, town, 25.6))
    M.stall(t, -50.4, 25.6, 2.8, 2.0, -1, [(0.72, 0.36, 0.46), (0.96, 0.92, 0.82)], "tea", "fruit", a, [(0.40, 0.60, 0.58), (0.95, 0.90, 0.78)])
    for i in range(3):   # kettles and pots
        t.part(a, "scuffed").lathe([(0.10, 0), (0.12, 0.08), (0.07, 0.17), (0.003, 0.20)], 8, None, (-51.2 + 0.8 * i, town + 0.93, 25.45), [(0.80, 0.30, 0.22), (0.86, 0.84, 0.76), (0.30, 0.50, 0.56)][i], caps=False)

    # ---- the parcel shelf
    a = anchor(t, "parcel_shelf", (-71.0, town, 16.7))
    for s in (-1.2, 0, 1.2):
        for zz in (16.45, 16.95):
            beam(t, a, (-71.0 + s, town, zz), (-71.0 + s, town + 2.1, zz), 0.07, 0.07)
    p = t.part(a, "scuffed")
    for k in range(4):
        y = town + 0.12 + 0.62 * k
        for q in (16.55, 16.86):
            beam(t, a, (-72.25, y, q), (-69.75, y, q), 0.28, 0.035, (0.92, 0.84, 0.72))
        x = -72.1
        while x < -70.0 and k < 3:
            w, h, d = rng.uniform(0.18, 0.46), rng.uniform(0.14, 0.42), rng.uniform(0.24, 0.42)
            c = tone(rng.choice([(0.78, 0.62, 0.42), (0.78, 0.62, 0.42), (0.86, 0.78, 0.60), (0.40, 0.52, 0.56), (0.74, 0.36, 0.28)]))
            o = V(x + w / 2, y + 0.02 + h / 2, 16.72)
            p.box((w, h, d), o, None, 1.0, c, skip="-y")
            p.box((0.02, h + 0.008, d + 0.01), o, color=(0.90, 0.86, 0.74), skip="-y"); p.box((w + 0.008, 0.02, d + 0.01), o, color=(0.90, 0.86, 0.74), skip="-y")
            x += w + 0.04
    sign(t, a, "post_c", (-71.0, town + 2.34, 16.98), (1, 0, 0), h=0.42)
    t.solid(a, (2.6, 2.2, 0.7), (-71.0, town + 1.1, 16.7), shade=False)

    # ---- one more home, a short container on the low row
    a = anchor(t, "new_home", (-20.8, L[4], 11.72))
    e = -17.8
    Q.container(t, a, -20.8, L[4], 11.72, (0.84, 0.46, 0.56), long=6.0, solid=False, doors=0, age=0.08)
    t.solid(a, (6.0, M.H, Q.WIDE), (-20.8, L[4] + M.H / 2, 11.72), shade=False)
    sign(t, a, "door_a", (e + 0.03, L[4] + 1.04, 11.4), (0, 0, -1), h=2.04, back=0.02)
    for zz, s in ((12.95, 1), (10.49, -1)):
        for x in (-22.2, -19.6):
            Q.window(t, a, (x, L[4] + 1.45, zz), (s, 0, 0), "a", glow=0.9)
            beam(t, a, (x - 0.6, L[4] + 0.92, zz + s * 0.13), (x + 0.6, L[4] + 0.92, zz + s * 0.13), 0.22, 0.16, (0.72, 0.50, 0.38))
            for q in (-0.4, 0, 0.4):
                Q.plant(t, a, (x + q, L[4] + 0.98, zz + s * 0.13), 0.26, None, leaves=7, flowers=rng.choice([(0.94, 0.46, 0.34), (0.96, 0.82, 0.42)]))
    Q.awning(t, a, (e, L[4] + 2.4, 12.4), (e, L[4] + 2.4, 10.4), (1, 0, 0), 0.34, [TARPS[1], TARPS[4]], 1.0, 0.03, 5, shade=False)
    Q.lantern(t, a, (e + 0.25, L[4] + 1.95, 10.6), WARM, 0.12, 0.0)
    t.own.setdefault(a, []).append((V(e + 0.3, L[4] + 1.95, 10.6), 1.1, 6.0))
    Q.plant(t, a, (e + 0.35, L[4], 12.5), 0.45, flowers=(0.94, 0.46, 0.34))
    rod(t, a, [(-23.0, L[5], 11.0), (-23.0, L[5] + 1.0, 11.0)], 0.07, 6, (0.40, 0.36, 0.34))

    # ---- washing, and lots of it
    a = anchor(t, "washing_lines", (-6.0, L[5] + 1.0, 9.0))
    for p, q in (((-20.6, L[5] + 0.7, 5.9), (-20.2, L[4] + 2.0, 10.6)), ((-15.8, L[5] + 1.6, 6.0), (-15.6, L[4] + 2.0, 12.7)), ((-6.6, L[6] + 0.7, 6.1), (-6.2, L[4] + 2.0, 12.7)), ((0.6, L[5] + 1.6, 6.1), (0.8, L[4] + 2.1, 12.7)),
                 ((6.0, L[5] + 1.7, 6.1), (6.2, L[4] + 2.2, 12.7)), ((11.6, L[5] + 1.6, 6.1), (11.8, L[4] + 2.0, 12.7)), ((-39.0, D + 2.2, 15.9), (-30.0, D + 2.0, 15.9)), ((-70.0, D + 2.2, 15.9), (-61.4, D + 2.0, 15.9))):
        along = abs(p[0] - q[0]) > 2
        Q.washing(t, a, p, q, 0.3, count=8 if along else 5)
        for e in ((p, q) if along else (q,)):
            foot = D if along else L[4]
            beam(t, a, (e[0], foot, e[2]), (e[0], e[1] + 0.05, e[2]), 0.07, 0.07)

    # ---- the jaw of the great shark, over the way on to the jetty. You can stand in it
    a = anchor(t, "jaw_gate", (-6.2, town, 25.2))
    z = 25.2
    c, bone = V(-6.2, town + 1.52, z), (0.92, 0.88, 0.76)
    p = t.part(a, "scuffed")
    p.tube([c + V(math.cos(g) * 1.42, math.sin(g) * 1.51, 0.32 * math.sin(g)) for g in np.linspace(0, 2 * math.pi, 21)[:-1]], 0.17, 6, 0.6, bone, False, True)
    for r, lean, size in ((1.26, 0.10, 0.34), (1.36, 0.26, 0.24)):
        for i in range(26):
            g = 2 * math.pi * i / 26
            if abs(math.cos(g)) > 0.93 or (math.sin(g) < 0 and abs(math.cos(g)) < 0.42):
                continue   # the corners of the mouth, and where it is worn away by people stepping through
            o = c + V(math.cos(g) * r, math.sin(g) * r * 1.06, 0.32 * math.sin(g) + lean)
            inn = unit(c - o + V(0, 0, 0.2))
            tip, side = o + inn * size, unit(np.cross(inn, (0, 0, 1.0))) * size * 0.34
            for f in ((o - side, o + side, tip), (o + side, o - side, tip)):
                p.quad(f[0], f[1], f[2], f[2], uv=((0, 0), (0.1, 0), (0.05, 0.1), (0.05, 0.1)), color=(0.98, 0.96, 0.90))
    for s in (-1, 1):
        beam(t, a, (-6.2 + s * 1.68, town, z), (-6.2 + s * 1.68, town + 3.4, z), 0.13, 0.13, OAK)
        rope(t, a, (-6.2 + s * 1.68, town + 2.6, z), (-6.2 + s * 1.2, town + 2.4, z), 0, 0.02)
        t.solid(a, (0.32, 2.4, 0.3), (-6.2 + s * 1.58, town + 1.2, z), shade=False)
    beam(t, a, (-8.0, town + 3.3, z), (-4.4, town + 3.3, z), 0.13, 0.13, OAK)
    rope(t, a, (-6.2, town + 3.3, z), (-6.2, town + 3.0, z), 0, 0.02)

    # ---- lamps all along both cranes
    a = anchor(t, "crane_lights", (-52.0, 36.0, 4.0))
    p = t.part(a, "lamp")
    for foot, tip, tower in (((-76.0, 31.6, 7.8), (-76.0, 38.0, 18.6), (-76.0, 6.0)), ((-26.4, 35.6, -6.1), (-6.0, 45.0, 6.0), (-28.0, -7.0))):
        foot, tip = V(foot), V(tip)
        n = round(np.linalg.norm(tip - foot) / 1.3)
        for i in range(n + 1):
            p.lathe([(0.003, -0.19), (0.17, 0), (0.003, 0.19)], 5, None, foot + (tip - foot) * i / n + UP * (1.25 - 0.7 * i / n), WARM, caps=False)
        for y in np.arange(D + 3.0, foot[1] - 1, 2.6):
            for sx, sz in ((1.62, 1.62), (-1.62, 1.62), (1.62, -1.62), (-1.62, -1.62)):
                p.lathe([(0.003, -0.16), (0.14, 0), (0.003, 0.16)], 4, None, (tower[0] + sx, y, tower[1] + sz), (1.0, 0.86, 0.60), caps=False)

    # ---- the wheel that turns with the sea. The wheel is an area of its own, because it goes round
    a = anchor(t, "water_wheel", (-13.0, town, 25.6))
    for s in (-0.85, 0.85):
        for z0 in (25.1, 27.3):
            beam(t, a, (-13.0 + s, town - 1.6, z0), (-13.0 + s, town + 1.0, 26.2), 0.15, 0.15, OAK)
        beam(t, a, (-13.0 + s, town + 0.08, 24.3), (-13.0 + s, town + 0.08, 27.0), 0.13, 0.13, OAK)
    bar(t, a, (0.5, 0.6, 0.6), (-11.7, town + 0.30, 24.15), (0.30, 0.42, 0.46)); rod(t, a, [(-11.7, town + 0.5, 24.2), (-11.9, town + 0.98, 26.2)], 0.04, 5, DARK)
    t.solid(a, (2.0, 1.2, 0.3), (-13.0, town + 0.6, 24.40), shade=False); t.solid(a, (0.6, 0.7, 0.6), (-11.7, town + 0.35, 24.15), shade=False)
    w = "grow_water_wheel_turning"
    t.extra["wheel"] = [-13.0, round(town + 1.0, 3), 26.2]
    r, n = 1.75, 12
    for s in (-0.55, 0.55):
        t.part(w, "wood").tube([V(s, math.cos(g) * r * 0.9, math.sin(g) * r * 0.9) for g in np.linspace(0, 2 * math.pi, n + 1)[:-1]], 0.06, 4, 1 / 2.6, (0.80, 0.66, 0.50), False, True)
        for i in range(4):
            g = i * math.pi / 4
            d = V(0, math.cos(g), math.sin(g)) * r * 0.9
            beam(t, w, V(s, 0, 0) - d, V(s, 0, 0) + d, 0.08, 0.08, (0.80, 0.66, 0.50), up=(1.0, 0, 0))
    for i in range(n):
        m = rot("x", 360 * i / n)
        t.part(w, "wood").box((1.24, 0.42, 0.05), m @ V(0, r * 0.88, 0), m, 1 / 2.6, tone([(0.80, 0.36, 0.26), (0.92, 0.84, 0.70)][i % 2], 0.06))
    t.part(w, "wood").tube([V(-0.95, 0, 0), V(0.95, 0, 0)], 0.07, 7, 1.0, (0.4, 0.4, 0.42))

    # ---- the hull you towed in, with tables in it
    a = anchor(t, "boat_cafe", (3.6, 0.6, 23.4))
    cx, cz, long, wide, y0 = 3.6, 23.45, 9.0, 2.1, town - 0.02
    n, k = 12, 5
    P = np.zeros((n + 1, 2 * k + 1, 3))
    for i in range(n + 1):
        u = i / n
        w = wide * max(1 - max(0, (u - 0.45) / 0.55) ** 2.4, 0.03) * (0.80 + 0.20 * min(1, u / 0.3))
        for j in range(2 * k + 1):
            q = j / k - 1
            P[i, j] = (cx - long / 2 + long * u + 0.5 * u * abs(q), -0.65 + (1.95 + 0.55 * max(0, u - 0.5) ** 2 * 4) * abs(q) ** 2.2, cz + w * np.sign(q) * abs(q) ** 0.55)
    uv = np.array([[(i * 0.75, j * 0.42) for j in range(2 * k + 1)] for i in range(n + 1)])
    t.part(a, "steel").look(age=0.18).grid(P, uv, np.array([[(0.20, 0.50, 0.52) if 2 < j < 2 * k - 2 else (0.90, 0.84, 0.70) for j in range(2 * k + 1)] for i in range(n + 1)]), up=(0, -1, 0)); t.part(a, "steel").look(age=0.22)
    t.part(a, "wood").grid(P + [0, 0.02, 0], uv * 0.5, (0.86, 0.80, 0.70), up=(0, 1, 0))
    for j in (0, 2 * k):
        rod(t, a, [P[i, j] for i in range(n + 1)], 0.07, 5, (0.80, 0.30, 0.20))
    for i in range(9):   # its deck
        z0 = cz - 1.44 + 0.36 * i
        beam(t, a, (cx - 4.2, y0 - 0.03, z0), (cx + 1.1 + 2.4 * (1 - abs(z0 - cz) / 1.9), y0 - 0.03, z0), 0.34, 0.05, (0.96, 0.88, 0.76))
    for size, at, turn in (((6.6, 0.3, 3.4), (cx - 0.9, y0 - 0.15, cz), 0), ((2.2, 0.3, 1.8), (cx + 3.4, y0 - 0.15, cz), 0), ((8.4, 1.0, 0.2), (cx - 0.3, y0 + 0.4, cz + 2.0), 0), ((0.2, 1.0, 3.6), (cx - 4.45, y0 + 0.4, cz), 0),
                           ((2.6, 1.0, 0.2), (cx + 3.4, y0 + 0.4, cz + 1.2), 34), ((2.6, 1.0, 0.2), (cx + 3.4, y0 + 0.4, cz - 1.2), -34), ((3.0, 1.0, 0.2), (cx - 2.9, y0 + 0.4, cz - 2.0), 0)):
        t.solid(a, size, at, rot("y", turn) if turn else None, shade=False)
    M.floor(t, a, cx - 1.1, cx + 1.3, 20.9, cz - 1.6, town + 0.02, 0.12, "planks", (0.95, 0.88, 0.78), "z")
    for x, z, c in ((cx - 3.1, cz + 0.7, TARPS[0]), (cx - 2.6, cz - 0.9, TARPS[1]), (cx + 2.4, cz + 0.2, TARPS[2])):
        Q.table(t, a, (x, y0, z), (0.72, 0.72, 0.72), 10, cloth=c)
        for s in (-1, 1):
            Q.stool(t, a, (x + 0.66 * s, y0, z + 0.05), 0.44, tone(TARPS[4]))
    for s in (-3.9, 3.6):
        beam(t, a, (cx + s, y0, cz + 0.2), (cx + s, y0 + 2.9, cz + 0.2), 0.10, 0.10)
    Q.tarp(t, a, ((cx - 3.9, y0 + 2.8, cz + 1.7), (cx + 3.6, y0 + 2.8, cz + 1.1), (cx + 3.6, y0 + 2.8, cz - 0.9), (cx - 3.9, y0 + 2.8, cz - 1.5)), TARPS[1], 0.3, shade=False)
    Q.bulbs(t, a, (cx - 3.9, y0 + 2.6, cz + 0.2), (cx + 3.6, y0 + 2.6, cz + 0.2), 0.3, 10, strong=0)
    t.own.setdefault(a, []).append((V(cx, y0 + 2.2, cz), 1.4, 8.0))
    sign(t, a, "noodles", (cx - 0.4, y0 + 2.75, cz - 1.62), (-1, 0, 0), h=0.55, both=True)

    # ---- a box for the watch on the pier, with the second lamp
    a = anchor(t, "night_watch", (-37.7, town, 34.0))
    x, z, paint = -37.72, 34.0, (0.40, 0.56, 0.62)
    for k in range(5):
        y = town + 0.22 + 0.42 * k
        for s in (-0.5, 0.5):
            if k != 3:
                beam(t, a, (x - 0.5, y, z + s), (x + 0.5, y, z + s), 0.05, 0.40, paint)
        beam(t, a, (x - 0.5, y, z - 0.5), (x - 0.5, y, z + 0.5), 0.05, 0.40, paint)
    for sx in (-0.5, 0.5):
        for sz in (-0.5, 0.5):
            beam(t, a, (x + sx, town, z + sz), (x + sx, town + 2.2, z + sz), 0.09, 0.09, (0.90, 0.86, 0.76))
    t.part(a, "steel").lathe([(0.95, 2.18), (0.12, 2.72)], 4, rot("y", 45), (x, town, z), (0.80, 0.30, 0.20), caps=False)
    rod(t, a, [(x, town + 2.6, z), (x, town + 4.5, z)], 0.05, 6, DARK)
    Q.lantern(t, a, (x, town + 4.75, z), (1.0, 0.86, 0.56), 0.26, 0.0)
    t.own.setdefault(a, []).append((V(x + 0.6, town + 3.0, z), 1.6, 9.0))
    Q.stool(t, a, (x, town, z))
    for size, at in (((1.1, 2.2, 0.1), (x, town + 1.1, z - 0.5)), ((1.1, 2.2, 0.1), (x, town + 1.1, z + 0.5)), ((0.1, 2.2, 1.1), (x - 0.5, town + 1.1, z))):
        t.solid(a, size, at, shade=False)

    # ---- Pip's chart of the whole sea, up on the side of the ship, and the ladder it took
    a = anchor(t, "wall_chart", (-66.6, 6.2, M.SIDE + 0.1))
    c = V(-66.6, 6.25, M.SIDE + 0.10)
    t.part(a, "chart").look(glow=0.25).quad(c + V(-3.3, -2.2, 0), c + V(3.3, -2.2, 0), c + V(3.3, 2.2, 0), c + V(-3.3, 2.2, 0), uv=((0, 1), (1, 1), (1, 0), (0, 0)), color=(1, 1, 1))
    for s in (-1, 1):
        beam(t, a, c + V(-3.4, s * 2.25, 0), c + V(3.4, s * 2.25, 0), 0.10, 0.14); beam(t, a, c + V(s * 3.35, -2.25, 0), c + V(s * 3.35, 2.25, 0), 0.10, 0.14, up=(1.0, 0, 0))
    for s in (-0.2, 0.2):
        beam(t, a, (-68.2 + s, town, 17.3), (-68.3 + s, 4.4, 16.25), 0.05, 0.08, (0.84, 0.72, 0.56), up=(1.0, 0, 0))
    for i in range(11):
        q = (i + 0.5) / 11
        rod(t, a, [(-68.4 - 0.1 * q, town + 3.5 * q, 17.3 - 1.05 * q), (-68.0 - 0.1 * q, town + 3.5 * q, 17.3 - 1.05 * q)], 0.018, 4, (0.84, 0.72, 0.56))

    # ---- the garden, one bed after another
    a = anchor(t, "garden_1", (37.4, D + 1.0, 6.4)); M.crop(t, a, 37.4, 6.4, "poles")
    a = anchor(t, "garden_2", (23.0, D + 1.0, 6.4)); M.crop(t, a, 23.0, 6.4, "tall")
    a = anchor(t, "garden_3", (37.4, D + 1.0, 11.0)); M.crop(t, a, 37.4, 11.0, "greens")
    for s in (-1, 1):   # Tug's gate, which opens both ways
        for k in range(4):
            x = 30.2 + s * (0.98 + 0.05 * k)
            beam(t, a, (x, D + 0.12, 12.9 + 0.24 * k), (x, D + 1.05 + 0.05 * k, 12.9 + 0.24 * k), 0.20, 0.03, (0.40, 0.62, 0.58), up=(1.0, 0, 0))
    a = anchor(t, "garden_4", (30.2, D + 1.0, 4.4))
    for x in (17.6, 27.6, 32.6, 42.8):   # a tree in a drum at every corner, and vines from one end to the other
        Q.barrel(t, a, (x, D, 3.85), tone(rng.choice(M.CONTAINERS)))
        rod(t, a, [(x, D + 0.8, 3.85), (x + 0.1, D + 2.2, 3.9), (x, D + 2.9, 3.85)], 0.06, 5, (0.46, 0.34, 0.24))
        for k in range(5):
            g = k * 1.26
            Q.plant(t, a, (x + math.cos(g) * 0.5, D + 2.5 + 0.25 * (k % 3), 3.85 + math.sin(g) * 0.5), 0.72, None, leaves=9, leaf=(0.34, 0.56, 0.22), flowers=(0.95, 0.56, 0.20))
        t.solid(a, (0.55, 2.2, 0.55), (x, D + 1.1, 3.85), shade=False)
    for x0, x1 in ((17.6, 27.6), (32.6, 42.8)):
        rope(t, a, (x0, D + 2.6, 3.85), (x1, D + 2.6, 3.85), 0.3, 0.015)
        for i in range(8):
            q = (i + 0.5) / 8
            Q.plant(t, a, (x0 + (x1 - x0) * q, D + 2.6 - 1.2 * q * (1 - q), 3.85), 0.5, None, leaves=8, kind="trailing", flowers=(0.72, 0.40, 0.70) if i % 2 else None)

    # ---- more light in the homes, three times
    lines = [[((-24.0, L[6] + 0.6, 4.7), (-11.7, L[6] + 0.9, 4.7)), ((-11.6, L[6] + 0.9, 4.7), (0.6, L[7] + 0.4, 4.7)), ((-23.8, L[4] + 2.0, 13.0), (-11.8, L[4] + 1.6, 13.0))],
             [((0.8, L[6] + 1.3, 2.3), (12.9, L[6] + 1.3, 2.3)), ((-11.6, L[5] + 1.3, 6.15), (-0.8, L[5] + 1.6, 6.15)), ((-11.6, L[4] + 1.6, 13.0), (0.6, L[4] + 1.6, 13.0)), ((-17.4, L[4] + 2.2, 6.2), (-13.9, L[4] + 1.6, 10.6))],
             [((-24.0, L[7] + 0.6, 4.6), (0.6, L[7] + 1.2, 4.6)), ((0.8, L[4] + 1.6, 13.0), (13.0, L[4] + 1.6, 13.0)), ((-0.8, L[5] + 1.3, 6.15), (13.0, L[5] + 1.3, 6.15)), ((-20.0, L[7] + 1.0, 4.6), (-28.0, D + 6.0, 15.8))]]
    tints = [(WARM, (1.0, 0.52, 0.30)), ((1.0, 0.84, 0.52), WARM), (WARM, (0.62, 0.86, 1.0), (1.0, 0.52, 0.30))]
    for k in range(3):
        a = anchor(t, "stack_lights_%d" % (k + 1), (-6.0, L[5], 8.0))
        for p, q in lines[k]:
            Q.bulbs(t, a, p, q, 0.45, round(abs(q[0] - p[0]) / 0.9) + 3, tints[k], 0.0, 0.085)

    # ---- flags from the ship to the poles, all along the market
    a = anchor(t, "bunting", (-40.0, 5.0, 20.0))
    up = town + 3.5
    for p, q in (((-96.6, up, 21.1), (-88.0, D + 0.6, 16.1)), ((-81.0, up, 25.0), (-84.0, D + 0.6, 16.1)), ((-66.2, up, 25.1), (-72.0, D + 0.6, 16.1)), ((-43.4, up, 25.6), (-50.0, D + 0.6, 16.1)), ((-34.6, up, 25.6), (-43.4, up, 25.6)),
                 ((-19.2, up, 25.5), (-34.6, up, 25.6)), ((-13.0, up, 24.1), (-6.0, D + 0.6, 16.1)), ((-0.4, up, 20.6), (6.6, up, 20.6)), ((6.6, up, 20.6), (13.5, up, 20.5)), ((-7.6, up, 34.0), (-7.6, up, 43.5))):
        Q.bunting(t, a, p, q, 0.7)
