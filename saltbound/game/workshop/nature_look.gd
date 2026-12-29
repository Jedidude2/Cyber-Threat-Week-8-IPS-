extends "res://workshop/look.gd"
## Stands plants, animals and rocks in a row on plain ground and takes pictures, for checking new art.
## Run:  godot --path game --script res://workshop/nature_look.gd -- <folder> <width> <height> <shot> [shot ...]
## A shot is  name:thing+thing+thing:turn,tilt,distance[:aim=0.5][:gap=0.4][:post=1]
## A thing is a name from PARTS in build/nature.gd, or  model/paint . post=1 stands a pole as tall as a person beside them.

const Nature := preload("res://workshop/build/nature.gd")


func _run() -> void:
	Nature.paint(self)
	var words := OS.get_cmdline_user_args()
	root.size = Vector2i(int(words[1]), int(words[2]))
	set_the_stage()
	for i in range(3, words.size()):
		var s := words[i].split(":")
		var v := s[2].split_floats(",")
		var options := {}
		for o in s.slice(3):
			options[o.get_slice("=", 0)] = float(o.get_slice("=", 1))
		var row := Node3D.new()
		stage.add_child(row)
		var x := 0.0
		var gap: float = options.get("gap", 0.4)
		for title in s[1].split("+"):
			var thing := Nature.parts(self, title)
			row.add_child(thing)
			var box := AABB()
			for m: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
				box = box.merge(m.transform * m.get_aabb())
			thing.position.x = x - box.position.x
			x += box.size.x + gap
		row.position.x = -(x - gap) * 0.5
		if options.get("post", 0.0) > 0.0:
			var post := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.12, 1.75, 0.12)
			post.mesh = box
			post.material_override = paint["wood"]
			row.add_child(post)
			post.position = Vector3(-0.35, 0.875, 0)
		look_at_it(Vector3(0, options.get("aim", 0.0), 0), v[0], v[1], v[2])
		await take(words[0].path_join(s[0]))
		row.free()
	quit()
