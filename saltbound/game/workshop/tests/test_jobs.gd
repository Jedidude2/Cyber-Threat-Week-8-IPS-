extends "res://workshop/tests/kit_for_jobs.gd"
## The board, taking a job, the steps it goes through, the twist that comes with it, being paid, and saving half way.

func run() -> void:
	find_them()
	check("the town and its work are there", jobs != null and town != null)
	await the_real_ones()
	pretend()
	await the_board()
	await from_start_to_end()
	await half_way_in_a_file()
	how_you_stand()
	how_big_the_sea_is()


# ---------------------------------------------------------------- real jobs, with real buttons

func the_real_ones() -> void:
	quiet()
	Weather.hour = 10.0
	await ticks(40)
	await at_the_board()
	await a_delivery()
	if jobs.current:
		jobs.give_up()
	await a_catch()
	if jobs.current:
		jobs.give_up()
	await two_with_one_crate()
	await waiting_for_the_dark()
	Weather.hour = 17.0
	ship.put_at(Vector2.ZERO, 0.0)
	await put_on_deck(Vector3.ZERO)


## A note of this kind and twist, on the board by itself.
func only_note(kind: StringName, twist := &"", luck := 7) -> void:
	jobs.offers.assign([jobs.make(kind, twist, luck)])
	jobs.board_changed.emit()


func at_the_board() -> void:
	jobs.offers.assign([jobs.make(&"delivery", &"", 1), jobs.make(&"delivery", &"", 2), jobs.make(&"delivery", &"", 3)])
	jobs.board_changed.emit()
	await stand_before(&"Board", 1.6)
	var bag := BagScreen.of(player)
	check("the board can be read", player.hud.use_label.visible and player.hud.use_label.text.contains("Read the job board"), player.hud.use_label.text)
	await tap(KEY_E)
	await ticks(20)
	check("E opens it", bag.open and bag.page() is BoardPage)
	var page := bag.page() as BoardPage
	await tap(KEY_D)
	await ticks(12)
	check("D goes to the next note", page != null and page.at == 1)
	var note := jobs.offers[1].duplicate(true)
	await tap(KEY_SPACE)
	await ticks(4)
	check("Space takes it", jobs.current != null and jobs.current.offer.id == note.id and jobs.offers.size() == 2)
	await seconds(1.2)
	check("and the page closes by itself", not bag.open)
	check("what to do now is where the goal was", player.goals.which == &"job" and player.goals.now.begins_with("Fetch the"), player.goals.now)
	var strip := player.hud.get_node(^"Compass") as Compass
	check("the compass has a mark for it", strip.visible and strip._marks.any(func(m: Dictionary) -> bool: return m.what == &"job"), str(strip._marks))
	await tap(KEY_E)
	await ticks(20)
	await tap(KEY_G)
	await ticks(10)
	check("letting go is asked twice", jobs.current != null)
	await tap(KEY_G)
	await ticks(10)
	check("and then it is gone, and the board is there again", jobs.current == null and bag.open and jobs.offers.size() == 2)
	await tap(KEY_TAB)
	await ticks(20)
	check("the goals are back", not bag.open and player.goals.which != &"job", player.goals.now)
	Weather.hour = 22.0
	await ticks(10)
	await tap(KEY_E)
	await ticks(10)
	check("by night it is shut", not bag.open and player.hud.use_label.text.contains("Come back in the morning"), player.hud.use_label.text)
	Weather.hour = 10.0


func a_delivery() -> void:
	only_note(&"delivery", &"", 7)
	jobs.take(0, player)
	await ticks(60)
	var job := jobs.current
	var crate := job.get("goods")[0] as Cargo
	check("it stands on the dock", crate != null and crate.global_position.distance_to(jobs.spot(&"DropOff").origin) < 1.5 and jobs.mark().distance_to(crate.global_position) < 0.5)
	var edge := await raft_by(&"DropOff")
	var from := jobs.spot(&"DropOff")
	await stand(from * Vector3(0, 0.1, 1.5), crate.global_position)
	await tap(KEY_E)
	await ticks(10)
	check("take it up", player.carrying == crate and job.has_it, player.hud.use_label.text)
	check("and the mark is where it goes", jobs.mark().distance_to(job.site) < 0.1)
	await walk_to(from * Vector3(0, 1.0, -edge - 6.0), 400, func() -> bool: return player.ship == ship and ship.to_local(player.global_position).z < 0.7)
	check("walk aboard with it", player.ship == ship and player.carrying == crate, "%s at %s, %.1f m" % [player.ship, ship.to_local(player.global_position), edge])
	await click(MOUSE_BUTTON_RIGHT)
	await seconds(1.5)
	check("put it down on the raft", crate.aboard == ship and crate.condition > 0.9, "%.2f" % crate.condition)
	var good := crate.condition
	crate.condition = 0.3
	crate._show_knocks()
	check("a knocked one leans", (crate.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D)[0] as Node3D).basis.y.normalized().angle_to(Vector3.UP) > 0.1)
	crate.condition = good
	crate._show_knocks()
	var landing := job.get("landing") as Landing
	var out := landing.global_basis.z
	ship.put_at(Vector2(landing.global_position.x, landing.global_position.z) + Vector2(out.x, out.z) * 4.4, 0.0)
	await put_on_deck(Vector3(-0.8, 0, 0.6))
	await ticks(30)
	check("it came along, and so did you", crate.aboard == ship and player.ship == ship and job.is_there and job.step == &"work", String(job.step))
	look_at_spot(crate.global_position)
	await ticks(6)
	if player.global_position.distance_to(crate.global_position) > 1.8:
		await walk_to(crate.global_position, 60, func() -> bool: return player.global_position.distance_to(crate.global_position) < 1.2)
		look_at_spot(crate.global_position)
		await ticks(6)
	await tap(KEY_E)
	await ticks(10)
	check("take it up again", player.carrying == crate)
	await walk_to(landing.global_position + Vector3.UP * 1.4, 300, func() -> bool: return Vector2(landing.to_local(player.global_position).x, landing.to_local(player.global_position).z).length() < 1.3, [6, 60, 120])
	await ticks(30)
	look_at_spot(landing.global_position + Vector3.UP * 0.6)
	await ticks(10)
	await click(MOUSE_BUTTON_RIGHT)
	await seconds(1.5)
	check("put down on the landing it is delivered", job.step == &"back" and job.goods.is_empty(), "%s  you are at %s and it is at %s, %s" % [job.step, landing.to_local(player.global_position), landing.to_local(crate.global_position) if is_instance_valid(crate) else Vector3.ZERO, crate.state if is_instance_valid(crate) else -1])
	check("whoever waited for it has it in their arms", job.keeper.parcel == crate and not crate.is_in_group(&"loose") and not crate.is_in_group(&"cargo"))
	check("now it is back to whoever asked", jobs.mark().distance_to(jobs.place_of(StringName(job.offer.from))) < 0.1 and jobs.words(player).begins_with("Go back to"))
	var money := Crew.of(world).money
	var pays := int(job.offer.pays)
	town.unpack({})
	await talk_to(StringName(job.offer.from), "Your parcel got there")
	check("and be paid", jobs.current == null and Crew.of(world).money - money >= int(pays * 0.85) and town.trust == 1, "%d of %d" % [Crew.of(world).money - money, pays])
	var coins := player.hud.get_node(^"PayDay") as PayDay
	check("with coins, and what the town got out of it", coins.visible and coins.pay >= int(pays * 0.85) and coins.lines.size() >= 2, str(coins.lines))
	await walk_away()
	await seconds(3.0)
	check("which doesn't stay", not coins.visible)
	town.unpack({})


## From the board, with a rod, to a living fish in a tub in front of Nan.
func a_catch() -> void:
	Weather.hour = 10.0
	jobs.offers.assign([jobs.make(&"catch", &"", 11)])
	jobs.board_changed.emit()
	await stand_before(&"Board", 1.6)
	await tap(KEY_E)
	await ticks(20)
	await tap(KEY_SPACE)
	await seconds(1.2)
	var job := jobs.current
	check("an order for a fish", job != null and job.offer.kind == "catch" and Species.ALL.has(StringName(job.offer.what)), str(job.offer) if job else "")
	var kind := StringName(job.offer.what)
	var note_pays := int(job.offer.pays)
	ship.put_at(Vector2(job.site.x, job.site.z), 0.0)
	await put_on_deck(Vector3(0.9, 0, 0.6)) # beside the mast, not behind it
	give({&"timber": 6, &"rope": 6, &"scrap": 3})
	player.hands.give(&"rod")
	await ticks(10)
	check("there you are told what to do", jobs.words(player).begins_with("Catch a") and job.step == &"work", jobs.words(player))
	var n := 0
	for i in 400:
		n += int(Bites.pick(job.site + Vector3(5, 0, 5), 11.0, &"", 0.4, 0.0, Weather.hour) == kind)
	var elsewhere := 0
	for i in 400:
		elsewhere += int(Bites.pick(job.site + Vector3(80, 0, 90), 11.0, &"", 0.4, 0.0, Weather.hour) == kind)
	check("it bites far better there", n > 130 and n > elsewhere * 1.5, "%d and %d of 400" % [n, elsewhere])
	await seconds(1.5)
	check("and birds show the place", Shoals.of(world).left > 60.0 and Shoals.of(world).where.distance_to(job.site) < 20.0)
	var tub := Loose.of(world).drop(&"fish_bucket", ship.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.9, 0.4, -0.6)), Vector3.ZERO, {"full": true}) as FishBucket
	await seconds(1.0)
	var _fish := BigFish.hand_to(player, {"kind": kind, "kilos": (Species.ALL[kind].kilos as Vector3).y * 1.5, "by": 0})
	await ticks(30)
	check("in your arms it counts at once", job.has_it and job.step == &"back" and jobs.words(player).contains("out of the water"), jobs.words(player))
	await use_it(tub, "in the bucket")
	await ticks(25)
	check("and it is better off in the tub", tub.fish.get("kind") == kind and jobs.words(player).contains("in the tub"), "%s, %s" % [player.hud.use_label.text, jobs.words(player)])
	check("nobody takes it off you from this far", jobs.options_for(StringName(job.offer.from), player).is_empty())
	await use_it(tub, "Pick up")
	check("take the tub up", player.carrying == tub, "%s, %.1f m" % [player.hud.use_label.text, player.camera.global_position.distance_to(tub.global_position)])
	var from := StringName(job.offer.from)
	tub = player.hand_over() as FishBucket # and here it is, so that nothing gets spilt on the way
	var t := jobs.spot(StringName(String(from).to_pascal_case()))
	await stand_before(StringName(String(from).to_pascal_case()), 1.5, 1.2)
	tub.let_go(t * Transform3D(Basis.IDENTITY, Vector3(0.9, 0.3, -2.2)), Vector3.ZERO)
	await seconds(1.0)
	var money := Crew.of(world).money
	var trust := town.trust
	await talk_to(from, "Your ")
	check("hand it over alive, and be paid by weight", jobs.current == null and tub.fish.is_empty() and Crew.of(world).money - money > int(note_pays), "%d for %d" % [Crew.of(world).money - money, note_pays])
	check("and three jars of her bait", player.pockets.have(&"bait") == 3 and town.trust == trust + 1)
	await walk_away()
	tub.queue_free()
	await nans_bait()
	town.unpack({})


## One takes it up and the other takes the other end, with a controller. Together they are faster, and it hangs between them.
func two_with_one_crate() -> void:
	var two := world.come_in(PlayerInput.Kind.CONTROLLER, 1)
	two.needs.process_mode = Node.PROCESS_MODE_DISABLED
	var t := jobs.spot(&"DropOff")
	var crate := Loose.of(world).drop(&"cargo_crate", t * Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0)), Vector3.ZERO, {}) as Cargo
	crate.stand_at(t)
	await seconds(1.0)
	player.go_home(Transform3D(Basis.IDENTITY, t * Vector3(0, 0.1, -1.5)))
	two.go_home(Transform3D(Basis.IDENTITY, t * Vector3(0, 0.1, 1.5)))
	await seconds(0.6)
	check("somebody takes it up", await use_it(crate, "Pick up") and player.carrying == crate, player.hud.use_label.text)
	var alone := crate.slows
	for i in 40:
		look_with(two, crate.global_position)
		await ticks(1)
		if two.hud.use_label.visible and two.hud.use_label.text.contains("other end"):
			break
	check("the other one can take the other end", two.hud.use_label.text.contains("Take the other end"), two.hud.use_label.text)
	button(JOY_BUTTON_X, true, 1)
	await ticks(4)
	button(JOY_BUTTON_X, false, 1)
	await ticks(30)
	check("and that makes it lighter for both", crate.helper == two and two.helping == crate and crate.slows < alone * 0.5, "%.2f, then %.2f" % [alone, crate.slows])
	var between := (player.global_position + two.global_position) * 0.5
	check("it hangs between them", Vector2(crate.global_position.x - between.x, crate.global_position.z - between.z).length() < 0.45, "%.2f m off" % Vector2(crate.global_position.x - between.x, crate.global_position.z - between.z).length())
	two.go_home(Transform3D(Basis.IDENTITY, t * Vector3(6, 0.1, 1.5)))
	await ticks(10)
	check("too far away, and one has it alone again", crate.helper == null and two.helping == null and is_equal_approx(crate.slows, alone))
	await click(MOUSE_BUTTON_RIGHT)
	await ticks(10)
	crate.queue_free()
	world.go_out()
	await ticks(10)


## A job for the night: something to see by day, and a bunk that makes it dark.
func waiting_for_the_dark() -> void:
	jobs.offers.assign([jobs.make(&"catch", &"", 1), jobs.make(&"delivery", &"", 2)])
	jobs.night_on = -1
	Weather.hour = 13.2
	await ticks(5)
	var night := jobs.offers.filter(func(o: Dictionary) -> bool: return o.twist == "night")
	check("in the afternoon a note for the night goes up", night.size() == 1 and jobs.offers.size() <= 3, str(jobs.offers.map(func(o: Dictionary) -> String: return o.kind + " " + o.twist)))
	jobs.offers.assign([jobs.make(&"delivery", &"night", 7)])
	jobs.take(0, player)
	await raft(4, 4)
	ship.deck.add_thing(&"bunk", Vector2i(1, -1), 1)
	var bed: Bunk = null
	for t in Land.all_things(world):
		if t is Bunk:
			bed = t
	player.needs.until_tired = 900.0
	player.needs.health = 100.0
	check("a bunk knows that you wait for the dark", bed.prompt(player) == "Sleep until dark", bed.prompt(player))
	bed.use(player)
	await seconds(4.0)
	check("and when you get up it is", Weather.hour > 19.0 and Weather.hour < 20.0 and Weather.is_night(), "%.1f o'clock" % Weather.hour)
	check("with somebody up at last", jobs.current.twist.allows(player))
	check("now you could sleep until the morning", jobs.wake_at() < 0.0)
	jobs.give_up()
	Weather.hour = 10.0
	await ticks(5)


## Rarer fish come for a while once some of it has been in the water.
func nans_bait() -> void:
	var at := Vector3(150, 0, -20)
	var rare := func() -> int:
		var n := 0
		for i in 600:
			n += int(Species.ALL[Bites.pick(at, 11.0, &"raw_fish", 0.0, 0.0, 12.0)].rare > 0)
		return n
	var before: int = rare.call()
	Bites.spice(at)
	var after: int = rare.call()
	check("Nan's bait brings rarer fish", after > before * 1.1, "%d, then %d of 600" % [before, after])
	var rod := player.hands.tool_named(&"rod") as RodTool
	player.pockets.add(&"raw_fish", 1)
	check("it doesn't go on the hook by itself", rod._bait_now() == &"raw_fish")
	player.pockets.pay({&"raw_fish": 1})
	check("not even when there is nothing else", rod._bait_now() == &"")


# ---------------------------------------------------------------- what they all share

## Only pretend jobs, so that this test is about what they share.
func pretend() -> void:
	for kind in Jobs.KINDS:
		jobs._scripts["res://scripts/job_%s.gd" % kind] = load("res://workshop/tests/job_pretend.gd")
	for twist in Jobs.TWISTS:
		jobs._scripts["res://scripts/twist_%s.gd" % twist] = load("res://workshop/tests/twist_pretend.gd")


func the_board() -> void:
	var pairs := {}
	for i in 60:
		jobs.deal()
		var kinds := {}
		for d in jobs.offers:
			kinds[d.kind] = true
			pairs[d.kind + " " + d.twist] = true
		if kinds.size() != 3:
			check("three different kinds on the board", false, str(jobs.offers))
			return
	check("three different kinds on the board, every time", true, "%d pairs in 60 days" % pairs.size())
	var pays := func(twist: StringName) -> float:
		var all := 0.0
		for i in 40:
			all += jobs.make(&"delivery", twist).pays
		return all / 40.0
	check("a harder twist pays more", pays.call(&"rivals") > pays.call(&"lie") * 1.2 and pays.call(&"lie") > 100.0, "%.0f and %.0f" % [pays.call(&"rivals"), pays.call(&"lie")])
	var one := jobs.make(&"catch", &"storm", 5)
	var two := jobs.make(&"catch", &"storm", 5)
	check("the same seed makes the same job", one.where == two.where and one.pays == two.pays and one.from == two.from)


func from_start_to_end() -> void:
	jobs.deal()
	var note := jobs.offers[1].duplicate(true)
	check("take the second one", jobs.take(1) and jobs.current != null and jobs.current.offer.id == note.id and jobs.offers.size() == 2)
	check("only one at a time", not jobs.take(0))
	var job := jobs.current
	var twist: Twist = job.twist
	check("the twist changes where it is and what it says", jobs.mark().distance_to(job.site + Vector3(100, 0, 0)) < 0.1 and jobs.words(player) == "out!")
	await ticks(3)
	check("nobody is there yet", not job.is_there and twist.get("heard").is_empty())
	player.go_home(Transform3D(Basis.IDENTITY, job.site + Vector3(3, 1, 0)))
	await ticks(5)
	check("then somebody arrives", job.is_there and twist.get("heard") == ["arrived"])
	job.has_got()
	job.has_got()
	job.step_to(&"back")
	check("they get it once", twist.get("heard") == ["arrived", "got"] and jobs.words(player) == "back!")
	var say := jobs.options_for(StringName(job.offer.from), player)
	check("whoever wanted it can be told", say.size() == 1 and jobs.options_for(&"somebody_else", player).is_empty())
	var money := Crew.of(world).money
	(say[0].do as Callable).call()
	check("paid what the note said", Crew.of(world).money == money + int(note.pays) and jobs.current == null and job.get("cleared"))
	check("the town likes you more and has something new", town.trust == 1 and town.grown.size() == 1, str(town.grown))
	for i in 30:
		jobs.deal()
		if jobs.offers.any(func(d: Dictionary) -> bool: return d.kind == note.kind and d.twist == note.twist):
			check("never the same pair twice running", false)
	jobs.take(0)
	jobs.give_up()
	check("you can let one go", jobs.current == null and town.trust == 1)
	await put_on_deck(Vector3(0, 0, 0))


func half_way_in_a_file() -> void:
	jobs.deal()
	jobs.take(0)
	jobs.current.is_there = true
	jobs.current.has_it = true
	jobs.current.step = &"back"
	var note := jobs.current.offer.duplicate(true)
	var text := JSON.stringify(jobs.pack())
	jobs.give_up()
	jobs.offers.clear()
	jobs.unpack(JSON.parse_string(text))
	check("a job is carried on from a file", jobs.current != null and jobs.current.step == &"back" and jobs.current.has_it and jobs.current.get_meta(&"n", 0) == 7 and int(jobs.current.offer.id) == int(note.id) and jobs.current.site.distance_to(Jobs.where(note)) < 0.1)
	check("and so is the board", jobs.offers.size() == 2)
	for bad: Variant in [{}, {"job": 4, "offers": "no"}, {"job": {"offer": {"kind": "catch"}}, "offers": [1, {}, {"kind": "nothing"}]}, {"job": {"offer": {"kind": "catch", "twist": "x", "from": "", "title": "", "says": "", "id": 1, "pays": 1, "seed": 1, "where": [1, "a"]}}}]:
		jobs.unpack(bad)
		if jobs.current or not jobs.offers.is_empty():
			check("a damaged file does no harm", false, str(bad))
			return
	check("a damaged file does no harm", true)
	await ticks(2)


func how_you_stand() -> void:
	town.unpack({})
	town.did_a_job(&"tow")
	check("the bridge is shut to strangers", not town.bridge_is_open())
	town.did_a_job(&"tow")
	check("two jobs open it", town.bridge_is_open() and town.grown == [&"boat_cafe", &"garden_1"], str(town.grown))
	town.betray()
	check("sell the filter and it is shut, and everything is dear", not town.bridge_is_open() and town.dearer() == 2.0)
	for i in 3:
		town.did_a_job(&"catch")
	check("three more jobs and it is forgotten", town.bridge_is_open() and town.dearer() == 1.0)
	town.ban("You drew a spear")
	var left := town.banned_until - Town.now()
	check("off the docks until morning", town.is_banned() and left > 0.0 and left <= 24.0, "%.1f hours" % left)
	var before := JSON.stringify(town.pack())
	town.unpack(JSON.parse_string(before))
	check("all of it is kept", JSON.stringify(town.pack()) == before)
	town.unpack({"grown": ["rubbish", 5], "trust": -4, "banned_until": 1e9})
	check("and rubbish is not", town.grown.is_empty() and town.trust == 0 and town.banned_until < Town.now() + 48.0)
	town.unpack({})


func how_big_the_sea_is() -> void:
	var to := Places.ALL[&"town"].at as Vector2
	check("the raft can get to the town and past it", Places.off_middle(to).length() < 1.0 and Places.off_middle(to * 1.3).length() < Places.END and Places.off_middle(Vector2(-400, 0)).length() > Places.END)
	check("and to every place there is", Places.ALL.values().all(func(p: Dictionary) -> bool: return Places.off_middle(p.at).length() < Places.END - 60.0))
	var ray := PhysicsRayQueryParameters3D.create(Vector3(to.x + 160, 0, to.y - 160), Vector3(to.x + 160, -40, to.y - 160), 16)
	check("there is a sea bed all the way", not world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty())
