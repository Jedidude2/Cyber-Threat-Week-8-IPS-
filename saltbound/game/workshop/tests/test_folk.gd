extends "res://workshop/tests/test_kit.gd"
## The people of Container Town: where they are by day and by night, talking to them with real presses, buying and selling,
## two players talking at once, and what happens to somebody who hurts one of them.

const FIVE: Array[StringName] = [&"nan", &"tug", &"pip", &"marrow", &"cutter"]

var folk: Residents
var town: Town
var place: Node3D
var real := false ## is it the real town, or the flat one


func _init() -> void:
	peaceful = true


func run() -> void:
	Saves.in_tests_too = false
	await find_them()
	await by_day_and_by_night()
	await talks_by_keys()
	await meets_everybody()
	await buys_and_sells()
	await odd_things()
	await by_controller_and_mouse()
	await two_at_once()
	await looks_away_and_walks_off()
	await no_tools_in_town()
	await a_crowd()
	await nobody_is_shut_in()
	await home_to_supper()
	await knocks_somebody()
	await is_put_out()
	await remembers()


func until(what: Callable, limit: float) -> bool:
	for i in int(limit * 30.0):
		if what.call():
			return true
		await ticks(2)
	return what.call()


func find_them() -> void:
	folk = Residents.of(world)
	town = Town.of(world)
	Weather.held = true
	place = null
	real = true
	for n in get_tree().get_nodes_in_group(&"town_place"):
		if n.has_node(^"Spots"):
			place = n
	if place == null:
		real = false
		place = load("res://workshop/tests/flat_town.gd").new()
		world.add_child(place)
	await hour(10.0)
	check("the people find the town", await until(func() -> bool: return folk.place == place, 3.0), "the real one" if real else "the flat one")


func hour(h: float) -> void:
	Weather.held = false
	Weather.skip_to(h)
	Weather.held = true
	await seconds(0.6)


## Puts somebody in front of one of them, looking at their face.
func stand_by(who: StringName, p := player, far := 1.7) -> void:
	var them := folk.resident(who)
	var out := -them._home.basis.z
	if real and who == &"pip": # on a narrow way along the containers, so from the side
		out = out.rotated(Vector3.UP, deg_to_rad(80.0))
	elif real and who == &"marrow": # behind her desk
		far = maxf(far, 2.1)
	p.go_home(Transform3D(Basis.IDENTITY, them.global_position + out * far + Vector3.UP * 0.05))
	await seconds(0.7)
	look_with(p, them.figure.face())
	await ticks(8)


func look_with(p: Player, at: Vector3) -> void:
	var way := at - p.camera.global_position
	p.yaw = atan2(-way.x, -way.z) - (p.ship.global_rotation.y if p.ship else 0.0)
	p.pitch = atan2(way.y, Vector2(way.x, way.z).length())


func page(p := player) -> TalkPage:
	var bag := BagScreen.of(p)
	return bag.guest as TalkPage if bag.open else null


func shop(p := player) -> TradePage:
	var bag := BagScreen.of(p)
	return bag.guest as TradePage if bag.open else null


## Goes to the line that begins like this, with the arrow keys.
func go_to(says: String) -> bool:
	var on := page()
	for i in 14:
		if on == null or on.at >= on._choices.size():
			return false
		if (on._choices[on.at].say as String).begins_with(says):
			return true
		await tap(KEY_DOWN)
		await ticks(3)
	return false


## Presses the button until there is something to choose.
func hear_them_out() -> void:
	for i in 12:
		if page() == null or page()._after.is_empty():
			return
		await tap(KEY_SPACE)
		await ticks(6)


func purse(much: int) -> void:
	Crew.of(world).money = much


func money() -> int:
	return Crew.of(world).money


# ---------------------------------------------------------------- the tests

func by_day_and_by_night() -> void:
	await hour(11.0)
	var where := func(who: StringName, called: String) -> bool:
		return folk.resident(who).is_here() and folk.resident(who).global_position.distance_to((place.get_node("Spots/" + called) as Node3D).global_position) < 0.6
	check("by day Nan, Tug, Pip and Marrow are at work", where.call(&"nan", "Nan") and where.call(&"tug", "Tug") and where.call(&"pip", "Pip") and where.call(&"marrow", "Marrow"))
	check("and Cutter is nowhere", not folk.resident(&"cutter").is_here())
	check("jobs are told where they are", folk.place_of(&"nan").distance_to(folk.resident(&"nan").global_position) < 0.6 and folk.place_of(&"board") != Vector3.INF and folk.place_of(&"cutter") != Vector3.INF)
	await hour(21.5)
	check("after dark Nan and Tug eat at the last stall", where.call(&"nan", "Nan_night") and where.call(&"tug", "Tug_night"))
	check("and Pip is at home", where.call(&"pip", "Pip_night"))
	check("and Cutter is in", where.call(&"cutter", "Cutter"))
	await hour(10.0)


func talks_by_keys() -> void:
	await stand_by(&"nan")
	check("Nan can be talked to", player._target == folk.resident(&"nan"), "%s, prompt %s" % [player._target, player._target.prompt(player) if player._target and player._target.has_method(&"prompt") else "none"])
	await tap(KEY_E)
	await ticks(30)
	var on := page()
	check("E opens her page", on != null and on.them == folk.resident(&"nan"))
	if on == null:
		return
	check("she says something about herself first", on.line == FolkLines.SAYS[&"nan"].first[0], on.line)
	await seconds(1.2)
	var spot := player.camera.unproject_position(folk.resident(&"nan").figure.face())
	var top := on.get_global_transform_with_canvas().origin.y
	check("her face is above the page", spot.y > 20.0 and spot.y < top - 10.0 and spot.x > 0.0, "%s, the page begins at %.0f" % [spot, top])
	check("she is not gone behind you", not player.camera.is_position_behind(folk.resident(&"nan").figure.face()))
	await hear_them_out()
	check("then there is something to say back", on._choices.size() >= 3, str(on._choices.map(func(c: Dictionary) -> String: return c.say)))
	var before := on.line
	check("the arrows find the gossip", await go_to("Heard anything?"))
	await tap(KEY_SPACE)
	await ticks(10)
	check("and she tells you some", on.line != before and on.line != "", on.line)
	check("the last thing to say is goodbye", on._choices[-1].say == "See you")
	await tap(KEY_UP)
	while on.at != on._choices.size() - 1:
		await tap(KEY_DOWN)
		await ticks(2)
	await tap(KEY_SPACE)
	await ticks(10)
	check("goodbye closes the page", page() == null and not player.controls.in_list)
	await tap(KEY_E)
	await ticks(10)
	check("she knows you now", page() != null and page()._after.is_empty() and page().line != FolkLines.SAYS[&"nan"].first[0], page().line if page() else "no page")
	await tap(KEY_TAB)
	await ticks(6)
	check("Tab walks away as well", page() == null)


func meets_everybody() -> void:
	town.trust = Town.TO_THE_BRIDGE
	town.jobs_done = 2
	for who in FIVE:
		if who == &"cutter":
			await hour(22.0)
		if who == &"nan":
			continue
		await stand_by(who)
		await tap(KEY_E)
		await ticks(12)
		var on := page()
		check("%s talks to you" % who, on != null and on.them.who_is == who and on.line == FolkLines.SAYS[who].first[0], "%s, target %s" % [on.line if on else "no page", player._target])
		await hear_them_out()
		if on:
			print("      ", on._choices.map(func(c: Dictionary) -> String: return c.say))
		await tap(KEY_TAB)
		await ticks(6)
	check("everybody has been met", FIVE.all(func(who: StringName) -> bool: return folk.has_met(who)))
	await hour(10.0)


func buys_and_sells() -> void:
	purse(200)
	player.pockets.goods.clear()
	give({&"raw_fish": 3, &"timber": 4})
	await stand_by(&"nan")
	await tap(KEY_E)
	await ticks(12)
	check("Nan sells food", await go_to("What's cooking?"))
	await tap(KEY_SPACE)
	await ticks(16)
	var on := shop()
	check("it is the same page as with the boats", on != null and on.trader == folk.resident(&"nan").stall)
	if on == null:
		return
	var stall := on.trader as Stall
	check("she has something every day", stall.stock.size() >= 4, str(stall.stock.keys()))
	on.on = on.theirs
	while on._get[on.theirs.at].sort != &"goods" or on._get[on.theirs.at].kind == &"cold_drink": # nobody is thirsty in this test
		on.theirs.at += 1
	await ticks(3)
	var what: StringName = on._get[on.theirs.at].kind
	var costs := stall.price_of(what)
	await tap(KEY_SPACE)
	await ticks(8)
	check("buying costs what it says", money() == 200 - costs and player.pockets.have(what) >= 1, "%s for $%d, $%d left" % [what, costs, money()])
	var had := money()
	on.on = on.mine
	for i in on._have.size():
		if on._have[i].get("kind", &"") == &"raw_fish":
			on.mine.at = i
	await ticks(3)
	var pays := int(on._have[on.mine.at].price)
	await tap(KEY_SPACE)
	await ticks(8)
	check("she buys fish, and pays better than Nola", money() == had + pays and pays > Market.gives(&"nola", &"raw_fish"), "$%d, Nola $%d" % [pays, Market.gives(&"nola", &"raw_fish")])
	await tap(KEY_C)
	await ticks(12)
	check("back goes to talking", page() != null and page().them.who_is == &"nan", "%s" % BagScreen.of(player).guest)
	await tap(KEY_TAB)
	await ticks(6)
	town.sold_out = true
	town.trust = 0
	var dear := stall.price_of(what)
	check("everything is dearer while they are cross", dear >= roundi(costs * 1.9), "$%d, was $%d" % [dear, costs])
	town.sold_out = false
	town.trust = 2


## What nobody else sells: Tug's tools, and Cutter's whisper and the box that nobody has opened.
func odd_things() -> void:
	purse(500)
	player.pockets.goods.clear()
	await hour(11.0)
	for one: Array in [[&"tug", 11.0, "", [&"axe", &"spade", &"rod"]], [&"cutter", 22.0, "What have you got?", [&"odd_box", &"whisper"]]]:
		await hour(one[1])
		await stand_by(one[0])
		for special: StringName in one[3]:
			if shop() == null:
				if page() == null:
					await tap(KEY_E)
					await ticks(12)
				await hear_them_out()
				if one[2] != "":
					await go_to(one[2])
				await tap(KEY_SPACE)
				await ticks(16)
			var on := shop()
			if on == null:
				check("%s has a shop page" % one[0], false)
				break
			var stall := on.trader as Stall
			stall.stock[special] = {"n": 1, "price": Market.asks(special), "scarce": false}
			on.refresh()
			on.on = on.theirs
			for i in on._get.size():
				if on._get[i].get("kind", &"") == special:
					on.theirs.at = i
			await ticks(3)
			if on._get[on.theirs.at].get("kind", &"") != special:
				check("%s sells %s" % [one[0], special], false, str(on._get.map(func(d: Dictionary) -> StringName: return d.get("kind", &""))))
				continue
			var before := money()
			var goods := player.pockets.goods.size()
			await tap(KEY_SPACE)
			await ticks(10)
			var got := false
			match special:
				&"odd_box":
					got = player.pockets.goods.size() > goods or money() > before - Market.SPECIALS[special].price
				&"whisper":
					got = shop() == null and SpeechCard.of(player).visible and SpeechCard.of(player).line.length() > 30
				_:
					got = player.hands.has(special)
			check("%s sells %s, and you have it" % [one[0], Market.SPECIALS[special].name], got and money() < before, "$%d" % (before - money()))
		if page() or shop():
			await tap(KEY_TAB)
			await ticks(8)
	await hour(11.0)


func by_controller_and_mouse() -> void:
	await stand_by(&"tug")
	button(JOY_BUTTON_X, true)
	await ticks(3)
	button(JOY_BUTTON_X, false)
	await ticks(12)
	var on := page()
	check("a controller talks as well", on != null and on.them.who_is == &"tug")
	if on == null:
		return
	await hear_them_out()
	on.at = 0
	button(JOY_BUTTON_DPAD_DOWN, true)
	await ticks(3)
	button(JOY_BUTTON_DPAD_DOWN, false)
	await ticks(4)
	check("the cross goes down a line", on.at == 1)
	button(JOY_BUTTON_B, true)
	await ticks(3)
	button(JOY_BUTTON_B, false)
	await ticks(8)
	check("and the round button walks away", page() == null)
	await tap(KEY_E)
	await ticks(12)
	on = page()
	check("back again with the keys", on != null)
	if on == null:
		return
	await hear_them_out()
	await seconds(0.3)
	var screen := BagScreen.of(player)
	var last: Rect2 = on._rows[-1]
	var want := on.get_global_transform_with_canvas() * last.get_center()
	for i in 40:
		var now := screen.pointer.get_global_transform_with_canvas() * Vector2.ZERO
		var by := (want - now)
		if screen.pointing and by.length() < 4.0:
			break
		var e := InputEventMouseMotion.new()
		e.relative = by.limit_length(300.0) * maxf(get_tree().root.get_final_transform().get_scale().y, 0.1) if screen.pointing else Vector2(2, 0)
		e.screen_relative = e.relative
		Input.parse_input_event(e)
		await ticks(2)
	check("the mouse finds a line", on.at == on._first + on._rows.size() - 1, "%d of %d, pointer %s, wanted %s" % [on.at, on._choices.size(), screen.pointer.position, want])
	await click()
	await ticks(8)
	check("and a click says it", page() == null)


func two_at_once() -> void:
	var two := world.come_in(PlayerInput.Kind.CONTROLLER, 1)
	two.needs.process_mode = Node.PROCESS_MODE_DISABLED
	await ticks(10)
	await stand_by(&"nan")
	await stand_by(&"pip", two)
	await tap(KEY_E)
	button(JOY_BUTTON_X, true, 1)
	await ticks(3)
	button(JOY_BUTTON_X, false, 1)
	await ticks(14)
	var a := page()
	var b := page(two)
	check("two people talk to two people", a != null and b != null and a.them.who_is == &"nan" and b.them.who_is == &"pip", "%s and %s" % [a.them.who_is if a else &"nobody", b.them.who_is if b else &"nobody"])
	if a and b:
		await seconds(1.2)
		for p: Player in [player, two]:
			var on := page(p)
			var spot := p.camera.unproject_position(on.them.figure.face())
			var top := on.get_global_transform_with_canvas().origin
			check("on half a screen their face is still there", spot.y > 10.0 and spot.x > 10.0 and (spot.y < top.y - 6.0 or spot.x < top.x - 20.0), "%s, the page at %s of %s" % [spot, top, p.hud.size])
		var was := b.line
		var mine := a.line
		button(JOY_BUTTON_A, true, 1)
		await ticks(3)
		button(JOY_BUTTON_A, false, 1)
		await ticks(8)
		check("each hears their own answer", b.line != was and a.line == mine, "%s / %s" % [a.line, b.line])
	await tap(KEY_TAB)
	button(JOY_BUTTON_B, true, 1)
	await ticks(3)
	button(JOY_BUTTON_B, false, 1)
	await ticks(8)
	await stand_by(&"nan", two, 1.9)
	await stand_by(&"nan", player, 1.4)
	await tap(KEY_E)
	button(JOY_BUTTON_X, true, 1)
	await ticks(3)
	button(JOY_BUTTON_X, false, 1)
	await ticks(14)
	check("both can talk to the same one", page() != null and page(two) != null, "%s, %s" % [page(), two._target])
	await tap(KEY_TAB)
	button(JOY_BUTTON_B, true, 1)
	await ticks(3)
	button(JOY_BUTTON_B, false, 1)
	await ticks(8)
	world.go_out()
	await ticks(5)


func looks_away_and_walks_off() -> void:
	await stand_by(&"nan")
	await tap(KEY_E)
	await ticks(12)
	check("she is listening", page() != null)
	player.go_home(Transform3D(Basis.IDENTITY, folk.resident(&"nan").global_position - folk.resident(&"nan")._home.basis.z * 6.5 + Vector3.UP * 0.05))
	await seconds(0.8)
	check("being taken away from her ends it", page() == null)
	await hour(10.0)
	Weather.held = false
	Weather.skip_to(18.98)
	Weather.held = true
	await stand_by(&"nan")
	await tap(KEY_E)
	await ticks(10)
	Weather.held = false
	Weather.skip_to(19.6)
	Weather.held = true
	await seconds(2.0)
	check("nobody goes home in the middle of talking", page() != null and folk.resident(&"nan").global_position.distance_to((place.get_node("Spots/Nan") as Node3D).global_position) < 0.6)
	await tap(KEY_TAB)
	player.go_home(world.home_spot(player))
	await seconds(1.4)
	check("but they do when you are gone", folk.resident(&"nan").global_position.distance_to((place.get_node("Spots/Nan_night") as Node3D).global_position) < 0.6)
	await hour(10.0)


func no_tools_in_town() -> void:
	player.hands.give(&"spear")
	await seconds(0.5)
	check("on the raft there is a spear in your hand", player.hands._shown == &"spear", str(player.hands._shown))
	await stand_by(&"tug", player, 3.0)
	await seconds(0.6)
	check("in town it is put away", player.hands.sheathed and player.hands._shown != &"spear", str(player.hands._shown))
	await tap(KEY_2)
	await seconds(0.5)
	check("and it stays there", player.hands._shown != &"spear", str(player.hands._shown))
	check("the town knows you were here", town.seen)
	player.go_home(world.home_spot(player))
	await seconds(1.0)
	check("on the raft it is back", not player.hands.sheathed)


## The others: how many there are, what they cost, that they are not there for nobody, and the watch on its round.
func a_crowd() -> void:
	await hour(11.0)
	await stand_by(&"nan", player, 2.6)
	await seconds(1.0)
	var here := folk.people.filter(func(p: Resident) -> bool: return p.is_here())
	check("there are plenty of others about by day", here.size() >= 18, "%d people" % here.size())
	var doing := {}
	for p: Resident in here:
		doing[p.figure.now] = true
	check("doing all sorts of things", doing.size() >= 10, str(doing.keys()))
	if real:
		var floating := here.filter(func(p: Resident) -> bool:
			var from := p.global_position + Vector3.UP * 0.6
			return world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.75, 1, [p.get_rid()])).is_empty())
		check("with boards under their feet", floating.is_empty(), str(floating.map(func(p: Resident) -> StringName: return p.who_is)))
	# what they cost, with some of them in view
	look_with(player, folk.resident(&"nan").figure.face())
	await ticks(4)
	var before := Time.get_ticks_usec()
	for i in 200:
		folk._process(1.0 / 60.0)
	var all := (Time.get_ticks_usec() - before) / 200.0
	var one := folk.resident(&"nan")
	before = Time.get_ticks_usec()
	for i in 500:
		one._waited = 0.016
		one.wait = 0.0
		one.tick()
		one.figure.bones.force_update_all_bone_transforms() # or the engine does it once, after the lot
	print("      one body close by costs %.0f microseconds of script and bones each time, and all %d of them %.0f a frame here" % [(Time.get_ticks_usec() - before) / 500.0, here.size(), all])
	check("twenty people cost less than a millisecond", all < 1000.0, "%.0f microseconds" % all)
	var abe := folk.resident(&"abe")
	player.go_home(Transform3D(Basis.IDENTITY, abe.global_position + abe.global_basis.z * 1.8 + Vector3.UP * 0.05))
	await seconds(2.0)
	look_with(player, abe.figure.face())
	await seconds(0.5)
	var spoke := false
	folk._until_word = 0.0
	abe._until_word = 0.0
	await seconds(0.5)
	var card := SpeechCard.of(player)
	spoke = card != null and card.visible
	check("somebody says a word as you pass", spoke)
	await tap(KEY_E)
	await ticks(6)
	check("and more if you ask", abe.words.has(card.get(&"line") if card.get(&"line") != null else abe.words[0]) and page() == null)
	player.go_home(world.home_spot(player))
	await seconds(1.2)
	before = Time.get_ticks_usec()
	for i in 200:
		folk._process(1.0 / 60.0)
	var away := (Time.get_ticks_usec() - before) / 200.0
	check("and nothing at all when nobody is near", away < 25.0 and not folk.visible, "%.1f microseconds" % away)
	# the watch
	await hour(22.5)
	var bram := folk.resident(&"bram")
	player.go_home(Transform3D(Basis.IDENTITY, bram._home.origin + Vector3(1.5, 0.05, 2.0)))
	check("the harbour watch is up at night", await until(func() -> bool: return bram.is_here(), 3.0))
	var from := bram.global_position
	check("and walks its round", await until(func() -> bool: return bram.global_position.distance_to(from) > 4.0, 25.0), "%.1f m, a round of %.0f m" % [bram.global_position.distance_to(from), bram._long])
	check("not through the floor", not real or not world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(bram.global_position + Vector3.UP * 0.6, bram.global_position + Vector3.DOWN * 0.3, 1, [bram.get_rid()])).is_empty())
	await hour(11.0)
	player.go_home(world.home_spot(player))
	await seconds(0.8)


## Whoever walks makes room, and nobody stands in a stair or a door.
func nobody_is_shut_in() -> void:
	if not real:
		return
	check("nobody is a wall", folk.people.all(func(p: Resident) -> bool: return p.collision_layer & 1 == 0))
	var bram := folk.resident(&"bram")
	player.go_home(Transform3D(Basis.IDENTITY, bram.global_position + Vector3(1.5, 0.05, 2.0)))
	await until(func() -> bool: return bram.figure.now == &"lamp_walk" and bram._along > 1.0 and bram._along < bram._long - 6.0, 30.0)
	# straight at him, on his own line
	var ahead := bram.global_position - bram.global_basis.z * 2.4
	var to := bram.global_position + bram.global_basis.z * 3.0
	player.go_home(Transform3D(Basis.IDENTITY, ahead + Vector3.UP * 0.05))
	await ticks(4)
	look_with(player, Vector3(to.x, player.camera.global_position.y, to.z))
	key(KEY_W, true)
	var past := await until(func() -> bool: return Vector2(player.global_position.x - to.x, player.global_position.z - to.z).length() < 1.0, 5.0)
	key(KEY_W, false)
	check("you can walk straight past the watch", past, "%.1f m to go" % Vector2(player.global_position.x - to.x, player.global_position.z - to.z).length())
	await hour(11.0)


## Tug shuts the forge at dusk and walks down to Nan's, and the anvil stays where it is.
func home_to_supper() -> void:
	if not real:
		return
	var tug := folk.resident(&"tug")
	await hour(Weather.DUSK - 0.3)
	await stand_by(&"tug", player, 3.0)
	var forge := tug.figure.things.global_position
	var from := tug.global_position
	Weather.held = false
	Weather.skip_to(Weather.DUSK + 0.1)
	Weather.held = true
	check("Tug packs up at dusk, on foot", await until(func() -> bool: return tug.global_position.distance_to(from) > 2.0, 40.0) and tug._leaving, "%.1f m, a way of %.0f m" % [tug.global_position.distance_to(from), tug._long])
	check("and leaves the anvil at the forge", tug.figure.things.global_position.distance_to(forge) < 0.05, "%.2f m" % tug.figure.things.global_position.distance_to(forge))
	var furthest := 0.0
	var last := tug.global_position
	for i in 240:
		player.go_home(Transform3D(Basis.IDENTITY, tug.global_position + tug.global_basis.z * 2.2 + Vector3.UP * 0.05))
		look_with(player, tug.figure.face())
		await ticks(1)
		furthest = maxf(furthest, tug.global_position.distance_to(last))
		last = tug.global_position
	check("in steps and not in jumps", furthest < 0.12, "%.2f m at most in a step" % furthest)
	tug._along = maxf(tug._along, tug._long - 2.0) # the rest of the way takes a minute
	check("and he is at the stall for his supper", await until(func() -> bool: return not tug._leaving, 8.0) and tug.global_position.distance_to(tug.night_spot.global_position) < 0.6 and tug.figure.may_turn())
	await hour(11.0)
	player.go_home(world.home_spot(player))
	await seconds(0.8)


## With the hook, from the raft. Once is an accident.
func knocks_somebody() -> void:
	var them := folk.resident(&"coop")
	var out := -them._home.basis.z
	ship.put_at(Vector2(them.global_position.x, them.global_position.z) + Vector2(out.x, out.z) * 9.0, atan2(out.x, out.z))
	ship.hold_here()
	await ticks(5)
	await put_on_deck(Vector3(0.6, 0, -0.6))
	player.hands.give(&"hook")
	await seconds(1.0)
	var said := [0]
	var hook := player.hands.hook
	var law := folk.law
	for i in 14:
		if law._knocks > 0 or town.is_banned():
			break
		look_with(player, them.global_position + Vector3.UP * (1.3 + 0.10 * (i % 5)))
		await until(func() -> bool: return player.hands.ready_to_use() and hook.state == HookTool.State.IN_HAND, 6.0)
		mouse(MOUSE_BUTTON_LEFT, true)
		await seconds(0.45 + 0.08 * i)
		mouse(MOUSE_BUTTON_LEFT, false)
		await seconds(1.0)
		said[0] += 1
	check("a hook thrown from the raft can knock somebody", law._knocks > 0 or town.is_banned(), "after %d throws, %.1f m away" % [said[0], player.global_position.distance_to(them.global_position)])
	check("once is an accident", not town.is_banned())
	town.banned_until = 0.0
	law._knocks = 0
	ship.put_at(Vector2.ZERO, 0.0)
	ship.hold_here()
	player.go_home(world.home_spot(player))
	await seconds(0.6)


func is_put_out() -> void:
	await hour(14.0)
	purse(50)
	await stand_by(&"tug", player, 2.0)
	var them := folk.resident(&"tug")
	var from := player.camera.global_position
	var hit := false
	for n in get_tree().get_nodes_in_group(&"creatures"):
		if n.call(&"touched_by", from, them.global_position + Vector3.UP * 1.1, 0.1):
			hit = true
			n.call(&"hurt", player)
	check("a spear finds them", hit and town.is_banned())
	await seconds(4.0)
	var far := Vector2(ship.global_position.x - place.global_position.x, ship.global_position.z - place.global_position.z).length()
	check("you wake on your raft outside the reef", player.ship == ship and far > 95.0 and far < 190.0, "%.0f metres off, aboard %s" % [far, player.ship == ship])
	check("and the raft lies still there", ship.anchored)
	check("you can see again", world.players[0] == player and not player.controls.asleep)
	await stand_by(&"nan")
	await tap(KEY_E)
	await ticks(12)
	check("nobody deals with you", page() != null and page()._choices.size() == 1, str(page()._choices.map(func(c: Dictionary) -> String: return c.say)) if page() else "no page")
	if page():
		check("and they say so", FolkLines.SAYS[&"nan"].banned.has(page().line), page().line)
	await tap(KEY_TAB)
	check("no stall is open", not folk.resident(&"tug").stall.is_open())
	Weather.held = false
	Weather.day += 1
	Weather.skip_to(7.0)
	Weather.held = true
	await seconds(0.8)
	check("in the morning it is over", not town.is_banned())
	await stand_by(&"nan")
	await tap(KEY_E)
	await ticks(12)
	check("and she talks to you again", page() != null and page()._choices.size() >= 3)
	await tap(KEY_TAB)
	await ticks(4)


func remembers() -> void:
	Saves.in_tests_too = true
	var stall := folk.resident(&"nan").stall
	stall.restock()
	var goods := stall.pack()
	folk.secrets.append({"id": "7", "words": "That parcel was a wedding cake."})
	folk.move_in({"body": &"a", "skin": Color(0.6, 0.4, 0.3), "hair": Color.BLACK, "shirt": Color.WHITE, "leather": Color.BROWN, "trousers": Color.GRAY, "name": "Wes"})
	var told := folk._told.size()
	player.go_home(world.home_spot(player))
	await seconds(0.5)
	world.saves.save_now()
	await open_world()
	await find_them()
	check("they still know you", folk.has_met(&"nan") and folk.has_met(&"cutter"))
	check("and what they told you", folk._told.size() == told and told > 0, "%d" % told)
	check("and what the jobs were about", folk.secrets.size() == 1 and folk.secrets[0].words == "That parcel was a wedding cake.")
	check("the same goods are for sale", JSON.stringify(folk.resident(&"nan").stall.pack()) == JSON.stringify(goods))
	check("and whoever moved in still lives here", folk.newcomers.size() == 1 and folk.newcomers[0].name == "Wes")
	Saves.in_tests_too = false
