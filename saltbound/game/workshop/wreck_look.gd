extends SceneTree
## Takes pictures of the shipwreck. Like shoot.gd, but it can stand anywhere aboard and turn the power on.
## Run:  godot --path game --fixed-fps 60 --script res://workshop/wreck_look.gd -- <folder> <width> <height> <shot> [shot ...]
## A shot is  name:x,y,z:yaw,pitch  in the world,  or  name:stern:x,y,f:x,y,f  from one spot aboard to another, measured the
## way tools/wreck_ship.py does (starboard, up from the keel, forward from the stern). "bow" works the same.
## power:0.4  lights the lamps that far along the cable.  open:1  takes the hatch cover away.  hide:Node  leaves something out.
## torch:1  shines a light from the camera.  wait:3  lets time pass.  fov:80

var _shots: Array[PackedStringArray] = []
var _folder := ""


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_folder = a[0]
	root.size = Vector2i(int(a[1]), int(a[2]))
	for i in range(3, a.size()):
		_shots.append(a[i].split(":"))
	_run.call_deferred()


## Lets the game run without drawing it, which is much faster here. This needs --fixed-fps.
func _wait(frames: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in frames:
		await process_frame
	RenderingServer.render_loop_enabled = true


func _run() -> void:
	var settings := root.get_node("Settings")
	settings.set("graphics", 3)
	settings.call("apply")
	(load("res://scripts/warm_up.gd") as GDScript).get("_kept")["not now"] = null # drawing one of everything takes minutes without a graphics card
	change_scene_to_file("res://scenes/world.tscn")
	await process_frame
	await process_frame
	var world := current_scene
	var wreck: Node3D = world.get_node("Wreck")
	var free := Camera3D.new()
	free.fov = 72.0
	free.near = 0.05
	free.far = 4000.0
	world.add_child(free)
	free.make_current()
	var lamp := SpotLight3D.new()
	lamp.spot_range = 16.0
	lamp.spot_angle = 26.0
	lamp.light_energy = 5.0
	lamp.light_color = Color(1.0, 0.93, 0.80)
	lamp.visible = false
	free.add_child(lamp)
	for i in 6:
		await process_frame # the warm up draws everything once
	await _wait(60)
	(world.get("hud") as Control).visible = false
	for s in _shots:
		match s[0]:
			"power", "open":
				_set_paint({"power": "power", "open": "opened"}[s[0]] as String, float(s[1]))
				continue
			"torch":
				lamp.visible = s[1] == "1"
				continue
			"fov":
				free.fov = float(s[1])
				continue
			"wait":
				await _wait(int(float(s[1]) * 60.0))
				continue
			"hide", "show":
				(world.get_node(s[1]) as Node3D).visible = s[0] == "show"
				continue
		if s[1] in ["stern", "bow"]:
			var half: Node3D = wreck.get_node(s[1].capitalize())
			var p := s[2].split_floats(",")
			var q := s[3].split_floats(",")
			var eye := half.global_transform * Vector3(p[0], p[1], -p[2])
			var to := half.global_transform * Vector3(q[0], q[1], -q[2])
			free.look_at_from_position(eye, to)
		else:
			var p := s[1].split_floats(",")
			var r := s[2].split_floats(",")
			free.global_position = Vector3(p[0], p[1], p[2])
			free.rotation_degrees = Vector3(r[1], r[0], 0)
		free.environment = world.get("below") if free.global_position.y < 0.0 else null
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [_folder, s[0]])
		print("saved ", s[0], "  eye ", free.global_position.snapped(Vector3.ONE * 0.1))
	quit()


func _set_paint(dial: String, to: float) -> void:
	for file in DirAccess.get_files_at("res://materials"):
		if file.begins_with("wreck"):
			(load("res://materials/" + file) as ShaderMaterial).set_shader_parameter(dial, to)
