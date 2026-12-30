extends SceneTree
## Takes pictures of the game for checking the look.
## Run:  godot --path game --script res://workshop/shoot.gd -- <folder> <width> <height> <shot> [shot ...]
## A shot is  name:x,y,z:yaw,pitch[:seconds]  in world coordinates, or  name:start[:seconds]  for what the player sees with
## their own eyes. These change something for the shots that come after them:
##   hide:Node  show:Node  menu:open  title:on      me:x,y,z:yaw,pitch  puts the player there, for "start" shots
##   tool:axe  gives them a tool and puts it in their hand      goods:20  fills their pockets      wait:3  lets time pass
##   press:W  holds a key down until  let_go:W        wear:head_torch  puts something on them      body:on  shows how others see them
##   at:Wreck/Stern:3,2,-16:yaw,pitch  is like me: but measured from that part of the world
##   two:x,y,z:yaw,pitch  a second player joins there, with a lit torch on their head
##   hose:40  gives the player the mouthpiece of the pump, with that many seconds of air in the tank
##   thing:pump,0,0,0  puts a thing on the raft: its piece and how it is turned       lift:salvage_crate,0.8  ties lift bags to one and fills them this far
##   home:-30,-54,20  puts up a furnished home on the home island there, turned that far. in:1.5,1.6,3:yaw,pitch  then is like me: but measured from it
##   storm:-60  is a minute before a storm breaks and storm:60 a minute after it      bolt:40,300,0.03,0.6  lightning: which way, metres off, seconds ago, shape
##   do:supply_run,start  asks the first one in that group to do something. What follows the second comma goes with it
##   of:town_place:3,1,2:yaw,pitch  is like at: but measured from the first one in that group      radio:some_words  are heard on the radio      page:name  is the page for the ship's name
##   wave:1.0  lets time pass until a wave stands that high above the eyes in front of them
##   raft:120,-260,40  puts the raft there with its bow turned that way, and everybody on it. deck:0,2:yaw,pitch  then is like me: but on its deck
##   town:grown  everything the jobs can add to Container Town is there
##   hour:21.5  rain:0.8  wind:x,y  squall:500,30 (metres off, degrees to the right of -z)  bow:1 (a rainbow)  for the weather
## Give Godot  --fixed-fps 60  as well: then waiting costs next to nothing, because only the last few frames are drawn.

var _shots: Array[PackedStringArray] = []
var _folder := ""
var _home: Node3D = null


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
		if s[0] in ["hour", "rain", "wind", "squall", "bolt", "bow", "storm"]:
			root.get_node("Weather").call("pose", s[0], s[1])
			if s[0] == "storm":
				var way: Vector2 = root.get_node("Weather").call("storm_way")
				print("saved nothing: you look at the storm with a yaw of %.0f" % rad_to_deg(atan2(way.x, way.y)))
				player.call("say", "", 0.0) # it has only just been told that there is one coming, and that would still be on the screen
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
		if s[0] == "raft":
			var to := s[1].split_floats(",")
			var ship := world.get("ship") as Node3D
			ship.get_node("Anchor").call("unpack", {"x": to[0], "z": to[1], "turn": deg_to_rad(to[2] if to.size() > 2 else 0.0)})
			for i in 40:
				await physics_frame
			continue
		if s[0] == "do":
			var what := s[1].split(",")
			var args: Array = []
			for a in what.slice(2):
				args.append(player if a == "me" else (int(a) if a.is_valid_int() else a))
			get_first_node_in_group(what[0]).callv(what[1], args)
			await _wait(0.2)
			continue
		if s[0] == "of":
			var from := s[2].split_floats(",")
			var way := s[3].split_floats(",")
			var place := (get_first_node_in_group(s[1]) as Node3D).global_transform
			player.call("go_home", place * Transform3D(Basis(Vector3.UP, deg_to_rad(way[0])), Vector3(from[0], from[1], from[2])))
			player.set("pitch", deg_to_rad(way[1]))
			continue
		if s[0] == "radio":
			(player.get("hud") as Node).get_node("Radio").call("hear", [s[1].replace("_", " ")])
			continue
		if s[0] == "page":
			load("res://scripts/name_page.gd").call("open_for", player, player, get_first_node_in_group("supply_run"))
			continue
		if s[0] == "wave":
			var sea := root.get_node("Sea")
			for i in 2400:
				await physics_frame
				var eye := (player.get("camera") as Camera3D).global_transform
				var ahead := -eye.basis.z * Vector3(1, 0, 1)
				var top := -INF
				for far: float in [9.0, 13.0, 17.0, 22.0]:
					var at := eye.origin + ahead.normalized() * far
					top = maxf(top, sea.call("height_at", at.x, at.z))
				if top > eye.origin.y + float(s[1]):
					break
			continue
		if s[0] == "deck":
			var from := s[1].split_floats(",")
			var way := s[2].split_floats(",")
			var ship := world.get("ship") as Node3D
			player.call("go_home", ship.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(way[0])), Vector3(from[0], 0.35, from[1])))
			player.set("pitch", deg_to_rad(way[1]))
			player.call("say", "", 0.0)
			continue
		if s[0] == "at":
			var from := s[2].split_floats(",")
			var way := s[3].split_floats(",")
			player.call("go_home", Transform3D(Basis(Vector3.UP, deg_to_rad(way[0])), (world.get_node(s[1]) as Node3D).global_transform * Vector3(from[0], from[1], from[2])))
			player.set("pitch", deg_to_rad(way[1]))
			continue
		if s[0] == "home":
			var where := s[1].split_floats(",")
			_home = load("res://workshop/home_stage.gd").build(world, where[0], where[1], where[2])
			continue
		if s[0] == "in":
			var from := s[1].split_floats(",")
			var way := s[2].split_floats(",")
			player.call("go_home", Transform3D(_home.global_transform.basis * Basis(Vector3.UP, deg_to_rad(way[0])), _home.global_transform * Vector3(from[0], from[1], from[2])))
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
		if s[0] == "wear":
			(player.get("pockets") as Node).call("add_all", {StringName(s[1]): 1}, true)
			(player.get("outfit") as Node).call("put_on", StringName(s[1]))
			continue
		if s[0] == "body":
			world.call("_give_a_body", player)
			free.cull_mask = 0xFFFFF & ~(0b11 << 10)
			continue
		if s[0] == "town": # town:grown shows everything the jobs can add to Container Town
			var grows := get_first_node_in_group(&"town_place").get("grows") as Node3D
			for n in grows.get_children():
				get_first_node_in_group(&"town").call("grow", StringName(String(n.name).to_snake_case()))
			(grows.get("fresh") as Array).clear()
			continue
		if s[0] == "thing":
			var t := s[1].split(",")
			((world.get("ship") as Node).get("deck") as Object).call("add_thing", StringName(t[0]), Vector2i(int(t[1]), int(t[2])), int(t[3]))
			continue
		if s[0] == "two":
			var at := s[1].split_floats(",")
			var way := s[2].split_floats(",")
			var other: Node3D = world.call("come_in", 2, 1)
			(other.get("pockets") as Node).call("add_all", {&"head_torch": 1}, true)
			(other.get("head") as Node).get_node("Torch").call("press")
			other.call("go_home", Transform3D(Basis(Vector3.UP, deg_to_rad(way[0])), Vector3(at[0], at[1], at[2])))
			other.set("pitch", deg_to_rad(way[1]))
			continue
		if s[0] == "hose":
			for n in get_nodes_in_group(&"things"):
				if n.get("kind") == &"pump":
					n.set("air", float(s[1]))
					n.call("_take", player)
			continue
		if s[0] == "lift":
			var t := s[1].split(",")
			for n in get_nodes_in_group(&"heavy"):
				if n.get("kind") == StringName(t[0]):
					var lift := n.get_node("Lift")
					for i in int(lift.get("room")):
						lift.call("tie_on", clampf(float(t[1]) * float(lift.get("bagfuls")) - i, 0.0, 1.0))
					break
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
		print("saved %s %s, %d draws, %d things, %.2f million triangles, %d MB of pictures and %d MB of shapes" % [s[0], image.get_size(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576])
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
