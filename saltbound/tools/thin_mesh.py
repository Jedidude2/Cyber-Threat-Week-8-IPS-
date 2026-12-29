"""Leaves out triangles where the shape does not need them. Runs inside Blender:

  blender -b --python thin_mesh.py -- <mesh.npz with v and f> <out.npz> <how many triangles to keep>
"""
import sys
import bpy
import numpy as np

src, out, want = sys.argv[sys.argv.index("--") + 1:]
data = np.load(src)
bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new("rock")
mesh.from_pydata(data["v"].tolist(), [], data["f"].tolist())
ob = bpy.data.objects.new("rock", mesh)
bpy.context.scene.collection.objects.link(ob)
bpy.context.view_layer.objects.active = ob
mod = ob.modifiers.new("thin", "DECIMATE")
mod.ratio = float(want) / len(data["f"])
mod.use_collapse_triangulate = True
done = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
done.calc_loop_triangles()
v = np.empty(len(done.vertices) * 3); done.vertices.foreach_get("co", v)
f = np.empty(len(done.loop_triangles) * 3, int); done.loop_triangles.foreach_get("vertices", f)
np.savez(out, v=v.reshape(-1, 3), f=f.reshape(-1, 3))
print("thinned", len(data["f"]), "to", len(f) // 3)
