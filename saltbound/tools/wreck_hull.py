"""The shape of the freighter's hull, from the flat transom at f = 0 to the raked stem at f = 70.5."""
import math
import numpy as np

DECK = 7.5      # the main deck, above the keel
POOP = 10.0     # the raised decks at the stern and the bow
SKIN = 0.10     # how thick the plating looks where it is torn
STERN_END, BOW_START = 38.0, 43.0   # where she broke

# half a slice through the hull at each station: twelve points from the keel to the main deck, then the raised deck edge
STATIONS = {
    0.0: [(0, 5.0), (1.2, 5.0), (2.2, 5.05), (3.0, 5.2), (3.5, 5.45), (3.85, 5.75), (4.05, 6.0), (4.2, 6.3), (4.3, 6.6), (4.36, 6.9), (4.4, 7.2), (4.42, 7.5), (4.5, 10.0)],
    2.5: [(0, 4.0), (1.0, 4.0), (2.0, 4.1), (2.9, 4.3), (3.6, 4.6), (4.1, 5.0), (4.45, 5.4), (4.65, 5.8), (4.78, 6.2), (4.87, 6.6), (4.93, 7.05), (4.96, 7.5), (5.0, 10.0)],
    5.45: [(0, 3.3), (0.6, 3.3), (1.4, 3.45), (2.3, 3.7), (3.2, 4.1), (3.95, 4.55), (4.45, 5.0), (4.8, 5.5), (5.0, 6.0), (5.12, 6.5), (5.2, 7.0), (5.25, 7.5), (5.27, 10.0)],
    5.55: [(0, 0), (0.28, 0), (0.30, 0.8), (0.34, 1.8), (0.6, 2.8), (1.6, 3.5), (3.0, 4.1), (4.2, 4.9), (4.85, 5.7), (5.1, 6.4), (5.2, 7.0), (5.25, 7.5), (5.27, 10.0)],
    8.5: [(0, 0), (0.6, 0), (0.9, 0.5), (1.35, 1.1), (2.1, 1.9), (3.1, 2.8), (4.1, 3.8), (4.8, 4.8), (5.15, 5.6), (5.3, 6.3), (5.38, 6.9), (5.42, 7.5), (5.42, 10.0)],
    12.0: [(0, 0), (1.8, 0), (2.5, 0.25), (3.2, 0.7), (3.9, 1.35), (4.5, 2.2), (4.95, 3.2), (5.2, 4.2), (5.35, 5.1), (5.43, 5.9), (5.47, 6.7), (5.5, 7.5), (5.5, 10.0)],
    17.0: [(0, 0), (3.2, 0), (3.95, 0.1), (4.55, 0.38), (5.0, 0.82), (5.28, 1.35), (5.42, 2.1), (5.5, 3.1), (5.5, 4.2), (5.5, 5.3), (5.5, 6.4), (5.5, 7.5), (5.5, 10.0)],
    22.0: [(0, 0), (4.0, 0), (4.45, 0.08), (4.87, 0.28), (5.2, 0.6), (5.42, 1.0), (5.5, 1.5), (5.5, 2.7), (5.5, 3.9), (5.5, 5.1), (5.5, 6.3), (5.5, 7.5), (5.5, 10.0)],
    50.0: [(0, 0), (4.0, 0), (4.45, 0.08), (4.87, 0.28), (5.2, 0.6), (5.42, 1.0), (5.5, 1.5), (5.5, 2.7), (5.5, 3.9), (5.5, 5.1), (5.5, 6.3), (5.5, 7.5), (5.5, 10.0)],
    56.0: [(0, 0), (2.2, 0), (2.8, 0.2), (3.3, 0.55), (3.7, 1.0), (4.05, 1.6), (4.35, 2.4), (4.6, 3.3), (4.8, 4.3), (4.95, 5.3), (5.1, 6.4), (5.2, 7.5), (5.38, 10.0)],
    61.0: [(0, 0), (0.5, 0), (0.9, 0.3), (1.25, 0.8), (1.6, 1.4), (1.95, 2.1), (2.3, 2.9), (2.65, 3.8), (3.0, 4.7), (3.35, 5.6), (3.7, 6.5), (4.05, 7.5), (4.6, 10.0)],
    65.0: [(0, 0.6), (0.12, 0.65), (0.2, 1.0), (0.32, 1.5), (0.48, 2.1), (0.66, 2.8), (0.88, 3.5), (1.12, 4.3), (1.4, 5.1), (1.7, 5.9), (2.05, 6.7), (2.4, 7.5), (3.2, 10.0)],
    68.0: [(0, 5.2), (0.05, 5.25), (0.1, 5.4), (0.16, 5.6), (0.23, 5.8), (0.31, 6.05), (0.4, 6.3), (0.5, 6.55), (0.6, 6.8), (0.7, 7.05), (0.8, 7.3), (0.9, 7.5), (1.9, 10.0)],
    70.4: [(0, 9.2), (0.02, 9.22), (0.03, 9.25), (0.04, 9.28), (0.05, 9.32), (0.06, 9.36), (0.08, 9.4), (0.1, 9.45), (0.12, 9.5), (0.14, 9.55), (0.17, 9.6), (0.2, 9.65), (0.35, 10.0)],
}
_f = np.array(sorted(STATIONS))
_p = np.array([STATIONS[f] for f in _f], float)


def _smooth(f):
    """Between stations the shape follows a curve that never overshoots."""
    f = float(np.clip(f, _f[0], _f[-1]))
    i = int(np.clip(np.searchsorted(_f, f) - 1, 0, len(_f) - 2))
    h = _f[i + 1] - _f[i]
    t = (f - _f[i]) / h

    def slope(k):
        if k <= 0 or k >= len(_f) - 1:
            return np.zeros_like(_p[0])
        a = (_p[k] - _p[k - 1]) / (_f[k] - _f[k - 1])
        b = (_p[k + 1] - _p[k]) / (_f[k + 1] - _f[k])
        return np.where(a * b > 0, 2 * a * b / np.where(np.abs(a + b) > 1e-9, a + b, 1), 0.0)
    m0, m1 = slope(i), slope(i + 1)
    return (2 * t ** 3 - 3 * t ** 2 + 1) * _p[i] + (t ** 3 - 2 * t ** 2 + t) * h * m0 + (-2 * t ** 3 + 3 * t ** 2) * _p[i + 1] + (t ** 3 - t ** 2) * h * m1


def section(f, top=DECK, inset=0.0):
    """Points (x, y) of one half slice, from the keel up to "top". inset moves them inwards, for the inside of the plating."""
    p = _smooth(f)
    if top <= DECK:
        p = p[:-1].copy()
        if top < DECK:
            p = _cut(p, top)
    else:
        t = (top - DECK) / (POOP - DECK)
        p = np.vstack([p[:-1], p[-2] * (1 - t) + p[-1] * t])
    if inset:
        d = np.gradient(p, axis=0)
        n = np.stack([-d[:, 1], d[:, 0]], 1)
        n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
        n[0] = (0, 1)
        p = p + n * inset
        p[:, 0] = np.maximum(p[:, 0], 0)
    return p


def _cut(p, top):
    k = int(np.searchsorted(p[:, 1], top))
    if k >= len(p):
        return p
    t = (top - p[k - 1, 1]) / max(p[k, 1] - p[k - 1, 1], 1e-9)
    return np.vstack([p[:k], p[k - 1] + (p[k] - p[k - 1]) * t])


def spaced(p, n, start=0.0):
    """The same line with n + 1 evenly spaced points. start leaves out what lies below that height."""
    if start > 0:
        k = int(np.searchsorted(p[:, 1], start))
        if 0 < k < len(p):
            t = (start - p[k - 1, 1]) / max(p[k, 1] - p[k - 1, 1], 1e-9)
            p = np.vstack([p[k - 1] + (p[k] - p[k - 1]) * t, p[k:]])
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    s = np.linspace(0, d[-1], n + 1)
    return np.stack([np.interp(s, d, p[:, 0]), np.interp(s, d, p[:, 1])], 1)


def half(f, y, inset=0.0):
    """How far it is from the middle of the ship to her side, at this station and height."""
    if y > DECK:
        a, b = section(f, POOP)[-2:]
        return a[0] + (b[0] - a[0]) * (y - DECK) / (POOP - DECK) - inset
    p = _smooth(f)[:-1]
    return float(np.interp(y, p[:, 1], p[:, 0])) - inset
