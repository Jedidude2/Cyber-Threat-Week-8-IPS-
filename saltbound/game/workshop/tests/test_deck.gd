extends "res://workshop/tests/test_kit.gd"
## Standing, walking and jumping on a moving deck.


func _init() -> void:
	peaceful = true


func run() -> void:
	await starts_aboard()
	for rough: float in [1.0, 2.2]:
		sea.set("roughness", rough)
		await raft(2, 2)
		await stand()
		await jumps()
		await raft(3, 4)
		await laps()


func starts_aboard() -> void:
	for held_still: bool in [false, true]:
		await open_world(held_still)
		var lowest := on_deck().y
		for i in 40:
			await get_tree().physics_frame
			lowest = minf(lowest, on_deck().y)
		check("the game starts with you on the deck" + (", even after a freeze" if held_still else ""),
			lowest > -0.005 and player.ship == ship and absf(on_deck().y) < 0.01, "lowest %.1f cm" % (lowest * 100.0))


func stand() -> void:
	await put_on_deck(Vector3(-0.9, 0, 1.0))
	await seconds(1.0)
	var first := on_deck()
	var worst_slide := 0.0
	var worst_gap := 0.0
	var left_floor := 0
	var worst_kick := 0.0
	var last := player.global_position
	var last_step := Vector3.ZERO
	var highest := -99.0
	var lowest := 99.0
	var lean := 0.0
	for i in 60 * 150: # two and a half minutes at sea
		await get_tree().physics_frame
		var p := on_deck()
		worst_slide = maxf(worst_slide, Vector2(p.x - first.x, p.z - first.z).length())
		worst_gap = maxf(worst_gap, absf(p.y))
		left_floor += 0 if player.is_on_floor() else 1
		var step := player.global_position - last
		if i > 1:
			worst_kick = maxf(worst_kick, (step - last_step).length())
		last_step = step
		last = player.global_position
		highest = maxf(highest, ship.global_position.y)
		lowest = minf(lowest, ship.global_position.y)
		lean = maxf(lean, rad_to_deg(ship.global_basis.y.angle_to(Vector3.UP)))
	print("  sea %.1f: deck moved %.2f m up and down and leaned up to %.1f degrees" % [sea.get("roughness"), highest - lowest, lean])
	check("stands still on deck", worst_slide < 0.02, "slid %.1f mm in 150 s" % (worst_slide * 1000))
	check("feet stay on the boards", worst_gap < 0.03, "largest gap %.1f mm" % (worst_gap * 1000))
	check("never leaves the floor", left_floor == 0, "%d steps in the air" % left_floor)
	check("no jolts", worst_kick < 0.004, "largest %.2f mm between steps" % (worst_kick * 1000))


func jumps() -> void:
	var worst := 0.0
	var landed := 0
	var top := 0.0
	for i in 40:
		await put_on_deck(Vector3(randf_range(-1.2, 1.2), 0, randf_range(0.7, 1.2))) # clear of the mast, which leans over in rough seas
		var from := on_deck()
		key(KEY_SPACE, true)
		await ticks(2)
		key(KEY_SPACE, false)
		var peak := 0.0
		for t in 80:
			await get_tree().physics_frame
			peak = maxf(peak, on_deck().y)
		var to := on_deck()
		top += peak / 40.0
		if player.is_on_floor() and player.ship == ship and absf(to.y) < 0.03:
			landed += 1
		worst = maxf(worst, Vector2(to.x - from.x, to.z - from.z).length())
	check("jumps land where they started", landed == 40 and worst < 0.06, "%d of 40, worst %.0f mm off, %.2f m high" % [landed, worst * 1000, top])


func laps() -> void:
	# Walk round the mast, changing direction, for a while. Never sink, never fall through.
	await put_on_deck(Vector3(-1.0, 0, 1.2))
	var low := 0.0
	var bad := 0
	var far := 0.0
	var corners: Array[Vector3] = [Vector3(1.0, 0, 1.2), Vector3(0.9, 0, -1.4), Vector3(-0.9, 0, -1.4), Vector3(-1.2, 0, 1.2)]
	key(KEY_W, true)
	var travelled := 0.0
	var before := on_deck()
	for i in 60 * 40:
		var target := corners[(i / 75) % 4]
		face(ship.to_global(target))
		if on_deck().distance_to(target) < 0.25:
			key(KEY_W, false)
		else:
			key(KEY_W, true)
		await get_tree().physics_frame
		var p := on_deck()
		low = minf(low, p.y)
		travelled += Vector2(p.x - before.x, p.z - before.z).length()
		before = p
		if player.mode != Player.Mode.WALK or absf(p.x) > 3.0 or absf(p.z) > 3.0:
			bad += 1
	let_go()
	check("walks laps of the mast", bad == 0 and low > -0.03 and travelled > 40.0, "%.0f m walked, lowest %.1f mm" % [travelled, low * 1000])
