"""Build the five new places at sea, the bell buoys that lead to the town, and what the jobs out there need.

  python make_sites.py <game/workshop/models> <game/assets/models> <blender program> [quick] [arch]
Writes sites.bin: every mesh with its light, what you bump into, and the spots where ladders, valves and finds go.
game/workshop/build/sites.gd turns it into scenes. "quick" leaves the light out. "arch" carves the rock again, which takes a minute.
It needs a C compiler for tools/rays.c.
"""
import math
import os
import sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from site_kit import Site, bumps, flange, ground, ladder, rail, ring, rod, save, turn, turned, unit, water_line, wheel  # noqa: E402
from wreck_kit import bend, wall  # noqa: E402

UP = np.array([0, 1.0, 0])
WHITE, CREAM, RED, OCHRE = (0.87, 0.85, 0.77), (0.80, 0.74, 0.58), (0.63, 0.15, 0.11), (0.86, 0.57, 0.14)
STONE, GREY, DARK, BLACK = (0.52, 0.50, 0.45), (0.50, 0.52, 0.52), (0.20, 0.21, 0.22), (0.09, 0.09, 0.10)
TEAL, BLUE, YELLOW, ORANGE = (0.13, 0.42, 0.42), (0.14, 0.30, 0.52), (0.92, 0.68, 0.12), (0.86, 0.33, 0.09)
BRASS, WOOD, PALE = (0.74, 0.55, 0.22), (0.62, 0.52, 0.40), (0.93, 0.92, 0.86)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ================================================================ the drowned light

LEAN = 3.0                       # degrees the tower has sunk to one side
GALLERY = 13.5
LADDER_AT = 60.0                 # degrees round the tower from +x towards +z


def tower_r(y):
    return 2.5 + 1.75 * (np.clip(13.2 - y, 0, 18) / 17.7) ** 1.3


def light_ground(x, z):
    h = np.full(np.broadcast(x, z).shape, -11.4)

    def flat(cx, cz, rx, rz, top, slope, turned_by=0.0):
        a = math.radians(turned_by)
        u, w = (x - cx) * math.cos(a) + (z - cz) * math.sin(a), -(x - cx) * math.sin(a) + (z - cz) * math.cos(a)
        d = np.maximum(np.hypot(np.maximum(np.abs(u) - rx, 0), np.maximum(np.abs(w) - rz, 0)), 0)
        return top - np.maximum(d - 0.6, 0) * slope
    b = bumps(x, z, 11, (3.0, 11.0))
    for f in (flat(0, 0, 3.4, 3.4, -4.4, 1.05), flat(4.0, 5.5, 2.2, 2.4, -4.6, 1.2, -30), flat(-7.0, 7.4, 4.3, 3.2, -4.45, 0.95, 18), flat(8.5, -5.5, 2.0, 1.5, -6.6, 0.9), flat(-9.5, -4.5, 2.4, 2.0, -7.6, 0.8)):
        h = np.maximum(h, f)
    edge = smooth(-4.75, -5.6, h)
    return h + b * (0.10 + 0.75 * edge) + 0.45 * edge * np.round(bumps(x, z, 12, (2.0, 5.0)) * 1.5) / 1.5


def light():
    s = Site("light")
    ground(s, light_ground, -20, 17, -15, 20, 1.15, colour=lambda x, y, z: np.stack([0 * x, np.clip(0.42 + 0.5 * bumps(x, z, 21, (4, 12)), 0, 1) * smooth(-5.6, -4.9, y), np.clip(0.82 + 0.25 * bumps(x, z, 5, (2, 6)), 0.55, 1.0)], -1))
    t = s.group(turn("z", LEAN) @ turn("x", -1.2), (0, -4.5, 0))
    y0 = 4.5                                               # the tower's own frame starts at its foot
    stone, iron, near = t.part("out", "wall"), t.part("out", "steel"), t.part("near", "steel")
    hard = t.solid()
    # the tower, in bands
    for a, b, c, age in ((-0.3, 4.9, STONE, 0.92), (4.9, 6.5, WHITE, 0.55), (6.5, 9.9, RED, 0.40), (9.9, 13.2, WHITE, 0.34), (13.2, 16.0, RED, 0.30), (16.0, 17.6, WHITE, 0.28)):
        ys = np.linspace(a, b, max(2, int((b - a) / 1.25) + 1))
        turned(stone, [(tower_r(y - y0), y) for y in ys], 24, c, age)
    turned(stone, [(2.52, 17.55), (2.86, 17.62), (2.86, 17.82), (3.2, 17.95)], 24, WHITE, 0.45)
    ys = np.linspace(-0.3, 17.7, 5)
    ang = np.radians(np.linspace(0, 360, 17))
    hard.sheet(np.array([[[tower_r(y - y0) * math.cos(q), y, tower_r(y - y0) * math.sin(q)] for q in ang] for y in ys]))
    # the gallery
    g = GALLERY + y0
    turned(iron, [(2.4, g - 0.16), (3.85, g - 0.16), (3.92, g - 0.14), (3.92, g), (1.6, g)], 24, DARK, 0.62)
    for i in range(12):
        q = math.radians(i * 30 + 15)
        o = np.array([math.cos(q), 0, math.sin(q)])
        iron.tube([o * 2.55 + UP * (g - 1.15), o * 3.05 + UP * (g - 0.75), o * 3.72 + UP * (g - 0.18)], 0.045, 5, DARK, 0.6)
    for k in range(4):
        hard.box((2 * 3.72, 0.16, 3.08), (0, g - 0.08, 0), turn("y", 45 * k))
    gap = 9.0                                              # degrees each side of the ladder where the rail is open
    n = 26
    pts = [np.array([3.78 * math.cos(q), g, 3.78 * math.sin(q)]) for q in np.radians(np.linspace(LADDER_AT + gap, LADDER_AT + 360 - gap, n))]
    rail(near, pts, 1.05, (0.38, 0.72), 0.022, WHITE, 0.55, hard)
    q = math.radians(LADDER_AT + 95)
    t.spot("Thief", (3.78 * math.cos(q), g + 1.07, 3.78 * math.sin(q))); t.spot("ThiefDrop", (3.2 * math.cos(q), g + 0.03, 3.2 * math.sin(q)))
    # the room with the lamp in it
    low, top, r = g + 0.72, g + 2.75, 1.78
    door = 200.0
    turned(stone, [(r + 0.02, g), (r + 0.02, low), (r - 0.12, low), (r - 0.12, g)], 24, WHITE, 0.4, arc=(door + 17, door + 343))
    turned(iron, [(r + 0.06, top), (r - 0.10, top), (r - 0.10, top + 0.16)], 20, RED, 0.35)
    for i in range(10):
        q = math.radians(door + 18 + i * 36)
        o = np.array([math.cos(q), 0, math.sin(q)])
        iron.tube([o * (r - 0.03) + UP * (g if i in (0, 9) else low - 0.05), o * (r - 0.03) + UP * (top + 0.05)], 0.045, 5, RED, 0.45)
        if i < 9:
            q2 = math.radians(door + 54 + i * 36)
            o2 = np.array([math.cos(q2), 0, math.sin(q2)])
            a, b = o * (r - 0.03), o2 * (r - 0.03)
            mid = (low + top) / 2 + 0.1
            iron.tube([a + UP * mid, b + UP * mid], 0.022, 4, RED, 0.45, caps=False)
            if i not in (3, 6):                            # two of the panes are gone
                t.part("glass", "glass").flat(b + UP * low, a + UP * low, a + UP * top, b + UP * top, (1, 1, 1), 0.2, 3.0)
            m = (a + b) / 2
            hard.box((np.linalg.norm(b - a) + 0.05, top - g + 0.2, 0.09), m + UP * ((top + g) / 2), np.stack([unit(b - a), UP, np.cross(unit(b - a), UP)], 1))
    turned(iron, [(0.0, top + 0.10), (r + 0.34, top + 0.10), (r + 0.42, top + 0.16), (r + 0.36, top + 0.30), (1.72, top + 0.72), (1.05, top + 1.25), (0.42, top + 1.52), (0.30, top + 1.56), (0.30, top + 1.86), (0.40, top + 1.92), (0.22, top + 2.12), (0.0, top + 2.18)], 20, (0.30, 0.09, 0.07), 0.42)
    hard.box((3.6, 0.6, 3.6), (0, top + 0.45, 0))
    rod(iron, (0, top + 2.1, 0), (0, top + 3.5, 0), 0.024, 5, DARK, 0.5)
    for q in (0, 90):                                      # and a vane that has rusted fast
        a = math.radians(q + 20)
        rod(near, (-0.32 * math.cos(a), top + 2.75, -0.32 * math.sin(a)), (0.32 * math.cos(a), top + 2.75, 0.32 * math.sin(a)), 0.012, 4, DARK, 0.5)
    near.flat((0.0, top + 3.05, 0.0), (0.62, top + 3.02, 0.22), (0.62, top + 3.28, 0.22), (0.0, top + 3.16, 0.0), DARK, 0.6)
    near.flat((0.62, top + 3.02, 0.22), (0.0, top + 3.05, 0.0), (0.0, top + 3.16, 0.0), (0.62, top + 3.28, 0.22), DARK, 0.6)
    # what stands in it: a pedestal with a crank, and the lens, which is a mesh of its own so that it can turn
    turned(iron, [(0.52, g), (0.46, g + 0.10), (0.30, g + 0.16), (0.26, g + 0.70), (0.44, g + 0.80), (0.44, g + 0.86), (0.0, g + 0.86)], 14, TEAL, 0.35)
    hard.box((0.72, 2.5, 0.72), (0, g + 1.25, 0))
    t.spot("Lens", (0, g + 0.86, 0))
    c = math.radians(door - 62)
    t.spot("Crank", (0.33 * math.cos(c), g + 0.55, 0.33 * math.sin(c)), (math.cos(c), 0, math.sin(c)))
    t.spot("Gallery", (0, g, 0))
    c = math.radians(door + 150)
    t.spot("Logbook", (1.42 * math.cos(c), g + 0.02, 1.42 * math.sin(c)), (-math.cos(c), 0, -math.sin(c)))
    t.spot("Door", (r * math.cos(math.radians(door)), g, r * math.sin(math.radians(door))), (math.cos(math.radians(door)), 0, math.sin(math.radians(door))))
    # windows in the wall, and the old front door far below
    for y, q in ((8.2, 95), (11.4, 20), (11.4, 170), (14.8, 95), (14.8, 250), (8.2, 250)):
        a = math.radians(q)
        o, w = np.array([math.cos(a), 0, math.sin(a)]), np.array([-math.sin(a), 0, math.cos(a)])
        m = np.stack([-w, UP, np.cross(-w, UP)], 1)
        c = o * (tower_r(y - y0) - 0.02) + UP * y
        stone.box((0.86, 0.14, 0.30), c + UP * 0.66, m, STONE, 0.7)
        stone.box((0.92, 0.12, 0.36), c - UP * 0.62, m, STONE, 0.7)
        for side in (-1, 1):
            stone.box((0.12, 1.2, 0.26), c + w * side * 0.36, m, STONE, 0.7)
        near.box((0.60, 1.14, 0.06), c + o * 0.06, m, (0.10, 0.13, 0.14), 0.05)
        near.box((0.04, 1.14, 0.05), c + o * 0.11, m, WHITE, 0.5)
        near.box((0.60, 0.04, 0.05), c + o * 0.11, m, WHITE, 0.5)
    a = math.radians(118)
    o, w = np.array([math.cos(a), 0, math.sin(a)]), np.array([-math.sin(a), 0, math.cos(a)])
    m = np.stack([-w, UP, np.cross(-w, UP)], 1)
    stone.box((1.7, 2.7, 0.5), o * 4.18 + UP * 1.25, m, STONE, 0.8)
    near.box((1.05, 2.05, 0.10), o * 4.42 + UP * 1.05, m, (0.10, 0.28, 0.20), 0.45)
    for i in range(3):
        stone.box((2.0 + 0.5 * i, 0.22, 0.9), o * (4.7 + 0.42 * i) + UP * (0.10 - 0.18 * i), m, STONE, 0.9)

    # the pier: a square block of stone where the ladder starts and the mast stands
    a = math.radians(LADDER_AT)
    o, w = np.array([math.cos(a), 0, math.sin(a)]), np.array([-math.sin(a), 0, math.cos(a)])
    m = np.stack([-w, UP, np.cross(-w, UP)], 1)
    pier = 5.05                                            # in the tower's frame: 0.55 m above the sea
    stone.box((4.3, 0.34, 3.5), o * 5.05 + UP * (pier - 0.17), m, STONE, 0.86, 0.9)
    stone.box((3.9, 5.4, 3.1), o * 5.0 + UP * (pier - 0.34 - 2.7), m, STONE, 0.93, 1.1, skip="+y-y")
    hard.box((4.3, 0.34, 3.5), o * 5.05 + UP * (pier - 0.17), m)
    hard.box((3.9, 5.4, 3.1), o * 5.0 + UP * (pier - 0.34 - 2.7), m)
    side = t.m @ w
    mid, block, steps = t.to(UP * 4.5), t.to(o * 5.0 + UP * 4.5), t.to(o * 5.7 + w * 2.8 + UP * 4.5)
    water_line(s, 12.0, 0.5, [(mid[0], mid[2], float(tower_r(0.0)))], [((block[0], block[2]), (side[0], side[2]), 1.95, 1.55), ((steps[0], steps[2]), (side[0], side[2]), 0.62, 0.85)])
    for i in range(3):                                     # steps down into the water on its left side
        c = o * 5.7 + w * (2.15 + 0.32 + 0.42 * i) + UP * (pier - 0.32 * (i + 1) - 0.5)
        stone.box((0.62, 1.0, 1.7), c, m, STONE, 0.95)
        hard.box((0.62, 1.0, 1.7), c, m)
    for side in (-1.55, 1.55):                             # bollards, and tyres hung on the front
        c = o * 6.35 + w * side + UP * pier
        near.tube([c, c + UP * 0.30], 0.10, 10, DARK, 0.5)
        near.tube([c + UP * 0.28, c + UP * 0.40], 0.16, 10, DARK, 0.55)
    for i in range(3):
        c = o * 6.86 + w * (-1.25 + 1.25 * i) + UP * (pier - 0.62)
        near.tube(ring(c, o, 0.27, 12), 0.10, 6, (0.10, 0.10, 0.11), 0.0, loop=True)
    foot, head = o * 4.02 + UP * (pier + 0.02), o * 4.02 + UP * (g + 1.02)
    ladder(near, foot, head, o, 0.48, WHITE, 0.62, True)
    hard.box((0.5, g - pier - 0.06, 0.05), o * 3.97 + UP * ((pier + g) / 2 - 0.03), m)    # a plate behind the rungs, or people walk through them
    for y in np.arange(pier + 1.4, g - 0.4, 2.4):          # stays that hold it off the wall
        for side in (-0.24, 0.24):
            rod(near, o * (tower_r(y - y0) - 0.1) + w * side + UP * y, o * 4.02 + w * side + UP * y, 0.018, 4, WHITE, 0.6, False)
    t.spot("Ladder1", foot, o, UP, tall=round(float(g - pier + 0.06), 3))
    t.spot("Pier", o * 5.2 + UP * pier, o)
    # the foot of the mast, the winch that pulls it up and the box its wires come from
    f = o * 5.75 - w * 1.35 + UP * pier
    near.box((0.62, 0.05, 0.62), f + UP * 0.025, m, DARK, 0.6)
    near.box((0.10, 0.34, 0.46), f + w * 0.24 + UP * 0.20, m, DARK, 0.55)
    near.box((0.10, 0.34, 0.46), f - w * 0.24 + UP * 0.20, m, DARK, 0.55)
    t.spot("Mast", f + UP * 0.24, o, UP)
    t.spot("MastWork", o * 5.35 - w * 0.35 + UP * pier, -w)
    for title, at in (("Stay1", o * 6.55 + w * 1.7), ("Stay2", o * 3.55 - w * 1.75), ("Stay3", o * 6.5 - w * 1.9)):
        near.tube(ring(at + UP * (pier + 0.07), w, 0.07, 8), 0.018, 5, DARK, 0.5, loop=True)
        t.spot(title, at + UP * (pier + 0.12))
    t.done()

    # the keeper's house, under the sea to its roof
    cy = -4.4
    h = s.group(turn("y", -18), (-7.0, cy, 7.4))
    out, inside, roof, things = h.part("out", "wall"), h.part("house", "wall"), h.part("out", "steel"), h.part("house", "wood")
    hard = h.solid()
    X, Z, H, T = 3.6, 2.5, 2.9, 0.28

    def plaster(P, front):
        c = np.empty(P.shape); c[:] = WHITE
        if not front:
            c[P[..., 1] < 1.1] = (0.42, 0.55, 0.50)
        return c
    wall(out, hard, (-X, 0, Z), (1, 0, 0), UP, 2 * X, H, T, ((3.05, -0.1, 4.05, 2.1), (0.9, 0.9, 1.9, 1.95), (5.4, 0.9, 6.4, 1.95)), age=0.62, paint=plaster)
    wall(out, hard, (X, 0, -Z), (-1, 0, 0), UP, 2 * X, H, T, ((2.9, 0.75, 4.3, 2.0), ), age=0.62, paint=plaster)
    for sx in (1, -1):
        wall(out, hard, (sx * X, 0, sx * Z), (0, 0, -sx), UP, 2 * Z, H, T, ((2.0, 0.9, 3.0, 1.95), ) if sx > 0 else (), age=0.62, paint=plaster)
        for f in (1, -1):                                  # the gables
            x = sx * X + f * sx * T / 2
            a, b, c = np.array([x, H, sx * Z]), np.array([x, H, -sx * Z]), np.array([x, H + 2.28, 0])
            q = [a, b, c] if f > 0 else [b, a, c]
            out.flat(q[0], q[1], (q[1] + q[2]) / 2, (q[0] + q[2]) / 2, WHITE, 0.6, 0.8)
            out.flat((q[0] + q[2]) / 2, (q[1] + q[2]) / 2, q[2] + (0, 0.001, 0), q[2], WHITE, 0.6, 0.8)
        hard.box((T, 1.2, 3.0), (sx * X, H + 0.6, 0)); hard.box((T, 1.0, 1.2), (sx * X, H + 1.6, 0))
    rise, run = 2.55, Z + 0.45
    deep = math.hypot(rise, run)
    lx = np.arange(-X - 0.35, X + 0.36, 0.085)
    wave = 0.022 * np.sin(lx * 2 * math.pi / 0.17 + 0.8)
    for side in (1, -1):
        gone = np.zeros((len(lx) - 1, 4), bool)
        if side < 0:
            gone[(lx[:-1] > 0.7) & (lx[:-1] < 2.35), 1:3] = True       # some sheets have gone from the back
        nrm = unit((0, run, side * rise))
        for f in (1, -1):
            P = np.array([[np.array([x, H + 2.42 - rise * k, side * run * k]) + nrm * (w0 + 0.02 * f) for k in np.linspace(0, 1, 5)] for x, w0 in zip(lx, wave)])
            c = np.empty((len(lx), 5, 3)); c[:] = (0.50, 0.17, 0.12)
            c[(np.floor((lx + 9) / 0.85) % 3 == 1)] = (0.56, 0.24, 0.15)
            roof.sheet(P, np.stack(np.meshgrid(lx, np.linspace(0, deep, 5), indexing="ij"), -1), c, 0.50, out=nrm * f, gone=gone)
        P = np.array([[[x, H + 2.42 - rise * k, side * run * k] for k in np.linspace(0, 1, 5)] for x in (-X - 0.35, 0.7, 2.35, X + 0.35)])
        block = np.zeros((3, 4), bool)
        if side < 0:
            block[1, 1:3] = True
        hard.sheet(P, block); hard.sheet(P - nrm * 0.10, block)
    roof.tube([(-X - 0.4, H + 2.45, 0), (X + 0.4, H + 2.45, 0)], 0.10, 6, (0.42, 0.13, 0.10), 0.5)
    chimney = (-2.5, H + 2.0, -0.55)
    out.box((0.75, 2.5, 0.75), chimney, None, (0.55, 0.27, 0.20), 0.45); hard.box((0.75, 2.5, 0.75), chimney)
    out.box((0.92, 0.18, 0.92), np.add(chimney, (0, 1.2, 0)), None, (0.50, 0.25, 0.19), 0.6)
    roof.tube([np.add(chimney, (0, 1.2, 0)), np.add(chimney, (0, 1.75, 0))], 0.17, 10, (0.60, 0.33, 0.24), 0.2)
    inside.box((2 * X - T, 0.12, 2 * Z - T), (0, 0.0, 0), None, (0.40, 0.33, 0.26), 0.9, 0.8, skip="-y")
    hard.box((2 * X, 0.2, 2 * Z), (0, -0.04, 0))
    for x in (-2.4, -0.8, 0.8, 2.4):                       # beams, with a shelf up in the last of the air
        things.box((0.14, 0.18, 2 * Z), (x, H - 0.02, 0), None, WOOD, 0.4)
    things.box((1.5, 0.05, 0.42), (-1.6, H + 1.72, 0.25), None, WOOD, 0.4)
    hard.box((1.5, 0.05, 0.42), (-1.6, H + 1.72, 0.25))
    h.spot("Tin", (-1.6, H + 1.76, 0.25), (0, 0, 1))

    def table(x, z, wide, deep_, high, legs=0.07):
        things.box((wide, 0.06, deep_), (x, high, z), None, WOOD, 0.4)
        for i in (-1, 1):
            for j in (-1, 1):
                things.box((legs, high, legs), (x + i * (wide / 2 - legs), high / 2, z + j * (deep_ / 2 - legs)), None, WOOD, 0.4, skip="+y-y")
        hard.box((wide, high, deep_), (x, high / 2, z))
    table(2.35, 0.9, 1.3, 0.8, 0.78)
    table(-2.6, -1.35, 0.9, 1.7, 0.42)                     # a bed
    things.box((0.9, 0.16, 1.6), (-2.6, 0.54, -1.35), None, (0.62, 0.66, 0.70), 0.2)
    things.box((0.6, 0.12, 0.36), (-2.6, 0.68, -1.95), None, PALE, 0.2)
    things.box((1.3, 1.9, 0.36), (1.0, 0.95, -2.12), None, WOOD, 0.5); hard.box((1.3, 1.9, 0.36), (1.0, 0.95, -2.12))
    for k, (x, w0, c) in enumerate(((2.0, 0.42, RED), (2.6, 0.30, BLUE))):
        things.box((w0, 0.05, 0.28), (x, 0.84, 0.9), turn("y", 20 * k), c, 0.2)
    h.spot("Chest", (-0.9, 0.06, 1.75), (0, 0, -1))
    h.spot("House", (0, 1.4, 0))
    h.spot("Ridge", (0, H + 2.5, 0))
    h.done()
    return s


def lens():
    """The lens of the lamp, a beehive of glass rings. It turns when the clockwork is wound up."""
    s = Site("lens")
    p, iron = s.part("glass", "lens"), s.part("frame", "steel")
    ys = np.linspace(0.12, 1.42, 14)
    prof = []
    for a, b in zip(ys[:-1], ys[1:]):
        r = 0.50 * (1 - 0.42 * abs((a + b) / 2 - 0.77) / 0.65) ** 0.5
        prof += [(r * 0.90, a), (r, a + (b - a) * (0.25 if a < 0.77 else 0.75)), (r * 0.90, b)]
    turned(p, prof, 14, (1, 1, 1), 0.5, 5.0)
    for k in range(4):
        q = math.radians(45 + 90 * k)
        iron.tube([(0.50 * math.cos(q), 0.05, 0.50 * math.sin(q)), (0.55 * math.cos(q), 0.45, 0.55 * math.sin(q)), (0.55 * math.cos(q), 1.10, 0.55 * math.sin(q)), (0.32 * math.cos(q), 1.50, 0.32 * math.sin(q))], 0.022, 5, BRASS, 0.12)
    turned(iron, [(0.56, 0.0), (0.56, 0.10), (0.44, 0.13)], 16, BRASS, 0.15)
    turned(iron, [(0.36, 1.44), (0.36, 1.52), (0.0, 1.62)], 16, BRASS, 0.15)
    for k in (0, 1):                                       # the two bright eyes
        q = math.pi * k
        o = np.array([math.cos(q), 0, math.sin(q)])
        iron.tube(ring(o * 0.52 + UP * 0.77, o, 0.27, 16), 0.022, 5, BRASS, 0.12, loop=True)
        p.tube([o * 0.46 + UP * 0.77, o * 0.56 + UP * 0.77], 0.25, 14, (1, 1, 1), 1.0)
    return s


def mast():
    """The radio mast, from its foot up. The game leans it."""
    s = Site("mast")
    p = s.part("mast", "steel")
    high, r = 13.6, 0.26
    legs = [np.array([r * math.cos(q), 0, r * math.sin(q)]) for q in np.radians((90, 210, 330))]

    def at(i, y):
        return legs[i % 3] * (1 - 0.45 * max(y - 1.0, 0) / high if y > 0.9 else 0.35 + 0.65 * y / 0.9) + UP * y
    ys = [0.0, 0.9] + list(np.arange(1.55, high, 0.66))

    def bands(y):
        return RED if int(y / 1.98) % 2 == 0 else PALE
    for i in range(3):
        for a, b in zip(ys[:-1], ys[1:]):
            rod(p, at(i, a), at(i, b), 0.027, 5, bands(a), 0.45, False)
    for k, (a, b) in enumerate(zip(ys[1:-1], ys[2:])):
        for i in range(3):
            rod(p, at(i + k % 2, a), at(i + 1 - k % 2, b), 0.013, 3, bands(a), 0.45, False)
    top = ys[-1]
    for y, long, n in ((top - 0.6, 1.5, 4), (top - 2.9, 1.05, 3)):    # aerials
        rod(p, (-long, y, 0), (long, y, 0), 0.020, 5, GREY, 0.3)
        for k in range(n):
            x = -long + 0.1 + (2 * long - 0.2) * k / (n - 1)
            rod(p, (x, y - 0.42 + 0.06 * k, 0), (x, y + 0.42 - 0.06 * k, 0), 0.012, 4, GREY, 0.3)
    p.tube([(0, top - 0.1, 0), (0, top + 1.5, 0)], [0.022, 0.010], 5, GREY, 0.3)
    p.box((0.34, 0.5, 0.2), (0, 6.5, 0.24), None, (0.55, 0.58, 0.55), 0.35)
    g = s.group(turn("x", 78), (0, 9.4, 0.30))             # a dish
    turned(g.part("mast", "steel"), [(0.10, 0.0), (0.34, 0.07), (0.50, 0.18), (0.47, 0.20), (0.30, 0.10), (0.0, 0.05)], 14, PALE, 0.35)
    rod(g.part("mast", "steel"), (0, 0.05, 0), (0, 0.34, 0), 0.014, 4, DARK, 0.3)
    g.done()
    turned(s.part("lamp", "lamp"), [(0.0, top + 0.02), (0.09, top + 0.04), (0.10, top + 0.14), (0.0, top + 0.24)], 8, (1, 0.2, 0.1), 0.5)
    k = s.group()
    for i in range(3):
        k.spot("Tie%d" % (i + 1), at((2, 0, 1)[i], 9.2))
    k.spot("Lamp", (0, top + 0.12, 0))
    k.spot("Top", (0, top, 0))
    return s


# ================================================================ the sunken plane

PITCH, ROLL, YAW = 51.0, 13.0, 24.0


def plane_section(f):
    """Half width, bottom and top of the fuselage, f metres from the tip of the nose."""
    fs = [0.00, 0.30, 0.95, 2.05, 2.45, 3.30, 4.2, 9.3, 10.6, 12.2, 14.0, 15.9]
    hw = [0.16, 0.46, 0.64, 0.74, 0.80, 0.90, 0.94, 0.94, 0.84, 0.60, 0.34, 0.12]
    lo = [-0.18, -0.52, -0.80, -0.96, -1.00, -1.04, -1.06, -1.04, -0.84, -0.46, -0.06, 0.32]
    hi = [0.18, 0.44, 0.52, 0.56, 0.62, 1.00, 1.04, 1.04, 1.02, 0.95, 0.86, 0.72]
    return np.interp(f, fs, hw), np.interp(f, fs, lo), np.interp(f, fs, hi)


def plane():
    s = Site("plane")
    m = turn("y", YAW) @ turn("x", -PITCH) @ turn("z", ROLL)
    nose = np.array([0.0, -10.75, 0.0])
    middle = m @ np.array([0, 0, 13.0])
    move = nose - np.array([middle[0], 0, middle[2]])     # the tail stands over the middle of the place
    g = s.group(m, move)
    skin, inner, near = g.part("out", "alloy"), g.part("cabin", "alloy"), g.part("near", "alloy")
    hard = g.solid()
    n = 24
    ang = np.linspace(0, 2 * math.pi, n + 1)

    def shell(fs, inset=0.0):
        P = []
        for f in fs:
            hw, lo, hi = plane_section(f)
            hw, lo, hi = hw - inset, lo + inset, hi - inset
            c, k = (lo + hi) / 2, 0.55
            row = []
            for q in ang:
                x, y = math.cos(q), math.sin(q)
                row.append([hw * math.copysign(abs(x) ** k, x) if f > 2.2 else hw * x, c + (hi - lo) / 2 * (math.copysign(abs(y) ** 0.72, y) if f > 2.2 else y), f])
            P.append(row)
        return np.array(P)
    fs = np.array([0.0, 0.12, 0.30, 0.55, 0.95, 1.5, 2.05, 2.45, 2.85, 3.30, 3.75, 4.2, 4.65, 5.1, 5.55, 6.0, 6.45, 6.9, 7.35, 7.8, 8.25, 8.7, 9.3, 9.95, 10.6, 11.4, 12.2, 13.1, 14.0, 15.0, 15.9])
    P = shell(fs)
    mid = (P[:-1, :-1] + P[1:, 1:]) / 2
    x, y, f = mid[..., 0], mid[..., 1], mid[..., 2]
    glass = ((f > 2.45) & (f < 3.30) & (y > 0.16)) | ((f > 3.30) & (f < 3.75) & (y > 0.80))    # the windscreen has gone, and the pane in the roof behind it. That is just enough to swim out
    side = (np.abs(x) > 0.78) & (y > -0.05) & (y < 0.66)
    panes = side & (((f > 3.35) & (f < 4.15)) | ((f > 4.7) & (f < 5.1)) | ((f > 5.6) & (f < 6.0)) | ((f > 6.5) & (f < 6.9)) | ((x > 0) & (f > 7.4) & (f < 7.8)) | ((f > 8.7) & (f < 9.2)))
    door = (x < -0.6) & (f > 7.3) & (f < 8.75) & (y > -0.82) & (y < 0.80)
    gone = glass | panes | door
    body = np.empty(P.shape); body[:] = PALE
    stripe = (P[..., 1] < 0.06) & (P[..., 1] > -0.42)
    body[stripe] = ORANGE
    body[P[..., 1] < -0.42] = (0.36, 0.42, 0.44)
    body[P[..., 2] < 0.31] = (0.70, 0.18, 0.12)
    body[P[..., 2] > 13.4] = ORANGE
    uv = np.stack(np.meshgrid(fs, np.linspace(0, 6.0, n + 1), indexing="ij"), -1)
    skin.sheet(P, uv, body, 0.24, out=lambda q: q - q.mean(1, keepdims=True), close=True, gone=gone)
    fi = fs[(fs >= 2.45) & (fs <= 12.3)]
    Q = shell(fi, 0.045)
    k = np.searchsorted(fs, 2.45)
    lining = np.empty(Q.shape); lining[:] = (0.46, 0.50, 0.44)
    lining[Q[..., 1] > 0.75] = (0.62, 0.62, 0.55)
    inner.sheet(Q, uv[k:k + len(fi)], lining, 0.34, out=lambda q: q.mean(1, keepdims=True) - q, close=True, gone=gone[k:k + len(fi) - 1])
    hard.sheet(P, (glass | door))
    for a in (4.4, 5.35, 6.25, 7.12, 8.95, 10.2, 11.4):                                 # ribs
        inner.tube(list(shell([a], 0.07)[0][:-1]), 0.035, 4, (0.40, 0.44, 0.38), 0.4, loop=True)
    # the ends: a wall in front of the pilots' feet and one behind the cabin with a hole in it
    r = shell([2.45], 0.05)[0]
    c = r[:-1].mean(0)
    shut = np.array([r, np.repeat(c[None], n + 1, 0)])
    inner.sheet(shut, None, (0.25, 0.27, 0.26), 0.3, out=(0, 0, 1)); hard.sheet(shut)
    r = shell([10.6], 0.05)[0]
    c = r[:-1].mean(0)
    hole = c + (r - c) * 0.42
    inner.sheet(np.array([r, hole]), None, (0.42, 0.46, 0.41), 0.4, out=(0, 0, -1)); inner.sheet(np.array([r, hole]), None, (0.42, 0.46, 0.41), 0.4, out=(0, 0, 1))
    hard.sheet(np.array([r, np.repeat(c[None], n + 1, 0)]))
    inner.box((1.5, 0.06, 8.0), (0, -0.80, 6.6), None, (0.34, 0.33, 0.29), 0.5, 1.0, skip="-y")
    hard.box((1.5, 0.10, 8.0), (0, -0.82, 6.6))

    # rims of the windows and the door
    def rim(points, r0=0.028, c=DARK):
        near.tube(points, r0, 4, c, 0.3, loop=True)
    for a, b, both in ((3.35, 4.15, True), (4.7, 5.1, True), (5.6, 6.0, True), (6.5, 6.9, True), (7.4, 7.8, False), (8.7, 9.2, True)):
        for sx in ((1, -1) if both else (1, )):
            q = [fs[np.searchsorted(fs, a - 0.06)], fs[min(np.searchsorted(fs, b - 0.06), len(fs) - 1)]]
            hw = plane_section((a + b) / 2)[0]
            rim([(sx * hw, -0.10, q[0]), (sx * hw, -0.10, q[1]), (sx * (hw - 0.03), 0.66, q[1]), (sx * (hw - 0.03), 0.66, q[0])], 0.026)
    rim([(-0.93, -0.80, 7.32), (-0.93, -0.80, 8.72), (-0.90, 0.80, 8.72), (-0.90, 0.80, 7.32)], 0.032)
    # seats: two for the pilots, then one side and the other
    seats = g.part("cabin", "cloth")

    def seat(x, f, c, tip=0.0):
        q = turn("x", tip)
        o = np.array([x, -0.76, f])
        seats.box((0.44, 0.12, 0.46), o + q @ np.array([0, 0.36, 0]), q, c, 0.35)
        seats.box((0.44, 0.66, 0.11), o + q @ np.array([0, 0.70, 0.25]), q @ turn("x", 9), c, 0.35)
        seats.box((0.30, 0.18, 0.09), o + q @ np.array([0, 1.12, 0.31]), q, c, 0.35)
        inner.box((0.36, 0.30, 0.34), o + q @ np.array([0, 0.15, 0.02]), q, (0.26, 0.28, 0.27), 0.5)
        hard.box((0.36, 0.95, 0.30), o + (0, 0.50, 0.16))
    seat(-0.42, 3.75, (0.36, 0.22, 0.14)); seat(0.42, 3.75, (0.36, 0.22, 0.14))
    for x, f in ((0.52, 5.0), (0.52, 6.0), (0.52, 7.0), (-0.52, 5.0), (-0.52, 6.05)):
        seat(x, f, (0.16, 0.34, 0.42))
    # the panel, the yokes and a rack of cargo
    inner.box((1.45, 0.42, 0.12), (0, 0.02, 2.72), turn("x", -12), (0.13, 0.14, 0.15), 0.2)
    for i in range(7):
        inner.tube([(-0.60 + 0.20 * i, 0.06 + 0.06 * (i % 2), 2.80), (-0.60 + 0.20 * i, 0.06 + 0.06 * (i % 2), 2.815)], 0.066, 10, PALE if i % 2 else (0.55, 0.60, 0.58), 0.1)
    for sx in (-0.42, 0.42):
        inner.tube([(sx, -0.20, 2.75), (sx, -0.16, 3.12)], 0.020, 5, BLACK, 0.1)
        inner.tube([(sx - 0.16, -0.02, 3.13), (sx - 0.15, -0.17, 3.13), (sx + 0.15, -0.17, 3.13), (sx + 0.16, -0.02, 3.13)], 0.018, 5, BLACK, 0.1)

    # the wing over the cabin: one side whole and one torn off short
    def wing(x0, x1, torn=False):
        ts = np.array([0.0, 0.02, 0.08, 0.22, 0.45, 0.72, 1.0])
        up_, dn = np.array([0.0, 0.05, 0.10, 0.155, 0.14, 0.075, 0.004]), np.array([0.0, -0.035, -0.055, -0.065, -0.05, -0.02, -0.004])
        xs = np.linspace(x0, x1, 7)

        def row(x, h):
            k0 = abs(x) / 8.0
            chord = 2.05 * (1 - 0.30 * k0)
            jag = (0.22 * np.sin(ts * 23 + 1.0) if torn and x == x1 else 0 * ts)
            return np.stack([x + jag * np.sign(x1 - x0), 1.10 + 0.30 * k0 + h * chord * 0.95, 3.55 + 0.22 * k0 + ts * chord], -1)
        for h, o in ((up_, UP), (dn, -UP)):
            Q = np.array([row(x, h) for x in xs])
            col = np.empty(Q.shape); col[:] = PALE if o[1] > 0 else (0.72, 0.74, 0.72)
            if not torn and abs(x1) > 6:
                col[-2:] = ORANGE
            skin.sheet(Q, np.stack([Q[..., 0], Q[..., 2]], -1), col, 0.26, out=o)
        tip = np.array([row(x1, up_), row(x1, dn)])
        skin.sheet(tip, None, BLACK if torn else ORANGE, 0.5, out=(np.sign(x1), 0, 0))
        a, b = np.array([row(x, 0 * ts)[3] for x in (x0, x1)])
        u = unit(b - a)
        hard.box((np.linalg.norm(b - a), 0.26, 1.9), (a + b) / 2 + (0, 0.05, 0.45), np.stack([u, np.cross((0, 0, 1), u), (0, 0, 1)], 1))
    wing(0.0, -7.6); wing(0.0, 2.3, True)
    for i in range(3):
        rod(near, (2.25, 1.16, 3.9 + 0.5 * i), (2.75 + 0.2 * (i % 2), 1.10 - 0.12 * i, 3.95 + 0.52 * i), 0.018, 4, DARK, 0.4)
    near.tube([(-0.92, -0.72, 4.35), (-3.4, 1.12, 4.45)], 0.055, 6, PALE, 0.3); near.tube([(0.92, -0.72, 4.35), (1.6, -0.30, 4.5)], 0.055, 6, PALE, 0.4)

    # tail
    def fin(root, tip, chord0, chord1, thick, c, rudder=None):
        root, tip = np.asarray(root, float), np.asarray(tip, float)
        w = unit(np.cross(tip - root, (0, 0, 1)))
        ts, ks = np.array([0, 0.06, 0.25, 0.6, 1.0]), np.linspace(0, 1, 5)
        for sgn in (1, -1):
            Q = np.array([[root + (tip - root) * k0 + np.array([0, 0, 1.0]) * t0 * (chord0 + (chord1 - chord0) * k0) + w * sgn * thick * math.sin(math.pi * min(t0 + 0.12, 1.0)) * (1 - 0.5 * k0) for t0 in ts] for k0 in ks])
            col = np.empty(Q.shape); col[:] = c
            col[2:3] = BLACK if rudder else c
            skin.sheet(Q, np.stack([np.outer(ks, np.ones(5)) * 2.5, np.outer(np.ones(5), ts) * chord0], -1), col, 0.22, out=w * sgn)
        a, b = root + (0, 0, chord0 / 2), tip + (0, 0, chord1 / 2)
        u = unit(b - a)
        v = unit(np.cross((0, 0, 1), u))
        hard.box((np.linalg.norm(b - a), 0.12, (chord0 + chord1) / 2), (a + b) / 2, np.stack([u, v, np.cross(u, v)], 1))
    fin((0, 0.74, 13.4), (0, 3.55, 14.9), 2.35, 1.35, 0.09, ORANGE, True)
    fin((0.1, 0.66, 14.1), (2.85, 0.80, 14.6), 1.55, 0.95, 0.06, ORANGE); fin((-0.1, 0.66, 14.1), (-2.85, 0.80, 14.6), 1.55, 0.95, 0.06, ORANGE)
    # propeller, bent back by the sand
    hub = np.array([0, 0, 0.02])
    for i in range(3):
        q = math.radians(30 + 120 * i)
        o = np.array([math.cos(q), math.sin(q), 0])
        w = np.cross(o, (0, 0, 1))
        pts = [hub + o * r0 + np.array([0, 0, 1.0]) * b0 for r0, b0 in ((0.10, 0.12), (0.5, 0.10), (0.9, 0.18 + 0.1 * i), (1.22, 0.42 + 0.22 * i))]
        for sgn in (1, -1):
            Q = np.array([[c + w * t0 * wd + np.array([0, 0, 0.012 * sgn]) for t0 in (-1, 0, 1)] for c, wd in zip(pts, (0.06, 0.11, 0.10, 0.05))])
            near.sheet(Q, None, DARK, 0.3, out=(0, 0, sgn))
    # wheels
    for sx in (-1, 1):
        near.tube([(sx * 0.7, -0.98, 4.4), (sx * 1.35, -1.72, 4.45)], 0.05, 6, PALE, 0.4)
        near.tube(ring((sx * 1.42, -1.75, 4.45), (1, 0, 0), 0.24, 12), 0.11, 6, (0.10, 0.10, 0.11), 0.0, loop=True)
        near.tube([(sx * 1.32, -1.75, 4.45), (sx * 1.52, -1.75, 4.45)], 0.12, 8, PALE, 0.3)
    # letters
    signs = g.part("near", "signs")

    def sign(which, at, u, w, wide, high, c):
        a = np.asarray(at, float); u, w = unit(u) * wide, unit(w) * high
        x0, y0, x1, y1 = SIGNS[which]
        k = np.array([[x0, y1], [x1, y1], [x1, y0], [x0, y0]])
        signs.add([a, a + u, a + u + w, a + w], np.tile(unit(np.cross(u, w)), (4, 1)), k, [[0, 1, 2], [0, 2, 3]], c, 0.3)
    sign("plane", (0.985, -0.36, 12.0), (0, 0.045, -1), (0, 1, 0), 2.6, 0.42, PALE)
    sign("plane", (-0.985, -0.36, 9.4), (0, 0.045, 1), (0, 1, 0), 2.6, 0.42, PALE)
    sign("seven", (0.115, 1.35, 15.35), (0, 0.05, -1), (0, 1, 0.42), 0.9, 1.15, PALE)
    sign("seven", (-0.115, 1.35, 14.35), (0, -0.05, 1), (0, 1, 0.42), 0.9, 1.15, PALE)
    g.spot("DoorOut", (-2.3, 0.0, 8.0), (-1, 0, 0)); g.spot("DoorIn", (0.0, 0.0, 8.0), (0, 0, -1))
    g.spot("Aisle1", (0, 0.15, 6.5)); g.spot("Aisle2", (0, 0.30, 5.0)); g.spot("Nose", (0, 0.42, 3.55)); g.spot("Front", (0, 1.35, 2.2), (0, 0.6, -1)); g.spot("Window", (0, 0.80, 3.05), (0, 1, -0.25), up=(0, 0, 1))
    g.spot("Goods", (0.0, -0.62, 4.44), (0, 0, 1))
    g.spot("Locker", (0.45, -0.70, 9.55), (-1, 0, 0))
    g.spot("Tail", (0, 3.0, 15.2)); g.spot("Cabin", (0, 0, 6.5))
    g.spot("FinTip", (0, 3.35, 14.9)); g.spot("TailLeft", (-2.7, 0.82, 14.7)); g.spot("TailRight", (2.7, 0.82, 14.7))
    beams = []
    for x, f0, f1 in ((0.95, 3.35, 4.15), (0.95, 4.7, 5.1), (0.95, 5.6, 6.0), (0.95, 6.5, 6.9), (0.95, 7.4, 7.8), (-0.95, 7.35, 8.7), (-0.95, 5.6, 6.0)):
        beams.append([[round(float(v), 3) for v in g.to(q)] for q in ((x, -0.05, f0), (x, -0.05, f1), (x, 0.66, f1), (x, 0.66, f0))])
    s.spots["Beams"] = dict(at=[0, 0, 0], out=[0, 0, 1], up=[0, 1, 0], corners=beams)
    g.done()

    # the piece of wing that came off, on the sand, and a furrow of rubble where the nose went in
    q = s.group(turn("y", 118) @ turn("z", 5) @ turn("x", 6), (6.4, -10.92, 2.2))
    p = q.part("out", "alloy")
    ts = np.array([0.0, 0.02, 0.08, 0.22, 0.45, 0.72, 1.0]); up_ = np.array([0.0, 0.05, 0.10, 0.155, 0.14, 0.075, 0.004])
    Q = np.array([[[x + (0.2 * math.sin(t0 * 21) if x == 0 else 0), h * 1.7, t0 * (1.95 - 0.09 * x)] for t0, h in zip(ts, up_)] for x in np.linspace(0, 5.2, 6)])
    col = np.empty(Q.shape); col[:] = PALE; col[-2:] = ORANGE
    p.sheet(Q, np.stack([Q[..., 0], Q[..., 2]], -1), col, 0.36, out=UP)
    p.sheet(np.array([Q[0], Q[0] * (1, 0, 1)]), None, BLACK, 0.5, out=(-1, 0, 0))
    q.solid().box((5.2, 0.24, 1.7), (2.6, 0.08, 0.9))
    q.done()
    c = nose - np.array([middle[0], 0, middle[2]])

    def heap(x, z):
        d = np.hypot(x - c[0], z - c[2])
        f = -np.array([math.sin(math.radians(YAW)), math.cos(math.radians(YAW))])
        ahead = ((x - c[0]) * f[0] + (z - c[2]) * f[1])
        ringed = 0.95 * np.exp(-((d - 2.4) / 1.25) ** 2) * smooth(-2.0, 1.2, ahead) - 0.35 * np.exp(-(d / 1.5) ** 2)
        return -11.02 + ringed + 0.22 * bumps(x, z, 31, (2.0, 7.0)) * smooth(9.5, 5.0, d) - 0.7 * smooth(6.0, 10.5, d)
    ground(s, heap, c[0] - 9, c[0] + 9, c[2] - 9, c[2] + 9, 0.72, "sand", floor=-11.05)
    def comes_out(a, b):                                   # where a line in the plane's own frame goes through the water
        a, b = g.to(a), g.to(b)
        return a + (b - a) * a[1] / (a[1] - b[1])
    fin, tail = comes_out((0, 0.0, 9.0), (0, 0.4, 14.6)), g.m @ np.array([0, 0, 1.0])
    print("the plane comes out of the water at", np.round(fin, 2), "tail tip", np.round(g.to((0, 3.55, 14.9)), 2), "left", np.round(g.to((-2.85, 0.8, 14.6)), 2), "right", np.round(g.to((2.85, 0.8, 14.6)), 2), "end", np.round(g.to((0, 0.4, 14.9)), 2))
    water_line(s, 10.0, 0.5, [(fin[0], fin[2], 0.42)])
    g.spot("Water", comes_out((0, 0.0, 9.0), (0, 0.4, 14.6)) @ g.m - g.move @ g.m)
    return s


# ================================================================ the pump platform

DECK = 4.7


def pump():
    s = Site("pump")
    g = s.group()
    big, near, hard = g.part("out", "steel"), g.part("near", "steel"), g.solid()
    RUST, RAILS = (0.56, 0.27, 0.13), (0.90, 0.66, 0.12)
    X, Z = 3.7, 3.1
    tops = [np.array([sx * X, DECK - 0.35, sz * Z]) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    feet = [np.array([q[0] * 1.32, -11.3, q[2] * 1.36]) for q in tops]

    def on(i, y):
        return feet[i % 4] + (tops[i % 4] - feet[i % 4]) * ((y + 11.3) / (DECK + 10.95))
    for i in range(4):
        big.tube([on(i, y) for y in (-11.3, -8, -5, -2.5, -0.6, 0.8, 2.6, DECK - 0.35)], 0.30, 12, RUST, 0.72, caps=False)
        near.tube([on(i, 0.95), on(i, 1.15)], 0.36, 12, RAILS, 0.45)
        a, b = on(i, -11.3), on(i, DECK - 0.35)
        u = unit(b - a); w = unit(np.cross(u, (0, 0, 1)))
        hard.box((0.56, np.linalg.norm(b - a), 0.56), (a + b) / 2, np.stack([w, u, np.cross(w, u)], 1))
        for y in (-5.6, 1.7):
            big.tube([on(i, y), on(i + 1, y)], 0.13, 8, RUST, 0.66, caps=False)
        for a, b in (((i, -10.6), (i + 1, -5.8)), ((i + 1, -5.4), (i, 1.5))):
            big.tube([on(*a), on(*b)], 0.085, 6, RUST, 0.7, caps=False)
        a, b = on(i, 1.7), on(i + 1, 1.7)
        u = unit(b - a)
        hard.box((np.linalg.norm(b - a), 0.26, 0.26), (a + b) / 2, np.stack([u, UP, np.cross(u, UP)], 1))
    # beams, and a deck you can see the waves through
    D = DECK
    for z in (-3.35, 0.0, 3.35):
        big.box((8.7, 0.30, 0.16), (0, D - 0.21, z), None, RUST, 0.55, 1.4)
    for x in (-4.25, -1.4, 1.4, 4.25):
        big.box((0.16, 0.30, 6.9), (x, D - 0.21, 0), None, RUST, 0.55, 1.4)
    grate = g.part("out", "grate")
    grate.flat((-4.35, D, 3.5), (4.35, D, 3.5), (4.35, D, -3.5), (-4.35, D, -3.5), (0.42, 0.40, 0.36), 0.5, 1.2)
    grate.flat((-4.35, D - 0.03, -3.5), (4.35, D - 0.03, -3.5), (4.35, D - 0.03, 3.5), (-4.35, D - 0.03, 3.5), (0.30, 0.28, 0.25), 0.6, 1.2)
    hard.box((8.7, 0.24, 7.0), (0, D - 0.12, 0))
    ys = [(-4.3, D, 3.42), (-4.3, D, 1.2), (-4.3, D, -1.1), (-4.3, D, -3.42), (-2.1, D, -3.42), (0, D, -3.42), (2.1, D, -3.42), (4.3, D, -3.42), (4.3, D, -1.1), (4.3, D, 1.2), (4.3, D, 3.42), (3.05, D, 3.42)]
    rail(near, ys, 1.06, (0.56,), 0.028, RAILS, 0.42, hard)
    g.spot("Thief", (4.3, D + 1.08, 2.3)); g.spot("ThiefDrop", (3.6, D + 0.03, 2.2))        # the free corner by the ladder. Beside the shed there is no room to stand
    rail(near, [(2.15, D, 3.42), (0.2, D, 3.42), (-2.0, D, 3.42), (-4.3, D, 3.42)], 1.06, (0.56,), 0.028, RAILS, 0.42, hard)
    # the landing, a hand's breadth above the swell, and the ladder from there
    L = 0.62
    grate.flat((0.2, L, 5.3), (4.3, L, 5.3), (4.3, L, 3.72), (0.2, L, 3.72), (0.42, 0.40, 0.36), 0.6, 1.2)
    near.box((4.2, 0.16, 0.10), (2.25, L - 0.09, 5.30), None, RUST, 0.7); near.box((4.2, 0.16, 0.10), (2.25, L - 0.09, 3.74), None, RUST, 0.7)
    for x in (0.25, 4.25):
        near.box((0.10, 0.16, 1.6), (x, L - 0.09, 4.5), None, RUST, 0.7)
    big.tube([(4.25, L - 0.1, 5.25), on(2, -2.2)], 0.07, 6, RUST, 0.75)
    big.tube([(0.25, L - 0.1, 5.25), (0.25, -2.2, on(2, -2.2)[2])], 0.07, 6, RUST, 0.75)
    big.tube([on(3, -2.2), on(2, -2.2)], 0.10, 6, RUST, 0.75, caps=False)
    hard.box((4.2, 0.18, 1.66), (2.25, L - 0.09, 4.5))
    for x in (0.9, 2.2, 3.5):                              # old tyres to lie against
        near.tube(ring((x, L - 0.42, 5.46), (0, 0, 1), 0.26, 12), 0.10, 6, (0.10, 0.10, 0.11), 0.0, loop=True)
    ladder(near, (2.6, L, 3.62), (2.6, D + 1.02, 3.62), (0, 0, 1), 0.48, RAILS, 0.5, True)
    hard.box((0.5, D - L - 0.06, 0.05), (2.6, (D + L) / 2 - 0.03, 3.57))
    g.spot("Ladder1", (2.6, L, 3.62), (0, 0, 1), tall=round(D - L + 0.06, 3))
    g.spot("Landing", (2.0, L, 4.6), (0, 0, 1))
    # the tank on its stand, which is what you see from far off
    tx, tz, r, y0, y1 = -2.45, -1.65, 1.62, D + 1.55, D + 4.55
    q4 = ring((tx, D, tz), UP, 1.32, 4, start=math.pi / 4)
    for i, q in enumerate(q4):
        big.tube([q, q + UP * 1.6], 0.09, 6, RUST, 0.6)
        hard.box((0.2, 1.6, 0.2), q + UP * 0.8)
        near.tube([q + UP * 0.15, q4[(i + 1) % 4] + UP * 1.45], 0.035, 4, RUST, 0.6, caps=False)
    t = s.group(None, (tx, 0, tz))
    for a, b, c, age in ((y0, y0 + 1.0, TEAL, 0.52), (y0 + 1.0, y0 + 1.65, PALE, 0.42), (y0 + 1.65, y1, TEAL, 0.36)):
        turned(t.part("out", "steel"), [(r, a), (r, (a + b) / 2), (r, b)], 22, c, age)
    turned(t.part("out", "steel"), [(r, y0), (0.0, y0)], 22, DARK, 0.7)
    turned(t.part("out", "steel"), [(r + 0.08, y1 - 0.02), (r + 0.08, y1 + 0.06), (0.9, y1 + 0.42), (0.25, y1 + 0.62), (0.22, y1 + 0.80), (0.0, y1 + 0.84)], 22, (0.10, 0.33, 0.33), 0.45)
    for y in (y0 + 0.12, y0 + 2.0):
        turned(t.part("near", "steel"), [(r + 0.015, y), (r + 0.045, y + 0.02), (r + 0.045, y + 0.10), (r + 0.015, y + 0.12)], 22, RUST, 0.6)
    for k in range(3):
        t.solid().box((2 * r * 0.98, y1 - y0 + 0.3, 2 * r * 0.56), (0, (y0 + y1) / 2 + 0.15, 0), turn("y", 60 * k))
    t.done()
    ladder(near, (tx + r + 0.09, y0 - 1.4, tz), (tx + r + 0.09, y1 + 0.5, tz), (1, 0, 0), 0.38, RAILS, 0.5)
    g.spot("Tank", (tx, y0 + 1.5, tz))
    # a crane with a hose hanging from it
    c0 = np.array([3.5, D, -2.5])
    big.tube([c0, c0 + UP * 3.7], 0.13, 8, RAILS, 0.45); hard.box((0.28, 3.7, 0.28), c0 + UP * 1.85)
    head = c0 + np.array([3.9, 4.9, -0.7])
    a, b = c0 + UP * 3.0, c0 + UP * 3.6
    low = head - (0, 0.18, 0)
    big.tube([a, low], 0.055, 5, RAILS, 0.45); big.tube([b, head], 0.055, 5, RAILS, 0.45)
    for k in range(9):
        near.tube([a + (low - a) * k / 9, b + (head - b) * (k + 0.5) / 9, a + (low - a) * (k + 1) / 9], 0.022, 4, RAILS, 0.45, caps=False)
    big.tube([c0 + UP * 3.7, c0 + UP * 4.6 + (-0.5, 0, 0.1)], 0.045, 5, RAILS, 0.45)
    near.tube([head, c0 + UP * 4.6 + (-0.5, 0, 0.1), c0 + (-0.6, 0.1, 0.4)], 0.012, 4, DARK, 0.4, caps=False)
    hose = [head + (0, -0.05, 0), head + (0.05, -1.4, 0.02), head + (-0.10, -3.0, 0.05), head + (0.06, -4.6, 0), head + (0.0, -5.6, 0.1), head + (0.35, -6.0, 0.25), head + (0.75, -5.75, 0.3)]
    big.tube(bend(hose, 0.6, 3), 0.062, 7, (0.13, 0.13, 0.14), 0.05)
    # a shed for the tools
    hx, hz, w0, d0, h0 = 2.55, -0.45, 2.5, 2.3, 2.35
    sh = s.group(None, (hx, D, hz))
    p, q, hs = sh.part("out", "steel"), sh.part("shed", "steel"), sh.solid()

    def corrugated(a, b, high, c, back):
        a, b = np.asarray(a, float), np.asarray(b, float)
        u = unit(b - a); n0 = np.cross(u, UP); long = np.linalg.norm(b - a)
        for sgn, col, part in ((1, c, p), (-1, back, q)):
            xs = np.linspace(0, long, max(4, int(long / 0.095)) + 1)
            P = np.array([[a + u * x + n0 * (0.016 * math.sin(x * 2 * math.pi / 0.19 + 0.8) + 0.012 * sgn) + UP * y for y in np.linspace(0, high, 4)] for x in xs])
            part.sheet(P, np.stack(np.meshgrid(xs, np.linspace(0, high, 4), indexing="ij"), -1), col, 0.42, out=n0 * sgn)
        hs.box((long, high, 0.08), (a + b) / 2 + UP * high / 2, np.stack([u, UP, n0], 1))
    A, B = w0 / 2, d0 / 2
    c, bk = (0.86, 0.72, 0.36), (0.42, 0.44, 0.40)
    corrugated((A, 0, B), (A, 0, -B), h0 - 0.15, c, bk); corrugated((A, 0, -B), (-A, 0, -B), h0 - 0.15, c, bk)
    corrugated((-A, 0, -B), (-A, 0, B), h0 - 0.15, c, bk); corrugated((-A, 0, B), (-0.30, 0, B), h0 - 0.15, c, bk); corrugated((0.72, 0, B), (A, 0, B), h0 - 0.15, c, bk)
    p.box((1.08, 0.20, 0.06), (0.21, h0 - 0.22, B), None, c, 0.45)
    p.box((w0 + 0.5, 0.06, d0 + 0.6), (0, h0, 0.05), turn("x", 5), (0.50, 0.20, 0.14), 0.55); hs.box((w0 + 0.5, 0.10, d0 + 0.6), (0, h0, 0.05), turn("x", 5))
    leaf = sh.part("near", "steel")
    m = turn("y", -108)
    leaf.box((0.98, 1.95, 0.045), np.array([-0.30, 0.99, B + 0.05]) + m @ np.array([0.49, 0, 0]), m, (0.13, 0.36, 0.36), 0.4)
    wood = sh.part("shed", "wood")
    wood.box((2.2, 0.06, 0.55), (0, 0.86, -B + 0.33), None, WOOD, 0.4); hs.box((2.2, 0.9, 0.55), (0, 0.45, -B + 0.33))
    for x in (-1.0, 1.0):
        wood.box((0.07, 0.86, 0.5), (x, 0.43, -B + 0.33), None, WOOD, 0.4)
    wood.box((1.9, 0.04, 0.26), (0, 1.55, -B + 0.18), None, WOOD, 0.4)
    for x, r0, h1, c1 in ((-0.8, 0.06, 0.18, RED), (-0.62, 0.05, 0.14, BRASS), (-0.35, 0.07, 0.22, BLUE), (0.1, 0.05, 0.16, PALE), (0.28, 0.05, 0.12, RED), (0.66, 0.09, 0.2, GREY)):
        q.tube([(x, 1.57, -B + 0.18), (x, 1.57 + h1, -B + 0.18)], r0, 8, c1, 0.3)
    sh.spot("Locker", (-0.35, 0.90, -B + 0.33), (0, 0, 1))
    sh.spot("Shed", (0, 1.4, 0))
    sh.done()
    pumpwork(s, g)
    # a board on the front rail
    near.box((1.9, 0.62, 0.03), (-2.6, D + 0.72, 3.47), None, PALE, 0.30)
    signs = g.part("near", "signs")
    x0, v0, x1, v1 = SIGNS["pump"]
    signs.add([(-3.5, D + 0.44, 3.49), (-1.7, D + 0.44, 3.49), (-1.7, D + 1.0, 3.49), (-3.5, D + 1.0, 3.49)], np.tile((0.0, 0, 1), (4, 1)), [[x0, v1], [x1, v1], [x1, v0], [x0, v0]], [[0, 1, 2], [0, 2, 3]], (0.16, 0.18, 0.20), 0.3)
    water_line(s, 9.0, 0.5, [(*g.to(on(i, 0.0))[[0, 2]], 0.33) for i in range(4)])
    g.done()
    return s


# Where the pump and its pipes stand on the deck. One big run of pipe comes out of the sea and goes to the tank, through three valves.
PW = np.array([-1.35, DECK, 1.55])


def pumpwork(s, g):
    near, hard = g.part("near", "steel"), g.solid()
    o = PW
    paint = (0.62, 0.16, 0.12)
    # the pump: a barrel with a spout and a long handle, on a plate
    near.box((1.0, 0.07, 0.8), o + (0, 0.035, 0), None, DARK, 0.5)
    b = s.group(None, o)
    turned(b.part("near", "steel"), [(0.27, 0.06), (0.27, 0.14), (0.17, 0.18), (0.17, 0.86), (0.23, 0.90), (0.23, 0.98), (0.10, 1.04), (0.0, 1.05)], 16, paint, 0.32)
    b.done()
    near.tube(bend([o + (0, 0.72, 0.14), o + (0, 0.74, 0.42), o + (0, 0.60, 0.50)], 0.10), 0.055, 8, paint, 0.35)
    near.tube([o + (0, 0.62, 0.50), o + (0, 0.56, 0.50)], 0.075, 8, BRASS, 0.2)
    near.box((0.07, 0.34, 0.12), o + (0.0, 1.13, -0.20), None, paint, 0.35)
    hard.box((0.6, 1.1, 0.6), o + (0, 0.55, 0))
    g.spot("Pump", o + (0, 1.24, -0.20), (0, 0, 1))
    g.spot("Spout", o + (0, 0.54, 0.50), (0, 0, 1))
    # the run of pipe. It comes up at the left rail, and passes the first, second and third place for a valve on its way to the tank
    z = o[2] - 0.95
    y = DECK + 1.02
    up_x = -3.9
    P, WHERE = (0.55, 0.57, 0.56), [(-3.1, y, z), (-1.95, y, z), (-0.8, y, z)]
    main = bend([(up_x, DECK - 0.5, z), (up_x, y, z), (0.30, y, z), (0.30, DECK + 0.32, z), (0.30, DECK + 0.32, -1.2), (-0.60, DECK + 0.32, -1.65), (-0.60, DECK + 1.2, -1.65), (-0.95, DECK + 1.9, -1.65)], 0.22, 4)
    near.tube(main, 0.085, 10, P, 0.42)
    near.tube([(up_x, DECK - 0.5, z), (up_x, -6.0, z + 0.4)], 0.085, 8, P, 0.6)
    for x in (-3.55, -2.5, -1.4, -0.2):
        flange(near, (x, y, z), (1, 0, 0), 0.155, P, 0.5, 0.035)
        near.box((0.07, y - DECK - 0.05, 0.07), (x, (y + DECK) / 2 - 0.03, z), None, DARK, 0.5)
    for i, (x, h, w) in enumerate(WHERE):
        near.tube([(x - 0.17, h, w), (x + 0.17, h, w)], 0.135, 12, P, 0.4)
        near.tube([(x, h, w), (x, h, w + 0.24)], 0.060, 8, P, 0.4)
        near.tube([(x, h, w + 0.15), (x, h, w + 0.19)], 0.10, 6, P, 0.4)
        g.spot("Valve%d" % (i + 1), (x, h, w + 0.29), (0, 0, 1))
        g.spot("Band%d" % (i + 1), (x - 0.36, h, w), (1, 0, 0))
    hard.box((4.5, 1.2, 0.30), (-1.75, DECK + 0.6, z))
    hard.box((0.3, 0.55, 2.2), (0.30, DECK + 0.28, -0.4))
    g.spot("Burst", (-2.5, y, z), (0, 0.5, 1))
    g.spot("Joint", (0.30, y - 0.02, z), (0, 0, 1))
    g.spot("PumpWork", (-1.95, DECK, z + 0.98), (0, 0, 1))
    g.spot("Gauge", (-0.2, y + 0.30, z), (0, 0, 1))
    near.tube([(-0.2, y, z), (-0.2, y + 0.22, z)], 0.022, 6, BRASS, 0.2)
    # a hose on a reel
    c = np.array([-3.75, DECK + 0.62, -0.7])
    for x in (-0.16, 0.16):
        near.tube(ring(c + (x, 0, 0), (1, 0, 0), 0.40, 16), 0.024, 5, RED, 0.4, loop=True)
    for k in range(3):
        near.tube(ring(c + (-0.09 + 0.09 * k, 0, 0), (1, 0, 0), 0.30, 14), 0.050, 5, (0.15, 0.15, 0.16), 0.05, loop=True)
    near.box((0.42, 0.62, 0.08), c + (0, -0.32, 0), None, DARK, 0.5)


def valve(title, colour):
    s = Site(title)
    wheel(s.part("wheel", "steel"), color=colour, age=0.22)
    return s


def handle():
    """The pump's lever, from the pin it swings on."""
    s = Site("handle")
    p = s.part("handle", "steel")
    p.tube([(0, 0, -0.22), (0, 0.02, 0.0), (0, 0.03, 0.55), (0, -0.05, 1.05), (0, -0.14, 1.28)], [0.028, 0.034, 0.030, 0.024, 0.022], 7, (0.20, 0.21, 0.22), 0.30)
    p.tube([(0, -0.09, 1.16), (0, -0.16, 1.36)], 0.031, 8, WOOD, 0.1)
    p.tube([(0, 0, -0.20), (0, -0.26, -0.20)], 0.018, 6, GREY, 0.2)
    return s


# ================================================================ bell buoys

def buoy():
    s = Site("buoy")
    p, near, hard = s.part("out", "steel"), s.part("near", "steel"), s.solid()
    # a float with a skirt, standing in the water. 0 is the water line
    turned(p, [(0.0, -1.25), (0.55, -1.15), (0.95, -0.55)], 18, DARK, 0.7)
    turned(p, [(0.95, -0.55), (1.42, -0.20), (1.46, 0.12)], 18, RED, 0.5, 60)
    turned(p, [(1.46, 0.12), (1.46, 0.42), (1.38, 0.52)], 18, RED, 0.35, 60)
    turned(p, [(1.38, 0.52), (0.0, 0.58)], 18, (0.44, 0.42, 0.38), 0.55)
    near.tube(ring((0, 0.30, 0), UP, 1.50, 20), 0.060, 6, (0.12, 0.12, 0.13), 0.05, loop=True)
    hard.box((2.5, 1.0, 1.1), (0, 0.06, 0)); hard.box((1.1, 1.0, 2.5), (0, 0.06, 0)); hard.box((1.95, 1.0, 1.95), (0, 0.06, 0), turn("y", 45))
    foot = [np.array([0.98 * math.cos(q), 0.5, 0.98 * math.sin(q)]) for q in np.radians((45, 135, 225, 315))]
    head = [np.array([0.36 * math.cos(q), 3.55, 0.36 * math.sin(q)]) for q in np.radians((45, 135, 225, 315))]

    def on(i, t):
        return foot[i % 4] + (head[i % 4] - foot[i % 4]) * t
    for i in range(4):
        for a, b, c in ((0.0, 0.34, RED), (0.34, 0.68, PALE), (0.68, 1.0, RED)):
            rod(p, on(i, a), on(i, b), 0.050, 7, c, 0.42, False)
        for t0, c in ((0.34, PALE), (0.68, RED), (1.0, RED)):
            rod(p, on(i, t0), on(i + 1, t0), 0.036, 6, c, 0.42, False)
        near.tube([on(i, 0.0), on(i + 1, 0.34)], 0.020, 4, RED, 0.45, caps=False)
    turned(p, [(0.0, 3.52), (0.50, 3.52), (0.50, 3.60), (0.0, 3.62)], 14, RED, 0.4)
    # the board with its number, on two sides
    for sz in (1, -1):
        p.box((0.92, 0.80, 0.04), (0, 2.62, sz * 0.62), None, PALE, 0.32)
        p.box((1.00, 0.06, 0.06), (0, 3.04, sz * 0.62), None, RED, 0.4); p.box((1.00, 0.06, 0.06), (0, 2.20, sz * 0.62), None, RED, 0.4)
        near.tube([(-0.4, 2.62, sz * 0.60), (-0.36, 2.62, sz * 0.36)], 0.02, 4, RED, 0.4); near.tube([(0.4, 2.62, sz * 0.60), (0.36, 2.62, sz * 0.36)], 0.02, 4, RED, 0.4)
    # a cage round the lamp
    for q in np.radians((0, 90, 180, 270)):
        near.tube([(0.30 * math.cos(q), 3.6, 0.30 * math.sin(q)), (0.30 * math.cos(q), 4.05, 0.30 * math.sin(q)), (0.0, 4.28, 0.0)], 0.018, 4, RED, 0.4, caps=False)
    turned(s.part("lamp", "lamp"), [(0.0, 3.62), (0.15, 3.63), (0.17, 3.80), (0.13, 3.98), (0.0, 4.04)], 10, (1, 0.8, 0.4), 0.5)
    rod(near, (0, 2.02, 0), (0, 3.55, 0), 0.03, 6, DARK, 0.4)
    rod(near, (-0.55, 2.00, 0), (0.55, 2.00, 0), 0.034, 6, DARK, 0.4)
    ladder(near, (0, 0.55, 1.02), (0, 1.7, 0.80), (0, 0.2, 1), 0.34, PALE, 0.5)
    k = s.group()
    k.spot("Bell", (0, 1.98, 0)); k.spot("Lamp", (0, 3.82, 0)); k.spot("Board1", (0, 2.62, 0.645), (0, 0, 1)); k.spot("Board2", (0, 2.62, -0.645), (0, 0, -1))
    k.spot("Work", (0, 1.30, 0.95), (0, 0, 1)); k.spot("Perch", (0.30, 3.62, 0.30)); k.spot("Hole", (0.95, 0.36, 1.12), (0.65, 0, 0.76))
    return s


def buoy_bell():
    s = Site("buoy_bell")
    turned(s.part("bell", "steel"), [(0.0, -0.12), (0.18, -0.16), (0.22, -0.48), (0.31, -0.68)][::-1], 18, (0.40, 0.29, 0.12), 0.3)
    turned(s.part("bell", "steel"), [(0.31, -0.68), (0.355, -0.70), (0.355, -0.66), (0.27, -0.50), (0.235, -0.34), (0.20, -0.14), (0.13, -0.07), (0.05, -0.05), (0.05, 0.02), (0.0, 0.03)], 18, BRASS, 0.16)
    return s


def clapper():
    s = Site("clapper")
    p = s.part("clapper", "steel")
    rod(p, (0, 0, 0), (0, -0.56, 0), 0.018, 6, DARK, 0.4)
    p.tube([(0, -0.52, 0), (0, -0.60, 0), (0, -0.70, 0), (0, -0.76, 0)], [0.03, 0.075, 0.075, 0.02], 10, DARK, 0.45)
    return s


# ================================================================ two more wrecks, for salvage

def skiff():
    """A wooden launch on the bottom, lying over on her side with a hole in her."""
    s = Site("skiff")
    g = s.group(turn("y", 35) @ turn("z", 33) @ turn("x", 4), (0, -10.55, 0))
    wood, hard, near = g.part("out", "wood"), g.solid(), g.part("near", "steel")
    fs = np.linspace(-3.3, 3.4, 15)
    ks = np.linspace(0, 1, 7)

    def side(sx, f, k, inset=0.0):
        b = max(1.12 * (1 - abs((f + 0.5) / 4.0) ** 2.6), 0.03) if f > -3.2 else 0.86
        sheer = 0.92 + 0.10 * ((f + 0.3) / 3) ** 2
        return np.array([sx * max(b * math.sin(k * math.pi / 2) ** 0.72 - inset, 0.0), inset + sheer * k ** 1.6, -f])

    def planks(k):
        return (0.20, 0.42, 0.55) if k > 0.55 else ((0.78, 0.74, 0.62) if k > 0.38 else (0.45, 0.17, 0.12))
    for sx in (1, -1):
        for inset, sgn in ((0.0, 1), (0.05, -1)):
            P = np.array([[side(sx, f, k, inset) for k in ks] for f in fs])
            mid = (P[:-1, :-1] + P[1:, 1:]) / 2
            hole = (sx < 0) & (np.abs(mid[..., 2] - 0.6) < 0.62) & (mid[..., 1] > 0.05) & (mid[..., 1] < 0.72)
            col = np.array([[planks(k) if sgn > 0 else (0.50, 0.42, 0.32) for k in ks] for _ in fs])
            wood.sheet(P, np.stack(np.meshgrid(fs, ks * 1.6, indexing="ij"), -1), col, 0.5, out=np.array([sx * sgn, -0.25 * sgn, 0.0]), gone=hole)
            if sgn > 0:
                hard.sheet(P, hole)
        wood.tube([side(sx, f, 1.0) + (0, 0.02, 0) for f in fs], 0.045, 5, (0.40, 0.30, 0.20), 0.4)
    P = np.array([[np.array([sx * 0.86 * math.sin(k * math.pi / 2) ** 0.72, 0.92 * k ** 1.6, 3.32]) for k in ks] for sx in (-1, 1)])
    wood.sheet(P, None, (0.20, 0.42, 0.55), 0.5, out=(0, 0, 1)); wood.sheet(P - (0, 0, 0.05), None, (0.5, 0.42, 0.32), 0.5, out=(0, 0, -1)); hard.sheet(P)
    for f in np.arange(-2.6, 2.7, 0.75):                    # ribs
        for sx in (1, -1):
            wood.tube([side(sx, f, k, 0.07) for k in (0.02, 0.3, 0.55, 0.8, 0.97)], 0.030, 4, (0.44, 0.35, 0.25), 0.4, caps=False)
    for f, y in ((-1.4, 0.56), (0.9, 0.58)):
        w = side(1, f, 0.72)[0]
        wood.box((2 * w, 0.05, 0.30), (0, y, -f), None, (0.52, 0.42, 0.30), 0.4); hard.box((2 * w, 0.06, 0.30), (0, y, -f))
    wood.box((1.45, 0.05, 0.95), (0, 0.92, -2.5), turn("x", -3), (0.55, 0.45, 0.32), 0.4); hard.box((1.45, 0.06, 0.95), (0, 0.92, -2.5))
    near.box((0.30, 0.34, 0.10), (0, 1.02, 3.36), None, DARK, 0.4)
    near.tube([(-0.9, 0.95, 0.4), (-1.35, 1.45, 0.1)], 0.02, 5, GREY, 0.4)
    g.done()
    k = s.group()
    k.spot("Goods", (2.3, -10.72, 3.9)); k.spot("Locker", (-1.9, -10.95, -3.4), (1, 0, 0))

    def sand(x, z):
        d = np.hypot(x * 0.8, z)
        return -11.02 + 0.55 * np.exp(-((d - 1.6) / 1.5) ** 2) + 0.20 * bumps(x, z, 41, (2.0, 6.0)) * smooth(7.5, 3.5, d) - 0.7 * smooth(4.6, 7.6, d)
    ground(s, sand, -7.2, 7.2, -7.2, 7.2, 0.72, "sand", floor=-11.05)
    # an oar and some boards that came loose
    for x, z, q, long in ((-2.6, 2.4, 70, 2.2), (3.0, -1.6, 15, 1.5), (3.5, -0.9, 40, 1.1)):
        s.part("out", "wood").box((0.16, 0.035, long), (x, -10.78, z), turn("y", q) @ turn("z", 6), (0.50, 0.42, 0.32), 0.5)
    return s


def box_lost():
    """A shipping container that went over the side, tipped up in the sand with one door hanging open."""
    s = Site("container")
    g = s.group(turn("y", -28) @ turn("x", -9) @ turn("z", 7), (0, -10.75, 0))
    p, q, hard = g.part("out", "steel"), g.part("inside", "steel"), g.solid()
    L, W, H = 6.0, 2.44, 2.55
    c, bk = (0.78, 0.36, 0.10), (0.40, 0.34, 0.28)

    def sheet(a, u, w, wide, high, deep=0.030, step=0.13):
        a = np.asarray(a, float); u, w = unit(u), unit(w); n = np.cross(u, w)
        xs = np.linspace(0, wide, int(wide / step) + 1)
        bent = [0, 1, 1, 0]
        for sgn, col, part in ((1, c, p), (-1, bk, q)):
            P = np.array([[a + u * x + n * (deep * bent[i % 4] + 0.012 * sgn) + w * y for y in np.linspace(0, high, 4)] for i, x in enumerate(xs)])
            part.sheet(P, np.stack(np.meshgrid(xs, np.linspace(0, high, 4), indexing="ij"), -1), col, 0.44, out=n * sgn)
        hard.box((wide, high, 0.07), a + u * wide / 2 + w * high / 2, np.stack([u, w, n], 1))
    x, z = W / 2, L / 2
    sheet((x, 0.12, z), (0, 0, -1), UP, L, H - 0.12); sheet((-x, 0.12, -z), (0, 0, 1), UP, L, H - 0.12)
    sheet((x, 0.12, -z), (-1, 0, 0), UP, W, H - 0.12); sheet((-x, H, z), (1, 0, 0), (0, 0, -1), W, L)
    q.box((W, 0.10, L), (0, 0.10, 0), None, (0.42, 0.33, 0.24), 0.5, 1.0); hard.box((W, 0.16, L), (0, 0.10, 0))
    for sx in (-1, 1):
        for y in (0.08, H):
            p.box((0.13, 0.15, L + 0.06), (sx * x, y, 0), None, c, 0.5, 1.5)
        for sz in (-1, 1):
            p.box((0.15, H, 0.15), (sx * x, H / 2 + 0.05, sz * z), None, c, 0.5, 1.5)
    for sz in (-1, 1):
        for y in (0.08, H):
            p.box((W, 0.15, 0.13), (0, y, sz * z), None, c, 0.5, 1.5)
    # one door shut, and the other is a mesh of its own on its hinge
    p.box((W / 2 - 0.10, H - 0.28, 0.06), (-W / 4 + 0.01, H / 2 + 0.03, z), None, c, 0.42); hard.box((W / 2 - 0.10, H - 0.28, 0.08), (-W / 4 + 0.01, H / 2 + 0.03, z))
    for dx in (-0.85, -0.45):
        p.tube([(dx, 0.22, z + 0.05), (dx, H - 0.18, z + 0.05)], 0.022, 5, GREY, 0.4)
        p.box((0.16, 0.05, 0.05), (dx + 0.07, 1.15, z + 0.07), None, GREY, 0.4)
    g.spot("Hinge", (x - 0.09, 0.16, z), (0, 0, 1)); g.spot("Inside", (0, 1.2, 0)); g.spot("Goods", (0.15, 0.62, 0.4)); g.spot("Heap", (0, 0.2, -1.6)); g.spot("DoorUse", (0.5, 1.2, z + 0.1), (0, 0, 1))
    wood = g.part("inside", "wood")
    for a, b0, d, w0, t0 in ((-0.6, 0.45, -2.2, 0.9, 5), (0.5, 0.45, -2.1, 0.8, -8), (-0.5, 1.15, -2.15, 0.75, 14), (0.55, 0.42, -0.9, 0.7, 24)):
        k = turn("y", t0) @ turn("z", 4)
        wood.box((w0, 0.60, 0.7), (a, b0, d), k, WOOD, 0.4)
        for e in (-0.24, 0.24):
            wood.box((w0 + 0.03, 0.09, 0.73), (a, b0 + e, d), k, (0.50, 0.40, 0.29), 0.4)
        hard.box((w0, 0.62, 0.7), (a, b0, d), k)
    signs = g.part("out", "signs")
    x0, y0, x1, y1 = SIGNS["arrow"]
    a = np.array([x + 0.05, 1.35, 0.9])
    signs.add([a, a + (0, 0, -0.75), a + (0, 0.75, -0.75), a + (0, 0.75, 0)], np.tile((1.0, 0, 0), (4, 1)), [[x0, y1], [x1, y1], [x1, y0], [x0, y0]], [[0, 1, 2], [0, 2, 3]], PALE, 0.3)
    g.done()
    s.group().spot("Locker", (3.4, -10.95, 2.2), (-1, 0, 0))

    def sand(x, z):
        a = math.radians(-28)
        u, w = x * math.cos(a) - z * math.sin(a), x * math.sin(a) + z * math.cos(a)
        d = np.hypot(np.maximum(np.abs(u) - 1.2, 0), np.maximum(np.abs(w) - 3.0, 0))
        inside = (np.abs(u) < 1.35) & (np.abs(w) < 3.6)
        h = -11.02 + 0.85 * np.exp(-((d - 0.4) / 1.3) ** 2) * smooth(2.8, -2.6, w) + 0.22 * bumps(x, z, 51, (2.0, 7.0)) * smooth(7.0, 3.0, d) - 0.7 * smooth(3.4, 6.2, d)
        return np.where(inside, np.minimum(h, -11.0), h)
    ground(s, sand, -9.6, 9.6, -9.6, 9.6, 0.80, "sand", floor=-11.05)
    return s


def box_door():
    s = Site("container_door")
    p = s.part("door", "steel")
    W, H = 1.10, 2.27
    p.box((W, H, 0.06), (-W / 2, H / 2, 0), None, (0.78, 0.36, 0.10), 0.42)
    for dx in (-0.85, -0.35):
        p.tube([(dx, 0.05, 0.05), (dx, H - 0.05, 0.05)], 0.022, 5, GREY, 0.4)
    p.tube([(-0.85, 1.02, 0.09), (-0.45, 1.02, 0.12)], 0.022, 5, GREY, 0.3)
    s.solid().box((W, H, 0.08), (-W / 2, H / 2, 0))
    return s


# ================================================================ things

def flight_box():
    """The thing out of the plane: a bright box with a handle. Its middle is at 0."""
    s = Site("flight_box")
    p = s.part("look", "steel")
    p.box((0.34, 0.24, 0.46), (0, 0, 0), None, ORANGE, 0.08)
    for z in (-0.17, 0.17):
        p.box((0.352, 0.252, 0.035), (0, 0, z), None, PALE, 0.05)
    p.tube(bend([(0, 0.12, -0.10), (0, 0.19, -0.10), (0, 0.19, 0.10), (0, 0.12, 0.10)], 0.04), 0.014, 6, BLACK, 0.05)
    p.tube([(0, 0, 0.23), (0, 0, 0.29)], 0.05, 10, GREY, 0.1)
    return s


def glass_crate():
    """The thing out of the container: a crate that floats, with a red mark on it."""
    s = Site("float_crate")
    p = s.part("look", "wood")
    p.box((0.50, 0.36, 0.66), (0, 0, 0), None, (0.72, 0.60, 0.44), 0.2)
    for z in (-0.29, 0.29):
        p.box((0.54, 0.40, 0.07), (0, 0, z), None, (0.60, 0.48, 0.34), 0.2)
    for y in (-0.165, 0.165):
        p.box((0.54, 0.07, 0.70), (0, y, 0), None, (0.60, 0.48, 0.34), 0.2, skip="+y-y")
    s2 = s.part("look", "steel")
    s2.box((0.24, 0.012, 0.075), (0, 0.186, 0), None, RED, 0.05); s2.box((0.075, 0.012, 0.24), (0, 0.186, 0), None, RED, 0.05)
    for sx in (-1, 1):
        s2.box((0.012, 0.22, 0.07), (sx * 0.256, 0, 0), None, RED, 0.05); s2.box((0.012, 0.07, 0.22), (sx * 0.256, 0, 0), None, RED, 0.05)
    return s


def tag():
    """A buoy with a flag that somebody left over a wreck. 0 is the water line."""
    s = Site("marker")
    p = s.part("out", "steel")
    turned(p, [(0.0, -0.34), (0.24, -0.22), (0.30, 0.0), (0.24, 0.20), (0.08, 0.28)], 12, ORANGE, 0.15, 60)
    rod(p, (0, -0.9, 0), (0, 2.6, 0), 0.022, 6, PALE, 0.2)
    p.tube([(0, -0.95, 0), (0, -0.75, 0)], 0.06, 6, DARK, 0.3)
    k = s.group()
    k.spot("Flag", (0.0, 2.15, 0.0)); k.spot("Net", (0.0, 0.42, 0.0))
    return s


def spanner():
    """An open spanner. The jaw is round 0, and the handle comes towards you along z."""
    s = Site("spanner")
    p = s.part("look", "steel")
    c = (0.60, 0.62, 0.62)
    half = [(0.030, -0.052), (0.058, -0.030), (0.062, 0.010), (0.040, 0.045), (0.020, 0.075), (0.017, 0.40), (0.024, 0.45), (0.0, 0.468)]
    pts = half + [(-x, z) for x, z in reversed(half[:-1])] + [(-0.021, -0.045), (-0.021, 0.012), (0.021, 0.012), (0.021, -0.045)]
    k = len(pts)
    faces = _ears(pts)
    for sgn in (1, -1):
        v = [np.array([x, 0.0095 * sgn, z]) for x, z in pts]
        a, b, d = (v[i] for i in faces[0])
        same = np.dot(np.cross(b - a, d - a), (0, sgn, 0)) > 0
        p.add(v, np.tile((0, sgn, 0), (k, 1)), pts, faces if same else faces[:, ::-1], c, 0.10)
    mid = np.array([0.0, 0.2])
    area = sum(pts[i][0] * pts[(i + 1) % k][1] - pts[(i + 1) % k][0] * pts[i][1] for i in range(k))
    for i in range(k):
        a, b = np.array(pts[i]), np.array(pts[(i + 1) % k])
        d = b - a
        nrm = unit((d[1], 0, -d[0])) * (1 if area > 0 else -1)
        q = [np.array([a[0], -0.0095, a[1]]), np.array([b[0], -0.0095, b[1]]), np.array([b[0], 0.0095, b[1]]), np.array([a[0], 0.0095, a[1]])]
        f = np.array([[0, 1, 2], [0, 2, 3]])
        if np.dot(np.cross(q[1] - q[0], q[2] - q[0]), nrm) < 0:
            f = f[:, ::-1]
        p.add(q, np.tile(nrm, (4, 1)), [(0, 0), (0.1, 0), (0.1, 0.02), (0, 0.02)], f, c, 0.12)
    return s


def _ears(pts):
    """Cuts a flat outline, which goes round one way, into triangles."""
    idx, out = list(range(len(pts))), []
    area = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))
    side = 1 if area > 0 else -1

    def cross(a, b, c):
        return ((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])) * side
    guard = 0
    while len(idx) > 3 and guard < 2000:
        guard += 1
        for n in range(len(idx)):
            i, j, k = idx[n - 1], idx[n], idx[(n + 1) % len(idx)]
            if cross(pts[i], pts[j], pts[k]) <= 1e-12:
                continue
            if any(cross(pts[i], pts[j], pts[m]) > -1e-12 and cross(pts[j], pts[k], pts[m]) > -1e-12 and cross(pts[k], pts[i], pts[m]) > -1e-12 for m in idx if m not in (i, j, k)):
                continue
            out.append((i, j, k)); idx.pop(n)
            break
        else:
            break
    out.append(tuple(idx[:3]))
    return np.array(out)


def bolt():
    s = Site("bolt")
    p = s.part("look", "steel")
    p.tube([(0, 0, -0.07), (0, 0, 0.0)], 0.011, 6, GREY, 0.1)
    p.tube([(0, 0, 0.0), (0, 0, 0.022)], 0.024, 6, (0.66, 0.60, 0.44), 0.08)
    return s


def bracket():
    """The part that has to be held in place while it is bolted: a plate with an ear at each end."""
    s = Site("bracket")
    p = s.part("look", "steel")
    p.box((0.46, 0.13, 0.035), (0, 0, 0), None, ORANGE, 0.18)
    p.box((0.13, 0.13, 0.09), (0, 0, 0.045), None, ORANGE, 0.18)
    for sx in (-1, 1):
        p.tube([(sx * 0.17, 0, -0.022), (sx * 0.17, 0, 0.024)], 0.036, 10, DARK, 0.15)
    return s


def clamp():
    """What stops a burst pipe: a collar in two halves."""
    s = Site("clamp")
    p = s.part("look", "steel")
    p.tube([(-0.075, 0, 0), (0.075, 0, 0)], 0.108, 12, BLUE, 0.1)
    for sx in (-0.045, 0.045):
        p.box((0.030, 0.05, 0.30), (sx, 0, 0), None, GREY, 0.1)
    return s


def sketch_block():
    """A drawing block with a wooden back and a clip. The paper is a mesh of its own. It lies in the plane of x and y and faces +z."""
    s = Site("sketch_block")
    p = s.part("look", "wood")
    p.box((0.38, 0.29, 0.012), (0, 0, -0.008), None, (0.60, 0.45, 0.30), 0.1)
    q = s.part("look", "steel")
    q.box((0.12, 0.030, 0.012), (0, 0.137, 0.006), None, GREY, 0.05)
    q.tube([(-0.045, 0.152, 0.004), (-0.045, 0.166, 0.004), (0.045, 0.166, 0.004), (0.045, 0.152, 0.004)], 0.004, 5, GREY, 0.05)
    a = s.part("paper", "paper")
    w, h = 0.352, 0.264
    a.add([(-w / 2, -h / 2 - 0.006, 0.0), (w / 2, -h / 2 - 0.006, 0.0), (w / 2, h / 2 - 0.006, 0.0), (-w / 2, h / 2 - 0.006, 0.0)], np.tile((0.0, 0, 1), (4, 1)), [[0, 1], [1, 1], [1, 0], [0, 0]], [[0, 1, 2], [0, 2, 3]], (1, 1, 1), 0.0)
    return s


def pencil():
    s = Site("pencil")
    p = s.part("look", "steel")
    p.tube([(0, 0, -0.075), (0, 0, -0.060), (0, 0, 0.085)], [0.0008, 0.0045, 0.0045], 6, (0.88, 0.56, 0.10), 0.0)
    p.tube([(0, 0, 0.085), (0, 0, 0.098)], 0.0048, 6, (0.75, 0.35, 0.32), 0.0)
    return s


def tin():
    """A keeper's tin with a lid."""
    s = Site("tin")
    p = s.part("look", "steel")
    p.box((0.30, 0.13, 0.20), (0, 0.065, 0), None, (0.16, 0.30, 0.22), 0.25)
    p.box((0.312, 0.035, 0.212), (0, 0.142, 0), None, (0.70, 0.52, 0.20), 0.2)
    return s


def sea_chest():
    s = Site("sea_chest")
    p, q = s.part("look", "wood"), s.part("look", "steel")
    p.box((0.86, 0.40, 0.48), (0, 0.20, 0), None, (0.44, 0.33, 0.24), 0.3)
    p.box((0.90, 0.09, 0.52), (0, 0.44, 0), None, (0.52, 0.40, 0.28), 0.3)
    for x in (-0.32, 0.32):
        q.box((0.05, 0.50, 0.535), (x, 0.245, 0), None, DARK, 0.5)
    q.box((0.12, 0.12, 0.03), (0, 0.36, 0.255), None, BRASS, 0.2)
    return s


def kit_box():
    """A small box of tools or stores, to find things in."""
    s = Site("kit_box")
    p = s.part("look", "steel")
    p.box((0.52, 0.26, 0.30), (0, 0.13, 0), None, (0.62, 0.17, 0.12), 0.3)
    p.box((0.54, 0.05, 0.32), (0, 0.275, 0), None, (0.70, 0.22, 0.15), 0.25)
    p.tube([(-0.09, 0.30, 0), (-0.09, 0.35, 0), (0.09, 0.35, 0), (0.09, 0.30, 0)], 0.012, 5, DARK, 0.3)
    for x in (-0.16, 0.16):
        p.box((0.05, 0.08, 0.02), (x, 0.24, 0.165), None, GREY, 0.2)
    return s


# Where each word is in site_signs.webp, as made by make_site_textures.py: left, top, right, bottom
SIGNS = {"1": (0.0, 0.0, 0.125, 0.5), "2": (0.125, 0.0, 0.25, 0.5), "3": (0.25, 0.0, 0.375, 0.5), "4": (0.375, 0.0, 0.5, 0.5), "5": (0.5, 0.0, 0.625, 0.5), "seven": (0.625, 0.0, 0.75, 0.5), "arrow": (0.75, 0.0, 1.0, 0.5),
         "plane": (0.0, 0.5, 0.5, 0.75), "pump": (0.5, 0.5, 1.0, 0.75), "light": (0.0, 0.75, 0.5, 1.0), "warn": (0.5, 0.75, 1.0, 1.0)}


if __name__ == "__main__":
    out, models, blender, *more = sys.argv[1:]
    import site_rock
    if "arch" in more or not os.path.exists(os.path.join(out, "arch.npz")):
        site_rock.carve(os.path.join(out, "arch.npz"), blender)
    every = [light(), lens(), mast(), plane(), pump(), valve("wheel_red", RED), valve("wheel_blue", BLUE), valve("wheel_yellow", YELLOW), handle(), buoy(), buoy_bell(), clapper(), skiff(), box_lost(), box_door(),
             flight_box(), glass_crate(), tag(), spanner(), bolt(), bracket(), clamp(), sketch_block(), pencil(), tin(), sea_chest(), kit_box(), site_rock.arch(os.path.join(out, "arch.npz")), site_rock.sandbar(), site_rock.ribs()]
    save(every, os.path.join(out, "sites.bin"), 0 if "quick" in more else 22)
