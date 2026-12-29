"""Cut the scans for treasure, the chest, the spade and the landmarks down to game size, and take apart what has to move.

Runs inside Blender:
  blender -b --python prep_treasure.py -- <folder of downloaded models> <output folder> [name ...]

Only the shapes are saved, as OBJ. make_treasure.py makes the paint and everything that is not a scan.
"""
import math
import os
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector


def turn(axis, degrees):
    return Matrix.Rotation(math.radians(degrees), 4, axis)


# Blender has z up where the game has y up, so "forward" here is +y and the game's x is x.
LAY_BLADE = turn("X", -90)       # a thing that stood up along the game's y now points forward
# out name: scan, its parts, triangles, smooth angle, size, how it is turned, where its middle goes
JOBS = {
    "compass": dict(scan="seadogs_compass", parts=["seadogs_compass", "seadogs_compass_lid"], tris=2600, angle=40, size=1.25, origin="keep"),
    "compass_needle": dict(scan="seadogs_compass", parts=["seadogs_compass_needle"], tris=300, angle=40, size=1.25, origin="keep", straight=True),
    "watch": dict(scan="vintage_pocket_watch", parts=["vintage_pocket_watch"], drop="glass", tris=3000, angle=40, size=1.35, origin="keep"),
    "watch_hour": dict(scan="vintage_pocket_watch", parts=["vintage_pocket_watch_hour_hand"], tris=154, angle=40, size=1.35, origin="keep", noon=True),
    "watch_minute": dict(scan="vintage_pocket_watch", parts=["vintage_pocket_watch_minute_hand"], tris=60, angle=40, size=1.35, origin="keep", noon=True),
    "bronze_shark": dict(scan="bronze_shark_statue", parts=None, tris=2800, angle=50, size=0.52, origin="middle"),
    "goblet": dict(scan="brass_goblets", parts=["brass_goblet_01"], tris=1300, angle=50, size=0.66, origin="base"),
    "dagger": dict(scan="ornate_medieval_dagger", parts=["ornate_medieval_dagger"], tris=1900, angle=35, size=1.15, origin="keep", matrix=LAY_BLADE),
    "scabbard": dict(scan="ornate_medieval_dagger", parts=["ornate_medieval_dagger_scabbard"], tris=700, angle=40, size=1.15, origin="keep", local=True, matrix=LAY_BLADE),
    "marble_head": dict(scan="marble_bust_01", parts=None, tris=3800, angle=60, size=0.9, origin="middle"),
    "spider_shell": dict(scan="lambis_shell", parts=None, tris=3000, angle=60, size=2.1, origin="middle", matrix=turn("Z", 90)),
    "chest_box": dict(scan="treasure_chest", parts=["treasure_chest_bottom", "treasure_chest_handle_left", "treasure_chest_handle_right"], tris=4200, angle=35, size=0.62, origin="keep"),
    "chest_lid": dict(scan="treasure_chest", parts=["treasure_chest_lid", "treasure_chest_lock"], tris=3000, angle=35, size=0.62, origin="keep", home=(0.0, 0.2571077048778534, 0.4205016791820526)),
    "spade": dict(scan="rusted_spade_01", parts=None, tris=2000, angle=40, size=1.0, origin="keep", matrix=turn("X", 90)),
    "old_stump": dict(scan="tree_stump_01", parts=None, tris=2600, angle=60, size=0.72, origin="keep"),
}


def load(scan, src):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(src, scan, scan + ".gltf"))
    return [o for o in bpy.context.scene.objects if o.type == "MESH"]


def without(ob, word):
    """Takes out the faces whose material has this word in its name."""
    bad = {i for i, m in enumerate(ob.data.materials) if m and word in m.name}
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index in bad], context="FACES")
    bm.to_mesh(ob.data)
    bm.free()


def save(ob, name, angle, out):
    for o in bpy.context.scene.objects:
        o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob
    if ob.data.has_custom_normals:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle))
    path = os.path.join(out, name + ".obj")
    bpy.ops.wm.obj_export(filepath=path, export_selected_objects=True, export_materials=False, export_normals=True, export_uv=True,
                          export_triangulated_mesh=True, forward_axis="NEGATIVE_Z", up_axis="Y")
    vs = [v.co for v in ob.data.vertices]
    lo = [min(v[i] for v in vs) for i in range(3)]
    hi = [max(v[i] for v in vs) for i in range(3)]
    ob.data.calc_loop_triangles()
    print(f"OK {name}: {len(ob.data.loop_triangles)} tris, x {lo[0]:.3f} {hi[0]:.3f}  y {lo[2]:.3f} {hi[2]:.3f}  z {-hi[1]:.3f} {-lo[1]:.3f}, {os.path.getsize(path) // 1024} KB")


def cut(ob, tris):
    """Fewer triangles. The scan is split along the edges of its picture, so join those first, or they would gape open."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=max(ob.dimensions) * 2e-5)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.calc_loop_triangles()
    before = len(ob.data.loop_triangles)
    if before > tris:
        mod = ob.modifiers.new("cut", "DECIMATE")
        mod.ratio = tris / before
        mod.use_collapse_triangulate = True
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier=mod.name)


def prep(name, src, out):
    j = JOBS[name]
    meshes = load(j["scan"], src)
    keep = [o for o in meshes if j["parts"] is None or o.name in j["parts"]]
    if not keep:
        raise SystemExit(f"{name}: no parts match in {[o.name for o in meshes]}")
    if "drop" in j:
        for o in keep:
            without(o, j["drop"])
    for o in bpy.context.scene.objects:
        o.select_set(o in keep)
    bpy.context.view_layer.objects.active = keep[0]
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    if j.get("straight") or j.get("local"):   # as it was drawn, before the scan was posed
        keep[0].matrix_world = Matrix.Identity(4)
    if len(keep) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if "home" in j:
        ob.data.transform(Matrix.Translation(-Vector(j["home"])))
    if j.get("noon"):   # the hands of the watch start at twelve
        far = max((v.co for v in ob.data.vertices), key=lambda c: c.x * c.x + c.z * c.z)
        ob.data.transform(Matrix.Rotation(math.atan2(far.x, far.z) * -1.0, 4, "Y"))
    ob.data.transform(j.get("matrix", Matrix.Identity(4)))
    ob.data.transform(Matrix.Scale(j["size"], 4))
    cut(ob, j["tris"])
    vs = [v.co for v in ob.data.vertices]
    lo = Vector(min(v[i] for v in vs) for i in range(3))
    hi = Vector(max(v[i] for v in vs) for i in range(3))
    mid = (lo + hi) / 2
    if j["origin"] == "base":
        ob.data.transform(Matrix.Translation((-mid.x, -mid.y, -lo.z)))
    elif j["origin"] == "middle":
        ob.data.transform(Matrix.Translation(-mid))
    save(ob, name, j["angle"], out)


def split_rock(src, out):
    """A boulder that the sun and the salt have broken in two. The halves lean away from each other."""
    ob = load("namaqualand_boulder_06", src)[0]
    for o in bpy.context.scene.objects:
        o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    cut(ob, 1500)
    vs = [v.co.copy() for v in ob.data.vertices]
    lo = Vector(min(v[i] for v in vs) for i in range(3))
    hi = Vector(max(v[i] for v in vs) for i in range(3))
    wide = max(hi.x - lo.x, hi.y - lo.y)
    ob.data.transform(Matrix.Scale(2.3 / wide, 4) @ Matrix.Translation(-Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))))
    tall = (hi.z - lo.z) * 2.3 / wide
    whole = bmesh.new()
    for side in (1, -1):
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        plane = Vector((1.0, 0.18, 0.10)).normalized()
        got = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0.05, 0, 0), plane_no=plane * side, clear_inner=True)
        edges = [e for e in got["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        # rough the broken face up: a fan from the middle with rings between
        uv = bm.loops.layers.uv.active
        ring = [v for v in got["geom_cut"] if isinstance(v, bmesh.types.BMVert)]
        face = bmesh.ops.contextual_create(bm, geom=edges)["faces"]
        poke = bmesh.ops.poke(bm, faces=face)
        for f in poke["faces"]:
            for loop in f.loops:   # a clean patch of the picture
                p = loop.vert.co
                loop[uv].uv = (0.30 + p.y * 0.10, 0.42 + p.z * 0.10)
        for v in poke["verts"]:
            v.co -= plane * side * -0.05
        bmesh.ops.transform(bm, matrix=Matrix.Translation((0.17 * side, 0.03 * side, -0.02)) @ Matrix.Rotation(math.radians(11 * side), 4, "Y"), verts=bm.verts)
        part = bpy.data.meshes.new("half")
        bm.to_mesh(part)
        whole.from_mesh(part)
        bm.free()
    whole.to_mesh(ob.data)
    whole.free()
    save(ob, "split_rock", 45, out)


if __name__ == "__main__":
    src, out, *names = sys.argv[sys.argv.index("--") + 1:]
    os.makedirs(out, exist_ok=True)
    for n in names or [*JOBS, "split_rock"]:
        if n == "split_rock":
            split_rock(src, out)
        else:
            prep(n, src, out)
