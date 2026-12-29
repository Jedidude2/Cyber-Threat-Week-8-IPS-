extends "res://workshop/make_icons.gd"
## Draws an icon of every fish from its own model, side on with its nose to the left, into assets/icons/fish_<name>.png.
## They are 256 dots wide and 128 tall, and clear round the fish, so the log book can make a dark shape out of one.
## Run it after ./build.sh import, with the same command that build.sh uses for make_icons.gd:
##   xvfb-run -a godot --path game --rendering-method gl_compatibility --rendering-driver opengl3 --script res://workshop/make_fish_icons.gd [-- name ...]
## then ./build.sh import once more.

const WIDE := 256


func _run() -> void:
	_set_up()
	_room.size = Vector2i(1024, 1024) # drawn square, and the middle half is kept
	_desk.size = Vector2i(WIDE, WIDE)
	(_desk.get_child(0) as Control).size = Vector2(WIDE, WIDE)
	_finish.set_shader_parameter("line", 0.0085)
	_finish.set_shader_parameter("edge", 0.0060)
	_pen.set_shader_parameter("width", 2.6)
	_eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	_eye.near = 0.05
	_eye.far = 20.0
	_sun.shadow_enabled = false
	_sun.light_energy = pow(1.5, 1.0 / 2.2)
	var kinds := OS.get_cmdline_user_args()
	if kinds.is_empty():
		for file in DirAccess.get_files_at("res://workshop/fish/"):
			if file.get_extension() == "json":
				kinds.append(file.get_basename())
	for kind in kinds:
		var fish := (load("res://scenes/catch/fish_%s.tscn" % kind) as PackedScene).instantiate() as Node3D
		var body: MeshInstance3D = fish.get_node("Body")
		_room.add_child(fish)
		body.set_instance_shader_parameter(&"motion", Vector4(0.8, 0.0, 0.0, 0.0))
		body.set_instance_shader_parameter(&"dials", Vector4(0.0, 1.0, 0.0, 0.0))
		var box := body.mesh.get_aabb()
		var across := maxf(box.size.z / 0.93, box.size.y / 0.44) # room for the line round it
		_eye.size = across
		_eye.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), box.get_center() - Vector3(8.0, 0.0, 0.0))
		var from := Vector3(-0.64, 0.62, -0.45).normalized()
		_sun.basis = Basis.looking_at(-from)
		RenderingServer.global_shader_parameter_set(&"sun_direction", from)
		for i in 3:
			await RenderingServer.frame_post_draw
		var picture := _desk.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		picture.get_region(Rect2i(0, WIDE / 4, WIDE, WIDE / 2)).save_png(FOLDER + "fish_%s.png" % kind)
		fish.free()
	print("fish icons drawn: ", kinds.size())
	quit()

