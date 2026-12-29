"""Everything aboard the wreck that moves or can be used: lockers and boxes, the generator, the three breaks, the bridge door.

A part that moves is called "move_<name>" and turns about s.hinges[name]. A part called "loose_<name>" has a frame of its own and is carried about.
"""
import math
import numpy as np
from wreck_kit import Part, at, bend, ring, turn, unit
from wreck_hull import DECK, POOP
from wreck_ship import B_TOP, CREAM, DARK, FWD, GREEN, HOUSE, LINE, STAR, STEEL, TANK, UP, YELLOW

CABLE = np.array([0.98, 0.74, 0.06])
BRASS = np.array([0.72, 0.50, 0.16])
VALVE = np.array([0.72, 0.13, 0.08])
CLOTH = np.array([0.52, 0.50, 0.42])
BLACK = np.array([0.05, 0.05, 0.055])


class Gear:
    def __init__(self, s, w):
        self.s, self.w = s, w
        s.hinges = {}

    def moving(self, name, hinge, turned=0.0, paint="steel"):
        """A part that turns about a point aboard. What you add is measured from there."""
        self.s.hinges[name] = dict(at=[float(v) for v in hinge], turn=float(turned))
        return _Placed(self.s.part("move_" + name, paint), np.asarray(hinge, float), turn("y", turned))


class _Placed:
    """Adds shapes to a part as if it stood somewhere else."""

    def __init__(self, part, move, m):
        self.part, self.move, self.m = part, move, m

    def __getattr__(self, name):
        def add(*a, **k):
            q = Part()
            getattr(q, name)(*a, **k)
            self.part.merge(q, self.m, self.move)
            return self
        return add


def fill(s, w):
    g = Gear(s, w)
    lockers(s, g)
    boxes(s, g)
    generator(s, g, w)
    junction(s, g)
    breaker(s, g)
    fuses(s, g)
    door(s, g)
    small_things(s, g)
    marks(s)


def where_of(name):
    return {"LootLocker5": "lobby", "LootLocker6": "lobby", "LootLocker7": "bridge", "LootLocker8": "engine", "LootDesk": "lobby", "LootTools": "engine", "LootBench": "crew",
            "LootCrate4": "bow_in"}.get(name, "hold" if name.startswith("LootCrate") else "crew")


def lockers(s, g):
    """Tall steel lockers. The door is on the side that faces the room."""
    w, h, d, t = 0.50, 1.78, 0.42, 0.018
    for i, name in enumerate([k for k in list(s.spots) if k.startswith("LootLocker")]):
        q = s.spots[name]
        o, m = np.array(q["at"]), turn("y", q["turn"])
        where = where_of(name)
        colour = [GREEN * 1.05, STEEL * 1.1, CREAM * 0.9, GREEN * 0.9][i % 4]
        body = _Placed(s.part(where), o, m)
        body.box((w, h, t), (0, h / 2, d / 2), color=colour, age=0.36, cell=0.9)
        for k in (-1, 1):
            body.box((t, h, d), (k * (w - t) / 2, h / 2, 0), color=colour, age=0.36, cell=0.9)
        for y in (0.06, 1.22, h - t / 2):
            body.box((w, t, d), (0, y, 0), color=colour * 0.85, age=0.42, cell=9)
        s.solid("stern").box((w, h, d), o + m @ np.array([0, h / 2, 0]), m)
        leaf = g.moving(name, o + m @ np.array([-w / 2 + 0.01, 0, -d / 2]), q["turn"])
        leaf.box((w - 0.02, h - 0.09, 0.02), (w / 2 - 0.01, h / 2 + 0.02, -0.012), color=colour * 1.08, age=0.34, cell=0.6)
        for y in (1.50, 1.44, 1.38, 0.34, 0.28):
            leaf.box((w * 0.5, 0.022, 0.012), (w / 2 - 0.01, y, -0.026), color=BLACK, age=0.0, cell=9)
        leaf.box((0.028, 0.15, 0.03), (w - 0.07, 0.95, -0.036), color=BRASS, age=0.2, cell=9)
        q["mid"] = [float(v) for v in o + m @ np.array([0, h / 2, -0.03])]
        q["size"] = [w, h, d + 0.08]


def boxes(s, g):
    """Low boxes with a lid."""
    w, h, d, t = 0.92, 0.50, 0.56, 0.03
    wood = np.array([0.50, 0.29, 0.15])
    for i, name in enumerate([k for k in list(s.spots) if k.startswith("Loot") and not k.startswith("LootLocker")]):
        q = s.spots[name]
        o, m = np.array(q["at"]), turn("y", q["turn"])
        where = where_of(name)
        colour = [GREEN * 0.8, wood, VALVE * 0.7, wood * 0.9, YELLOW * 0.8][i % 5]
        body = _Placed(s.part(where), o, m)
        for k in (-1, 1):
            body.box((w, h, t), (0, h / 2, k * (d - t) / 2), color=colour, age=0.24, cell=0.9)
            body.box((t, h, d), (k * (w - t) / 2, h / 2, 0), color=colour, age=0.24, cell=0.9)
            for e in (-1, 1):
                body.box((0.05, h + 0.004, 0.05), (k * (w - 0.04) / 2, h / 2, e * (d - 0.04) / 2), color=DARK * 1.5, age=0.45, cell=9)
        body.box((w - 0.02, 0.02, d - 0.02), (0, 0.05, 0), color=colour * 0.6, age=0.3, cell=9)
        s.solid("bow" if where == "bow_in" else "stern").box((w, h, d), o + m @ np.array([0, h / 2, 0]), m)
        lid = g.moving(name, o + m @ np.array([0, h, d / 2]), q["turn"])
        lid.box((w + 0.02, 0.05, d + 0.02), (0, 0.025, -d / 2), color=colour * 1.1, age=0.24, cell=0.9)
        for k in (-0.3, 0.3):
            lid.box((0.05, 0.062, d + 0.03), (k, 0.026, -d / 2), color=DARK * 1.5, age=0.4, cell=9)
        lid.box((0.12, 0.09, 0.03), (0, -0.02, -d - 0.012), color=BRASS, age=0.2, cell=9)
        q["mid"] = [float(v) for v in o + m @ np.array([0, h / 2 + 0.03, -0.02])]
        q["size"] = [w + 0.04, h + 0.08, d + 0.08]


def generator(s, g, w):
    """The emergency generator, and the handle on its cord. It faces the doorway of its shed."""
    s.hinges["Generator"] = dict(at=[2.95, POOP + 0.02, -1.95], turn=0.0)
    w.thing("move_Generator", "generator", 2.95, POOP + 0.02, 1.95, -90, 1.15, solid=False)
    s.solid("stern").box((0.95, 0.80, 0.75), at(2.95, POOP + 0.42, 1.95))
    c = g.moving("Cord", at(2.55, POOP + 0.52, 2.36))
    c.tube([(-0.075, 0, -0.03), (0.075, 0, -0.03)], 0.019, 6, VALVE, 0.0)
    c.tube([(0, 0, -0.03), (0, 0, 0.55)], 0.006, 4, BLACK, 0.0, caps=False)
    s.spots["Generator"].update(mid=[2.85, POOP + 0.55, -2.15], size=[1.15, 1.0, 1.0])


def junction(s, g):
    """The first break: a socket in the corridor, and the end the next stretch has lost."""
    q = np.array(s.spots["Junction"]["at"])
    p = s.part("crew")
    p.box((0.12, 0.46, 0.40), q + np.array([-0.02, 0, 0]), color=CABLE * 0.9, age=0.16, cell=0.5)
    m = turn("z", 90)   # the lathe's axis points to port
    p.lathe([(0.0, 0.02), (0.075, 0.02), (0.085, 0.07), (0.105, 0.07), (0.11, 0.0)], 14, m, q + np.array([-0.08, -0.03, 0]), DARK * 1.6, 0.15, 25)
    for a in (0.5, 2.6, 4.7):
        p.box((0.05, 0.016, 0.016), q + np.array([-0.115, -0.03 + 0.042 * math.sin(a), 0.042 * math.cos(a)]), color=BRASS, age=0.0, cell=9)
    p.box((0.02, 0.05, 0.30), q + np.array([-0.085, 0.17, 0]), color=BLACK, age=0.0, cell=9)
    # where the lead comes out of the wall
    k = np.array(s.spots["PlugHook"]["at"])
    p.box((0.10, 0.16, 0.16), k, color=CABLE * 0.9, age=0.2, cell=9)
    s.spots["Junction"].update(mid=[float(v) for v in q + np.array([-0.10, 0, 0])], size=[0.30, 0.62, 0.62])
    # the plug itself, along z with its pins to the front, once to carry about and once pushed home
    plug_shape(s.part("loose_plug"))
    home = g.moving("PlugIn", q + np.array([-0.17, -0.03, 0]))
    one = Part()
    plug_shape(one)
    home.part.merge(one, turn("y", -90), home.move)
    a, b = np.array([-0.12, 0, 0]), k - (q + np.array([-0.17, -0.03, 0]))
    home.tube(bend([a, a + np.array([-0.10, -0.04, 0]), a + np.array([-0.12, -0.42, -0.10]), b + np.array([-0.16, -0.40, 0.10]), b + np.array([-0.10, 0, 0]), b], 0.12, 4), 0.030, 6, CABLE, 0.0)


def plug_shape(l):
    l.lathe([(0.0, -0.15), (0.040, -0.15), (0.052, -0.10), (0.060, -0.02), (0.060, 0.07), (0.078, 0.07), (0.078, 0.11), (0.0, 0.11)], 12, turn("x", -90), (0, 0, 0), CABLE, 0.0, 25)
    for y in (-0.05, 0.0, 0.05):
        l.tube(ring((0, 0, y), (0, 0, 1), 0.061, 12), 0.006, 4, BLACK, 0.0, loop=True)
    for a in (0.5, 2.6, 4.7):
        l.box((0.016, 0.016, 0.06), (0.042 * math.cos(a), 0.042 * math.sin(a), -0.135), color=BRASS, age=0.0, cell=9)


def breaker(s, g):
    """The second break: a switch as long as your arm that has been knocked open."""
    q = np.array(s.spots["Breaker"]["at"])
    p = s.part("engine")
    p.box((0.14, 0.80, 0.46), q + np.array([0.09, 0, 0]), color=GREEN * 1.3, age=0.22, cell=0.5)
    p.box((0.02, 0.62, 0.10), q + np.array([0.01, 0, 0]), color=BLACK, age=0.0, cell=9)
    for y in (0.24, -0.24):
        p.box((0.05, 0.05, 0.22), q + np.array([0.0, y, 0]), color=BRASS, age=0.1, cell=9)
    p.box((0.012, 0.14, 0.14), q + np.array([0.012, 0.29, 0.15]), color=VALVE, age=0.0, cell=9)
    p.box((0.012, 0.14, 0.14), q + np.array([0.012, -0.29, 0.15]), color=np.array([0.2, 0.6, 0.25]), age=0.0, cell=9)
    p.box((0.30, 0.9, 0.05), q + np.array([0.28, 0, -0.10]), color=STEEL, age=0.4, cell=9)
    s.solid("stern").box((0.22, 0.86, 0.5), q + np.array([0.10, 0, 0]))
    h = g.moving("Breaker", q)
    h.tube([(0.02, 0, 0), (-0.10, 0, 0), (-0.42, 0, 0)], [0.026, 0.022, 0.020], 8, STEEL * 1.5, 0.1)
    h.tube([(-0.28, 0, 0), (-0.52, 0, 0)], 0.034, 9, VALVE, 0.0)
    h.lathe([(0.0, -0.06), (0.05, -0.06), (0.05, 0.06), (0.0, 0.06)], 10, turn("x", 90), (0, 0, 0), STEEL * 1.4, 0.15)
    s.spots["Breaker"].update(mid=[float(v) for v in q + np.array([0.02, 0, 0])], size=[0.62, 1.10, 0.76])


def fuse_shape(p, o=(0, 0, 0), m=None):
    m = np.eye(3) if m is None else m
    a = lambda *q: np.asarray(o) + m @ np.array(q, float)
    p.lathe([(0.030, -0.095), (0.030, 0.095)], 12, m @ turn("x", 90), o, np.array([0.80, 0.84, 0.80]), 0.0, 80)
    for k in (-1, 1):
        p.lathe([(0.0, -0.03), (0.037, -0.03), (0.037, 0.03), (0.0, 0.03)], 12, m @ turn("x", 90), a(0, 0, k * 0.115), BRASS, 0.0, 30)
        p.box((0.022, 0.006, 0.05), a(0, 0, k * 0.165), m, BRASS, 0.0, 9)
    p.tube([a(0, 0.031, -0.08), a(0, 0.031, 0.08)], 0.005, 4, VALVE, 0.0)


def fuses(s, g):
    """The third break: an empty holder on the side of the hold. The spare fuse lies in an open box."""
    q = np.array(s.spots["FuseBox"]["at"])
    p = s.part("hold")
    p.box((0.10, 0.66, 0.62), q + np.array([0.06, 0, 0]), color=CABLE * 0.85, age=0.20, cell=0.5)
    p.box((0.02, 0.40, 0.46), q + np.array([0.005, 0, 0]), color=BLACK * 1.6, age=0.0, cell=9)
    for k in (-1, 1):
        p.box((0.05, 0.10, 0.05), q + np.array([-0.02, 0, 0.115 * k]), color=BRASS, age=0.0, cell=9)
        for y in (-0.045, 0.045):
            p.box((0.05, 0.014, 0.045), q + np.array([-0.06, y, 0.115 * k]), turn("z", 8 * np.sign(y)), BRASS, 0.0, 9)
    s.spots["FuseBox"].update(mid=[float(v) for v in q + np.array([-0.10, 0, 0])], size=[0.34, 0.8, 0.8])
    fuse_shape(s.part("loose_fuse"))
    home = g.moving("FuseIn", q + np.array([-0.075, 0, 0]))
    one = Part()
    fuse_shape(one)
    home.part.merge(one, None, home.move)
    b = np.array(s.spots["Fuse"]["at"])
    m = turn("y", 25)
    c = _Placed(p, b, m)
    wide, deep, high = 0.72, 0.50, 0.34
    for k in (-1, 1):
        c.box((wide, high, 0.03), (0, high / 2, k * deep / 2), color=CABLE * 0.8, age=0.22, cell=0.9)
        c.box((0.03, high, deep), (k * wide / 2, high / 2, 0), color=CABLE * 0.8, age=0.22, cell=0.9)
    c.box((wide, 0.03, deep), (0, 0.20, 0), color=CLOTH * 0.8, age=0.0, cell=9, skip="-y")
    c.box((wide + 0.02, 0.04, deep), (0, high + 0.20, deep / 2 + 0.10), turn("x", 68), CABLE * 0.85, 0.22, 0.9)
    s.solid("stern").box((wide, 0.22, deep), b + np.array([0, 0.11, 0]), m)
    s.spots["Fuse"].update(at=[float(v) for v in b + np.array([0, 0.26, 0])], turn=25 + 70.0)


def door(s, g):
    """The door of the bridge, on its hinges, with the lock beside it."""
    q = s.spots["Door"]
    w, h = q["wide"], q["high"]
    leaf = g.moving("Door", np.array(q["at"]) + np.array([0.02, 0.02, 0.0]))
    leaf.box((w - 0.04, h - 0.06, 0.06), (w / 2 - 0.02, h / 2, 0), color=CABLE * 0.9, age=0.20, cell=0.5)
    for y in (0.30, 1.02, 1.74):
        for k in (-1, 1):
            leaf.box((w - 0.16, 0.07, 0.03), (w / 2 - 0.02, y, 0.04 * k), color=DARK * 1.7, age=0.3, cell=9)
    for k in (-1, 1):
        leaf.tube(ring((w / 2 - 0.02, 1.36, 0.075 * k), (0, 0, 1), 0.17, 14), 0.02, 6, VALVE, 0.1, loop=True)
        for a in (0, 1.57):
            leaf.tube([(w / 2 - 0.02 - 0.17 * math.cos(a), 1.36 - 0.17 * math.sin(a), 0.075 * k), (w / 2 - 0.02 + 0.17 * math.cos(a), 1.36 + 0.17 * math.sin(a), 0.075 * k)], 0.012, 4, VALVE, 0.1)
    p = s.part("stern_top")
    b = np.array(s.spots["Lock"]["at"])
    p.box((0.34, 0.46, 0.14), b, color=CABLE * 0.9, age=0.2, cell=9)
    for y in (0.5, 1.5):
        p.tube([(q["at"][0] + w - 0.06, B_TOP + y, b[2] + 0.02), (b[0], B_TOP + y, b[2] + 0.02)], 0.03, 6, STEEL * 1.4, 0.2)
    lamp = s.part("stern_lamps", "lamp")
    t = Part()
    t.lathe([(0.06, 0.0), (0.05, 0.05), (0.0, 0.07)], 10, None, (0, 0, 0), (1, 1, 1), 0.992, 80)
    lamp.merge(t, turn("x", 90), b + np.array([0, 0.05, 0.07]))


def small_things(s, g):
    # the plans on the chart table: two blue sheets
    c = np.array(s.spots["Chart"]["at"])
    blue = np.array([0.10, 0.26, 0.52])
    p = g.moving("Plans", c)
    for dz, spin in ((-0.36, 6), (0.34, -9)):
        m = turn("y", spin)
        o = np.array([0.05, 0.012, dz])
        q = [o + m @ np.array(k) for k in ((-0.30, 0, 0.27), (0.30, 0, 0.27), (0.30, 0, -0.27), (-0.30, 0, -0.27))]
        p.flat(*q, color=blue, age=0.0, cell=9)
        o = o + UP * 0.003
        line = LINE * 1.15
        if dz < 0:   # a rudder and its arm
            for a, b in (((-0.2, -0.12), (0.0, -0.12)), ((0.0, -0.12), (0.0, 0.14)), ((0.0, 0.14), (-0.2, 0.10)), ((-0.2, 0.10), (-0.2, -0.12)), ((0.0, 0.0), (0.22, 0.06))):
                p.tube([o + m @ np.array([a[0], 0, a[1]]), o + m @ np.array([b[0], 0, b[1]])], 0.005, 3, line, 0.0, caps=False)
        else:        # a mast and its sail
            for a, b in (((-0.02, -0.2), (-0.02, 0.2)), ((0.0, -0.18), (0.2, 0.12)), ((0.2, 0.12), (0.0, 0.12)), ((-0.05, -0.12), (-0.18, 0.12)), ((-0.18, 0.12), (-0.05, 0.12))):
                p.tube([o + m @ np.array([a[0], 0, a[1]]), o + m @ np.array([b[0], 0, b[1]])], 0.005, 3, line, 0.0, caps=False)
    s.spots["Chart"].update(mid=[float(c[0]), float(c[1] + 0.10), float(c[2])], size=[1.3, 0.34, 1.6])
    # the head torch on its hook beside the first dark doorway
    t = np.array(s.spots["Torch"]["at"])
    s.part("lobby").tube([t + np.array([0, 0.10, 0.06]), t + np.array([0, 0.10, -0.05]), t + np.array([0, 0.14, -0.06])], 0.010, 5, BRASS, 0.1)
    h = g.moving("Torch", t)
    h.tube([(0.10 * math.sin(a), 0.03 + 0.11 * math.cos(a), -0.03 - 0.02 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 13)[:-1]], 0.012, 5, VALVE, 0.0, loop=True, squash=2.2)
    h.box((0.085, 0.06, 0.05), (0, -0.08, -0.05), color=YELLOW, age=0.0, cell=9)
    h.lathe([(0.0, 0.0), (0.026, 0.0), (0.030, 0.015), (0.0, 0.016)], 10, turn("x", -90), (0, -0.08, -0.075), LINE * 1.2, 0.0)
    s.spots["Torch"].update(mid=[float(t[0]), float(t[1]), float(t[2] - 0.06)], size=[0.34, 0.42, 0.26])
    r = s.spots["Radio"]
    r.update(mid=[3.80, B_TOP + 1.22, -14.25], size=[0.6, 0.6, 0.85])


def marks(s):
    """Places kept for other builders: fish that like the dark, and animals that guard it."""
    for i, (x, y, f, wide) in enumerate(((2.0, 4.2, 27.0, 2.5), (-1.5, 5.6, 36.5, 2.0), (-0.5, 4.9, 6.9, 1.2), (3.0, 4.6, 33.0, 2.0)), 1):
        s.spot("FishSpot%d" % i, x, y, f, wide=wide)
    s.spot("FishSpot5", 0.0, 3.6, 50.0, wide=2.5, half="bow")
    s.spot("DangerSpot1", 0.5, 2.6, 34.5, wide=1.5)         # deep in the hold, by the break
    s.spot("DangerSpot2", -4.4, TANK + 0.2, 17.6, wide=0.6)  # a gap low down behind the engine room stairs
    s.spot("DangerSpot3", 0.0, 2.6, 48.0, wide=2.0, half="bow")
