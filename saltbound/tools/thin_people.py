"""Leaves out triangles where the shape does not need them, for many pieces at once. Run by make_bodies.py inside Blender."""
import sys
import bpy
import numpy as np

src, out = sys.argv[sys.argv.index("--") + 1:]
data = np.load(src)
bpy.ops.wm.read_factory_settings(use_empty=True)
done = {}
for key in data.files:
    who, name, part = key.split("|")
    if part != "v":
        continue
    base = "%s|%s|" % (who, name)
    f = data[base + "f"]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(data[key].tolist(), [], f.tolist())
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(ob)
    mod = ob.modifiers.new("thin", "DECIMATE")
    mod.ratio = float(data[base + "k"]) / len(f)
    mod.use_collapse_triangulate = True
    m = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    m.calc_loop_triangles()
    v, t = np.empty(len(m.vertices) * 3), np.empty(len(m.loop_triangles) * 3, int)
    m.vertices.foreach_get("co", v)
    m.loop_triangles.foreach_get("vertices", t)
    done[base + "v"], done[base + "f"] = v.reshape(-1, 3), t.reshape(-1, 3)
np.savez(out, **done)
