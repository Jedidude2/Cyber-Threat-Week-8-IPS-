extends "res://workshop/tests/test_site_jobs.gd"
## The same three jobs with two of you, stopped half way and carried on, and with each of the eight twists.
## ./test.sh site_twists                     all of it, each twist with one sort of each job
## TWIST=cargo ALL=1 ./test.sh site_twists   one twist with every sort of each job


func parts() -> Array[String]:
	return ["together", "half", "twists"]


# ---------------------------------------------------------------- every sort with every twist, the work itself done by hand

const SORTS := {&"salvage": [&"box", &"motor", &"crate"], &"repair": [&"pump", &"mast", &"buoy"], &"survey": [&"arch", &"light", &"pump", &"vanishing", &"plane"]}


func _twists() -> void:
	var scripts := {&"salvage": SalvageJob, &"repair": Repair, &"survey": Survey}
	var only := OS.get_environment("TWIST")
	var all := OS.get_environment("ALL") != ""
	var turn := 0
	for twist: StringName in Jobs.TWISTS:
		if twist == &"":
			continue
		turn += 1
		if only != "" and String(twist) != only:
			continue
		var there := jobs.script_for("twist", twist)
		if there == null:
			print("  %s isn't there yet" % twist)
			continue
		for kind: StringName in SORTS:
			if not there.fits(kind):
				print("  %s doesn't go with %s" % [twist, kind])
				continue
			var some: Array = SORTS[kind]
			for sort: StringName in (some if all else [some[turn % some.size()]]): # every twist with every job, and each time another sort of it
				await _with_twist(kind, scripts[kind], sort, twist)


func _with_twist(kind: StringName, script: GDScript, sort: StringName, twist: StringName) -> void:
	var called := "%s of the %s, %s" % [kind, sort, twist]
	Weather.hour = 11.0
	player.hand_over()
	await raft(3, 3)
	sites.mast_up = false
	var job := _take(kind, script, sort, twist)
	await ticks(4)
	var beside := Landing.beside(StringName(job.offer.where)).origin if job.offer.where is String else job.site + Vector3(6, 0, 6)
	ship.put_at(Vector2(beside.x, beside.z), 0.0)
	await ticks(3)
	await put_on_deck(Vector3(0, 0.3, 0))
	check("%s: words and a mark on the way" % called, jobs.words(player) != "" and jobs.mark().is_finite(), jobs.words(player).replace("\n", " / "))
	if twist == &"night":
		check("%s: not by day" % called, job.call("_may_start", player) != "", jobs.words(player).replace("\n", " / "))
		Weather.hour = 22.0
		await ticks(3)
		check("%s: but after dark" % called, job.call("_may_start", player) == "")
	job.is_there = true
	await seconds(0.3)
	await _do_half(job, kind, sort)
	job = await _through_a_file()
	check("%s: still on after a pause in a file" % called, job != null and job.offer.kind == String(kind) and job.twist != null)
	if job == null:
		return
	await _do_the_rest(job, kind, sort)
	await seconds(3.0)
	check("%s: and then back" % called, jobs.current == job and job.step == &"back", "%s, %s" % [job.step if is_instance_valid(job) else &"gone", jobs.words(player).replace("\n", " / ")])
	var before: int = Crew.of(world).money
	var says: Array[Dictionary] = []
	if jobs.current:
		says = jobs.options_for(StringName(job.offer.from), player)
	if not says.is_empty():
		(says[0].do as Callable).call()
	await ticks(3)
	check("%s: paid" % called, Crew.of(world).money > before, "%d coins" % (Crew.of(world).money - before))
	if jobs.current:
		jobs.give_up()
	await ticks(2)


## Everything that lies about and the job itself go into a file and come out again, the way they do when you stop for the day.
func _through_a_file() -> Job:
	var loose := Loose.of(world)
	var things: Dictionary = JSON.parse_string(JSON.stringify(loose.pack()))
	var d: Dictionary = JSON.parse_string(JSON.stringify(jobs.pack()))
	jobs.unpack({})
	loose.unpack(things)
	await ticks(2)
	jobs.unpack(d)
	await seconds(0.5)
	return jobs.current


func _do_half(job: Job, kind: StringName, sort: StringName) -> void:
	match kind:
		&"salvage":
			if sort == &"box":
				job.call("_on_strap", player, 1)
			elif sort == &"crate":
				job.call("_on_heave", player, 3)
		&"repair": job.call("_stage_done")
	await ticks(4)


func _do_the_rest(job: Job, kind: StringName, sort: StringName) -> void:
	match kind:
		&"salvage":
			if sort == &"box":
				job.call("_on_strap", player, 3)
			var it := (job.get("goods") as Array)[0] as Carried
			if it is SalvageMotor:
				it.global_position = ship.to_global(Vector3(0.8, 0.9, 0.8))
				it.settle_on(ship)
			else:
				player.take_up(it)
			await seconds(0.3)
			check("the job knows that they have it", job.has_it)
			var at := job.call("drop_off") as Vector3
			if it is SalvageMotor:
				ship.put_at(Vector2(at.x + 7.0, at.z + 15.0), 0.0)
			else:
				player.hand_over()
				it.let_go(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.6), Vector3.ZERO)
			await seconds(1.5)
		&"survey":
			var block := (job.get("goods") as Array)[0] as SketchBlock
			block.drawn = 1.0
			block.drawn_up.emit(player)
		&"repair":
			if sort == &"buoy" and job.get("at") == 0:
				(job.get("buoy") as BellBuoy).make_fast(ship)
				job.call("_stage_done")
			while job.step != &"back":
				job.call("_stage_done")
				await ticks(2)
	await ticks(3)


# ---------------------------------------------------------------- two of you, the second with a controller

func _look(who: Player, spot: Vector3) -> void:
	var d := spot - who.camera.global_position
	who.yaw = atan2(-d.x, -d.z) - (who.ship.global_rotation.y if who.ship else 0.0)
	who.pitch = atan2(d.y, Vector2(d.x, d.z).length())


func _press_x() -> void:
	button(JOY_BUTTON_X, true, 1)
	await ticks(3)
	button(JOY_BUTTON_X, false, 1)
	await ticks(4)


func _together() -> void:
	var two := world.come_in(PlayerInput.Kind.CONTROLLER, 1)
	two.needs.process_mode = Node.PROCESS_MODE_DISABLED
	await ticks(10)
	var job := _take(&"repair", Repair, &"pump")
	var deck := sites.spot(&"pump", "PumpWork").origin
	await _stand(deck, sites.spot(&"pump", "Valve1").origin)
	await seconds(0.4)
	# one valve each at the same time, and the third together
	var bands: Array[int] = job.get("bands")
	var valves: Array = job.get("spots")
	for n in 3:
		var w: WorkSpot = valves[bands.find(n + 1)]
		var out := Vector3(w.global_basis.z.x, 0, w.global_basis.z.z).normalized()
		var side := Vector3(out.z, 0, -out.x)
		two.go_home(Transform3D(Basis.IDENTITY, Vector3(w.global_position.x, deck.y, w.global_position.z) + out * 0.8 + side * 0.45 + Vector3.UP * 0.08))
		await _stand(Vector3(w.global_position.x, deck.y, w.global_position.z) + out * 0.7 - side * 0.35, w.global_position)
		_look(two, w.global_position)
		await ticks(6)
		var began := Time.get_ticks_msec()
		var steps := 0
		var alone := w.seconds
		key(KEY_E, true)
		button(JOY_BUTTON_X, true, 1)
		while is_instance_valid(w) and w.is_open and steps < 400: # the last one takes them all away
			look_at_spot(w.global_position)
			_look(two, w.global_position)
			await ticks(1)
			steps += 1
		key(KEY_E, false)
		button(JOY_BUTTON_X, false, 1)
		await ticks(4)
		check("together a valve is shut sooner than alone", steps < 75, "%.2f s instead of %.2f, %d ms" % [steps / 60.0, alone, Time.get_ticks_msec() - began])
	var b: Bolting = job.get("bolting")
	var out := Vector3(b.global_basis.z.x, 0, b.global_basis.z.z).normalized()
	var side := Vector3(out.z, 0, -out.x)
	two.go_home(Transform3D(Basis.IDENTITY, Vector3(b.global_position.x, deck.y, b.global_position.z) + out * 0.85 + side * 0.5 + Vector3.UP * 0.08))
	await _stand(Vector3(b.global_position.x, deck.y, b.global_position.z) + out * 0.8 - side * 0.35, b.global_position)
	_look(two, b.global_position)
	await ticks(6)
	await tap(KEY_E)
	await ticks(6)
	await _press_x()
	check("one has the spanner and the other holds the part", b.holder == player and b.mate == two, "%s %s" % [b.holder, b.mate])
	check("and it is in line at once", b.in_line)
	var sagged := false
	for i in 900:
		mouse(MOUSE_BUTTON_LEFT, not b.sweet)
		await ticks(1)
		sagged = sagged or (b.holder != null and not b.in_line)
		if job.get("trouble") == 1:
			break
	mouse(MOUSE_BUTTON_LEFT, false)
	check("held by a friend it never sags", not sagged and b.all() >= 3, "%d good pulls" % b.all())
	# the pipe bursts: one clamps it while the other stays at the joint
	var fix: WorkSpot = job.get("_fix")
	check("the pipe bursts all the same", fix != null)
	if fix:
		var from := Vector3(fix.global_basis.z.x, 0, fix.global_basis.z.z).normalized()
		two.go_home(Transform3D(Basis.IDENTITY, Vector3(fix.global_position.x, deck.y, fix.global_position.z) + from * 0.8 + Vector3.UP * 0.08))
		await ticks(12)
		for i in 500:
			_look(two, fix.global_position if is_instance_valid(fix) else b.global_position)
			button(JOY_BUTTON_X, i % 200 > 6, 1)
			await ticks(1)
			if job.get("trouble") == 2:
				break
		button(JOY_BUTTON_X, false, 1)
		check("the friend clamps it", job.get("trouble") == 2)
	# now the other way round: the friend pulls, with the trigger
	two.go_home(Transform3D(Basis.IDENTITY, Vector3(b.global_position.x, deck.y, b.global_position.z) + out * 0.85 + side * 0.5 + Vector3.UP * 0.08))
	player.let_go()
	await ticks(12)
	_look(two, b.global_position)
	await ticks(6)
	await _press_x()
	await ticks(4)
	check("the friend can take the spanner", b.holder == two, str(b.holder))
	look_at_spot(b.global_position)
	await ticks(4)
	await tap(KEY_E)
	await ticks(6)
	check("while you hold it", b.mate == player, str(b.mate))
	for i in 1500:
		trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0 if b.sweet else 1.0, 1)
		await ticks(1)
		if b.is_done():
			break
	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0, 1)
	check("both bolts are in", b.is_done(), str(b.turned))
	check("and both have their hands free", player.holding_on == null and two.holding_on == null)
	jobs.give_up()
	# a drawing by the one with the controller
	job = _take(&"survey", Survey, &"pump")
	await seconds(0.6)
	var block := (job.get("goods") as Array)[0] as SketchBlock
	await raft(3, 3)
	var at := sites.place(&"pump").to_global(Vector3(18, 0, 26))
	ship.put_at(Vector2(at.x, at.z), 0.0)
	await ticks(4)
	await put_on_deck(Vector3(-1.0, 0.3, 0))
	two.go_home(Transform3D(Basis.IDENTITY, ship.to_global(Vector3(1.0, 0.35, 0))))
	await seconds(0.5)
	two.take_up(block)
	await ticks(4)
	var middle := Vector3.ZERO
	for m in block.marks:
		middle += (m.at as Callable).call() / 3.0
	_look(two, middle)
	trigger(JOY_AXIS_TRIGGER_LEFT, 1.0, 1)
	await seconds(0.8)
	check("on half a screen the marks are in the frame as well", block.up > 0.9 and block.trouble == "", block.trouble + str(block.spots))
	trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0, 1)
	for i in 34:
		_look(two, middle)
		await seconds(SketchBlock.TAKES / 30.0)
	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0, 1)
	trigger(JOY_AXIS_TRIGGER_LEFT, 0.0, 1)
	check("and the friend can draw it", block.drawn >= 1.0 and job.step == &"back", "%.2f %s" % [block.drawn, block.trouble])
	jobs.give_up()
	world.go_out()
	await ticks(4)


# ---------------------------------------------------------------- stopping half way

func _half() -> void:
	# the pump: two valves shut, then a bolt and a half
	var job := _take(&"repair", Repair, &"pump")
	job.is_there = true
	await seconds(0.3)
	var bands: Array[int] = job.get("bands")
	job.call("_on_valve", player, bands.find(1))
	job.call("_on_valve", player, bands.find(2))
	job = await _through_a_file()
	check("two valves are still shut", (job.get("shut") as Array).size() == 2 and job.get("at") == 0, str(job.get("shut")))
	job.call("_on_valve", player, bands.find(3))
	await ticks(3)
	var b: Bolting = job.get("bolting")
	b.turned = PackedFloat32Array([1.0, 0.5])
	job.set("trouble", 1)
	job.call("_trouble_starts", false)
	job = await _through_a_file()
	b = job.get("bolting")
	check("the bolts are as far in as they were", job.get("at") == 1 and b != null and absf(b.turned[0] - 1.0) < 0.01 and absf(b.turned[1] - 0.5) < 0.01, str(b.turned) if b else "no joint")
	check("and the pipe still sprays", job.get("trouble") == 1 and job.get("_fix") != null)
	# the mast: up, bolted, one wire joined
	job = _take(&"repair", Repair, &"mast")
	job.is_there = true
	await seconds(0.3)
	job.call("_stage_done")
	job.call("_stage_done")
	await ticks(3)
	var wires: Wires = job.get("wires")
	wires.joined[1] = true
	job = await _through_a_file()
	wires = job.get("wires")
	check("the mast still stands and one wire is joined", job.get("at") == 2 and wires != null and wires.joined[1] and not wires.joined[0] and (sites.place(&"light") as SiteLight).hang < 0.05, "%s" % [wires.joined if wires else []])
	# the box: two straps undone
	job = _take(&"salvage", SalvageJob, &"box")
	job.is_there = true
	await seconds(0.3)
	job.call("_on_strap", player, 2)
	(job.get("_work") as WorkSpot).done = 2
	job = await _through_a_file()
	check("two straps are off and one holds", job.get("_steps") == 2 and (job.get("_work") as WorkSpot).done == 2 and not job.get("freed") and ((job.get("goods") as Array)[0] as LostGood).tied)
	# the drawing: half done
	job = _take(&"survey", Survey, &"light")
	await seconds(0.6)
	((job.get("goods") as Array)[0] as SketchBlock).drawn = 0.5
	job = await _through_a_file()
	var block := (job.get("goods") as Array)[0] as SketchBlock if not (job.get("goods") as Array).is_empty() else null
	check("half a drawing is still on the paper", block != null and absf(block.drawn - 0.5) < 0.02 and block.marks.size() == 3)
	jobs.give_up()
	await ticks(3)
	check("and a job that is let go leaves nothing behind", SketchBlock.for_note(world, int(job.offer.id) if is_instance_valid(job) else 1) == null)
