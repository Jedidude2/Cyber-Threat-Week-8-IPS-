extends RefCounted
## Builds everything the current brings past, and the little bits that fly about. Called by build_scenes.gd, which is "b" here.
## What each thing holds is set here too.

static func make(b: SceneTree) -> void:
	# name, what the prompt calls it, [mesh, paint, where, lean]..., sits at, wide, what is in it, extras, chance of scrap
	thing(b, &"plank", "timber", [["adrift_plank", "wood", Vector3.ZERO, Vector3.ZERO]], 0.0, 0.34, {&"timber": Vector2i(1, 2)})
	thing(b, &"pallet", "pallet", [["adrift_pallet", "wood", Vector3.ZERO, Vector3.ZERO]], -0.03, 0.50, {&"timber": Vector2i(3, 4)})
	thing(b, &"can", "plastic can", [["jerrycan", "jerrycan", Vector3(0, 0.02, 0.21), Vector3(-82, 0, 8)]], 0.0, 0.26, {&"plastic": Vector2i(1, 2)})
	thing(b, &"box", "plastic crate", [["crate_yellow", "crate_yellow", Vector3(0, -0.10, 0), Vector3(5, 0, -7)]], 0.0, 0.34, {&"plastic": Vector2i(2, 3)})
	thing(b, &"rope", "rope", [["adrift_rope", "rope", Vector3.ZERO, Vector3.ZERO]], 0.0, 0.34, {&"rope": Vector2i(1, 2)})
	thing(b, &"lifebuoy", "lifebuoy", [["lifebuoy", "lifebuoy", Vector3.ZERO, Vector3(88, 0, 0)]], 0.02, 0.40, {&"rope": Vector2i(1, 2), &"plastic": Vector2i(1, 1)})
	thing(b, &"barrel", "barrel", [["barrel_blue", "barrel_blue", Vector3(0, 0.02, 0), Vector3(0, 0, 84)]], 0.02, 0.36, {&"plastic": Vector2i(1, 2)}, Vector2i(3, 4), 0.50)
	thing(b, &"crate", "crate", [["crate_wood", "crate_wood", Vector3(0, -0.28, 0), Vector3(5, 0, 4)]], 0.0, 0.46, {&"timber": Vector2i(2, 3)}, Vector2i(3, 5), 1.0)
	thing(b, &"bag", "bag you dropped", [["bag_cloth", "fabric", Vector3.ZERO, Vector3.ZERO], ["bag_strap", "scuffed", Vector3.ZERO, Vector3.ZERO]], 0.03, 0.40, {})
	bits(b)


static func thing(b: SceneTree, kind: StringName, title: String, parts: Array, sits_at: float, wide: float, gives: Dictionary, extras := Vector2i.ZERO, scrap := 0.0) -> void:
	var a := Area3D.new()
	a.name = String(kind).to_pascal_case()
	a.collision_layer = 8
	a.collision_mask = 0
	a.monitoring = false
	a.set_script(load("res://scripts/flotsam.gd"))
	a.set("kind", kind)
	a.set("title", title)
	a.set("sits_at", sits_at)
	a.set("wide", wide)
	var typed: Dictionary[StringName, Vector2i] = {}
	typed.assign(gives)
	a.set("gives", typed)
	a.set("extras", extras)
	a.set("scrap_luck", scrap)
	for p: Array in parts:
		var m: MeshInstance3D = b.shown(p[0], p[1])
		m.position = p[2]
		m.rotation_degrees = p[3]
		a.add_child(m)
	if kind == &"bag": # a little flag, so you can find it again
		var flag: MeshInstance3D = b.shown("flag", "cloth", "Flag")
		flag.position = Vector3(0.055, 1.08, -0.06)
		flag.rotation_degrees.y = -24
		flag.scale = Vector3.ONE * 0.42
		a.add_child(flag)
	var c := CollisionShape3D.new()
	c.name = "Shape"
	var ball := SphereShape3D.new()
	ball.radius = maxf(wide, 0.34) + 0.04
	c.shape = ball
	a.add_child(c)
	b.pack(a, "res://scenes/adrift/%s.tscn" % kind)


static func bits(b: SceneTree) -> void:
	var drop := SphereMesh.new()
	drop.radius = 0.5
	drop.height = 1.0
	drop.radial_segments = 6
	drop.rings = 3
	var foam := StandardMaterial3D.new()
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.albedo_color = Color(0.90, 0.94, 0.90)
	drop.material = foam
	b.keep(drop, "res://scenes/bits/drops.res")
	var chip := BoxMesh.new()
	chip.size = Vector3(1.0, 0.16, 0.30)
	chip.material = b.paint["wood"]
	b.keep(chip, "res://scenes/bits/chips.res")
