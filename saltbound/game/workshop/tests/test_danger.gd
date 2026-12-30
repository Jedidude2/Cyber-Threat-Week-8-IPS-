extends "res://workshop/tests/test_kit.gd"
## The animals of the reef and the sand: the warning each one gives, what it does, the right answer to it and the wrong one.
## And the raft's own shark, which eats, likes and forgets. The hunters are in test_danger_hunters.gd.

const DEEP := Vector3(60, -3.0, 150) ## open water, 11 m deep, a long way from everything

var all: Dangers
var lost := 0.0
var bites := 0
var most_at_once := 0
var crossed := 0
var _was := {}


func _init() -> void:
	peaceful = true


func run() -> void:
	await fresh()
	await stonefish_and_boots()
	await ray_and_shuffling()
	await eel_and_gloves()
	await trigger_and_its_cone()
	await shark_remembers()


func fresh() -> void:
	await open_world()
	all = Dangers.of(world)
	Weather.held = true
	player.needs.hurt.connect(func(much: float) -> void:
		lost += much
		bites += 1
		player.needs.health = 100.0)
	get_tree().physics_frame.connect(_watch)


## After every step: how many are at one person, and has anything gone through something solid?
func _watch() -> void:
	if not is_instance_valid(world):
		return
	var busy := 0
	for s: Node3D in get_tree().get_nodes_in_group(&"sharks"):
		if not s.visible:
			_was.erase(s)
			continue
		if s is Predator:
			if (s as Predator).state in [Predator.State.STRIKE, Predator.State.HOLD]:
				busy += 1
			if _was.has(s) and (_was[s] as Vector3).distance_to(s.global_position) > 0.001:
				var q := PhysicsRayQueryParameters3D.create(_was[s], s.global_position, 1 | 2 | 16)
				if not s.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
					crossed += 1
		_was[s] = s.global_position
	most_at_once = maxi(most_at_once, busy)


func until(done: Callable, longest: float) -> bool:
	for i in int(longest * 60.0):
		if done.call():
			return true
		await get_tree().physics_frame
	return bool(done.call())


func put(at: Vector3) -> void:
	let_go()
	player.go_home(Transform3D(Basis.IDENTITY, at))
	player.velocity = Vector3.ZERO
	lost = 0.0
	bites = 0
	all.set("_claims", {})
	await ticks(4)


## Hangs still in the water: the sea would lift a person who doesn't swim.
func stay_at(at: Vector3) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO


func hang(seconds_: float, look_at_it: Node3D = null, stop := Callable()) -> bool:
	for i in int(seconds_ * 60.0):
		stay_at(DEEP)
		if look_at_it:
			look_at_spot(look_at_it.global_position)
		if stop.is_valid() and stop.call():
			return true
		await get_tree().physics_frame
	return stop.is_valid() and bool(stop.call())


func one(title: String) -> Node3D:
	return all.find_child(title + "*", false, false) as Node3D


func away_with_you() -> void:
	for s: Node in get_tree().get_nodes_in_group(&"hunters"):
		if s is Predator and not (s as Predator).is_away():
			(s as Predator).leave(9999.0)


# ---------------------------------------------------------------- the ones that sting

func stonefish_and_boots() -> void:
	var s := one("StonefishSandbar")
	await put(s.global_position + Vector3(0, 0.4, 1.6))
	await seconds(0.8)
	var at := s.global_position
	face(at)
	key(KEY_W, true)
	var hit := await until(func() -> bool: return lost > 0.0, 4.0)
	key(KEY_W, false)
	check("walking onto a stone that is a stonefish stings", hit, "lost %.1f, %.2f m from it" % [lost, player.global_position.distance_to(at)])
	var first := lost
	var wits := Wits.of(player)
	check("and it slows you down", wits.slow < 0.6 and wits.is_stung(), str(wits.slow))
	await seconds(11.5)
	check("a stonefish costs 35 over ten seconds", absf(lost - 35.0) < 1.5 and first < 20.0, "%.1f at once, %.1f in all" % [first, lost])
	s.set("_rest", 0.0)
	var was := player.outfit.worn.duplicate()
	player.outfit.worn[Catalogue.WEAR[&"boots"]] = &"boots"
	await put(at + Vector3(0, 0.3, 1.2))
	face(at)
	var stood := [false]
	s.connect("stood_on", func(_w: Player) -> void: stood[0] = true, CONNECT_ONE_SHOT)
	key(KEY_W, true)
	await until(func() -> bool: return stood[0], 4.0)
	key(KEY_W, false)
	await seconds(1.5)
	check("boots stop its needles", stood[0] and lost == 0.0, "stood on it: %s, lost %.1f" % [stood[0], lost])
	player.outfit.worn = was


func ray_and_shuffling() -> void:
	var r := one("StingraySandbar") as Stingray
	await put(r.global_position + Vector3(0, 0.5, 1.5))
	await seconds(1.0)
	check("a stingray lies hidden under sand", r.state == Stingray.State.HIDDEN and float(r.get("_cover")) > 0.95)
	var at := r.global_position
	var left := [false]
	r.swam_off.connect(func() -> void: left[0] = true)
	await put(at + (at - Vector3(-130, at.y, 70)).normalized() * -2.8 + Vector3(0, 0.3, 0)) # from the shallow side
	key(KEY_C, true)
	key(KEY_W, true)
	for i in 60 * 7:
		face(at)
		if left[0]:
			break
		await get_tree().physics_frame
	key(KEY_W, false)
	key(KEY_C, false)
	check("shuffle along crouched and it goes before you get there", left[0] and lost == 0.0, "went: %s, lost %.1f, %.1f m from it" % [left[0], lost, player.global_position.distance_to(at)])
	await until(func() -> bool: return r.state == Stingray.State.HIDDEN, 25.0)
	check("and hides again somewhere else", r.state == Stingray.State.HIDDEN and r.global_position.distance_to(at) > 3.0, "%.1f m away" % r.global_position.distance_to(at))
	at = r.global_position
	left[0] = false
	await put(at + Vector3(0, 0.12, 0)) # right on top of it
	var tail := false
	for i in 60:
		stay_at(at + Vector3(0, 0.12, 0))
		await get_tree().physics_frame
		tail = tail or float(r.get("_tail")) > 0.5
		if lost > 0.0:
			break
	check("stand on it and the tail comes up and stings", tail and lost > 5.0, "lost %.1f" % lost)
	await seconds(1.0)
	await until(func() -> bool: return not Wits.of(player).is_stung(), 8.0)
	check("then it swims off", left[0] and r.global_position.distance_to(at) > 0.5, "%.1f m" % r.global_position.distance_to(at))


# ---------------------------------------------------------------- the ones that guard something

func eel_and_gloves() -> void:
	var e := one("Moray") as Moray
	var out := -e.global_basis.z
	var place := func(far: float) -> Vector3: return e.global_position + out * far - Vector3.UP * 1.35
	await put(place.call(4.5))
	for i in 30:
		stay_at(place.call(4.5))
		await get_tree().physics_frame
	check("the eel only watches from a distance", e.state == Moray.State.WATCH)
	for i in 50:
		stay_at(place.call(1.9))
		await get_tree().physics_frame
	check("closer, it leans out and gapes", e.state == Moray.State.WARN and float(e.get("_gape")) > 0.5 and lost == 0.0, "gape %.2f" % float(e.get("_gape")))
	var caught := [false]
	e.caught.connect(func(_w: Player) -> void: caught[0] = true)
	for i in 120:
		if caught[0]:
			break
		stay_at(place.call(0.8))
		await get_tree().physics_frame
	check("right up to the hole, it strikes and holds on", caught[0] and Wits.of(player).held_by == e and lost >= 11.9, "lost %.1f" % lost)
	key(KEY_S, true) # swimming away is no use
	await seconds(1.0)
	key(KEY_S, false)
	check("you can't just swim away", Wits.of(player).held_by == e)
	var before := e.pulls
	while bool(e.call("_eases")):
		await get_tree().physics_frame
	await tap(KEY_E)
	check("pulling at the wrong moment does nothing", e.pulls == before, str(e.pulls))
	for i in 8:
		if e.state != Moray.State.HOLD:
			break
		await until(func() -> bool: return bool(e.call("_eases")) or e.state != Moray.State.HOLD, 2.0)
		await tap(KEY_E)
		await until(func() -> bool: return not bool(e.call("_eases")) or e.state != Moray.State.HOLD, 2.0)
	check("four pulls in time get you free", e.state == Moray.State.HIDE and Wits.of(player).held_by == null, "%.1f lost" % lost)
	player.outfit.worn[&"hands"] = &"mesh_gloves"
	e.set("_until", 0.0)
	await put(place.call(5.0))
	await seconds(0.7)
	for i in 110:
		stay_at(place.call(0.85 if i > 50 else 2.0))
		await get_tree().physics_frame
	check("mesh gloves stop it", player.outfit.wears(&"mesh_gloves") and lost == 0.0, "lost %.1f" % lost)
	player.outfit.worn[&"hands"] = &"work_gloves"


func trigger_and_its_cone() -> void:
	var t := one("Triggerfish") as Triggerfish
	var nest := t.global_position
	var warned := [false]
	t.warned.connect(func(_w: Player) -> void: warned[0] = true)
	await put(nest + Vector3(1.0, 2.6, 0.5))
	for i in 80:
		stay_at(nest + Vector3(1.0, 2.6, 0.5))
		await get_tree().physics_frame
	check("over its nest the triggerfish puts up its spine", warned[0] and float(t.get("_spine_up")) > 0.8 and lost == 0.0, "warned: %s, spine %.2f, lost %.1f" % [warned[0], float(t.get("_spine_up")), lost])
	for i in 420:
		if bites >= 2:
			break
		stay_at(nest + Vector3(1.0, 2.6 + minf(i * 0.008, 3.0), 0.5)) # straight up, which is wrong
		await get_tree().physics_frame
	check("going up, it bites and bites again", bites >= 2, "%d bites" % bites)
	bites = 0
	var calm := [false]
	t.calmed.connect(func() -> void: calm[0] = true)
	for i in 200:
		stay_at(nest + Vector3(1.0 + i * 0.045, 4.0, 0.5))
		await get_tree().physics_frame
		if calm[0]:
			break
	check("going out sideways ends it", calm[0] and t.state == Triggerfish.State.HOME and bites <= 1, "%d bites on the way" % bites)


# ---------------------------------------------------------------- the raft's shark

func shark_remembers() -> void:
	var shark := world.shark
	shark.process_mode = Node.PROCESS_MODE_INHERIT
	await put(ship.to_global(Vector3(6, -1.2, 5)))
	give({&"raw_fish": 6})
	shark.clock = 400.0
	shark.call("_arrive")
	var meals := [0]
	shark.fed.connect(func(_w: Player) -> void: meals[0] += 1)
	var spot := player.global_position
	var missed := []
	for i in 5:
		for k in 60 * 40:
			stay_at(spot)
			look_at_spot(shark.global_position)
			await get_tree().physics_frame
			var off := shark.global_position.distance_to(player.global_position) # with its nose right there, E pushes it away instead
			if (off > 5.0 or all.is_friend()) and is_instance_valid(Wits.of(player).get("_far")) and get_tree().get_nodes_in_group(&"bait").is_empty():
				break
		var before: int = meals[0]
		if i == 2: # this one off the string, let go in the water
			FishString.of(player).hang(&"coral_trout", 2.0)
			FishString.of(player).drop_one()
		else:
			await tap(KEY_E)
		for k in 60 * 45: # it may be a long way off when the fish goes in
			stay_at(spot)
			await get_tree().physics_frame
			if meals[0] > before:
				break
		if meals[0] == before:
			missed.append([i, Shark.State.keys()[shark.state], get_tree().get_nodes_in_group(&"bait").size()])
		shark.set("_last_meal", -999.0)
	check("a fish thrown with E is eaten, and so is one off the string", meals[0] == 5, "%d of 5 %s" % [meals[0], missed])
	check("fed well and often, it likes you", all.is_friend() and lost == 0.0, "trust %.2f, lost %.1f" % [all.trust, lost])
	for i in 60 * 40:
		stay_at(spot)
		await get_tree().physics_frame
	check("then it swims with you and bites nobody", shark.state == Shark.State.FOLLOW and lost == 0.0, "%s, lost %.1f" % [Shark.State.keys()[shark.state], lost])
	var b := one("BullShark") as BullShark
	all.set("_claims", {})
	b.come(player)
	for i in 60 * 30:
		stay_at(spot)
		await get_tree().physics_frame
		if b.is_leaving():
			break
	check("and it drives off another shark", b.is_leaving() and lost == 0.0, "lost %.1f" % lost)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(all.pack()))
	var trust := all.trust
	all.unpack({})
	check("a new game starts without a friend", not all.is_friend())
	all.unpack(kept)
	check("it still likes you after a save", absf(all.trust - trust) < 0.02 and all.meals == meals[0], str(kept))
	all.trust = 1.0
	all.call("_grow_hungry", 1440.0)
	var after_one := all.is_friend()
	all.call("_grow_hungry", 1440.0)
	check("after two days without a fish it is a friend no longer", after_one and not all.is_friend(), "trust %.2f" % all.trust)
	shark.hurt(player)
	check("hurt it and it forgets", all.trust == 0.0)
	shark.leave(9999.0)
	shark.process_mode = Node.PROCESS_MODE_DISABLED
