"""make_wraps.py game      The turns of bandage that come round your left hand, one after the other, as three small models.
They fit the work glove of game/workshop/models/arm.glb, and are measured from the middle of an open palm (the "rest" grip)."""
import json, os, struct, sys
import numpy as np

game = sys.argv[1]
SEAT = np.array([0.016, 0.002, 0.060])   # from the wrist to the middle of the palm, see "rest" in grips.json
AROUND, WIDE = 28, 0.0095


def glove():
    d = open(os.path.join(game, "workshop", "models", "arm.glb"), "rb").read()
    n = struct.unpack("<I", d[12:16])[0]
    j, b = json.loads(d[20:20 + n]), d[28 + n:]

    def get(i, kind, size):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        o, step = v.get("byteOffset", 0) + a.get("byteOffset", 0), v.get("byteStride", 0) or np.dtype(kind).itemsize * size
        return np.stack([np.frombuffer(b, kind, size, o + k * step) for k in range(a["count"])])
    p = next(m for m in j["nodes"] if m["name"] == "work_gloves" and "mesh" in m)
    at = j["meshes"][p["mesh"]]["primitives"][0]["attributes"]
    names = [j["nodes"][k]["name"] for k in j["skins"][0]["joints"]]
    kinds = {5121: np.uint8, 5123: np.uint16, 5126: np.float32}
    v = get(at["POSITION"], np.float32, 3).astype(float)
    w = get(at["WEIGHTS_0"], kinds[j["accessors"][at["WEIGHTS_0"]]["componentType"]], 4).astype(float)
    k = get(at["JOINTS_0"], kinds[j["accessors"][at["JOINTS_0"]]["componentType"]], 4)
    thumb = np.isin(k, [i for i, x in enumerate(names) if x.startswith("Thumb")])
    return v[(w * thumb).sum(1) / w.sum(1) < 0.3]


def turn(v, middle, tilt, far, name):
    a = np.linspace(0, 2 * np.pi, AROUND + 1)
    out = np.stack([np.cos(a), np.sin(a)], 1)
    lie = middle - tilt * np.sin(a)
    # a cloth lies on what sticks out most, so take the furthest point in each direction, and smooth that a little
    reach = np.array([(v[np.abs(v[:, 2] - z) < 0.010][:, :2] @ o).max() for z, o in zip(lie, out)])
    for _ in range(2):
        reach[:-1] = reach[:-1] * 0.5 + (np.roll(reach[:-1], 1) + np.roll(reach[:-1], -1)) * 0.25
        reach[-1] = reach[0]
    slope = np.gradient(np.r_[reach[-3:-1], reach, reach[1:3]], a[1])[2:-2]
    side = np.stack([-out[:, 1], out[:, 0]], 1)
    rows = [(-WIDE, 0.0002), (-WIDE * 0.86, far), (0.0, far + 0.0004), (WIDE * 0.86, far), (WIDE, 0.0002)]
    p, uv, n = [], [], []
    along = np.r_[0, np.cumsum(np.linalg.norm(np.diff(out * reach[:, None] + side * slope[:, None], axis=0), axis=1))]
    for z, up in rows:
        ring = out * (reach + up)[:, None] + side * slope[:, None]
        for i in range(AROUND + 1):
            p.append([ring[i, 0], ring[i, 1], lie[i] + z])
            uv.append([along[i] / 0.32, 0.81 + 0.18 * (z + WIDE) / (2 * WIDE)])
            n.append([out[i, 0], out[i, 1], 0.9 * np.sign(z) if abs(z) > WIDE * 0.9 else 0.0])
    p, n = (np.array(p) + SEAT) * [-1, 1, 1], np.array(n) * [-1, 1, 1]      # it is the left hand
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    faces = []
    for r in range(len(rows) - 1):
        for i in range(AROUND):
            q = [r * (AROUND + 1) + i, r * (AROUND + 1) + i + 1, (r + 1) * (AROUND + 1) + i + 1, (r + 1) * (AROUND + 1) + i]
            faces += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
    faces = [f if np.cross(p[f[1]] - p[f[0]], p[f[2]] - p[f[0]]) @ n[f].mean(0) > 0 else f[::-1] for f in faces]
    with open(os.path.join(game, "assets", "models", name + ".obj"), "w") as f:
        f.write("# made by tools/make_wraps.py\n")
        f.writelines("v %.4f %.4f %.4f\n" % tuple(x) for x in p)
        f.writelines("vt %.4f %.4f\n" % tuple(x) for x in uv)
        f.writelines("vn %.3f %.3f %.3f\n" % tuple(x) for x in n)
        f.writelines("f %s\n" % " ".join("%d/%d/%d" % (k + 1, k + 1, k + 1) for k in t) for t in faces)
    print(name, len(faces), "triangles, from", p.min(0).round(3), "to", p.max(0).round(3))


v = glove()
for i, (middle, tilt, far) in enumerate(((-0.066, 0.012, 0.0016), (-0.076, 0.004, 0.0026), (-0.071, -0.006, 0.0036))):
    turn(v, middle, tilt, far, "bandage_wrap_%d" % (i + 1))
