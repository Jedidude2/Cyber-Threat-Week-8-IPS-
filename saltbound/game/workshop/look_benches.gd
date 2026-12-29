extends SceneTree
## Pictures of the benches, idle and working. Run it with  SHOOT=res://workshop/look_benches.gd pic.sh ...
## Shots:  name:bench:state:view[:hour]   state is idle or work, view is front, side, near or eyes (what the player sees).

var _folder: String
var _shots: Array[PackedStringArray] = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_folder = a[0]
	root.size = Vector2i(int(a[1]), int(a[2]))
	for s in a.slice(3):
		_shots.append(s.split(":"))
	_run()


func _run() -> void:
	(load("res://scripts/warm_up.gd") as GDScript).get("_kept")["not now"] = null # drawing one of everything takes minutes without a graphics card
	RenderingServer.render_loop_enabled = false
	change_scene_to_file("res://scenes/world.tscn")
	await process_frame
	await process_frame
	var world := current_scene
	var player: Node3D = world.get("player")
	var weather := root.get_node("Weather")
	(world.get("shark") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	var free := Camera3D.new()
	free.fov = 60.0
	free.near = 0.05
	world.add_child(free)
	var ship: Node3D = world.get("ship")
	var deck: Node = ship.get("deck")
	var cells := []
	for x in range(-1, 3):
		for y in range(-1, 2):
			cells.append({"x": x, "y": y, "kind": "floor"})
	deck.call("unpack", cells)
	await _frames(6)
	for s in _shots:
		weather.call("pose", "hour", s[4] if s.size() > 4 else "16.5")
		for t: Node3D in deck.call("things"):
			deck.call("remove_thing", (deck.get_script() as GDScript).call("cell_at", ship.to_local(t.global_position)))
		await process_frame
		player.call("go_home", Transform3D(Basis.IDENTITY, ship.to_global(Vector3(0.75, 0.05, 1.62))))
		var bench: Node3D = deck.call("add_thing", StringName(s[1]), Vector2i(0, 0), 0)
		await _frames(8)
		if s[2] == "work":
			await _work(s[1], bench, player)
		var ahead := bench.global_transform
		var look := ahead * Vector3(0, 0.62, -0.3)
		match s[3]:
			"eyes":
				(player.get("camera") as Camera3D).make_current()
				player.set("yaw", 0.0)
				var aim := {"loom": -0.52, "drying_rack": -0.18, "workbench": -0.55, "furnace": -0.68, "rain_barrel": -0.75}.get(s[1], -0.78) as float
				player.set("pitch", aim)
				await _frames(8)
			"near": free.global_position = ahead * Vector3(0.12, 1.12, 0.62)
			"side": free.global_position = ahead * Vector3(1.5, 1.15, 1.0)
			_: free.global_position = ahead * Vector3(-0.35, 1.35, 1.75)
		(world.get("hud") as Control).visible = s[3] == "eyes"
		if s[3] != "eyes":
			free.make_current()
			free.look_at(look + Vector3(0, -0.12 if s[3] == "near" else 0.0, 0))
			player.call("go_home", Transform3D(Basis.IDENTITY, ship.to_global(Vector3(-1.2, 0.05, 1.9))))
			await _frames(4)
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [_folder, s[0]])
		print("saved ", s[0])
		RenderingServer.render_loop_enabled = false
	RenderingServer.render_loop_enabled = true
	quit()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Smoke that has been rising for a while.
func _puffs(bench: Node3D) -> void:
	for p: CPUParticles3D in bench.find_children("*", "CPUParticles3D", true, false):
		p.preprocess = 2.5
		p.restart()
	await _frames(20)


func _work(kind: String, bench: Node3D, player: Node3D) -> void:
	var hands: Node = (player.get("hands") as Node).call("tool_named", &"bench_work")
	match kind:
		"grill":
			bench.call("unpack", {"lit": true, "heat": 1.0, "fuel": [{"kind": "timber", "left": 50}, {"kind": "timber", "left": 60}, {"kind": "timber", "left": 60}], "pot": {"raw_fish": 2, "seaweed": 1, "coconut": 1}, "stew": 12,
				"on": [{"kind": "raw_fish", "time": 2}, {"kind": "raw_fish", "time": 23}, {"kind": "crab_meat", "time": 22}, {"kind": "raw_fish", "time": 62}]})
			await _puffs(bench)
		"furnace":
			bench.call("unpack", {"lit": true, "heat": 1.0, "fuel": 200, "of": "scrap", "waiting": 3, "melted": 20, "done": 1, "ledge": [{"kind": "metal", "age": 0.5}, {"kind": "metal", "age": 9}, {"kind": "glass", "age": 60}]})
			hands.call("begin", bench)
			await _puffs(bench)
		"workbench":
			bench.call("_start", player, "make", &"spear_gun")
			await _frames(24)
		"loom":
			bench.call("unpack", {"making": "cloth", "rows": 6})
			await _frames(3)
			bench.call("strike", player)
			await _frames(12)
		"drying_rack":
			bench.call("unpack", {"pegs": [{"kind": "raw_fish", "dry": 0.0}, {"kind": "raw_fish", "dry": 1.0}, {"kind": "raw_fish", "dry": 0.95, "smoke": 0.9}, {"kind": "seaweed", "dry": 0.1}, {"kind": "seaweed", "dry": 0.7}, {"kind": "seaweed", "dry": 1.0}]})
		"grindstone":
			(player.get("hands") as Node).call("give", &"spear")
			await _frames(3)
			hands.call("begin", bench, &"tool")
			bench.set("_spin", 2.4)
			await _frames(20)
			(load("res://scripts/fire.gd") as GDScript).call("sparks", bench, bench.call("_touch"), Vector3(0, 0.35, 1.0), 14, 3.2)
			await _frames(4)
		"rain_barrel":
			bench.call("unpack", {"full": 9})
