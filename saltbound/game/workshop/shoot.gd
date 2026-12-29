extends SceneTree
## Takes pictures of the game for checking the look.
## Run:  godot --path game --script res://workshop/shoot.gd -- <folder> <width> <height> <shot> [shot ...]
## A shot is  name:x,y,z:yaw,pitch[:seconds]  in world coordinates, or  name:start[:seconds]  for what the player sees with
## their own eyes. These change something for the shots that come after them:
##   hide:Node  show:Node  menu:open  title:on      me:x,y,z:yaw,pitch  puts the player there, for "start" shots
##   tool:axe  gives them a tool and puts it in their hand      goods:20  fills their pockets      wait:3  lets time pass
##   press:W  holds a key down until  let_go:W
##   hour:21.5  rain:0.8  wind:x,y  squall:500,30 (metres off, degrees to the right of -z)  bow:1 (a rainbow)  for the weather
## Give Godot  --fixed-fps 60  as well: then waiting costs next to nothing, because only the last few frames are drawn.

var _shots: Array[PackedStringArray] = []
var _folder := ""


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_folder = a[0]
	root.size = Vector2i(int(a[1]), int(a[2]))
	for i in range(3, a.size()):
		_shots.append(a[i].split(":"))
	_run.call_deferred()


func _run() -> void:
	var settings := root.get_node("Settings")
	settings.set("graphics", 3)
	settings.call("apply")
	(load("res://scripts/warm_up.gd") as GDScript).get("_kept")["not now"] = null # drawing one of everything takes minutes without a graphics card
	_draw(false)
	change_scene_to_file("res://scenes/world.tscn")
	await process_frame
	await process_frame
	var world := current_scene
	var player: Node3D = world.get("player")
	var free := Camera3D.new()
	free.fov = 68.0
	free.near = 0.05
	free.far = 4000.0
	world.add_child(free)
	for s in _shots:
		if s[0] == "title": # title:on  puts the name of the game over the picture
			var label := Label.new()
			label.text = "Saltbound"
			label.add_theme_font_override("font", load("res://assets/fonts/marker.woff2"))
			label.add_theme_font_size_override("font_size", 210)
			label.add_theme_constant_override("outline_size", 46)
			label.add_theme_color_override("font_color", Color(0.98, 0.72, 0.26))
			label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.07))
			label.set_anchors_preset(Control.PRESET_FULL_RECT)
			label.offset_top = 90
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			world.get_node("Screen").add_child(label)
			continue
		if s[0] in ["hour", "rain", "wind", "squall", "bolt", "bow"]:
			root.get_node("Weather").call("pose", s[0], s[1])
			continue
		if s[0] == "menu":
			(world.get("menu") as Control).call("open" if s[1] == "open" else "close")
			continue
		if s[0] == "hide" or s[0] == "show": # hide:NodeName  or  show:NodeName
			world.get_node(s[1]).visible = s[0] == "show"
			continue
		if s[0] == "me":
			var at := s[1].split_floats(",")
			var way := s[2].split_floats(",")
			player.call("go_home", Transform3D(Basis(Vector3.UP, deg_to_rad(way[0])), Vector3(at[0], at[1], at[2])))
			player.set("pitch", deg_to_rad(way[1]))
			continue
		if s[0] == "tool":
			(player.get("hands") as Node).call("give", StringName(s[1]))
			continue
		if s[0] == "goods":
			var all := {}
			for kind: StringName in load("res://scripts/catalogue.gd").GOODS: # by its file, or it would be read before the sea is there
				all[kind] = int(s[1])
			(player.get("pockets") as Node).call("add_all", all, true)
			continue
		if s[0] == "press" or s[0] == "let_go": # press:W  holds a key down until  let_go:W
			var e := InputEventKey.new()
			e.physical_keycode = OS.find_keycode_from_string(s[1])
			e.keycode = e.physical_keycode
			e.pressed = s[0] == "press"
			Input.parse_input_event(e)
			continue
		if s[0] == "wait":
			await _wait(float(s[1]))
			continue
		var wait := 0.6 if s.size() < 4 else float(s[3])
		if s[1] == "start":
			if s.size() > 2:
				wait = float(s[2])
			(world.get("hud") as Control).visible = true
			(player.get("camera") as Camera3D).make_current()
		else:
			(world.get("hud") as Control).visible = false
			free.make_current()
			var p := s[1].split_floats(",")
			var r := s[2].split_floats(",")
			free.global_position = Vector3(p[0], p[1], p[2])
			free.rotation_degrees = Vector3(r[1], r[0], 0)
			free.environment = root.get_node("Weather").call("below_for", free) if p[1] < -0.3 else null
		await _wait(wait)
		_draw(true)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png("%s/%s.png" % [_folder, s[0]])
		print("saved %s %s, %d draws, %d things, %.2f million triangles" % [s[0], image.get_size(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
		_draw(false)
	_draw(true)
	quit()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## Vulkan draws nothing at all for a while after it has been stopped, so that one keeps going. A comment for later: if the
## game ever gets GPUParticles3D, they only move on while drawing, and this has to go.
func _draw(yes: bool) -> void:
	if RenderingServer.get_current_rendering_driver_name() != "vulkan":
		RenderingServer.render_loop_enabled = yes
