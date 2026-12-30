extends "res://workshop/tests/test_kit.gd"
## The supply run from the first word on the bridge to the board over the berth, with real presses: asking, boarding the barge in a
## storm, getting the filter out of her hold and onto the raft, the voice on the radio, both endings, saving half way, and two players.

var run_now: SupplyRun
var folk: Residents
var town: Town


func _init() -> void:
	peaceful = true


func run() -> void:
	var only := OS.get_environment("PART")
	for part: String in ["asks", "gets_it", "brings_it_home", "sells_it", "half_way", "two_of_us"]:
		if only == "" or part in only.split(","):
			await fresh()
			await call(part)
			let_go()


func fresh() -> void:
	run_now = SupplyRun.of(world)
	folk = Residents.of(world)
	town = Town.of(world)
	run_now.unpack({})
	town.unpack({})
	Jobs.of(world).unpack({})
	for thing in Loose.of(world).all():
		thing.queue_free()
	Crew.of(world).money = 0
	Weather.unpack({})
	Weather.held = false
	Weather.skip_to(11.0)
	Weather.held = true
	await raft(3, 3)


func until(what: Callable, limit: float) -> bool:
	for i in int(limit * 30.0):
		if what.call():
			return true
		await ticks(2)
	return what.call()


func anchor_at(x: float, z: float, turn := 0.0) -> void:
	(ship.get_node("Anchor") as Anchor).unpack({"x": x, "z": z, "turn": turn})
	await ticks(3)


# ---------------------------------------------------------------- on the bridge

func page(p := player) -> TalkPage:
	var bag := BagScreen.of(p)
	return bag.guest as TalkPage if bag.open else null


func stand_by_marrow(p := player) -> void:
	var them := folk.resident(&"marrow")
	await until(func() -> bool: return them.is_here(), 4.0)
	p.go_home(Transform3D(Basis.IDENTITY, them.global_position - them._home.basis.z * 2.1 + Vector3.UP * 0.05))
	await seconds(0.8)
	var way := them.figure.face() - p.camera.global_position
	p.yaw = atan2(-way.x, -way.z)
	p.pitch = atan2(way.y, Vector2(way.x, way.z).length())
	await ticks(8)


func hear_them_out() -> Array[String]:
	var all: Array[String] = []
	for i in 14:
		if page() == null:
			break
		if all.is_empty() or all[-1] != page().line:
			all.append(page().line)
		if page()._after.is_empty():
			break
		await tap(KEY_SPACE)
		await ticks(6)
	return all


## Finds a line that begins like this with the arrow keys, and says it.
func say_it(says: String) -> bool:
	for i in 14:
		var on := page()
		if on == null or on.at >= on._choices.size():
			return false
		if (on._choices[on.at].say as String).begins_with(says):
			await tap(KEY_SPACE)
			await ticks(8)
			return true
		await tap(KEY_DOWN)
		await ticks(3)
	return false


func talk_to_marrow() -> bool:
	await stand_by_marrow()
	await tap(KEY_E)
	await ticks(30)
	await hear_them_out()
	return page() != null


func asks() -> void:
	check("the run is in the game", run_now != null and get_tree().has_group(&"supply_run"))
	anchor_at(262.0, -300.0)
	town.trust = 1
	check("she says nothing about it to strangers", run_now.options_for(&"marrow", player).is_empty())
	town.trust = 2
	check("Marrow can be talked to", await talk_to_marrow())
	check("she looks worried, and says why", await say_it("You look worried"))
	var told := await hear_them_out()
	check("a filter, a barge and a storm", " ".join(told).contains("filter") and " ".join(told).contains("barge") and " ".join(told).contains("storm"), "%d lines" % told.size())
	check("they say yes", await say_it("We'll get your filter"))
	await hear_them_out()
	check("and it begins", run_now.step == SupplyRun.Step.OUT and is_instance_valid(run_now.barge) and is_instance_valid(run_now.filter))
	await tap(KEY_TAB)
	await ticks(20)
	check("the screen says what to do now", player.goals.now.begins_with("Sail to the supply barge"), player.goals.now)
	var at := Jobs.of(world).mark()
	check("and the compass shows the way", Vector2(at.x - SupplyRun.BARGE_AT.x, at.z - SupplyRun.BARGE_AT.y).length() < 12.0, str(at))
	check("the barge lies between the light and the plane, in deep water", run_now.barge.global_position.is_finite() and Land.of(world).ground_at(run_now.barge.global_position) < -3.0, "%.1f m deep" % -Land.of(world).ground_at(run_now.barge.global_position))
	check("the filter is strapped down in her hold", run_now.filter.aboard == run_now.barge and run_now.filter.is_strapped() and absf(run_now.barge.to_local(run_now.filter.global_position).y - 0.45) < 0.1)


# ---------------------------------------------------------------- on the barge

## Walks from point to point on a boat, with the key held down, looking where it goes. Points are measured from the boat, and their
## height doesn't matter.
func walk_on(boat: Ship, points: Array, limit := 9.0) -> bool:
	key(KEY_W, true)
	for p: Vector3 in points:
		var left := limit
		while left > 0.0:
			var here := boat.to_local(player.global_position)
			if Vector2(here.x - p.x, here.z - p.z).length() < 0.35:
				break
			face(boat.to_global(Vector3(p.x, here.y, p.z)))
			await get_tree().physics_frame
			left -= 1.0 / 60.0
		if left <= 0.0:
			key(KEY_W, false)
			return false
	key(KEY_W, false)
	await ticks(6)
	return true


## A run and a jump over to another boat. "to" says where, again and again, because everything moves.
func jump_to(other: Ship, to: Callable, run_up: int) -> bool:
	face(to.call())
	await ticks(2)
	key(KEY_W, true)
	for i in 110:
		face(to.call())
		if i == run_up:
			key(KEY_SPACE, true)
		if i == run_up + 9:
			key(KEY_SPACE, false)
		await get_tree().physics_frame
		if i > run_up + 9 and player.ship == other and player.mode == Player.Mode.WALK and player.is_on_floor():
			break
	key(KEY_SPACE, false)
	key(KEY_W, false)
	await ticks(12)
	return player.ship == other and player.mode == Player.Mode.WALK

## Everything from the deck of the raft to the filter tied down on it, in the storm.
func gets_it() -> void:
	run_now.start()
	await ticks(5)
	var barge := run_now.barge
	var filter := run_now.filter
	await anchor_at(197.0, -20.0)
	await put_on_deck(Vector3(-0.8, 0, 0.9))
	Weather.held = false
	await seconds(1.0)
	check("far off the weather is fair", Weather.storm_in == INF)
	await anchor_at(197.0, -90.0)
	await put_on_deck(Vector3(-0.8, 0, 0.9))
	await until(func() -> bool: return Weather.storm_in < INF, 8.0)
	check("nearer to her a storm comes up, with a warning", Weather.storm_in > 40.0 and Weather.storm_in < 90.0, "in %.0f s" % Weather.storm_in)
	Weather.held = true
	Weather.call("_run_storm", Weather.storm_in + 45.0, true)
	check("and then it is on them", Weather.storm > 0.9 and Sea.swell > 0.95, "%.2f, swell %.2f" % [Weather.storm, Sea.swell])
	var beside := barge.to_global(Vector3(3.7 + 0.5 + 2.25, 0.0, 6.6)) # on her low side, which is the one the wind blows onto
	await anchor_at(beside.x, beside.z, barge.global_rotation.y)
	check("beside her the sea is half as high", Sea.calm_at(beside.x, beside.z) < 0.6 and Sea.calm_at(beside.x + 90.0, beside.z) > 0.95, "%.2f" % Sea.calm_at(beside.x, beside.z))
	# across with a run and a jump
	var over := false
	var tries := 0
	while tries < 5 and not over:
		tries += 1
		await put_on_deck(Vector3(-0.5, 0, 0.0))
		over = await jump_to(barge, func() -> Vector3: return barge.to_global(Vector3(2.9, 1.5, clampf(barge.to_local(player.global_position).z, 5.2, 9.0))), 10)
	check("a jump takes you aboard where she lies low", over, "%d tries, on %s, mode %d, at %s, the raft at %s" % [tries, player.ship, player.mode, barge.to_local(player.global_position), barge.to_local(ship.global_position)])
	check("she says where to look", run_now.words(player).contains("hold"), run_now.words(player).replace("\n", " / "))
	# into the hold, over the rim at the back
	player.go_home(Transform3D(Basis.IDENTITY, barge.to_global(Vector3(-0.9, 1.4, 5.7))))
	await seconds(0.8)
	face(barge.to_global(Vector3(-0.9, 1.4, 0.0)))
	await ticks(3)
	key(KEY_W, true)
	key(KEY_SPACE, true)
	await ticks(8)
	key(KEY_SPACE, false)
	await until(func() -> bool: return barge.to_local(player.global_position).z < 4.35, 2.0)
	key(KEY_W, false)
	await seconds(1.0)
	var here := barge.to_local(player.global_position)
	check("over the rim, and you are in the hold", player.ship == barge and here.y < 0.5 and player.needs.health > 60.0, "%s, health %.0f" % [here, player.needs.health])
	# the straps
	player.go_home(Transform3D(Basis.IDENTITY, barge.to_global(Vector3(0.35, 0.1, 1.05))))
	await seconds(0.8)
	look_at_spot(filter.global_position)
	await ticks(6)
	check("the filter is there, with two straps over it", player._target == filter and filter.straps == 2, "looking at %s, %s" % [player._target, filter.prompt(player)])
	var ropes := int(player.pockets.goods.get(&"rope", 0))
	await tap(KEY_E)
	await seconds(1.0)
	look_at_spot(filter.global_position)
	await ticks(4)
	check("a press undoes the first", filter.straps == 1 and filter.aboard == barge)
	await tap(KEY_E)
	await seconds(1.0)
	check("another the second, and you keep the ropes", filter.straps == 0 and int(player.pockets.goods.get(&"rope", 0)) == ropes + 2, "%d straps, %d ropes" % [filter.straps, int(player.pockets.goods.get(&"rope", 0))])
	look_at_spot(filter.global_position)
	await ticks(4)
	await tap(KEY_E)
	await ticks(20)
	check("then you can take it up", player.carrying == filter)
	# up the ladder with it
	await walk_on(barge, [Vector3(0.05, 0, 3.6), Vector3(0.0, 0, 5.4)])
	await seconds(0.4)
	here = barge.to_local(player.global_position)
	check("up the ladder with it in your arms", player.carrying == filter and here.y > 1.2 and here.z > 4.7 and player.ship == barge, "at %s, carrying %s" % [here, player.carrying])
	# and over to the raft
	await walk_on(barge, [Vector3(1.6, 0, 5.7), Vector3(2.8, 0, 5.4)])
	var lies := barge.to_local(ship.global_position)
	if lies.z < 5.0:
		await walk_on(barge, [Vector3(2.8, 0, 4.3)])
	await walk_on(barge, [Vector3(3.25, 0, clampf(barge.to_local(ship.global_position).z, 1.0, 4.2) if lies.z < 5.0 else clampf(lies.z, 5.7, 9.0))])
	await until(func() -> bool: return barge.to_local(ship.global_position).x < 6.7, 6.0) # wait for the raft to come in close
	look_at_spot(ship.to_global(Vector3(0.2, 1.4, 0)))
	await ticks(2)
	await click()
	check("thrown over, it lands on your raft", await until(func() -> bool: return filter.aboard == ship, 4.0), "state %d, on %s, at %s, the raft at %s" % [filter.state, filter.aboard, ship.to_local(filter.global_position), barge.to_local(ship.global_position)])
	over = false
	tries = 0
	while tries < 4 and not over:
		tries += 1
		over = await jump_to(ship, func() -> Vector3: return ship.to_global(Vector3(0.0, 0, 0)), 5)
	check("and you jump after it", over, "on %s, mode %d, at %s" % [player.ship, player.mode, on_deck()])
	if player.ship != ship:
		await put_on_deck(Vector3(0.6, 0, 0))
	await ticks(30)
	check("so now it is loaded", run_now.step == SupplyRun.Step.LOADED and run_now.words(player).begins_with("Tie the filter down"), run_now.words(player).replace("\n", " / "))
	var near := ship.to_local(filter.global_position)
	await put_on_deck(Vector3(near.x, 0, near.z) - Vector3(near.x, 0, near.z).normalized() * 1.25)
	await seconds(0.5)
	look_at_spot(filter.global_position)
	await ticks(4)
	key(KEY_E, true)
	await seconds(1.1)
	key(KEY_E, false)
	await ticks(4)
	check("hold the button, and it is tied down", filter.lashed and is_instance_valid(filter.lash), "looking at %s" % player._target)
	check("now it says where to take it", run_now.words(player).begins_with("Take the filter to Ines Marrow"), run_now.words(player).replace("\n", " / "))
	var way := Jobs.of(world).mark()
	check("the compass points to the bridge", way.distance_to(Jobs.of(world).place_of(&"marrow")) < 1.0)


## Puts the crew on their way with the filter tied down, for the parts that begin there.
func on_the_way() -> void:
	run_now.start()
	await ticks(5)
	await anchor_at(197.0, -300.0)
	await put_on_deck(Vector3(-0.8, 0, 0.9))
	var filter := run_now.filter
	filter.straps = 0
	filter.strap_down(0)
	filter.leave_ship()
	filter.let_go(Transform3D(ship.global_basis, ship.to_global(Vector3(1.0, 0.52, -1.0))), Vector3.ZERO)
	await until(func() -> bool: return filter.aboard == ship, 4.0)
	StormDeck.of(world).tie_again(filter)
	await until(func() -> bool: return run_now.step == SupplyRun.Step.LOADED, 2.0)


# ---------------------------------------------------------------- the two ends

func brings_it_home() -> void:
	town.trust = 2
	run_now.asked = true
	await on_the_way()
	check("with it aboard the run goes on", run_now.step == SupplyRun.Step.LOADED and run_now.filter.lashed)
	Weather.bring_storm(0.0, 500.0)
	Weather.call("_run_storm", 60.0, true)
	await anchor_at(197.0, -330.0)
	await put_on_deck(Vector3(-0.8, 0, 0.9))
	await until(func() -> bool: return run_now.offered, 4.0)
	var radio := Radio.of(player)
	check("on the way a voice comes over the radio", run_now.offered and radio.is_on() and radio.visible, radio.line)
	var heard: Array[String] = [radio.line]
	radio.silent.connect(func() -> void: heard.append("over"))
	await until(func() -> bool:
		if heard[-1] != radio.line and radio.line != "":
			heard.append(radio.line)
		return heard[-1] == "over", 40.0)
	check("it offers six hundred dollars, and then it is quiet", " ".join(heard).contains("Six hundred dollars") and heard[-1] == "over", "%d lines" % heard.size())
	check("and there is a second mark on the compass", run_now.other_mark().is_finite() and run_now.words(player).contains("sell it"))
	await anchor_at(197.0, -345.0)
	await put_on_deck(Vector3(-0.8, 0, 0.9))
	check("behind them the barge goes down", await until(func() -> bool: return run_now.barge == null, 16.0))
	# home
	await anchor_at(233.0, -440.0)
	await ticks(20)
	check("in the town it says who wants it", run_now.is_in_town() and run_now.words(player).begins_with("Tell Ines Marrow"), run_now.words(player).replace("\n", " / "))
	check("Marrow can be talked to", await talk_to_marrow())
	check("we have your filter", await say_it("We have your filter"))
	await hear_them_out()
	check("the berth is theirs", town.berth and run_now.step == SupplyRun.Step.DELIVERED and not is_instance_valid(run_now.filter))
	check("nothing is left to do", Jobs.of(world).mark() == Vector3.INF or Jobs.of(world).current != null)
	check("the storm blows itself out", Weather.get("_storm_lasts") - Weather.get("_storm_t") < 20.0)
	check("she asks for a name", await say_it("She's called"))
	await ticks(10)
	var names := BagScreen.of(player).guest as NamePage
	check("and there is a page to choose one", names != null)
	if names == null:
		return
	for i in 2:
		await tap(KEY_RIGHT)
		await ticks(3)
	await tap(KEY_SPACE)
	await ticks(10)
	check("a press on one and it is painted", town.ship_name == NamePage.NAMES[2], town.ship_name)
	var seen := run_now.get_node("TownWater") as TownWater
	await seconds(1.5)
	check("the name hangs over the berth", seen.berth.visible and (seen.berth.get_node("Front") as Label3D).text == town.ship_name)
	check("and the new filter runs in the market", seen.good.visible and not seen.bad.visible)
	# another name, typed
	await talk_to_marrow()
	check("they may think again", await say_it("We want another name"))
	await ticks(10)
	names = BagScreen.of(player).guest as NamePage
	if names:
		for i in 6:
			await tap(KEY_DOWN)
			await ticks(3)
		await tap(KEY_SPACE)
		await ticks(6)
		check("one of their own", names.typing, "at %d" % names.get("_at"))
		for letter in "Old Bob 2":
			var e := InputEventKey.new()
			e.keycode = OS.find_keycode_from_string(letter.to_upper()) if letter != " " else KEY_SPACE
			e.physical_keycode = e.keycode
			e.unicode = letter.unicode_at(0)
			e.pressed = true
			Input.parse_input_event(e)
			await ticks(2)
			e = e.duplicate()
			e.pressed = false
			Input.parse_input_event(e)
			await ticks(2)
		check("letters go on the board and nowhere else", names.typed == "Old Bob 2" and player.mode == Player.Mode.WALK, names.typed)
		await tap(KEY_ENTER)
		await ticks(8)
		check("and that is what she is called", town.ship_name == "Old Bob 2" and not BagScreen.of(player).open, town.ship_name)
	# the medal
	Weather.unpack({})
	var where := ship.deck.add_thing(&"cabinet", Vector2i(0, 0), 0) as TrophyCabinet
	await seconds(0.5)
	check("the harbour medal hangs over the cabinet", where != null and (where.get_node("Harbour") as Node3D).visible)


func sells_it() -> void:
	town.trust = 2
	run_now.asked = true
	await on_the_way()
	await anchor_at(190.0, -345.0)
	await put_on_deck(Vector3(-0.8, 0, 0.9))
	await until(func() -> bool: return run_now.offered, 4.0)
	check("the boat with the lamp lies in deep water", Land.of(world).ground_at(run_now.buyer.global_position) < -3.0, "%.1f m" % -Land.of(world).ground_at(run_now.buyer.global_position))
	await anchor_at(SupplyRun.BUYER_AT.x - 10.0, SupplyRun.BUYER_AT.y)
	await put_on_deck(Vector3(0.9, 0, 0.9))
	look_at_spot(run_now.buyer.global_position + Vector3.UP * 3.0)
	await seconds(1.0)
	check("from close by you can call over", player._target == run_now.buyer, "looking at %s, %.0f m" % [player._target, player.global_position.distance_to(run_now.buyer.global_position)])
	var said: Array[String] = []
	player.said.connect(func(text: String, _s: float) -> void: said.append(text))
	await tap(KEY_E)
	await ticks(10)
	check("the first time he asks whether you mean it", run_now.step == SupplyRun.Step.LOADED and said.size() > 0 and said[-1].contains("Call again"), str(said))
	await seconds(1.0)
	await tap(KEY_E)
	await ticks(10)
	check("the second time it is a deal", run_now.step == SupplyRun.Step.SOLD and Crew.of(world).money == SupplyRun.PAYS, "$%d" % Crew.of(world).money)
	check("the town takes it badly", town.sold_out and town.dearer() == 2.0 and not town.bridge_is_open() and not town.berth)
	var filters := func() -> int: return get_tree().get_nodes_in_group(&"cargo").filter(func(n: Node) -> bool: return n is WaterFilter and not n.is_queued_for_deletion()).size()
	await seconds(3.0)
	check("the filter goes over to them, and they go off with it", run_now.buyer.leaving and filters.call() == 1 and run_now.buyer.get("_pace") > 0.5)
	await ticks(5)
	var seen := run_now.get_node("TownWater") as TownWater
	check("in the market there are dry pipes and a sign", seen.bad.visible and not seen.good.visible)
	check("nobody there talks of a berth", run_now.options_for(&"marrow", player)[0].say.begins_with("About the filter"))
	town.like(3)
	check("three good turns later they are forgiven", not town.sold_out and town.bridge_is_open())
	Crew.of(world).money = 700
	check("Marrow can be talked to", await talk_to_marrow())
	check("and they can pay for another one", await say_it("We want to pay for a new filter"))
	await hear_them_out()
	check("which gets them the berth after all", town.berth and Crew.of(world).money == 100 and run_now.step == SupplyRun.Step.DELIVERED, "$%d" % Crew.of(world).money)


# ---------------------------------------------------------------- in a file

func half_way() -> void:
	Saves.in_tests_too = true
	town.trust = 2
	run_now.asked = true
	# while it is still in the hold
	run_now.start()
	await anchor_at(197.0, -300.0)
	await put_on_deck(Vector3(-0.8, 0, 0.9))
	run_now.filter.strap_down(1)
	Weather.bring_storm(0.0, 300.0)
	Weather.call("_run_storm", 60.0, true)
	var ok := world.saves.save_now()
	await open_world()
	run_now = SupplyRun.of(world)
	town = Town.of(world)
	folk = Residents.of(world)
	await seconds(1.0)
	check("a game saved on the way there goes on", ok and run_now.step == SupplyRun.Step.OUT and is_instance_valid(run_now.barge) and Weather.storm > 0.9, "step %d, storm %.1f" % [run_now.step, Weather.storm])
	check("with the filter in the hold, one strap undone", is_instance_valid(run_now.filter) and run_now.filter.aboard == run_now.barge and run_now.filter.straps == 1)
	check("and there is only one", get_tree().get_nodes_in_group(&"cargo").filter(func(n: Node) -> bool: return n is WaterFilter and not n.is_queued_for_deletion()).size() == 1)
	check("you are on your raft", player.ship == ship and player.mode == Player.Mode.WALK)
	# and once it is on the raft and the radio has spoken
	run_now.unpack({"asked": true})
	await on_the_way()
	await anchor_at(197.0, -330.0)
	await put_on_deck(Vector3(-0.8, 0, 0.9))
	await until(func() -> bool: return run_now.offered, 4.0)
	var lay := ship.to_local(run_now.filter.global_position)
	ok = world.saves.save_now()
	await open_world()
	run_now = SupplyRun.of(world)
	town = Town.of(world)
	folk = Residents.of(world)
	await seconds(1.0)
	check("a game saved on the way back goes on too", ok and run_now.step == SupplyRun.Step.LOADED and run_now.offered and is_instance_valid(run_now.buyer))
	check("with the filter where it was, still tied down", is_instance_valid(run_now.filter) and run_now.filter.aboard == ship and run_now.filter.lashed and ship.to_local(run_now.filter.global_position).distance_to(lay) < 0.15)
	check("the screen still says what to do", Jobs.of(world).words(player).begins_with("Take the filter"), Jobs.of(world).words(player).replace("\n", " / "))
	DirAccess.remove_absolute(Saves.FOLDER + "raft_1.json")
	Saves.in_tests_too = false
	run_now.unpack({})
	Weather.unpack({})
	# a file that somebody has been at
	run_now.unpack({"step": 2, "filter": {"on": "moon", "at": ["x", {}, 1e99], "holds": 4}, "barge": [], "storm": "much"})
	await ticks(5)
	check("a damaged file does no harm", is_instance_valid(run_now.filter) and run_now.filter.global_position.is_finite(), str(run_now.filter.global_position) if is_instance_valid(run_now.filter) else "")


# ---------------------------------------------------------------- two of us

func two_of_us() -> void:
	await on_the_way()
	button(JOY_BUTTON_START, true, 1)
	await ticks(4)
	button(JOY_BUTTON_START, false, 1)
	await until(func() -> bool: return world.players.size() == 2, 4.0)
	check("a friend joins", world.players.size() == 2)
	if world.players.size() < 2:
		return
	var two: Player = world.players[-1]
	two.needs.process_mode = Node.PROCESS_MODE_DISABLED
	var filter := run_now.filter
	two.go_home(Transform3D(Basis(Vector3.UP, ship.global_rotation.y), ship.to_global(Vector3(-0.9, 0.05, -1.0))))
	await put_on_deck(Vector3(1.0, 0, 0.5))
	StormDeck.of(world).untie(filter)
	await ticks(3)
	look_at_spot(filter.global_position)
	await ticks(5)
	await tap(KEY_E)
	await seconds(0.8)
	check("one of them takes the filter up", player.carrying == filter)
	var alone := filter.slows
	two.go_home(Transform3D(Basis.IDENTITY, filter.global_position + Vector3(0, -0.6, -1.3)))
	await seconds(0.5)
	var way := filter.global_position - two.camera.global_position
	two.yaw = atan2(-way.x, -way.z) - (two.ship.global_rotation.y if two.ship else 0.0)
	two.pitch = atan2(way.y, Vector2(way.x, way.z).length())
	await ticks(5)
	button(JOY_BUTTON_X, true, 1)
	await ticks(5)
	button(JOY_BUTTON_X, false, 1)
	await ticks(5)
	check("the other takes the other end, and it goes quicker", filter.helper == two and filter.slows < alone * 0.6, "slows %.2f, then %.2f, looking at %s" % [alone, filter.slows, two._target])
	check("each of them reads what is theirs to do", run_now.words(player) != "" and run_now.words(two) != "")
	await click(MOUSE_BUTTON_RIGHT)
	await until(func() -> bool: return filter.aboard == ship, 4.0)
	run_now.offered = false
	await anchor_at(197.0, -335.0)
	await put_on_deck(Vector3(-0.8, 0, 0.9))
	two.go_home(Transform3D(Basis.IDENTITY, ship.to_global(Vector3(0.9, 0.05, 0.9))))
	await until(func() -> bool: return run_now.offered, 5.0)
	check("both hear the radio", Radio.of(player).is_on() and Radio.of(two).is_on())
	check("and each on their own half", Radio.of(two).size == two.hud.size and Radio.of(player).size == player.hud.size, str(Radio.of(two).size))
