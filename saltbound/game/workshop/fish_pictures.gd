extends "res://workshop/build_scenes.gd"
## Pictures of the fish for checking them, in the game's own light, with its own pen.
## Run:  godot --path game --script res://workshop/fish_pictures.gd -- <file.png> <width> <height> <view> [fish ...]
## view:  side, quarter, front, top, strike (mouth open), swim (one fish at eight places in a stroke), turn, thrash, dead, held

var _args: PackedStringArray


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	_run.call_deferred()


func _run() -> void:
	var wide := int(_args[1])
	var tall := int(_args[2])
	var view := _args[3]
	var kinds: PackedStringArray = _args.slice(4)
	if kinds.is_empty():
		for file in DirAccess.get_files_at("res://workshop/fish/"):
			if file.get_extension() == "json":
				kinds.append(file.get_basename())
	if view in ["swim", "turn", "thrash"]:
		var one := kinds[0]
		kinds = PackedStringArray()
		for i in 8:
			kinds.append(one)
	root.size = Vector2i(wide, tall)
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0.62, 0.72, 0.74)
	world.add_child(air)
	var compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.88, 0.70)
	sun.light_energy = pow(1.35, 1.0 / 2.2) if compat else 1.35
	world.add_child(sun)
	var from := Vector3(-0.55, 0.62, -0.50).normalized()
	sun.basis = Basis.looking_at(-from)
	RenderingServer.global_shader_parameter_set(&"sun_direction", from)
	var columns := ceili(sqrt(kinds.size() * float(wide) / tall * 0.55))
	var rows := ceili(float(kinds.size()) / columns)
	var cell := Vector2(1.0, 1.0 * columns * tall / wide / rows)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = cell.y * rows
	eye.near = 0.1
	eye.far = 20.0
	eye.basis = Basis(Vector3.UP, -PI * 0.5) # from its left side, so the nose is on the left
	eye.position = Vector3(-6.0, 0.0, 0.0)
	world.add_child(eye)
	eye.make_current()
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	for title: String in ["ink_outline", "ink_leaves"]:
		if title == "ink_leaves" and not compat:
			continue
		var pen := MeshInstance3D.new()
		pen.mesh = quad
		pen.material_override = load("res://materials/%s.tres" % title)
		pen.custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
		world.add_child(pen)
	for i in kinds.size():
		var fish: Node3D = (load("res://scenes/catch/fish_%s.tscn" % kinds[i]) as PackedScene).instantiate()
		var body: MeshInstance3D = fish.get_node("Body")
		var home := Node3D.new()
		home.position = Vector3(0, cell.y * (rows * 0.5 - 0.5 - i / columns), cell.x * (i % columns + 0.5 - columns * 0.5))
		home.add_child(fish)
		world.add_child(home)
		var box := body.mesh.get_aabb()
		fish.position = -box.get_center()
		var turned := Basis.IDENTITY
		var motion := Vector4(0.8, 0.55, 0.0, 0.0)
		var dials := Vector4(0.0, 1.0, 0.0, 0.0)
		match view:
			"side": motion.y = 0.0
			"quarter": turned = Basis.from_euler(Vector3(0, deg_to_rad(-48), 0)).rotated(Vector3.BACK, deg_to_rad(-14))
			"front": turned = Basis(Vector3.UP, deg_to_rad(-90))
			"top": turned = Basis(Vector3.BACK, deg_to_rad(-90))
			"strike":
				turned = Basis.from_euler(Vector3(0, deg_to_rad(-35), 0))
				dials.x = 1.0
			"swim":
				turned = Basis(Vector3.BACK, deg_to_rad(-60))
				motion = Vector4(TAU * i / 8.0, 1.0, 0.0, 0.0)
			"turn":
				turned = Basis(Vector3.BACK, deg_to_rad(-60))
				motion.z = -1.4 + 2.8 * i / 7.0
			"thrash":
				turned = Basis(Vector3.BACK, deg_to_rad(-60))
				motion = Vector4(TAU * i / 8.0, 0.4, 0.0, 0.8)
			"dead": dials.z = 1.0
		var seen := Transform3D(turned) * box
		var size := minf(cell.x * 0.90 / maxf(seen.size.z, 0.001), cell.y * 0.84 / maxf(seen.size.y, 0.001))
		home.basis = turned.scaled(Vector3.ONE * size)
		body.set_instance_shader_parameter(&"motion", motion)
		body.set_instance_shader_parameter(&"dials", dials)
		var label := Label.new()
		label.text = kinds[i].replace("_", " ")
		label.position = Vector2(wide * (i % columns) / float(columns) + 6, tall * (i / columns) / float(rows) + 2)
		label.add_theme_color_override("font_color", Color(0.05, 0.07, 0.09))
		label.add_theme_font_size_override("font_size", 13)
		root.add_child(label)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_args[0])
	print("saved ", _args[0])
	quit()
