extends "res://workshop/shoot.gd"
## Takes pictures of the traders and their boats. Run it like shoot.gd, with  SHOOT=res://workshop/shoot_traders.gd
## These work one after the other:
##   here:nola            she lies beside the raft now         coming:nola:200   she is on her way and this far off
##   away                 nobody is about                       hour:21.5  rain:0.8
##   boat:name:x,y,z:x,y,z[:fov]     a picture from a place on the boat, looking at another place on it
##   raft:name:x,y,z:x,y,z[:fov]     the same, measured from the raft
##   on:x,y,z   the player stands here on the boat      at:x,y,z   or here on the raft       look:x,y,z  they look at this place on the boat
##   eye:name   what the player sees        goods:12  money:80  fish   fills their pockets, purse and string
##   trade      opens the trade page        size:640x720     wait:2     say:line     hud:off

var _free := Camera3D.new()


func _run() -> void:
	(load("res://scripts/warm_up.gd") as GDScript).get("_kept")["not now"] = null
	root.get_node("Settings").set("graphics", 3)
	root.get_node("Settings").call("apply")
	_draw(false)
	change_scene_to_file("res://scenes/world.tscn")
	await process_frame
	await process_frame
	var world := current_scene
	var player: Node3D = world.get("player")
	var raft: Node3D = world.get("ship")
	_free.near = 0.05
	_free.far = 4000.0
	world.add_child(_free)
	var visits := world.get_node("Traders")
	var boat: Node3D = null
	(world.get("drift") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	(player.get("needs") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	await _wait(1.0)
	for s in _shots:
		match s[0]:
			"here", "coming":
				var old: Object = visits.get("on_the_way")
				if old:
					(old.get("boat") as Node).call("put_away")
					visits.set("on_the_way", null)
				visits.call("send", StringName(s[1]), float(s[3]) if s.size() > 3 else INF)
				boat = (visits.call("trader", StringName(s[1])) as Object).get("boat")
				if s[0] == "here":
					boat.call("be_at_berth")
					await _wait(2.5)
				else:
					for i in 200:
						if boat.global_position.distance_to(raft.global_position) < float(s[2]):
							break
						await _wait(0.5)
			"away":
				boat.call("put_away")
				visits.set("on_the_way", null)
			"hour", "rain", "wind":
				root.get_node("Weather").call("pose", s[0], s[1])
				await _wait(1.6)
			"on", "at":
				var home := boat if s[0] == "on" else raft
				player.call("go_home", Transform3D(Basis.IDENTITY, home.to_global(_v(s[1]) + Vector3(0, 0.05, 0))))
				await _wait(0.6)
			"look":
				var to: Vector3 = boat.to_global(_v(s[1])) - (player.get("camera") as Node3D).global_position
				var ship: Node3D = player.get("ship")
				player.set("yaw", atan2(-to.x, -to.z) - (ship.global_rotation.y if ship else 0.0))
				player.set("pitch", atan2(to.y, Vector2(to.x, to.z).length()))
				await _wait(0.2)
			"goods":
				for kind: StringName in load("res://scripts/catalogue.gd").GOODS.keys().slice(0, 12):
					(player.get("pockets") as Node).call("add", kind, int(s[1]), true)
			"fish":
				for f: Array in [[&"coral_trout", 4.2], [&"red_emperor", 11.0], [&"clownfish", 0.03]]:
					(player.get("pockets") as Node).call("add_fish", f[0], f[1])
			"money":
				var crew: Node = get_first_node_in_group(&"crew")
				crew.call("earn", int(s[1]) - int(crew.get("money")))
			"trade":
				(visits.get("on_the_way") as Object).call("use", player)
				await _wait(0.6)
			"two": # somebody else sits down to play, comes aboard and trades as well
				var other: Node3D = world.call("come_in", 2, 1)
				await _wait(0.5)
				other.call("go_home", Transform3D(Basis.IDENTITY, boat.to_global(_v(s[1]) + Vector3(0, 0.05, 0))))
				await _wait(0.6)
				(visits.get("on_the_way") as Object).call("use", other)
				await _wait(0.6)
			"one":
				world.call("go_out")
				await _wait(0.4)
			"say":
				(visits.get("on_the_way") as Object).call("tell", player, s[1], 6.0)
				await _wait(2.4)
			"wait":
				await _wait(float(s[1]))
			"size":
				root.size = Vector2i(int(s[1].get_slice("x", 0)), int(s[1].get_slice("x", 1)))
				await _wait(0.3)
			"hud":
				(world.get("hud") as Control).visible = s[1] == "on"
			"eye":
				(world.get("hud") as Control).visible = true
				(player.get("camera") as Camera3D).make_current()
				await _snap(s[1])
			"face": # whoever sails it, from close up
				var them: Node3D = (visits.get("on_the_way") as Object).get("skipper")
				(world.get("hud") as Control).visible = false
				_free.fov = 44.0
				_free.make_current()
				_free.look_at_from_position(them.global_transform * Vector3(0.35, 1.66, -1.25), them.global_transform * Vector3(0, 1.36, 0))
				await _snap(s[1])
			"boat", "raft":
				var home := boat if s[0] == "boat" else raft
				(world.get("hud") as Control).visible = false
				_free.fov = float(s[4]) if s.size() > 4 else 60.0
				_free.make_current()
				_free.look_at_from_position(home.to_global(_v(s[2])), home.to_global(_v(s[3])))
				await _snap(s[1])
	_draw(true)
	quit()


static func _v(words: String) -> Vector3:
	var n := words.split_floats(",")
	return Vector3(n[0], n[1], n[2])


func _snap(title: String) -> void:
	_draw(true)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_folder, title])
	print("saved ", title)
	_draw(false)
