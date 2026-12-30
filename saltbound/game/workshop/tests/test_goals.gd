extends "res://workshop/tests/test_kit.gd"
## The goals that lead from the first sail to Container Town, its board, its bridge and back.

const Stand := preload("res://workshop/tests/stand_in_town.gd")


func run() -> void:
	var g := player.goals
	var town := Town.of(player)
	var from := Goals.LIST.find(&"voyage")
	check("the town comes right after the sail", from > 0 and Goals.LIST[from - 1] == &"sail")
	for i in Goals.LIST.size():
		if i < from or Goals.LIST[i] in [&"ashore", &"sleep", &"tank", &"pond", &"find", &"cabinet", &"raft_25"]:
			g._done[Goals.LIST[i]] = true
	if not world.get_tree().has_group(&"town_place"):
		world.add_child(Stand.new())
	await seconds(3.0) # the tick of the one before
	check("the first thing is to sail there, and it says which way", g.which == &"voyage" and g.how.contains(" m off"), "%s / %s" % [g.now, g.how])
	check("nobody has been there yet", not town.seen)
	var at: Vector2 = Places.ALL[&"town"].at
	ship.put_at(at + Vector2(0, 40), 0.0)
	await put_on_deck(Vector3(0, 0, 0))
	await seconds(3.5)
	check("being there is enough", town.seen and g.is_done(&"voyage"))
	check("then a job off the board", g.which == &"first_job" and g.how.contains("board"), "%s / %s" % [g.now, g.how])
	town.did_a_job(&"catch")
	await seconds(3.0)
	check("then one more", g.which == &"bridge" and g.how.begins_with("1 of 2"), "%s / %s" % [g.now, g.how])
	town.did_a_job(&"tow")
	await seconds(3.0)
	check("and the bridge is open", town.bridge_is_open() and g.is_done(&"bridge"))
	if world.get_tree().has_group(&"supply_run"):
		check("then up to the harbour master", g.which == &"supply" and g.now.contains("Marrow"), "%s / %s" % [g.now, g.how])
		town.give_berth()
		await seconds(3.0)
	check("and every kind of job after that", g.which == &"all_jobs" and g.how.begins_with("2 of 9"), "%s / %s" % [g.now, g.how])
	ship.put_at(Vector2(0, 0), 0.0)
	await put_on_deck(Vector3(0, 0, 0))
	await seconds(1.0)
	check("from home it says which way the town is", g.how.contains("Container Town is") and g.how.contains(" m off"), g.how)
	for kind: StringName in Town.GROWS:
		town.did_a_job(kind)
	await seconds(3.0)
	check("all nine done", g.is_done(&"all_jobs"))
