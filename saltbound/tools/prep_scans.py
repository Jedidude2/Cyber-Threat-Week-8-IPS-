"""Cut scanned models down to game size and save them as OBJ meshes.

Runs inside Blender:
  blender -b --python prep_scans.py -- <folder of downloaded models> <output folder> name [name ...]

Only the shape is saved. The inked textures are applied in Godot.
"""
import bpy
import os
import sys
from mathutils import Matrix, Vector

# out name: (source model, only the part ending in, target triangles, smooth angle, origin)
# origin "base" sits the model on the floor, "middle" centres it, "keep" leaves the scan's own origin
SCANS = {
    "barrel_blue": ("Barrel_02", None, 1000, 40, "middle"),
    "barrel_red": ("Barrel_01", None, 1100, 40, "base"),
    "barrel_steel": ("barrel_03", None, 1000, 40, "base"),
    "jerrycan": ("metal_jerrycan", None, 2400, 45, "base"),
    "jerrycan_green": ("metal_jerrycan_green", None, 2400, 45, "base"),
    "tyre": ("old_tyre", None, 1500, 40, "middle"),
    "lifebuoy": ("lifebuoy", None, 2600, 50, "middle"),
    "toolbox": ("metal_toolbox", None, 3000, 40, "base"),
    "crate_wood": ("wooden_crate_02", None, 2200, 35, "base"),
    "crate_yellow": ("plastic_crate_02", None, 3600, 35, "base"),
    "crate_red": ("plastic_crate_01", None, 6000, 35, "base"),
    "lantern": ("Lantern_01", None, 4200, 45, "base"),
    "lantern_glass": ("Lantern_01", "glass", 500, 60, "keep"),
    "buoy": ("ocean_buoy", None, 5000, 40, "keep"),
    "bucket": ("wooden_bucket_01", None, 1800, 40, "base"),
    "boulder_a": ("namaqualand_boulder_03", None, 3200, 60, "keep"),
    "boulder_b": ("namaqualand_boulder_04", None, 3200, 60, "keep"),
    "boulder_c": ("namaqualand_boulder_05", None, 2200, 60, "keep"),
    "boulder_d": ("namaqualand_boulder_06", None, 2200, 60, "keep"),
    "driftwood": ("dead_tree_trunk_02", None, 3600, 60, "keep"),
    "branch_a": ("dry_branches_medium_01", "_a", 900, 60, "base"),
    "branch_b": ("dry_branches_medium_01", "_b", 700, 60, "base"),
    "fern_a": ("fern_02", "_b", 2400, 80, "keep"),
    "fern_b": ("fern_02", "_c", 2300, 80, "keep"),
    "fern_c": ("fern_02", "_a", 800, 80, "keep"),
    "broadleaf_a": ("calathea_orbifolia_01", "_a", 3000, 80, "keep"),
    "broadleaf_b": ("calathea_orbifolia_01", "_b", 2000, 80, "keep"),
    "sapling_bark": ("pachira_aquatica_01", "bark_d", 900, 60, "keep"),
    "sapling_leaves": ("pachira_aquatica_01", "leaves_d", 9000, 80, "keep"),
}


def prep(name, src, out):
    model, part, tris, angle, origin = SCANS[name]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(src, model, model + ".gltf"))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if name == "lantern":
        keep = [o for o in meshes if "glass" not in o.name]
    elif part:
        keep = [o for o in meshes if o.name.endswith(part)]
    else:
        keep = meshes
    if not keep:
        raise SystemExit(f"{name}: no parts match {part!r} in {[o.name for o in meshes]}")
    for o in bpy.context.scene.objects:
        o.select_set(o in keep)
    bpy.context.view_layer.objects.active = keep[0]
    # several variants sit side by side in one file, so bring a single part back to the middle
    home = keep[0].matrix_world.translation.copy() if part and len(keep) == 1 else Vector()
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    if len(keep) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    ob.data.transform(Matrix.Translation(-home))
    ob.data.calc_loop_triangles()
    before = len(ob.data.loop_triangles)
    if before > tris:
        mod = ob.modifiers.new("cut", "DECIMATE")
        mod.ratio = tris / before
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)
    vs = [v.co for v in ob.data.vertices]
    lo = Vector(min(v[i] for v in vs) for i in range(3))
    hi = Vector(max(v[i] for v in vs) for i in range(3))
    mid = (lo + hi) / 2
    if origin == "base":
        ob.data.transform(Matrix.Translation((-mid.x, -mid.y, -lo.z)))
    elif origin == "middle":
        ob.data.transform(Matrix.Translation(-mid))
    if ob.data.has_custom_normals:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    bpy.ops.object.shade_smooth_by_angle(angle=angle * 3.14159265 / 180)
    path = os.path.join(out, name + ".obj")
    bpy.ops.wm.obj_export(filepath=path, export_selected_objects=True, export_materials=False,
                          export_normals=True, export_uv=True, export_triangulated_mesh=True,
                          forward_axis="NEGATIVE_Z", up_axis="Y")
    ob.data.calc_loop_triangles()
    size = hi - lo
    print(f"OK {name}: {before} -> {len(ob.data.loop_triangles)} tris, "
          f"{size.x:.2f} x {size.z:.2f} x {size.y:.2f} m, {os.path.getsize(path) // 1024} KB")


if __name__ == "__main__":
    src, out, *names = sys.argv[sys.argv.index("--") + 1:]
    os.makedirs(out, exist_ok=True)
    for n in names or SCANS:
        prep(n, src, out)
