extends "res://workshop/build_scenes.gd"
## Stands things on plain ground in the game's own light and takes pictures of them, for checking new art.
## Run:  godot --path game --script res://workshop/look.gd -- <folder> <width> <height> <shot> [shot ...]
## A shot is  name:thing:turn,tilt,distance[:option=value ...]  such as  side:shark:90,5,4:gape=1:lift=1.0
## Turn 0 looks from the front (+z). Options: lift and aim move the thing and the camera up, the rest set the shark's dials.

const Things := preload("res://workshop/things.gd")

var stage: Node3D
var eye: Camera3D


func _initialize() -> void:
	var a := deg_to_rad(SUN_TURN)
	var h := deg_to_rad(SUN_HEIGHT)
	sun_dir = Vector3(sin(a) * cos(h), sin(h), -cos(a) * cos(h))
	sky_turn = fposmod(SKY_SUN - SUN_TURN / 360.0, 1.0)
	make_paint()
	_run.call_deferred()


func _run() -> void:
	var words := OS.get_cmdline_user_args()
	root.size = Vector2i(int(words[1]), int(words[2]))
	set_the_stage()
	for i in range(3, words.size()):
		var s := words[i].split(":")
		var v := s[2].split_floats(",")
		var options := {}
		for o in s.slice(3):
			options[o.get_slice("=", 0)] = float(o.get_slice("=", 1))
		var thing := Things.make(self, s[1])
		stage.add_child(thing)
		thing.position.y = options.get("lift", 0.0)
		for n in thing.find_children("*", "MeshInstance3D", true, false):
			for dial: String in ["swim", "effort", "gape", "sting"]:
				if options.has(dial):
					((n as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter(dial, options[dial])
		look_at_it(Vector3(0, options.get("aim", 0.0), 0), v[0], v[1], v[2])
		await take(words[0].path_join(s[0]))
		thing.free()
	quit()


## Ground, sky, sun and pen, the same as in the game.
func set_the_stage() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	var screen := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var above := (load("res://materials/above_water.tres") as Environment).duplicate() as Environment
	var air := WorldEnvironment.new()
	air.environment = above
	stage.add_child(air)
	var sun := DirectionalLight3D.new()
	stage.add_child(sun)
	sun.basis = Basis.looking_at(-sun_dir)
	sun.light_color = Color(1.0, 0.86, 0.66)
	sun.light_energy = pow(1.35, 1.0 / 2.2) if screen else 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	if screen:
		above.fog_aerial_perspective = 0.0
		above.fog_light_color = Color(0.39, 0.46, 0.44)
	RenderingServer.global_shader_parameter_set(&"sun_direction", sun_dir)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	ground.mesh = plane
	var flat := (paint["scuffed"] as ShaderMaterial).duplicate() as ShaderMaterial
	flat.set_shader_parameter("tint", Color(0.62, 0.60, 0.52))
	flat.set_shader_parameter("texture_scale", 0.001)
	ground.material_override = flat
	stage.add_child(ground)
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
	eye.fov = 40.0
	eye.near = 0.05
	eye.far = 4000.0
	stage.add_child(eye)
	eye.make_current()
	root.msaa_3d = Viewport.MSAA_4X


func look_at_it(middle: Vector3, turn: float, tilt: float, distance: float) -> void:
	var b := Basis.from_euler(Vector3(deg_to_rad(-tilt), deg_to_rad(turn), 0))
	eye.global_transform = Transform3D(b, middle + b * Vector3(0, 0, distance))


func take(path: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path + ".png")
	print("saved ", path.get_file())
