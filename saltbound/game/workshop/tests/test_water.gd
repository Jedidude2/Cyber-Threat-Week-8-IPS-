extends "res://workshop/tests/test_kit.gd"
## Falling in, swimming, diving and climbing back aboard.


func _init() -> void:
	peaceful = true


func run() -> void:
	for rough: float in [1.0, 2.2]:
		sea.set("roughness", rough)
		await off_and_back(rough)
	sea.set("roughness", 1.0)
	await floating()
	await diving()
	await under_the_raft()
	await strong_current()


func off_and_back(rough: float) -> void:
	var fell := 0
	var back := 0
	var slowest := 0.0
	var trouble: Array[String] = []
	for i in 16:
		var a := TAU * i / 16.0
		await put_on_deck(Vector3(-0.6, 0, 0.9), a)
		key(KEY_W, true)
		key(KEY_SHIFT, true)
		for t in 60 * 5: # run straight off the side
			if t % 20 == 19:
				key(KEY_SPACE, true)
			elif t % 20 == 2:
				key(KEY_SPACE, false)
			await get_tree().physics_frame
			if player.mode == Player.Mode.SWIM:
				break
		if player.mode == Player.Mode.SWIM:
			fell += 1
		else:
			trouble.append("%d stuck aboard at %s" % [i, on_deck()])
			continue
		key(KEY_SPACE, false)
		await seconds(1.6) # swim away a little
		var t0: float = sea.get("time")
		key(KEY_SHIFT, false)
		for t in 60 * 14: # turn round and swim back
			face(ship.global_position)
			await get_tree().physics_frame
			if player.mode == Player.Mode.WALK and player.ship == ship and player.is_on_floor():
				break
		if player.mode == Player.Mode.WALK and player.ship == ship:
			back += 1
			slowest = maxf(slowest, float(sea.get("time")) - t0)
		else:
			trouble.append("%d not back, at %s" % [i, on_deck()])
		let_go()
	check("sea %.1f: runs off the side and into the water" % rough, fell == 16, "%d of 16 directions" % fell)
	check("sea %.1f: swims back and climbs aboard" % rough, back == 16, "%d of 16, slowest %.1f s %s" % [back, slowest, trouble])


func swim_at(at: Vector3) -> void:
	let_go()
	player.go_home(Transform3D(Basis.IDENTITY, at))
	await seconds(2.0)


func floating() -> void:
	await swim_at(Vector3(14, 0.0, 14))
	var worst := 0.0
	var under := 0
	for i in 60 * 60:
		await get_tree().physics_frame
		var eye := player.global_position.y + player.eyes
		var gap := eye - float(sea.call("height_at", player.global_position.x, player.global_position.z))
		worst = maxf(worst, absf(gap - (player.eyes - player.float_line)))
		if gap < 0.03:
			under += 1
	check("floats with eyes above the waves", under < 30 and player.mode == Player.Mode.SWIM, "eyes went under for %d of 3600 steps, line moved %.0f mm" % [under, worst * 1000])


func diving() -> void:
	await swim_at(Vector3(14, 0.0, 14))
	key(KEY_C, true)
	await seconds(2.5)
	key(KEY_C, false)
	var deep := player.depth - player.float_line
	check("dives with the crouch key", deep > 3.0, "%.1f m down in 2.5 s" % deep)
	key(KEY_SPACE, true)
	await seconds(4.0)
	key(KEY_SPACE, false)
	await seconds(1.0)
	check("comes back up", absf(player.depth - player.float_line) < 0.25, "%.2f m from the surface" % (player.depth - player.float_line))
	player.pitch = -1.1
	key(KEY_W, true)
	await seconds(2.5)
	deep = player.depth - player.float_line
	check("dives by looking down and swimming", deep > 2.5, "%.1f m" % deep)
	player.pitch = 1.1
	await seconds(4.0)
	key(KEY_W, false)
	player.pitch = 0.0
	await seconds(1.0)
	check("surfaces by looking up and swimming", absf(player.depth - player.float_line) < 0.3, "%.2f m" % (player.depth - player.float_line))
	await swim_at(Vector3(14, -9.0, 14))
	key(KEY_C, true)
	await seconds(5.0)
	key(KEY_C, false)
	check("stops at the sea bed", player.global_position.y > -11.2, "feet at %.2f m" % player.global_position.y)


func under_the_raft() -> void:
	var stuck := 0
	for i in 6:
		await swim_at(ship.global_position + Vector3(0.3 * i - 0.8, -3.4, 0.4))
		key(KEY_SPACE, true) # come up right underneath it
		await seconds(1.6)
		key(KEY_SPACE, false)
		var hit_bottom := player.global_position.y < ship.global_position.y - 1.6
		face(ship.global_position + Vector3(9, 0, 0))
		key(KEY_W, true)
		await seconds(3.0)
		key(KEY_W, false)
		await seconds(1.5)
		if not hit_bottom or absf(player.depth - player.float_line) > 0.35:
			stuck += 1
	check("the raft is solid from below, and you can swim out", stuck == 0, "%d of 6 went wrong" % stuck)


func strong_current() -> void:
	await swim_at(Vector3(-25, 0.0, 165)) # not near any of the places, or you may go further
	face(Vector3(-30, 0, 400))
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	await seconds(70.0)
	let_go()
	var out := player.global_position.distance_to(ship.global_position)
	check("the current stops you leaving", out < World.EDGE + 16.0, "%.0f m out after swimming away for 70 s" % out)
