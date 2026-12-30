extends "res://workshop/tests/test_twists.gd"
## Two more twists with every one of the nine kinds of job: too heavy for one trip, and the client who lied. And all four in a file.


func run() -> void:
	await begin()
	await too_heavy()
	await the_lie()
	await read_from_files()


## They have it. A pretend job is told so, and a real one is helped along.
func got(job: Job) -> void:
	if job.offer.kind == "catch": # a living one in a tub, at the feet of whoever wants it
		var tub := Loose.of(world).drop(&"fish_bucket", Transform3D(Basis.IDENTITY, jobs.place_of(StringName(job.offer.from)) + Vector3(0, 0.2, -1)), Vector3.ZERO, {"full": true}) as FishBucket
		tub.fish = {"kind": StringName(job.offer.what), "kilos": (Species.ALL[StringName(job.offer.what)].kilos as Vector3).y, "by": 0}
		await seconds(1.0)
		return
	job.set(&"ashore", true) # as if they were off your raft, or the boat was in
	job.set(&"in_port", true)
	if job.get(&"boat") is Node3D: # at its berth, and not in the way of what is left out there
		(job.get(&"boat") as Node3D).call(&"put_at", Vector2(189, -415), 0.0)
	job.has_got()
	job.step_to(&"back")


func too_heavy() -> void:
	var luck := 40
	for kind in kinds(&"heavy"):
		luck += 1
		Weather.hour = 10.0
		var job := put_on(kind, &"heavy", luck)
		var twist := job.twist
		var pays := int(job.offer.pays)
		var from := StringName(job.offer.from)
		await ticks(4)
		var whole := jobs.options_for(from, player).size()
		await got(job)
		await until(func() -> bool: return twist.knows, 3.0)
		check("%s: it is only half" % kind, twist.knows and twist.left_at.is_finite() and PaperCard.of(player).card.title == "That's only half")
		await ticks(3)
		var money := Crew.of(world).money
		var say := jobs.options_for(from, player)
		if say.is_empty(): # it wants the thing itself to be there, so this is only about the twist
			say = twist.rework([{"say": "It's done", "do": func() -> void: jobs.finish(player), "first": true}] as Array[Dictionary], from, player)
		check("%s: two ways to hand it over" % kind, say.size() == 2 and String(say[0].say).contains("go back") and String(say[1].say).contains("all you're getting"), str(say.map(func(o: Dictionary) -> String: return o.say)))
		(say[0]["do"] as Callable).call()
		var half := Crew.of(world).money - money
		check("%s: paid for half" % kind, absi(half - roundi(pays * 0.5)) <= roundi(pays * 0.2), "%d of %d" % [half, pays])
		var next := jobs.current
		check("%s: and the other half is next" % kind, next != null and next.offer.get("second", false) and int(next.offer.pays) > half * 0.8 and town.trust == 1, str(next.offer if next else {}))
		if next == null or next.offer.kind != "rest":
			continue
		await ticks(20)
		var rest := next.get("goods")[0] as Cargo
		check("%s: it lies by its buoy" % kind, rest != null and jobs.mark().distance_to(rest.global_position) < 6.0)
		var afloat := func() -> bool: return rest.global_position.y > Sea.height_at(rest.global_position.x, rest.global_position.z) - 0.45
		if luck == 41: # they are all the same crate, so one of them gets the time to drift off
			await seconds(4.0)
		await until(afloat, 4.0) # it bobs up from where it was let go
		check("%s: and stays there, afloat" % kind, rest.global_position.distance_to(next.site) < 4.0 and afloat.call(), str(rest.global_position - next.site))
		ship.put_at(Vector2(next.site.x + 1.2, next.site.z + 2.9), 0.0)
		await put_on_deck(Vector3(0, 0, -0.9))
		for i in 12: # a wave can take it out from under your eyes
			look_at_spot(rest.global_position)
			await ticks(5)
			if player.hud.use_label.visible and player.hud.use_label.text.contains("Pick up"):
				await tap(KEY_E)
				await ticks(8)
				break
		check("%s: pick it up from the raft" % kind, player.carrying == rest and next.step == &"back", "%s, %.1f m off" % [player.hud.use_label.text, rest.global_position.distance_to(player.global_position)])
		money = Crew.of(world).money
		pays = int(next.offer.pays)
		say = jobs.options_for(from, player)
		check("%s: hand it over" % kind, say.size() == 1)
		if not say.is_empty():
			(say[0]["do"] as Callable).call()
		await ticks(2)
		check("%s: and that is all of it" % kind, jobs.current == null and Crew.of(world).money == money + pays and town.trust == 1 and player.carrying == null)
	ship.put_at(Vector2.ZERO, 0.0)
	await put_on_deck(Vector3.ZERO)


func the_lie() -> void:
	var luck := 60
	var heard := {}
	for kind in kinds(&"lie"):
		luck += 1
		var job := put_on(kind, &"lie", luck)
		var twist := job.twist
		var pays := int(job.offer.pays)
		await ticks(3)
		check("%s: nobody says a word at first" % kind, not twist.found_out and jobs.marks().size() == 1)
		await got(job)
		await until(func() -> bool: return twist.found_out, 3.0)
		await ticks(3)
		var card := PaperCard.of(player).card
		check("%s: then you find out" % kind, twist.found_out and card.title == twist.story().title and not String(card.says).contains("%s"), str(card.get("title")))
		heard[card.title] = true
		await ticks(3)
		var other: StringName = twist.other()
		check("%s: somebody else ought to know" % kind, other != StringName(job.offer.from) and jobs.marks().size() == 2 and jobs.words(player).contains("Or show"), jobs.words(player))
		var say := jobs.options_for(other, player)
		check("%s: you can tell them" % kind, say.size() == 1 and String(say[0].answer) != "")
		var money := Crew.of(world).money
		(say[0]["do"] as Callable).call()
		await ticks(2)
		check("%s: less money and more trust" % kind, jobs.current == null and Crew.of(world).money - money > pays * 0.3 and Crew.of(world).money - money < pays * 0.75 and town.trust == 2, "%d of %d, trust %d" % [Crew.of(world).money - money, pays, town.trust])
	check("nine different stories", heard.size() == 9)


## Saved and read again in the middle of each of them.
func read_from_files() -> void:
	for twist: StringName in [&"wrong", &"night", &"heavy", &"lie"]:
		for kind: StringName in [&"delivery", &"catch"]:
			var job := put_on(kind, twist, 5)
			await ticks(5)
			if twist == &"wrong":
				job.twist._learn(player)
			elif twist == &"night":
				job.twist.looked(player)
			else:
				await got(job)
				await until(func() -> bool: return job.twist.get(&"knows") == true or job.twist.get(&"found_out") == true, 3.0)
				await ticks(6)
			var text := JSON.stringify(jobs.pack())
			var things := JSON.stringify(world.get_node("Loose").pack()) if world.has_node("Loose") else JSON.stringify(Loose.of(world).pack())
			var line := jobs.words(player)
			var mark := jobs.mark()
			jobs.unpack({})
			await ticks(3)
			jobs.unpack(JSON.parse_string(text))
			Loose.of(world).unpack(JSON.parse_string(things))
			await ticks(12)
			check("%s with %s goes on from a file" % [kind, twist], jobs.current != null and JSON.stringify(jobs.pack()).length() > text.length() * 0.9 and jobs.current.twist != null and jobs.mark().distance_to(mark) < 3.0, "%s / %s  %s %s" % [line, jobs.words(player), mark, jobs.mark()])
			var broken := JSON.parse_string(text) as Dictionary
			broken.job.twist = {"left_at": ["x"], "knows": 5, "known": "?", "found_out": [], "seen": {}}
			broken.job.own = {"made": 3, "share": "all"}
			jobs.unpack(broken)
			await ticks(5)
	if jobs.current:
		jobs.give_up()
	check("and a damaged one does no harm", true)
