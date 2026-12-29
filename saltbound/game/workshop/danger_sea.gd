extends SceneTree
## Pictures of the animals at work, seen with the player's own eyes: the sign, the strike and the bite.
## Run:  godot --path game --fixed-fps 60 --script res://workshop/danger_sea.gd -- <folder> <width> <height> [name ...]
## Names: white tiger bull hammer eel trigger stone ray. What each one does is in danger_shots.gd, which needs the whole game
## to be there before it is read.


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(int(a[1]), int(a[2]))
	_start.call_deferred()


func _start() -> void:
	root.add_child((load("res://workshop/danger_shots.gd") as GDScript).new())
