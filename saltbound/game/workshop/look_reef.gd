extends "res://workshop/build_scenes.gd"
## Stands coral, weed and sea creatures on the sea bed in their own light and takes pictures of them.
## Run:  godot --path game --script res://workshop/look_reef.gd -- <folder> <width> <height> <shot> [shot ...]
## A shot is  name:thing,thing=tint,...:turn,tilt,distance[:deep=4][:gap=1.6]   A tint is a colour such as e07a5f

const Reef := preload("res://workshop/build/reef.gd")

var stage: Node3D
var eye: Camera3D
var bed: MeshInstance3D


func _initialize() -> void:
	var a := deg_to_rad(SUN_TURN)
	var h := deg_to_rad(SUN_HEIGHT)
	sun_dir = Vector3(sin(a) * cos(h), sin(h), -cos(a) * cos(h))
	sky_turn = fposmod(SKY_SUN - SUN_TURN / 360.0, 1.0)
	find_parts()
	make_paint()
	ask(&"paint", [self])
	_run.call_deferred()


func _run() -> void:
	var words := OS.get_cmdline_user_args()
	root.size = Vector2i(int(words[1]), int(words[2]))
	set_the_stage()
	for i in range(3, words.size()):
		var s := words[i].split(":")
		var v := s[2].split_floats(",")
		var deep := 4.0
		var gap := 1.6
		for o in s.slice(3):
			if o.begins_with("deep="):
				deep = float(o.get_slice("=", 1))
			if o.begins_with("gap="):
				gap = float(o.get_slice("=", 1))
		bed.position.y = -deep
		var row := Node3D.new()
		stage.add_child(row)
		var list := s[1].split(",")
		for k in list.size():
			var title := list[k].get_slice("=", 0)
			var m := MeshInstance3D.new()
			m.mesh = model(title)
			m.material_override = paint[Reef.paint_for(title)]
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.use_colors = true
			many.use_custom_data = true
			many.mesh = m.mesh
			many.instance_count = 1
			many.set_instance_transform(0, Transform3D.IDENTITY)
			many.set_instance_color(0, Color.WHITE)
			many.set_instance_custom_data(0, Color(list[k].get_slice("=", 1)) if list[k].contains("=") else Color.WHITE)
			var mm := MultiMeshInstance3D.new()
			mm.multimesh = many
			mm.material_override = m.material_override
			mm.position = Vector3((k - (list.size() - 1) * 0.5) * gap, -deep, 0)
			row.add_child(mm)
			m.free()
		var b := Basis.from_euler(Vector3(deg_to_rad(-v[1]), deg_to_rad(v[0]), 0))
		eye.global_transform = Transform3D(b, Vector3(0, -deep + 0.35, 0) + b * Vector3(0, 0, v[2]))
		for f in 4:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(words[0].path_join(s[0]) + ".png")
		print("saved ", s[0])
		row.free()
	quit()


func set_the_stage() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	var screen := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var air := WorldEnvironment.new()
	air.environment = load("res://materials/below_water.tres")
	stage.add_child(air)
	var sun := DirectionalLight3D.new()
	stage.add_child(sun)
	sun.basis = Basis.looking_at(-sun_dir)
	sun.light_color = Color(1.0, 0.86, 0.66)
	sun.light_energy = pow(1.35, 1.0 / 2.2) if screen else 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	RenderingServer.global_shader_parameter_set(&"sun_direction", sun_dir)
	bed = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	bed.mesh = plane
	bed.material_override = paint["sea_floor"]
	stage.add_child(bed)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	for title: String in ["ink", "ink_leaves"]:
		if title == "ink_leaves" and not screen:
			continue
		var pen := MeshInstance3D.new()
		pen.mesh = quad
		pen.material_override = paint[title]
		pen.custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
		pen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(pen)
	eye = Camera3D.new()
	eye.fov = 45.0
	eye.near = 0.05
	eye.far = 4000.0
	stage.add_child(eye)
	eye.make_current()
	root.msaa_3d = Viewport.MSAA_4X
