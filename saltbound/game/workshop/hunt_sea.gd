extends SceneTree
## Pictures of the three animals with a name and of the dock by night, seen with the player's own eyes.
## Run:  godot --path game --fixed-fps 60 --script res://workshop/hunt_sea.gd -- <folder> <width> <height> [name ...]
## Names: rags lamplighter carpenter signs dock berth baits. What each one does is in hunt_shots.gd, which needs the whole game to
## be there before it is read.


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(int(a[1]), int(a[2]))
	_start.call_deferred()


func _start() -> void:
	root.add_child((load("res://workshop/hunt_shots.gd") as GDScript).new())
