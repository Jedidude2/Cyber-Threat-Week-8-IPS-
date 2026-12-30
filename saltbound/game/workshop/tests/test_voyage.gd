extends "res://workshop/tests/kit_for_jobs.gd"
## The round everybody sails first, on a raft like the one they have by then: from home to the town, made fast with a thrown line,
## out to a landing with a parcel, and home again. Steered like somebody new to it: the bow on the mark, never a hand on the boom,
## and forward held down wherever the raft hardly moves.
## PART picks one of them: out, landing or home.

var moor: Mooring
var part := OS.get_environment("PART")


func run() -> void:
	find_them()
	moor = Mooring.of(world)
	Weather._first = false
	Weather.day = 2
	Weather.hour = 9.0
	if part in ["", "out"]:
		await out_to_the_town()
	if part in ["", "landing"]:
		await to_a_landing()
	if part in ["", "home"]:
		await home_again()


func ready_raft() -> void:
	var cells: Array[Vector2i] = []
	for x in range(-2, 2):
		for y in range(-2, 3):
			cells.append(Vector2i(x, y))
	await raft(cells)
	ship.deck.add_thing(&"sail", Vector2i(-1, -1), 0)
	ship.deck.add_thing(&"tiller", Vector2i(-1, 2), 2)
	ship.deck.add_thing(&"still", Vector2i(1, -2), 0)
	ship.deck.add_thing(&"locker", Vector2i(1, 0), 1)
	ship.deck.add_thing(&"bunk", Vector2i(-2, 0), 0)
	(ship.get_node("Anchor") as Anchor).stow()
	ship.set_free()
	await ticks(5)


func the(kind: String) -> Thing:
	for th in ship.deck.things():
		if String(th.kind) == kind:
			return th
	return null


func here() -> Vector2:
	return Vector2(ship.global_position.x, ship.global_position.z)


## Takes the tiller and keeps the bow on a mark until "there" says so, or for so many seconds at the most. Gives back how long it took.
func sail_to(to: Vector2, most: float, there: Callable, round_by := Vector2.INF) -> float:
	var tiller := the("tiller") as Tiller
	var sail := the("sail") as Sail
	sail.up = 1.0
	await put_on_deck(tiller.position + Vector3(0.45, 0, 0.1))
	look_at_spot(tiller.global_transform * Vector3(0, 0.9, 0))
	await ticks(4)
	await tap(KEY_E)
	await ticks(3)
	check("at the tiller", player.holding_on == tiller)
	var clock := 0.0
	var said := 0.0
	var lies := 0
	var sculled := 0.0
	var slow := 0.0
	while clock < most and not there.call():
		var d := to - here()
		if round_by != Vector2.INF: # something you can see stands in the way
			d = round_by - here()
			if d.length() < 22.0 or here().distance_to(to) < round_by.distance_to(to):
				round_by = Vector2.INF
		slow = slow + 2.0 / 60.0 if ship.speed() < 0.7 else maxf(slow - 2.0 / 60.0 * 0.5, 0.0)
		key(KEY_W, slow > 3.0)
		sculled += 2.0 / 60.0 if slow > 3.0 else 0.0
		var off := angle_difference(ship.global_rotation.y, atan2(-d.x, -d.y))
		key(KEY_A, off > 0.06)
		key(KEY_D, off < -0.06)
		await ticks(2)
		clock += 2.0 / 60.0
		if clock - said >= 20.0:
			said = clock
			lies = lies + 1 if ship.speed() < 0.12 else 0
			if lies > 4: # it won't get there any more
				break
			print("    %3.0f s: %4.0f m to go, %.1f m/s, bow %3.0f degrees off the wind, sail %.0f%% full, it carries the raft %3.0f degrees aside%s" % [clock, d.length(), ship.speed(),
				absf(rad_to_deg(Vector2(-ship.global_basis.z.x, -ship.global_basis.z.z).angle_to(Weather.wind))), sail.full * 100.0,
				rad_to_deg(Vector2(-ship.global_basis.z.x, -ship.global_basis.z.z).angle_to(ship.velocity)),
				"" if ship.aground < 0.02 and ship.scraping < 0.02 else "   aground %.2f, scraping %.2f at %s in the town" % [ship.aground, ship.scraping, town_node().to_local(ship.global_position).snapped(Vector3.ONE)]])
	key(KEY_A, false)
	key(KEY_D, false)
	key(KEY_W, false)
	print("    there or not after %.0f s, %.0f s of it sculled" % [clock, sculled])
	await tap(KEY_E)
	return clock


func berth() -> Vector2:
	var at := town_node().to_global(Vector3(-54, 0, 33))
	return Vector2(at.x, at.z)


func town_node() -> Node3D:
	return moor.town


## Within an arm's length of it, wherever there is room beside the lockers and the rest.
func stand_at_the_rope() -> void:
	for turn_by in 8:
		var off := (ship.global_basis.inverse() * (town_node().global_basis.z * 1.1)).rotated(Vector3.UP, [0.0, 0.7, -0.7, 1.3, -1.3, 1.8, -1.8, 2.4][turn_by])
		var spot := ship.to_local(moor.cleat.global_position) + off
		if not ship.deck.covers(Vector3(spot.x, 0.0, spot.z)):
			continue
		await put_on_deck(spot + Vector3.UP * 0.2)
		if player.ship == ship and player.head.global_position.distance_to(moor.cleat.global_position) < 2.6:
			return


## Holds the button at the rope on the raft's edge.
func hold_at_the_rope(words: String) -> bool:
	await stand_at_the_rope()
	for i in 60:
		look_at_spot(moor.cleat.global_position + Vector3.UP * 0.15)
		await ticks(2)
		if player.hud.use_label.visible and player.hud.use_label.text.contains(words):
			break
	var ok := player.hud.use_label.visible and player.hud.use_label.text.contains(words)
	if not ok:
		print("    the prompt says: %s" % [player.hud.use_label.text if player.hud.use_label.visible else "nothing"])
	var was := moor.state
	key(KEY_E, true)
	for i in 100:
		look_at_spot(moor.cleat.global_position + Vector3.UP * 0.15)
		await ticks(1)
		if moor.state != was:
			break
	key(KEY_E, false)
	await ticks(4)
	return ok


func out_to_the_town() -> void:
	await ready_raft()
	var took := await sail_to(berth(), 700.0, func() -> bool: return moor.cleat.visible)
	var far := here().distance_to(berth())
	check("under sail you get near enough to the berth to throw a line", moor.cleat.visible, "%.0f s, %.0f m from the berth" % [took, far])
	check("and it doesn't take all day", took < 480.0 and Weather.hour < 20.0, "%.0f s, it is %.1f h" % [took, Weather.hour])
	check("a line is thrown with the button", await hold_at_the_rope("line ashore") and moor.state == Mooring.State.COMING, Mooring.State.keys()[moor.state])
	for i in 60 * 45:
		await ticks(1)
		if moor.state == Mooring.State.TIED:
			break
	var mid := town_node().to_local(ship.to_global(Vector3(ship.deck.middle.x, 0, ship.deck.middle.y)))
	check("and the raft is hauled in and lies along the quay", moor.state == Mooring.State.TIED and moor.water_between(0) < 0.5, "%s, %s, %.2f m of water between" % [Mooring.State.keys()[moor.state], mid.snapped(Vector3.ONE * 0.1), moor.water_between(0)])
	(the("sail") as Sail).up = 0.0
	await stand_at_the_rope()
	var quay := town_node().to_global(Vector3(-54, 0.9, 26))
	await walk_to(quay + Vector3.UP * 1.4, 400, func() -> bool: return town_node().to_local(player.global_position).z < 27.5, [40, 90, 150] as Array[int])
	check("from where you step ashore", player.ship == null and player.global_position.y > 0.6, "at %s, on %s" % [town_node().to_local(player.global_position).snapped(Vector3.ONE * 0.1), player.ship])


## Lies at the visitors' berth, as at the end of the way out.
func lie_there() -> void:
	await ready_raft()
	var at := berth()
	ship.put_at(at, town_node().global_rotation.y)
	await put_on_deck(Vector3(0.6, 0, 0.9))
	await seconds(0.6)
	moor.tie_up(0)
	await seconds(6.0)
	check("lies at the berth", moor.state == Mooring.State.TIED)


func to_a_landing() -> void:
	await lie_there()
	jobs.offers.assign([jobs.make(&"delivery", &"", 7)])
	jobs.take(0, player)
	await seconds(1.0)
	var job := jobs.current
	var landing := job.get("landing") as Landing
	var foot := Vector2(landing.global_position.x, landing.global_position.z)
	print("    the landing is %.0f m from the berth, at %s" % [foot.distance_to(berth()), Places.nearest(foot.x, foot.y)])
	check("the ropes come off with the button", await hold_at_the_rope("cast off") and moor.state == Mooring.State.FREE)
	await seconds(4.0)
	print("    4 s later %.1f m of water between, %.1f m/s" % [moor.water_between(0), ship.speed()])
	var half := ship.deck.half.length()
	var least := [INF]
	var took := await sail_to(foot, 500.0, func() -> bool:
		least[0] = minf(least[0], here().distance_to(foot))
		return here().distance_to(foot) < half + 3.0, past_the_light())
	check("under sail you come alongside a landing", here().distance_to(foot) < half + 8.0, "%.0f s, %.1f m from its middle, nearest %.1f m, half the raft is %.1f m" % [took, here().distance_to(foot), least[0], half])


## A spot beside the drowned light, on the side of the wind.
func past_the_light() -> Vector2:
	var light: Vector2 = Places.ALL[&"light"].at
	return light + (light - Vector2(262, -476)).normalized().rotated(PI / 2.0) * -34.0


func home_again() -> void:
	await lie_there()
	Weather.hour = 14.0
	await hold_at_the_rope("cast off")
	await seconds(4.0)
	var home: Vector2 = Places.ALL[&"home"].at
	var took := await sail_to(home, 800.0, func() -> bool: return here().distance_to(home) < 60.0)
	check("under sail you get home", here().distance_to(home) < 62.0, "%.0f s, %.0f m from the middle of the island" % [took, here().distance_to(home)])
	check("before dark", Weather.hour < 20.0, "%.1f h" % Weather.hour)
