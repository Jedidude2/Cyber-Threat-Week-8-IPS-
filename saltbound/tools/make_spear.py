"""Shapes for spearfishing: the rubber loop on the pole spear, the spear gun and its shaft.
Run:  python3 tools/make_spear.py game/assets/models [name ...]

Axes match Godot: x right, y up, -z forward, metres. The gun has the middle of its grip at 0, 0, 0.
The two bands are one metre long, from the end that stays put to the end that is pulled, and scripts stretch them.
"""
import math
import os
import sys
import numpy as np
from meshkit import Mesh, rot, unit
from make_things import WOOD, STRIP, lash, pole, ring

RUBBER = (0.78, 0.50, 0.20)      # surgical tube, gone brown with age
DARK = (0.50, 0.29, 0.11)
TYRE = (0.115, 0.115, 0.125)     # strips of an inner tube
EDGE = (0.20, 0.20, 0.215)
WIRE = (0.62, 0.66, 0.70)
BRIGHT = (0.86, 0.36, 0.13)      # a turn of orange tape, so you find it again on the sand
TOP = 0.098                      # height of the shaft over the middle of the grip
NOSE = -0.80                     # the front end of the stock


def spear_loop():
    """The loop at rest, tied to the back end and hanging loose behind it."""
    m = Mesh()
    path = []
    for t in np.linspace(0, 1, 23):
        a = 2 * math.pi * t
        wide = 0.046 * math.sin(a) * (1.0 - 0.25 * math.cos(a))
        back = 0.165 * (1.0 - math.cos(a))
        path.append((wide, -0.0155 - 0.055 * (back / 0.33) ** 1.7, 0.700 + back))
    path[0] = (0.009, -0.0150, 0.690)
    path[-1] = (-0.009, -0.0150, 0.690)
    m.tube(path, 0.0062, 6, 3.0, color=RUBBER)
    return m, 60


def spear_tie():
    """Twine that holds the loop to the back end, and the eye the wrist cord runs through."""
    m = Mesh()
    lash(m, (0, -0.002, 0.676), (0, 0, 1), 0.0205, 6, 0.0042)
    m.tube(ring((0, 0.0, 0.727), (1, 0, 0), 0.012, 10), 0.0032, 5, 6.0, loop=True)
    return m, 100


def spear_band():
    """The same loop on the stretch: two strands from the crook of your thumb (0) to the back end (1)."""
    m = Mesh()
    for s in (-1, 1):
        path, rad = [], []
        for t in np.linspace(0, 1, 9):
            path.append((s * (0.031 - 0.008 * t), 0.009 - 0.014 * t, t))   # outside the wood all the way, so you can see it stretch
            rad.append(0.0070)
        m.tube(path, rad, 6, 3.0, color=RUBBER)
    return m, 60


def spear_web():
    """Where the band lies over the hand. It doesn't stretch."""
    m = Mesh()
    path = [(0.031 * math.cos(a), 0.009 + 0.012 * math.sin(a), -0.026 * math.sin(a)) for a in np.linspace(0, math.pi, 9)]
    m.tube(path, 0.0064, 6, 3.0, color=DARK)
    return m, 60


# ---------------------------------------------------------------- the gun

def squarish(at, wide, high, n=12, power=3.4):
    """A ring across z with soft corners."""
    out = []
    for k in range(n):
        a = 2 * math.pi * (k + 0.5) / n
        c, s = math.cos(a), math.sin(a)
        f = (abs(c) ** power + abs(s) ** power) ** (-1 / power)
        out.append(np.array([at[0] + wide * 0.5 * c * f, at[1] + high * 0.5 * s * f, at[2]]))
    return out


def gun_wood():
    """A stock cut from a plank with a knife, and a grip pegged on underneath."""
    m = Mesh()
    rows = [  # z, middle height, wide, high
        (0.215, 0.052, 0.024, 0.036), (0.205, 0.052, 0.034, 0.052), (0.13, 0.057, 0.037, 0.058), (0.05, 0.063, 0.037, 0.050),
        (-0.06, 0.068, 0.036, 0.042), (-0.22, 0.069, 0.038, 0.042), (-0.40, 0.071, 0.034, 0.036), (-0.60, 0.072, 0.033, 0.034), (-0.77, 0.072, 0.034, 0.036), (-0.785, 0.072, 0.028, 0.030)]
    n = 12
    rings = [squarish((0.0016 * math.sin(z * 9), y, z), w, h, n) for z, y, w, h in rows]
    m.loft(rings, [z * WOOD for z, *_ in rows], list(np.linspace(STRIP[0], STRIP[1], n + 1)))
    # the grip: thickest where the palm is
    grip = Mesh()
    rows = [(-0.078, 0.030, 0.040), (-0.070, 0.036, 0.048), (-0.035, 0.033, 0.043), (0.0, 0.035, 0.045), (0.035, 0.034, 0.047), (0.052, 0.032, 0.056)]
    rings = [[np.array([p[0], y, p[1] - 0.30 * y + 0.012]) for p in ((0.5 * w * math.cos(a), 0.5 * d * math.sin(a)) for a in (2 * math.pi * k / 10 for k in range(10)))] for y, w, d in rows]
    grip.loft(rings, [y * WOOD for y, *_ in rows], list(np.linspace(STRIP[0], STRIP[1], 11)))
    m.merge(grip)
    return m, 40


def gun_iron():
    """The muzzle and its rails, the notches the bands sit in, the trigger and its guard."""
    m = Mesh()
    m.tube(ring((0, TOP, NOSE + 0.018), (0, 0, 1), 0.0125, 12), 0.0042, 6, 1.4, loop=True)   # the shaft runs through this
    m.tube([(0, TOP - 0.006, NOSE + 0.040), (0, TOP - 0.006, NOSE - 0.005)], 0.013, 8, 1.4)
    m.box((0.040, 0.040, 0.030), (0, 0.073, NOSE + 0.036), uv=1.4)
    for s in (-1, 1):   # pegs for the bands
        m.tube([(s * 0.014, 0.088, NOSE + 0.030), (s * 0.034, 0.088, NOSE + 0.030)], [0.0065, 0.0065], 7, 1.4)
        m.tube([(s * 0.0335, 0.088, NOSE + 0.030), (s * 0.0370, 0.088, NOSE + 0.030)], [0.0095, 0.0095], 7, 1.4)
    m.box((0.030, 0.012, 0.115), (0, 0.092, 0.030), uv=1.4)          # the lock at the back
    m.box((0.022, 0.016, 0.032), (0, 0.104, 0.062), uv=1.4)
    guard = [(0, 0.045, -0.115), (0, 0.020, -0.112), (0, -0.002, -0.092), (0, -0.008, -0.062), (0, -0.004, -0.030), (0, 0.008, -0.016)]
    m.tube(guard, 0.0038, 6, 1.4)
    m.tube([(0, 0.044, -0.062), (0, 0.026, -0.068), (0, 0.010, -0.062), (0, 0.002, -0.052)], [0.0055, 0.0050, 0.0042, 0.0030], 6, 1.4)
    for z in (-0.02, 0.10, -0.33):   # bolts right through
        for s in (-1, 1):
            m.tube([(s * 0.016, 0.066, z), (s * 0.0215, 0.066, z)], [0.0062, 0.0052], 6, 1.4)
    m.tube([(0, 0.055, -0.150), (0, 0.030, -0.156), (0, 0.026, -0.170)], [0.0045, 0.0042, 0.0035], 6, 1.4)   # the hook the line is wound on
    return m, 35


def gun_rope():
    """Twine round the stock and the grip, and turns of line along the underside."""
    m = Mesh()
    lash(m, (0, 0.069, -0.235), (0, 0, 1), 0.0225, 8, 0.0046)
    lash(m, (0, 0.072, -0.665), (0, 0, 1), 0.0205, 6, 0.0046)
    lash(m, (0, -0.052, 0.027), (0, 1, -0.30), 0.0215, 5, 0.0044)
    for k in range(4):
        x = -0.0085 + 0.0056 * k
        path = [(x, 0.030 - 0.004 * (k % 2), -0.158), (x * 1.1, 0.034, -0.30), (x, 0.040 + 0.002 * k, -0.52), (x, 0.049, NOSE + 0.075)]
        m.tube(path, 0.0026, 5, 6.0)
    return m, 100


def gun_rubber():
    """What stays put: a pad for the hip at the back, and a turn of tape near the muzzle."""
    m = Mesh()
    rings = [squarish((0, 0.052, z), w, h, 12) for z, w, h in ((0.198, 0.038, 0.058), (0.204, 0.046, 0.070), (0.236, 0.050, 0.076), (0.248, 0.044, 0.066))]
    m.loft(rings, [0.0, 0.02, 0.05, 0.06], [k * 0.02 for k in range(13)], [TYRE] * 12 + [EDGE] * 12 + [TYRE] * 24)
    rings = [squarish((0, 0.072, z), 0.0375, 0.0400, 12) for z in (-0.705, -0.728)]
    m.loft(rings, [0.0, 0.02], [k * 0.02 for k in range(13)], BRIGHT)
    return m, 45


def gun_band():
    """The band from the muzzle (0) back to the wire (1). One on each side."""
    m = Mesh()
    for s in (-1, 1):
        path = [(s * (0.031 - 0.016 * t ** 1.5), 0.0, t) for t in np.linspace(0, 1, 9)]
        m.tube(path, 0.0075, 7, 3.0, color=TYRE)
        m.tube([(s * 0.0315, 0, -0.004), (s * 0.0312, 0, 0.020)], 0.0092, 7, 3.0, color=EDGE)
        m.tube([(s * 0.0165, 0, 0.965), (s * 0.0150, 0, 1.0)], 0.0092, 7, 3.0, color=EDGE)
    return m, 60


def gun_wire():
    """The bridle of wire that joins the two and hooks over the shaft. It doesn't stretch."""
    m = Mesh()
    m.tube([(-0.015, 0, 0.0), (-0.0125, 0.002, 0.018), (-0.006, 0.010, 0.036), (0, 0.0125, 0.040), (0.006, 0.010, 0.036), (0.0125, 0.002, 0.018), (0.015, 0, 0.0)], 0.0024, 5, 1.4, color=WIRE)
    return m, 60


def gun_shaft():
    """A steel shaft with a point, a barb that folds, two notches for the bands and a hole for the line. It points along -z and its back end is at 0."""
    m = Mesh()
    m.tube([(0, 0, 0.0), (0, 0, -0.006), (0, 0, -1.10), (0, 0, -1.145), (0, 0, -1.185)], [0.0042, 0.0050, 0.0050, 0.0046, 0.0007], 7, 1.4)
    for z in (-0.050, -0.330):   # the notches
        m.loft([[np.array(p) for p in ((-0.0022, 0.003, z + 0.012 - t * 0.010), (0.0022, 0.003, z + 0.012 - t * 0.010), (0.0022, 0.003 + 0.010 * t, z - 0.004 - 0.008 * (1 - t)), (-0.0022, 0.003 + 0.010 * t, z - 0.004 - 0.008 * (1 - t)))] for t in (0.05, 1.0)],
               [0, 0.02], [0, 0.01, 0.02, 0.03, 0.04])
    m.tube([(0, 0.0045, -1.128), (0, 0.0105, -1.090), (0, 0.0220, -1.040)], [0.0030, 0.0030, 0.0010], 5, 1.4)   # the barb, standing out
    return m, 35


SHAPES = {f.__name__: f for f in (spear_loop, spear_tie, spear_band, spear_web, gun_wood, gun_iron, gun_rope, gun_rubber, gun_band, gun_wire, gun_shaft)}

if __name__ == "__main__":
    models, *names = sys.argv[1:]
    for title, shape in SHAPES.items():
        if not names or title in names:
            mesh, smooth = shape()
            path = os.path.join(models, title + ".obj")
            print("%s: %d tris, %d KB" % (title, mesh.save(path, smooth), os.path.getsize(path) // 1024))
