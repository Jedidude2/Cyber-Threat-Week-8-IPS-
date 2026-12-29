extends "res://workshop/look.gd"
## Lines the birds up in every pose for checking the shapes and the wings.
## Run:  godot --path game --script res://workshop/bird_look.gd -- <folder> <width> <height> <kind> [kind ...]


func _run() -> void:
	var words := OS.get_cmdline_user_args()
	root.size = Vector2i(int(words[1]), int(words[2]))
	set_the_stage()
	for i in range(3, words.size()):
		var kind := words[i]
		var mesh: Mesh = load("res://scenes/animals/%s.res" % kind)
		var row := Node3D.new()
		stage.add_child(row)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = 12
		var m := MultiMeshInstance3D.new()
		m.multimesh = mm
		m.material_override = mesh.surface_get_material(0)
		row.add_child(m)
		for k in 12:
			mm.set_instance_color(k, Color.WHITE)
			var x := (k % 6 - 2.5) * 1.55
			if k < 6: # a beat of the wings, seen from the front and a little below
				mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, 0.5 + PI), Vector3(x, 2.1, 0)))
				mm.set_instance_custom_data(k, Color(k / 6.0, 1.0 if k else 0.0, 0.0, 0.0))
			else: # legs down, half folded, and standing with the head in different ways
				var pose: Array = [[0.0, 0.0, 0.5, 0.0], [0.0, 0.0, 0.75, 0.0], [0.0, 0.0, 1.0, 0.0], [0.0, 0.0, 1.0, 0.7], [0.0, 0.9, 1.0, 0.0], [0.25, -0.45, 1.0, 0.0]][k - 6]
				mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, 0.9 + PI if k % 2 else PI * 0.5), Vector3(x, 0.0 if k > 7 else 0.2, 1.0)))
				mm.set_instance_custom_data(k, Color(pose[0], pose[1], pose[2], pose[3]))
		look_at_it(Vector3(0, 1.0, 0), 0.0, 6.0, 7.0)
		await take(words[0].path_join(kind + "_all"))
		look_at_it(Vector3(0.0, 0.25, 1.0), 0.0, 8.0, 2.4)
		await take(words[0].path_join(kind + "_near"))
		row.free()
	quit()
