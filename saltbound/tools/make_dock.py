"""Make the cat that lives on the dock of Container Town.

Usage:  python make_dock.py <game folder>
"""
import math
import sys
import numpy as np
from meshkit import Mesh

FUR = (0.13, 0.12, 0.13)
PALE = (0.62, 0.58, 0.52)


def blob(m, rows, color, sides=10, turn=None):
    """A soft body along z. rows: (z, y, half width, half height)."""
    rings = []
    for z, y, rx, ry in rows:
        ring = [np.array([rx * math.cos(a), y + ry * math.sin(a), z]) for a in np.linspace(0, 2 * math.pi, sides, endpoint=False)]
        rings.append([turn @ p for p in ring] if turn is not None else ring)
    n = len(rings)
    m.loft(rings, [i / (n - 1) * 0.6 for i in range(n)], [k / sides * 0.6 for k in range(sides + 1)], color=color)


def cat(folder):
    body = Mesh()
    blob(body, [(-0.155, 0.205, 0.022, 0.026), (-0.130, 0.200, 0.044, 0.050), (-0.080, 0.195, 0.054, 0.060), (0.0, 0.198, 0.052, 0.056), (0.075, 0.200, 0.056, 0.062), (0.130, 0.205, 0.046, 0.054), (0.158, 0.210, 0.020, 0.026)], FUR, 12)
    # a bib
    blob(body, [(-0.170, 0.185, 0.012, 0.014), (-0.160, 0.182, 0.026, 0.030), (-0.135, 0.172, 0.030, 0.030), (-0.110, 0.158, 0.014, 0.012)], PALE, 8)
    # neck and head
    blob(body, [(-0.120, 0.215, 0.036, 0.040), (-0.165, 0.250, 0.034, 0.036), (-0.185, 0.268, 0.030, 0.032)], FUR, 10)
    blob(body, [(-0.150, 0.285, 0.022, 0.022), (-0.170, 0.290, 0.041, 0.037), (-0.200, 0.288, 0.045, 0.039), (-0.228, 0.280, 0.034, 0.029), (-0.244, 0.273, 0.020, 0.017), (-0.252, 0.271, 0.008, 0.007)], FUR, 12)
    blob(body, [(-0.236, 0.266, 0.014, 0.010), (-0.250, 0.266, 0.016, 0.011), (-0.258, 0.266, 0.007, 0.005)], PALE, 8)
    for s in (-1, 1):
        a, b, c = (s * 0.014, 0.318, -0.186), (s * 0.044, 0.306, -0.182), (s * 0.034, 0.362, -0.188)
        d = (s * 0.030, 0.312, -0.168)
        body.add([a, b, c, d], [(0, 1, 2), (1, 3, 2), (3, 0, 2)], [[(0, 0), (0.05, 0), (0, 0.05)]] * 3, FUR)
        # an eye that catches the lamp
        blob(body, [(-0.2335, 0.2905, 0.0015, 0.002), (-0.2355, 0.2905, 0.0065, 0.0085), (-0.2375, 0.2905, 0.0015, 0.002)], (0.95, 0.85, 0.30), 8, None)
        for i in range(8 * 3 + 2):
            body.v[-1 - i] = body.v[-1 - i] + np.array([s * 0.0205, 0.0, 0.0])
    body.save(f"{folder}/assets/models/cat_body.obj")
    leg = Mesh()
    blob(leg, [(-0.0, 0.0, 0.020, 0.024), (0.06, 0.004, 0.016, 0.019), (0.12, -0.002, 0.011, 0.013), (0.155, -0.004, 0.011, 0.013), (0.168, -0.008, 0.013, 0.020), (0.176, -0.010, 0.010, 0.016)], FUR, 8, np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float))
    leg.save(f"{folder}/assets/models/cat_leg.obj")
    tail = Mesh()
    t = np.linspace(0, 1, 8)
    tail.tube([(0.0, 0.10 * math.sin(k * 2.2), 0.26 * k) for k in t], [0.014 - 0.005 * k for k in t], sides=7, color=FUR)
    tail.save(f"{folder}/assets/models/cat_tail.obj")
    print("cat", body.triangles() + 4 * leg.triangles() + tail.triangles(), "triangles")


if __name__ == "__main__":
    cat(sys.argv[1])
