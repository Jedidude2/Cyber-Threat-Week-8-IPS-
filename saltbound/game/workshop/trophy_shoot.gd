extends SceneTree
## Pictures of tanks, the cabinet, the pond, treasure in the hand, maps and holes, in the real game. Run it like shoot.gd.
##   name:deck:x,y,z:yaw,pitch[:secs]   measured from the raft      name:x,y,z:yaw,pitch[:secs]  in the world      name:start[:secs]  the player's own eyes
##   me:x,y,z:yaw,pitch    aboard:x,z:yaw,pitch    hour:21.5    wait:3    tool:spade    goods:20    use:1 holds the button   use:0
##   tanks:3   cabinet:full   pond:open   carry:treasure_brass_compass   nothing:1   map:0   hide:Node

var _shots: Array[PackedStringArray] = []
var _folder := ""
var world: Node3D
var player: Node3D
var ship: Node3D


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
	(load("res://scripts/warm_up.gd") as GDScript).get("_kept")["not now"] = null
	_draw(false)
	change_scene_to_file("res://scenes/world.tscn")
	await process_frame
	await process_frame
	world = current_scene
	player = world.get("player")
	ship = world.get("ship")
	var free := Camera3D.new()
	free.fov = 60.0
	free.near = 0.05
	free.far = 4000.0
	world.add_child(free)
	var deck: Node = ship.get("deck")
	for x in range(-3, 3):
		for y in range(-3, 3):
			if not deck.get("floors").has(Vector2i(x, y)):
				deck.call("add_floor", &"floor", Vector2i(x, y))
	for s in _shots:
		match s[0]:
			"hour", "rain", "wind":
				root.get_node("Weather").call("pose", s[0], s[1])
				continue
			"wait":
				await _wait(float(s[1]))
				continue
			"hide":
				world.get_node(s[1]).visible = false
				continue
			"me":
				var at := s[1].split_floats(",")
				var way := s[2].split_floats(",")
				player.call("go_home", Transform3D(Basis(Vector3.UP, deg_to_rad(way[0])), Vector3(at[0], at[1], at[2])))
				player.set("pitch", deg_to_rad(way[1]))
				continue
			"aboard":
				var at := s[1].split_floats(",")
				var way := s[2].split_floats(",")
				player.call("go_home", ship.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(way[0])), Vector3(at[0], 0.4, at[1])))
				player.set("pitch", deg_to_rad(way[1]))
				continue
			"tool":
				(player.get("hands") as Node).call("give", StringName(s[1]))
				continue
			"goods":
				(player.get("pockets") as Node).call("add_all", {&"timber": int(s[1]), &"rope": int(s[1]), &"twine": int(s[1]), &"old_coin": int(s[1]), &"shark_tooth": 4, &"medal": 2}, true)
				continue
			"use":
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = s[1] == "1"
				Input.parse_input_event(e)
				continue
			"nothing":
				var had: Node = player.call("hand_over")
				if had:
					had.queue_free()
				continue
			"carry":
				var loose := world.find_child("Loose", true, false)
				player.call("take_up", loose.call("drop", StringName(s[1]), player.global_transform.translated_local(Vector3(0, 1.0, -0.8))))
				continue
			"map":
				var hunt := world.find_child("TreasureHunt", true, false)
				hunt.get("spots")[int(s[1])]["map"] = true
				(player.get("hands") as Node).call("give", &"map")
				(player.get("hands") as Node).call("tool_named", &"map").call("show_new", int(s[1]))
				continue
			"tanks":
				var kinds := [[&"blue_tang", 0.4], [&"clownfish", 0.05], [&"butterflyfish", 0.2], [&"moorish_idol", 0.3], [&"lionfish", 0.9], [&"mandarinfish", 0.04], [&"blue_tang", 0.3], [&"butterflyfish", 0.18], [&"clownfish", 0.04]]
				for i in int(s[1]):
					var tank: Node = deck.call("add_thing", &"tank", Vector2i(i - 2, -1), 0)
					tank.set("look", i % 3)
					tank.call("_show_inside")
					await process_frame
					await process_frame
					for k in 3:
						var one: Array = kinds[(i * 3 + k) % kinds.size()]
						tank.call("put_fish", {"kind": one[0], "kilos": one[1], "by": 0})
				continue
			"cabinet":
				var c: Node = deck.call("add_thing", &"cabinet", Vector2i(1, -1), 0)
				if s[1] == "full":
					var crew := world.find_child("Crew", true, false)
					for id: StringName in load("res://scripts/treasures.gd").ALL:
						c.call("put_in", id)
					for kind: StringName in [&"blue_tang", &"clownfish", &"trevally", &"barracuda", &"lionfish", &"coral_trout"]:
						crew.call("caught", kind, load("res://scripts/species.gd").ALL[kind].kilos.y * 1.3, player)
					c.set("goods", {&"old_coin": 23, &"shark_tooth": 4, &"medal": 3, &"gold_ring": 2})
				c.call("_show")
				continue
			"pond":
				var pond := world.find_child("Pond", true, false)
				pond.set("built", s[1] != "none")
				pond.set("open", s[1] == "open")
				pond.set("_up", 1.42 if s[1] == "open" else 0.0)
				var big: Array[Dictionary] = [{"kind": &"trevally", "kilos": 24.0, "by": 0}, {"kind": &"maori_wrasse", "kilos": 60.0, "by": 0}, {"kind": &"barracuda", "kilos": 11.0, "by": 0},
					{"kind": &"coral_trout", "kilos": 6.0, "by": 0}, {"kind": &"mahi_mahi", "kilos": 12.0, "by": 0}, {"kind": &"red_emperor", "kilos": 8.0, "by": 0}, {"kind": &"trevally", "kilos": 15.0, "by": 0}]
				pond.set("fish", big if s[1] != "none" else [] as Array[Dictionary])
				pond.call("_show", true)
				continue
		var wait := 0.6
		if s[1] == "start":
			wait = float(s[2]) if s.size() > 2 else 0.6
			(world.get("hud") as Control).visible = true
			(player.get("camera") as Camera3D).make_current()
			await _wait(wait)
		else:
			(world.get("hud") as Control).visible = false
			var o := 1 if s[1] != "deck" else 2
			var p := s[o].split_floats(",")
			var r := s[o + 1].split_floats(",")
			wait = float(s[o + 2]) if s.size() > o + 2 else 0.6
			free.make_current()
			await _wait(wait)
			var at := Transform3D(Basis.from_euler(Vector3(deg_to_rad(r[1]), deg_to_rad(r[0]), 0)), Vector3(p[0], p[1], p[2]))
			free.global_transform = ship.global_transform * at if o == 2 else at
			free.environment = root.get_node("Weather").call("below_for", free) if free.global_position.y < -0.3 else null
		_draw(true)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [_folder, s[0]])
		print("saved ", s[0])
		_draw(false)
	_draw(true)
	quit()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _draw(yes: bool) -> void:
	if RenderingServer.get_current_rendering_driver_name() != "vulkan":
		RenderingServer.render_loop_enabled = yes
