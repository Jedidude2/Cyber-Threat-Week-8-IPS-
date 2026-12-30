extends RefCounted
## Builds who and what is about on the dock at night: the thief, the harbour watch, somebody who can't find his own door, and the
## cat. Called by build_scenes.gd, which is "b" here. The cat comes from tools/make_dock.py.

const Lie := preload("res://workshop/build/loose.gd")
const Pieces := preload("res://workshop/build/pieces.gd")
const Bench := preload("res://workshop/build/bench.gd")
const JOBS := "res://scenes/jobs/"


static func make(b: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute(JOBS)
	var t := walker("Thief", "thief")
	lamp(b, t, 0.8, Color(1.0, 0.62, 0.30), 3.0, 0.55)
	t.set("worn", {&"body": &"work_shirt", &"legs": &"work_trousers", &"feet": &"boots", &"head": &"cap"})
	t.add_child(Pieces.use_spot(b, t, Vector3(0.75, 1.85, 0.75), Vector3(0, 0.93, 0)))
	b.pack(t, JOBS + "thief.tscn")

	var w := walker("DockWatch", "dock_walker")
	lamp(b, w, 1.0, Color(1.0, 0.80, 0.52), 8.0, 1.5)
	w.set("stride", 1.2)
	w.set("look", {"body": &"a", "skin": Color(0.60, 0.40, 0.29), "hair": Color(0.32, 0.30, 0.28), "shirt": Color(0.13, 0.17, 0.27), "leather": Color(0.20, 0.17, 0.15), "trousers": Color(0.13, 0.15, 0.20)})
	w.set("worn", {&"body": &"work_shirt", &"legs": &"work_trousers", &"feet": &"boots", &"head": &"cap"})
	b.pack(w, JOBS + "dock_watch.tscn")

	var d := walker("DockDrunk", "dock_walker")
	d.set("stride", 0.95)
	d.set("sways", 0.30)
	d.set("look", {"body": &"a", "skin": Color(0.90, 0.62, 0.52), "hair": Color(0.50, 0.32, 0.18), "shirt": Color(0.42, 0.34, 0.20), "leather": Color(0.24, 0.20, 0.18), "trousers": Color(0.28, 0.25, 0.22)})
	d.set("worn", {&"body": &"", &"legs": &"work_trousers", &"feet": &"boots"})
	b.pack(d, JOBS + "dock_drunk.tscn")

	var c := Node3D.new()
	c.name = "DockCat"
	c.set_script(load("res://scripts/dock_cat.gd"))
	var body: Node3D = Bench.branch(c, "Body")
	Bench.show(b, body, "cat_body", "fabric", "Fur")
	for i in 4:
		Bench.show(b, body, "cat_leg", "fabric", "Leg%d" % i, Vector3([-0.03, 0.03][i % 2], 0.182, -0.105 if i < 2 else 0.115))
	Bench.show(b, body, "cat_tail", "fabric", "Tail", Vector3(0, 0.222, 0.150))
	b.pack(c, JOBS + "dock_cat.tscn")

	var l: RigidBody3D = Lie.thing(b, "CargoLoot", "cargo", Vector3(0.40, 0.34, 0.40), 0.5)
	l.set("title", "bag of stolen goods")
	l.set("inside", "stolen goods")
	l.set("slows", 0.1)
	l.set("rattle", &"knock")
	Bench.show(b, l, "sack_cloth", "fabric", "Cloth", Vector3(0, -0.17, 0))
	Bench.show(b, l, "sack_rope", "rope", "Rope", Vector3(0, -0.17, 0))
	l.add_child(b.box_shape("Shape", Vector3(0.40, 0.34, 0.40), Vector3.ZERO))
	l.add_child(reach(b, l, Vector3(0.40, 0.34, 0.40)))
	b.pack(l, "res://scenes/loose/cargo_loot.tscn")


## Something bigger to look at while a cargo floats, the same as in work.gd.
static func reach(b: SceneTree, of: Node, size: Vector3) -> Area3D:
	var a: Area3D = Pieces.use_spot(b, of, Vector3.ONE, Vector3.ZERO)
	a.collision_layer = 0
	var round := SphereShape3D.new()
	round.radius = maxf(size.x, size.z) * 0.5 + 0.55
	(a.get_node("Shape") as CollisionShape3D).shape = round
	return a


static func walker(title: String, script: String) -> Node3D:
	var n := Node3D.new()
	n.name = title
	n.set_script(load("res://scripts/%s.gd" % script))
	return n


static func lamp(b: SceneTree, on: Node3D, big: float, colour: Color, reach: float, strong: float) -> void:
	var l: Node3D = Bench.branch(on, "Lamp", Vector3(0.30, 0.78, -0.24))
	Bench.show(b, l, "lantern", "lantern", "Iron", Vector3(0, -0.24, 0), Vector3.ZERO, big)
	Bench.show(b, l, "lantern_glass", "glass", "Glass", Vector3(0, -0.24, 0), Vector3.ZERO, big)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = colour
	light.omni_range = reach
	light.light_energy = strong
	light.position = Vector3(0, -0.1, -0.12)
	l.add_child(light)
