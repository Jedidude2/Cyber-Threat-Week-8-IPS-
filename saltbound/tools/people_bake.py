"""Flattens the sculpted bodies onto pictures: where each spot of the picture is on the body, how deep it lies in a crease,
and how much sky it sees. paint_people.py paints from these.

Everything is kept in one .npz for each sheet, so painting again is quick.
"""
import os
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from scipy.sparse import coo_matrix, diags
from scipy.spatial import cKDTree


def smoother(li, start, tot, count):
    """A matrix that moves every point to the middle of its neighbours."""
    a = li
    b = np.empty_like(li)
    b[:-1] = li[1:]
    b[start + tot - 1] = li[start]
    m = coo_matrix((np.ones(len(a) * 2), (np.r_[a, b], np.r_[b, a])), shape=(count, count)).tocsr()
    m.data[:] = 1
    return diags(1 / np.maximum(np.asarray(m.sum(1)).ravel(), 1)) @ m


def hollows(v, n, m, steps):
    """How far below its surroundings each point lies, in metres, looked at from closer and further away."""
    out, now, done = [], v.copy(), 0
    for s in steps:
        for _ in range(s - done):
            now = now * 0.35 + (m @ now) * 0.65
        done = s
        out.append(np.einsum("ij,ij->i", now - v, n))
    return out


def picture(size, polys, values, blank=np.nan):
    """Fills each polygon (places on the picture, 0 to 1, up is up) with its own value."""
    im = Image.new("F", (size, size), blank)
    d = ImageDraw.Draw(im)
    for p, x in zip(polys, values):
        d.polygon(p, fill=float(x))
    return np.asarray(im, np.float32).copy()


def spread(a, inside, far=None):
    """Fills what is outside with the nearest inside."""
    if inside.all():
        return a
    d, (y, x) = ndi.distance_transform_edt(~inside, return_indices=True)
    out = a[y, x]
    if far is not None:
        out[d > far] = 0
    return out


def bake(folder, name, faces_of, place, tile, size):
    """faces_of: set numbers. place: takes points and ways to the frame wanted. tile: moves corners on the flattened skin to the picture."""
    d = np.load(os.path.join(folder, name + "3.npz"))
    fine = np.load(os.path.join(folder, name + "1.npz"))
    pick = np.isin(d["set"], faces_of)
    start, tot = d["start"][pick], d["tot"][pick]
    corner = (start[:, None] + np.arange(4)[None])                    # every face here has four corners
    assert (tot == 4).all()
    li = d["li"][corner]
    used, f = np.unique(li, return_inverse=True)
    f = f.reshape(-1, 4)
    v, n = place(d["v"][used], False), place(d["n"][used], True)
    m = smoother(f.ravel(), np.arange(len(f)) * 4, np.full(len(f), 4), len(used))
    near, mid, wide = hollows(v, n, m, (10, 60, 400))
    dist, i = cKDTree(place(fine["v"], False)).query(v, k=4)
    ao = (fine["ao"][i] / np.maximum(dist, 1e-5)).sum(1) / (1 / np.maximum(dist, 1e-5)).sum(1)
    uv = d["uv"][corner]
    sheet = np.floor(uv[:, :, 0].mean(1)).astype(int)
    u = np.empty_like(uv)
    for t in np.unique(sheet):
        u[sheet == t] = tile(uv[sheet == t], t)
    spots = u * [size, -size] + [-0.5, size - 0.5]
    middle = spots.mean(1, keepdims=True)
    spots = middle + (spots - middle) * 1.12                           # a little over the edge, so no gaps are left between them
    polys = [[(float(x), float(y)) for x, y in p] for p in spots]
    maps = {}
    for title, a in [("near", near), ("mid", mid), ("wide", wide), ("ao", ao), *[("p" + "xyz"[k], v[:, k]) for k in range(3)], *[("n" + "xyz"[k], n[:, k]) for k in range(3)]]:
        maps[title] = picture(size, polys, a[f].mean(1))
    maps["set"] = picture(size, polys, d["set"][pick], -1).astype(np.int16)
    inside = maps["set"] >= 0
    for k in maps:
        if k != "set":
            maps[k] = spread(ndi.gaussian_filter(spread(maps[k], inside), 0.8), inside)
    maps["inside"] = inside
    maps["set"] = spread(maps["set"], inside)
    return maps
