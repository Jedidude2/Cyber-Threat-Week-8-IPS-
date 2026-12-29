"""Build what makes the raft go: paddle, anchor and winch, sail and tiller, and the picture on the sail.

Usage:  python make_rig.py <models folder> <textures folder> [name ...]

One file for each material a thing is made of. game/workshop/build/sail.gd puts them together.
"""
import math
import os
import random
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from meshkit import Mesh, rot, unit
from make_things import boards, lash, lathe, pole, ring

EDGE = 0.75      # from the middle of a floor piece to its side
BOOM = 2.05      # how high the boom is, so that you can walk under it
MAST = 4.55      # how high the mast is
REACH = 1.95     # how long the boom is
HEAD = 1.55      # how far out the yard reaches along the top of the cloth
TALL = 1.78      # how far up the mast the throat of the sail goes
PEAK = 0.62      # and how much higher the outer end of the yard is


# ---------------------------------------------------------------- the paddle: the lower hand is at 0, the blade is at +z

def paddle_wood():
    m = Mesh()
    pole(m, [(0, 0, -0.93), (0.003, 0.001, -0.5), (0, 0, 0.0), (-0.002, 0.002, 0.45), (0, 0, 0.93)], [0.0170, 0.0165, 0.0172, 0.0168, 0.0150], 9)
    m.tube([(0, 0, -0.965), (0, 0, -0.945), (0, 0, -0.915)], [0.018, 0.026, 0.018], 9, 1.0, (0.2, 0.35))   # a knob at the top
    # the blade: a split board, thin at the sides and square at the end
    rings, us = [], []
    for z, w, t in ((0.86, 0.022, 0.0165), (0.93, 0.040, 0.0165), (1.00, 0.078, 0.0140), (1.10, 0.100, 0.0115), (1.24, 0.104, 0.0095), (1.35, 0.098, 0.0080), (1.375, 0.090, 0.0050)):
        rings.append([np.array(p) for p in ((w, 0, z), (w * 0.55, t, z), (0, t * 1.25, z), (-w * 0.55, t, z), (-w, 0, z), (-w * 0.55, -t, z), (0, -t * 1.25, z), (w * 0.55, -t, z))])
        us.append(z * 0.7)
    m.loft(rings, us, [0.10, 0.14, 0.18, 0.22, 0.26, 0.30, 0.34, 0.38, 0.42], (1.05, 1.0, 0.92))
    return m, 40


def paddle_rope():
    m = Mesh()
    lash(m, (0, 0, 0.90), (0, 0, 1), 0.020, 7, 0.0065)
    lash(m, (0, 0, 0.0), (0, 0, 1), 0.0165, 9, 0.0058)
    lash(m, (0, 0, -0.86), (0, 0, 1), 0.0165, 6, 0.0058)
    return m, 100


# ---------------------------------------------------------------- the anchor hangs from 0

def anchor_iron():
    """Two bars and a hook bent from scrap, the way a ship's anchor is made."""
    m = Mesh()
    m.tube(ring((0, -0.035, 0), (0, 0, 1), 0.038, 12), 0.0095, 6, 1.4, loop=True)
    m.box((0.046, 0.60, 0.034), (0, -0.37, 0), uv=1.4)
    arc = [(0.30 * math.sin(a), -0.40 - 0.285 * math.cos(a), 0) for a in np.linspace(math.radians(-82), math.radians(82), 13)]
    m.tube(arc, [0.014, 0.018, 0.021, 0.023, 0.025, 0.027, 0.029, 0.027, 0.025, 0.023, 0.021, 0.018, 0.014], 7, 1.4)
    for s in (-1, 1):   # the flukes
        tip, d = np.array([0.302 * s, -0.330, 0.0]), unit([0.10 * s, 1.0, 0.0])
        rings = []
        for k, w, t in ((-0.105, 0.030, 0.012), (-0.055, 0.074, 0.011), (0.000, 0.052, 0.009), (0.075, 0.004, 0.004)):
            c = tip + d * k - np.array([0.012 * s, 0, 0])
            rings.append([c + np.array(p) for p in ((0, 0, w), (t, 0, 0), (0, 0, -w), (-t, 0, 0))])
        m.loft(rings, [0, 0.07, 0.14, 0.22], [0.1, 0.16, 0.22, 0.28, 0.34])
    return m, 35


def anchor_wood():
    """The stock, which turns it over so that a fluke digs in."""
    m, rng = Mesh(), random.Random(3)
    boards(m, [(0.56, 0.070, 0.058, rot("y", 90), (0, -0.135, 0))], rng)
    return m, 30


def anchor_rope():
    m = Mesh()
    lash(m, (0, -0.135, 0), (0, 1, 0), 0.036, 3, 0.011, 5)
    m.tube(ring((0, 0.010, 0.0), (1, 0, 0), 0.030, 10), 0.0125, 6, 6.0, loop=True)
    lash(m, (0, 0.060, 0), (0, 1, 0), 0.010, 4, 0.010, 5)
    return m, 100


# ---------------------------------------------------------------- the winch hangs on the outside of the deck. The edge is at 0, the sea at -z

def winch_wood():
    m, rng = Mesh(), random.Random(8)
    items = []
    for x in (-0.235, 0.235):   # two posts, bolted to the side of the raft
        items.append((0.86, 0.105, 0.052, rot("z", 90) @ rot("x", 90), (x, 0.085, -0.085)))
    items += [(0.62, 0.080, 0.045, rot("x", 90), (0, -0.115, -0.135)), (0.60, 0.075, 0.045, rot("x", 90), (0, -0.265, -0.135))]
    boards(m, items, rng)
    m.box((0.040, 0.050, 0.250), (0.235, 0.485, -0.175), uv=1.0)   # an arm that holds the rope clear of the side
    m.box((0.040, 0.050, 0.250), (-0.235, 0.485, -0.175), uv=1.0)
    pole(m, [(-0.275, 0.485, -0.285), (0.275, 0.485, -0.285)], [0.026, 0.026], 9)
    return m, 30


def winch_rope():
    m = Mesh()
    for x in (-0.235, 0.235):
        lash(m, (x, 0.505, -0.12), (0, 0.2, 1), 0.040, 3, 0.0085)
        lash(m, (x, -0.115, -0.105), (0, 1, 0), 0.066, 4, 0.0095)
    return m, 100


def winch_iron():
    m = Mesh()
    for x in (-0.235, 0.235):   # straps over the ends of the axle, and bolts
        m.box((0.090, 0.020, 0.074), (x, 0.330, -0.085), uv=1.4)
        m.box((0.090, 0.020, 0.074), (x, 0.250, -0.085), uv=1.4)
        for y in (-0.19, -0.04):
            m.tube([(x, y, -0.055), (x, y, -0.125)], 0.016, 6, 1.4)
    return m, 35


def drum_wood():
    """Turns round the x axis, which is where 0 is."""
    m = Mesh()
    pole(m, [(-0.30, 0, 0), (0.30, 0, 0)], [0.024, 0.024], 9)
    pole(m, [(-0.185, 0, 0), (0.185, 0, 0)], [0.050, 0.050], 10)
    for x in (-0.182, 0.182):   # the ends of the drum
        part = Mesh()
        lathe(part, [(0.02, -0.011), (0.112, -0.011), (0.118, 0.0), (0.112, 0.011), (0.02, 0.011)], 14, uv=0.6)
        m.merge(part, rot("z", 90), (x, 0, 0))
    m.box((0.034, 0.300, 0.046), (0.318, 0.125, 0), uv=0.8)   # the crank
    pole(m, [(0.310, 0.250, 0), (0.450, 0.250, 0)], [0.0180, 0.0180], 9)
    return m, 35


def drum_rope():
    m = Mesh()
    for k, r in enumerate((0.058, 0.074)):
        n = 13 - k
        for i in range(n):
            x = -0.158 + 0.0263 * (i + 0.5 * k)
            m.tube(ring((x, 0, 0), (1, 0.05 * (-1) ** i, 0.02), r + 0.004, 12), 0.0135, 5, 6.0, loop=True)
    return m, 100


# ---------------------------------------------------------------- the sail: the mast stands at 0, the boom runs along +x

def sail_step():
    """The foot of the mast, on the boards."""
    m, rng = Mesh(), random.Random(12)
    items = [(1.18, 0.135, 0.055, np.eye(3), (0, 0.030, z)) for z in (-0.135, 0.135)]
    items += [(1.02, 0.130, 0.055, rot("y", 90), (x, 0.080, 0)) for x in (-0.135, 0.135)]
    boards(m, items, rng)
    for q in range(4):   # knees that hold it upright
        r = rot("y", 90 * q + 45)
        pole(m, [r @ np.array(p) for p in ((0.40, 0.10, 0), (0.22, 0.42, 0), (0.055, 0.70, 0))], [0.031, 0.030, 0.026], 8)
    return m, 30


def sail_mast():
    m = Mesh()
    n = 9
    pole(m, [(0.010 * math.sin(t * 5), MAST * t, 0.008 * math.sin(t * 7 + 1)) for t in np.linspace(0, 1, n)], list(np.linspace(0.064, 0.036, n)), 10)
    lathe_top = Mesh()
    lathe(lathe_top, [(0.02, 0.0), (0.050, 0.008), (0.054, 0.030), (0.040, 0.052), (0.010, 0.060)], 9)
    m.merge(lathe_top, None, (0, MAST - 0.01, 0))
    # a cleat for the rope that hoists the sail
    m.box((0.036, 0.210, 0.030), (0, 1.10, 0.078), uv=1.0)
    return m, 40


def sail_lines():
    """Lashings round the foot, the rope that hoists the sail and the coil it ends in."""
    m = Mesh()
    lash(m, (0, 0.66, 0), (0, 1, 0), 0.076, 6, 0.0095)
    for q in range(4):
        r = rot("y", 90 * q + 45)
        lash(m, r @ np.array((0.40, 0.10, 0)), r @ np.array((0.5, 0.86, 0)), 0.034, 3, 0.0085)
    m.tube([(0.012, 1.13, 0.088), (0.030, 1.9, 0.072), (0.034, 3.0, 0.062), (0.028, 4.0, 0.054), (0.012, MAST - 0.12, 0.046)], 0.0085, 5, 6.0)
    m.tube([(-0.012, 1.13, 0.088), (-0.026, 2.4, 0.066), (-0.020, 3.6, 0.058), (0.0, MAST - 0.11, 0.050)], 0.0085, 5, 6.0)
    m.tube(ring((0, MAST - 0.10, 0.052), (0, 0, 1), 0.030, 10), 0.012, 5, 6.0, loop=True)
    for i in range(4):   # wound round the cleat in a figure of eight, and the rest hangs in a coil
        m.tube(ring((0.004 * i, 1.10 + 0.012 * (i - 1.5), 0.104 + 0.010 * i), (0.35 * (-1) ** i, 0.25, 1), 0.052, 10, 1.5), 0.0085, 4, 6.0, loop=True)
    for i in range(5):
        a = i * 0.55
        m.tube(ring((0.016 * math.sin(a), 0.93 - 0.008 * i, 0.105 + 0.013 * i), (0.10 * math.cos(a), 0.06, 1), 0.115 - 0.004 * i, 14, 1.55), 0.0090, 4, 6.0, loop=True)
    return m, 100


def sail_boom():
    """Fits round the mast with two jaws. The middle of the mast is at 0."""
    m = Mesh()
    pole(m, [(0.085, 0, 0), (0.6, 0.006, 0), (1.3, 0.002, 0), (REACH, 0, 0)], [0.036, 0.034, 0.031, 0.027], 9)
    for s in (-1, 1):
        pole(m, [(0.24, 0, 0.026 * s), (0.09, 0, 0.074 * s), (-0.03, 0, 0.092 * s), (-0.115, 0, 0.076 * s)], [0.020, 0.026, 0.024, 0.018], 7)
    return m, 40


def sail_boom_rope():
    m = Mesh()
    lash(m, (0.20, 0, 0), (1, 0, 0), 0.047, 5, 0.0085)
    m.tube([(-0.105, 0.0, 0.080), (-0.125, 0.004, 0.0), (-0.105, 0.0, -0.080)], 0.0090, 5, 6.0)
    for x in np.linspace(0.42, REACH - 0.10, 6):   # what ties the foot of the cloth to it
        lash(m, (x, 0.002, 0), (1, 0, 0), 0.034, 2, 0.0065)
    return m, 100


def sail_tail():
    """The rope that hangs from the end of the boom, to hold on to. It hangs from 0."""
    m = Mesh()
    lash(m, (0, 0, 0), (1, 0, 0), 0.030, 4, 0.0095)
    m.tube([(0, -0.03, 0), (0.006, -0.22, 0.004), (-0.004, -0.46, -0.004), (0, -0.70, 0)], 0.0125, 6, 6.0)
    lash(m, (0, -0.72, 0), (0, 1, 0), 0.0125, 3, 0.0125, 5)   # a big knot
    m.tube([(0, -0.74, 0), (0.008, -0.80, 0.010), (0.022, -0.86, 0.008)], [0.0125, 0.0120, 0.0150], 6, 6.0)
    return m, 100


def sail_yard():
    """Holds up the top of the cloth. It slides up the mast, which is at 0."""
    m = Mesh()
    d = unit([HEAD, PEAK, 0])
    long = math.hypot(HEAD, PEAK) + 0.12
    pole(m, [d * 0.075, d * long * 0.5 + np.array([0, 0.008, 0]), d * long], [0.030, 0.028, 0.022], 8)
    for s in (-1, 1):
        pole(m, [d * 0.20 + np.array([0, 0, 0.022 * s]), np.array([0.05, 0.02, 0.068 * s]), np.array([-0.075, -0.02, 0.066 * s])], [0.016, 0.021, 0.015], 7)
    return m, 40


def sail_yard_rope():
    m = Mesh()
    d = unit([HEAD, PEAK, 0])
    long = math.hypot(HEAD, PEAK)
    lash(m, d * 0.17, d, 0.040, 4, 0.0080)
    for t in np.linspace(0.30, 0.97, 5):
        lash(m, d * long * t, d, 0.028, 2, 0.0062)
    m.tube([d * long * 0.62 + np.array([0, 0.03, 0]), np.array([0.34, 0.52, 0.02]), np.array([0.02, 0.60, 0.045])], 0.0080, 5, 6.0)
    return m, 100


def cloth_at(u, v):
    """A point of the cloth laid flat: u runs from the mast to the free edge, v from the boom to the yard."""
    foot = np.array([0.10 + (REACH - 0.18) * u, 0.055, 0.0])
    top = np.array([0.10 + (HEAD - 0.12) * u, TALL - 0.02 + PEAK * (0.10 + (HEAD - 0.12) * u) / HEAD - 0.045, 0.0])
    p = foot + (top - foot) * v
    p[0] -= 0.10 * math.sin(math.pi * v) * u   # the free edge is cut a little hollow
    return p


def sail_cloth():
    """Vertex colour: red is u, green is v, see cloth_at. The shader fills it with wind."""
    m = Mesh()
    nu, nv = 14, 14
    for j in range(nv):
        for i in range(nu):
            q = [(i / nu, j / nv), ((i + 1) / nu, j / nv), ((i + 1) / nu, (j + 1) / nv), (i / nu, (j + 1) / nv)]
            m.add([cloth_at(*c) for c in q], [(0, 1, 2, 3)], [[(0.02 + 0.96 * a, 0.98 - 0.96 * b) for a, b in q]], [(a, b, 1.0) for a, b in q])
    return m, 80


def sail_furled():
    """The cloth when it is down: a long roll on the boom, tied up with short ropes."""
    m = Mesh()
    rng = random.Random(4)
    path, rad = [], []
    for i, t in enumerate(np.linspace(0, 1, 17)):
        tie = 0.62 if i in (3, 7, 11, 14) else 1.0
        path.append((0.13 + (REACH - 0.26) * t, 0.088 + 0.018 * math.sin(i * 1.9), 0.012 * math.sin(i * 2.7)))
        rad.append((0.092 - 0.030 * t + rng.uniform(-0.006, 0.008)) * tie * (0.55 if i in (0, 16) else 1.0))
    m.tube(path, rad, 11, 0.55, (0.05, 0.62), (0.93, 0.93, 0.93))
    return m, 60


def sail_ties():
    m = Mesh()
    path = np.linspace(0, 1, 17)
    for i in (3, 7, 11, 14):
        x = 0.13 + (REACH - 0.26) * path[i]
        m.tube(ring((x, 0.045, 0), (1, 0.05, 0), 0.084 - 0.016 * path[i], 12, 1.15), 0.0095, 5, 6.0, loop=True)
        m.tube([(x, 0.060, 0.078), (x + 0.012, 0.000, 0.100), (x + 0.018, -0.090, 0.094)], 0.0085, 5, 6.0)
    return m, 100


# ---------------------------------------------------------------- the tiller: it stands on a piece with the edge at z = -0.75

PIN = -(EDGE + 0.135)   # where the rudder turns


def tiller_wood():
    """The frame that carries it."""
    m, rng = Mesh(), random.Random(21)
    for x in (-0.30, 0.30):
        pole(m, [(x, -0.02, -0.63), (x * 0.86, 0.36, -0.645), (x * 0.62, 0.80, -0.655)], [0.036, 0.034, 0.030], 8)
        pole(m, [(x * 1.02, 0.02, -0.18), (x * 0.86, 0.38, -0.42), (x * 0.70, 0.66, -0.62)], [0.029, 0.028, 0.025], 8)
    boards(m, [(0.74, 0.115, 0.050, rot("x", 90), (0, 0.66, -0.690)), (0.80, 0.115, 0.050, rot("x", 90), (0, 0.075, -0.690))], rng)
    m.box((0.150, 0.075, 0.190), (0, 0.66, -0.800), uv=0.9)
    m.box((0.150, 0.075, 0.190), (0, 0.075, -0.800), uv=0.9)
    return m, 30


def tiller_rope():
    m = Mesh()
    for x in (-0.30, 0.30):
        lash(m, (x * 0.70, 0.665, -0.665), (0, 1, 0.1), 0.043, 4, 0.0085)
        lash(m, (x * 0.97, 0.085, -0.655), (0, 1, 0), 0.045, 4, 0.0085)
    return m, 100


def helm_wood():
    """What turns: the post, the blade in the water and the bar you hold. It turns round 0, which is PIN on the frame."""
    m, rng = Mesh(), random.Random(22)
    pole(m, [(0, 0.98, 0), (0, 0.40, 0), (0, -0.30, 0), (0, -1.02, 0)], [0.033, 0.037, 0.038, 0.032], 9)
    boards(m, [(0.80, 0.215, 0.034, rot("z", 90) @ rot("x", 90) @ rot("x", 0), (0, -0.68, -0.135)), (0.68, 0.200, 0.034, rot("z", 90) @ rot("x", 90), (0, -0.66, -0.345))], rng)
    pole(m, [(0, 0.905, -0.075), (0, 0.925, 0.20), (0.003, 0.955, 0.62), (0, 0.965, 1.10)], [0.026, 0.029, 0.026, 0.021], 9)   # the bar comes in over the deck
    m.tube([(0, 0.965, 1.08), (0, 0.966, 1.115), (0, 0.966, 1.135)], [0.024, 0.030, 0.020], 9, 1.0, (0.2, 0.35))
    return m, 35


def helm_rope():
    m = Mesh()
    lash(m, (0, 0.915, 0.0), (0, 1, 0), 0.036, 4, 0.0095)
    lash(m, (0.0, 0.925, 0.055), (0, 0.05, 1), 0.030, 4, 0.0085)
    lash(m, (0, 0.963, 0.985), (0, 0, 1), 0.0225, 11, 0.0068)   # where your hands go
    return m, 100


def helm_iron():
    m = Mesh()
    for y in (-0.42, -0.86):
        m.box((0.056, 0.052, 0.500), (0, y, -0.215), uv=1.4)
        m.tube([(-0.040, y, -0.14), (0.040, y, -0.14)], 0.013, 6, 1.4)
        m.tube([(-0.040, y, -0.35), (0.040, y, -0.35)], 0.013, 6, 1.4)
    for y in (0.745, 0.160):   # rings that stop it from sliding down
        m.tube(ring((0, y, 0), (0, 1, 0), 0.046, 12), 0.013, 6, 1.4, loop=True)
    return m, 35


# ---------------------------------------------------------------- the picture on the sail

def picture(folder):
    """Old canvas and bits of tarpaulin sewn together, 512 square. The boom is at the bottom and the mast on the left."""
    rng = np.random.default_rng(7)
    n = 512
    y, x = np.mgrid[0:n, 0:n] / n

    def cloud(cells, seed):
        r = np.random.default_rng(seed)
        small = Image.fromarray((r.random((cells, cells)) * 255).astype(np.uint8))
        return np.asarray(small.resize((n, n), Image.BICUBIC), float) / 255 - 0.5

    canvas = np.stack([np.full((n, n), c) for c in (228.0, 214.0, 180.0)], -1)
    img = Image.fromarray(canvas.astype(np.uint8))
    d = ImageDraw.Draw(img)
    # panels, each a slightly different age
    for i in range(5):
        a = int(n * i / 5)
        shade = (0, -9, 5, -14, -3)[i]
        d.rectangle([a, 0, a + n // 5, n], fill=(228 + shade, 214 + shade, 180 + shade * 2))
    patches = [((300, 40), (452, 176), (62, 128, 168)), ((60, 262), (168, 392), (206, 104, 48)), ((336, 330), (470, 446), (150, 164, 112)), ((178, 96), (246, 170), (196, 64, 50)), ((214, 402), (292, 470), (70, 120, 150))]
    for (x0, y0), (x1, y1), colour in patches:
        wob = lambda: int(rng.integers(-7, 8))
        d.polygon([(x0 + wob(), y0 + wob()), (x1 + wob(), y0 + wob()), (x1 + wob(), y1 + wob()), (x0 + wob(), y1 + wob())], fill=colour)
    art = np.asarray(img, float)
    weave = 5.0 * np.sin(x * n * 1.57) + 5.0 * np.sin(y * n * 1.57)
    art += (weave * 0.55 + cloud(9, 1) * 34 + cloud(40, 2) * 20)[..., None]
    stain = np.clip(cloud(5, 3) * 2.2, 0, 1)[..., None]
    art = art * (1 - stain * 0.22) + np.array([150, 116, 66]) * stain * 0.22
    art *= (1 - 0.16 * np.clip((y - 0.86) / 0.14, 0, 1))[..., None]   # grubby along the boom
    img = Image.fromarray(np.clip(art, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    ink = (58, 44, 38)

    def stroke(points, wide):
        d.line(points, fill=ink, width=wide, joint="curve")

    for i in range(1, 5):   # double seams between the panels
        a = n * i / 5
        for off in (-5, 5):
            stroke([(a + off + 1.5 * math.sin(k * 0.7 + i), k * n / 24) for k in range(25)], 2)
    for (x0, y0), (x1, y1), _ in patches:   # stitches round every patch
        for k in range(int((x1 - x0) / 13)):
            for yy in (y0, y1):
                a = x0 + 6 + k * 13
                stroke([(a, yy - 6), (a + 4, yy + 6)], 3)
        for k in range(int((y1 - y0) / 13)):
            for xx in (x0, x1):
                a = y0 + 6 + k * 13
                stroke([(xx - 6, a), (xx + 6, a + 4)], 3)
        stroke([(x0, y0), (x1, y0), (x1, y1), (x0, y1), (x0, y0)], 2)
    stroke([(3, 3), (n - 4, 3), (n - 4, n - 4), (3, n - 4), (3, 3)], 6)   # the hem
    for k in range(9):   # eyelets along the boom and the yard
        a = 26 + k * 57
        for yy in (15, n - 16):
            d.ellipse([a - 6, yy - 6, a + 6, yy + 6], fill=(150, 142, 128), outline=ink, width=3)
    for _ in range(26):   # little creases
        a, b = rng.integers(20, n - 60, 2)
        stroke([(a, b), (a + rng.integers(14, 44), b + rng.integers(-7, 8))], 1)
    img.save(os.path.join(folder, "sail.webp"), quality=88, method=6)
    print("sail.webp", os.path.getsize(os.path.join(folder, "sail.webp")) // 1024, "KB")


MODELS = [paddle_wood, paddle_rope, anchor_iron, anchor_wood, anchor_rope, winch_wood, winch_rope, winch_iron, drum_wood, drum_rope,
          sail_step, sail_mast, sail_lines, sail_boom, sail_boom_rope, sail_tail, sail_yard, sail_yard_rope, sail_cloth, sail_furled, sail_ties,
          tiller_wood, tiller_rope, helm_wood, helm_rope, helm_iron]


if __name__ == "__main__":
    models, textures, only = sys.argv[1], sys.argv[2], sys.argv[3:]
    for make in MODELS:
        if not only or make.__name__ in only:
            mesh, smooth = make()
            print("%-16s %5d triangles" % (make.__name__, mesh.save(os.path.join(models, make.__name__ + ".obj"), smooth)))
    if not only or "sail" in only:
        picture(textures)
