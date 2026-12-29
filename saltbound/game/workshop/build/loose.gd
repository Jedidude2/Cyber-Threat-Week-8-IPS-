extends RefCounted
## Builds the plain things you can carry in your arms. Called by build_scenes.gd, which is "b" here. See scripts/carried.gd.


static func make(b: SceneTree) -> void:
	var c := thing(b, "Crate", "carried", Vector3(0.51, 0.25, 0.41), 0.35)
	c.set("title", "crate")
	c.set("slows", 0.15)
	c.add_child(b.shown("crate_yellow", "crate_yellow", "Box"))
	(c.get_node("Box") as Node3D).position.y = -0.125
	c.add_child(b.box_shape("Shape", Vector3(0.51, 0.25, 0.41), Vector3.ZERO))
	b.pack(c, "res://scenes/loose/crate.tscn")


## An empty one. Its middle is at the origin. Add what it looks like, and at least one solid shape.
static func thing(_b: SceneTree, title: String, script: String, size: Vector3, density: float) -> RigidBody3D:
	var c := RigidBody3D.new()
	c.name = title
	c.set_script(load("res://scripts/%s.gd" % script))
	c.set("kind", StringName(title.to_snake_case()))
	c.set("size", size)
	c.set("density", density)
	return c
