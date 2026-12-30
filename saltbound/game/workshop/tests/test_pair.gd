extends "res://workshop/tests/kit_for_jobs.gd"
## Two friends do the jobs and get in each other's way: one carries the goods and the other hands them in, both press the same thing at
## once, one goes home, passes out, leaves or joins in the middle.  PART=board ./test.sh pair  runs only that part. TALK=1 prints what
## each half of the screen says. test_pair_two.gd and test_pair_three.gd play the parts that are not in the list here.

const PAD := 1
const Salvage := preload("res://scripts/job_salvage.gd")
const Survey := preload("res://scripts/job_survey.gd")
const Repair := preload("res://scripts/job_repair.gd")
const PARTS: Array[String] = ["board", "talk", "delivery", "catch", "salvage", "rescue", "hunt", "repair", "tow", "stakeout", "survey", "comes_and_goes", "wave", "gate", "bags", "odd"]

var two: Player


func _init() -> void:
	peaceful = true


## What this one plays if nobody asks for a part. All of it in one go would take too long.
func mine() -> PackedStringArray:
	return ["board", "talk", "catch", "comes_and_goes", "wave"]


func run() -> void:
	find_them()
	get_tree().root.size = Vector2i(1920, 1080)
	Weather.held = true
	Weather.hour = 10.0
	jobs.dealt_on = 1000
	jobs.night_on = 1000
	await sit_down()
	await raft(4, 4)
	var only := OS.get_environment("PART")
	for part in PARTS:
		if part in (mine() if only == "" else only.split(",")):
			print("-- ", part)
			await call("_" + part)
			await tidy()


# ---------------------------------------------------------------- helpers

func sit_down() -> void:
	two = world.come_in(PlayerInput.Kind.CONTROLLER, PAD)
	two.needs.health = 100.0
	two.needs.water = 100.0
	two.needs.process_mode = Node.PROCESS_MODE_DISABLED
	await ticks(20)


func tidy() -> void:
	let_go()
	for p in world.players:
		BagScreen.of(p).close()
	if jobs.current:
		jobs.give_up()
	town.unpack({})
	for p in world.players:
		p.go_home(Transform3D(Basis.IDENTITY, jobs.spot(&"Board") * Vector3(p.number, 0.1, -2.0)))
	Weather.hour = 10.0
	await ticks(10)


func press(b: JoyButton, held := 3) -> void:
	button(b, true, PAD)
	await ticks(held)
	button(b, false, PAD)
	await ticks(3)


## One line for each half of the screen, and where their mark is.
func says(what: String) -> void:
	await ticks(16)
	if not OS.has_environment("TALK"):
		return
	print("  [%s]  %s" % [what, "" if jobs.current == null else String(jobs.current.step)])
	for p in world.players:
		var strip := p.hud.get_node(^"Compass") as Compass
		var m := strip._marks.filter(func(x: Dictionary) -> bool: return x.what == &"job")
		print("     %d: %s / %s   mark %s" % [p.number + 1, p.goals.now, p.goals.how, "%d m" % roundi(m[0].far) if not m.is_empty() else "none"])


func put(p: Player, at: Vector3, look := Vector3.INF) -> void:
	p.go_home(Transform3D(Basis.IDENTITY, at))
	await ticks(8)
	if look.is_finite():
		look_with(p, look)
	await ticks(4)


## In front of somebody in the town, where there is room to stand.
func before(p: Player, them: Resident, turned := 0.0) -> void:
	var off := {&"pip": [80.0, 1.7], &"marrow": [0.0, 2.1]}.get(them.who_is, [0.0, 1.7]) as Array
	await put(p, them.global_position + (-them.global_basis.z).rotated(Vector3.UP, deg_to_rad(off[0] + turned)) * float(off[1]) + Vector3.UP * 0.05, them.figure.face())


func on_raft(p: Player, at: Vector3) -> void:
	p.go_home(Transform3D(Basis(Vector3.UP, ship.global_rotation.y), ship.to_global(at + Vector3.UP * 0.05)))
	await ticks(12)


func take(kind: StringName, twist := &"", luck := 7, script: GDScript = null, sort := &"") -> Job:
	if jobs.current:
		jobs.give_up()
	var d := jobs.make(kind, twist, luck)
	if script:
		var r := RandomNumberGenerator.new()
		r.seed = luck
		script.describe(d, sort, r)
	jobs.offers.assign([d])
	jobs.board_changed.emit()
	jobs.take(0, player)
	await ticks(30)
	return jobs.current


## What somebody could say to whoever pays, right now.
func could_say(p: Player) -> Array:
	return jobs.options_for(StringName(jobs.current.offer.from), p).map(func(o: Dictionary) -> String: return o.say) if jobs.current else []


## Says the first thing there is to say about the job, straight away.
func tell_them(p: Player, to := &"") -> bool:
	var some := jobs.options_for(StringName(jobs.current.offer.from) if to == &"" else to, p)
	if some.is_empty():
		return false
	(some[0].do as Callable).call()
	await ticks(3)
	return true


## Closes the game and opens it again, the way a player does. Both sit down again, on the raft.
func through_a_file() -> void:
	let_go()
	Saves.in_tests_too = true
	check("the game saves", world.saves.save_now())
	await ticks(2)
	await open_world()
	find_them()
	jobs.dealt_on = 1000
	jobs.night_on = 1000
	await sit_down()
	await ticks(30)


# ---------------------------------------------------------------- the board

func _board() -> void:
	jobs.offers.assign([jobs.make(&"delivery", &"", 1), jobs.make(&"catch", &"", 2), jobs.make(&"tow", &"", 3)])
	jobs.board_changed.emit()
	var t := jobs.spot(&"Board")
	await put(player, t * Vector3(-0.5, 0.1, -1.6), t.origin + Vector3.UP * 1.5)
	await put(two, t * Vector3(0.5, 0.1, -1.6), t.origin + Vector3.UP * 1.5)
	await tap(KEY_E)
	await press(JOY_BUTTON_X)
	await ticks(20)
	var a := BagScreen.of(player)
	var b := BagScreen.of(two)
	check("both read the board at once", a.open and b.open and a.page() is BoardPage and b.page() is BoardPage)
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_RIGHT)
	var pa := a.page() as BoardPage
	var pb := b.page() as BoardPage
	check("each goes to their own note", pa.at == 0 and pb.at >= 1, "%d %d" % [pa.at, pb.at])
	var want_a: int = int(pa._notes[pa.at].id)
	var want_b: int = int(pb._notes[pb.at].id)
	key(KEY_SPACE, true)
	button(JOY_BUTTON_A, true, PAD)
	await ticks(3)
	key(KEY_SPACE, false)
	button(JOY_BUTTON_A, false, PAD)
	await ticks(4)
	check("both press at once, and one job is on", jobs.current != null and int(jobs.current.offer.id) in [want_a, want_b] and jobs.offers.size() == 2, "%s" % (jobs.current.offer.title if jobs.current else "none"))
	print("     1 sees: ", pa._notes.map(func(n: Dictionary) -> String: return n.title), "  2 sees: ", pb._notes.map(func(n: Dictionary) -> String: return n.title), "   now: ", jobs.current.offer.title, "  2 is told: ", b._warn if "_warn" in b else "?")
	await seconds(1.4)
	check("the page of whoever took it closes, the other's shows the note", not a.open and b.open and pb._notes.size() == 1 and int(pb._notes[0].id) == int(jobs.current.offer.id))
	# one lets it go while the other reads it
	await tap(KEY_E)
	await ticks(20)
	check("one opens it again", a.open)
	await tap(KEY_G)
	await ticks(6)
	await tap(KEY_G)
	await ticks(20)
	check("let go", jobs.current == null)
	print("     1 sees: ", (a.page() as BoardPage)._notes.map(func(n: Dictionary) -> String: return n.title), "  2 sees: ", pb._notes.map(func(n: Dictionary) -> String: return n.title), " board has: ", jobs.offers.map(func(n: Dictionary) -> String: return n.title))
	check("and the other one's page shows the board again", pb._notes.size() == jobs.offers.size(), "%d and %d" % [pb._notes.size(), jobs.offers.size()])
	var shown := pb._notes[pb.at].duplicate()
	await press(JOY_BUTTON_A)
	await ticks(4)
	check("what the other one takes is what they saw", jobs.current != null and int(jobs.current.offer.id) == int(shown.id), "%s for %s" % [jobs.current.offer.title if jobs.current else "nothing", shown.title])
	await seconds(1.2)
	BagScreen.of(player).close()
	BagScreen.of(two).close()
	await ticks(10)


# ---------------------------------------------------------------- talking

func _talk() -> void:
	await take(&"delivery", &"", 7)
	var job := jobs.current
	job.goods[0].queue_free()
	job.goods.clear()
	job.has_got()
	job.step_to(&"back")
	await ticks(5)
	var from := StringName(job.offer.from)
	var other := &"tug" if from != &"tug" else &"nan"
	var folk := Residents.of(world)
	var one := folk.resident(from)
	var them := folk.resident(other)
	await before(player, one)
	await before(two, them)
	await seconds(1.0)
	await before(player, one)
	await before(two, them)
	await ticks(6)
	print("     1: ", player.hud.use_label.text, "   2: ", two.hud.use_label.text)
	key(KEY_E, true)
	button(JOY_BUTTON_X, true, PAD)
	await ticks(3)
	key(KEY_E, false)
	button(JOY_BUTTON_X, false, PAD)
	await ticks(20)
	var a := BagScreen.of(player)
	var b := BagScreen.of(two)
	print("     open ", a.open, b.open, " guests ", a.guest, b.guest, " in list ", player.controls.in_list, two.controls.in_list)
	check("each talks to somebody else at the same moment", a.open and b.open and (a.guest as TalkPage).them == one and (b.guest as TalkPage).them == them)
	BagScreen.of(two).close()
	# both to the same one, and both hand it in
	await before(two, one, -35.0)
	await ticks(6)
	await press(JOY_BUTTON_X)
	await ticks(20)
	check("or both to the same one", a.open and b.open and (b.guest as TalkPage).them == one, two.hud.use_label.text)
	var pa := a.guest as TalkPage
	var pb := b.guest as TalkPage
	for i in 10:
		if not pa._after.is_empty():
			pa.press(&"main")
		if pb and not pb._after.is_empty():
			pb.press(&"main")
		await ticks(3)
	await ticks(20)
	print("     1 may say ", pa._choices.map(func(o: Dictionary) -> String: return o.say), "\n     2 may say ", pb._choices.map(func(o: Dictionary) -> String: return o.say) if pb else "")
	var money := Crew.of(world).money
	pa.at = 0
	pb.at = 0
	key(KEY_SPACE, true)
	button(JOY_BUTTON_A, true, PAD)
	await ticks(3)
	key(KEY_SPACE, false)
	button(JOY_BUTTON_A, false, PAD)
	await ticks(20)
	check("paid once", Crew.of(world).money - money <= int(job.offer.pays if is_instance_valid(job) else 400) and Crew.of(world).money > money and jobs.current == null, "$%d" % (Crew.of(world).money - money))
	print("     1 hears: ", pa.line, "\n     2 hears: ", pb.line, "\n     2 may say ", pb._choices.map(func(o: Dictionary) -> String: return o.say))
	check("money on both screens", (player.hud.get_node(^"PayDay") as PayDay).visible and (two.hud.get_node(^"PayDay") as PayDay).visible)


# ---------------------------------------------------------------- the nine

func _delivery() -> void:
	for what: StringName in [&"battery", &"cups"]:
		var luck := 0
		for i in 60:
			if jobs.make(&"delivery", &"", i).what == String(what):
				luck = i
				break
		var job := await take(&"delivery", &"", luck)
		var crate := job.get("goods")[0] as Cargo
		await put(player, jobs.spot(&"DropOff") * Vector3(0, 0.1, 1.5), crate.global_position)
		await put(two, jobs.spot(&"Board") * Vector3(0, 0.1, -2.0))
		await says("%s: nobody has it, 2 is at the board" % what)
		player.take_up(crate)
		await says("1 has it")
		await raft_by(&"DropOff")
		await on_raft(player, Vector3(0, 0, 0.6))
		crate.let_go(Transform3D(Basis.IDENTITY, ship.to_global(Vector3(0.7, 0.5, 0.0))), Vector3.ZERO)
		await seconds(1.5)
		await says("it is on the raft, 1 is aboard, 2 is at the board")
		check("%s is aboard" % what, crate.aboard == ship)
		await put(player, jobs.spot(&"Board") * Vector3(1, 0.1, -2.0))
		await says("both ashore, goods on the raft")
		var landing := job.get("landing") as Landing
		ship.put_at(Vector2(landing.global_position.x, landing.global_position.z) + Vector2(landing.global_basis.z.x, landing.global_basis.z.z) * 5.5, 0.0)
		await on_raft(player, Vector3(0, 0, 0.6))
		await ticks(20)
		await says("1 is at the landing, 2 stayed in the town")
		# into the sea
		player.take_up(crate)
		await ticks(5)
		await says("1 has it in their arms at the landing")
		crate = player.hand_over() as Cargo
		crate.let_go(Transform3D(Basis.IDENTITY, landing.global_position + landing.global_basis.z * 9.0 + Vector3.UP * 0.4), Vector3.ZERO)
		await seconds(2.0)
		await says("dropped in the sea, %.0f%%" % (crate.condition * 100.0))
		await through_a_file()
		job = jobs.current
		await says("saved and loaded with it in the sea")
		check("it is still there after a file", job != null and not (job.get("goods") as Array).is_empty())
		crate = job.get("goods")[0] as Cargo
		landing = job.get("landing") as Landing
		crate.stand_at(Transform3D(Basis.IDENTITY, landing.global_position + Vector3.UP * 1.0))
		await seconds(1.5)
		await says("it stands on the landing")
		check("%s is delivered" % what, jobs.current.step == &"back", String(jobs.current.step))
		check("2 can be paid in the town while 1 is out there", not could_say(two).is_empty(), str(could_say(two)))
		await tell_them(two)
		check("and that ends it", jobs.current == null)
		await says("paid")


func _catch() -> void:
	var job := await take(&"catch", &"", 11)
	var kind := StringName(job.offer.what)
	ship.put_at(Vector2(job.site.x, job.site.z), 0.0)
	await on_raft(player, Vector3(0.9, 0, 0.6))
	await put(two, jobs.spot(&"Board") * Vector3(0, 0.1, -2.0))
	await says("1 is at the place without a rod, 2 in the town")
	player.hands.give(&"rod")
	await says("1 has a rod")
	var tub := Loose.of(world).drop(&"fish_bucket", ship.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.9, 0.4, -0.6)), Vector3.ZERO, {"full": true}) as FishBucket
	await seconds(1.0)
	var fish := BigFish.hand_to(player, {"kind": kind, "kilos": (Species.ALL[kind].kilos as Vector3).y, "by": 0})
	await says("it is in 1's arms")
	fish = player.hand_over() as BigFish
	tub.put_fish(fish.take_fish())
	await says("it is in the tub on the raft")
	check("2 can't hand it over from the town while it is out there", could_say(two).is_empty(), str(could_say(two)))
	await through_a_file()
	await says("saved and loaded")
	tub = Loose.of(world).all().filter(func(t: Carried) -> bool: return t is FishBucket)[0]
	check("the fish is still in its tub", not tub.fish.is_empty() and jobs.current.step == &"back", str(tub.fish))
	# now 2 has the tub in their arms and 1 talks to Nan
	var nan := Residents.of(world).resident(&"nan")
	ship.put_at(Vector2(jobs.spot(&"Berth").origin.x, jobs.spot(&"Berth").origin.z), 0.0)
	await put(two, jobs.place_of(&"nan") + Vector3(3, 0.1, 3))
	tub.let_go(Transform3D(Basis.IDENTITY, jobs.place_of(&"nan") + Vector3(3, 0.6, 2.4)), Vector3.ZERO)
	await ticks(20)
	two.take_up(tub)
	await put(player, jobs.place_of(&"nan") + Vector3(1.5, 0.1, 1.5))
	await ticks(20)
	await says("2 carries the tub, 1 is beside Nan")
	check("1 can hand over what 2 carries", not could_say(player).is_empty(), str(could_say(player)))
	print("     1 may say ", could_say(player), "  2 may say ", could_say(two))
	var before := two.pockets.have(&"bait") + player.pockets.have(&"bait")
	await tell_them(player)
	check("paid, and the bait went to somebody", jobs.current == null and two.pockets.have(&"bait") + player.pockets.have(&"bait") == before + 3, "%d %d" % [player.pockets.have(&"bait"), two.pockets.have(&"bait")])
	check("2 still has the empty tub", two.carrying == tub and tub.fish.is_empty())
	two.put_down()
	await ticks(5)
	tub.queue_free()


func _salvage() -> void:
	var job := await take(&"salvage", &"", 7, Salvage, &"box")
	var site := job.site
	ship.put_at(Vector2(site.x + 5, site.z + 6), 0.0)
	await on_raft(player, Vector3(0.9, 0, 0.6))
	await put(two, jobs.spot(&"Board") * Vector3(0, 0.1, -2.0))
	await says("1 is at the wreck, 2 in the town")
	job.call("_on_strap", player, 1)
	job.call("_on_strap", player, 2)
	await through_a_file()
	job = jobs.current
	await says("two straps, then a file")
	check("the straps stay undone", int(job.get("_steps")) == 2 and not job.get("freed"))
	job.call("_on_strap", player, 3)
	await says("three straps")
	var box := job.get("goods")[0] as LostGood
	player.take_up(box)
	await says("1 has the box")
	player.hand_over()
	box.let_go(Transform3D(Basis.IDENTITY, site + Vector3(6, -3, 6)), Vector3.ZERO)
	await seconds(3.0)
	await says("1 dropped it in the sea, it is at %.1f m" % box.global_position.y)
	await put(two, jobs.place_of(StringName(job.offer.from)) + Vector3(1.4, 0.1, 1.4))
	box.let_go(Transform3D(Basis.IDENTITY, two.global_position + Vector3(0, 0.6, -0.8)), Vector3.ZERO)
	await ticks(10)
	two.take_up(box)
	await says("2 carries it in the town")
	check("whoever carries it can hand it over", could_say(player).is_empty() and not could_say(two).is_empty(), "%s %s" % [could_say(player), could_say(two)])
	await tell_them(two)
	check("and is paid", jobs.current == null)


func _rescue() -> void:
	var job := await take(&"rescue", &"", 7)
	await put(two, jobs.spot(&"Board") * Vector3(0, 0.1, -2.0))
	ship.put_at(Vector2(job.site.x, job.site.z), 0.0)
	await on_raft(player, Vector3(0.9, 0, 0.6))
	await seconds(2.0)
	await says("1 is near, 2 in the town")
	var them := job.get("them") as Castaway
	var at := them.global_position
	ship.put_at(Vector2(at.x + 3.6, at.z), 0.0)
	await on_raft(player, Vector3(-1.0, 0, 0.6))
	await ticks(20)
	two.pockets.add_all({&"coconut": 1}, true)
	await says("beside them")
	print("     1 is offered: ", them.prompt(player), "    2, with a coconut: ", them.prompt(two))
	them.use(player)
	await seconds(2.5)
	await says("they sit on the raft")
	await through_a_file()
	job = jobs.current
	them = job.get("them") as Castaway
	await says("saved and loaded")
	check("they are still aboard", them.state == Castaway.State.ABOARD, str(them.state))
	# the raft goes off without them? both go home, and the raft stays
	await put(player, Vector3(Places.ALL[&"home"].at.x, 6, Places.ALL[&"home"].at.y))
	await says("1 went home")
	var berth := jobs.spot(&"Berth")
	ship.put_at(Vector2(berth.origin.x, berth.origin.z), berth.basis.get_euler().y)
	await seconds(4.0)
	await says("the raft is at the berth, 2 in the town, 1 at home")
	check("they step ashore by themselves", job.get("ashore"))
	await seconds(10.0)
	await tell_them(two)
	check("2 is paid while 1 is at home", jobs.current == null)


func _hunt() -> void:
	var job := await take(&"hunt", &"", 7)
	await says("just taken, both in the town")
	print("     bait: ", BeastBait.for_note(job, int(job.offer.id)), " aboard ", ship.deck.covers(ship.to_local(BeastBait.for_note(job, int(job.offer.id)).global_position)))
	ship.put_at(Vector2(job.site.x + 30, job.site.z + 30), 0.0)
	await on_raft(player, Vector3(0.9, 0, 0.6))
	await ticks(20)
	await says("1 is there, 2 in the town")
	var some := jobs.options_for(&"pip", two)
	print("     2 can ask Pip: ", some.map(func(o: Dictionary) -> String: return o.say))
	if not some.is_empty():
		(some[0].do as Callable).call()
	var signs: Array = job.get("_signs")
	job.call("look_at_sign", signs[0], player)
	await says("2 asked in the town, 1 found one thing")
	job.call("look_at_sign", signs[1], player)
	await says("and another. It is %s" % ("its hour" if job.call("is_its_hour") else "not its hour"))
	await through_a_file()
	job = jobs.current
	await says("saved and loaded")
	check("what they know is kept", job.get("part") == &"draw", str(job.get("part")))
	Weather.hour = 17.8
	await says("at its hour")
	var bait := BeastBait.for_note(job, int(job.offer.id))
	for i in 20:
		if bait == null:
			await seconds(0.5)
			bait = BeastBait.for_note(job, int(job.offer.id))
	check("the bait is there after a file", bait != null)
	if bait == null:
		return
	two.go_home(Transform3D(Basis.IDENTITY, ship.to_global(Vector3(-0.8, 0.1, 0.6))))
	await ticks(10)
	two.take_up(bait)
	await says("2 has the bait")
	await ticks(5)
	two.hand_over()
	bait.queue_free()
	await seconds(5.0)
	bait = BeastBait.for_note(job, int(job.offer.id))
	check("the sea had the bait, and there is another", bait != null)
	await says("another bait")
	job.call("_on_ended", two)
	await ticks(20)
	await says("2 has won")
	var won: Trophy = job.get("goods")[0]
	check("whoever ends it has the trophy", two.carrying == won, str(two.carrying))
	two.put_down(3.0)
	await seconds(2.0)
	await says("2 threw it away, it is at %s" % won.global_position.round())
	await through_a_file()
	job = jobs.current
	await says("saved and loaded")
	check("the trophy is still theirs", not (job.get("goods") as Array).is_empty())
	await put(player, jobs.place_of(StringName(job.offer.from)) + Vector3(1.4, 0.1, 1.4))
	print("     1 may say without it: ", could_say(player))
	await tell_them(player)
	check("paid", jobs.current == null)


func _repair() -> void:
	for sort: StringName in [&"pump", &"mast", &"buoy"]:
		var sites := Sites.of(world) # a new one after every load
		var job := await take(&"repair", &"", 7, Repair, sort)
		await says("%s: just taken" % sort)
		var deck := sites.spot(&"pump", "PumpWork").origin if sort == &"pump" else sites.spot(&"light", "Pier").origin
		if sort == &"buoy":
			var b: BellBuoy = job.get("buoy")
			ship.put_at(Vector2(b.global_position.x + 5.5, b.global_position.z), 0.0)
			await on_raft(player, Vector3(-1.2, 0, 0))
		else:
			await put(player, deck + Vector3.UP * 0.1)
		await says("%s: 1 is there, 2 in the town" % sort)
		if sort == &"buoy":
			job.call("_on_fast", player)
		else:
			job.call("_stage_done")
		await says("%s: first part done" % sort)
		await through_a_file()
		job = jobs.current
		await says("%s: saved and loaded" % sort)
		print("     stage ", job.call("stage"))
		if sort == &"buoy" and job.call("stage") == &"fast":
			job.call("_on_fast", player)
			await ticks(5)
		var bolting: Bolting = job.get("bolting")
		if bolting == null:
			check("%s: there is something to bolt" % sort, false)
			continue
		if sort == &"buoy":
			await on_raft(two, Vector3(-1.2, 0, 1.0))
		else:
			await put(two, deck + Vector3(0.8, 0.1, 0))
		bolting.use(player)
		await ticks(4)
		print("     2 is offered: ", bolting.prompt(two), " usable ", bolting.usable(two))
		bolting.use(two)
		await ticks(4)
		check("%s: one has the spanner and the other holds it" % sort, bolting.holder == player and bolting.mate == two)
		player.let_go()
		await ticks(4)
		check("%s: one lets go and the other has the spanner" % sort, bolting.holder == two and bolting.mate == null)
		player.go_home(Transform3D(Basis.IDENTITY, player.global_position))
		await ticks(4)
		bolting.use(player)
		await ticks(4)
		job.set("trouble", 1)
		job.call("_trouble_starts", true)
		await ticks(10)
		check("%s: trouble throws both off it" % sort, bolting.holder == null and bolting.mate == null and player.holding_on == null and two.holding_on == null)
		await says("%s: trouble" % sort)
		await through_a_file()
		job = jobs.current
		await says("%s: trouble, saved and loaded" % sort)
		print("     stage ", job.call("stage"), " trouble ", job.get("trouble"), " fix ", job.get("_fix"))
		if job.get("_fix"):
			job.call("_on_fixed", two)
		await says("%s: 2 dealt with it" % sort)
		jobs.give_up()


func _tow() -> void:
	var job := await take(&"tow", &"", 7)
	await says("just taken")
	var boat := job.get("boat") as AdriftBoat
	var line := job.get("line") as TowLine
	var at := boat.global_position
	var ahead := -boat.global_basis.z
	ship.put_at(Vector2(at.x + ahead.x * 8.0, at.z + ahead.z * 8.0), 0.0)
	await on_raft(player, Vector3(0, 0, 1.0))
	await on_raft(two, Vector3(1, 0, 1.0))
	await ticks(20)
	await says("both there")
	line.use_part(&"coil", player)
	await ticks(10)
	check("1 has the end of the line", player.carrying == line.end)
	print("     2 is offered: '", line.prompt_for(&"coil", two), "'")
	await says("1 has the line")
	line.make_fast(player)
	await says("fast")
	check("made fast", line.fast)
	two.global_position = boat.to_global(Vector3(0, 0.6, 0))
	await seconds(1.5)
	boat.water = 0.62
	await says("half full, 2 is aboard her: %s" % (two.ship == boat))
	await through_a_file()
	job = jobs.current
	boat = job.get("boat")
	line = job.get("line")
	await says("saved and loaded")
	check("the line is still fast after a file", line.fast)
	print("     2 stands on: ", two.ship, " mode ", two.mode)
	line.slip(player)
	await says("1 let the line go")
	line.use_part(&"coil", two)
	await ticks(4)
	print("     2 has: ", two.carrying)
	jobs.give_up()
	await ticks(5)
	check("nobody holds on to a line that is gone", not is_instance_valid(two.carrying) or two.carrying == null, str(two.carrying))


func _stakeout() -> void:
	var job := await take(&"stakeout", &"", 7)
	await says("just taken, by day")
	await put(player, jobs.spot(&"Hide_1").origin + Vector3.UP * 0.1)
	await says("1 is on the dock, by day")
	Weather.hour = 20.6
	await ticks(20)
	await says("after dark, nobody hides")
	key(KEY_C, true)
	await ticks(20)
	await says("1 hides, 2 stands at the board")
	key(KEY_C, false)
	await ticks(20)
	check("1 stays down", player.crouching and player.kept_down)
	await seconds(3.0)
	await put(two, jobs.spot(&"Hide_3").origin + Vector3.UP * 0.1)
	await ticks(10)
	await press(JOY_BUTTON_B)
	await ticks(20)
	await says("both hide")
	check("both are hidden", (job.get("_hiding") as Array).size() == 2, str(job.get("_hiding")))
	var t := 0.0
	(job.get("_plan") as Array).assign([{"at": 0.0, "do": &"thief"}]) # the cat, the drunk and the watch are in test_stakeout.gd
	while job.get("part") == &"wait" and t < 200.0:
		await seconds(1.0)
		t += 1.0
	print("     the thief came after %.0f s" % t)
	await says("the thief is on the dock")
	var thief := job.get("thief") as Thief
	while is_instance_valid(thief) and not thief.is_busy() and t < 300.0:
		await seconds(0.5)
		t += 0.5
	await says("a hand in the locker, after %.0f s" % t)
	check("the thief came", is_instance_valid(thief))
	if not is_instance_valid(thief):
		return
	# both grab at once
	if is_instance_valid(thief):
		thief.use(player)
		thief.use(two)
	await ticks(20)
	check("the second press does not hand them over", job.get("part") == &"choice" and thief.doing == &"caught", String(job.get("part")))
	await says("both grabbed them")
	await seconds(1.0)
	print("     part ", job.get("part"), " choice for 1: ", thief.prompt(player), "  both hear: ", player.hud.message.text, " | ", two.hud.message.text)
	if job.get("part") == &"choice":
		player.go_home(Transform3D(Basis.IDENTITY, thief.global_position + Vector3(1.2, 0.05, 0)))
		two.go_home(Transform3D(Basis.IDENTITY, thief.global_position + Vector3(-1.2, 0.05, 0)))
		await ticks(20)
		# one lets them go and the other hands them over in the same moment
		mouse(MOUSE_BUTTON_RIGHT, true)
		thief.use(two)
		await ticks(4)
		mouse(MOUSE_BUTTON_RIGHT, false)
		await ticks(20)
		check("only one of the two happens", Tales.of(world).handed_over + Tales.of(world).let_go == 1, "%d %d" % [Tales.of(world).handed_over, Tales.of(world).let_go])
		await says("chosen")
		await through_a_file()
		job = jobs.current
		await says("saved and loaded")
		var bag: Array = job.get("goods")
		if not bag.is_empty():
			var c := bag[0] as Cargo
			check("the bag is still called the same after a file", c.title == "bag of " + c.inside and c.inside != "" and c.title != "bag of stolen goods", c.title)
			await put(two, c.global_position + Vector3(0.6, 0.1, 0))
			two.take_up(c)
			await says("2 has the bag")
			await put(player, jobs.place_of(StringName(job.offer.from)) + Vector3(1.4, 0.1, 1.4))
			print("     1 at %s may say " % job.offer.from, could_say(player), "  2 may say ", could_say(two))
		await tell_them(two)
		await ticks(4)
		if jobs.current:
			await put(two, jobs.place_of(StringName(job.offer.from)) + Vector3(1.0, 0.1, 1.0))
			var c := (job.get("goods") as Array)[0] as Cargo if not (job.get("goods") as Array).is_empty() else null
			if c:
				two.take_up(c)
			await says("2 stands there with it")
			print("     1 may say ", could_say(player), "  2 may say ", could_say(two))
			await seconds(0.8)
			check("the mark is there when it is 2 who carries it", Residents.of(world).waits == StringName(job.offer.from), String(Residents.of(world).waits))
			await tell_them(player)
		check("paid", jobs.current == null)


func _survey() -> void:
	var job := await take(&"survey", &"", 7, Survey, &"light")
	await says("just taken, both on the raft at home")
	check("first the block, though the light is close to the town", jobs.words(player).begins_with("Fetch the drawing block"), jobs.words(player))
	var block := job.get("goods")[0] as SketchBlock
	await put(player, jobs.spot(&"DropOff") * Vector3(0, 0.1, 1.5), block.global_position)
	player.take_up(block)
	await says("1 has the block, 2 is in the town")
	ship.put_at(Vector2(job.site.x + 40, job.site.z + 30), 0.0)
	await on_raft(two, Vector3(1, 0, 1.0))
	await says("2 is at the place on the raft, 1 still in the town with the block")
	await on_raft(player, Vector3(0, 0, 1.0))
	block = job.get("goods")[0]
	await ticks(10)
	player.take_up(block)
	await says("both there, 1 holds the block")
	player.hand_over()
	block.let_go(Transform3D(Basis.IDENTITY, ship.to_global(Vector3(6, 0.4, 0))), Vector3.ZERO)
	await seconds(1.5)
	await says("1 dropped it in the sea")
	check("both are told to pick it up", jobs.words(player).begins_with("Pick up the drawing block") and jobs.words(two) == jobs.words(player), jobs.words(two))
	await through_a_file()
	job = jobs.current
	await says("saved and loaded")
	block = job.get("goods")[0]
	block.drawn = 1.0
	job.call("_on_drawn", player)
	await says("drawn")
	await put(two, jobs.place_of(StringName(job.offer.from)) + Vector3(1.4, 0.1, 1.4))
	print("     2 in the town without the block may say ", could_say(two))
	await tell_them(two)
	check("paid", jobs.current == null)


# ---------------------------------------------------------------- in and out

func _comes_and_goes() -> void:
	# 2 has the goods and leaves
	var job := await take(&"delivery", &"", 7)
	var crate := job.get("goods")[0] as Cargo
	await put(two, jobs.spot(&"DropOff") * Vector3(0, 0.1, 1.5), crate.global_position)
	two.take_up(crate)
	await says("2 has it")
	world.go_out()
	await seconds(1.0)
	await says("2 left with it")
	check("it stays where they stood", is_instance_valid(crate) and crate.state != Carried.State.HELD and crate.holder == null, str(crate.state) if is_instance_valid(crate) else "gone")
	await sit_down()
	await says("2 is back")
	check("2 has the same job", two.goals.which == &"job", two.goals.now)
	var strip := two.hud.get_node(^"Compass") as Compass
	await ticks(30)
	check("and a compass with the mark", strip.visible and strip._marks.any(func(m: Dictionary) -> bool: return m.what == &"job"))
	print("     2 is at ", two.global_position.round(), " 1 at ", player.global_position.round(), " raft at ", ship.global_position.round())
	# 2 helps with the other end and leaves
	crate.heavy = true
	await put(player, crate.global_position + Vector3(0.9, 0.1, 0))
	player.take_up(crate)
	await put(two, player.global_position + Vector3(1.4, 0.05, 0))
	crate.use(two)
	await ticks(5)
	check("2 has the other end", crate.helper == two)
	world.go_out()
	await seconds(0.5)
	check("and leaves", crate.helper == null and is_instance_valid(player) and player.carrying == crate and is_equal_approx(crate.slows, crate._usual), "%s %s %.2f %.2f" % [crate.helper, player.carrying, crate.slows, crate._usual])
	await sit_down()
	# 2 passes out with it
	player.put_down()
	await seconds(1.0)
	await put(two, crate.global_position + Vector3(0.9, 0.1, 0))
	two.take_up(crate)
	await ticks(5)
	two.needs.process_mode = Node.PROCESS_MODE_INHERIT
	two.needs.harm(500.0, &"cut")
	await seconds(1.0)
	check("2 is down, and the crate is on the ground", two.mate.is_down() and crate.state != Carried.State.HELD, "%s %s" % [two.mate.is_down(), crate.state])
	await says("2 is down")
	two.needs.recover()
	two.mate.up_again()
	two.needs.process_mode = Node.PROCESS_MODE_DISABLED
	# they change places in the middle
	await put(player, crate.global_position + Vector3(0.9, 0.1, 0))
	player.take_up(crate)
	await ticks(5)
	world.swap_places()
	await seconds(0.6)
	await says("they changed places")
	check("nobody lost it", is_instance_valid(crate) and jobs.current == job)


# ---------------------------------------------------------------- the way up to Ines Marrow

func _gate() -> void:
	var gate: TownDoor = null
	for n in get_tree().get_root().find_children("*", "TownDoor", true, false):
		if (n as TownDoor).kind == &"bridge":
			gate = n
	check("there is a gate", gate != null)
	if gate == null:
		return
	town.trust = 0
	ship.put_at(Vector2.ZERO, 0.0)
	await on_raft(player, Vector3(0, 0, 0.6))
	await on_raft(two, Vector3(0.9, 0, 0.6))
	await seconds(1.5) # it stays open for as long as somebody is about
	await put(two, gate.global_position + Vector3(3, 0.2, 3))
	await put(player, jobs.spot(&"Board") * Vector3(0, 0.1, -2.0))
	await seconds(1.2)
	check("shut to strangers", not gate.open and not town.lets_you_up())
	for luck in 40: # rescues never come from her before that
		var note := jobs.make(&"rescue", &"", luck)
		if note.from == "marrow":
			check("a rescue from her while it is shut", false, str(luck))
	var job := await take(&"delivery", &"lie", 5)
	job.offer.from = "marrow"
	jobs.changed()
	await seconds(1.2)
	check("still shut while the goods are out there", not gate.open)
	job.has_got()
	job.step_to(&"back")
	await seconds(1.2)
	check("a job that ends with her opens it", gate.open and town.lets_you_up())
	await says("the job ends with Ines Marrow")
	var folk := Residents.of(world)
	print("     she says: ", folk.greeting(&"marrow"))
	await tell_them(player)
	check("paid", jobs.current == null)
	await seconds(1.2)
	check("it stays open while somebody is about", gate.open)
	await put(two, jobs.spot(&"Board") * Vector3(1, 0.1, -2.0))
	print("     the board is %.0f m from the gate" % jobs.spot(&"Board").origin.distance_to(gate.global_position))
	await put(two, jobs.spot(&"Board") * Vector3(1, 0.1, -2.0))
	ship.put_at(Vector2.ZERO, 0.0)
	await on_raft(player, Vector3(0, 0, 0.6))
	await on_raft(two, Vector3(0.9, 0, 0.6))
	await seconds(1.5)
	check("and shuts when they have gone", not gate.open, "trust %s" % town.trust)
	# the lie leads to her
	job = await take(&"repair", &"lie", 5)
	job.has_got()
	job.step_to(&"back")
	await seconds(3.0)
	await says("what it really is, for %s" % JobNote.name_of(job.twist.other()))
	check("and a lie that leads to her opens it as well", job.twist.other() != &"marrow" or gate.open)


## Whoever waits to hear about the job has a mark over their head and waves, and it doesn't matter which of the two comes by.
func _wave() -> void:
	var folk := Residents.of(world)
	var mark := folk.get_node(^"Mark") as Label3D
	for near: Player in [player, two]:
		var job := await take(&"delivery", &"", 7)
		var them := folk.resident(StringName(job.offer.from))
		var far := two if near == player else player
		ship.put_at(Vector2.ZERO, 0.0)
		await on_raft(far, Vector3(0, 0, 0.6))
		await before(near, them)
		await put(near, near.global_position + (near.global_position - them.global_position).normalized() * 3.0, them.figure.face())
		await seconds(1.0)
		check("%d: no mark while the goods are out there" % (near.number + 1), folk.waits == &"" and not mark.visible)
		job.has_got()
		job.step_to(&"back")
		await seconds(1.0)
		check("%d: then there is one over %s" % [near.number + 1, them.title], folk.waits == them.who_is and mark.visible and mark.text == "!" and mark.global_position.distance_to(them.over_the_head()) < 3.0, "%s, %.1f m off" % [folk.waits, them.near])
		var waved := false
		for i in 200:
			await ticks(3)
			waved = waved or float(them.figure.get("_busy")) > 1.4
		check("%d: and they wave" % (near.number + 1), waved, "%.1f m" % them.near)
		await tell_them(near)
		await seconds(0.6)
		check("%d: and no longer once it is paid" % (near.number + 1), jobs.current == null and not mark.visible)


## Whoever took the lift bags out of the net leaves the game with them.
func _bags() -> void:
	var job := await take(&"salvage", &"", 7, Salvage, &"motor")
	(job.get("_net") as WorkSpot).finished.emit(two)
	await ticks(5)
	check("2 has the lift bags", two.pockets.have(Lift.BAG) == 2 and job.get("loan"))
	await seconds(22.0)
	check("nobody gets more of them for nothing", job.get("loan"))
	world.go_out()
	await seconds(22.0)
	var net := job.get("_net") as WorkSpot
	check("2 has left with them, and two more are in the net", not job.get("loan") and net.is_open and net.done == 0, "%s %s" % [job.get("loan"), net.is_open])
	await says("2 has gone, bags and all")
	net.finished.emit(player)
	await ticks(5)
	check("1 can go on", player.pockets.have(Lift.BAG) == 2)
	player.pockets.use_up(Lift.BAG)
	player.pockets.use_up(Lift.BAG)
	await seconds(22.0)
	check("but only once", job.get("loan"))
	await sit_down()


# ---------------------------------------------------------------- the odd things that people do

func _odd() -> void:
	# goods left on the home island, and everybody sails away
	var job := await take(&"delivery", &"", 7)
	var crate := job.get("goods")[0] as Cargo
	ship.put_at(Vector2.ZERO, 0.0)
	await put(player, Vector3(-20.0, 3.0, -38.0))
	await put(two, Vector3(-18.5, 3.0, -39.0))
	crate.let_go(Transform3D(Basis.IDENTITY, player.global_position + Vector3(0.9, 0.8, 0)), Vector3.ZERO)
	await seconds(2.0)
	var there := crate.global_position
	await put(player, jobs.spot(&"Board") * Vector3(0, 0.1, -2.0))
	await put(two, jobs.spot(&"Board") * Vector3(1, 0.1, -2.0))
	await seconds(5.0)
	await says("the goods are on the home island at %s" % there.round())
	check("they stay on the island", is_instance_valid(crate) and crate.global_position.distance_to(there) < 1.0, str(crate.global_position - there))
	await through_a_file()
	job = jobs.current
	crate = job.get("goods")[0] as Cargo
	check("and after a file", crate.global_position.distance_to(there) < 1.5, str(crate.global_position - there))
	await says("and after a file")
	# on the landing of another place, not theirs
	jobs.give_up()
	await seconds(0.5)
	check("nothing left of it", not Loose.of(world).all().any(func(c: Carried) -> bool: return c is Cargo), str(Loose.of(world).all()))
	# every job let go half way, and another of the same kind
	for kind: StringName in Jobs.KINDS:
		job = await take(kind, &"", 3)
		var things := Loose.of(world).all().size()
		await ticks(10)
		job.set(&"ashore", true)
		job.set(&"in_port", true)
		job.has_got()
		job.step_to(&"back")
		await ticks(10)
		var note := StringName(job.offer.from)
		check("%s: there is somebody to go to" % kind, jobs.mark().is_finite() and jobs.words(two) != "", jobs.words(two).replace("\n", " / "))
		jobs.give_up()
		await ticks(20)
		job = await take(kind, &"", 4)
		await ticks(10)
		print("     %s: %d loose things, then %d" % [kind, things, Loose.of(world).all().size()])
		check("%s: another one starts afresh" % kind, jobs.current != null and jobs.current.step == &"out" and not jobs.current.has_it, "%s, %s" % [jobs.current.step, jobs.words(two).replace("\n", " / ")])
		check("%s: and nobody pays for the old one" % kind, not jobs.options_for(note, player).any(func(o: Dictionary) -> bool: return o.get("first", false)))
	jobs.give_up()
	# at ten to six in the evening, and into the night
	Weather.hour = 17.8
	job = await take(&"delivery", &"", 7)
	Weather.hour = 21.0
	await seconds(2.0)
	job.has_got()
	job.step_to(&"back")
	await says("it is night, back in the town")
	var them := Residents.of(world).resident(StringName(job.offer.from))
	check("whoever pays is there at night, by the mark", them != null and them.global_position.distance_to(jobs.mark()) < 4.0, "%s, %s" % [them.global_position.round(), jobs.mark().round()])
	await tell_them(two)
	check("and pays", jobs.current == null)
	# the fish that the job wanted is sold
	Weather.hour = 10.0
	job = await take(&"catch", &"", 11)
	var kind := StringName(job.offer.what)
	var tub := Loose.of(world).drop(&"fish_bucket", Transform3D(Basis.IDENTITY, jobs.place_of(&"nan") + Vector3(1.5, 0.3, 1.5)), Vector3.ZERO, {"full": true}) as FishBucket
	await ticks(5)
	tub.fish = {"kind": kind, "kilos": (Species.ALL[kind].kilos as Vector3).y, "by": 0}
	await seconds(1.0)
	await says("the fish is in a tub beside Nan")
	check("ready to hand in", job.step == &"back", String(job.step))
	tub.take_fish()
	await seconds(1.0)
	await says("somebody has sold it")
	check("and the job starts over", job.step != &"back", String(job.step))
