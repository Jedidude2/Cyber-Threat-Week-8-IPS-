"""Takes the two realistic bodies out of Blender's own Human Base Meshes and writes down everything tools/make_people.py needs:
their shape at each level of detail, which bone moves which part, and how much light each spot gets.

Usage:  blender -b --factory-startup -P tools/people_from_blender.py -- <human_base_meshes_bundle.blend> <work folder>
"""
import os
import sys
import numpy as np
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import people_bones as PB

BODIES = {"a": "GEO-body_male_realistic", "b": "GEO-body_female_realistic"}


def arrays(me):
    out = {"v": np.empty(len(me.vertices) * 3, np.float32), "li": np.empty(len(me.loops), np.int32),
           "start": np.empty(len(me.polygons), np.int32), "tot": np.empty(len(me.polygons), np.int32), "uv": np.empty(len(me.loops) * 2, np.float32)}
    me.vertices.foreach_get("co", out["v"])
    me.loops.foreach_get("vertex_index", out["li"])
    me.polygons.foreach_get("loop_start", out["start"])
    me.polygons.foreach_get("loop_total", out["tot"])
    me.uv_layers[0].data.foreach_get("uv", out["uv"])
    n = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("normal", n)
    out["n"] = n.reshape(-1, 3)
    out["v"], out["uv"] = out["v"].reshape(-1, 3), out["uv"].reshape(-1, 2)
    face_set = me.attributes.get(".sculpt_face_set")
    if face_set:
        out["set"] = np.empty(len(me.polygons), np.int32)
        face_set.data.foreach_get("value", out["set"])
    return out


def level(o, n):
    m = next(m for m in o.modifiers if m.type == "MULTIRES")
    m.uv_smooth = "NONE"
    m.levels = m.render_levels = n
    dg = bpy.context.evaluated_depsgraph_get()
    dg.update()
    e = o.evaluated_get(dg)
    out = arrays(e.to_mesh())
    e.to_mesh_clear()
    return out


def shade(d, rays, reach, start=0.0006):
    """How open each point is to the sky all round it: 1 is out in the open, 0 is deep in a crease."""
    polys = [d["li"][s:s + t].tolist() for s, t in zip(d["start"], d["tot"])]
    tree = BVHTree.FromPolygons(d["v"].tolist(), polys)
    k = np.arange(rays) + 0.5
    z = np.sqrt(1 - k / rays)                       # more rays straight out than along the skin
    a = np.pi * (1 + 5 ** 0.5) * k
    ball = np.stack([np.cos(a) * np.sqrt(1 - z * z), np.sin(a) * np.sqrt(1 - z * z), z], 1)
    out = np.empty(len(d["v"]), np.float32)
    cast = tree.ray_cast
    for i, (p, n) in enumerate(zip(d["v"], d["n"])):
        t = np.cross(n, (0, 0, 1.0) if abs(n[2]) < 0.9 else (1.0, 0, 0))
        t /= np.linalg.norm(t)
        dirs = ball @ np.stack([t, np.cross(n, t), n])
        at = Vector((p + n * start).tolist())
        open_ = 0.0
        for w in dirs.tolist():
            hit = cast(at, Vector(w), reach)[3]
            open_ += 1.0 if hit is None else hit / reach * 0.7
        out[i] = open_ / rays
    return out


def weights(o, bones):
    """Blender works out which bone moves which part, by letting heat spread out from the bones."""
    arm = bpy.data.armatures.new("Bones")
    rig = bpy.data.objects.new("Bones", arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for n, (h, t, p) in bones.items():
        e = arm.edit_bones.new(n)
        e.head, e.tail = h, t
    for n, (h, t, p) in bones.items():
        if p:
            arm.edit_bones[n].parent = arm.edit_bones[p]
    bpy.ops.object.mode_set(mode="OBJECT")
    me = o.data.copy()
    copy = bpy.data.objects.new("Copy", me)          # without its fine detail, standing where the bones are
    bpy.context.scene.collection.objects.link(copy)
    for x in bpy.context.selected_objects:
        x.select_set(False)
    copy.select_set(True)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    names = [g.name for g in copy.vertex_groups]
    w = np.zeros((len(me.vertices), len(names)), np.float32)
    for v in me.vertices:
        for g in v.groups:
            w[v.index, g.group] = g.weight
    return names, w


if __name__ == "__main__":
    source, out = sys.argv[sys.argv.index("--") + 1:]
    os.makedirs(out, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=source, load_ui=False)
    keep = {k: bpy.data.objects[n] for k, n in BODIES.items()}
    for o in list(bpy.data.objects):
        if o not in keep.values():
            bpy.data.objects.remove(o)
    for k, o in keep.items():
        o.hide_set(False)
        base = arrays(o.data)
        edges = np.empty(len(o.data.edges) * 2, np.int32)
        o.data.edges.foreach_get("vertices", edges)
        base["edges"] = edges.reshape(-1, 2)
        bones = PB.body_bones(PB.Body(base))
        names, w = weights(o, bones)
        base["bone_names"], base["w"] = np.array(names), w
        print(k, "heaviest bones", len(names), "points without a bone:", int((w.sum(1) < 0.01).sum()))
        np.savez(os.path.join(out, k + "0.npz"), **base)
        one = level(o, 1)
        one["ao"] = shade(one, 40, 0.10)
        np.savez(os.path.join(out, k + "1.npz"), **one)
        two = level(o, 2)
        np.savez(os.path.join(out, k + "2.npz"), **two)
        if k == "a":
            three = level(o, 3)
            np.savez(os.path.join(out, k + "3.npz"), **three)
        print(k, "levels written", len(one["v"]), len(two["v"]))
