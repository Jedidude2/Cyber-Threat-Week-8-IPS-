extends "res://workshop/tests/test_kit.gd"
## Spearfishing with real presses: the draw and the shot, where a point goes in, the gun, wary fish, the fight, the string.

const OPEN := Vector3(62.0, -5.0, -14.0) ## open water, far from everything

var hunt: Hunt
var landed_ones: Array = []


func _init() -> void:
	peaceful = true


func run() -> void:
	hunt = Hunt.of(self)
	check("the wild fish are in the world", hunt != null and Nerves.of(player) != null and FishString.of(player) != null)
	hunt.set_physics_process(false)
	Crew.of(self).new_catch.connect(func(kind: StringName, kilos: float, _who: Player, _news: StringName) -> void: landed_ones.append([kind, kilos]))
	player.hands.give(&"spear")
	await the_draw()
	await where_it_goes_in()
	await the_gun()
	await wary_fish()
	await a_nosy_one()
	await the_fight()
	await out_of_air()
	await the_string()
	await who_lives_where()


# ---------------------------------------------------------------- helpers

func dive(at := OPEN) -> void:
	let_go()
	player.go_home(Transform3D(Basis.IDENTITY, at))
	player.mode = Player.Mode.SWIM
	player.needs.air = 100.0
	await ticks(4)


func clear() -> void:
	for f: WildFish in get_tree().get_nodes_in_group(&"hunted"):
		f.end()
	await ticks(2)


## A fish that waits where it is put, side on. hold: it doesn't move until something hits it.
func put(kind: StringName, kilos: float, where: Vector3, facing := PI * 0.5, hold := true) -> WildFish:
	var f := WildFish.make(kind, kilos)
	f.lives_at = &"test"
	hunt.add_child(f)
	f.settle(where, facing)
	if hold:
		f.set_physics_process(false)
	return f


func eyes() -> Vector3:
	return player.camera.global_position


func tool() -> HuntTool:
	return player.hands.tool_named(player.hands.holding) as HuntTool


## Draws all the way, takes aim and lets go. Waits until it has hit something or is on its way back.
func shoot_at(spot: Callable, draw := 0.68) -> void:
	await until_ready()
	mouse(MOUSE_BUTTON_LEFT, true)
	for i in roundi(draw * 60.0):
		look_at_spot(spot.call())
		await get_tree().physics_frame
	look_at_spot(spot.call())
	mouse(MOUSE_BUTTON_LEFT, false)
	for i in 50:
		await get_tree().physics_frame
		if tool().fighting() or (i > 4 and not tool().shaft.state == SpearShaft.State.FLYING):
			break


func until_ready() -> void:
	for i in 260:
		if player.hands.ready_to_use() and not tool().shaft.is_out() and tool().in_arms == null and player.hands.shows(player.hands.holding):
			break
		await get_tree().physics_frame
	await ticks(30)


# ---------------------------------------------------------------- the tests

func the_draw() -> void:
	print("the draw")
	await clear()
	await dive()
	var spear := player.hands.spear
	await until_ready()
	mouse(MOUSE_BUTTON_LEFT, true)
	await seconds(0.3)
	var half := spear.power
	await seconds(0.35)
	check("the band stretches while you hold on", half > 0.3 and half < 0.7 and spear.power >= 1.0, "%.2f half way, %.2f after 0.65 s" % [half, spear.power])
	check("you can see it", spear.in_hand.get_node(^"Band").visible and not spear.in_hand.get_node(^"Loop").visible)
	check("and feel it", Feel.of(player)._going.has(&"band"))
	await seconds(3.6)
	check("your arm shakes when you hold it too long", Nerves.of(player).shaky > 0.05, "%.2f" % Nerves.of(player).shaky)
	var from := spear.in_hand.global_transform * SpearTool.POINT
	mouse(MOUSE_BUTTON_LEFT, false)
	var far := 0.0
	var gone := 0.0
	for i in 150:
		await get_tree().physics_frame
		if spear.shaft.is_out():
			gone += 1.0 / 60.0
			if spear.shaft.state == SpearShaft.State.FLYING or spear.shaft.state == SpearShaft.State.ADRIFT:
				far = maxf(far, spear.shaft.point().distance_to(from))
	check("a full draw goes as far as the cord", far > 3.2 and far < 3.8, "%.2f m" % far)
	check("and it is back in your hand soon", not spear.shaft.is_out() and gone < 1.4 and spear.in_hand.visible, "%.2f s" % gone)
	await until_ready()
	from = spear.in_hand.global_transform * SpearTool.POINT
	mouse(MOUSE_BUTTON_LEFT, true)
	await seconds(0.26)
	mouse(MOUSE_BUTTON_LEFT, false)
	var short := 0.0
	for i in 90:
		await get_tree().physics_frame
		if spear.shaft.state == SpearShaft.State.FLYING or spear.shaft.state == SpearShaft.State.ADRIFT:
			short = maxf(short, spear.shaft.point().distance_to(from))
	check("half a draw goes half as far", short > 0.6 and short < 2.9, "%.2f m" % short)
	await until_ready()
	await click()
	var out := false
	for i in 30:
		await get_tree().physics_frame
		out = out or spear.shaft.is_out()
	check("a short press is a thrust and stays in your hand", not out and spear._clock < 1.0)


func where_it_goes_in() -> void:
	print("where it goes in")
	var wrong: Array[String] = []
	var n := 0
	for kind: StringName in [&"coral_trout", &"red_emperor", &"barracuda", &"mahi_mahi", &"clownfish", &"lionfish"]:
		var usual: float = (Species.ALL[kind].kilos as Vector3).y
		for part: Array in [[&"head", 0.17], [&"body", 0.50], [&"tail", 0.90]]:
			await clear()
			await dive()
			var f := put(kind, usual, eyes() + Vector3(0, -0.15, -2.4))
			var along: float = (part[1] - 0.5) * f.metres
			await shoot_at(func() -> Vector3: return f.place() * Vector3(0, 0, along))
			f.set_physics_process(true)
			await ticks(3)
			var want := &"head" if f.kilos < 1.0 else part[0] as StringName
			var ok := false
			match want:
				&"head": ok = f.is_dead() and f.is_on()
				&"body": ok = not f.is_dead() and f.is_on() and f.mood == WildFish.Mood.ON
				_: ok = not f.is_on() and not f.is_dead() and f.bleeding > 0.0
			n += 1
			if not ok:
				wrong.append("%s %s (dead %s, on %s, bleeds %.1f)" % [kind, part[0], f.is_dead(), f.is_on(), f.bleeding])
			player.hands.drop_everything()
	check("head: dead at once. Body: it is on. Tail: it tears off and bleeds", wrong.is_empty(), "%d of %d. %s" % [n - wrong.size(), n, ", ".join(wrong)])
	await clear()
	await dive()
	var big := put(&"trevally", 40.0, eyes() + Vector3(0, -0.1, -3.4))
	await shoot_at(func() -> Vector3: return big.place().origin)
	check("a pole spear bounces off a giant from far off", not big.is_on() and big.bleeding <= 0.0 and big.mood == WildFish.Mood.FLEEING)
	await clear()
	await dive()
	var near := put(&"coral_trout", 4.0, eyes() + Vector3(0, -0.1, -2.0))
	await until_ready()
	look_at_spot(near.place() * Vector3(0, 0, -0.2))
	await click()
	await ticks(14)
	check("a thrust finds a fish that is close", near.is_on())
	player.hands.drop_everything()


func the_gun() -> void:
	print("the gun")
	await clear()
	await dive()
	check("you can make one", not Catalogue.RECIPES[&"spear_gun"].has("ready") or Catalogue.RECIPES[&"spear_gun"].ready)
	player.hands.give(&"spear_gun")
	var gun := player.hands.tool_named(&"spear_gun") as SpearGunTool
	await until_ready()
	mouse(MOUSE_BUTTON_LEFT, true)
	var took := 0.0
	while gun.loaded < 1.0 and took < 9.0:
		await get_tree().physics_frame
		took += 1.0 / 60.0
	check("loading takes two seconds of pulling", took > 1.7 and took < 2.5, "%.2f s" % took)
	await seconds(0.3)
	check("and it doesn't go off in your hands", gun.loaded >= 1.0 and not gun.shaft.is_out())
	mouse(MOUSE_BUTTON_LEFT, false)
	await ticks(5)
	mouse(MOUSE_BUTTON_RIGHT, true)
	await seconds(0.6)
	check("aiming brings things closer", player.camera.fov < 56.0, "%.0f degrees wide" % player.camera.fov)
	player.pitch = 0.0
	var from := gun._shaft_in_it.global_transform * SpearGunTool.POINT
	await click()
	var far := 0.0
	for i in 60:
		await get_tree().physics_frame
		far = maxf(far, gun.shaft.point().distance_to(from)) if gun.shaft.is_out() else far
	mouse(MOUSE_BUTTON_RIGHT, false)
	check("it shoots nine metres", far > 8.0 and far < 9.8, "%.1f m" % far)
	check("and then the shaft has to be wound in", gun.shaft.is_out())
	mouse(MOUSE_BUTTON_LEFT, true)
	took = 0.0
	while gun.shaft.is_out() and took < 9.0:
		await get_tree().physics_frame
		took += 1.0 / 60.0
	check("which takes a few seconds", took > 1.0 and took < 6.0, "%.1f s" % took)
	key(KEY_W, true)
	took = 0.0
	while gun.loaded < 1.0 and took < 9.0:
		await get_tree().physics_frame
		took += 1.0 / 60.0
	key(KEY_W, false)
	check("loading is slower while you swim", took > 2.6, "%.2f s" % took)
	mouse(MOUSE_BUTTON_LEFT, false)
	await dive()
	var big := put(&"trevally", 18.0, eyes() + Vector3(0, -0.1, -5.0))
	mouse(MOUSE_BUTTON_RIGHT, true)
	await seconds(0.4)
	look_at_spot(big.place().origin + Vector3.UP * 0.08)
	await click()
	mouse(MOUSE_BUTTON_RIGHT, false)
	await ticks(20)
	check("it gets through a big one from five metres", big.is_on(), "%s" % WildFish.Mood.keys()[big.mood])
	player.hands.drop_everything()
	await until_ready()


## Swims at a trout from twelve metres, and gives back how close it lets you come.
func closest(fast: bool) -> float:
	await clear()
	await dive()
	player.hands.hold(&"spear")
	var f := put(&"coral_trout", 4.0, eyes() + Vector3(0, -0.2, -11.0), PI * 0.5, false)
	f.home = f.place().origin
	f._until = 60.0
	var least := 99.0
	if fast:
		key(KEY_SHIFT, true)
		key(KEY_W, true)
	for i in 60 * 40:
		look_at_spot(f.place().origin)
		if not fast and i % 100 in [0, 14]: # a little push now and then, and drift
			key(KEY_W, i % 100 == 0)
		await get_tree().physics_frame
		least = minf(least, eyes().distance_to(f.place().origin))
		if f.mood == WildFish.Mood.FLEEING:
			break
	let_go()
	return least


func wary_fish() -> void:
	print("wary fish")
	var fast := await closest(true)
	var slow := await closest(false)
	check("a fast diver scares it off long before he gets there", fast > 4.5, "gone at %.1f m" % fast)
	check("a slow one gets close enough for a shot", slow < 3.4, "%.1f m" % slow)
	await clear()
	await dive()
	var f := put(&"coral_trout", 4.0, eyes() + Vector3(0, 0, -7.0), PI * 0.5, false)
	f._until = 60.0
	hunt.noise(eyes(), 1.0)
	await ticks(4)
	check("so does a loud noise", f.mood == WildFish.Mood.FLEEING)
	hunt.spook(&"test", 0.6)
	check("and a place remembers", hunt.spooked(&"test") >= 0.6)


func a_nosy_one() -> void:
	print("lying still")
	await clear()
	await dive(Vector3(OPEN.x, -10.6, OPEN.z))
	await seconds(5.0)
	check("you can lie on the bottom", Nerves.of(player).lying and Nerves.of(player).calm > 0.95, "still for %.1f s" % Nerves.of(player).still)
	var fish: Array[WildFish] = []
	for i in 3:
		var a := -0.9 + 0.9 * i
		var f := put([&"coral_trout", &"trevally", &"barracuda"][i], 0.0, eyes() + Vector3(sin(a) * 9.0, 1.2, -cos(a) * 9.0), PI * 0.5, false)
		f.home = f.place().origin
		f._until = 9.0
		fish.append(f)
	var least := [99.0, 99.0, 99.0]
	for i in 60 * 60:
		await get_tree().physics_frame
		for k in 3:
			least[k] = minf(least[k], fish[k].place().origin.distance_to(eyes()))
	check("and they come to look at you", least.filter(func(d: float) -> bool: return d < 3.6).size() >= 2, "%.1f, %.1f and %.1f m away" % least)


func the_fight() -> void:
	print("the fight")
	player.hands.hold(&"spear")
	# played well: haul while it rests, and let it run
	for kind: StringName in [&"coral_trout", &"mahi_mahi"]:
		await clear()
		await dive()
		landed_ones.clear()
		var f := put(kind, 0.0, eyes() + Vector3(0, -0.15, -2.2))
		var kilos := f.kilos
		await shoot_at(func() -> Vector3: return f.place().origin)
		f.set_physics_process(true)
		var began := player.global_position
		var took := 0.0
		var towed := 0.0
		var most := 0.0
		while tool().fighting() and took < 90.0:
			var l := f.fight.line_of(tool().shaft)
			var pull: bool = (f.fight.power < 0.30 or f.fight.left < 0.05) and l.strain < 0.7
			if pull != (MOUSE_BUTTON_LEFT in _held_buttons):
				mouse(MOUSE_BUTTON_LEFT, pull)
			await get_tree().physics_frame
			took += 1.0 / 60.0
			towed = maxf(towed, player.global_position.distance_to(began))
			most = maxf(most, float(l.strain))
		mouse(MOUSE_BUTTON_LEFT, false)
		check("%s of %.0f kg: hauled in with patience" % [kind, kilos], tool().in_arms != null and landed_ones.size() == 1, "%.0f s, towed %.1f m, strain up to %.2f" % [took, towed, most])
		check("it lies in both hands", tool().in_arms != null and player.hands.right.visible)
		var before := player.pockets.fish.size()
		await seconds(2.4)
		check("and then hangs on your string", player.pockets.fish.size() == before + 1 and FishString.of(player).bodies.size() == before + 1)
	# played badly
	await clear()
	await dive()
	player.hands.hold(&"spear")
	var b := put(&"mahi_mahi", 14.0, eyes() + Vector3(0, -0.15, -1.9))
	await shoot_at(func() -> Vector3: return b.place().origin)
	b.set_physics_process(true)
	mouse(MOUSE_BUTTON_LEFT, true)
	var took := 0.0
	while tool().fighting() and took < 60.0:
		await get_tree().physics_frame
		took += 1.0 / 60.0
	mouse(MOUSE_BUTTON_LEFT, false)
	check("hauling all the time tears the point out", tool().in_arms == null and is_instance_valid(b) and not b.is_on() and b.bleeding > 0.0, "after %.1f s" % took)
	await until_ready()
	check("the spear comes back", tool().shaft.state == SpearShaft.State.HOME)


func out_of_air() -> void:
	print("out of air")
	await clear()
	await dive()
	player.needs.process_mode = Node.PROCESS_MODE_INHERIT
	player.needs.recover()
	player.needs.health = 100.0
	var f := put(&"mahi_mahi", 16.0, eyes() + Vector3(0, -0.15, -1.9))
	await shoot_at(func() -> Vector3: return f.place().origin)
	f.set_physics_process(true)
	check("it is on", tool().fighting())
	player.needs.air = 6.0
	var beats := 0
	var was := 0.0
	for i in 60 * 3:
		await get_tree().physics_frame
		if player.needs.beat > was + 0.5:
			beats += 1
		was = player.needs.beat
	check("your heart pounds", beats >= 3, "%d beats in 3 s" % beats)
	player.needs.harm(200.0, &"air")
	await seconds(3.0)
	check("passing out lets go of it", not f.is_on() if is_instance_valid(f) else true)
	check("and you wake up on the raft", player.mode == Player.Mode.WALK)
	await seconds(2.0)
	player.needs.health = 100.0
	player.needs.process_mode = Node.PROCESS_MODE_DISABLED


func the_string() -> void:
	print("the string")
	await clear()
	player.hands.give(&"spear")
	while not player.pockets.fish.is_empty():
		player.pockets.take_fish()
	await dive()
	var string := FishString.of(player)
	for kilos: float in [3.0, 6.0, 1.6, 8.0, 5.0]:
		string.hang(&"coral_trout", kilos)
	await seconds(1.0)
	check("five fish trail from your belt", string.bodies.size() == 5 and string.bodies[4].global_position.distance_to(eyes()) < 4.0, "%.1f kg" % string.kilos())
	string.hang(&"red_emperor", 7.0)
	var least := 99.0
	for f in player.pockets.fish:
		least = minf(least, f.kilos)
	check("a sixth one pushes the smallest off", player.pockets.fish.size() == 5 and least == 3.0)
	# how much slower
	var swam: Array[float] = []
	for full: bool in [true, false]:
		if not full:
			var keep := player.pockets.fish.duplicate()
			player.pockets.fish.clear()
			player.pockets.changed.emit()
			await swim(swam)
			player.pockets.fish.assign(keep)
			player.pockets.changed.emit()
		else:
			await swim(swam)
	check("their weight slows you down", swam[0] < swam[1] * 0.88, "%.1f m against %.1f m" % swam)
	key(KEY_CTRL, true)
	await ticks(4)
	await tap(KEY_E)
	key(KEY_CTRL, false)
	await ticks(3)
	check("crouch and interact drop the last one", player.pockets.fish.size() == 4 and string.bodies.size() == 4)
	check("a shark can take one instead of your leg", FishString.rip(player, eyes()) and player.pockets.fish.size() == 3)
	# saving
	player.pockets.changed.emit()
	Saves.in_tests_too = true
	world.saves.save_now()
	await open_world()
	await seconds(1.0)
	Saves.in_tests_too = false
	check("they are still there after loading", player.pockets.fish.size() == 3 and FishString.of(player).bodies.size() == 3)
	hunt = Hunt.of(self)
	check("what the game has explained stays explained", hunt.told.has("fight"))
	while not player.pockets.fish.is_empty():
		player.pockets.take_fish()
	check("nothing to take from an empty string", not FishString.rip(player, eyes()))


func swim(swam: Array[float]) -> void:
	await dive()
	var from := player.global_position
	key(KEY_W, true)
	await seconds(4.0)
	key(KEY_W, false)
	swam.append(player.global_position.distance_to(from))


func sees(eye: Transform3D, at: Vector3) -> bool:
	var off := at - eye.origin
	return off.length() < 39.5 and off.normalized().dot(-eye.basis.z) > 0.55 and hunt._ray(eye.origin, at).is_empty()


func who_lives_where() -> void:
	print("who lives where")
	hunt.set_physics_process(true)
	var popped := 0
	var least := 99.0
	var seen_before := {}
	for place: StringName in [&"reef", &"wreck", &"rocks", &"lagoon"]:
		await clear()
		hunt._lists.clear()
		var middle := hunt._middle(place)
		var there := Vector3(middle.x + hunt._wide(place) + 6.0, -2.5, middle.z) if place != &"lagoon" else Vector3(2.0, -2.0, -14.0) # it fills while you are still outside it
		await dive(there)
		var kinds := {}
		for i in 60 * 14:
			if i % 60 == 0:
				player.yaw = i / 60 * 0.9
				player.global_position = there
				player.velocity = Vector3.ZERO
			var saw := player.camera.global_transform # what was on the screen just before
			await get_tree().physics_frame
			for f: WildFish in get_tree().get_nodes_in_group(&"hunted"):
				kinds[String(f.kind)] = true
				if not seen_before.has(f.get_instance_id()):
					seen_before[f.get_instance_id()] = true
					var at := f.place().origin
					var far := at.distance_to(saw.origin)
					least = minf(least, far)
					if sees(saw, at) and sees(player.camera.global_transform, at):
						popped += 1
						print("  %s of %s popped up %.1f m off at %s" % [f.kind, place, far, at])
		var strangers := kinds.keys().filter(func(k: String) -> bool: return not (Species.ALL[StringName(k)].lives as Array).has(place) and not (Species.ALL[StringName(k)].lives as Array).has(&"open"))
		check("%s has fish, and only its own" % place, kinds.size() >= (1 if place == &"lagoon" else 2) and strangers.is_empty(), "%s" % [kinds.keys()])
	check("none of them came out of nowhere in front of you", popped == 0, "%d did, the nearest arrived %.0f m off" % [popped, least])
