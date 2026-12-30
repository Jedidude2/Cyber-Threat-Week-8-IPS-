extends "res://workshop/tests/test_kit.gd"
## The raft on its way: anchor, paddle, sail and tiller, and everyone and everything aboard while it moves, turns and rides the waves.

var _motor := Vector3.ZERO # pushes the raft along by itself, for the tests about standing and jumping
var _motor_at := Vector3.ZERO
var _breeze := Vector2.ZERO # the wind there is on the raft, without gusts


func _init() -> void:
	peaceful = true


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(ship):
		return
	if _motor != Vector3.ZERO:
		ship.push(ship.to_global(_motor_at), ship.global_basis * _motor)
	if _breeze != Vector2.ZERO:
		var weather := get_node("/root/Weather")
		weather.set("wind", _breeze / (0.72 + 0.62 * float(weather.call("gust_at", ship.global_position.x, ship.global_position.z))))


func run() -> void:
	var only := OS.get_environment("PART")
	for part: String in ["stands_while_it_moves", "anchor", "paddles", "climbs_aboard", "meets_land", "left_behind", "leans", "sails", "steers", "builds_under_way", "hooks_and_bites", "saved_at_sea", "two_of_us"]:
		if only == "" or part in only.split(","):
			await call(part)
			let_go()
			sea.set("roughness", 1.0)
			_motor = Vector3.ZERO


func anchor_of() -> Anchor:
	return ship.get_node("Anchor") as Anchor


## Lying at anchor somewhere, with one person aboard. South of the reef there is nothing but water for a long way.
func out_at_sea(at := Vector2(80, 270), facing := 0.0) -> void:
	_motor = Vector3.ZERO
	anchor_of().unpack({"x": at.x, "z": at.y, "turn": facing})
	await ticks(3)
	await put_on_deck(Vector3(-0.75, 0, 0.75))


## Goes to the winch, looks at it and holds the button until the anchor hangs there.
func haul_up() -> void:
	var winch := anchor_of().winch
	var inside := winch.transform * Vector3(-0.42, 0, 0.75)
	await put_on_deck(inside)
	look_at_spot(winch.global_transform * Vector3(0, 0.3, -0.1))
	await ticks(4)
	key(KEY_E, true)
	for i in 60 * 8:
		await get_tree().physics_frame
		if anchor_of().state == Anchor.State.UP:
			break
	key(KEY_E, false)
	await ticks(3)


func stands_while_it_moves() -> void:
	for rough: float in [1.0, 2.0]:
		sea.set("roughness", rough)
		await out_at_sea()
		ship.set_free()
		anchor_of().state = Anchor.State.UP
		_motor = Vector3(0, 0, -1400)
		_motor_at = Vector3(0.12, 0, 0)
		await seconds(6.0)
		var first := on_deck()
		var slide := 0.0
		var gap := 0.0
		var off := 0
		var kick := 0.0
		var last := player.global_position
		var last_step := Vector3.ZERO
		var turned := 0.0
		var yaw := ship.global_rotation.y
		var fastest := 0.0
		for i in 60 * 40:
			await get_tree().physics_frame
			var p := on_deck()
			slide = maxf(slide, Vector2(p.x - first.x, p.z - first.z).length())
			gap = maxf(gap, absf(p.y))
			off += 0 if player.is_on_floor() else 1
			var step := player.global_position - last
			if i > 1:
				kick = maxf(kick, (step - last_step).length())
			last_step = step
			last = player.global_position
			turned += absf(angle_difference(yaw, ship.global_rotation.y))
			yaw = ship.global_rotation.y
			fastest = maxf(fastest, ship.speed())
		check("sea %.0f: stands still on a raft under way" % rough, slide < 0.02 and gap < 0.03 and off == 0, "slid %.1f mm, gap %.1f mm, %d steps in the air, up to %.1f m/s, turned %.0f degrees" % [slide * 1000, gap * 1000, off, fastest, rad_to_deg(turned)])
		check("sea %.0f: no jolts" % rough, kick < 0.006, "%.2f mm between steps" % (kick * 1000))
		var worst := 0.0
		var landed := 0
		for i in 12:
			await put_on_deck(Vector3(randf_range(-1.1, 1.1), 0, randf_range(0.6, 1.1)))
			var a := on_deck()
			key(KEY_SPACE, true)
			await ticks(2)
			key(KEY_SPACE, false)
			for t in 80:
				await get_tree().physics_frame
			var b := on_deck()
			landed += 1 if player.is_on_floor() and player.ship == ship and absf(b.y) < 0.03 else 0
			worst = maxf(worst, Vector2(b.x - a.x, b.z - a.z).length())
		check("sea %.0f: jumps land where they started" % rough, landed == 12 and worst < 0.08, "%d of 12, worst %.0f mm, at %.1f m/s, turning %.1f degrees a second" % [landed, worst * 1000, ship.speed(), rad_to_deg(ship.spin)])


func anchor() -> void:
	steady_wind(Vector2(4.6, 2.0))
	await out_at_sea(Vector2.ZERO)
	var a := anchor_of()
	var from := ship.global_position
	await seconds(8.0)
	check("at anchor it stays about where it is", ship.global_position.distance_to(from) < 1.5 and ship.anchored, "%.2f m off" % ship.global_position.distance_to(from))
	var start := Time.get_ticks_msec()
	var before := Engine.get_physics_frames()
	await haul_up()
	check("holding the button hauls the anchor up", a.state == Anchor.State.UP and not ship.anchored, "took %.1f s with walking there" % ((Engine.get_physics_frames() - before) / 60.0))
	from = ship.global_position
	await seconds(20.0)
	var drifted := ship.global_position - from
	check("then wind and current carry it slowly", Vector2(drifted.x, drifted.z).length() > 1.0 and ship.speed() < 0.7, "%.1f m in 20 s" % Vector2(drifted.x, drifted.z).length())
	look_at_spot(a.winch.global_transform * Vector3(0, 0.3, -0.1))
	await ticks(4)
	await tap(KEY_E)
	await seconds(3.0)
	check("one press lets it go again", a.state == Anchor.State.DOWN and ship.anchored)
	# half way up and then let go of the button
	look_at_spot(a.winch.global_transform * Vector3(0, 0.3, -0.1))
	key(KEY_E, true)
	await seconds(1.5)
	key(KEY_E, false)
	await seconds(3.0)
	check("letting go of the button half way lets it sink again", a.state == Anchor.State.DOWN and ship.anchored and player.holding_on == null)
	# someone builds where it hangs
	var cell: Vector2i = a.get("_cell") + Deck.SIDES[a.get("_side")]
	ship.deck.add_floor(&"floor", cell)
	await ticks(3)
	var now: Vector2i = a.get("_cell") + Deck.SIDES[a.get("_side")]
	check("it moves along when someone builds there", not ship.deck.floors.has(now) and now != cell)
	await raft(2, 2)


## Holds the button and keeps looking that way, for this long.
func paddle(for_seconds: float, way: Vector3) -> void:
	player.pitch = -0.35
	mouse(MOUSE_BUTTON_LEFT, true)
	for i in roundi(for_seconds * 60):
		face(player.global_position + way * 10.0)
		await get_tree().physics_frame
	mouse(MOUSE_BUTTON_LEFT, false)


func paddles() -> void:
	await out_at_sea(Vector2(40, 40), 0.6)
	player.hands.give(&"paddle")
	await haul_up()
	await put_on_deck(Vector3(0.1, 0, -1.15))
	await seconds(0.8)
	var north := -ship.global_basis.z
	await paddle(20.0, north)
	var speed := ship.velocity.dot(Vector2(north.x, north.z))
	check("one person paddles at about 1.2 m/s", speed > 0.9 and speed < 1.7, "%.2f m/s" % speed)
	var yaw := ship.global_rotation.y
	await put_on_deck(Vector3(1.2, 0, -1.15))
	await paddle(8.0, -ship.global_basis.z)
	var turned := angle_difference(yaw, ship.global_rotation.y)
	check("from the right corner the raft turns left", turned > 0.35, "%.0f degrees in 8 s" % rad_to_deg(turned))
	yaw = ship.global_rotation.y
	await put_on_deck(Vector3(-1.2, 0, -1.15))
	await paddle(14.0, -ship.global_basis.z)
	check("and from the left corner to the right", angle_difference(yaw, ship.global_rotation.y) < -0.35, "%.0f degrees in 14 s" % rad_to_deg(angle_difference(yaw, ship.global_rotation.y)))
	# there and back: to the reef garden, by looking at it and paddling
	await out_at_sea(Vector2(40, 40), 0.6)
	await haul_up()
	for goal: Vector2 in [Vector2(56, 56), Vector2(40, 40)]:
		var took := 0
		mouse(MOUSE_BUTTON_LEFT, true)
		for i in 60 * 60:
			var to := Vector3(goal.x, 0, goal.y) - ship.global_position
			if i % 120 == 0: # stand on the side that faces it
				mouse(MOUSE_BUTTON_LEFT, false)
				var side := ship.global_basis.inverse() * Vector3(to.x, 0, to.z).normalized()
				side = side / maxf(absf(side.x), absf(side.z)) * 1.12
				await put_on_deck(side)
				mouse(MOUSE_BUTTON_LEFT, true)
			player.pitch = -0.35
			face(player.global_position + to)
			await get_tree().physics_frame
			took += 1
			if Vector2(to.x, to.z).length() < 3.0:
				break
		mouse(MOUSE_BUTTON_LEFT, false)
		var left := Vector2(ship.global_position.x, ship.global_position.z).distance_to(goal)
		check("paddles to %s" % goal, left < 3.5, "%.1f m left after %.0f s" % [left, took / 60.0])


func climbs_aboard() -> void:
	for fast: float in [500.0, 1000.0]:
		await out_at_sea()
		ship.set_free()
		anchor_of().state = Anchor.State.UP
		_motor = Vector3(0, 0, -fast)
		await seconds(8.0)
		var got := 0
		var took := 0.0
		for i in 4:
			var side := [Vector3(3.4, 0, -2.0), Vector3(-3.4, 0, -2.0), Vector3(0.4, 0, -4.0), Vector3(3.0, 0, 0.5)][i] as Vector3
			player.go_home(Transform3D(Basis.IDENTITY, ship.to_global(side) + Vector3.DOWN * 1.6))
			await ticks(5)
			key(KEY_W, true)
			key(KEY_SHIFT, true)
			for t in 60 * 12:
				face(ship.to_global(Vector3(0, 0, -0.9)))
				player.pitch = 0.0
				ship.steered()
				anchor_of().set("_alone", 0.0)
				await get_tree().physics_frame
				if player.ship == ship and player.mode == Player.Mode.WALK and player.is_on_floor():
					got += 1
					took += t / 60.0
					break
			let_go()
			await seconds(0.3)
		check("climbs aboard at %.1f m/s" % ship.speed(), got >= 3, "%d of 4, %.1f s each" % [got, took / maxf(got, 1.0)])


## A friend comes in with a controller. The anchor waits for them, and they paddle side by side.
func two_of_us() -> void:
	steady_wind(Vector2(0.4, 0.0))
	await out_at_sea(Vector2(40, 40), 0.6)
	await tap(KEY_1) # so that it is clear who has the keyboard, or the first controller to press anything is theirs too
	button(JOY_BUTTON_START, true, 1)
	await ticks(3)
	button(JOY_BUTTON_START, false, 1)
	await ticks(20)
	check("a friend joins", world.players.size() == 2)
	if world.players.size() < 2:
		return
	var two: Player = world.players[-1]
	two.needs.process_mode = Node.PROCESS_MODE_DISABLED
	var heard: Array[String] = []
	var hear := func(words: String, _s: float) -> void: heard.append(words)
	player.said.connect(hear)
	two.go_home(Transform3D(Basis.IDENTITY, ship.to_global(Vector3(5, -1.0, 0))))
	await haul_up()
	check("the anchor waits for the one in the water and says who", ship.anchored and heard.has("Player 2 is not aboard"), str(heard))
	player.said.disconnect(hear)
	var there := func(p: Vector3) -> Transform3D: return Transform3D(Basis(Vector3.UP, ship.global_rotation.y), ship.to_global(p))
	two.go_home(there.call(Vector3(-0.75, 0.05, -0.3)))
	await seconds(0.5)
	await haul_up()
	check("with both aboard it comes up", not ship.anchored)
	player.hands.give(&"paddle")
	two.hands.give(&"paddle")
	await put_on_deck(Vector3(0.75, 0, -1.15))
	two.go_home(there.call(Vector3(-0.75, 0.05, -1.15)))
	await seconds(0.8)
	player.pitch = -0.35
	two.pitch = -0.35
	mouse(MOUSE_BUTTON_LEFT, true)
	stick(JOY_AXIS_TRIGGER_RIGHT, 1.0, 1)
	var both := 0
	var speed := 0.0 # over the last ten seconds, because it goes up and down with every stroke
	for i in 60 * 24:
		speed += ship.speed() / 600.0 if i >= 60 * 14 else 0.0
		player.yaw = 0.0
		two.yaw = 0.0
		await get_tree().physics_frame
		both += 1 if (player.hands.get_node("Paddle") as PaddleTool).pulling and (two.hands.get_node("Paddle") as PaddleTool).pulling else 0
	mouse(MOUSE_BUTTON_LEFT, false)
	stick(JOY_AXIS_TRIGGER_RIGHT, 0.0, 1)
	check("two in time go faster than one", speed > 1.5 and speed < 2.3, "%.2f m/s, together for %.0f steps" % [speed, both])
	world.go_out()
	await ticks(5)


## Drives it along by itself for a while and says what happened on the way.
func drive(from: Vector2, to: Vector2, newtons: float, for_seconds: float) -> Dictionary:
	var way := to - from
	await out_at_sea(from, atan2(-way.x, -way.y))
	await put_on_deck(Vector3(0, 0, 0.7)) # in the middle, so that it runs straight
	ship.set_free()
	anchor_of().state = Anchor.State.UP
	_motor = Vector3(0, 0, -newtons)
	_motor_at = Vector3.ZERO
	var seen := {"bumps": 0, "hardest": 0.0, "aground": 0.0, "scraped": 0.0, "fastest": 0.0, "deepest": 0.0, "lean": 0.0, "kick": 0.0}
	var count := func(_at: Vector3, speed: float) -> void:
		seen.bumps += 1
		seen.hardest = maxf(seen.hardest, speed)
	ship.bumped.connect(count)
	var probe := PhysicsTestMotionParameters3D.new()
	var hit := PhysicsTestMotionResult3D.new()
	probe.recovery_as_collision = true
	var last := ship.global_position
	for i in roundi(for_seconds * 60):
		await get_tree().physics_frame
		anchor_of().set("_alone", 0.0)
		ship.since_steered = 1.0
		seen.aground = maxf(seen.aground, ship.aground)
		seen.scraped = maxf(seen.scraped, ship.scraping)
		seen.fastest = maxf(seen.fastest, ship.speed())
		seen.lean = maxf(seen.lean, rad_to_deg(ship.global_basis.y.angle_to(Vector3.UP)))
		seen.kick = maxf(seen.kick, ship.global_position.distance_to(last))
		last = ship.global_position
		if i % 10 == 0:
			probe.from = ship.global_transform
			if PhysicsServer3D.body_test_motion(ship.get_rid(), probe, hit) and (hit.get_collider() as CollisionObject3D).collision_layer & Player.GROUND == 0:
				var out := hit.get_travel()
				seen.deepest = maxf(seen.deepest, Vector2(out.x, out.z).length())
	ship.bumped.disconnect(count)
	_motor = Vector3.ZERO
	seen["went"] = Vector2(ship.global_position.x, ship.global_position.z).distance_to(from)
	seen["left"] = Vector2(ship.global_position.x, ship.global_position.z).distance_to(to)
	return seen


## Stands on the side away from "land" and paddles off.
func paddle_off(land: Vector2, for_seconds: float) -> float:
	player.hands.give(&"paddle")
	var from := ship.global_position
	var away := Vector3(from.x - land.x, 0, from.z - land.y).normalized()
	for i in ceili(for_seconds / 4.0):
		var side := ship.global_basis.inverse() * away
		side = Vector3(side.x, 0, side.z) / maxf(absf(side.x), absf(side.z)) * 1.12
		await put_on_deck(side)
		await paddle(4.0, away)
	return Vector2(ship.global_position.x - from.x, ship.global_position.z - from.z).dot(Vector2(away.x, away.z))


func something_solid(at: Vector2, wide: float) -> bool:
	var ask := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = wide
	ask.shape = ball
	ask.transform.origin = Vector3(at.x, 0, at.y)
	ask.collision_mask = 1
	return not world.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty()


func meets_land() -> void:
	var home: Vector2 = Places.ALL[&"home"].at
	var s := await drive(Vector2(38, -46), home, 900.0, 40.0) # from the east, where the beach is plain. The lagoon has a way in
	check("runs up on the beach and stops", ship.speed() < 0.15 and s.aground > 0.2 and s.left > 12.0, str(s))
	check("and is not thrown about", s.kick < 0.08 and s.lean < 15.0, "%.0f mm in a step, leans %.1f degrees" % [s.kick * 1000, s.lean])
	var off := await paddle_off(home, 24.0)
	check("paddles off again", off > 4.0, "%.1f m in 24 s" % off)
	var wreck := Vector2(168, -60) # the house at the stern. Her cargo deck lies deep enough to pass over
	var ways: Array[Vector2] = [Vector2(108, -58), Vector2(226, -64)]
	if not something_solid(wreck, 5.0):
		print("  the wreck has no hull yet, so nothing can run into it")
		ways.clear()
	for from in ways:
		s = await drive(from, wreck, 1400.0, 40.0)
		check("can't get into the wreck from %s" % from, s.deepest < 0.25 and s.bumps > 0 and s.went < from.distance_to(wreck), str(s))
		off = await paddle_off(Vector2(ship.global_position.x, ship.global_position.z).lerp(wreck, 0.5), 16.0)
		check("and gets away from it", off > 3.0, "%.1f m in 16 s" % off)
	var reef: Vector2 = Places.ALL[&"reef"].at
	s = await drive(Vector2(40, 48), reef, 900.0, 45.0)
	check("does not go through the top of the reef", s.deepest < 0.25, str(s))
	off = await paddle_off(reef, 24.0)
	check("and lets it go again", off > 3.0, "%.1f m in 24 s" % off)
	var rocks: Vector2 = Places.ALL[&"rocks"].at
	s = await drive(Vector2(30, -160), rocks, 1400.0, 40.0)
	check("bumps into gull rocks and not through", s.deepest < 0.25 and s.bumps > 0, str(s))
	s = await drive(Vector2(-100, 40), Places.ALL[&"sandbar"].at, 900.0, 45.0)
	check("the sandbar stops it", ship.speed() < 0.2 and s.aground > 0.2, str(s))
	s = await drive(Vector2(-200, -230), Vector2(-400, -460), 1400.0, 60.0)
	var far := Places.off_middle(Vector2(ship.global_position.x, ship.global_position.z)).length()
	check("the current holds it inside the world", far < 345.0, "%.0f m from the middle line" % far)


func left_behind() -> void:
	await out_at_sea()
	await haul_up()
	_motor = Vector3(0, 0, -700)
	await seconds(5.0)
	var speed := ship.speed()
	# over the side while it runs on
	face(ship.to_global(Vector3(8, 0, 0)))
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	for i in 60 * 5:
		await get_tree().physics_frame
		if player.ship == null:
			break
	let_go()
	var most := 0.0
	for i in 60 * 25:
		await get_tree().physics_frame
		most = maxf(most, player.global_position.distance_to(ship.global_position))
	_motor = Vector3.ZERO
	check("a raft with nobody aboard anchors itself", ship.anchored and most < 30.0, "it went %.1f m at %.1f m/s" % [most, speed])
	player.go_home(world.home_spot())
	await seconds(0.5)
	check("home is on the raft, wherever that is", player.ship == ship and player.is_on_floor(), "at %s" % ship.global_position)
	# the winch won't lift while someone is in the water
	await haul_up()
	check("and it can go on from there", anchor_of().state == Anchor.State.UP)


func leans() -> void:
	sea.set("roughness", 0.2) # or the waves lean it more than any locker does
	await out_at_sea(Vector2(-60, -200))
	await raft(4, 4)
	var tilt := func() -> float:
		var total := 0.0
		for i in 60 * 14:
			await get_tree().physics_frame
			total += ship.global_basis.x.y
		return rad_to_deg(total / 840.0)
	var level: float = await tilt.call()
	for c: Vector2i in [Vector2i(1, -2), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1)]:
		(ship.deck.add_thing(&"locker", c, 1) as Locker).goods = {&"scrap": 40, &"timber": 40}
	var heavy: float = await tilt.call()
	for c: Vector2i in [Vector2i(-2, -2), Vector2i(-2, -1), Vector2i(-2, 0), Vector2i(-2, 1)]:
		(ship.deck.add_thing(&"locker", c, 3) as Locker).goods = {&"scrap": 40, &"timber": 40}
	var spread: float = await tilt.call()
	check("full lockers on one side lean it that way, and spread out they don't", heavy < level - 0.8 and absf(spread - level) < 0.5, "%.1f, then %.1f, then %.1f degrees" % [level, heavy, spread])
	await raft(2, 2)
	ship.set_free()
	anchor_of().state = Anchor.State.UP
	_motor = Vector3(0, 0, -900)
	await put_on_deck(Vector3(1.25, 0, 0.3))
	await seconds(4.0)
	var yaw := ship.global_rotation.y
	await seconds(8.0)
	var turned := rad_to_deg(angle_difference(yaw, ship.global_rotation.y))
	check("and it turns slowly to the side that hangs", turned < -3.0 and turned > -90.0, "%.0f degrees in 8 s" % turned)


## A steady wind, so that what is measured can be measured again.
func steady_wind(w: Vector2) -> void:
	var weather := get_node("/root/Weather")
	weather.process_mode = Node.PROCESS_MODE_DISABLED
	_breeze = w


func rig(kind: StringName, cell: Vector2i, turn: int) -> Thing:
	return ship.deck.add_thing(kind, cell, turn)


func sails() -> void:
	steady_wind(Vector2(5.4, 0.0)) # it blows to +x
	await out_at_sea(Vector2(-60, -200), 0.0)
	await raft(2, 3)
	var sail := rig(&"sail", Vector2i(0, 0), 0) as Sail
	await haul_up()
	# raise it by hand
	var mast := sail.global_position
	await put_on_deck(ship.to_local(mast) + Vector3(-0.75, 0, 0.45))
	look_at_spot(sail.global_position + Vector3.UP * 1.3)
	await ticks(4)
	key(KEY_E, true)
	await seconds(3.2)
	key(KEY_E, false)
	await ticks(4)
	check("holding the button raises the sail", sail.up > 0.99 and player.holding_on == null, "%.2f" % sail.up)
	# take hold of the boom and walk it round
	var before := sail.angle
	var tail := sail.get_node("Boom/BoomSpot") as Node3D
	var stand := sail.position + Vector3(cos(sail.angle), 0, -sin(sail.angle)) * 0.55 + Vector3(0, 0, 0.35)
	await put_on_deck(stand)
	look_at_spot((tail.get_child(0) as Node3D).global_position)
	await ticks(4)
	await tap(KEY_E)
	await ticks(3)
	var held := player.holding_on == sail
	var spot := sail.position + Vector3(0.0, 0, 1.2)
	for i in 60 * 4:
		face(ship.to_global(spot))
		key(KEY_W, on_deck().distance_to(spot) > 0.3)
		await get_tree().physics_frame
	key(KEY_W, false)
	await tap(KEY_E)
	await ticks(5)
	check("the boom comes round with you", held and absf(angle_difference(before, sail.angle)) > 0.7 and player.holding_on == null, "%.0f degrees" % rad_to_deg(angle_difference(before, sail.angle)))
	# six ways to the wind. 0 is before the wind, 180 straight into it
	var said: Array[String] = []
	var speeds: Array[float] = []
	var ways := {0.0: [90.0], 45.0: [-75.0, -60.0], 90.0: [-45.0, -30.0], 120.0: [-35.0, -25.0], 150.0: [-25.0, -18.0], 180.0: [-30.0, 25.0]}
	for course: float in ways:
		var best := -9.0
		var with := 0.0
		for boom: float in ways[course]:
			var yaw := -PI / 2.0 + deg_to_rad(course) # the bow points that way
			anchor_of().unpack({"x": -60, "z": -200, "turn": yaw, "up": true})
			sail.angle = yaw_to_boom(yaw, deg_to_rad(boom))
			sail.up = 1.0
			for i in 60 * 14:
				ship.set("_yaw", yaw)
				ship.spin = 0.0
				ship.since_steered = 0.0
				anchor_of().set("_alone", 0.0)
				await get_tree().physics_frame
			var speed := ship.velocity.dot(Vector2.from_angle(-deg_to_rad(course)))
			if speed > best:
				best = speed
				with = boom
		speeds.append(best)
		said.append("%.0f: %.2f m/s (boom %.0f)" % [course, best, with])
	check("before the wind and across it both work", speeds[0] > 1.5 and speeds[1] > 1.3 and speeds[2] > 1.0, ", ".join(said))
	check("the closer to it the slower, and straight into it not at all", speeds[5] < 0.3 and speeds[4] < speeds[3] * 0.8 and speeds[3] < speeds[2], ", ".join(said))
	# more wind, more sail
	steady_wind(Vector2(8.0, 0.0))
	for sails_up: int in [1, 2]:
		if sails_up == 2:
			var other := rig(&"sail", Vector2i(-1, 0), 0) as Sail
			other.up = 1.0
			other.angle = PI / 2.0
		anchor_of().unpack({"x": -100, "z": -200, "turn": -PI / 2.0, "up": true})
		for t in ship.deck.things():
			if t is Sail:
				t.angle = yaw_to_boom(-PI / 2.0, PI / 2.0)
		await put_on_deck(Vector3(0, 0, 1.6))
		for i in 60 * 14:
			await get_tree().physics_frame
			ship.since_steered = 0.0
			ship.set("_yaw", -PI / 2.0) # somebody keeps it on its course
			ship.spin = 0.0
		var good := ship.speed()
		await seconds(8.0) # and now nobody does
		var off := absf(rad_to_deg(angle_difference(-PI / 2.0, ship.global_rotation.y)))
		check("%d sail in a good wind" % sails_up, (good > 2.6 and good < 3.8) if sails_up == 1 else good > 3.4 and good < 4.4, "%.2f m/s" % good)
		check("and it goes about straight for a while by itself", off < 30.0, "%.0f degrees off in 8 s" % off)
	# and down again, by hand
	await put_on_deck(ship.to_local(sail.global_position) + Vector3(-0.75, 0, 0.45))
	look_at_spot(sail.global_position + Vector3.UP * 1.3)
	await ticks(4)
	await tap(KEY_E)
	await seconds(1.5)
	check("one press lets the sail down", sail.up < 0.01)
	await raft(2, 2)


## The boom's own angle for a boom that stands this far round from pointing downwind, on a raft that points this way.
func yaw_to_boom(yaw: float, from_downwind: float) -> float:
	return wrapf(from_downwind - yaw, -PI, PI)


func steers() -> void:
	steady_wind(Vector2(6.5, 0.0))
	await out_at_sea(Vector2(-160, 200), -PI / 2.0) # the bow points to +x, before the wind, with nothing but water ahead
	await raft(2, 4)
	var sail := rig(&"sail", Vector2i(0, -1), 0) as Sail
	var tiller := rig(&"tiller", Vector2i(-1, 1), 2) as Tiller
	await haul_up()
	sail.up = 1.0
	sail.angle = yaw_to_boom(-PI / 2.0, PI / 2.0)
	await put_on_deck(tiller.position + Vector3(0.45, 0, 0.1))
	look_at_spot(tiller.global_transform * Vector3(0, 0.9, 0))
	await ticks(4)
	await tap(KEY_E)
	await ticks(3)
	check("takes the tiller", player.holding_on == tiller)
	await seconds(5.0)
	var turns: Array[float] = []
	for side: Array in [[KEY_A, 1.0], [KEY_D, 2.5], [KEY_A, 1.2]]: # a little to the left, further to the right, and back again, which has only just begun when it is measured
		key(side[0], true)
		await seconds(side[1])
		var yaw := ship.global_rotation.y
		await seconds(1.0)
		turns.append(rad_to_deg(angle_difference(yaw, ship.global_rotation.y)))
		key(side[0], false)
	check("A turns it left and D right", turns[0] > 4.0 and turns[1] < -4.0 and turns[2] > 2.0, "%.1f, %.1f and %.1f degrees a second at %.1f m/s" % [turns[0], turns[1], turns[2], ship.speed()])
	# through two gates, 6 m wide, 12 m to either side of straight ahead
	var start := ship.global_position
	for gate: Vector3 in [start + Vector3(45, 0, 12), start + Vector3(100, 0, -8)]:
		var missed := 99.0
		for i in 60 * 60:
			var to := gate - ship.global_position
			var off := angle_difference(ship.global_rotation.y, atan2(-to.x, -to.z))
			key(KEY_A, off > 0.05)
			key(KEY_D, off < -0.05)
			player.yaw = sin(i * 0.02) # looking about meanwhile
			await get_tree().physics_frame
			if to.x < 0.2:
				missed = absf(to.z)
				break
		key(KEY_A, false)
		key(KEY_D, false)
		check("steers through a gate", missed < 3.0, "%.1f m from the middle at %.1f m/s" % [missed, ship.speed()])
	check("still holding on", player.holding_on == tiller)
	key(KEY_S, true)
	await seconds(0.4)
	key(KEY_S, false)
	check("walking away lets go", player.holding_on == null)
	await raft(2, 2)


## Build mode keeps pointing at the same spot while the raft runs and turns, and things on deck ride along.
func builds_under_way() -> void:
	await out_at_sea()
	ship.set_free()
	anchor_of().state = Anchor.State.UP
	_motor = Vector3(0, 0, -1400)
	_motor_at = Vector3(0.25, 0, 0)
	await seconds(6.0)
	player.pockets.add_all({&"timber": 40, &"plastic": 40, &"rope": 40, &"scrap": 40}, true)
	await put_on_deck(Vector3(0.95, 0, 0.4))
	await tap(KEY_B)
	await ticks(4)
	var b := player.builder
	var want := Vector2i(1, 0)
	var missed := 0
	for i in 60 * 6:
		look_at_spot(ship.to_global(Deck.centre_of(want)))
		await get_tree().physics_frame
		missed += 0 if i < 20 or (b.found and b.cell == want) else 1
	check("build mode stays on its spot under way", b.active and missed == 0, "%d steps off, at %.1f m/s" % [missed, ship.speed()])
	mouse(MOUSE_BUTTON_LEFT, true)
	await ticks(4)
	mouse(MOUSE_BUTTON_LEFT, false)
	await ticks(4)
	check("and builds there", ship.deck.floors.has(want))
	await tap(KEY_B)
	# a crate that lands on the deck stays there
	var box := (load("res://scenes/loose/crate.tscn") as PackedScene).instantiate() as Carried
	world.add_child(box)
	box.global_position = ship.to_global(Vector3(-0.6, 0.7, 0.5))
	box.linear_velocity = ship.travel_at(box.global_position)
	await seconds(4.0)
	var lies := ship.to_local(box.global_position)
	var most := 0.0
	for i in 60 * 10:
		await get_tree().physics_frame
		most = maxf(most, ship.to_local(box.global_position).distance_to(lies))
	check("a crate dropped on the deck lies still there", box.aboard == ship and most < 0.01, "moved %.1f mm at %.1f m/s" % [most * 1000.0, ship.speed()])
	box.queue_free()
	await raft(2, 2)


## How hard to throw to land this far away.
func strength_for(distance: float) -> float:
	var best := 1.0
	var off := 99.0
	var eyes := player.camera.global_position.y
	for i in 51:
		var angle := atan2(-eyes, distance) + deg_to_rad(11.0)
		var speed := lerpf(HookTool.SLOWEST, HookTool.FASTEST, i / 50.0)
		var up := sin(angle) * speed
		var time := (up + sqrt(up * up + 2.0 * HookTool.GRAVITY * eyes)) / HookTool.GRAVITY
		var miss := absf(cos(angle) * speed * time - distance)
		if miss < off:
			off = miss
			best = i / 50.0
	return best


func hooks_and_bites() -> void:
	await out_at_sea()
	ship.set_free()
	anchor_of().state = Anchor.State.UP
	_motor = Vector3(0, 0, -700)
	await seconds(6.0)
	world.drift.process_mode = Node.PROCESS_MODE_INHERIT
	world.drift.set_physics_process(false) # nothing new comes, but what is there drifts
	var got := 0
	var told: Array[String] = []
	for i in 6:
		clear_the_sea()
		player.pockets.goods.clear()
		player.hands.hold(&"hook")
		await put_on_deck(Vector3(0.1, 0, -1.1))
		var f := world.drift.make(&"plank")
		var way := (-ship.global_basis.z).rotated(Vector3.UP, [-0.5, 0.0, 0.5, 1.2, -1.2, 0.2][i])
		f.global_position = ship.global_position + way * 17.0
		f.settle()
		mouse(MOUSE_BUTTON_LEFT, true)
		for t in 120:
			if not is_instance_valid(f):
				break
			var past := world.drift.flow - ship.velocity # how it goes by, seen from the deck
			var goal := f.global_position + Vector3(past.x, 0, past.y) * 1.25
			look_at_spot(goal)
			var hard := strength_for(Vector2(goal.x - player.global_position.x, goal.z - player.global_position.z).length())
			await get_tree().physics_frame
			if player.hands.hook.state == HookTool.State.WINDING and player.hands.hook.power >= hard:
				break
		mouse(MOUSE_BUTTON_LEFT, false)
		await seconds(1.6)
		var caught := player.hands.hook.caught.size()
		mouse(MOUSE_BUTTON_LEFT, true)
		for t in 60 * 9:
			await get_tree().physics_frame
			if player.hands.hook.state == HookTool.State.IN_HAND:
				break
		mouse(MOUSE_BUTTON_LEFT, false)
		await seconds(0.6)
		if int(player.pockets.goods.get(&"timber", 0)) > 0:
			got += 1
		else:
			told.append("%d: caught %d" % [i, caught])
	check("the hook works from a raft under way", got >= 4, "%d of 6 at %.1f m/s %s" % [got, ship.speed(), told])
	# things come from ahead, and the sea about it never empties or fills up
	world.drift.set_physics_process(true)
	clear_the_sea()
	var least := 99
	var most := 0
	var past_us := 0
	var course := ship.global_rotation.y
	for i in 60 * 100:
		await get_tree().physics_frame
		anchor_of().set("_alone", 0.0)
		ship.since_steered = 0.0
		ship.set("_yaw", course) # somebody keeps it on its course
		ship.spin = 0.0
		if i % 60 == 0 and i > 60 * 45:
			least = mini(least, world.drift.all.size())
			most = maxi(most, world.drift.all.size())
			past_us += world.drift.near(ship.global_position, 14.0).size()
	check("things drift by a raft that travels", least >= 5 and most < 60 and past_us > 8, "%d to %d about, %d close by" % [least, most, past_us])
	clear_the_sea()
	world.drift.process_mode = Node.PROCESS_MODE_DISABLED
	# the shark keeps up, lines up and bites
	await raft(4, 3)
	_motor = Vector3(0, 0, -1500)
	var shark := world.shark
	var bites: Array[float] = []
	var on_bite := func(_c: Vector2i) -> void: bites.append(ship.speed())
	shark.bit.connect(on_bite)
	shark.process_mode = Node.PROCESS_MODE_INHERIT
	shark.clock = shark.first_bite + 5.0
	shark.set("_until", 0.0)
	await put_on_deck(Vector3(-0.7, 0, 0.7))
	var lost := 0.0
	var inside := 0
	for i in 60 * 110:
		await get_tree().physics_frame
		anchor_of().set("_alone", 0.0)
		if shark.state in [Shark.State.CIRCLE, Shark.State.LINE_UP, Shark.State.CHARGE] and i > 60 * 14:
			lost = maxf(lost, shark.global_position.distance_to(ship.global_position))
		if shark.state != Shark.State.AWAY and shark.state != Shark.State.BITE and shark.state != Shark.State.CHARGE and shark.state != Shark.State.BACK_OFF:
			var p := ship.to_local(shark.global_position)
			inside += 1 if p.y > -1.2 and ship.deck.covers(p) else 0
		if bites.size() >= 2:
			break
	shark.bit.disconnect(on_bite)
	shark.leave(1000.0)
	check("the shark keeps up with a raft under way and bites it", bites.size() >= 2 and lost < 40.0 and inside == 0, "%d bites, the first at %.1f m/s, never more than %.0f m off, %d times in the boards" % [bites.size(), bites[0] if not bites.is_empty() else 0.0, lost, inside])
	shark.process_mode = Node.PROCESS_MODE_DISABLED
	shark.hide()
	await raft(2, 2)


func saved_at_sea() -> void:
	steady_wind(Vector2(5.0, 1.0))
	Saves.in_tests_too = true
	peaceful = false # what drifts about has to come back too
	await out_at_sea(Vector2(-80, -150), 1.0)
	await raft(3, 3)
	var sail := rig(&"sail", Vector2i(0, 0), 1) as Sail
	rig(&"tiller", Vector2i(-1, 1), 2)
	await haul_up()
	sail.up = 0.8
	sail.angle = 0.7
	await seconds(3.0)
	var at := ship.global_position
	var yaw := ship.global_rotation.y
	var worked := world.saves.save_now()
	await open_world()
	await ticks(3)
	var again: Sail = null
	for t in ship.deck.things():
		if t is Sail:
			again = t
	check("comes back where it was, anchor up and sail set", worked and ship.global_position.distance_to(at) < 1.0 and absf(angle_difference(yaw, ship.global_rotation.y)) < 0.05 and not ship.anchored
		and anchor_of().state == Anchor.State.UP and again != null and absf(again.up - 0.8) < 0.02 and absf(again.angle - 0.7) < 0.02, "%.2f m off" % ship.global_position.distance_to(at))
	await seconds(0.5)
	check("with you standing on it", player.ship == ship and player.is_on_floor(), "at %s" % on_deck())
	check("and things drifting by it there", world.drift.all.size() > 8 and world.drift.near(ship.global_position, 75.0).size() > 8)
	look_at_spot(anchor_of().winch.global_transform * Vector3(0, 0.3, -0.1))
	anchor_of().let_go_anchor()
	await seconds(12.0)
	var home := ship.place()
	world.saves.save_now()
	await open_world()
	check("and at anchor it stays there", ship.anchored and Vector2(ship.place().x, ship.place().y).distance_to(Vector2(home.x, home.y)) < 0.05, "%s" % ship.place())
	# a save from before there was an anchor
	world.saves.save_now()
	var file := FileAccess.open(Saves.FOLDER + Saves.COPIES[0], FileAccess.READ)
	var d: Dictionary = JSON.parse_string(file.get_as_text())
	file.close()
	(d.kept as Dictionary).erase("raft")
	file = FileAccess.open(Saves.FOLDER + Saves.COPIES[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(d, "\t"))
	file.close()
	Saves.in_tests_too = true
	await open_world()
	check("an older save comes back anchored at the start", ship.anchored and Vector2(ship.place().x, ship.place().y).length() < 0.05 and anchor_of().state == Anchor.State.DOWN, "%s" % ship.place())
	Saves.in_tests_too = false
	for title in Saves.COPIES:
		if FileAccess.file_exists(Saves.FOLDER + title):
			DirAccess.remove_absolute(Saves.FOLDER + title)
	peaceful = true
	await open_world()
