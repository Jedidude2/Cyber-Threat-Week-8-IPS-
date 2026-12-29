"""Build what you show your finds in: the fish tank, the trophy cabinet, and the gate and the board of the pond.

Usage:  python make_home_trophies.py <models folder> [name ...]
A tank is one floor piece wide and carries on into the next one, so its ends are parts of their own.
"""
import math
import os
import random
import sys
import numpy as np
import island
from meshkit import Mesh, rot
from make_things import boards, lash, pole, ring
from make_trophies import coin_on

IRON = (1, 1, 1)
W = 0.75                                  # half as wide as a floor piece
BACK, FRONT = -0.73, 0.07                 # the tank, from back to front
STAND, TOP = 0.46, 1.36
MID = (BACK + FRONT) / 2


def flat_board(length, width, thick, at, up=0, turn=0):
    """A board along x. "up" stands it on its edge."""
    return (length, width, thick, rot("y", turn) @ rot("x", up), at)


# ---------------------------------------------------------------- the tank

def tank_stand():
    m, rng = Mesh(), random.Random(3)
    items = [flat_board(1.5, 0.26, 0.035, (0, STAND - 0.018, z)) for z in (BACK + 0.13, MID, FRONT - 0.13)]
    for i, y in enumerate((0.105, 0.245, 0.375)):
        items.append(flat_board(1.5, 0.128, 0.026, (0, y, FRONT - 0.035), 90))
        items.append(flat_board(1.5, 0.128, 0.026, (0, y, BACK + 0.02), 90))
    for i in range(6):                    # the back of the glass is boarded up
        items.append(flat_board(1.5, 0.146, 0.022, (0, STAND + 0.076 + i * 0.150, BACK - 0.004), 90))
    for x in (-0.38, 0.38):
        items.append((0.44, 0.07, 0.03, rot("z", 90), (x, 0.23, FRONT - 0.012)))
    boards(m, items, rng)
    return m, 30


def tank_frame():
    m = Mesh()
    for y, thick in ((STAND + 0.012, 0.045), (TOP, 0.036)):
        m.box((1.5, thick, 0.030), (0, y, FRONT), uv=0.8)
    m.box((1.5, 0.036, 0.030), (0, TOP, BACK + 0.02), uv=0.8)
    for x in (-0.375, 0.375):             # two bars across the top hold it together
        m.box((0.030, 0.022, FRONT - BACK - 0.02), (x, TOP + 0.004, MID), uv=0.8)
    # the lamp
    m.box((0.86, 0.030, 0.150), (0, TOP + 0.060, MID - 0.10), uv=0.8)
    m.box((0.86, 0.050, 0.014), (0, TOP + 0.040, MID - 0.10 + 0.075), rot("x", 14), uv=0.8)
    m.box((0.86, 0.050, 0.014), (0, TOP + 0.040, MID - 0.10 - 0.075), rot("x", -14), uv=0.8)
    for x in (-0.30, 0.30):
        m.box((0.022, 0.060, 0.022), (x, TOP + 0.030, MID - 0.10), uv=0.8)
    return m, 30


def tank_lamp():
    m = Mesh()
    m.box((0.80, 0.012, 0.075), (0, TOP + 0.040, MID - 0.10))
    return m, 30


def tank_end():
    """The right end. Turned half way round it is the left one, because its middle is at z = 0."""
    m = Mesh()
    deep = FRONT - BACK
    for z in (-deep / 2 + 0.012, deep / 2):
        m.box((0.036, TOP - STAND + 0.05, 0.036), (W - 0.018, (TOP + STAND) / 2, z), uv=0.8)
    for y, thick in ((STAND + 0.012, 0.045), (TOP, 0.036)):
        m.box((0.030, thick, deep), (W - 0.016, y, 0), uv=0.8)
    return m, 30


def tank_end_wood():
    m, rng = Mesh(), random.Random(9)
    deep = FRONT - BACK
    boards(m, [flat_board(deep - 0.03, 0.128, 0.026, (W - 0.014, y, 0), 90, 90) for y in (0.105, 0.245, 0.375)], rng)
    return m, 30


def tank_back():
    """What you see behind the fish: deep blue water, lighter at the top."""
    m = Mesh()
    rows = 6
    for i in range(rows):
        a, b = i / rows, (i + 1) / rows
        y0, y1 = STAND + 0.02 + a * (TOP - STAND - 0.04), STAND + 0.02 + b * (TOP - STAND - 0.04)
        shade = [tuple(np.array((0.030, 0.150, 0.215)) * (1 - k) + np.array((0.115, 0.420, 0.450)) * k) for k in (a, b)]
        z = BACK + 0.014
        m.add([(-W, y0, z), (W, y0, z), (W, y1, z), (-W, y1, z)], [(0, 1, 2, 3)], [((0, a), (1.5, a), (1.5, b), (0, b))], [shade[0], shade[0], shade[1], shade[1]])
    return m, 30


def sand_height(x, z):
    k = 2 * math.pi / 1.5                 # the same at both ends, so that tanks join
    return STAND + 0.105 + 0.030 * math.sin(k * x + 1.0) + 0.018 * math.sin(2 * k * x + z * 6) + 0.05 * (FRONT - z) / (FRONT - BACK)


def tank_sand():
    m = Mesh()
    nx, nz = 20, 9
    z0, z1 = BACK + 0.016, FRONT - 0.018
    at = lambda i, j: (-W + 1.5 * i / nx, z0 + (z1 - z0) * j / nz)
    verts = [(at(i, j)[0], sand_height(*at(i, j)), at(i, j)[1]) for j in range(nz + 1) for i in range(nx + 1)]
    faces = [(j * (nx + 1) + i, (j + 1) * (nx + 1) + i, (j + 1) * (nx + 1) + i + 1, j * (nx + 1) + i + 1) for j in range(nz) for i in range(nx)]
    m.add(verts, faces, [tuple((verts[k][0] * 1.4, verts[k][2] * 1.4) for k in f) for f in faces])
    for i in range(nx):                   # and what you see of it through the front
        x, y = at(i, nz)[0], at(i + 1, nz)[0]
        a, b = sand_height(x, z1), sand_height(y, z1)
        m.add([(x, STAND, z1), (y, STAND, z1), (y, b, z1), (x, a, z1)], [(0, 1, 2, 3)], [((x * 1.4, 0), (y * 1.4, 0), (y * 1.4, b), (x * 1.4, a))], (0.82, 0.80, 0.78))
    return m, 40


def tank_side(x, facing):
    """The sand as you see it through an end of the tank."""
    m = Mesh()
    z0, z1, n = BACK + 0.016, FRONT - 0.018, 9
    for i in range(n):
        a, b = z0 + (z1 - z0) * i / n, z0 + (z1 - z0) * (i + 1) / n
        ring4 = [(x, STAND, a), (x, STAND, b), (x, sand_height(x, b), b), (x, sand_height(x, a), a)]
        uv = [(a * 1.4, 0), (b * 1.4, 0), (b * 1.4, 0.2), (a * 1.4, 0.2)]
        m.add(ring4, [(3, 2, 1, 0) if facing > 0 else (0, 1, 2, 3)], [tuple(uv[k] for k in ((3, 2, 1, 0) if facing > 0 else (0, 1, 2, 3)))], (0.82, 0.80, 0.78))
    return m, 40


def tank_side_right():
    return tank_side(W - 0.020, 1)


def tank_side_left():
    return tank_side(-W + 0.020, -1)


# ---------------------------------------------------------------- the cabinet

CW, CB, CF = 0.67, -0.735, -0.275         # half its width, its back and its front
SHELVES = (0.36, 0.955, 1.255)
CARDS = (1.50, 1.90)
TALL = 1.95


def cabinet_wood():
    m, rng = Mesh(), random.Random(21)
    deep = CF - CB
    mid = (CF + CB) / 2
    items = []
    for x in (-CW + 0.016, CW - 0.016):
        for z in (CB + deep * 0.25, CB + deep * 0.75):
            items.append((TALL, deep / 2 - 0.004, 0.032, rot("z", 90) @ rot("x", 90), (x, TALL / 2, z)))
    for i in range(8):
        items.append((TALL - 0.05, 0.158, 0.018, rot("z", 90), (-CW + 0.032 + 0.0855 + i * 0.1645, TALL / 2, CB + 0.012)))
    for y in SHELVES:
        items += [flat_board(CW * 2 - 0.06, deep / 2 - 0.012, 0.028, (0, y - 0.014, CB + 0.018 + deep * k)) for k in (0.25, 0.73)]
    items += [flat_board(CW * 2 - 0.06, deep / 2 - 0.012, 0.026, (0, CARDS[0] - 0.018, CB + 0.018 + deep * k)) for k in (0.25, 0.73)]
    items += [flat_board(CW * 2 - 0.06, 0.155, 0.028, (0, 0.095, CF - 0.026), 90), flat_board(CW * 2 - 0.06, 0.155, 0.028, (0, 0.258, CF - 0.026), 90)]
    items += [flat_board(CW * 2 + 0.10, deep + 0.055, 0.036, (0, TALL + 0.018, mid + 0.012)), flat_board(CW * 2 + 0.03, 0.115, 0.030, (0, TALL - 0.055, CF + 0.002), 90),
              flat_board(CW * 2 + 0.05, 0.050, 0.040, (0, 0.025, CF + 0.004), 90)]
    # the slope that the cards are pinned to
    lean = math.degrees(math.atan2(0.10, CARDS[1] - CARDS[0]))
    for k in range(3):
        y = CARDS[0] + 0.065 + k * 0.130
        items.append((CW * 2 - 0.07, 0.128, 0.016, rot("x", 90 - lean), (0, y, CF - 0.150 - 0.10 * (y - CARDS[0]) / (CARDS[1] - CARDS[0]))))
    boards(m, items, rng)
    return m, 30


def cabinet_iron():
    m = Mesh()
    for x in (-0.30, 0.30):               # drawer pulls
        m.tube([(x - 0.05, 0.262, CF - 0.012), (x - 0.045, 0.255, CF + 0.022), (x + 0.045, 0.255, CF + 0.022), (x + 0.05, 0.262, CF - 0.012)], 0.0075, 6)
    m.box((0.70, 0.018, 0.035), (0, TALL - 0.095, CF - 0.075), uv=0.8)
    return m, 40


def cabinet_lamp():
    m = Mesh()
    m.box((0.64, 0.008, 0.024), (0, TALL - 0.106, CF - 0.075))
    return m, 30


def cabinet_door():
    """The left one. Its hinge is at the origin and it hangs to +x. The other is the same one turned over."""
    m, rng = Mesh(), random.Random(33)
    wide, low, high = CW - 0.004, SHELVES[0] - 0.012, TALL - 0.115
    tall = high - low
    rail = 0.052
    items = [(tall, rail, 0.026, rot("z", 90), (rail / 2, (low + high) / 2, 0)), (tall, rail, 0.026, rot("z", 90), (wide - rail / 2, (low + high) / 2, 0)),
             flat_board(wide - rail * 2, rail, 0.024, (wide / 2, low + rail / 2, 0), 90), flat_board(wide - rail * 2, rail, 0.024, (wide / 2, high - rail / 2, 0), 90),
             flat_board(wide - rail * 2, 0.030, 0.020, (wide / 2, CARDS[0] - 0.018, 0), 90)]
    boards(m, items, rng)
    return m, 30


def cabinet_knob():
    m = Mesh()
    m.tube([(CW - 0.030, 1.06, 0.008), (CW - 0.030, 1.06, 0.030), (CW - 0.030, 1.06, 0.040)], [0.006, 0.006, 0.013], 8)
    return m, 60


def cabinet_plate():
    m = Mesh()
    m.box((0.50, 0.082, 0.010), (0, 0, 0), uv=2.0)
    for x in (-0.235, 0.235):
        coin_on(m, (x, 0, 0.007), 90, 0, 0.007, 8, plain=True)
    return m, 30


def bowl():
    """A small wooden dish for coins and teeth. The middle of its foot is at the origin."""
    m = Mesh()
    rings, us = [], []
    for i, (r, y) in enumerate(((0.030, 0.0), (0.050, 0.010), (0.066, 0.034), (0.068, 0.036), (0.060, 0.034), (0.044, 0.014), (0.0, 0.010))):
        rings.append([np.array([r * math.cos(a), y, r * math.sin(a)]) for a in (2 * math.pi * k / 14 for k in range(14))])
        us.append(i * 0.05)
    m.loft(rings, us, [0.42 * k / 14 for k in range(15)], caps=False)
    return m, 50


# ---------------------------------------------------------------- the pond. Everything is measured from the middle of the home island

ONE, OTHER = np.array([21.75, 25.18]), np.array([15.35, 28.88])         # the two banks
ALONG = (OTHER - ONE) / np.linalg.norm(OTHER - ONE)
LONG = float(np.linalg.norm(OTHER - ONE))
DOOR = (LONG * 0.36, LONG * 0.62)          # where the part that lifts is
RAIL = 0.62                                # its top, above the water


def on_line(s):
    p = ONE + ALONG * s
    return p, float(island.height(p[0], p[1]))


def posts():
    left = np.linspace(0, DOOR[0], 4)[:-1]
    right = np.linspace(DOOR[1], LONG, 5)[1:]
    return list(left) + list(DOOR) + list(right)


def pond_fence():
    m, rng = Mesh(), random.Random(8)
    for s in posts():
        p, h = on_line(s)
        tall = 2.02 if s in DOOR else RAIL + rng.uniform(0.06, 0.20)
        lean = np.array([rng.uniform(-0.03, 0.03), 0, rng.uniform(-0.03, 0.03)])
        pole(m, [(p[0], h - 0.5, p[1]), (p[0] + lean[0], (h + tall) / 2, p[1] + lean[2]), (p[0], tall, p[1])], [0.062, 0.058, 0.050] if s in DOOR else [0.052, 0.047, 0.040], 8)
    for a, b in ((0, DOOR[0]), (DOOR[1], LONG)):
        for y in (RAIL - 0.07,):
            pa, ha = on_line(a)
            pb, hb = on_line(b)
            pole(m, [(pa[0], y, pa[1]), ((pa[0] + pb[0]) / 2, y - 0.02, (pa[1] + pb[1]) / 2), (pb[0], y, pb[1])], 0.034, 7)
    a, b = on_line(DOOR[0] - 0.22)[0], on_line(DOOR[1] + 0.22)[0]
    pole(m, [(a[0], 1.93, a[1]), (b[0], 1.93, b[1])], 0.044, 8)
    # the post on the bank that the rope is made fast to
    c = on_line(LONG)[0] + ALONG * 0.9
    h = float(island.height(c[0], c[1]))
    pole(m, [(c[0], h - 0.5, c[1]), (c[0], h + 1.02, c[1])], [0.058, 0.050], 8)
    return m, 40


def pond_rope():
    m = Mesh()
    for s in posts():
        p, h = on_line(s)
        side = np.array([ALONG[0], 0, ALONG[1]])
        if s in DOOR:
            lash(m, (p[0], 1.90, p[1]), (0, 1, 0), 0.054, 4, 0.010)
        lash(m, (p[0], RAIL - 0.07, p[1]), (0, 1, 0), 0.052, 4, 0.009)
    # up from the gate, over the beam, and down to the post on the bank
    mid = on_line(sum(DOOR) / 2)[0]
    c = on_line(LONG)[0] + ALONG * 0.9
    h = float(island.height(c[0], c[1]))
    top = on_line(DOOR[1] + 0.12)[0]
    m.tube([(mid[0], 1.985, mid[1]), ((mid[0] + top[0]) / 2, 1.99, (mid[1] + top[1]) / 2), (top[0], 1.96, top[1]),
            ((top[0] + c[0]) / 2, 1.32, (top[1] + c[1]) / 2), (c[0], h + 0.80, c[1])], 0.011, 5, 6.0)
    lash(m, (c[0], h + 0.78, c[1]), (0, 1, 0), 0.052, 6, 0.011)
    return m, 60


def net_panel(m, s0, s1, top, low=None):
    """Netting from one place on the line to another, down to the bottom."""
    n = max(int((s1 - s0) / 0.4), 1)
    for i in range(n):
        a, b = s0 + (s1 - s0) * i / n, s0 + (s1 - s0) * (i + 1) / n
        (pa, ha), (pb, hb) = on_line(a), on_line(b)
        ya, yb = (min(ha, top) - 0.05, min(hb, top) - 0.05) if low is None else (low, low)
        m.add([(pa[0], ya, pa[1]), (pb[0], yb, pb[1]), (pb[0], top, pb[1]), (pa[0], top, pa[1])], [(0, 1, 2, 3)], [((a, ya), (b, yb), (b, top), (a, top))])


def pond_net():
    m = Mesh()
    net_panel(m, 0, DOOR[0], RAIL - 0.07)
    net_panel(m, DOOR[1], LONG, RAIL - 0.07)
    return m, 30


LOW = min(on_line(s)[1] for s in np.linspace(DOOR[0], DOOR[1], 9)) - 0.03


def pond_gate():
    """The part that lifts."""
    m = Mesh()
    a, b = on_line(DOOR[0] + 0.10)[0], on_line(DOOR[1] - 0.10)[0]
    for y in (LOW + 0.05, 0.42):
        pole(m, [(a[0], y, a[1]), (b[0], y, b[1])], 0.032, 7)
    for p in (a, b, (a + b) / 2):
        pole(m, [(p[0], LOW, p[1]), (p[0], 0.50, p[1])], 0.032, 7)
    return m, 40


def pond_gate_net():
    m = Mesh()
    net_panel(m, DOOR[0] + 0.10, DOOR[1] - 0.10, 0.42, LOW + 0.05)
    return m, 30


def pond_mark():
    """Two stakes with a rope between them, where the gate would go."""
    m = Mesh()
    for s in (0.15, LONG - 0.15):
        p, h = on_line(s)
        pole(m, [(p[0], h - 0.4, p[1]), (p[0], h + 1.05, p[1])], [0.040, 0.032], 7)
    return m, 40


def pond_mark_rope():
    m = Mesh()
    (a, ha), (b, hb) = on_line(0.15), on_line(LONG - 0.15)
    points = []
    for i in range(13):
        k = i / 12
        p = a + (b - a) * k
        points.append((p[0], (ha + (hb - ha) * k) + 0.96 - 0.55 * 4 * k * (1 - k), p[1]))
    m.tube(points, 0.010, 5, 6.0)
    for i in range(1, 12, 2):             # and strips of cloth on it
        p = np.array(points[i])
        side = np.array([ALONG[0], 0, ALONG[1]])
        m.add([p - side * 0.03, p + side * 0.03, p + side * 0.02 + (0, -0.22, 0), p - side * 0.025 + (0, -0.20, 0)], [(0, 1, 2, 3), (3, 2, 1, 0)], [((0, 0), (0.06, 0), (0.06, 0.2), (0, 0.2))] * 2, (0.9, 0.3, 0.2))
    for q in (points[0], points[-1]):
        lash(m, q, (0, 1, 0), 0.036, 4, 0.009)
    return m, 60


def pond_board():
    """Stands on the bank with its front towards +z. The middle of its foot is at the origin."""
    m, rng = Mesh(), random.Random(14)
    for x in (-1.16, 1.16):
        pole(m, [(x, -0.5, -0.035), (x, 1.52, -0.035)], [0.050, 0.042], 8)
    boards(m, [flat_board(2.52, 0.206, 0.026, (0, 0.58 + i * 0.212, 0.018), 90) for i in range(4)], rng)
    boards(m, [(2.66, 0.20, 0.028, rot("x", 28), (0, 1.50, 0.0))], rng)
    return m, 30


def pond_plate():
    """One of the twelve little boards on it."""
    m, rng = Mesh(), random.Random(2)
    boards(m, [flat_board(0.365, 0.340, 0.014, (0, 0, 0), 90)], rng)
    return m, 30


THINGS = {f.__name__: f for f in (
    tank_stand, tank_frame, tank_lamp, tank_end, tank_end_wood, tank_back, tank_sand, tank_side_right, tank_side_left, cabinet_wood, cabinet_iron, cabinet_lamp, cabinet_door, cabinet_knob, cabinet_plate, bowl,
    pond_fence, pond_rope, pond_net, pond_gate, pond_gate_net, pond_mark, pond_mark_rope, pond_board, pond_plate)}

if __name__ == "__main__":
    models, *names = sys.argv[1:]
    for name in THINGS:
        if not names or name in names:
            mesh, smooth_at = THINGS[name]()
            path = os.path.join(models, name + ".obj")
            print("%s: %d tris, %d KB" % (name, mesh.save(path, smooth_at), os.path.getsize(path) // 1024))
    print("the bank by the post:", [round(float(v), 2) for v in on_line(LONG)[0] + ALONG * 0.9], "door from %.2f to %.2f, low %.2f, long %.2f" % (*DOOR, LOW, LONG))
