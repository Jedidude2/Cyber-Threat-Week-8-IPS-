extends "res://workshop/tests/hunter.gd"
## The hunt with a second player, in the water, and with a saved game half way through.

var two: Player


func run() -> void:
	jobs = Jobs.of(world)
	count_harm()
	await raft(5, 5)
	log_moves = OS.has_environment("LOG")
	var some := OS.get_environment("ONLY").split(",", false) # ONLY=saved,two,rags,carpenter,lamplighter does nothing but these
	for what: String in (some if some.size() > 0 else PackedStringArray(["saved", "two", "lamplighter"])):
		match what:
			"saved": await saved_half_way()
			"two": await two_of_you()
			_: await in_the_water_with(StringName(what))


## Straight to the part where it can be drawn out, with the raft at the place.
func ready_to_draw(what: StringName) -> void:
	take_note(what)
	Weather.hour = 20.0 if what != &"carpenter" else 17.0
	ship.put_at(Vector2(job.get("site").x + 34.0, job.get("site").z), 0.0)
	await put_on_deck(Vector3.ZERO)
	await seconds(0.6)
	job.set("read", [0, 1, 2] as Array[int])
	await seconds(0.3)


func in_the_water_with(what: StringName) -> void:
	harmed = 0.0
	bites = 0
	await ready_to_draw(what)
	check("%s: you know enough" % what, job.get("part") == &"draw", job.call("words", player))
	await throw_it_in()
	check("%s: the bait is out" % what, bait() != null and bait().is_out())
	in_the_water(bait().global_position + Vector3(2.5, -1.0, 1.0))
	var waited := 0.0
	while (beast() == null or beast().is_away()) and waited < 40.0:
		stay_wet()
		await seconds(0.5)
		waited += 0.5
	check("%s: it comes" % what, beast() != null and not beast().is_away(), "after %.0f s" % waited)
	if beast() == null:
		return
	beast().wounds = maxi(beast().grit - 2, 0) # the last part of the fight, when it knows everything it will ever learn
	job.set("wounds", beast().wounds)
	var won := await fight(150.0, true)
	check("%s: it can be beaten in the water" % what, won, "%d bites, %.0f health" % [bites, harmed])
	jobs.give_up()
	for t: Trophy in get_tree().get_nodes_in_group(&"trophies"):
		t.free()
	player.carrying = null
	await seconds(0.3)


func stay_wet() -> void:
	player.needs.set(&"air", 100.0)


## Closes the game and opens it again, the way a player does.
func close_and_open() -> void:
	Saves.in_tests_too = true
	check("the game saves", world.saves.save_now())
	await ticks(2)
	await open_world()
	Saves.in_tests_too = false
	jobs = Jobs.of(world)
	job = jobs.current
	count_harm()
	await seconds(5.0) # long enough for another bait to be given, if the first one were not found


func how_many(group: StringName) -> int:
	return get_tree().get_nodes_in_group(group).size()


## A game that is closed in the middle of the fight goes on from drawing it out, and its wounds are not forgotten.
func saved_half_way() -> void:
	await ready_to_draw(&"rags")
	job.set("wounds", 3)
	job.set("asked", true)
	await close_and_open()
	check("a saved hunt goes on where it was", job != null and job.get("part") == &"draw" and int(job.get("wounds")) == 3 and bool(job.get("asked")) and int(job.call("clues")) == 4)
	check("and the bait is still there, once", bait() != null and how_many(&"beast_bait") == 1, "%d" % how_many(&"beast_bait"))
	player.take_up(bait())
	check("it is in your hands", player.carrying is BeastBait)
	await close_and_open()
	check("then it lies at your feet, once", bait() != null and how_many(&"beast_bait") == 1 and bait().global_position.distance_to(player.global_position) < 4.0, "%d" % how_many(&"beast_bait"))
	bait().free()
	await seconds(5.0)
	check("if the sea takes it there is another", bait() != null and how_many(&"beast_bait") == 1, "%d" % how_many(&"beast_bait"))
	jobs.give_up()
	await ready_to_draw(&"rags")
	job.set("part", &"won")
	job.step_to(&"back")
	Loose.of(world).drop(&"trophy_harpoon", ship.global_transform * Transform3D(Basis.IDENTITY, Vector3(1.0, 0.6, 1.0)), Vector3.ZERO, {"wanted_by": int(job.get("offer").id)})
	await seconds(1.0)
	await close_and_open()
	var goods: Array = job.get("goods") if job else []
	check("a saved harpoon is still what they want to see, once", goods.size() == 1 and goods[0] is Trophy and job.get("step") == &"back" and how_many(&"trophies") == 1, job.call("words", player) if job else "no job")
	jobs.give_up()
	await seconds(0.3)
	for one: Trophy in get_tree().get_nodes_in_group(&"trophies"):
		one.free()


## It goes for whoever is in the water first, and either of the two can end it.
func two_of_you() -> void:
	two = world.come_in(PlayerInput.Kind.CONTROLLER, 1)
	await seconds(0.3)
	two.needs.process_mode = Node.PROCESS_MODE_DISABLED
	player.camera.make_current()
	await ready_to_draw(&"rags")
	await throw_it_in()
	two.go_home(Transform3D(Basis.IDENTITY, bait().global_position + Vector3(2.0, -1.0, 0.0)))
	two.mode = Player.Mode.SWIM
	var there := two.global_position
	var waited := 0.0
	while (beast() == null or beast().is_away()) and waited < 40.0:
		two.global_position = there
		two.velocity = Vector3.ZERO
		await seconds(0.25)
		waited += 0.25
	check("with two it comes just the same", beast() != null and not beast().is_away())
	if beast() == null:
		return
	var at_them := 0.0
	for i in 60 * 14:
		two.global_position = there
		two.velocity = Vector3.ZERO
		two.needs.health = 100.0
		await ticks(1)
		at_them += 1.0 / 60.0 if beast().target == two else 0.0
	check("it looks at the one in the water, not at the one on the raft", at_them > 9.0, "%.1f of 14 s" % at_them)
	beast().wounds = beast().grit - 1
	beast().set("_since_hit", 9.0)
	beast().hurt(two)
	check("the other one can have the last hit", beast().doing == &"worn")
	await seconds(0.5)
	beast().finish(two)
	await seconds(0.5)
	check("and the trophy goes to them", two.carrying is Trophy and job.get("step") == &"back", "%s" % [two.carrying])
	jobs.give_up()
	world.go_out()
	await seconds(0.3)
	for one: Trophy in get_tree().get_nodes_in_group(&"trophies"):
		one.free()
