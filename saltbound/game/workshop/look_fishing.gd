extends SceneTree
## Takes pictures of fishing, for checking the look.
## Run:  godot --path game --script res://workshop/look_fishing.gd -- <folder> <width> <height> <what> [what ...]
## what:  rest swing wait under fight hot run jump beside big small dead tub well scoop card book book2 shoal, and  hour=20


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(int(a[1]), int(a[2]))
	_run.call_deferred(a)


func _run(a: PackedStringArray) -> void:
	var stage := (load("res://workshop/fishing_stage.gd") as GDScript).new() as Node
	root.add_child(stage)
	stage.call("run", a[0], a.slice(3))
