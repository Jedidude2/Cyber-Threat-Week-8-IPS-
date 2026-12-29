extends "res://workshop/tests/test_kit.gd"
## Thirst, passing out, the bag you leave behind, resting, and the list of things to do.

const ISLE := Vector3(-27, 0, -50)

var said: Array[String] = []


func run() -> void:
	await getting_thirsty()
	await passing_out_everywhere()
	await nothing_to_lose()
	await two_bags()
	await bag_by_hand()
	await bag_by_hook()
	await a_full_bag()
	await a_rest()
	await goals_in_order()
	await goals_done_early()


# ---------------------------------------------------------------- helpers

func fresh() -> void:
	let_go()
	await open_world()
	said.clear()
	player.said.connect(func(text: String, _s: float) -> void: said.append(text))
	await seconds(0.8)


## Nothing adrift but what the test puts there.
func empty_the_sea() -> void:
	world.drift.set_physics_process(false)
	clear_the_sea()


## Runs out of health and waits until it is all over. Gives back where it happened.
func pass_out() -> Vector3:
	var at := player.global_position
	player.needs.harm(500.0)
	await until_awake()
	return at


func until_awake() -> void:
	await ticks(3)
	for i in 60 * 8:
		await get_tree().physics_frame
		if not world.get("_out_cold"):
			break
	await seconds(0.3)


## Is this spot in open water beside the raft, where the bag can be reached?
func beside_the_raft(at: Vector3) -> bool:
	var p := ship.to_local(at)
	return not ship.deck.covers(p, 0.3) and Vector2(p.x, p.z).length() < 40.0


func throw_at(spot: Vector3, hold: float) -> void:
	look_at_spot(Vector3(spot.x, player.camera.global_position.y - 0.25, spot.z))
	await ticks(2)
	key(KEY_F, true)
	await seconds(hold)
	key(KEY_F, false)
	for i in 60 * 4:
		await get_tree().physics_frame
		if player.hands.hook.state == HookTool.State.OUT:
			return


func pull_in() -> void:
	key(KEY_F, true)
	for i in 60 * 12:
		await get_tree().physics_frame
		if player.hands.hook.state == HookTool.State.BACK or player.hands.hook.state == HookTool.State.IN_HAND:
			break
	key(KEY_F, false)
	await ticks(1)
	controls.forget_everything() # tests run faster than the clock on the wall, so an old press can look new
	await seconds(1.0)


# ---------------------------------------------------------------- thirst

func getting_thirsty() -> void:
	await fresh()
	await put_on_deck(Vector3(-0.7, 0, 0.8))
	player.needs.water = 100.0
	await seconds(60.0)
	var a_minute := 100.0 - player.needs.water
	check("a full person lasts about ten minutes", 100.0 / a_minute > 9.0 and 100.0 / a_minute < 13.0, "%.1f minutes" % (100.0 / a_minute))
	player.needs.water = 26.0
	said.clear()
	await seconds(20.0)
	check("you are told once when you run low", said.size() == 1 and said[0].contains("thirsty") and said[0].contains("water still"), str(said))
	var full_speed: float = await speed_on_deck(80.0)
	var slow: float = await speed_on_deck(5.0)
	check("being parched slows you down", slow < full_speed * 0.75 and slow > full_speed * 0.5, "%.1f then %.1f m/s" % [full_speed, slow])
	player.needs.water = 0.05
	said.clear()
	await seconds(2.0)
	check("and told again when there is none left", said.size() == 1 and said[0].contains("out of water"), str(said))
	var before := player.needs.health
	await seconds(20.0)
	var lost := (before - player.needs.health) / 20.0
	check("with no water you have a couple of minutes", 100.0 / lost > 90.0 and 100.0 / lost < 220.0, "%.0f seconds from full health" % (100.0 / lost))
	player.needs.water = 80.0
	await seconds(1.0)
	said.clear()
	player.needs.water = 20.0
	await seconds(1.0)
	check("the next time you run low you are told again", said.size() == 1, str(said))
	player.pockets.add(&"timber", 5)
	player.needs.health = 4.0
	player.needs.water = 0.0
	said.clear()
	for i in 60 * 30:
		await get_tree().physics_frame
		if world.get("_out_cold"):
			break
	await until_awake()
	check("thirst can knock you out, and you are told that it was thirst", said.size() > 0 and said[-1].contains("thirst"), str(said))
	check("you come to with something in you", player.needs.water >= 45.0 and player.needs.health >= 55.0, "health %.0f, water %.0f" % [player.needs.health, player.needs.water])


func speed_on_deck(water: float) -> float:
	await put_on_deck(Vector3(-0.7, 0, 1.1))
	player.needs.water = water
	key(KEY_W, true)
	var fast := 0.0
	for i in 30:
		await get_tree().physics_frame
		fast = maxf(fast, Vector2(player.velocity.x, player.velocity.z).length())
	key(KEY_W, false)
	await seconds(0.3)
	return fast


# ---------------------------------------------------------------- passing out

func passing_out_everywhere() -> void:
	await fresh()
	for cell: Vector2i in [Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1), Vector2i(1, 2), Vector2i(0, 2), Vector2i(0, 1), Vector2i(2, 2)]: # a ring with a hole at (1, 1)
		ship.deck.add_floor(&"floor", cell)
	var spots := {
		"on the raft": func() -> void: await put_on_deck(Vector3(-0.7, 0, 0.8)),
		"at the edge of the raft": func() -> void: await put_on_deck(Vector3(3.6, 0, 1.0)),
		"in the hole in the middle": func() -> void: await swim_to(ship.to_global(Vector3(2.25, -1.4, 2.25))),
		"under the raft": func() -> void: await swim_to(ship.to_global(Vector3(0.3, -3.4, 0.4))),
		"far out at sea": func() -> void: await swim_to(Vector3(38, -1.4, 22)),
		"further out than you can stay": func() -> void: await swim_to(Vector3(120, -1.4, 110)),
		"on the sea bed": func() -> void: await swim_to(Vector3(30, -10.5, 30)),
		"on the beach": func() -> void: await stand_on(ISLE + Vector3(3, 0, 9)),
		"on top of the island": func() -> void: await stand_on(ISLE + Vector3(-3, 0, -4)),
		"wading": func() -> void: await stand_on(ISLE + Vector3(24, 0, 14)),
	}
	var bags := 0
	for where: String in spots:
		let_go()
		player.pockets.add(&"rope", 2)
		player.hands.give(&"spear")
		await (spots[where] as Callable).call()
		await ticks(5)
		said.clear()
		var at := await pass_out()
		bags += 1
		var all := world.drift.bags()
		var bag: Flotsam = all[-1]
		await seconds(2.0)
		var p := bag.global_position
		var water: float = sea.call("height_at", p.x, p.z)
		var gap := Vector2(p.x - at.x, p.z - at.z).length()
		var seen := p.y > water - 0.1 and p.y < maxf(water, bag.rest) + 0.4 and p.y > ground_under(p) - 0.05
		var near := gap < 1.0 or (ship.is_over_deck(at) or ship.deck.covers(ship.to_local(at), 0.6)) and beside_the_raft(p) and gap < 5.0
		if at.distance_to(ship.global_position) > World.EDGE:
			near = p.distance_to(ship.global_position) < World.EDGE - 4.0 and gap < 25.0
		check("%s: the bag is where you left it and you can get to it" % where, all.size() == bags and seen and near, "%d bags, %.1f m away, %.2f m above the water" % [all.size(), gap, p.y - water])
		check("%s: you come to on the raft with only the hook" % where, player.ship == ship and player.is_on_floor() and player.pockets.is_empty() and player.hands.tools == [&"hook"] and player.hands.holding == &"hook"
			and bag.loot.get(&"rope", 0) == 2 and bag.loot.get(&"tools") == ["spear"], "%s, %s" % [on_deck(), bag.loot])
		check("%s: and are told where it is" % where, said.size() == 1 and said[0].contains(" m away"), said[-1].replace("\n", " / ") if said else "nothing")
		check("%s: the picture comes back" % where, world.hud.fader.modulate.a < 0.02 and not controls.asleep)


func swim_to(at: Vector3) -> void:
	player.go_home(Transform3D(Basis.IDENTITY, at))
	await ticks(8)


func stand_on(at: Vector3) -> void:
	player.go_home(Transform3D(Basis.IDENTITY, Vector3(at.x, ground_under(Vector3(at.x, 40.0, at.z)) + 0.05, at.z)))
	await seconds(0.5)


## The height of the land or the sea bed under a point.
func ground_under(p: Vector3) -> float:
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 80.0, Player.GROUND))
	return hit.position.y if hit else -99.0


func nothing_to_lose() -> void:
	await fresh()
	await pass_out()
	check("no bag when you had nothing on you", world.drift.bags().is_empty() and said[-1].contains("came to") and not said[-1].contains("bag"), said[-1])
	key(KEY_W, true)
	await seconds(0.4)
	let_go()
	check("you can walk off as usual", player.velocity.length() > 1.0 or on_deck().length() > 1.3, "%s" % on_deck())


func two_bags() -> void:
	await fresh()
	player.pockets.add(&"timber", 7)
	await swim_to(Vector3(22, -1.4, 18))
	await pass_out()
	player.pockets.add(&"plastic", 3)
	await swim_to(Vector3(-20, -1.4, 15))
	await pass_out()
	await seconds(60.0)
	var bags := world.drift.bags()
	var total := {}
	for b in bags:
		for kind: Variant in b.loot:
			total[kind] = total.get(kind, 0) + b.loot[kind]
	check("passing out again leaves the first bag alone", bags.size() == 2 and total == {&"timber": 7, &"plastic": 3}, str(total))
	check("bags don't drift away", bags[0].global_position.distance_to(Vector3(22, bags[0].global_position.y, 18)) < 0.5, str(bags[0].global_position))


# ---------------------------------------------------------------- getting it back

func bag_by_hand() -> void:
	await fresh()
	player.pockets.add_all({&"timber": 7, &"scrap": 2})
	player.hands.give(&"spear")
	await swim_to(Vector3(9, -1.4, 5))
	await pass_out()
	var bag := world.drift.bags()[0]
	await swim_to(bag.global_position + Vector3(1.6, -1.4, 0))
	var tries := 0
	while not world.drift.bags().is_empty() and tries < 10:
		tries += 1
		look_at_spot(bag.global_position)
		await ticks(2)
		look_at_spot(bag.global_position)
		await ticks(2)
		await tap(KEY_E)
		await seconds(0.6)
	check("swim to it and grab it", world.drift.bags().is_empty() and player.pockets.goods.get(&"timber", 0) == 7 and player.pockets.goods.get(&"scrap", 0) == 2 and player.hands.has(&"spear"), "%d tries, %s" % [tries, player.pockets.goods])


func bag_by_hook() -> void:
	await fresh()
	empty_the_sea()
	player.pockets.add(&"rope", 5)
	player.hands.give(&"spear")
	await swim_to(Vector3(-0.8, -1.4, 9.5))
	await pass_out()
	await put_on_deck(Vector3(-0.8, 0, 1.0), PI)
	var tries := 0
	var hold := 0.45
	while not world.drift.bags().is_empty() and tries < 8:
		tries += 1
		var bag := world.drift.bags()[0]
		await throw_at(bag.global_position, hold)
		var head := player.hands.hook.head.global_position
		var short := player.global_position.distance_to(bag.global_position) - player.global_position.distance_to(head)
		if player.hands.hook.caught.is_empty():
			hold = clampf(hold + short * 0.06, 0.05, 1.0)
		await pull_in()
	check("or fetch it with the hook", world.drift.bags().is_empty() and player.pockets.goods.get(&"rope", 0) >= 5 and player.hands.has(&"spear"), "%d throws, %s %s" % [tries, player.pockets.goods, player.hands.tools])


func a_full_bag() -> void:
	await fresh()
	player.pockets.add_all({&"timber": 18, &"rope": 4})
	await swim_to(Vector3(9, -1.4, 5))
	await pass_out()
	full_bag({&"timber": 5, &"rope": 4})
	var bag := world.drift.bags()[0]
	await swim_to(bag.global_position + Vector3(1.6, -1.4, 0))
	look_at_spot(bag.global_position)
	await ticks(3)
	look_at_spot(bag.global_position)
	await ticks(2)
	await tap(KEY_E)
	await seconds(1.0)
	var left := world.drift.bags()
	check("what you have no room for stays in the bag", player.pockets.goods[&"timber"] == 20 and player.pockets.goods[&"rope"] == 20 and left.size() == 1 and left[0].loot == {&"timber": 13}, "%s, bag %s" % [player.pockets.goods, left[0].loot if left else {}])


# ---------------------------------------------------------------- resting

func a_rest() -> void:
	await fresh()
	Saves.in_tests_too = true
	ship.deck.add_floor(&"floor", Vector2i(1, 0))
	ship.deck.add_floor(&"net", Vector2i(-1, -2))
	var still := ship.deck.add_thing(&"still", Vector2i(0, -1), 0) as Still
	var bunk := ship.deck.add_thing(&"bunk", Vector2i(1, 0), 0) as Bunk
	var net := ship.deck.floors[Vector2i(-1, -2)] as CatchNet
	await seconds(1.0)
	player.needs.health = 40.0
	player.needs.water = 60.0
	await put_on_deck(Vector3(0.75, 0, 0.9))
	look_at_spot(bunk.global_position + Vector3(0, 0.3, -0.35))
	await ticks(3)
	check("the bunk asks if you want a rest", world.hud.use_label.visible and world.hud.use_label.text.contains("Rest"), world.hud.use_label.text)
	said.clear()
	var number := world.saves.times
	await tap(KEY_E)
	await seconds(0.5)
	var dark: bool = world.get("_out_cold") and world.hud.fader.modulate.a > 0.3
	await until_awake()
	check("the picture goes dark and comes back", dark and world.hud.fader.modulate.a < 0.02 and not controls.asleep)
	check("a rest heals you and leaves you a little thirstier", player.needs.health == 100.0 and absf(player.needs.water - 49.5) < 1.5, "health %.0f, water %.0f" % [player.needs.health, player.needs.water])
	check("the still is full and the net has been busy", still.full == 3.0 and net.held.size() > 0, "%.1f bottles, %d in the net" % [still.full, net.held.size()])
	check("you are told what happened", said.size() == 1 and said[0].contains("slept") and said[0].contains("net"), str(said))
	check("and it is saved", world.saves.times > number)
	check("you get up beside the bunk", player.is_on_floor() and ship.to_local(player.global_position).distance_to(Vector3(2.25, 0, 1.15)) < 0.5, "%s" % on_deck())
	look_at_spot(bunk.global_position + Vector3(0, 0.3, -0.35))
	await ticks(3)
	check("you can't rest again straight away", world.hud.use_label.text.contains("aren't tired"), world.hud.use_label.text)
	Saves.in_tests_too = false


# ---------------------------------------------------------------- the list of things to do

func goals_in_order() -> void:
	await fresh()
	var g := player.goals
	var chimes := [0]
	g.changed.connect(func() -> void: chimes[0] += int(g.ticked))
	empty_the_sea()
	await put_on_deck(Vector3(-0.8, 0, 1.0), PI)
	check("the first goal is the hook, with the right key", g.which == &"hook" and g.how.contains("[Left click]") and world.hud.goal.visible, "%s / %s" % [g.now, g.how])
	controls.claim(0)
	stick(JOY_AXIS_RIGHT_X, 0.5)
	await ticks(20)
	stick(JOY_AXIS_RIGHT_X, 0.0)
	await seconds(0.5)
	check("the words change with a controller", g.how.contains("[RT]"), g.how)
	await tap(KEY_1)
	await seconds(0.4)
	# throw the hook at a plank until it comes back with it
	var hold := 0.45
	for i in 8:
		if g.which != &"hook" or g.ticked:
			break
		var plank := world.drift.make(&"plank")
		plank.global_position = player.global_position + Vector3(0, -0.4, 8.5)
		plank.set_physics_process(false) # it waits there to be caught
		await throw_at(plank.global_position, hold)
		if player.hands.hook.caught.is_empty():
			var head := player.hands.hook.head.global_position
			hold = clampf(hold + (player.global_position.distance_to(plank.global_position) - player.global_position.distance_to(head)) * 0.06, 0.05, 1.0)
		if i == 0:
			await seconds(0.3)
			check("with the hook out it says to pull", g.now.contains("Pull") and g.how.contains("Hold"), "%s / %s" % [g.now, g.how])
		await pull_in()
	await next(&"gather")
	check("then what a water still needs, with counts", g.how.contains(" of 2") and g.how.contains("plastic") and g.how.contains("rope"), g.how)
	var steps: Array = [
		[&"still", func() -> void: player.pockets.add_all(Catalogue.RECIPES[&"still"].cost)],
		[&"drink", func() -> void: player.pockets.pay(Catalogue.RECIPES[&"still"].cost); ship.deck.add_thing(&"still", Vector2i(0, -1), 0)],
		[&"spear", _drink_from_the_still],
		[&"floor", func() -> void: player.hands.give(&"spear")],
		[&"axe", func() -> void: ship.deck.add_floor(&"floor", Vector2i(1, 0))],
		[&"shark", func() -> void: _shark_is(Shark.State.CIRCLE); ship.deck.floors[Vector2i(1, 0)].bitten(); world.shark.bit.emit(Vector2i(1, 0))], # it bites, so that comes first
		[&"mend", func() -> void: _shark_is(Shark.State.AWAY)], # it has gone for now, so there are other things to do
		[&"shark", func() -> void: _shark_is(Shark.State.CIRCLE)],
		[&"mend", func() -> void: world.shark.driven_off.emit(player)],
		[&"axe", func() -> void: ship.deck.floors[Vector2i(1, 0)].mend(); player.mended.emit()],
		[&"fell", func() -> void: player.hands.give(&"axe")],
		[&"rod", func() -> void: (get_tree().get_first_node_in_group(&"palms") as Palm).state = Palm.State.STUMP],
		[&"fish", func() -> void: player.hands.give(&"rod")],
		[&"grill", func() -> void: Crew.of(player).fish[&"coral_trout"] = {"kilos": 2.0, "by": 0}],
		[&"cook", func() -> void: ship.deck.add_thing(&"grill", Vector2i(-1, -1), 0)],
		[&"locker", func() -> void: player.pockets.add_all({&"grilled_fish": 1})],
		[&"bunk", func() -> void: ship.deck.add_thing(&"locker", Vector2i(-1, 0), 0)],
		[&"net", func() -> void: ship.deck.add_thing(&"bunk", Vector2i(1, 0), 0)],
		[&"guard", func() -> void: ship.deck.add_floor(&"net", Vector2i(-1, -2))],
		[&"raft_16", func() -> void: ship.deck.guard(Vector2i(1, 0))],
		[&"paddle", func() -> void: for x in range(-2, 2): for y in range(1, 4): ship.deck.add_floor(&"floor", Vector2i(x, y))],
		[&"travel", func() -> void: player.hands.give(&"paddle")],
	]
	for step: Array in steps:
		await (step[1] as Callable).call()
		await next(step[0])
	check("each one done is ticked off out loud", chimes[0] == 20, "%d ticks" % chimes[0])
	var mute: Array[StringName] = []
	for id in Goals.LIST:
		var words := g._word_it(id)
		if words[0] == "" or words[1] == "" or not Goals.TITLES.has(id):
			mute.append(id)
	check("every other goal has words as well, and a line in the book", mute.is_empty(), "%d goals %s" % [Goals.LIST.size(), mute])


## Waits for the next goal and checks that it is the right one.
func next(id: StringName) -> void:
	for i in 60 * 5:
		await get_tree().physics_frame
		if player.goals.which == id and not player.goals.ticked:
			break
	await ticks(20)
	check("next comes %s" % id, player.goals.which == id and world.hud.goal.get_node("Lines/Words").text == player.goals.now, "%s / %s" % [player.goals.now, player.goals.how])


func _shark_is(state: Shark.State) -> void:
	world.shark.process_mode = Node.PROCESS_MODE_DISABLED
	world.shark.state = state


func _drink_from_the_still() -> void:
	var still := ship.deck.floors[Vector2i(0, -1)].thing as Still
	still.full = 1.2
	await put_on_deck(Vector3(0.75, 0, 0.6))
	look_at_spot(still.global_position + Vector3(0, 0.6, 0))
	await seconds(0.5)
	check("it says when a bottle is ready", player.goals.how.contains("ready") and player.goals.how.contains("[E]"), player.goals.how)
	player.needs.water = 50.0
	await tap(KEY_E)
	await ticks(5)
	check("the drink counts", player.needs.water > 80.0, "%.0f" % player.needs.water)


## Someone who knows the game does everything out of order.
func goals_done_early() -> void:
	await fresh()
	var chimes := [0]
	player.goals.changed.connect(func() -> void: chimes[0] += int(player.goals.ticked))
	ship.deck.add_thing(&"still", Vector2i(0, -1), 0)
	ship.deck.add_floor(&"floor", Vector2i(1, 0))
	player.hands.give(&"spear")
	player.needs.drink(5.0)
	await seconds(1.0)
	check("still on the hook, without a fuss", player.goals.which == &"hook" and chimes[0] == 0)
	player.hooked.emit(null)
	player.grabbed.emit(null)
	await next(&"axe")
	check("goals already done are skipped quietly", chimes[0] == 1, "%d ticks" % chimes[0])
	var kept := player.goals.pack()
	Saves.in_tests_too = true
	world.saves.save_now()
	await fresh()
	await next(&"axe")
	check("and stay done when you come back", player.goals.pack().done.size() >= kept.done.size(), str(player.goals.pack().done))
	Saves.in_tests_too = false
