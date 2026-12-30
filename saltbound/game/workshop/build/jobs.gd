extends RefCounted
## Puts the memory of the town and the work on its board into the world.


static func place(_b: SceneTree, world: Node3D) -> void:
	for name_of: String in ["Town", "Jobs"]:
		var n: Node = Node3D.new() if name_of == "Jobs" else Node.new()
		n.name = name_of
		n.set_script(load("res://scripts/%s.gd" % name_of.to_lower()))
		world.add_child(n)
