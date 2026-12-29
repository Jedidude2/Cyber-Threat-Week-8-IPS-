extends "res://workshop/look.gd"
## Like look.gd, but for finished scenes: stands one on plain ground in the game's own light and takes its picture.
## Run:  godot --path game --script res://workshop/scene_look.gd -- <folder> <width> <height> <shot> [shot ...]
## A shot is  name:loose/chest:turn,tilt,distance[:lift[:option=value ...]]  Several scenes joined with + stand side by side, "gap" metres apart.
## Options are set on the scene before it is shown, such as lid=2.


func _run() -> void:
	var words := OS.get_cmdline_user_args()
	root.size = Vector2i(int(words[1]), int(words[2]))
	set_the_stage()
	for i in range(3, words.size()):
		var s := words[i].split(":")
		var v := s[2].split_floats(",")
		var home := Node3D.new()
		stage.add_child(home)
		var names := s[1].split("+")
		var gap := 0.0
		for o in s.slice(4):
			if o.begins_with("gap="):
				gap = float(o.get_slice("=", 1))
		for k in names.size():
			var thing: Node3D = (load("res://scenes/%s.tscn" % names[k]) as PackedScene).instantiate()
			for o in s.slice(4):
				if not o.begins_with("gap="):
					thing.set(o.get_slice("=", 0), str_to_var(o.get_slice("=", 1)))
			if thing is RigidBody3D:
				(thing as RigidBody3D).freeze = true
			home.add_child(thing)
			thing.position = Vector3((k - (names.size() - 1) * 0.5) * gap, float(s[3]) if s.size() > 3 else 0.0, 0.0)
		look_at_it(Vector3(0, float(s[3]) if s.size() > 3 else 0.0, 0), v[0], v[1], v[2])
		await take(words[0].path_join(s[0]))
		home.free()
	quit()
