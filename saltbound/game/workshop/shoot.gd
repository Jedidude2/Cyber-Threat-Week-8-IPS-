extends SceneTree
## Takes pictures of the game for checking the look.
## Run:  godot --path game --script res://workshop/shoot.gd -- <folder> <width> <height> <shot> [shot ...]
## A shot is  name:x,y,z:yaw,pitch[:seconds]  or  hide:Node  or  show:Node  or  menu:open  or  title:on  in world coordinates, or  name:start  for the player's own first view.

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
		if s[0] == "menu":
			(world.get("menu") as Control).call("open" if s[1] == "open" else "close")
			continue
		if s[0] == "hide" or s[0] == "show": # hide:NodeName  or  show:NodeName
			world.get_node(s[1]).visible = s[0] == "show"
			continue
		var wait := 0.6 if s.size() < 4 else float(s[3])
		if s[1] == "start":
			(player.get("camera") as Camera3D).make_current()
		else:
			(world.get("hud") as Control).visible = false
			free.make_current()
			var p := s[1].split_floats(",")
			var r := s[2].split_floats(",")
			free.global_position = Vector3(p[0], p[1], p[2])
			free.rotation_degrees = Vector3(r[1], r[0], 0)
			free.environment = world.get("below") if p[1] < -0.3 else null
		await create_timer(wait).timeout
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png("%s/%s.png" % [_folder, s[0]])
		print("saved ", s[0], " ", image.get_size())
	quit()
