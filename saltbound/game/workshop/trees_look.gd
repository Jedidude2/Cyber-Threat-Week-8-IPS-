extends SceneTree
## Takes pictures of a tree being felled, by really doing it.
## Run:  SHOOT=res://workshop/trees_look.gd pic.sh <copy> <folder> gl 640 360 <what to do ...>
##   at:PalmB9:1.5:40       stand this far from a palm, on this side of it in degrees, and look at it
##   aim:1.1                look at the trunk this far up
##   look:yaw,pitch         turn your head this much        tool:axe        goods:20
##   blows:3                hold the button until the axe has landed this many times more       hold:0.4  for this long
##   wait:0.5               let time pass                    until:0.6       wait until a falling trunk has gone over this far (radians)
##   own:name               a picture from your own eyes
##   cam:name:x,y,z:x,y,z   one from beside the palm, looking at a point. Both measured from its foot
##   do:drop_log            see _do()

var _folder := ""
var world: Node3D
var player: Node3D
var palm: Node3D
var free: Camera3D


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_folder = a[0]
	root.size = Vector2i(int(a[1]), int(a[2]))
	_run.bind(a.slice(3)).call_deferred()


func _run(shots: PackedStringArray) -> void:
	var settings := root.get_node("Settings")
	settings.set("graphics", 3)
	settings.call("apply")
	(load("res://scripts/warm_up.gd") as GDScript).get("_kept")["not now"] = null
	_draw(false)
	change_scene_to_file("res://scenes/world.tscn")
	await _wait(1.50)
	world = current_scene
	player = world.get("player")
	free = Camera3D.new()
	free.fov = 60.0
	free.near = 0.05
	free.far = 4000.0
	world.add_child(free)
	for shot in shots:
		var s := shot.split(":")
		match s[0]:
			"at":
				for n in get_nodes_in_group(&"palms"):
					if n.name == s[1]:
						palm = n
				var a := deg_to_rad(float(s[3]))
				var spot := palm.global_position + Vector3(sin(a), 0, cos(a)) * float(s[2])
				var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 4, spot + Vector3.DOWN * 5, 16)
				spot = palm.get_world_3d().direct_space_state.intersect_ray(ray).get("position", spot)
				player.call("go_home", Transform3D(Basis(Vector3.UP, a), spot + Vector3.UP * 0.05))
				player.set("yaw", a)
				player.set("pitch", -0.42)
				await _wait(0.33)
			"look":
				var r := s[1].split_floats(",")
				player.set("yaw", float(player.get("yaw")) + deg_to_rad(r[0]))
				player.set("pitch", float(player.get("pitch")) + deg_to_rad(r[1]))
				await _wait(0.10)
			"aim": # at the middle of the trunk, this far up
				var there: Vector3 = palm.global_transform * ((palm.get("line") as RefCounted).call("at", float(s[1])) as Vector3)
				var way := there - (player.get("camera") as Node3D).global_position
				player.set("yaw", atan2(-way.x, -way.z))
				player.set("pitch", atan2(way.y, Vector2(way.x, way.z).length()))
				await _wait(0.10)
			"tool":
				(player.get("hands") as Node).call("give", StringName(s[1]))
				await _wait(0.67)
			"blows":
				var axe := player.get_node("Camera/Hands/Axe")
				var to := int(axe.get("blows")) + int(s[1])
				_press(true)
				for i in 1500:
					if int(axe.get("blows")) >= to:
						break
					await process_frame
				_press(false)
			"hold":
				_press(true)
				await _wait(float(s[1]))
				_press(false)
			"wait":
				await _wait(float(s[1]))
			"until":
				for i in 900:
					var t := get_nodes_in_group(&"trunks")
					if not t.is_empty() and (float(t[0].get("_angle")) >= float(s[1]) or int(t[0].get("state")) > 1):
						break
					await process_frame
			"own":
				(player.get("camera") as Camera3D).make_current()
				await _take(s[1])
			"cam":
				var p := s[2].split_floats(",")
				var q := s[3].split_floats(",")
				var foot := palm.global_position
				free.make_current()
				free.look_at_from_position(foot + Vector3(p[0], p[1], p[2]), foot + Vector3(q[0], q[1], q[2]))
				await _take(s[1])
				(player.get("camera") as Camera3D).make_current()
			"goods":
				var all := {}
				for kind: StringName in load("res://scripts/catalogue.gd").GOODS:
					all[kind] = int(s[1])
				(player.get("pockets") as Node).call("add_all", all, true)
			"do":
				await _do(s[1], s)
	_draw(true)
	quit()


func _do(what: String, s: PackedStringArray) -> void:
	var loose := world.get_tree().get_first_node_in_group(&"loose_home")
	match what:
		"log": # one in your arms
			var l: Node = loose.call("drop", &"log", Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP), Vector3.ZERO, {"thick": 1.0, "long": 1.0})
			await process_frame
			player.call("take_up", l)
			await _wait(0.83)
		"bench": # a saw bench on the raft with a log on it, and you at the saw
			var ship: Node3D = world.get("ship")
			var deck: Node = ship.get("deck")
			deck.call("unpack", [{"x": -1, "y": -1, "kind": "floor"}, {"x": 0, "y": -1, "kind": "floor"}, {"x": 1, "y": -1, "kind": "floor"}, {"x": 1, "y": 0, "kind": "floor"}])
			await process_frame
			var bench: Node3D = deck.call("add_thing", &"saw_bench", Vector2i(1, -1), 0)
			bench.call("unpack", {"log": true, "cut": int(s[2]), "deep": float(s[3]), "left": int(s[2])})
			player.call("go_home", Transform3D(Basis.IDENTITY, bench.to_global(Vector3(0, 0.05, 0.5))))
			player.set("yaw", 0.0)
			player.set("pitch", -0.75)
			palm = bench
			await _wait(0.50)
			player.call("take_up", bench.get_node("Saw"))
			await _wait(1.00)
		"drop": # some of a kind in front of you:  do:drop:log:2
			for i in int(s[3]):
				var f := -(player.get("camera") as Node3D).global_basis.z
				loose.call("drop", StringName(s[2]), Transform3D(Basis(Vector3.UP, 1.2 + i), player.global_position + Vector3(f.x, 0, f.z).normalized() * 1.6 + Vector3.UP * (0.7 + 0.3 * i)), Vector3.ZERO, {})
				await _wait(0.17)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _press(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	Input.parse_input_event(e)


func _take(title: String) -> void:
	_draw(true)
	await _wait(0.05)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("%s/%s.png" % [_folder, title])
	print("saved ", title)
	_draw(false)


func _draw(yes: bool) -> void:
	if RenderingServer.get_current_rendering_driver_name() != "vulkan":
		RenderingServer.render_loop_enabled = yes
