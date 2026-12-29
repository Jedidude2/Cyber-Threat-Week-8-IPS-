"""Cut down the scans that the benches are made with: the hearth, the pot, the vice, the hammer, the saw, the knife,
the cutting board and the barrel. Runs inside Blender, like prep_scans.py:

  blender -b --python bench_scans.py -- <folder of downloaded models> <output folder> [name ...]
"""
import bpy
import math
import os
import sys
from mathutils import Matrix, Vector

UP_TO_AHEAD = Matrix.Rotation(-math.pi / 2, 4, "X")   # stands upright in the scan, points away from you in the hand
BACK_TO_AHEAD = Matrix.Rotation(math.pi, 4, "Z")

# out name: (scan, parts left out, triangles, smooth angle, size, turn, then move, cut off below this height)
SCANS = {
    "hearth": ("stone_fire_pit", [], 1900, 50, 0.60, None, (0, 0, 0), -0.09),
    "pot": ("pot_enamel_01", ["lid"], 1500, 45, 1.42, None, (0, 0, 0), None),
    "pot_lid": ("pot_enamel_01", ["base"], 620, 45, 1.42, None, (0, 0, 0), None),
    "vice": ("bench_vice_01", ["Icosphere"], 1700, 35, 1.0, None, (0, 0, 0), None),
    "bench_hammer": ("cross_pein_hammer", [], 640, 45, 1.12, UP_TO_AHEAD, (0, 0.075, 0), None),
    "bench_saw": ("handsaw_wood", [], 760, 40, 1.0, BACK_TO_AHEAD, (0, 0, 0), None),
    "bench_knife": ("fish_knife", [], 620, 45, 1.25, UP_TO_AHEAD, (0, 0.06, 0), None),
    "board": ("wooden_cutting_board", [], 420, 40, 0.92, None, (0, 0, 0), None),
    "barrel_open": ("wine_barrel_01", ["Lid"], 2300, 40, 0.92, None, (0, 0, 0), None),
}


def prep(name, src, out):
    model, skip, tris, angle, size, turn, move, floor = SCANS[name]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(src, model, model + ".gltf"))
    keep = [o for o in bpy.context.scene.objects if o.type == "MESH" and not any(o.name.endswith(s) for s in skip)]
    for o in bpy.context.scene.objects:
        o.select_set(o in keep)
    bpy.context.view_layer.objects.active = keep[0]
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    if len(keep) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if floor is not None:   # what would be under the deck
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.bisect(plane_co=(0, 0, floor), plane_no=(0, 0, 1), clear_inner=True)
        bpy.ops.object.mode_set(mode="OBJECT")
        ob.data.transform(Matrix.Translation((0, 0, -floor)))
    ob.data.calc_loop_triangles()
    before = len(ob.data.loop_triangles)
    if before > tris:
        mod = ob.modifiers.new("cut", "DECIMATE")
        mod.ratio = tris / before
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)
    if turn:
        ob.data.transform(turn)
    ob.data.transform(Matrix.Scale(size, 4))
    ob.data.transform(Matrix.Translation(move))
    if ob.data.has_custom_normals:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle))
    path = os.path.join(out, name + ".obj")
    bpy.ops.wm.obj_export(filepath=path, export_selected_objects=True, export_materials=False, export_normals=True,
                          export_uv=True, export_triangulated_mesh=True, forward_axis="NEGATIVE_Z", up_axis="Y")
    ob.data.calc_loop_triangles()
    vs = [v.co for v in ob.data.vertices]
    lo = Vector(min(v[i] for v in vs) for i in range(3))
    hi = Vector(max(v[i] for v in vs) for i in range(3))
    print(f"OK {name}: {before} -> {len(ob.data.loop_triangles)} tris, x {lo.x:.3f} to {hi.x:.3f}, "
          f"up {lo.z:.3f} to {hi.z:.3f}, ahead {lo.y:.3f} to {hi.y:.3f}, {os.path.getsize(path) // 1024} KB")


if __name__ == "__main__":
    src, out, *names = sys.argv[sys.argv.index("--") + 1:]
    for n in names or SCANS:
        prep(n, src, out)
