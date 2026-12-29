"""What is inside the freighter Cormorant and round her: rooms, stairs, engine, cargo, furniture, the yellow cable and its lamps.

Same frame as tools/wreck_ship.py: x to starboard, y up from the keel, f forward from the stern.
"""
import math
import os
import random
import numpy as np
import wreck_gear
from wreck_kit import Part, at, bend, ring, turn, unit, wall
from wreck_hull import DECK, POOP, SKIN, half, section, spaced
from wreck_ship import (B_TOP, CASING, CEIL, CREAM, DARK, DECKRED, FUNNEL, FWD, GREEN, HATCH, HATCH1, HOLD, HOUSE, LINE, RED, ROOF, STAIR_B, STAIR_E, STAR, STEEL, TANK, UP, YELLOW,
                        bollards, chain, anchor, fins, ladder, link, rail, stairs)

CABLE = np.array([0.98, 0.74, 0.06])
BRASS = np.array([0.72, 0.50, 0.16])
VALVE = np.array([0.72, 0.13, 0.08])
CLOTH = np.array([0.52, 0.50, 0.42])

# ---------------------------------------------------------------- scanned things, cut down

# name: (model, triangles, smooth angle, parts to leave out). Models from the game itself start with "game:"
SCANS = {
    "bed": ("old_bed_frame", 1500, 50, ()), "desk": ("metal_office_desk", 1300, 35, ("tray",)), "radio": ("vintage_radio_transceiver", 3000, 40, ("morse", "cables")),
    "generator": ("portable_generator", 2600, 40, ()), "switchboard": ("utility_box_02", 900, 35, ()),
    "shelves": ("steel_frame_shelves_03", 1300, 35, ("drawer_02",)), "tools": ("metal_tool_chest", 1100, 40, ()), "stove": ("electric_stove", 1300, 35, ("hinge",)),
    "stool": ("metal_stool_01", 420, 45, ()), "compressor": ("old_military_compressor", 2600, 40, ()), "suitcase": ("vintage_suitcase", 800, 40, ("_02_",)),
    "extinguisher": ("korean_fire_extinguisher_01", 600, 45, ()), "army_crate": ("wooden_military_crate", 900, 35, ()),
    "barrel_steel": ("game:barrel_steel", 420, 40, ()), "barrel_red": ("game:barrel_red", 420, 40, ()), "crate_wood": ("game:crate_wood", 700, 35, ()), "container": ("game:container", 1212, 30, ()),
    "boulder_a": ("game:boulder_a", 700, 60, ()), "boulder_b": ("game:boulder_b", 700, 60, ()), "boulder_c": ("game:boulder_c", 520, 60, ()), "tyre": ("game:tyre", 400, 40, ()),
}
_kept = {}


def scan(name, src):
    """One scanned thing, standing on y = 0 in the middle of its floor, as a Part."""
    if name in _kept:
        return _kept[name]
    model, tris, angle, skip = SCANS[name]
    store = os.path.join(src, "..", "wreck_cache")
    os.makedirs(store, exist_ok=True)
    path = os.path.join(store, "%s_%d_%d.npz" % (name, tris, angle))
    if os.path.exists(path):
        d = np.load(path)
        v, n, t, f = d["v"], d["n"], d["t"], d["f"]
    else:
        import bpy
        bpy.ops.wm.read_factory_settings(use_empty=True)
        if model.startswith("game:"):
            bpy.ops.wm.obj_import(filepath=os.path.join(os.path.dirname(os.path.abspath(__file__)), "../game/assets/models", model[5:] + ".obj"), forward_axis="NEGATIVE_Z", up_axis="Y")
        else:
            bpy.ops.import_scene.gltf(filepath=os.path.join(src, model, model + ".gltf"))
        keep = [o for o in bpy.context.scene.objects if o.type == "MESH" and not any(k in o.name for k in skip)]
        for o in bpy.context.scene.objects:
            o.select_set(o in keep)
        bpy.context.view_layer.objects.active = keep[0]
        bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
        if len(keep) > 1:
            bpy.ops.object.join()
        ob = bpy.context.view_layer.objects.active
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        ob.data.calc_loop_triangles()
        before = len(ob.data.loop_triangles)
        if before > tris:
            mod = ob.modifiers.new("cut", "DECIMATE")
            mod.ratio = tris / before
            mod.use_collapse_triangulate = True
            bpy.ops.object.modifier_apply(modifier=mod.name)
        if ob.data.has_custom_normals:
            bpy.ops.mesh.customdata_custom_splitnormals_clear()
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle))
        me = ob.data
        me.calc_loop_triangles()
        L = np.empty(len(me.loop_triangles) * 3, int); me.loop_triangles.foreach_get("loops", L)
        co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
        vi = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", vi)
        no = np.empty(len(me.loops) * 3); me.corner_normals.foreach_get("vector", no); no = no.reshape(-1, 3)
        uv = np.empty(len(me.loops) * 2); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
        flip = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1)   # Blender's up is z
        v, n, t = flip(co[vi[L]]), flip(no[L]), np.stack([uv[L][:, 0], 1 - uv[L][:, 1]], 1)
        key = np.round(np.concatenate([v * 2000, n * 60, t * 4000], 1)).astype(np.int64)
        _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
        v, n, t, f = v[first], n[first], t[first], back.ravel().reshape(-1, 3)
        np.savez(path, v=v, n=n, t=t, f=f)
        print("   cut %s from %d to %d triangles, %s m" % (name, before, len(f), np.round(v.max(0) - v.min(0), 2)))
    lo, hi = v.min(0), v.max(0)
    v = v - np.array([(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2])
    p = Part()
    p.add(v, n, t, f, (1, 1, 1), 0.0)
    p.size = hi - lo
    _kept[name] = p
    return p


class Fit:
    """Puts things into the ship."""

    def __init__(self, s, src, rng):
        self.s, self.src, self.rng = s, src, rng

    def thing(self, where, name, x, y, f, spin=0.0, size=1.0, m=None, tint=(1, 1, 1), solid=True, shrink=0.92, paint=None):
        """Stands a scanned thing on a floor. spin is in degrees. m turns it further, for things that fell over."""
        p = scan(name, self.src)
        r = turn("y", spin) if m is None else np.asarray(m) @ turn("y", spin)
        k = np.ones(3) * np.asarray(size, float)
        self.s.part(where, "thing_" + (paint or name)).merge(p, r @ np.diag(k), at(x, y, f), np.asarray(tint, float))
        if solid:
            body = "sea" if where.startswith("sea") else ("bow" if where.startswith("bow") else "stern")
            z = p.size * k
            self.s.solid(body).box(z * np.array([shrink, 1, shrink]), at(x, y, f) + r @ np.array([0, z[1] / 2, 0]), r)

    def pipe(self, where, pts, r=0.05, colour=STEEL, age=0.5, collars=1.6, round_off=0.16):
        p = self.s.part(where)
        line = bend(pts, max(round_off, r * 2), 3)
        p.tube(line, r, 7 if r > 0.04 else 5, colour, age, caps=False)
        if collars:
            d = 0.0
            for a, b in zip([np.asarray(q, float) for q in pts][:-1], [np.asarray(q, float) for q in pts][1:]):
                l = np.linalg.norm(b - a)
                w = unit(b - a)
                for k in range(int(l / collars)):
                    c = a + w * (collars * (k + 0.5))
                    p.tube([c - w * 0.022, c + w * 0.022], r * 1.55, 7, np.asarray(colour) * 0.85, min(1, age + 0.1))

    def wheel(self, where, c, n, r=0.16, colour=VALVE, stem=0.16):
        """A hand wheel on a valve, facing n."""
        p = self.s.part(where)
        n = unit(n); c = np.asarray(c, float)
        p.tube([c - n * stem, c + n * 0.02], 0.022, 5, STEEL, 0.5)
        p.lathe([(0.0, -0.09), (0.085, -0.07), (0.095, 0.0), (0.085, 0.07), (0.0, 0.09)], 8, None, c - n * stem, STEEL * 0.9, 0.6)
        q = ring(c, n, r, 12)
        p.tube(q, 0.017, 5, colour, 0.35, loop=True)
        for k in range(0, 12, 3):
            p.tube([c, q[k]], 0.010, 4, colour, 0.35, caps=False)

    def door(self, where, hinge, open_deg, wide=1.15, high=1.95, colour=HOUSE * 0.85, solid=False, m0=None):
        """A steel door on its hinge line. open_deg 0 lies along +f."""
        p = self.s.part(where)
        m = turn("y", open_deg)
        d = m @ FWD
        n = np.cross(d, UP)
        c = np.asarray(hinge, float) + d * wide / 2 + UP * (high / 2 + 0.03)
        b = np.stack([d, UP, n], 1)
        p.box((wide, high, 0.045), c, b, colour, 0.42, 0.7)
        for s in (1, -1):
            for y in (-0.55, 0.05, 0.6):
                p.box((wide * 0.8, 0.05, 0.02), c + UP * y * high / 1.95 + n * 0.03 * s, b, colour * 0.9, 0.5, 9)
            p.tube(ring(c + UP * (high / 2 - 0.42) + n * 0.03 * s, n, 0.15, 12), 0.02, 5, colour * 0.7, 0.5, loop=True)
            p.tube([c + d * (wide / 2 - 0.12) + n * 0.02 * s, c + d * (wide / 2 - 0.12) + n * 0.08 * s, c + d * (wide / 2 - 0.30) + n * 0.09 * s], 0.014, 5, BRASS, 0.4)
        if solid:
            self.s.solid("stern").box((wide, high, 0.06), c, b)

    def frame(self, where, x0, f0, x1, f1, y, high=2.06, colour=HOUSE * 0.75, thick=0.16):
        """The raised edge round a doorway between two points on the floor."""
        p = self.s.part(where)
        a, b = at(x0, y, f0), at(x1, y, f1)
        d = unit(b - a); n = np.cross(d, UP); m = np.stack([d, UP, n], 1)
        for q in (a, b):
            p.box((0.05, high, thick), q + UP * high / 2, m, colour, 0.5, 1.0)
        p.box((np.linalg.norm(b - a) + 0.05, 0.05, thick), (a + b) / 2 + UP * high, m, colour, 0.5, 1.0)
        p.box((np.linalg.norm(b - a), 0.035, thick), (a + b) / 2 + UP * 0.02, m, colour, 0.6, 1.0)

    def cage_lamp(self, c, n, along, strong=1.0, where="stern_lamps"):
        """A lamp in a wire cage, screwed to something. n is the way it hangs off the wall."""
        s = self.s
        c = np.asarray(c, float); n = unit(n)
        t = unit(np.cross(n, [0.0, 0.0, 1.0] if abs(n[2]) < 0.9 else [1.0, 0, 0])); b = np.cross(n, t)
        m = np.stack([t, n, b], 1)
        p = s.part(where)
        p.lathe([(0.085, 0.0), (0.085, 0.035), (0.062, 0.05), (0.062, 0.075)], 8, m, c, CABLE * 0.85, 0.25)
        g = Part()
        g.lathe([(0.044, 0.07), (0.052, 0.11), (0.046, 0.165), (0.026, 0.195), (0.0, 0.203)], 8, None, (0, 0, 0), (1, 1, 1), along, 80)
        s.part(where, "lamp").merge(g, m, c)
        for k in range(4):
            a = math.pi * k / 4
            u = t * math.cos(a) + b * math.sin(a)
            p.tube([c + u * 0.072 + n * 0.06, c + u * 0.074 + n * 0.15, c + u * 0.045 + n * 0.215, c - u * 0.045 + n * 0.215, c - u * 0.074 + n * 0.15, c - u * 0.072 + n * 0.06][: 6 if k < 2 else 3], 0.0055, 3, DARK * 1.6, 0.3, caps=False)
        p.tube(ring(c + n * 0.13, n, 0.075, 8), 0.0055, 3, DARK * 1.6, 0.3, loop=True)
        s.lamps.append((c + n * 0.24, along, strong))


def lash(p, a, b, sag=0.0, r=0.028, colour=CABLE, n=5):
    a, b = np.asarray(a, float), np.asarray(b, float)
    p.tube([a + (b - a) * t - UP * sag * 4 * t * (1 - t) for t in np.linspace(0, 1, n)], r, 5, colour, 0.12, caps=False)


# ---------------------------------------------------------------- everything

def fill(s, src, place, bank):
    rng = random.Random(41)
    w = Fit(s, src, rng)
    crew(s, w, rng)
    deckhouse(s, w, rng)
    bridge(s, w, rng)
    engine(s, w, rng)
    hold(s, w, rng)
    cable(s, w)
    wreck_gear.fill(s, w)
    sea(s, w, rng, place, bank)
    weeds(s, rng, place)
    return s


def dado(P, low=GREEN, high=CREAM, base=DECK, line=1.15):
    y = P[..., 1]
    c = np.where((y < base + line)[..., None], low, high)
    return c


def crew(s, w, rng):
    """The corridor under the stern deck, with the mess, three cabins, and the way down to the engine room."""
    p, so = s.part("crew"), s.solid("stern")
    h = POOP - 0.1 - DECK
    paint = lambda P, front: dado(P)
    say = dict(age=0.40, cell=0.62, paint=paint)
    port = [(12.9 - 9.0, 0.02, 14.2 - 9.0, 2.06), (17.3 - 9.0, 0.02, 18.6 - 9.0, 2.06)]
    star = [(13.2 - 9.0, 0.02, 14.4 - 9.0, 2.06), (15.7 - 9.0, 0.02, 16.9 - 9.0, 2.06), (18.1 - 9.0, 0.02, 19.3 - 9.0, 2.06)]
    wall(p, so, at(-0.84, DECK, 20.0), -FWD, UP, 11.0, h, 0.08, [(11.0 - b, y0, 11.0 - a, y1) for a, y0, b, y1 in port], **say)
    wall(p, so, at(0.84, DECK, 9.0), FWD, UP, 11.0, h, 0.08, star, **say)
    wall(p, so, at(0.84, DECK, 9.0), -STAR, UP, 1.68, h, 0.08, **say)
    for f in (9.2, 16.2):
        wall(p, so, at(-0.88, DECK, f), -STAR, UP, 4.5, h, 0.07, **say)
    for f in (12.6, 15.06, 17.53):
        wall(p, so, at(5.40, DECK, f), -STAR, UP, 4.52, h, 0.07, **say)
    for x, f0, f1 in ((-0.84, 12.9, 14.2), (-0.84, 17.3, 18.6), (0.84, 13.2, 14.4), (0.84, 15.7, 16.9), (0.84, 18.1, 19.3)):
        w.frame("crew", x, f0, x, f1, DECK)
    w.door("crew", at(0.93, DECK, 13.2), -62, 1.1)
    w.door("crew", at(0.93, DECK, 19.3), -96, 1.1)
    w.door("crew", at(-0.95, DECK, 14.25), 12, 1.2)
    w.door("crew", at(-0.95, DECK, 17.25), 176, 0.95)
    # down from the deckhouse
    stairs(s, "crew", "stern", (-0.75, 0.75), 9.1, POOP, 12.5, DECK, 11, DECKRED * 0.9, YELLOW * 0.9)
    wall(p, so, at(0.8, DECK, 11.5), -STAR, UP, 1.6, 0.72, 0.05, **say)
    # hand rails, pipes and trays along the ceiling
    for x in (-0.76, 0.76):
        for f0, f1 in (((12.7, 12.85), (14.3, 17.2), (18.7, 19.9)) if x < 0 else ((12.7, 13.15), (14.5, 15.65), (17.0, 18.05))):
            if f1 - f0 > 0.6:
                p.tube([at(x, DECK + 1.0, f0), at(x, DECK + 1.0, f1)], 0.020, 5, BRASS * 0.8, 0.35)
    for x, r, c in ((-0.58, 0.055, LINE * 0.8), (-0.44, 0.035, VALVE), (-0.33, 0.028, STEEL)):
        w.pipe("crew", [at(x, POOP - 0.27, 12.5), at(x, POOP - 0.27, 19.95)], r, c, 0.45, 1.5)
    p.box((0.16, 0.04, 7.4), at(0.62, POOP - 0.24, 16.25), color=STEEL, age=0.55)
    # the mess: tables and benches bolted down, a counter with a stove
    for f in (11.0, 14.95):
        x = -3.6 if f < 12 else -3.4
        p.box((1.9, 0.05, 0.80), at(x, DECK + 0.76, f), color=np.array([0.55, 0.30, 0.17]), age=0.20)
        so.box((1.9, 0.10, 0.80), at(x, DECK + 0.74, f))
        for k in (-0.65, 0.65):
            p.tube([at(x + k, DECK, f), at(x + k, DECK + 0.74, f)], 0.045, 7, STEEL, 0.55)
        for d in (-0.72, 0.72):
            if f + d > 15.9 or f + d < 9.6:
                continue
            p.box((1.8, 0.05, 0.30), at(x, DECK + 0.44, f + d), color=np.array([0.50, 0.27, 0.15]), age=0.25)
            for k in (-0.7, 0.7):
                p.tube([at(x + k, DECK, f + d), at(x + k, DECK + 0.43, f + d)], 0.032, 6, STEEL, 0.55)
    p.box((0.62, 0.90, 2.1), at(-1.25, DECK + 0.45, 10.45), color=STEEL * 1.25, age=0.35)
    p.box((0.68, 0.04, 2.2), at(-1.25, DECK + 0.92, 10.45), color=STEEL * 1.5, age=0.25)
    so.box((0.66, 0.92, 2.1), at(-1.25, DECK + 0.46, 10.45))
    for f in (9.8, 10.45, 11.1):
        p.box((0.03, 0.60, 0.52), at(-1.58, DECK + 0.45, f), color=STEEL * 1.1, age=0.4, cell=9)
    w.thing("crew", "stove", -2.1, DECK, 9.62, 180, 1.0)
    for k, (x, f) in enumerate(((-4.5, 13.2), (-2.4, 13.4))):
        w.thing("crew", "stool", x, DECK + 0.16, f, 30 + 70 * k, 0.9, turn("z", 90) @ turn("y", 40 * k), solid=False)
    for x in (-3.0, -3.5, -4.0):   # mugs still on their hooks
        p.lathe([(0.035, 0), (0.04, 0.09), (0.034, 0.09), (0.03, 0.01)], 7, turn("z", 80), at(x, DECK + 1.55, 9.32), LINE, 0.1)
    p.box((2.4, 0.03, 0.22), at(-3.6, DECK + 1.68, 9.36), color=STEEL, age=0.4)
    # cabins: a bed on the high side, tall lockers, somebody's things
    for i, (f0, f1) in enumerate(((12.6, 15.06), (15.06, 17.53), (17.53, 20.0))):
        mid = (f0 + f1) / 2
        w.thing("crew", "bed", 4.62, DECK, mid + 0.02, 0, 1.0)
        p.box((0.84, 0.16, 1.86), at(4.60, DECK + 0.50, mid), turn("z", [2, -6, 3][i]), CLOTH * [1.0, 0.85, 0.95][i], 0.12)
        p.box((0.80, 0.05, 1.10), at(4.55, DECK + 0.60, mid + 0.35), turn("z", -4) @ turn("y", 5), np.array([[0.20, 0.27, 0.36], [0.45, 0.18, 0.13], [0.24, 0.32, 0.22]][i]), 0.10)
        p.box((0.46, 0.12, 0.34), at(4.6, DECK + 0.66, mid - 0.72), turn("y", 12), LINE * 0.9, 0.12)
        porthole_in(s, "crew", at(half(mid, DECK + 1.5, SKIN) - 0.02, DECK + 1.5, mid + (0.1 if i != 1 else -0.4)), -STAR)
    w.thing("crew", "extinguisher", 0.66, DECK + 0.45, 17.6, 90, 1.0, solid=False)
    # the room with the stairs down
    x0, f0, x1, f1 = STAIR_E
    rail(s, "crew", [at(x1 + 0.05, DECK, 16.3), at(x1 + 0.05, DECK, 17.2)], colour=YELLOW)
    rail(s, "crew", [at(x0 - 0.05, DECK, 16.3), at(x0 - 0.05, DECK, 19.6)], colour=YELLOW, solid=False)
    w.pipe("crew", [at(-5.0, DECK, 19.7), at(-5.0, POOP - 0.3, 19.7), at(-1.2, POOP - 0.3, 19.7)], 0.07, LINE * 0.8, 0.5)
    w.wheel("crew", at(-4.72, DECK + 1.3, 19.7), (1, 0, 0), 0.15)
    s.spot("LootLocker1", 1.34, DECK, 12.92, turn=0)      # back against the aft wall of the first cabin, facing forward
    s.spot("LootLocker2", 1.34, DECK, 15.38, turn=0)
    s.spot("LootLocker3", 1.86, DECK, 15.38, turn=0)
    s.spot("LootLocker4", 3.2, DECK, 17.85, turn=0)
    s.spot("LootBench", -4.55, DECK, 15.75, turn=180)
    s.spot("TreasureSpotCabin", 2.35, DECK + 0.02, 19.55)


def porthole_in(s, where, c, n, r=0.24):
    """A porthole from inside, with daylight behind it."""
    n = unit(n)
    t = unit(np.cross(UP, n))
    m = np.stack([t, n, np.cross(t, n)], 1)
    s.part(where).lathe([(r * 0.95, 0.0), (r * 0.98, 0.05), (r * 1.22, 0.06), (r * 1.34, 0.03), (r * 1.36, -0.02)], 14, m, c, BRASS * 0.7, 0.45, 25)
    g = np.array(ring((0, 0.02, 0), (0, 1, 0), r * 0.97, 14))
    q = Part()
    k = len(g); o = np.arange(k)
    f = np.stack([np.full(k, k), (o + 1) % k, o], 1)
    if np.dot(np.cross(g[1] - g[0], -g[0]), (0, 1, 0)) < 0:
        f = f[:, ::-1]
    q.add(np.vstack([g, [[0, 0.02, 0]]]), np.tile([0, 1.0, 0], (k + 1, 1)), np.vstack([g[:, [0, 2]] / r, [[0, 0]]]), f, (1, 1, 1), 0)
    s.part(where, "daylight").merge(q, m, c)


def deckhouse(s, w, rng):
    """The lobby at the top of the stairs, and the captain's cabin in front of it."""
    p, so = s.part("lobby"), s.solid("stern")
    h = B_TOP - 0.1 - POOP
    paint = lambda P, front: dado(P, GREEN * 0.95, CREAM, POOP)
    wall(p, so, at(3.56, POOP, 13.4), -STAR, UP, 7.12, h, 0.07, [(3.56 - 2.65, 0.02, 3.56 - 1.4, 2.06)], age=0.34, cell=0.7, paint=paint)
    w.frame("lobby", 1.4, 13.4, 2.65, 13.4, POOP)
    w.door("lobby", at(1.42, POOP, 13.5), 18, 1.15)
    rail(s, "lobby", [at(0.86, POOP, 9.15), at(0.86, POOP, 12.36), at(-0.86, POOP, 12.36), at(-0.86, POOP, 9.15)], colour=YELLOW)
    # linings, so the rooms have a painted inside of their own
    for x, n in ((3.555, -1), (-3.555, 1)):
        P = np.array([[at(x, y, f) for y in np.linspace(POOP, B_TOP - 0.1, 5)] for f in np.linspace(8.05, 19.95, 19)])
        p.sheet(P, np.stack([-P[..., 2], P[..., 1]], -1), dado(P, GREEN * 0.95, CREAM, POOP), 0.36, out=(n, 0, 0))
        for f in (9.6, 11.6, 14.9, 16.8, 18.7):
            porthole_in(s, "lobby", at(x + n * 0.005, POOP + 1.5, f), (n, 0, 0))
    P = np.array([[at(x, y, 19.95) for y in np.linspace(POOP, B_TOP - 0.1, 5)] for x in np.linspace(-3.55, 3.55, 12)])
    p.sheet(P, P[..., [0, 1]], dado(P, GREEN * 0.95, CREAM, POOP), 0.36, out=(0, 0, 1))
    P = np.array([[at(x, B_TOP - 0.105, f) for x in np.linspace(-3.55, 3.55, 9)] for f in np.linspace(8.05, 19.95, 17)])
    p.sheet(P, P[..., [0, 2]], CEIL, 0.34, out=(0, -1, 0))
    for x0, x1 in ((-3.55, -0.82), (0.82, 3.55)):
        P = np.array([[at(x, POOP + 0.006, f) for x in np.linspace(x0, x1, 5)] for f in np.linspace(8.05, 13.36, 9)])
        p.sheet(P, P[..., [0, 2]], DECKRED * 0.95, 0.40, out=(0, 1, 0))
    P = np.array([[at(x, POOP + 0.006, f) for x in np.linspace(-3.55, 3.55, 9)] for f in np.linspace(12.32, 19.95, 12)])
    p.sheet(P, P[..., [0, 2]], DECKRED * 0.95, 0.40, out=(0, 1, 0))
    w.thing("lobby", "shelves", -3.15, POOP, 11.4, 90, (0.9, 0.93, 0.8))
    w.thing("lobby", "extinguisher", 3.3, POOP + 0.1, 8.5, 20, 1.0, solid=False)
    for i, f in enumerate((8.7, 9.0, 9.3)):   # coats on their hooks
        p.tube([at(-3.5, POOP + 1.75, f), at(-3.38, POOP + 1.78, f)], 0.012, 4, BRASS, 0.3)
        q = at(-3.42, POOP + 1.25, f)
        for k in (1, -1):
            P = np.array([[q + np.array([0.10 * math.sin(a) * (0.6 + 0.6 * t) + 0.02, 0.48 - 0.95 * t - 0.05 * abs(a), 0.17 * math.cos(a) * (0.55 + 0.5 * t)]) for a in np.linspace(-0.2, 3.3, 6)] for t in np.linspace(0, 1, 5)])
            p.sheet(P, None, [np.array([0.85, 0.62, 0.10]), np.array([0.16, 0.24, 0.30]), np.array([0.70, 0.22, 0.10])][i], 0.10, out=(k, 0, 0))
    # the captain's cabin
    w.thing("lobby", "bed", 3.0, POOP, 18.5, 0, 1.0)
    p.box((0.84, 0.16, 1.86), at(2.98, POOP + 0.50, 18.5), turn("z", 2), CLOTH * 1.1, 0.10)
    p.box((0.86, 0.05, 1.15), at(2.96, POOP + 0.60, 18.85), turn("y", -4), np.array([0.42, 0.14, 0.12]), 0.08)
    w.thing("lobby", "desk", -1.3, POOP, 19.42, 180, (1.0, 1.0, 1.0))
    w.thing("lobby", "stool", -1.1, POOP + 0.17, 17.6, 0, 1.0, turn("x", 88) @ turn("z", 30), solid=False)
    w.thing("lobby", "suitcase", 0.7, POOP + 0.02, 18.9, 24, 1.0, solid=False)
    p.box((1.5, 1.95, 0.42), at(-2.7, POOP + 0.98, 13.68), color=np.array([0.45, 0.25, 0.14]), age=0.15)      # a wardrobe
    so.box((1.5, 1.95, 0.42), at(-2.7, POOP + 0.98, 13.68))
    for k in (-0.38, 0.38):
        p.box((0.70, 1.8, 0.03), at(-2.7 + k, POOP + 0.98, 13.90), color=np.array([0.52, 0.29, 0.16]), age=0.12, cell=9)
    for i in range(7):   # charts and papers that slid to the low side
        a = at(-3.3 + 0.35 * rng.random(), POOP + 0.012 + 0.002 * i, 15.0 + 0.5 * i + rng.random() * 0.3)
        m = turn("y", rng.uniform(0, 180))
        q = [a + m @ np.array(k) for k in ((-0.21, 0, 0.15), (0.21, 0, 0.15), (0.21, 0, -0.15), (-0.21, 0, -0.15))]
        p.flat(*q, color=LINE * 1.1, age=0.05, cell=9)
    s.spot("LootDesk", -3.05, POOP, 17.0, turn=-90)
    s.spot("LootLocker5", -3.2, POOP, 8.42, turn=0)
    s.spot("LootLocker6", -2.68, POOP, 8.42, turn=0)
    s.spot("Torch", 1.35, POOP + 1.32, 8.10)
    s.spot("TreasureSpot2", -0.55, POOP + 0.80, 19.4)


def bridge(s, w, rng):
    """The sealed room at the top: the wheel, the chart table, the radio."""
    p, so = s.part("bridge"), s.solid("stern")
    y0 = B_TOP
    P = np.array([[at(x, y0 + 0.006, f) for x in np.linspace(-4.14, 4.14, 11)] for f in np.linspace(12.76, 19.64, 11)])
    p.sheet(P, P[..., [0, 2]], np.array([0.24, 0.30, 0.26]), 0.18, out=(0, 1, 0))
    P = np.array([[at(x, ROOF - 0.105, f) for x in np.linspace(-4.14, 4.14, 11)] for f in np.linspace(12.76, 19.64, 11)])
    p.sheet(P, P[..., [0, 2]], CREAM, 0.20, out=(0, -1, 0))
    wood = np.array([0.50, 0.26, 0.13])
    # the console under the front windows
    p.box((6.2, 0.86, 0.62), at(0.2, y0 + 0.43, 19.25), color=GREEN * 0.8, age=0.22)
    P = np.array([[at(x, y, f) for (y, f) in ((y0 + 0.86, 18.90), (y0 + 1.02, 19.58))] for x in np.linspace(-2.95, 3.35, 9)])
    p.sheet(P, None, STEEL * 0.9, 0.15, out=(0, 1, 0.3))
    so.box((6.2, 0.98, 0.66), at(0.2, y0 + 0.49, 19.27))
    for i, x in enumerate((-2.5, -2.0, -1.5, -0.95, 1.95, 2.45, 2.95)):   # dials
        t = 0.45
        c = at(x, y0 + 0.86 + 0.16 * t + 0.012, 18.90 + 0.68 * t)
        n = unit((0, 0.68, 0.16))
        m = np.stack([STAR, n, np.cross(STAR, n)], 1)
        p.lathe([(0.0, 0.004), (0.085, 0.004), (0.09, 0.02), (0.11, 0.02), (0.115, 0.0)], 12, m, c, [BRASS, LINE, BRASS, LINE, BRASS, LINE, BRASS][i], 0.08, 25)
        p.box((0.012, 0.008, 0.075), c + n * 0.014 + m @ np.array([0.02, 0, -0.02]), m @ turn("y", 50 * i), VALVE, 0.0, 9)
    # the wheel on its pedestal
    c = at(0.2, y0 + 1.02, 18.05)
    p.lathe([(0.30, 0), (0.30, 0.04), (0.13, 0.10), (0.11, 0.80), (0.15, 0.86), (0.15, 1.06), (0.0, 1.08)], 12, None, at(0.2, y0, 18.25), BRASS * 0.75, 0.16)
    so.box((0.34, 1.05, 0.34), at(0.2, y0 + 0.52, 18.25))
    p.tube([c + FWD * 0.2, c - FWD * 0.03], 0.05, 8, BRASS, 0.15)
    p.tube(ring(c, FWD, 0.38, 20), 0.028, 6, wood, 0.08, loop=True)
    p.tube(ring(c, FWD, 0.30, 20), 0.010, 4, BRASS, 0.08, loop=True)
    for k in range(8):
        a = math.pi * k / 4 + 0.2
        d = STAR * math.cos(a) + UP * math.sin(a)
        p.tube([c + d * 0.05, c + d * 0.36, c + d * 0.40, c + d * 0.47, c + d * 0.53], [0.016, 0.014, 0.012, 0.020, 0.012], 5, wood, 0.08)
    p.lathe([(0.0, -0.05), (0.075, -0.045), (0.08, 0.045), (0.0, 0.05)], 10, turn("x", 90), c, BRASS, 0.08)
    # engine telegraph
    t = at(1.35, y0, 18.35)
    p.lathe([(0.17, 0), (0.17, 0.03), (0.06, 0.07), (0.055, 0.86), (0.09, 0.90)], 10, None, t, BRASS * 0.9, 0.14)
    p.lathe([(0.0, -0.07), (0.19, -0.07), (0.20, 0.0), (0.19, 0.07), (0.0, 0.07)], 16, turn("z", 90), t + UP * 1.06, BRASS, 0.10)
    p.lathe([(0.0, 0.0), (0.155, 0.0)], 16, turn("z", 90), t + UP * 1.06 + STAR * -0.074, LINE, 0.05)
    for k in (-1, 1):
        p.tube([t + UP * 1.06 + STAR * 0.09 * k, t + UP * 1.22 + STAR * 0.10 * k + FWD * -0.10, t + UP * 1.30 + STAR * 0.10 * k + FWD * -0.14], [0.012, 0.012, 0.020], 5, BRASS, 0.1)
    so.box((0.34, 1.2, 0.34), t + UP * 0.6)
    # binnacle
    b = at(0.2, y0, 18.72)
    p.lathe([(0.10, 0.98), (0.17, 1.02), (0.19, 1.10), (0.17, 1.20), (0.10, 1.27), (0.0, 1.29)], 12, None, b, BRASS, 0.10)
    # the chart table, along the port wall
    x, f = -3.38, 15.3
    p.box((1.30, 0.80, 2.3), at(x, y0 + 0.40, f), color=wood * 0.95, age=0.10)
    p.box((1.44, 0.05, 2.46), at(x + 0.02, y0 + 0.845, f), color=wood * 1.15, age=0.06)
    so.box((1.42, 0.88, 2.4), at(x, y0 + 0.44, f))
    for i in range(3):
        for k in (-0.56, 0.56):
            p.box((0.02, 0.19, 1.04), at(x + 0.655, y0 + 0.20 + 0.25 * i, f + k), color=wood * 1.2, age=0.08, cell=9)
            p.tube([at(x + 0.675, y0 + 0.20 + 0.25 * i, f + k - 0.09), at(x + 0.70, y0 + 0.20 + 0.25 * i, f + k), at(x + 0.675, y0 + 0.20 + 0.25 * i, f + k + 0.09)], 0.009, 4, BRASS, 0.1)
    q = at(x, y0 + 0.876, f)
    p.flat(q + np.array([-0.55, 0, 0.95]), q + np.array([0.50, 0, 0.95]), q + np.array([0.50, 0, -0.70]), q + np.array([-0.55, 0, -0.70]), np.array([0.72, 0.78, 0.70]), 0.05, 9)
    # a shelf for the radio, high side
    p.box((0.52, 0.04, 1.5), at(3.86, y0 + 0.95, 14.2), color=wood, age=0.1)
    for k in (13.6, 14.8):
        p.tube([at(4.1, y0 + 0.65, k), at(3.66, y0 + 0.93, k)], 0.016, 4, STEEL, 0.3)
    so.box((0.52, 0.10, 1.5), at(3.86, y0 + 0.93, 14.2))
    w.thing("bridge", "radio", 3.86, y0 + 0.97, 14.25, -90, 1.25, solid=False)
    # the captain's chair
    c = at(2.35, y0, 17.0)
    p.lathe([(0.26, 0), (0.26, 0.03), (0.05, 0.07), (0.05, 0.60)], 10, None, c, STEEL, 0.25)
    p.box((0.56, 0.12, 0.54), c + UP * 0.66, turn("y", 14), np.array([0.34, 0.14, 0.10]), 0.12)
    p.box((0.54, 0.66, 0.10), c + UP * 1.05 + turn("y", 14) @ np.array([0, 0, 0.27]), turn("y", 14) @ turn("x", -8), np.array([0.34, 0.14, 0.10]), 0.12)
    for k in (-0.31, 0.31):
        p.box((0.06, 0.05, 0.40), c + UP * 0.88 + turn("y", 14) @ np.array([k, 0, 0.02]), turn("y", 14), DARK, 0.15, 9)
    so.box((0.6, 1.3, 0.6), c + UP * 0.65)
    # flags in their pigeon holes, pipes, and a clock that stopped
    for i in range(4):
        for j in range(3):
            a = at(-3.1 + 0.27 * i, y0 + 1.42 + 0.22 * j, 12.86)
            p.box((0.24, 0.19, 0.18), a, None, wood * (0.7 + 0.1 * ((i + j) % 2)), 0.1, 9, skip="+z")
            p.box((0.16, 0.11, 0.10), a + FWD * 0.06, None, [VALVE, LINE, YELLOW, np.array([0.12, 0.25, 0.45])][(i * 2 + j) % 4], 0.03, 9)
    p.lathe([(0.0, 0.03), (0.13, 0.03), (0.135, 0.05), (0.16, 0.05), (0.165, 0.0)], 14, turn("x", -90), at(-1.0, y0 + 1.75, 12.76), BRASS, 0.08, 25)
    w.pipe("bridge", [at(-4.0, ROOF - 0.22, 13.0), at(4.0, ROOF - 0.22, 13.0)], 0.03, CREAM * 0.9, 0.2, 0)
    s.spot("Chart", x, y0 + 0.88, f, turn=0)
    s.spot("Radio", 3.86, y0 + 1.1, 14.25)
    s.spot("Door", 0.95, y0, 12.7, wide=1.25, high=2.04)
    s.spot("Lock", 2.55, y0 + 1.35, 12.62)
    s.spot("TreasureSpot4", 3.0, y0 + 0.02, 18.6)
    s.spot("LootLocker7", 3.95, y0, 16.55, turn=90)
    for i, (x, f) in enumerate(((-3.3, 15.2), (0.2, 17.6), (3.6, 14.6), (2.4, 18.6), (-2.2, 18.8))):
        s.spot("BridgeLamp%d" % (i + 1), x, ROOF - 0.12, f)


def engine(s, w, rng):
    """The engine room. Everything in it is under water."""
    p, so = s.part("engine"), s.solid("stern")
    wall(p, so, at(5.36, TANK - 0.1, 20.0), -STAR, UP, 10.72, DECK - TANK, 0.09, [(5.36 - 3.25, 0.12, 5.36 - 1.95, 2.26)], CREAM * 0.9, HOLD, 0.45, 0.8, paint=lambda P, front: dado(P, GREEN * 0.9, CREAM * 0.92, TANK, 2.3) if front else np.broadcast_to(HOLD, P.shape))
    w.frame("engine", 1.95, 20.0, 3.25, 20.0, TANK, 2.16)
    w.door("engine", at(3.3, TANK, 19.88), 252, 1.2, 2.0)
    stairs(s, "engine", "stern", (-3.3, -1.8), 19.4, DECK, 12.6, TANK, 22, STEEL * 0.8, YELLOW)
    # the main engine, six cylinders
    sea_green = np.array([0.28, 0.46, 0.38])
    f0, f1 = 8.7, 15.3
    mid = (f0 + f1) / 2
    p.box((2.2, 0.42, f1 - f0 + 0.3), at(0, TANK + 0.21, mid), color=DARK * 1.3, age=0.6)
    p.box((1.75, 1.25, f1 - f0), at(0, TANK + 1.04, mid), color=sea_green, age=0.35, cell=0.8)
    p.box((1.35, 0.95, f1 - f0 - 0.2), at(0, TANK + 2.14, mid), color=sea_green * 1.08, age=0.32, cell=0.8)
    so.box((2.2, 1.7, f1 - f0 + 0.3), at(0, TANK + 0.85, mid))
    so.box((1.7, 1.7, f1 - f0), at(0, TANK + 2.5, mid))
    for i in range(6):
        f = f0 + 0.62 + i * 1.07
        for sd in (1, -1):
            p.box((0.05, 0.72, 0.74), at(sd * 0.90, TANK + 1.02, f), color=sea_green * 0.85, age=0.35, cell=9)
            for y in (-0.28, 0.28):
                for z in (-0.29, 0.29):
                    p.box((0.05, 0.06, 0.06), at(sd * 0.935, TANK + 1.02 + y, f + z), turn("x", 45), BRASS * 0.7, 0.4, 9)
        p.lathe([(0.44, 0.0), (0.44, 0.34), (0.36, 0.42), (0.36, 0.52), (0.0, 0.54)], 12, None, at(0, TANK + 2.6, f), sea_green * 0.92, 0.35)
        p.box((0.60, 0.22, 0.30), at(0, TANK + 3.22, f), color=VALVE, age=0.3, cell=9)
        for x in (-0.16, 0.16):
            p.tube([at(x, TANK + 3.3, f), at(x, TANK + 3.52, f)], 0.035, 5, STEEL * 1.3, 0.35)
            p.tube([at(0.60 * np.sign(x), TANK + 1.7, f + 0.2), at(0.52 * np.sign(x), TANK + 3.25, f + 0.2)], 0.024, 5, STEEL * 1.3, 0.3)
        w.pipe("engine", [at(0.35, TANK + 2.9, f - 0.15), at(0.85, TANK + 2.95, f - 0.15), at(0.98, TANK + 3.12, f - 0.15)], 0.095, RED * 0.8, 0.6, 0)
        w.pipe("engine", [at(-0.4, TANK + 2.75, f + 0.1), at(-0.82, TANK + 2.65, f + 0.1), at(-0.82, TANK + 2.0, f + 0.1)], 0.028, BRASS, 0.3, 0)
    p.tube([at(0.98, TANK + 3.18, f0 - 0.2), at(0.98, TANK + 3.18, f1 - 0.2)], 0.21, 10, RED * 0.75, 0.62)
    w.pipe("engine", [at(0.98, TANK + 3.18, f0 - 0.1), at(0.98, TANK + 3.25, 7.7), at(-1.0, TANK + 5.1, 6.7), at(-2.75, TANK + 5.4, 6.0), at(-2.85, DECK + 4.6, 5.85)], 0.24, RED * 0.7, 0.65, 1.3, 0.6)   # the exhaust goes up the casing
    p.tube([at(-0.98, TANK + 1.9, f0 + 0.1), at(-0.98, TANK + 1.9, f1 - 0.1)], 0.09, 8, LINE * 0.7, 0.4)
    # flywheel, shaft and the thrust block
    p.lathe([(0.0, -0.17), (0.92, -0.17), (0.95, -0.13), (0.95, 0.13), (0.92, 0.17), (0.0, 0.17)], 22, turn("x", 90), at(0, 2.15, 8.25), DARK * 1.5, 0.5)
    for k in range(6):
        a = k * math.pi / 3
        p.lathe([(0.0, 0.0), (0.12, 0.0), (0.12, 0.02), (0.0, 0.02)], 8, turn("x", 90), at(0.55 * math.cos(a), 2.15 + 0.55 * math.sin(a), 8.05), DARK * 0.6, 0.3)
    p.tube([at(0, 2.15, 8.1), at(0, 2.15, 5.6)], 0.17, 10, STEEL * 1.2, 0.35)
    p.box((0.9, 1.0, 0.55), at(0, TANK + 0.55, 6.9), color=sea_green * 0.9, age=0.4)
    so.box((1.9, 1.95, 0.6), at(0, 2.1, 8.25)); so.box((0.9, 1.3, 2.4), at(0, 1.75, 6.8))
    # a grating to stand on beside the heads, and across the front
    grate(s, "engine", 1.55, 2.65, 8.4, 16.9, 4.45)
    grate(s, "engine", -1.5, 1.55, 15.9, 16.9, 4.45)
    rail(s, "engine", [at(2.65, 4.45, 8.4), at(2.65, 4.45, 13.0)], colour=YELLOW, solid=False)
    rail(s, "engine", [at(-1.5, 4.45, 15.9), at(1.5, 4.45, 15.9)], colour=YELLOW, solid=False)
    ladder(s, "engine", at(2.1, TANK, 8.2), at(2.1, 5.4, 8.2), STAR, 0.42, YELLOW)
    # beside it: switchboards, tanks, a compressor, a bench
    for i, f in enumerate((12.0, 13.05)):
        w.thing("engine", "switchboard", 4.62, TANK, f, -90, (1.12, 1.55, 0.85), tint=(1.0, 1.05, 1.0))
    p.lathe([(0.0, 0.0), (0.50, 0.05), (0.58, 0.20), (0.58, 2.3), (0.50, 2.45), (0.0, 2.52)], 14, None, at(-3.75, TANK + 0.15, 8.9), GREEN, 0.45)
    p.lathe([(0.0, 0.0), (0.50, 0.05), (0.58, 0.20), (0.58, 2.3), (0.50, 2.45), (0.0, 2.52)], 14, None, at(-4.05, TANK + 0.15, 10.4), GREEN * 1.05, 0.5)
    so.box((1.1, 2.6, 2.6), at(-3.9, TANK + 1.4, 9.65))
    w.thing("engine", "compressor", 3.45, TANK, 9.3, 0, 1.05)
    w.thing("engine", "tools", 4.2, TANK + 0.9, 17.35, 90, 1.0, solid=False)
    p.box((0.72, 0.07, 2.0), at(4.2, TANK + 0.86, 17.9), color=np.array([0.42, 0.24, 0.14]), age=0.3)
    so.box((0.72, 0.9, 2.0), at(4.2, TANK + 0.45, 17.9))
    for f in (17.0, 18.8):
        for x in (3.9, 4.5):
            p.tube([at(x, TANK, f), at(x, TANK + 0.84, f)], 0.03, 5, STEEL, 0.5)
    for x, f in ((-2.5, 18.7), (-4.0, 13.4)):   # pumps
        p.lathe([(0.26, 0), (0.26, 0.35), (0.18, 0.45), (0.18, 0.95), (0.10, 1.0), (0.0, 1.02)], 10, None, at(x, TANK, f), VALVE * 0.8, 0.45)
        so.box((0.5, 1.0, 0.5), at(x, TANK + 0.5, f))
    # pipes everywhere
    for i, (y, r, c) in enumerate(((5.9, 0.10, LINE * 0.75), (5.6, 0.07, VALVE), (5.35, 0.05, STEEL * 1.2), (3.2, 0.08, GREEN * 1.2))):
        for sd in (1, -1):
            pts = [at(sd * (half(f, y, SKIN) - 0.30 - r), y, f) for f in (8.6, 11.0, 14.0, 17.0, 19.8)]
            if sd < 0 and i == 3:
                continue
            w.pipe("engine", pts, r, c, 0.5, 2.0)
    w.pipe("engine", [at(4.9, 5.35, 15.6), at(3.4, 5.6, 15.6), at(1.3, 5.6, 15.6), at(0.5, TANK + 3.4, 15.4)], 0.06, STEEL * 1.2, 0.5, 1.2)
    w.pipe("engine", [at(-4.9, 5.9, 11.8), at(-3.9, 5.9, 11.8), at(-3.9, TANK + 2.6, 10.6)], 0.09, LINE * 0.75, 0.5, 1.2)
    w.pipe("engine", [at(-2.5, TANK + 0.9, 18.7), at(-2.5, 3.9, 18.7), at(-4.8, 3.9, 18.7)], 0.07, GREEN * 1.2, 0.5, 1.2)
    w.pipe("engine", [at(-4.0, TANK + 0.8, 13.4), at(-4.0, 3.0, 13.4), at(-4.85, 3.0, 13.4)], 0.07, GREEN * 1.2, 0.5, 1.2)
    for c, n, r in ((at(-4.4, 3.9, 18.4), (0, 0, 1.0), 0.18), (at(-3.6, 3.0, 13.4), (1.0, 0, 0), 0.15), (at(4.35, 5.6, 16.6), (-1.0, 0, 0), 0.16), (at(4.4, 3.2, 10.9), (-1.0, 0, 0), 0.2), (at(-4.4, 5.9, 12.6), (1.0, 0, 0), 0.2)):
        w.wheel("engine", c, n, r)
    for f in (14.8, 15.8):
        w.thing("engine", "barrel_red" if f < 15 else "barrel_steel", -4.15, TANK, f, 30 * f, 1.0)
    w.thing("engine", "barrel_steel", -3.6, TANK + 0.3, 6.9, 0, 1.0, turn("z", 90) @ turn("y", 20))
    # rungs up the casing, where there is air
    ladder(s, "engine", at(-1.28, DECK - 1.2, 6.9), at(-1.28, DECK + 3.9, 6.9), FWD, 0.42, YELLOW)
    s.spot("Breaker", 4.40, TANK + 1.75, 14.35, turn=-90)
    s.spot("TreasureSpot3", -1.9, TANK + 0.02, 6.3)
    s.spot("LootTools", 4.2, TANK + 0.90, 18.35, turn=90)
    s.spot("LootLocker8", 4.55, TANK, 11.0, turn=90)


def grate(s, where, x0, x1, f0, f1, y):
    """A walkway of flat bars. Light falls through it."""
    p = s.part(where)
    for x in (x0, x1):
        p.box((0.05, 0.12, f1 - f0), at(x, y - 0.06, (f0 + f1) / 2), color=YELLOW * 0.8, age=0.5, cell=1.2)
    n = int((f1 - f0) / 0.16)
    for i in range(n + 1):
        f = f0 + (f1 - f0) * i / n
        p.box((x1 - x0, 0.045, 0.012), at((x0 + x1) / 2, y - 0.03, f), color=STEEL * 0.9, age=0.65, cell=3, skip="+x-x-y")
    for x in np.arange(x0 + 0.27, x1 - 0.1, 0.27):
        p.box((0.02, 0.03, f1 - f0), at(x, y - 0.045, (f0 + f1) / 2), color=STEEL * 0.8, age=0.65, cell=3, skip="+z-z-y")
    s.solid("stern").box((x1 - x0, 0.08, f1 - f0), at((x0 + x1) / 2, y - 0.04, (f0 + f1) / 2))


def hold(s, w, rng):
    """Cargo that slid to the low side, the hatch covers, and the piece of deck that comes down."""
    p, so = s.part("hold"), s.solid("stern")
    low = turn("z", -7)
    w.thing("hold", "container", -3.1, TANK + 0.12, 25.4, 86, (0.62, 0.95, 0.95), turn("z", 5), paint="paint_teal")
    w.thing("hold", "container", -2.6, TANK + 0.32, 31.6, 74, (0.80, 0.95, 0.95), turn("z", 13) @ turn("x", 4), paint="paint_red")
    w.thing("hold", "army_crate", -1.2, TANK, 22.4, 12, 1.15)
    w.thing("hold", "army_crate", -1.35, TANK + 0.50, 22.5, -20, 1.15)
    w.thing("hold", "crate_wood", -2.6, TANK, 21.6, 80, 1.4)
    w.thing("hold", "crate_wood", -3.9, TANK, 21.9, 95, 1.5)
    w.thing("hold", "crate_wood", -3.3, TANK + 0.66, 21.8, 70, 1.4)
    w.thing("hold", "crate_wood", 0.35, TANK, 29.2, 35, 1.45)
    w.thing("hold", "army_crate", 3.4, TANK, 32.7, 65, 1.15)
    for i, (x, f, lie) in enumerate(((-0.4, 26.6, 0), (-0.9, 27.4, 1), (1.7, 24.5, 1), (4.0, 33.7, 1), (4.3, 31.8, 0), (4.45, 32.5, 0), (-0.6, 21.2, 0), (4.2, 35.2, 1))):
        k = "barrel_red" if i % 3 == 0 else "barrel_steel"
        w.thing("hold", k, x, TANK + (0.29 if lie else 0), f, 50 * i, 1.0, turn("z", 90) @ turn("y", 35 * i) if lie else turn("z", -3))
    # boards and pipes that floated about and settled
    for i in range(9):
        a = at(rng.uniform(-1.5, 4.2), TANK + 0.04 + 0.02 * i, rng.uniform(22, 36))
        p.box((rng.uniform(0.16, 0.3), 0.04, rng.uniform(1.2, 2.8)), a, turn("y", rng.uniform(0, 180)) @ turn("x", rng.uniform(-2, 2)), np.array([0.44, 0.27, 0.16]) * rng.uniform(0.7, 1.1), 0.2, 1.4)
    for a, b, r in ((at(3.9, TANK + 0.1, 30.2), at(1.8, TANK + 0.1, 35.6), 0.07), (at(4.4, TANK + 0.12, 29.8), at(2.6, TANK + 0.2, 35.9), 0.09)):
        p.tube([a, b], r, 7, STEEL, 0.75)
    # a cargo hook on its chain, and slings
    chain(p, [at(0.9, DECK - 0.4, 24.2), at(0.95, 4.6, 24.25)], 0.022)
    p.tube(bend([at(0.95, 4.55, 24.25), at(0.95, 4.3, 24.25), at(1.10, 4.12, 24.25), at(0.92, 4.02, 24.25), at(0.82, 4.16, 24.25)], 0.08), [0.03] * 16 + [0.012], 6, YELLOW, 0.4)
    # hatch covers: steel slabs across the opening. The third and the fourth let light through
    x0, f0, x1, f1 = HATCH
    y = DECK + 0.85 + 0.13
    paint = DECKRED * 0.9

    def slab(part, a, b, m=None, lift=0.0, holes=(), solid="stern", x=0.0):
        m = np.eye(3) if m is None else m
        c = at(x, y + lift, (a + b) / 2)
        wide, long = 2 * 3.42, (b - a) - 0.03
        q = Part()
        z = _Boxes()
        wall(q, z, at(-wide / 2, 0, 0) + np.array([0, 0, long / 2]), STAR, FWD, wide, long, 0.10, holes, paint, HOLD, 0.62, 0.8)
        for k in np.arange(-wide / 2 + 0.4, wide / 2, 1.2):
            q.box((0.05, 0.16, long - 0.1), (k, -0.12, 0), color=HOLD, age=0.65, cell=1.2, skip="+y")
        q.box((wide, 0.20, 0.04), (0, -0.08, long / 2 - 0.02), color=paint, age=0.65, cell=1.2)
        q.box((wide, 0.20, 0.04), (0, -0.08, -long / 2 + 0.02), color=paint, age=0.65, cell=1.2)
        for k in (-2.6, 2.6):
            q.tube(ring((k, 0.09, 0), (0, 0, 1), 0.09, 8), 0.018, 4, DARK, 0.6, loop=True)
        s.part(part).merge(q, m, c)
        for size, move, r in z.boxes:
            s.solid(solid).box(size, m @ move + c, m @ r)
    slab("stern_top", 23.0, 25.2)
    slab("hatch", 25.2, 27.4, solid="hatch")
    slab("hatch", 27.4, 29.6, turn("y", 2.0), 0.03, solid="hatch")
    slab("stern_top", 29.95, 32.0, turn("y", -5) @ turn("z", 2.5), 0.10, [(1.2, 0.55, 1.75, 1.35), (3.9, 0.3, 4.3, 0.95), (5.0, 1.1, 5.45, 1.6)])
    slab("stern_top", 32.0, 34.1, turn("y", 1), 0.02, [(0.8, 0.7, 1.15, 1.4), (2.6, 0.2, 3.25, 0.75)])
    # the torn piece of deck that hangs over the door from the engine room, and later drops across it
    q = s.part("loose_fall")
    wall(q, None, np.array([-1.35, -1.45, 0.0]), STAR, UP, 2.7, 2.9, 0.06, (), HOLD * 1.1, HOLD, 0.75, 0.8)
    for k in (-0.95, 0.0, 0.95):
        q.box((0.12, 2.9, 0.03), (k, 0, 0.16), color=HOLD * 1.15, age=0.7, cell=1.2)
        q.box((0.03, 2.9, 0.16), (k, 0, 0.09), color=HOLD, age=0.72, cell=1.2)
    edge = [np.array([x, yy, 0.0]) for x in np.linspace(-1.3, 1.3, 7) for yy in (-1.45, 1.45)]
    fins(s, "loose_fall", edge, [np.array([0.1 * rng.uniform(-1, 1), np.sign(e[1]), rng.uniform(-0.3, 0.3)]) for e in edge], rng, 12, 0.7, HOLD)
    q.tube([(-1.7, 1.2, 0.3), (1.9, -0.9, 0.42)], 0.09, 7, STEEL, 0.75)
    q.tube([(-1.5, -1.0, 0.32), (1.7, 0.4, 0.45)], 0.07, 7, RED, 0.7)
    s.spot("FallBefore", 2.6, 6.75, 21.7, turn=[-78.0, 0.0, 6.0])
    s.spot("FallAfter", 2.62, TANK + 1.38, 20.42, turn=[-9.0, 0.0, 3.0])
    s.spot("FuseBox", 5.18, TANK + 2.35, 27.5, turn=90)
    s.spot("Fuse", 2.9, TANK, 24.0)
    s.spot("TreasureSpot1", -4.6, TANK + 0.1, 28.9)
    s.spot("LootCrate1", 1.6, TANK, 21.6, turn=8)
    s.spot("LootCrate2", 2.3, TANK, 31.0, turn=-30)
    s.spot("LootCrate3", -0.2, TANK, 24.6, turn=70)
    # torn edges where she broke: plates, frames, pipes and wires reaching out over the gap
    edge, out = [], []
    for side in (1, -1):
        for x, yy in spaced(section(37.6, DECK), 16):
            edge.append(at(side * x, yy, 37.5)); out.append(unit((side * 0.25, 0.05 * (yy - 4), -1.0)))
    for x in np.linspace(-5, 5, 11):
        edge.append(at(x, DECK - 0.05, 37.0)); out.append(unit((0.05 * x, -0.3, -1.0)))
    fins(s, "stern_out", edge, out, rng, 40, 1.7)
    for x, yy, l, d in ((-4.6, 6.2, 2.0, -0.7), (4.7, 5.4, 1.5, -0.4), (4.9, 3.0, 1.8, 0.2), (-2.0, 7.1, 2.4, -1.0), (1.4, 7.15, 1.6, -0.6)):
        a = at(x, yy, 35.5)
        s.part("stern_out").tube(bend([a, a + FWD * 1.9, a + FWD * (1.9 + l) + UP * d], 0.4), 0.055, 6, STEEL, 0.75)
    for x, l in ((-3.5, 2.6), (-0.6, 1.8), (0.9, 3.1), (3.2, 2.2)):
        a = at(x, DECK - 0.12, 37.2)
        s.part("stern_out").tube([a, a + FWD * 0.35 - UP * 0.2, a + FWD * 0.5 - UP * l * 0.6, a + FWD * 0.42 + STAR * 0.2 - UP * l], 0.022, 4, DARK, 0.2, caps=False)
    # and the same on the other half
    edge, out = [], []
    for side in (1, -1):
        for x, yy in spaced(section(43.5, DECK), 16):
            edge.append(at(side * x, yy, 43.6)); out.append(unit((side * 0.25, 0.05 * (yy - 4), 1.0)))
    fins(s, "bow_out", edge, out, rng, 34, 1.6)
    w.thing("bow_in", "crate_wood", 2.2, TANK, 53.6, 20, 1.5)
    w.thing("bow_in", "crate_wood", 1.2, TANK, 54.2, 75, 1.4)
    w.thing("bow_in", "barrel_steel", 3.2, TANK, 52.4, 0, 1.0)
    w.thing("bow_in", "barrel_red", 0.2, TANK + 0.29, 52.6, 0, 1.0, turn("z", 90) @ turn("y", 50))
    s.spot("LootCrate4", 2.9, TANK, 51.0, turn=30, half="bow")


class _Boxes:
    def __init__(self):
        self.boxes = []

    def box(self, size, move, m=None):
        self.boxes.append((np.asarray(size, float), np.asarray(move, float), np.eye(3) if m is None else np.asarray(m, float)))


# ---------------------------------------------------------------- the yellow cable

# Where it runs, stretch by stretch. A lamp hangs at every point that has a direction with it.
def cable(s, w):
    U, D, X, Y = (0, 1, 0), (0, -1, 0), (1, 0, 0), (-1, 0, 0)
    c = POOP - 0.14
    runs = [
        [   # from the generator to the junction in the corridor
            (2.55, POOP + 0.60, 2.35), (1.62, POOP + 0.10, 2.75), (1.5, POOP + 0.05, 3.9), (1.15, POOP + 0.05, 5.6), (0.98, POOP + 0.05, 7.4), (0.92, POOP + 0.3, 7.92),
            (0.92, POOP + 1.55, 7.92, (0, 0, 1)), (0.5, B_TOP - 0.16, 7.93), (0.5, B_TOP - 0.16, 8.2), (0.72, B_TOP - 0.15, 9.6, D), (0.73, POOP + 0.62, 11.2), (0.76, POOP - 0.45, 12.45, Y),
            (0.74, c - 0.04, 13.0), (0.74, c - 0.06, 14.35, D), (0.76, c - 0.3, 14.95), (0.76, DECK + 1.62, 15.05)],
        [   # from the junction, along the corridor and down the stairs to the switchboard
            (0.76, DECK + 1.62, 15.45), (0.76, c - 0.3, 15.55), (0.74, c - 0.06, 16.0), (0.74, c - 0.06, 17.35, D), (0.72, c - 0.06, 19.75), (0.0, c - 0.06, 19.9, D), (-0.78, c - 0.06, 19.85), (-1.6, c - 0.05, 19.85),
            (-3.42, c - 0.3, 19.7, X), (-3.42, DECK - 0.35, 19.3), (-3.42, 6.1, 17.6, X), (-3.42, 4.5, 15.9), (-3.42, 3.2, 14.6, X), (-3.3, TANK + 0.25, 13.6), (-2.2, TANK + 0.10, 16.2),
            (-0.6, TANK + 0.10, 16.9), (0.0, TANK + 0.45, 17.0, U), (1.6, TANK + 0.10, 16.9), (3.2, TANK + 0.10, 16.1), (4.72, TANK + 0.3, 15.6), (4.78, TANK + 2.75, 15.45, Y), (4.72, TANK + 2.75, 14.75), (4.62, TANK + 2.15, 14.62)],
        [   # from the switchboard through the bulkhead to the fuse box
            (4.62, TANK + 2.15, 14.10), (4.80, TANK + 3.05, 14.0), (4.86, 5.0, 14.6), (4.92, 5.0, 16.6, Y), (4.92, 5.0, 19.0), (3.6, 4.2, 19.86), (2.6, TANK + 2.45, 19.87, (0, 0, 1)), (2.6, TANK + 2.28, 19.95), (2.6, TANK + 2.28, 20.12),
            (3.0, TANK + 2.6, 20.2), (4.5, 4.4, 20.7), (5.18, 4.5, 21.6, Y), (5.18, 4.45, 24.2, Y), (5.18, 4.4, 26.6), (5.18, TANK + 2.95, 27.0)],
        [   # from the fuse box, up out of the hatch and round to the bridge door
            (5.18, TANK + 2.95, 28.0), (5.18, 5.2, 28.4), (5.10, 6.3, 28.6, Y), (4.4, 7.12, 28.7), (3.45, 7.05, 28.2), (3.36, 7.7, 27.4, Y), (3.36, 8.30, 25.6), (3.40, 8.42, 24.1, U), (3.42, 8.2, 22.9), (3.6, DECK + 0.08, 22.4),
            (3.65, DECK + 0.08, 20.6), (3.62, DECK + 0.3, 20.08), (3.62, POOP - 0.35, 20.08, (0, 0, -1)), (3.62, POOP + 0.12, 20.10), (3.64, POOP + 1.9, 20.10, (0, 0, -1)), (3.72, B_TOP - 0.2, 19.95), (4.28, B_TOP + 0.10, 19.6),
            (4.30, B_TOP + 0.85, 18.0, X), (4.30, B_TOP + 0.92, 15.4, X), (4.30, B_TOP + 0.90, 13.0), (4.24, B_TOP + 1.2, 12.58), (3.4, B_TOP + 2.24, 12.60, (0, 0, 1)), (2.62, B_TOP + 2.2, 12.60), (2.55, B_TOP + 1.55, 12.61)],
    ]
    total = sum(np.linalg.norm(at(*b[:3]) - at(*a[:3])) for r in runs for a, b in zip(r[:-1], r[1:]))
    p, d = s.part("stern_lamps"), 0.0
    out = dict(length=float(total), stretches=[])
    for i, r in enumerate(runs):
        start = d
        pts = [at(*q[:3]) for q in r]
        line = bend(pts, 0.14, 3)
        p.tube(line, 0.030, 5, CABLE, 0.10, caps=False)
        for a, b, q in zip(pts[:-1], pts[1:], r[1:]):
            d += np.linalg.norm(b - a)
            if len(q) > 3:
                w.cage_lamp(b, q[3], d / total)
            for k in range(1, int(np.linalg.norm(b - a) / 0.9) + 1):   # clips
                c0 = a + (b - a) * k / (int(np.linalg.norm(b - a) / 0.9) + 1)
                t = unit(b - a)
                p.tube([c0 - t * 0.018, c0 + t * 0.018], 0.040, 5, DARK * 1.8, 0.2)
        d += 1e-6
        out["stretches"].append(dict(start=float(start / total), end=float(d / total), points=[[float(v) for v in q] for q in line]))
    s.cable = out
    s.spot("Junction", 0.80, DECK + 1.62, 15.25, turn=90)
    s.spot("PlugRest", -2.6, DECK + 0.06, 13.55)
    s.spot("PlugHook", 0.76, DECK + 1.2, 15.62)
    s.spot("Generator", 2.95, POOP + 0.02, 1.95, turn=-90)
    for q, along, strong in (((2.6, POOP + 2.0, 2.0), 0.012, 0.8),):
        w.cage_lamp(at(*q), D, along, strong)
    # an old lamp in every room that shares the cable's power, so the whole wreck wakes up as you go
    a1, a2, a3 = (out["stretches"][k]["end"] for k in range(3))
    for x, y, f, n, along, strong in ((-3.2, POOP - 0.14, 12.6, D, a1 + 0.02, 1.0), (3.0, POOP - 0.14, 13.8, D, a1 + 0.008, 0.7), (3.0, POOP - 0.14, 18.8, D, a1 + 0.05, 0.7), (-2.6, B_TOP - 0.13, 16.8, D, a1 * 0.62, 0.8),
                                      (-1.9, DECK - 0.33, 9.6, D, a2 - 0.02, 1.0), (0.2, DECK - 0.33, 13.4, D, a2 - 0.03, 1.1), (3.6, DECK - 0.33, 11.0, D, a2 - 0.012, 1.0)):
        w.cage_lamp(at(x, y, f), n, along, strong)


# ---------------------------------------------------------------- the sea bed

def sea(s, w, rng, place, bank):
    """What spilled out when she broke."""
    m, t = place["stern"]
    world = lambda x, f: (m @ np.array([x, 0, -f]) + t)

    def lay(name, x, f, spin, size, tilt=(0, 0), sink=0.15, paint=None, tint=(1, 1, 1), solid=True):
        q = world(x, f)
        y = float(bank(q[0], q[2]))
        w.thing("sea_things", name, q[0], max(y, -11.03) - sink, -q[2], spin, size, turn("x", tilt[0]) @ turn("z", tilt[1]), tint, solid, paint=paint)
        return np.array([q[0], y, q[2]])
    lay("container", 5.5, 42.5, 20, 1.0, (4, -8), 0.5, "paint_yellow")
    lay("container", -8.5, 41.0, 112, 1.0, (-6, 14), 0.6, "paint_red")
    lay("container", -13.5, 48.0, 65, 1.0, (3, 4), 0.35, "paint_teal")
    lay("container", 13.0, 47.0, 150, 1.0, (0, 9), 0.6, "paint_teal")
    for i, (x, f, k) in enumerate(((1.0, 41.5, "barrel_red"), (-2.4, 42.6, "barrel_steel"), (-1.6, 43.2, "barrel_steel"), (8.4, 38.0, "barrel_steel"), (-9.5, 34.6, "barrel_red"), (9.6, 44.0, "barrel_red"), (-15.5, 43.0, "barrel_steel"))):
        lay(k, x, f, 40 * i, 1.0, (90 if i % 2 else 8, 25 * i), 0.10)
    for i, (x, f) in enumerate(((3.0, 40.6), (-5.0, 45.6), (-6.0, 46.4), (10.8, 41.2))):
        lay("crate_wood", x, f, 55 * i, 1.4, (6, -8 + 5 * i), 0.18)
    for i, (x, f, k, z) in enumerate(((-9.0, 26.0, "boulder_a", 1.5), (-11.0, 22.0, "boulder_b", 1.2), (-10.0, 30.0, "boulder_c", 1.7), (9.8, 27.0, "boulder_b", 1.5), (9.0, 14.0, "boulder_a", 1.7), (11.5, 18.0, "boulder_c", 1.6),
                                      (-9.5, 12.0, "boulder_c", 2.0), (-8.0, 4.0, "boulder_b", 1.1), (7.5, 50.0, "boulder_a", 1.3), (-12.0, 52.0, "boulder_c", 1.8), (0.5, -5.0, "boulder_a", 1.1))):
        lay(k, x, f, 77 * i, z, (0, 0), 0.35 * z)
    for i, (x, f) in enumerate(((-7.6, 18.0), (7.6, 21.0), (-4.0, 40.2))):
        lay("tyre", x, f, 50 * i, 1.5, (80, 10), -0.2, solid=False)
    # a plate and some frames lying flat
    p = s.part("sea_steel")
    for x, f, a, b, spin in ((-3.0, 46.5, 3.0, 2.2, 20), (6.5, 45.0, 2.4, 3.4, 70), (-11.0, 38.0, 2.6, 2.0, 130)):
        q = world(x, f)
        q[1] = float(bank(q[0], q[2])) + 0.10
        r = turn("y", spin) @ turn("x", rng.uniform(-8, 8)) @ turn("z", rng.uniform(-8, 8))
        P = np.array([[q + r @ np.array([(u - 0.5) * a + rng.uniform(-0.12, 0.12), 0.16 * math.sin(u * 5 + v * 3), (v - 0.5) * b + rng.uniform(-0.12, 0.12)]) for v in np.linspace(0, 1, 5)] for u in np.linspace(0, 1, 5)])
        for d in (1, -1):
            p.sheet(P + UP * 0.02 * d, None, RED if d > 0 else HOLD, 0.8, out=UP * d, sharp=True)
    # the port anchor let go. Its chain runs from the bow down to the sand
    mb, tb = place["bow"]
    h = mb @ np.array(s.spots["hawse"]["at"]) + tb
    a = h + np.array([-7.5, 0, 5.5])
    a[1] = float(max(bank(a[0], a[2]), -11.03)) + 0.12
    pts = []
    for u in np.linspace(0, 1, 26):
        q = h + (a - h) * u
        q[1] = h[1] + (a[1] - h[1]) * (1 - (1 - min(u / 0.62, 1.0)) ** 2.2)
        pts.append(q)
    chain(p, pts, 0.052, 0.36)
    anchor(p, a + np.array([-0.55, 0.12, 0.4]), turn("y", 35) @ turn("z", 84), s.solid("sea"))
    # where the bell came down, under the bow on the side you come from
    b = mb @ np.array([-4.5, 0, -57.0]) + tb
    b[1] = float(max(bank(b[0], b[2]), -11.03))
    s.spots["BellSpot"] = dict(at=[float(v) for v in b], world=True)


def weeds(s, rng, place):
    """Ribbons of weed on everything that has been under water long enough."""
    p = {}

    def strand(where, a, long, wide, hang, lean=(0, 0, 0)):
        """hang -1 trails down from an edge, +1 stands up from the ground."""
        q = p.setdefault(where, s.part(where, "weed"))
        a = np.asarray(a, float)
        d = turn("y", rng.uniform(0, 360)) @ np.array([1.0, 0, 0])
        n = 5
        P, sway = [], []
        for t in np.linspace(0, 1, n):
            c = a + UP * hang * long * t + np.asarray(lean) * t * t * long + d * 0.10 * math.sin(t * 4 + long) * long
            k = wide * (0.35 + 1.1 * math.sin(math.pi * min(t * 0.9 + 0.12, 1)))
            side = turn("y", 40 * t) @ d
            P.append([c - side * k / 2, c + side * k / 2]); sway.append([t * 0.98 + 0.01] * 2)
        green = rng.choice([np.array([0.22, 0.36, 0.10]), np.array([0.33, 0.36, 0.10]), np.array([0.40, 0.26, 0.12])]) * rng.uniform(0.75, 1.15)
        q.sheet(np.array(P), None, green, np.array(sway), out=np.cross(d, UP))
    under = {}
    for half_name, (m, t) in place.items():
        under[half_name] = lambda v, m=m, t=t: (m @ v + t)[1]
    x0, f0, x1, f1 = HATCH
    for _ in range(70):
        f = rng.uniform(f0, f1); x = rng.choice([x0, x1])
        strand("stern_top", at(x + rng.uniform(-0.05, 0.05), DECK + 0.05, f), rng.uniform(0.4, 1.3), rng.uniform(0.05, 0.12), -1)
    for _ in range(60):
        f = rng.uniform(20.5, 36.5); x = -half(f, DECK) - 0.04
        strand("stern_top", at(x, DECK + 0.7 * rng.random(), f), rng.uniform(0.5, 1.6), rng.uniform(0.06, 0.14), -1)
    for _ in range(46):
        f = rng.uniform(6, 20); x = -half(f, 9.75) - 0.10
        strand("stern_top", at(x, 9.72, f), rng.uniform(0.3, 1.0), rng.uniform(0.05, 0.10), -1)
    for _ in range(50):
        x, y = rng.uniform(-5, 5), DECK - 0.1
        strand("stern_out", at(x, y, 37.0 + rng.random() * 0.4), rng.uniform(0.5, 2.2), rng.uniform(0.06, 0.14), -1)
    for _ in range(50):
        f = rng.uniform(44, 56); x = rng.choice([-1, 1]) * (half(f, 7.25) + 0.08)
        if under["bow"](at(x, 7.2, f)) < 0.1:
            strand("bow_out", at(x, 7.2, f), rng.uniform(0.4, 1.6), rng.uniform(0.06, 0.13), -1)
    for _ in range(40):
        x = rng.uniform(-5, 5)
        strand("bow_out", at(x, DECK - 0.1, 43.8 + rng.random() * 0.6), rng.uniform(0.5, 2.0), rng.uniform(0.06, 0.14), -1)
