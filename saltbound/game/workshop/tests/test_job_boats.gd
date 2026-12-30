extends "res://workshop/tests/test_kit.gd"
## The boats and people met on a job: towing, rescue, rivals, and somebody who was there first. Everything is done with real keys.
## PART=tow ./test.sh job_boats  runs only that part.

const KINDS: Array[StringName] = [&"catch", &"salvage", &"delivery", &"rescue", &"hunt", &"repair", &"tow", &"stakeout", &"survey"]
const Person := preload("res://workshop/tests/stand_in_person.gd")

var jobs: Jobs


func _init() -> void:
	peaceful = true


func run() -> void:
	jobs = Jobs.of(world)
	Weather.hour = 11.0
	for kind in KINDS: # one that isn't there yet is stood in for
		if jobs.script_for("job", kind) == null:
			jobs._scripts["res://scripts/job_%s.gd" % kind] = load("res://workshop/tests/job_pretend.gd")
			print("  a pretend %s" % kind)
	var only := OS.get_environment("PART")
	for part: String in ["boats_know_the_sea", "barge", "tow", "tow_swum", "tow_by_a_sail", "tow_in", "tow_sinks", "rescue", "rescue_people", "rescue_late", "rivals_find_you", "rivals_paid", "rivals_stared_down", "rivals_lost", "rivals_win", "taken_everywhere", "taken_people", "taken_saved", "two_of_you"]:
		if only == "" or part in only.split(","):
			await at_home()
			await call(part)
			jobs.give_up()
			let_go()
			await ticks(3)


# ---------------------------------------------------------------- helpers

## The raft back where it started, and an empty sea.
func at_home() -> void:
	for group: StringName in [&"adrift_boats", &"castaways", &"flares"]:
		for n in get_tree().get_nodes_in_group(group):
			n.free()
	ship.put_at(Vector2.ZERO, 0.0)
	ship.hold_here()
	await put_on_deck(Vector3(0, 0, 1.0))


func take_on(kind: StringName, twist := &"", luck := 7) -> Job:
	jobs.give_up()
	await ticks(3)
	jobs._put_on(jobs.make(kind, twist, luck))
	await ticks(3)
	return jobs.current


## A stand-in for somebody in the town. You talk to them with the button, and they are paid for that.
func talk_to(who_is_it: StringName) -> void:
	var one: Area3D = Person.new()
	one.set("who_is_it", who_is_it)
	world.add_child(one)
	var ahead := -player.head.global_basis.z
	one.global_position = player.global_position + Vector3(ahead.x, 0.0, ahead.z).normalized() * 1.1
	await ticks(3)
	look_at_spot(one.global_position + Vector3.UP * 1.0)
	await ticks(4)
	if player._target != one:
		print("  looking at %s instead of %s" % [player._target, one])
	await tap(KEY_E)
	await ticks(4)
	one.queue_free()


## Holds the button and keeps looking that way, for this long.
func paddle(for_seconds: float, to: Vector3) -> void:
	player.pitch = -0.35
	mouse(MOUSE_BUTTON_LEFT, true)
	for i in roundi(for_seconds * 60):
		face(to)
		await get_tree().physics_frame
	mouse(MOUSE_BUTTON_LEFT, false)


## The raft lies in front of the boat, its near edge this far from the bow, and the player stands there looking at the line.
func beside_the_bow(boat: AdriftBoat, gap := 1.3) -> void:
	var ahead := -boat.global_basis.z
	ahead = Vector3(ahead.x, 0, ahead.z).normalized()
	var at := boat.global_position + ahead * (3.6 + gap + 1.5)
	ship.put_at(Vector2(at.x, at.z), boat.global_rotation.y)
	ship.hold_here()
	await ticks(3)
	await put_on_deck(Vector3(0, 0, 1.15), PI)


## Swims to a boat, looking at a point on it, until you stand on it.
func swim_to(on: Ship, at: Vector3, most := 6.0) -> void:
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	for i in roundi(most * 60):
		face(on.global_transform * at)
		player.pitch = 0.0
		await get_tree().physics_frame
		if player.ship == on and player.mode == Player.Mode.WALK and player.is_on_floor():
			break
	key(KEY_SHIFT, false)
	key(KEY_W, false)
	await ticks(20)


# ---------------------------------------------------------------- the way for boats, and when traders keep off

func boats_know_the_sea() -> void:
	var visits := Visits.of(self)
	var chart := visits.chart
	if not chart.done:
		chart.feel_all(world.get_world_3d().direct_space_state)
	var town: Vector2 = Places.ALL[&"town"].at
	var shut: Array[StringName] = []
	for id: StringName in Places.ALL:
		var at: Vector2 = Places.ALL[id].at
		for i in 60: # something solid somewhere about the middle of it
			if not chart.is_open(at + Vector2.from_angle(i * 2.4) * (i * 0.3)):
				shut.append(id)
				break
	check("the chart knows every place at sea", shut.size() == Places.ALL.size(), "%d of %d" % [shut.size(), Places.ALL.size()])
	var way := chart.way(town + Vector2(150, 120), town + Vector2(-190, -110))
	var dry := 0
	for p in way:
		dry += 0 if chart.is_open(p) else 1
	check("and leads boats round the town", way.size() > 20 and dry < way.size() * 0.03, "%d points, %d of them too shallow" % [way.size(), dry])
	ship.put_at(Vector2(60, -110), 0.0)
	await put_on_deck(Vector3(0, 0, 1.0))
	var fair := visits.is_good_time()
	ship.put_at(town + Vector2(-120, 110), 0.0)
	await ticks(2)
	var near_town := visits.is_good_time()
	ship.put_at(Vector2(60, -110), 0.0)
	await take_on(&"tow")
	check("traders keep off while you are at the town, or a job has a boat", fair and not near_town and not visits.is_good_time(), "%s %s %s" % [fair, near_town, visits.is_good_time()])


# ---------------------------------------------------------------- the barge

func barge() -> void:
	var it: AdriftBoat = load("res://scenes/jobs/barge.tscn").instantiate()
	world.add_child(it)
	it.put_at(Vector2(-20, -320), 0.6)
	await seconds(4.0)
	var lean := rad_to_deg(it.global_basis.y.angle_to(Vector3.UP))
	check("the barge lists and lies in the water", it.global_position.is_finite() and lean > 2.0 and lean < 14.0, "lean %.1f, y %.2f" % [lean, it.global_position.y])
	player.global_position = it.global_transform * Vector3(0.45, 0.4, 1.4)
	player.velocity = Vector3.ZERO
	await seconds(2.5)
	var here: Vector3 = it.to_local(player.global_position)
	check("you can stand in its hold", player.ship == it and player.mode == Player.Mode.WALK and absf(here.y - 0.05) < 0.35, "mode %d, at %s" % [player.mode, here])
	player.global_position = it.global_transform * Vector3(0.0, 0.3, 3.6)
	player.velocity = Vector3.ZERO
	face(it.global_transform * Vector3(0, 0, 9))
	key(KEY_W, true)
	await seconds(2.4)
	key(KEY_W, false)
	here = it.to_local(player.global_position)
	check("and climb out of it by the ladder", player.ship == it and here.y > 1.2 and here.z > 4.7, "mode %d, at %s" % [player.mode, here])
	player.global_position = it.global_transform * Vector3(1.2, -1.2, 15.0)
	player.velocity = Vector3.ZERO
	face(it.global_transform * Vector3(1.2, 0, -9))
	var swam := 0 # ticks of it. The barge rolls, so they may hang above the water at first
	key(KEY_W, true)
	for i in 275:
		await ticks(1)
		swam += 1 if player.mode == Player.Mode.SWIM else 0
	key(KEY_W, false)
	here = it.to_local(player.global_position)
	check("and come out of the sea up its ramp", swam > 20 and player.ship == it and here.y > 1.2 and here.z < 11.2, "swam %d ticks, mode %d, at %s" % [swam, player.mode, here])
	it.queue_free()
	await ticks(3)


# ---------------------------------------------------------------- towing

func tow() -> void:
	var job := await take_on(&"tow")
	var boat: AdriftBoat = job.get("boat")
	var line: TowLine = job.get("line")
	check("the note says what and where", String(job.offer.title).begins_with("Tow in the") and String(job.offer.says) != "" and job.site.is_finite(), str(job.offer))
	check("the mark is on the boat", job.mark().distance_to(boat.global_position) < 1.0)
	await beside_the_bow(boat)
	look_at_spot(line.global_position + Vector3.DOWN * 0.2)
	await ticks(8)
	print("  ", job.words(player).replace("\n", " / "))
	await tap(KEY_E)
	await ticks(4)
	check("you take the end of the line off its bow", player.carrying is LineEnd, str(player.carrying))
	face(ship.global_position)
	key(KEY_W, true)
	await seconds(0.45)
	key(KEY_W, false)
	await ticks(4)
	print("  ", job.words(player).replace("\n", " / "))
	await tap(KEY_E)
	await ticks(4)
	check("and make it fast on the raft", line.fast and player.carrying == null and job.has_it and job.step == &"back", "at %s" % line.fast_at.origin)
	var town: Vector3 = job.mark()
	check("then the mark is the tow berth", town.distance_to(jobs.spot(&"TowIn").origin) < 1.0, str(town))
	# away with it. The raft goes first, then the line comes tight
	ship.set_free()
	var jerks: Array[float] = []
	line.jerked.connect(func(hard: float) -> void: jerks.append(hard))
	player.hands.give(&"paddle")
	await put_on_deck(Vector3(0, 0, -1.15))
	var to := ship.global_position + (-ship.global_basis.z) * 200.0
	var from := boat.global_position
	await paddle(14.0, to)
	var early := boat.velocity.length()
	await paddle(20.0, to)
	var gap := Vector2(boat.global_position.x - ship.global_position.x, boat.global_position.z - ship.global_position.z).length()
	check("the line comes tight with a jerk", not jerks.is_empty(), "%s, the boat did %.2f m/s after 14 s" % [jerks, early])
	check("and the boat comes along behind", boat.global_position.distance_to(from) > 12.0 and gap < TowLine.LONG + 7.0 and boat.velocity.length() > 0.6, "it went %.1f m, %.1f m behind, %.2f m/s, pull %d N, water %.2f" % [boat.global_position.distance_to(from), gap, boat.velocity.length(), line.pull, boat.water])
	check("paddling it home doesn't fill it", boat.water < 0.4, "%.2f" % boat.water)


## A raft is full of things that want the same button. With the line in your arms, the line goes first.
func tow_by_a_sail() -> void:
	var job := await take_on(&"tow")
	var boat: AdriftBoat = job.get("boat")
	var line: TowLine = job.get("line")
	await beside_the_bow(boat)
	var cell := Vector2i(99, 99)
	for c: Vector2i in ship.deck.floors:
		var off := Deck.centre_of(c).distance_to(Vector3(0, 0, 1.15))
		if ship.deck.floors[c].thing == null and off > 1.0 and off < 2.4:
			cell = c
	if cell.x == 99:
		check("there is room for a sail", false, str(ship.deck.floors.keys()))
		return
	var sail := ship.deck.add_thing(&"sail", cell, 0)
	await ticks(4)
	var up := sail.global_position + Vector3.UP * 1.3
	look_at_spot(up)
	await ticks(6)
	var wants := player._target
	look_at_spot(line.global_position + Vector3.DOWN * 0.2)
	await ticks(6)
	await tap(KEY_E)
	await ticks(4)
	var had := player.carrying is LineEnd
	look_at_spot(up)
	await ticks(6)
	var now := player._target
	await tap(KEY_E)
	await ticks(4)
	check("with a sail in front of you the line still goes fast", wants != null and had and line.fast, "the sail wants it %s, had it %s, then looking at %s" % [wants != null, had, now])
	ship.deck.remove_thing(cell)


## The other way to do it: swim across, climb in, take the line, and swim back with it.
func tow_swum() -> void:
	var job := await take_on(&"tow")
	var boat: AdriftBoat = job.get("boat")
	var line: TowLine = job.get("line")
	boat.put_at(Vector2(job.site.x, job.site.z), 0.0)
	await beside_the_bow(boat, 3.2)
	for side: Array in [["side", Vector3(2.5, -0.9, 1.6), Vector3(0, 0, 1.6)], ["stern", Vector3(-0.3, -0.9, 5.0), Vector3(-0.3, 0, 0)]]:
		player.go_home(Transform3D(Basis.IDENTITY, boat.global_transform * (side[1] as Vector3)))
		await ticks(20)
		var swam := player.mode == Player.Mode.SWIM
		await swim_to(boat, side[2])
		check("you can climb into it over the %s" % side[0], swam and player.ship == boat and player.mode == Player.Mode.WALK, "swam %s, mode %d, at %s" % [swam, player.mode, boat.to_local(player.global_position)])
	player.go_home(Transform3D(Basis.IDENTITY, line.global_transform * Vector3(1.0, -1.9, -1.2)))
	await ticks(20)
	look_at_spot(line.global_position + Vector3.DOWN * 0.3)
	await ticks(6)
	await tap(KEY_E)
	await ticks(4)
	check("you can take the line from the water", player.mode == Player.Mode.SWIM and player.carrying is LineEnd, "mode %d, %s" % [player.mode, player.carrying])
	await swim_to(ship, Vector3.ZERO, 14.0)
	check("and climb back on the raft with it", player.ship == ship and player.carrying is LineEnd, "mode %d, %s, %s" % [player.mode, player.carrying, on_deck()])
	await click()
	await ticks(4)
	check("a click makes it fast too", line.fast)
	look_at_spot(ship.global_transform * line.fast_at.origin)
	await ticks(6)
	await tap(KEY_E)
	await ticks(4)
	check("and you can let it go again", not line.fast and line.coil.visible, "looking at %s" % player._target)


func tow_in() -> void:
	var job := await take_on(&"tow")
	var boat: AdriftBoat = job.get("boat")
	var line: TowLine = job.get("line")
	var berth := jobs.spot(&"TowIn").origin
	var out := (Places.ALL[&"town"].at as Vector2).direction_to(Vector2(berth.x, berth.z))
	var there := Vector2(berth.x, berth.z) + out * 30.0
	boat.put_at(there, atan2(out.x, out.y))
	await beside_the_bow(boat)
	line.tie_to(line._edge_near(Vector3(0, 0, 1.5)))
	line.made_fast.emit(player)
	await ticks(4)
	# half way through, into a file and out again
	boat.water = 0.41
	await ticks(2)
	var text := JSON.stringify(jobs.pack())
	var was := boat.global_position
	jobs.give_up()
	boat.free() # a game that is carried on starts with an empty sea
	jobs.unpack(JSON.parse_string(text))
	await ticks(4)
	job = jobs.current
	boat = job.get("boat")
	line = job.get("line")
	check("half way through a tow, out of a file", job != null and line.fast and job.has_it and job.step == &"back" and absf(boat.water - 0.41) < 0.03 and boat.global_position.distance_to(was) < 1.0, "fast %s, water %.2f, %.1f m off" % [line.fast, boat.water, boat.global_position.distance_to(was)])
	check("and there is only one boat", get_tree().get_nodes_in_group(&"adrift_boats").size() == 1, str(get_tree().get_nodes_in_group(&"adrift_boats").size()))
	ship.set_free()
	player.hands.give(&"paddle")
	await put_on_deck(Vector3(0, 0, -1.15))
	for i in 30:
		if job.get("in_port"):
			break
		await paddle(2.0, berth)
	check("near the berth they take it in", job.get("in_port") and not line.fast, "%.1f m from it, raft %.1f m" % [boat.global_position.distance_to(berth), ship.global_position.distance_to(berth)])
	await seconds(25.0)
	var off := Vector2(boat.global_position.x - berth.x, boat.global_position.z - berth.z).length()
	check("and tie it up", off < 2.5, "%.1f m off" % off)
	var money: int = Crew.of(world).money
	print("  ", job.words(player).replace("\n", " / "))
	await talk_to(&"tug")
	check("and you are paid", jobs.current == null and Crew.of(world).money > money, "%d dollars" % (Crew.of(world).money - money))


func tow_sinks() -> void:
	var job := await take_on(&"tow")
	var boat: AdriftBoat = job.get("boat")
	await beside_the_bow(boat)
	var line: TowLine = job.get("line")
	line.tie_to(line._edge_near(Vector3(0, 0, 1.5)))
	line.made_fast.emit(player)
	boat.water = 0.9
	player.go_home(Transform3D(Basis.IDENTITY, boat.global_transform * Vector3(0.0, 0.5, 0.9)))
	await seconds(1.2)
	check("you can stand in it", player.ship == boat and player.mode == Player.Mode.WALK, "mode %d, at %s" % [player.mode, boat.to_local(player.global_position)])
	var pump: BoatPump = boat.get_node("Pump")
	look_at_spot(pump.global_position + Vector3.UP * 0.75)
	await ticks(8)
	key(KEY_E, true)
	await seconds(9.0)
	key(KEY_E, false)
	await seconds(1.0)
	check("the pump takes the water out", boat.water < 0.72, "%.2f after 9 s with the button held" % boat.water)
	var lost: Array[String] = []
	jobs.failed.connect(func(_job: Job, why: String) -> void: lost.append(why), CONNECT_ONE_SHOT)
	boat.water = 0.999
	boat.tight = false
	ship.set_free()
	await seconds(3.0)
	check("too much water and it goes down", boat.going_down and not line.fast, "water %.2f" % boat.water)
	await seconds(5.0)
	check("and the job is lost", jobs.current == null and lost.size() == 1, str(lost))
	await seconds(9.0)
	check("nothing is left of it", get_tree().get_nodes_in_group(&"adrift_boats").is_empty(), str(get_tree().get_nodes_in_group(&"adrift_boats")))


# ---------------------------------------------------------------- rescue

## The raft lies on the side they look to, with the player at the edge of it.
func beside(them: Castaway) -> void:
	var out := Vector2(-them.global_basis.z.x, -them.global_basis.z.z).normalized()
	var at := Vector2(them.global_position.x, them.global_position.z) + out * 2.9
	ship.put_at(at, atan2(out.x, out.y)) # its front end is towards them
	ship.hold_here()
	await put_on_deck(Vector3(0, 0, -1.1))


func rescue() -> void:
	var job := await take_on(&"rescue")
	var them: Castaway = job.get("them")
	var on: AdriftBoat = job.get("raftlet")
	check("the note says who and where", String(job.offer.title) == "Find %s" % job.call("name_of") and String(job.offer.says) != "", str(job.offer))
	var off := Vector2(job.mark().x - them.global_position.x, job.mark().z - them.global_position.z).length()
	check("the mark is only about where they are", off > 25.0 and off < 75.0, "%.0f m off" % off)
	# a flare shows the way
	ship.put_at(Vector2(on.global_position.x, on.global_position.z) + Vector2(0, 110), 0.0)
	ship.hold_here()
	await put_on_deck(Vector3.ZERO)
	face(them.global_position)
	player.pitch = 0.25
	for i in 60 * 45:
		await get_tree().physics_frame
		if job.get("found"):
			break
	check("a flare goes up, and you know where they are", job.get("found") and job.mark().distance_to(them.global_position) < 2.0, "strength %.2f" % them.strength)
	# up to them, from the side they look to
	them.strength = 0.4
	await beside(them)
	give({&"coconut": 2})
	look_at_spot(them.global_position + Vector3.UP * 0.8)
	await ticks(10)
	print("  ", job.words(player).replace("\n", " / "))
	var said := player._target.call(&"prompt", player) as String if player._target else ""
	check("you can reach them from the raft", said.begins_with("Help "), "%s, %.1f m of water between" % [said, them.gap()])
	await tap(KEY_E)
	await seconds(2.0)
	check("they climb over and sit down", them.state == Castaway.State.ABOARD and job.has_it and job.step == &"back" and ship.deck.covers(ship.to_local(them.global_position)), "state %d at %s" % [them.state, ship.to_local(them.global_position)])
	await put_on_deck(Vector3(-0.7 * signf(ship.to_local(them.global_position).x), 0, ship.to_local(them.global_position).z * 0.4))
	look_at_spot(them.global_position + Vector3.UP * 0.8)
	await ticks(10)
	var before := them.strength
	await tap(KEY_E)
	await ticks(5)
	check("a coconut does them good", them.strength > before + 0.3 and player.pockets.have(&"coconut") == 1, "%.2f to %.2f, looking at %s" % [before, them.strength, player._target])
	# out of a file
	var text := JSON.stringify(jobs.pack())
	jobs.give_up()
	await ticks(2)
	for n in get_tree().get_nodes_in_group(&"castaways") + get_tree().get_nodes_in_group(&"adrift_boats"):
		n.free()
	jobs.unpack(JSON.parse_string(text))
	await ticks(5)
	job = jobs.current
	them = job.get("them")
	check("half way through a rescue, out of a file", them.state == Castaway.State.ABOARD and them.strength > 0.6 and job.step == &"back" and them.global_position.distance_to(ship.global_position) < 3.0, "strength %.2f" % them.strength)
	# to the town, to either berth, and wherever on the raft they sit
	var ashore := 0
	var where: Array[String] = []
	for called: StringName in [&"OwnBerth", &"Berth"]:
		var berth := jobs.spot(called)
		for turned: float in [0.0, PI * 0.5, PI, PI * 1.5]:
			job.set("ashore", false)
			them.sit_on(ship, them._seat_on(ship))
			them.state = Castaway.State.ABOARD
			ship.put_at(Vector2(berth.origin.x, berth.origin.z), berth.basis.get_euler().y + turned)
			ship.hold_here()
			await put_on_deck(Vector3(0.8, 0, 0.8))
			await seconds(2.5)
			ashore += 1 if job.get("ashore") else 0
			where.append("%s %d" % [called, them.state])
	check("in the town they step ashore, at either berth", ashore == 8, str(where))
	for i in 60 * 70:
		await get_tree().physics_frame
		if them.state == Castaway.State.THERE:
			break
	check("and walk to the drop-off", them.state == Castaway.State.THERE and them.global_position.distance_to(jobs.spot(&"DropOff").origin) < 3.0, "state %d, %.1f m from it" % [them.state, them.global_position.distance_to(jobs.spot(&"DropOff").origin)])
	print("  ", job.words(player).replace("\n", " / "))
	var folk := Residents.of(self)
	var new_ones := folk.newcomers.size()
	var money: int = Crew.of(world).money
	await talk_to(StringName(job.offer.from))
	check("you are paid, and they live here now", jobs.current == null and Crew.of(world).money > money and folk.newcomers.size() == new_ones + 1, "%d dollars, %d newcomers" % [Crew.of(world).money - money, folk.newcomers.size()])


## All six of them, on all three things that float.
func rescue_people() -> void:
	var floats := {}
	for id: StringName in Castaway.PEOPLE:
		jobs.give_up()
		await ticks(2)
		var d := jobs.make(&"rescue", &"", 3)
		d.person = String(id)
		jobs._put_on(d)
		await ticks(3)
		var them: Castaway = jobs.current.get("them")
		var on: AdriftBoat = jobs.current.get("raftlet")
		floats[on.name] = true
		var high := them.global_position.y - on.global_position.y
		if them.id != id or (them.me().talk as Array).size() < 3 or absf(high) > 0.6:
			check("%s is adrift" % id, false, "%s, %.2f above the water" % [them.id, high])
	check("six people, on three different things", Castaway.PEOPLE.size() == 6 and floats.size() == 3, str(floats.keys()))


func rescue_late() -> void:
	var job := await take_on(&"rescue")
	var them: Castaway = job.get("them")
	ship.put_at(Vector2.ZERO, 0.0)
	await put_on_deck(Vector3.ZERO)
	var lost: Array[String] = []
	jobs.failed.connect(func(_job: Job, why: String) -> void: lost.append(why), CONNECT_ONE_SHOT)
	them.strength = 0.002
	await seconds(3.0)
	check("take too long and another boat gets to them", jobs.current == null and lost.size() == 1 and lost[0].begins_with("Another boat"), str(lost))
	await seconds(1.5)
	await let_go_aboard()
	check("and nobody is left out there", get_tree().get_nodes_in_group(&"castaways").is_empty() and get_tree().get_nodes_in_group(&"adrift_boats").is_empty() and get_tree().get_nodes_in_group(&"flares").is_empty())


## The job is let go while they sit on your raft.
func let_go_aboard() -> void:
	var job := await take_on(&"rescue")
	var them: Castaway = job.get("them")
	them.come_aboard(player)
	await seconds(1.6)
	var sat := them.state == Castaway.State.ABOARD
	look_at_spot(them.global_position + Vector3.UP)
	jobs.give_up()
	await seconds(1.0)
	var waits := is_instance_valid(them)
	await seconds(12.5)
	check("let the job go, and they don't stay on your raft", sat and waits and not is_instance_valid(them))


# ---------------------------------------------------------------- rivals

## A job with raiders after the same thing. The crew has done the work and lies out at sea, and the raiders are on their way.
func raided(kind: StringName, luck := 5) -> Job:
	var job := await take_on(kind, &"rivals", luck)
	if job == null or job.twist == null:
		return job
	ship.put_at(Vector2(100, -120), 0.0)
	ship.hold_here()
	await put_on_deck(Vector3(0, 0, 1.0))
	job.has_got()
	job.twist.set("_until", 0.05)
	await ticks(6)
	return job


func until_they_ask(job: Job, most := 110.0) -> float:
	for i in roundi(most * 60):
		await get_tree().physics_frame
		if job.twist == null or int(job.twist.get("stage")) >= 3:
			return i / 60.0
	return INF


func rivals_find_you() -> void:
	var job := await raided(&"catch")
	var boat: RivalBoat = job.twist.get("boat")
	check("raiders set out from far off", boat != null and boat.global_position.distance_to(ship.global_position) > 150.0, "%.0f m" % boat.global_position.distance_to(ship.global_position))
	var took := await until_they_ask(job)
	var gap := Vector2(boat.global_position.x - ship.global_position.x, boat.global_position.z - ship.global_position.z).length()
	check("and come right up to the raft", gap < 14.0 and took < 100.0, "%.1f m from the mast after %.0f s" % [gap, took])
	check("and say what they want", job.words(player) != "" and (job.twist.words("x", player) as String).begins_with("Raiders want"), job.twist.words("x", player))
	await seconds(2.0)
	check("they lie beside it and don't ram it", Vector2(boat.velocity.x, boat.velocity.y).length() < 1.6, "%.2f m/s" % boat.velocity.length())


func look_at_them(boat: RivalBoat, for_seconds: float) -> void:
	for i in roundi(for_seconds * 60):
		if not is_instance_valid(boat) or boat.is_going():
			return
		look_at_spot(boat.front.global_position + Vector3.UP * 1.0)
		await get_tree().physics_frame


func rivals_paid() -> void:
	var job := await raided(&"delivery")
	var boat: RivalBoat = job.twist.get("boat")
	await until_they_ask(job)
	Crew.of(world).earn(200)
	await stand_nearest(boat)
	await look_at_them(boat, 0.4)
	var money: int = Crew.of(world).money
	await tap(KEY_E)
	await ticks(4)
	check("you can pay them off", boat.is_going() and Crew.of(world).money == money - int(job.twist.get("price")) and jobs.current == job, "%d dollars" % (money - Crew.of(world).money))
	await seconds(14.0)
	var far := boat.global_position.distance_to(ship.global_position) if is_instance_valid(boat) else 999.0
	check("and they go", far > 32.0, "%.0f m off" % far)


## At the edge of the raft that is nearest to them.
func stand_nearest(boat: RivalBoat) -> void:
	var to := ship.to_local(boat.global_position)
	var flat := Vector3(to.x, 0, to.z).normalized() * 1.1
	await put_on_deck(flat)


func rivals_stared_down() -> void:
	var job := await raided(&"tow")
	var boat: RivalBoat = job.twist.get("boat")
	var its: AdriftBoat = job.get("boat")
	its.put_at(Vector2(100, -108), 0.0)
	await until_they_ask(job)
	await stand_nearest(boat)
	var nerve_before := boat.nerve
	await look_at_them(boat, 2.0)
	var bare := boat.nerve - nerve_before
	player.hands.give(&"spear")
	mouse(MOUSE_BUTTON_RIGHT, true)
	await look_at_them(boat, 1.0)
	var armed := boat.nerve - nerve_before - bare
	await look_at_them(boat, 5.0)
	mouse(MOUSE_BUTTON_RIGHT, false)
	check("look them in the eye and they go", boat.is_going() and jobs.current == job, "nerve %.1f" % boat.nerve)
	check("a raised spear is quicker", armed > bare * 0.8, "%.1f in 2 s, then %.1f in 1 s" % [bare, armed])


func rivals_lost() -> void:
	var job := await raided(&"survey")
	var boat: RivalBoat = job.twist.get("boat")
	# into the shallows beside the sandbar, where the chart is shut to them
	var chart: SeaChart = Visits.of(self).chart
	var at := Vector2(-130, 70)
	for i in 40:
		var p := at + Vector2(0, 70 - i)
		if not chart.is_open(p):
			at = p + Vector2(0, -17)
			break
	ship.put_at(at, 0.0)
	ship.hold_here()
	await put_on_deck(Vector3(0, 0, 1.0))
	boat.put_at(at + Vector2(0, 70), 0.0)
	for i in 60 * 45:
		await get_tree().physics_frame
		if boat.is_going():
			break
	check("they can't follow you into the shallows", boat.is_going() and jobs.current == job and job.twist.get("took") == "", "%.0f m off, took %s" % [boat.global_position.distance_to(ship.global_position), job.twist.get("took")])
	job = await raided(&"survey", 6)
	boat = job.twist.get("boat")
	var berth := jobs.spot(&"Berth").origin
	ship.put_at(Vector2(berth.x, berth.z), 0.0)
	await ticks(20)
	check("nor into the town's water", boat.is_going())


## Every kind of job, when nobody stops them.
func rivals_win() -> void:
	var said: Array[String] = []
	check("raiders leave the dock alone", not jobs.script_for("twist", &"rivals").fits(&"stakeout"))
	for kind in KINDS:
		if kind == &"stakeout":
			continue
		var job := await raided(kind)
		if job == null or job.twist == null:
			check("%s: raiders" % kind, false, "no such job")
			continue
		var twist := job.twist
		if kind == &"tow":
			(job.get("boat") as AdriftBoat).put_at(Vector2(100, -106), 0.0)
		elif kind == &"rescue":
			(job.get("them") as Castaway).come_aboard(player)
			await seconds(1.5)
		var boat: RivalBoat = twist.get("boat")
		if boat == null:
			check("%s: raiders" % kind, false, "they never came")
			continue
		var to: Vector2 = twist.call("_where")
		var chart: SeaChart = boat.chart
		if chart.open_line(to + Vector2(16, 0), to) > 0.9:
			boat.put_at(to + Vector2(30, 0), PI * 0.5)
		var lost: Array[String] = []
		var hear := func(_job: Job, why: String) -> void: lost.append(why)
		jobs.failed.connect(hear)
		var pays := int(job.offer.pays)
		var asked := await until_they_ask(job, 60.0)
		if is_instance_valid(twist) and jobs.current == job:
			twist.set("_beside", 25.5)
		await seconds(2.0)
		jobs.failed.disconnect(hear)
		var how := lost[0] if not lost.is_empty() else ("half, %d for %d" % [int(job.offer.pays), pays] if jobs.current == job else "?")
		said.append("%s: %s" % [kind, how])
		if asked == INF or how == "?":
			check("%s: raiders" % kind, false, how)
	check("with every kind of job they take it, or half of it", said.size() == 8, "\n    " + "\n    ".join(said))


# ---------------------------------------------------------------- taken

## Every kind of job, with somebody there first.
func taken_everywhere() -> void:
	var bad: Array[String] = []
	var who := {}
	for i in KINDS.size():
		var job := await take_on(KINDS[i], &"taken", 11 + i)
		var skiff: Skiff = job.twist.get("skiff") if job and job.twist else null
		if skiff == null:
			bad.append("%s: nobody came" % KINDS[i])
			continue
		who[skiff.id] = true
		await seconds(1.0)
		var work: Vector2 = job.twist.call("_where")
		var far := Vector2(skiff.global_position.x, skiff.global_position.z).distance_to(work)
		if far > 45.0 or job.twist.allows(player) or job.twist.why_not() == "" or not skiff.global_position.is_finite():
			bad.append("%s: %.0f m off, allows %s" % [KINDS[i], far, job.twist.allows(player)])
	check("with every kind of job somebody is there first", bad.is_empty(), "%s, met %s" % [bad, who.keys()])


## The player on the raft beside their skiff, close enough to talk.
func beside_skiff(skiff: Skiff) -> void:
	var out := -skiff.global_basis.x
	var at := Vector2(skiff.global_position.x, skiff.global_position.z) + Vector2(out.x, out.z).normalized() * 3.6
	ship.put_at(at, 0.0)
	ship.hold_here()
	var to := ship.to_local(skiff.global_position)
	await put_on_deck(Vector3(to.x, 0, to.z).normalized() * 1.1)
	look_at_spot(skiff.face())
	await ticks(8)


## Opens the page and picks the line that starts like this.
func say_to(skiff: Skiff, starts: String) -> bool:
	look_at_spot(skiff.face())
	await ticks(5)
	await tap(KEY_E)
	await ticks(6)
	var bag := BagScreen.of(player)
	var page := bag.guest as SeaTalk
	if page == null:
		print("  no page. Looking at %s, %.1f m from their face, up %.1f, bag open %s" % [player._target, player.camera.global_position.distance_to(skiff.face()), skiff._up, bag.open])
		return false
	for i in 8:
		if String(page._choices[page.at].say).begins_with(starts):
			await tap(KEY_SPACE)
			await ticks(5)
			if bag.open:
				bag.close()
			await ticks(5)
			return true
		await tap(KEY_S)
		await ticks(3)
	print("  %s is not among %s, at %d, open %s" % [starts, page._choices.map(func(c: Dictionary) -> String: return c.say) if is_instance_valid(page) else [], page.at if is_instance_valid(page) else -1, bag.open])
	bag.close()
	await ticks(5)
	return false


func at_somebodys(id: StringName, kind := &"salvage") -> Skiff:
	jobs.give_up()
	await ticks(3)
	var d := jobs.make(kind, &"taken", 21)
	d.there = String(id)
	jobs._put_on(d)
	await ticks(4)
	var skiff: Skiff = jobs.current.twist.get("skiff")
	skiff._spell = 60.0
	await beside_skiff(skiff)
	return skiff


func taken_people() -> void:
	# a drink for the angler
	var skiff := await at_somebodys(&"ferris")
	var twist := jobs.current.twist
	check("they mind while they look", skiff.minds() and not twist.allows(player), twist.why_not())
	print("  ", twist.words("x", player).replace("\n", " / "))
	player.pockets.goods.clear()
	give({&"coconut": 1})
	var could := await say_to(skiff, "Have a coconut")
	check("a drink for the angler", could and twist.allows(player) and skiff.how == &"favour" and player.pockets.have(&"coconut") == 0, "%s, %s" % [could, skiff.how])
	# a share for the diver, who is under water now and then
	skiff = await at_somebodys(&"suli")
	twist = jobs.current.twist
	skiff._spell = 0.0
	await seconds(1.5)
	check("while the diver is under, nobody minds", skiff.busy and twist.allows(player) and not skiff.them.visible, "busy %s" % skiff.busy)
	skiff._spell = 0.0
	await seconds(1.5)
	var pays := int(jobs.current.offer.pays)
	could = await say_to(skiff, "Let us work here")
	check("a share for the diver", could and twist.allows(player) and int(jobs.current.offer.pays) < pays, "%d, then %d, said it %s, how %s" % [pays, int(jobs.current.offer.pays), could, skiff.how])
	# waiting until the drawing is done
	skiff = await at_somebodys(&"paloma", &"survey")
	twist = jobs.current.twist
	await seconds(1.0)
	skiff.waited = float(skiff.me().stays) - 1.0
	await seconds(2.0)
	check("wait, and the drawing gets done", twist.allows(player) and skiff.how == &"waited", str(skiff.how))
	# the fin
	skiff = await at_somebodys(&"dudley", &"catch")
	twist = jobs.current.twist
	var fin: LostBoard = twist.get("fin")
	check("a fin goes round the one who is afraid", fin != null and fin.global_position.distance_to(skiff.global_position) < 9.0)
	player.go_home(Transform3D(Basis.IDENTITY, Vector3(fin.global_position.x, -1.3, fin.global_position.z) + Vector3(0, 0, 1.5)))
	await ticks(15)
	for i in 40:
		look_at_spot(fin.global_position + Vector3.UP * 0.1)
		await get_tree().physics_frame
		if player._target == fin.get_child(1):
			break
	await tap(KEY_E)
	await ticks(5)
	check("it is a surfboard, and then all is well", not is_instance_valid(fin) and twist.allows(player) and skiff.how == &"favour", "looking at %s" % player._target)
	jobs.give_up()
	await ticks(3)
	ship.put_at(Vector2.ZERO, 0.0)
	await put_on_deck(Vector3.ZERO)
	await seconds(1.5)
	check("let it go, and nobody is left out there", get_tree().get_nodes_in_group(&"adrift_boats").is_empty() and get_tree().get_nodes_in_group(&"lost_boards").is_empty(), str(get_tree().get_nodes_in_group(&"adrift_boats")))


func taken_saved() -> void:
	var skiff := await at_somebodys(&"paloma")
	skiff.waited = 40.0
	jobs.current.twist.set("_told", true)
	var text := JSON.stringify(jobs.pack())
	jobs.give_up()
	skiff.free()
	jobs.unpack(JSON.parse_string(text))
	await ticks(4)
	skiff = jobs.current.twist.get("skiff")
	check("somebody who was there first, out of a file", skiff.id == &"paloma" and absf(skiff.waited - 40.0) < 2.0 and skiff.minds(), "%s, waited %.0f" % [skiff.id, skiff.waited])
	skiff.settle(&"share")
	text = JSON.stringify(jobs.pack())
	jobs.give_up()
	skiff.free()
	jobs.unpack(JSON.parse_string(text))
	await ticks(4)
	check("and they remember that it is settled", jobs.current.twist.allows(player))
	for bad: Variant in [{}, {"done": 7, "how": [], "waited": "x"}, {"over": "no", "took": 5}]:
		jobs.current.twist.unpack(bad)
	check("a damaged file does no harm", jobs.current.twist != null)


# ---------------------------------------------------------------- two players

## One stays on the raft, the other goes across with a controller, takes the line, throws it over and works the pump.
func two_of_you() -> void:
	var other := world.come_in(PlayerInput.Kind.CONTROLLER, 1)
	await ticks(20)
	check("a second player joins", other != null and world.players.size() == 2)
	if other == null:
		return
	var job := await take_on(&"tow")
	var boat: AdriftBoat = job.get("boat")
	var line: TowLine = job.get("line")
	await beside_the_bow(boat)
	other.go_home(Transform3D(Basis.IDENTITY, boat.global_transform * Vector3(0.0, 0.4, 1.2)))
	await seconds(1.0)
	var pump: BoatPump = boat.get_node("Pump")
	boat.water = 0.6
	_eyes_of(other, pump.global_position + Vector3.UP * 0.75)
	await ticks(8)
	button(JOY_BUTTON_X, true, 1)
	await seconds(6.0)
	button(JOY_BUTTON_X, false, 1)
	await seconds(0.8)
	check("the second one pumps", boat.water < 0.5, "%.2f, looking at %s" % [boat.water, other._target])
	look_at_spot(line.global_position + Vector3.DOWN * 0.2)
	await ticks(6)
	await tap(KEY_E)
	await ticks(4)
	var had := player.carrying is LineEnd
	face(ship.global_position) # a step back from the edge. put_on_deck would drop it
	key(KEY_W, true)
	await seconds(0.45)
	key(KEY_W, false)
	await ticks(4)
	await tap(KEY_E)
	await ticks(4)
	check("and the first one makes the line fast", had and line.fast, "had it %s, looking at %s" % [had, player._target])
	check("each has words of their own", job.words(player) != "" and job.words(other) != "")
	ship.set_free()
	player.hands.give(&"paddle")
	await put_on_deck(Vector3(0, 0, -1.15))
	await paddle(16.0, ship.global_position - ship.global_basis.z * 100.0)
	check("one tows, and the other rides along", other.ship == boat and other.mode == Player.Mode.WALK and boat.velocity.length() > 0.2, "%.2f m/s, mode %d" % [boat.velocity.length(), other.mode])


func _eyes_of(who: Player, spot: Vector3) -> void:
	var d := spot - who.camera.global_position
	who.yaw = atan2(-d.x, -d.z) - (who.ship.global_rotation.y if who.ship else 0.0)
	who.pitch = atan2(d.y, Vector2(d.x, d.z).length())
