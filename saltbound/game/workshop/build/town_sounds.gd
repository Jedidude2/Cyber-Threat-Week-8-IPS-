extends RefCounted
## Puts the sounds of Container Town into the world. Called by build_scenes.gd, which is "b" here.


static func place(_b: SceneTree, world: Node3D) -> void:
	var n := Node3D.new()
	n.name = "TownSounds"
	n.set_script(load("res://scripts/town_sounds.gd"))
	world.add_child(n)
