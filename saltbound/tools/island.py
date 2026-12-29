"""The shape of the home island, as a height function. Shared by the mesh and by everything placed on it."""
import numpy as np

SIZE = 128.0    # metres across
STEP = 0.8      # metres between points
FLOOR = -11.0   # depth of the sea bed further out
LAGOON = (14.0, 17.0)   # centre of the sheltered pool that will become the trophy pond
MOUTH = 62.0            # which way the lagoon opens to the sea, in degrees from +x towards +z


def _hash(ix, iz, seed):
    n = (ix * 374761393 + iz * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def noise(x, z, seed=0):
    x, z = np.asarray(x, float), np.asarray(z, float)
    ix, iz = np.floor(x).astype(np.int64), np.floor(z).astype(np.int64)
    fx, fz = x - ix, z - iz
    fx, fz = fx * fx * fx * (fx * (fx * 6 - 15) + 10), fz * fz * fz * (fz * (fz * 6 - 15) + 10)
    a, b = _hash(ix, iz, seed), _hash(ix + 1, iz, seed)
    c, d = _hash(ix, iz + 1, seed), _hash(ix + 1, iz + 1, seed)
    return (a * (1 - fx) + b * fx) * (1 - fz) + (c * (1 - fx) + d * fx) * fz


def fbm(x, z, octaves=4, seed=0):
    t, a, s = 0.0, 0.5, 0.0
    for i in range(octaves):
        t = t + a * noise(np.asarray(x) * 2 ** i, np.asarray(z) * 2 ** i, seed + i)
        s += a; a *= 0.5
    return t / s


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def height(x, z):
    """Height above sea level in metres: beach all round, a flat top to build on, a small hill, a lagoon."""
    x, z = np.asarray(x, float), np.asarray(z, float)
    wob = (fbm(x / 15 + 9, z / 15 + 3, 3, 5) - 0.5) * 10.0
    r = np.hypot((x + 3) / 1.32, z + 4) + wob                # longer than it is wide
    beach = 2.05 - 0.112 * r                                 # gentle sand
    flat = 1.95 + 0.30 * (fbm(x / 11, z / 11, 2, 21) - 0.5)  # the top is level enough to build on
    top = 1.15 * step(17.0, 10.5, r)
    h = np.where(beach + top > flat, flat + (beach + top - flat) * 0.16, beach + top)
    h = h + 3.1 * np.exp(-(np.hypot((x + 19) / 1.15, z + 9) / 6.4) ** 2)     # the hill at the back
    h = h - 0.42 * np.clip(r - 25, 0, None) ** 1.12          # deep drop-off
    # the lagoon: a pool, a sand spit round it, and one narrow way in
    lx, lz = x - LAGOON[0], z - LAGOON[1]
    d = np.hypot(lx, lz) + (fbm(x / 6 + 4, z / 6 + 1, 2, 33) - 0.5) * 2.6
    spit = 0.80 - 0.34 * np.clip(d - 11.4, 0, None) - 0.30 * np.clip(d - 17.5, 0, None) ** 1.25   # a beach you can walk out on
    h = np.maximum(h, spit)
    pool = -2.5 + 0.52 * (np.sqrt(np.clip(d - 3.6, 0, None) ** 2 + 0.6) - 0.77)   # an even bank all round, easy to climb
    h = np.minimum(h, pool)
    a = np.radians(MOUTH); along = lx * np.cos(a) + lz * np.sin(a); across = -lx * np.sin(a) + lz * np.cos(a)
    channel = step(3.6, 1.5, np.abs(across + 0.7 * np.sin(along * 0.5))) * step(4.0, 7.0, along)
    h = h + (np.minimum(h, -1.25) - h) * channel
    h = h + (fbm(x / 5, z / 5, 4, 2) - 0.5) * 0.50 * np.clip((h + 1.6) / 2.2, 0.15, 1)
    h = h + 0.09 * np.tanh(h / 0.16)      # a small lip at the waterline, so no wide sheets of ankle-deep water
    return np.maximum(h, FLOOR)


def soil(x, z):
    """0 is sand, 1 is soil and grass."""
    h = height(x, z)
    return np.clip((h - 1.42 + (fbm(np.asarray(x) / 3.2, np.asarray(z) / 3.2, 3, 11) - 0.5) * 1.3) / 0.6, 0, 1)
