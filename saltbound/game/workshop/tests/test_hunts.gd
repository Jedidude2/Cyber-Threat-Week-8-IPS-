extends "res://workshop/tests/hunter.gd"
## The hunt: each of the three animals from the note to the pay, what they leave behind, what draws them out, and the fight.


func run() -> void:
	jobs = Jobs.of(world)
	count_harm()
	await raft(5, 5)
	for what: StringName in [&"rags", &"carpenter", &"lamplighter"]:
		if not OS.has_environment("ONLY") or String(what) in OS.get_environment("ONLY").split(","):
			await start_to_end(what)


func start_to_end(what: StringName) -> void:
	log_moves = OS.has_environment("LOG")
	harmed = 0.0
	bites = 0
	take_note(what)
	var d: Dictionary = job.get("BEASTS")[what]
	print(" ", d.name)
	var site: Vector3 = job.get("site")
	Weather.hour = 12.0
	ship.put_at(Vector2(site.x + 34.0, site.z), 0.0)
	await put_on_deck(Vector3.ZERO)
	await seconds(0.5)
	check("being near is enough to start looking", job.get("step") == &"work" and job.get("part") == &"tracks", job.call("words", player))
	check("there are three signs", get_tree().get_nodes_in_group(&"hunt_signs").size() == 3)
	await read_the_signs()
	check("three things looked at are enough", int(job.call("clues")) == 3 or job.get("part") == &"draw", "%s" % [job.get("read")])
	check("and then you know when, where and how", String(job.call("words", player)).contains("Wait for"), job.call("words", player))
	Weather.hour = 20.0 if what != &"carpenter" else 17.0
	await throw_it_in()
	check("the bait is in the water", bait() != null and bait().is_out(), job.call("words", player))
	var waited := 0.0
	while (beast() == null or beast().is_away()) and waited < 40.0:
		await seconds(0.5)
		waited += 0.5
	check("it comes for the bait", beast() != null and not beast().is_away(), "after %.0f s" % waited)
	if beast() == null:
		return
	var began := Time.get_ticks_msec()
	var won := await fight(240.0)
	check("it can be beaten from the raft", won, "%d bites, %.0f health, %.1f s of computer time" % [bites, harmed, (Time.get_ticks_msec() - began) / 1000.0])
	if not won:
		return
	await seconds(1.0)
	if log_moves:
		var t0: Array = job.get("goods")
		print("    ", t0, " carrying ", player.carrying, " mode ", player.mode, " me ", on_deck(), " it ", ship.to_local((t0[0] as Node3D).global_position) if t0.size() else Vector3.INF)
	check("and you have something to show for it", (job.get("goods") as Array).size() == 1 and job.get("step") == &"back", job.call("words", player)) # in their hands, unless they went over the side with it
	await put_on_deck(Vector3(1.5, 0, 1.5))
	if player.carrying == null: # it fell in the water when they were put back on the deck
		for t: Trophy in get_tree().get_nodes_in_group(&"trophies"):
			player.take_up(t)
	await click(MOUSE_BUTTON_RIGHT)
	await seconds(1.6)
	check("it can lie on the raft", (job.get("goods")[0] as Carried).aboard == ship, job.call("words", player))
	var money := Crew.of(world).money
	var pays := int(job.get("offer").pays)
	var said: Array = job.call("options_for", StringName(job.get("offer").from), player)
	check("the one who asked for it has something to say", said.size() == 1)
	var at := jobs.place_of(StringName(job.get("offer").from))
	ship.put_at(Vector2(at.x, at.z + 40.0), 0.0)
	await put_on_deck(Vector3.ZERO)
	said = job.call("options_for", StringName(job.get("offer").from), player)
	if said.size() == 1:
		(said[0].do as Callable).call()
	check("and pays", jobs.current == null and Crew.of(world).money - money >= int(pays * 0.8), "%d of %d" % [Crew.of(world).money - money, pays])
	for t: Trophy in get_tree().get_nodes_in_group(&"trophies"):
		check("the trophy is yours to keep", t.wanted_by == 0)
		t.free()
	await seconds(0.3)
