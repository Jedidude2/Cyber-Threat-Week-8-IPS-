extends SceneTree
## Takes pictures of spearfishing. The shots are in look_spear_shots.gd, which can only be read once the sea is there.
## Run:  godot --path game --script res://workshop/look_spear.gd -- <folder> <width> <height> <shot> [shot ...]


func _initialize() -> void:
	root.add_child.call_deferred((load("res://workshop/look_spear_shots.gd") as GDScript).new())
