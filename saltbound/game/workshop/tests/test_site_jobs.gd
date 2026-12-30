extends "res://workshop/tests/test_kit.gd"
## The three jobs out at the new places, played with real keys: repair, salvage and survey.
## ./test.sh site_jobs               all of it
## PART=pump ./test.sh site_jobs     only the parts whose names are in there

const TownStandIn := preload("res://workshop/tests/stand_in_town.gd")
const Repair := preload("res://scripts/job_repair.gd")
const SalvageJob := preload("res://scripts/job_salvage.gd")
const Survey := preload("res://scripts/job_survey.gd")

var jobs: Jobs
var sites: Sites


func _init() -> void:
	peaceful = true


func run() -> void:
	Weather.held = true
	Weather.hour = 10.0
	jobs = Jobs.of(world)
	sites = Sites.of(world)
	jobs.dealt_on = 1000 # no new notes while this runs
	var only := OS.get_environment("PART")
	for part in parts():
		if only == "" or only.contains(part):
			await call("_" + part)
	let_go()


func parts() -> Array[String]:
	return ["pump", "mast", "buoy", "gull", "plane", "skiff", "container", "survey"]


# ---------------------------------------------------------------- helpers

func _luck() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	return r


func _take(kind: StringName, script: GDScript, sort: StringName, twist := &"", luck_seed := 7) -> Job:
	if jobs.current:
		jobs.give_up()
	var d := jobs.make(kind, twist, luck_seed)
	script.describe(d, sort, _luck())
	if twist != &"":
		d.erase("told")
		jobs.script_for("twist", twist).change_offer(d, _luck(), jobs)
	jobs._put_on(d)
	return jobs.current


## Stands somewhere ashore, looking at a point.
func _stand(at: Vector3, look: Vector3) -> void:
	let_go()
	player.go_home(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.08))
	await ticks(12)
	look_at_spot(look)
	await ticks(6)


## Holds E on a spot until it is finished, looking at it all the while.
func _hold_on(w: WorkSpot, most := 14.0) -> void:
	var left := most
	look_at_spot(w.global_position)
	await ticks(4)
	if player.get("_target") != w or w.prompt(player) != w.says:
		print("    not looking at it: ", player.get("_target"), "  hits ", player.use_ray.get_collider(), " far ", player.camera.global_position.distance_to(w.global_position), " aboard ", player.ship, " mode ", player.mode, " says ", w.prompt(player))
	while is_instance_valid(w) and w.is_open and w.done < w.goes and left > 0.0:
		look_at_spot(w.global_position)
		if not w.busy.has(player):
			key(KEY_E, false)
			await ticks(4)
			key(KEY_E, true)
		await ticks(6)
		left -= 0.1
	key(KEY_E, false)
	await ticks(3)


func _spot_in_front(w: Node3D, out: float, drop: float) -> Vector3:
	return w.global_position + Vector3(w.global_basis.z.x, 0, w.global_basis.z.z).normalized() * out + Vector3.DOWN * drop


## Lines the part up with the eyes and turns both bolts with the mouse button.
func _bolt(b: Bolting, most := 60.0, until_trouble: Job = null) -> void:
	var left := most
	await tap(KEY_E)
	await ticks(6)
	if player.holding_on != b:
		print("    can't take hold: looking at ", player.get("_target"), "  hits ", player.use_ray.get_collider(), " far ", player.camera.global_position.distance_to(b.global_position), " usable ", b.usable(player), " says ", b.prompt(player), " mode ", player.mode, " carrying ", player.carrying)
	check("the spanner is in hand", player.holding_on == b, str(player.holding_on))
	while is_instance_valid(b) and not b.is_done() and left > 0.0:
		if until_trouble and until_trouble.get("trouble") == 1:
			break
		if player.holding_on != b:
			break
		if not b.in_line:
			mouse(MOUSE_BUTTON_LEFT, false)
			player.yaw += clampf(b.off.x / Bolting.FOLLOWS, -0.03, 0.03) # turning to the left moves it to the left
			player.pitch -= clampf(b.off.y / Bolting.FOLLOWS, -0.03, 0.03)
		elif b.sweet:
			mouse(MOUSE_BUTTON_LEFT, false)
		else:
			mouse(MOUSE_BUTTON_LEFT, true)
		await ticks(1)
		left -= 1.0 / 60.0
	mouse(MOUSE_BUTTON_LEFT, false)
	await ticks(3)


# ---------------------------------------------------------------- repair

func _pump() -> void:
	var job := _take(&"repair", Repair, &"pump")
	var deck := sites.spot(&"pump", "PumpWork").origin
	await _stand(deck, sites.spot(&"pump", "Valve1").origin)
	await seconds(0.4)
	check("you can stand on the deck of the platform", player.is_on_floor() and player.global_position.y > 4.4, str(player.global_position))
	check("the job knows you are there", job.step == &"work", String(job.step))
	var bands: Array[int] = job.get("bands")
	var wrong := bands.find(2)
	await _hold_on((job.get("spots") as Array)[wrong])
	check("the wrong valve shuts nothing", (job.get("shut") as Array).is_empty())
	for n in 3:
		var which := bands.find(n + 1)
		var w: WorkSpot = (job.get("spots") as Array)[which]
		await _stand(Vector3(w.global_position.x, deck.y, w.global_position.z) + Vector3(w.global_basis.z.x, 0, w.global_basis.z.z) * 0.7, w.global_position)
		await _hold_on(w)
	check("one, two, three and all the valves are shut", job.get("at") == 1, str(job.get("shut")))
	var b: Bolting = job.get("bolting")
	await _stand(Vector3(b.global_position.x, deck.y, b.global_position.z) + Vector3(b.global_basis.z.x, 0, b.global_basis.z.z) * 0.8, b.global_position)
	await _bolt(b, 40.0, job)
	check("half way through the pipe bursts", job.get("trouble") == 1 and player.holding_on == null)
	var fix: WorkSpot = job.get("_fix")
	await _stand(Vector3(fix.global_position.x, deck.y, fix.global_position.z) + Vector3(fix.global_basis.z.x, 0, fix.global_basis.z.z) * 0.8, fix.global_position)
	await _hold_on(fix)
	check("a clamp stops it", job.get("trouble") == 2)
	await _stand(Vector3(b.global_position.x, deck.y, b.global_position.z) + Vector3(b.global_basis.z.x, 0, b.global_basis.z.z) * 0.8, b.global_position)
	await _bolt(b)
	check("both bolts are in", b.is_done() and job.get("at") == 2, str(b.turned))
	var pump := sites.mark(&"pump", "PumpUse")
	await _stand(sites.spot(&"pump", "Pump").origin * Vector3(1, 0, 1) + Vector3(0, deck.y, 0) + pump.global_basis.x * 0.9, pump.global_position)
	for i in 8:
		look_at_spot(pump.global_position)
		await tap(KEY_E)
		await seconds(0.45)
	check("the pump gives water and the work is done", job.step == &"back", String(job.step))
	await _be_paid(job)


func _be_paid(job: Job) -> void:
	var before: int = Crew.of(world).money
	var from := StringName(job.offer.from)
	check("the mark is on whoever pays", job.mark().distance_to(jobs.place_of(from)) < 1.0)
	var says := job.options_for(from, player)
	check("there is something to say to them", not says.is_empty())
	if not says.is_empty():
		(says[0].do as Callable).call()
	await ticks(3)
	check("and they pay", jobs.current == null and Crew.of(world).money > before, "%d coins" % (Crew.of(world).money - before))


func _mast() -> void:
	var job := _take(&"repair", Repair, &"mast")
	var light := sites.place(&"light") as SiteLight
	var w: WorkSpot = (job.get("spots") as Array)[0]
	var pier := sites.spot(&"light", "Pier").origin
	await _stand(pier.lerp(Vector3(w.global_position.x, pier.y, w.global_position.z), 0.35), w.global_position)
	await seconds(0.4)
	check("you can stand on the pier", player.is_on_floor() and player.global_position.y > 0.3 and player.global_position.y < 0.9, str(player.global_position.y))
	await _hold_on(w)
	check("the winch pulls the mast up", job.get("at") == 1 and light.hang < 0.2, "%.2f" % light.hang)
	var b: Bolting = job.get("bolting")
	var out := Vector3(b.global_basis.z.x, 0, b.global_basis.z.z).normalized()
	await _stand(Vector3(b.global_position.x, pier.y, b.global_position.z) + out * 0.8, b.global_position)
	await _bolt(b, 40.0, job)
	check("the mast swings loose", job.get("trouble") == 1)
	var fix: WorkSpot = job.get("_fix")
	await _stand(pier.lerp(Vector3(fix.global_position.x, pier.y, fix.global_position.z), 0.35), fix.global_position)
	await _hold_on(fix)
	check("and the winch catches it", job.get("trouble") == 2)
	await _stand(Vector3(b.global_position.x, pier.y, b.global_position.z) + out * 0.8, b.global_position)
	await _bolt(b)
	check("its foot is bolted down", job.get("at") == 2, str(b.turned))
	await _join(job)
	check("the mast stands for good", sites.mast_up and job.step == &"back", String(job.step))
	await _be_paid(job)


func _join(job: Job) -> void:
	var wires: Wires = job.get("wires")
	var out := Vector3(wires.global_basis.z.x, 0, wires.global_basis.z.z).normalized()
	if player.ship == null:
		await _stand(Vector3(wires.global_position.x, player.global_position.y - 0.05, wires.global_position.z) + out * 0.75, wires.global_position)
	for i in 3:
		for side: String in ["L", "R"]:
			var end := wires.get_node("%s%d" % [side, i + 1]) as Node3D
			look_at_spot(end.global_position)
			await ticks(4)
			look_at_spot(end.global_position)
			await ticks(2)
			if player.get("_target") != end:
				print("    not looking at the wire: ", player.get("_target"), "  hits ", player.use_ray.get_collider(), " far ", player.camera.global_position.distance_to(end.global_position))
			await tap(KEY_E)
			await ticks(4)
	check("three wires joined", wires.is_done(), str(wires.joined))


func _buoy() -> void:
	var job := _take(&"repair", Repair, &"buoy")
	var buoy: BellBuoy = job.get("buoy")
	check("the buoy has gone quiet", buoy.silent)
	await raft(3, 3)
	ship.put_at(Vector2(buoy.global_position.x + 5.0, buoy.global_position.z), 0.0)
	await ticks(4)
	await put_on_deck(Vector3(-1.2, 0.3, 0))
	await seconds(1.0)
	var w: WorkSpot = (job.get("spots") as Array)[0]
	await _hold_on(w)
	check("it is fast to the raft", buoy.held == ship, "%s %s %s %s" % [buoy.held, job.get("at"), is_instance_valid(w), w.how_far if is_instance_valid(w) else 0.0])
	await seconds(3.0)
	var b: Bolting = job.get("bolting")
	var on := ship.to_local(b.global_position)
	var edge := ship.to_local(buoy.global_position) * Vector3(1, 0, 1)
	edge = edge.normalized() * (edge.length() - 1.95)
	await put_on_deck(Vector3(edge.x, 0.3, edge.z))
	look_at_spot(b.global_position)
	await ticks(6)
	check("the work is within reach of the deck", player.camera.global_position.distance_to(b.global_position) < 2.4, "%.2f m, %s" % [player.camera.global_position.distance_to(b.global_position), on])
	await _bolt(b, 60.0, job)
	check("water comes in", job.get("trouble") == 1)
	var fix: WorkSpot = job.get("_fix")
	look_at_spot(fix.global_position)
	await ticks(4)
	await _hold_on(fix)
	check("a plug stops it", job.get("trouble") == 2)
	look_at_spot(b.global_position)
	await ticks(6)
	await _bolt(b, 90.0)
	check("the bell is back on", job.get("at") == 2, str(b.turned))
	await _join(job)
	check("it rings again", not buoy.silent and job.step == &"back", String(job.step))
	await _be_paid(job)


## With some notes it isn't the pipe or the stay that goes wrong, but a gull that takes a bolt.
func _gull() -> void:
	for sort: StringName in [&"pump", &"mast"]:
		var job := _take(&"repair", Repair, sort, &"", 9)
		job.is_there = true
		await seconds(0.3)
		job.call("_stage_done")
		await ticks(3)
		var b: Bolting = job.get("bolting")
		var floor_at := sites.spot(&"pump", "PumpWork").origin.y if sort == &"pump" else sites.spot(&"light", "Pier").origin.y
		var out := Vector3(b.global_basis.z.x, 0, b.global_basis.z.z).normalized()
		await _stand(Vector3(b.global_position.x, floor_at, b.global_position.z) + out * 0.8, b.global_position)
		await _bolt(b, 40.0, job)
		var thief: BoltThief = job.get("_thief")
		check("%s: a gull comes for the bolt" % sort, thief != null and job.get("trouble") == 1 and player.holding_on == null)
		if thief == null:
			continue
		for i in 90:
			await seconds(0.1)
			if thief.doing == BoltThief.Doing.SITS:
				break
		check("%s: and sits down with it" % sort, thief.doing == BoltThief.Doing.SITS and thief.at.distance_to(thief.perch) < 0.1, jobs.words(player).replace("\n", " / "))
		var lies := thief.below
		var middle := sites.spot(&"pump", "PumpWork").origin if sort == &"pump" else sites.spot(&"light", "Lens").origin
		await _stand(lies.move_toward(Vector3(middle.x, lies.y, middle.z), 0.7), lies)
		await seconds(1.6)
		check("%s: it drops it when you come close" % sort, job.get("_fix") != null, "%s" % thief.doing)
		if job.get("_fix") != null:
			check("%s: you can stand there" % sort, player.is_on_floor() and player.global_position.distance_to(lies) < 1.6, str(player.global_position - lies))
			await _hold_on(job.get("_fix"))
		check("%s: and you have the bolt again" % sort, job.get("trouble") == 2)
	jobs.give_up()


# ---------------------------------------------------------------- salvage

func _swim_to(at: Vector3, look: Vector3) -> void:
	let_go()
	player.go_home(Transform3D(Basis.IDENTITY, at))
	await ticks(20)
	look_at_spot(look)
	await ticks(4)


func _plane() -> void:
	var job := _take(&"salvage", SalvageJob, &"box")
	await seconds(1.0)
	var w: WorkSpot = job.get("_work")
	await _swim_to(sites.spot(&"plane", "Aisle2").origin, w.global_position)
	check("you can swim in the cockpit", player.mode == Player.Mode.SWIM and player.eyes_under, str(player.global_position))
	var box := (job.get("goods") as Array)[0] as LostGood
	check("the box is strapped down", box.tied and not box.usable(player))
	await _hold_on(w)
	check("three straps, and it is loose", job.get("freed") and not box.tied)
	look_at_spot(box.global_position)
	await ticks(4)
	await tap(KEY_E)
	await ticks(6)
	check("you have it", player.carrying == box, str(player.carrying))
	check("the job has heard", job.has_it)
	await _to_the_dock(box, job)


func _to_the_dock(it: Carried, job: Job) -> void:
	var at := job.call("drop_off") as Vector3
	player.go_home(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.1, 1.0)))
	await seconds(0.5)
	if player.carrying != it:
		it.let_go(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.6), Vector3.ZERO)
	else:
		mouse(MOUSE_BUTTON_RIGHT, true)
		await ticks(4)
		mouse(MOUSE_BUTTON_RIGHT, false)
	await seconds(1.5)
	check("the dock hands take it", job.step == &"back", String(job.step))
	await _be_paid(job)


func _skiff() -> void:
	var job := _take(&"salvage", SalvageJob, &"motor")
	await seconds(1.0)
	var net: WorkSpot = job.get("_net")
	await _swim_to(net.global_position + Vector3(1.1, -0.9, 0), net.global_position)
	await _hold_on(net)
	check("two lift bags out of the net", player.pockets.have(Lift.BAG) == 2, str(player.pockets.have(Lift.BAG)))
	var motor := (job.get("goods") as Array)[0] as SalvageMotor
	await _swim_to(motor.global_position + Vector3(0.9, 0.3, 0.6), motor.global_position)
	player.needs.air = 100.0
	for n in 2:
		look_at_spot(motor.global_position)
		await ticks(3)
		await tap(KEY_E)
		await ticks(6)
		if motor.lift.bags.size() > n:
			motor.lift.bags[n].air = 1.0 # filling one is in test_dive
	check("both bags are on", motor.lift.bags.size() == 2, "%d" % motor.lift.bags.size())
	await seconds(14.0)
	check("it comes up", motor.lift.afloat(), str(motor.global_position))
	let_go()
	await raft(3, 3)
	var dock: Vector3 = job.call("drop_off")
	motor.lift.untie(player)
	ship.put_at(Vector2(dock.x, dock.z) + Vector2(7.0, 15.0), 0.0)
	await ticks(4)
	motor.global_position = ship.to_global(Vector3(0, 0.9, 0))
	motor.settle_on(ship)
	await seconds(0.6)
	check("aboard at the berth is as good as delivered", job.step == &"back", String(job.step))
	check("and the bags on loan are gone", player.pockets.have(Lift.BAG) == 0, str(player.pockets.have(Lift.BAG)))
	await _be_paid(job)


func _container() -> void:
	var job := _take(&"salvage", SalvageJob, &"crate")
	await seconds(1.0)
	var w: WorkSpot = job.get("_work")
	await _swim_to(w.global_position + w.global_basis.z * 1.2, w.global_position)
	await _hold_on(w)
	check("the door gives", job.get("freed"))
	await seconds(6.0)
	var crate := (job.get("goods") as Array)[0] as LostGood
	check("the crate comes up", crate.global_position.y > -1.0, str(crate.global_position))
	await _swim_to(crate.global_position + Vector3(1.0, -0.6, 0), crate.global_position)
	look_at_spot(crate.global_position)
	await ticks(3)
	await tap(KEY_E)
	await ticks(6)
	check("caught", player.carrying == crate, str(player.carrying))
	await _to_the_dock(crate, job)


# ---------------------------------------------------------------- survey

func _survey() -> void:
	# from where, measured from the middle of the place, and what to look at
	var from := {&"light": Vector3(-16, 0, 40), &"pump": Vector3(18, 0, 26), &"arch": Vector3(6, 0, 52), &"vanishing": Vector3(24, 0, 24), &"plane": Vector3(9, 0, 14)}
	for id: StringName in from:
		Weather.hour = 11.0
		var job := _take(&"survey", Survey, id)
		await seconds(0.6)
		var block := (job.get("goods") as Array)[0] as SketchBlock
		check("%s: a drawing block lies at the drop-off" % id, block != null and block.global_position.distance_to(jobs.spot(&"DropOff").origin) < 2.0, str(block.global_position))
		await raft(3, 3)
		var at := sites.place(id).to_global(from[id])
		ship.put_at(Vector2(at.x, at.z), 0.0)
		await ticks(4)
		await put_on_deck(Vector3(0, 0.3, 0))
		player.take_up(block)
		await ticks(4)
		check("%s: the block is in hand" % id, player.carrying == block)
		var middle := Vector3.ZERO
		for m in block.marks:
			middle += (m.at as Callable).call() / 3.0
		look_at_spot(middle)
		mouse(MOUSE_BUTTON_RIGHT, true)
		await seconds(0.8)
		check("%s: held up, the three marks are in the frame" % id, block.up > 0.9 and block.trouble == "", "%s %s %.0f m" % [block.trouble, block.spots, player.global_position.distance_to(at)])
		mouse(MOUSE_BUTTON_LEFT, true)
		for i in 32: # the raft swings about, so the hand follows
			look_at_spot(middle)
			await seconds(SketchBlock.TAKES / 30.0)
		let_go()
		await ticks(4)
		check("%s: the drawing is done" % id, block.drawn >= 1.0 and job.step == &"back", "%.2f %s" % [block.drawn, block.trouble])
		check("%s: and it is kept in the log book" % id, Sketches.of(world).has(id))
		await _be_paid(job)
	check("five drawings in the log book", Sketches.of(world).all.size() == 5)
