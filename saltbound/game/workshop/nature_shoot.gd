extends "res://workshop/shoot.gd"
## Takes pictures of the small islands and what lives on them. The shots are the same as in shoot.gd.
## Any place that has not been put into the world yet is added first.


func _run() -> void:
	tree_changed.connect(_add_places)
	await super()


func _add_places() -> void:
	var world := current_scene
	if world == null or not world.has_node("HomeIsland"):
		return
	tree_changed.disconnect(_add_places)
	for title: String in ["gull_rocks", "sandbar"]:
		var path := "res://scenes/places/%s.tscn" % title
		if not world.has_node(title.to_pascal_case()) and ResourceLoader.exists(path):
			world.add_child.call_deferred((load(path) as PackedScene).instantiate())
