extends "res://workshop/tests/test_shark.gd"
## The shark and people in the water, where it will not go, and rafts of every shape. The rest is in test_shark.gd.

const ISLE := Vector3(-27, 0, -50)
const DEEP := Vector3(16, -1.2, 12) ## a good way off the raft, on the side away from the island

var harmed: Array[float] = [] ## when each bite came
var lost := 0.0
var shallowest := -99.0 ## the highest sea bed it has been over
var inside := {} ## states in which some of it was inside the raft, and how often


func run() -> void:
	await is_kind_at_first()
	if quick():
		await can_be_hit_in_the_water()
	await keeps_to_deep_water()
	await swims_round_any_raft()
	await leaves_the_second_player()


func fresh(extra: Array[Vector2i]) -> void:
	await super(extra)
	harmed.clear()
	lost = 0.0
	shallowest = -99.0
	inside.clear()
	player.needs.hurt.connect(func(much: float) -> void:
		harmed.append(shark.clock)
		lost += much
		player.needs.health = 100.0)
	if not get_tree().physics_frame.is_connected(watch):
		get_tree().physics_frame.connect(watch)


## Looks at it after every step of the game.
func watch() -> void:
	if not is_instance_valid(shark) or is_now(Shark.State.AWAY):
		return
	if Engine.get_physics_frames() % 6 == 0:
		shallowest = maxf(shallowest, shark.call("_ground_at", shark.global_position))
	var spots: Array[Vector3] = [Vector3(0, 0.28, 1.4), Vector3(0, 0.30, 0.4), FIN_TIP, Vector3(0, -0.2, 0.2)]
	if not shark.state in [Shark.State.CHARGE, Shark.State.BITE] and shark.get("_reel") <= 0.0:
		spots.append_array([Vector3(0, 0.25, -0.8), Vector3(0, 0.1, -1.5)] as Array[Vector3])
	for s in spots:
		var p := ship.to_local(shark.global_transform * s)
		if p.y > -0.64 and p.y < 0.05 and ship.deck.covers(p):
			var name_of: String = Shark.State.keys()[shark.state]
			inside[name_of] = inside.get(name_of, 0) + 1
			return


func float_at(where: Vector3) -> void:
	player.go_home(Transform3D(Basis.IDENTITY, where))
	player.mode = Player.Mode.SWIM


# ---------------------------------------------------------------- the tests

func is_kind_at_first() -> void:
	await fresh([])
	var shown := 0.0
	var shown_first := -1.0
	float_at(DEEP)
	while shark.clock < 260.0 and harmed.size() < 2: # it takes its time, and some nights it is slower
		await get_tree().physics_frame
		if not is_now(Shark.State.AWAY):
			var tip := shark.global_transform * FIN_TIP
			shown += float(tip.y > float(sea.call("height_at", tip.x, tip.z)) + 0.1) / 60.0
		if harmed.size() == 1 and shown_first < 0.0:
			shown_first = shown
	print("  bites at %s, fin up for %.0f s before the first" % [harmed, shown_first])
	check("nobody is bitten in the first minute", not harmed.is_empty() and harmed[0] > 62.0, "first bite after %.0f s in the water" % (harmed[0] if not harmed.is_empty() else -1.0))
	check("it shows itself first", shown_first > 6.0, "for %.0f s" % shown_first)
	check("each bite costs about 30", harmed.size() > 0 and absf(lost / harmed.size() - 30.0) < 0.1)
	var least := 99.0
	for i in range(1, harmed.size()):
		least = minf(least, harmed[i] - harmed[i - 1])
	check("and then it leaves you be for a while", harmed.size() >= 2 and least > 12.0, "at least %.0f s" % least)


## Presses F as it comes, once it is close, the way a person would.
func can_be_hit_in_the_water() -> void:
	await fresh([])
	player.hands.give(&"spear")
	float_at(DEEP)
	shark.clock = 300.0
	shark.set("_until", 0.0)
	var warning: Array[float] = []
	for n in 3:
		await until(is_now.bind(Shark.State.STALK), 40.0)
		var nearest := 99.0
		for i in 60 * 14:
			await get_tree().physics_frame
			look_at_spot(shark.global_transform * Vector3(0, 0.05, -0.6))
			if is_now(Shark.State.STRIKE):
				break
			nearest = minf(nearest, shark.global_position.distance_to(player.global_position))
		var started := shark.clock
		var pressed := false
		while is_now(Shark.State.STRIKE):
			look_at_spot(shark.global_transform * Vector3(0, 0.05, -0.6))
			if not pressed and shark.global_position.distance_to(player.camera.global_position) < 3.9:
				pressed = true
				warning.append(shark.clock - started)
				key(KEY_F, true)
			await get_tree().physics_frame
		await ticks(3)
		key(KEY_F, false)
	check("a stab as it comes at you stops the bite", struck == 3 and harmed.is_empty(), "%d of 3 hit, %d bites" % [struck, harmed.size()])
	check("you have time to see it coming", warning.size() == 3 and warning.min() > 0.7, "%s s from its turn until it is in reach" % [warning])
	check("three of those send it off as well", scared == 1)


func keeps_to_deep_water() -> void:
	await fresh([])
	shark.clock = 300.0
	shark.set("_until", 0.0)
	var worst := Shark.State.AWAY
	for spot: Vector3 in [ISLE + Vector3(14, -1.2, 17), ISLE + Vector3(26, -1.2, 22)]: # in the lagoon, then on the outside of it
		float_at(spot)
		for i in 60 * 30:
			await get_tree().physics_frame
			if shark.state in [Shark.State.STALK, Shark.State.STRIKE]:
				worst = shark.state
	check("nobody is bitten in the lagoon or in the shallows", harmed.is_empty() and worst == Shark.State.AWAY)
	# Now where it is only just deep enough for it, along the edge of the shallows.
	shark.leave(0.0)
	for a: float in [0.6, 1.2, 5.6]:
		var way := Vector3(cos(a), 0, sin(a))
		var r := 15.0
		while float(shark.call("_ground_at", ISLE + way * r)) > -4.0:
			r += 0.5
		float_at(ISLE + way * r + Vector3.DOWN * 1.2)
		await seconds(24.0)
	check("it never swims where it is shallow", shallowest < -2.4, "%.1f m of water at the least" % -shallowest)


## Goes for each shape of raft and for someone in the water beside it, and must never pass through it.
func swims_round_any_raft() -> void:
	var line: Array[Vector2i] = []
	for y in range(1, 9):
		line.append(Vector2i(0, y))
	var bend: Array[Vector2i] = [Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(0, 4), Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4)]
	var ring: Array[Vector2i] = []
	for x in range(-1, 3):
		for y in range(-2, 2):
			if Vector2i(x, y) != Vector2i(1, 0) and not Deck.FIRST.has(Vector2i(x, y)):
				ring.append(Vector2i(x, y))
	var big: Array[Vector2i] = []
	for x in range(-5, 5):
		for y in range(-5, 5):
			if not Deck.FIRST.has(Vector2i(x, y)):
				big.append(Vector2i(x, y))
	var shapes := {"one wide, ten long": line, "an L": bend, "a ring with a hole": ring, "ten by ten": big}
	for title: String in shapes:
		await fresh(shapes[title])
		var ran := await attack()
		var at := shark.clock
		await until(func() -> bool: return not (shark.state in [Shark.State.CHARGE, Shark.State.BITE]), 14.0)
		var tore := gone.size()
		var took := shark.clock - at
		# then someone falls in on the far side and it has to come round for them
		await until(is_now.bind(Shark.State.AWAY), 16.0)
		var beside := ship.to_global(Vector3(ship.deck.middle.x, -1.6, ship.deck.middle.y + ship.deck.half.y + 1.6))
		float_at(beside)
		shark.set("_until", 0.0)
		for i in 60 * 32:
			await get_tree().physics_frame
		print("  %s: run and bites took %.1f s, tore off %s, bit the swimmer %d times, inside the raft %s" % [title, took, gone, harmed.size(), inside])
		check("%s: it gets its teeth in" % title, ran and tore == 1)
		check("%s: and never swims through" % title, inside.is_empty(), str(inside) if not inside.is_empty() else "")


## Two people: only the one in the water gets bitten, but both feel the raft being chewed.
func leaves_the_second_player() -> void:
	await fresh([Vector2i(1, 0), Vector2i(1, -1)])
	var other: Player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	world.add_child(other)
	other.needs.process_mode = Node.PROCESS_MODE_DISABLED
	player.camera.make_current()
	other.go_home(Transform3D(Basis.IDENTITY, DEEP))
	other.mode = Player.Mode.SWIM
	var others := [0]
	other.needs.hurt.connect(func(_much: float) -> void: others[0] += 1)
	shark.clock = 300.0
	shark.set("_until", 0.0)
	await until(func() -> bool: return others[0] > 0, 50.0)
	check("with two people it goes for the one in the water", others[0] == 1 and harmed.is_empty())
	other.go_home(Transform3D(Basis.IDENTITY, ship.to_global(Vector3(-0.7, 0.05, -0.2))))
	await attack()
	var felt := []
	shark.bit.connect(func(_c: Vector2i) -> void: felt.append_array([player.get("_shake"), other.get("_shake")]), CONNECT_ONE_SHOT)
	await until(func() -> bool: return not felt.is_empty(), 8.0)
	check("and both feel a bite on the raft", felt.size() == 2 and felt.min() > 0.2, str(felt))
