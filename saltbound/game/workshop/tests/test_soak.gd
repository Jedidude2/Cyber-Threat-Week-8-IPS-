extends "res://workshop/tests/test_kit.gd"
## Somebody without a plan presses everything at once, in one place after the other: on a full raft, on every island, under
## water, inside the wreck, on a trader's deck, all over the town, at the places further out and in a storm, and then the same
## with a mate on a controller. Nothing may break, nobody may fall out of the world, and afterwards they can still walk.
## SOAK=120 ./test.sh soak  spends two minutes of the game in each place instead of 15 seconds. SEED=2 presses other buttons.
## PART=near or PART=town or PART=far  goes to only some of the places.

const KEYS: Array[Key] = [KEY_W, KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_C, KEY_SHIFT, KEY_TAB, KEY_B, KEY_E, KEY_E, KEY_Q, KEY_G, KEY_F, KEY_R, KEY_X, KEY_Z, KEY_J, KEY_H, KEY_T,
	KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8]
const BUTTONS: Array[JoyButton] = [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_STICK,
	JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
const PAD := 1
const PIECES: Array[StringName] = [&"still", &"locker", &"bunk", &"live_well", &"grill", &"furnace", &"workbench", &"loom", &"drying_rack", &"grindstone", &"rain_barrel", &"saw_bench", &"tank", &"cabinet",
	&"sail", &"tiller", &"anchor", &"pump"]

var each := 15.0
var two: Player = null

var _down := {}
var _odd: Array[String] = []


func run() -> void:
	if OS.has_environment("SOAK"):
		each = float(OS.get_environment("SOAK"))
	if OS.has_environment("SEED"):
		seed(int(OS.get_environment("SEED")))
	var part := OS.get_environment("PART")
	var nodes := 0
	for mates in [false, true]:
		if mates:
			two = world.come_in(PlayerInput.Kind.CONTROLLER, PAD)
			await seconds(1.0)
			check("a mate comes in", two != null and world.players.size() == 2)
		await a_full_raft()
		if part != "" and part != "near":
			await _further(part)
			if not mates:
				nodes = get_tree().get_node_count()
				_memory("after one round")
			continue
		await somewhere("the raft", func() -> Transform3D: return world.home_spot())
		await somewhere("the beach", _on(&"home", 27.0))
		await somewhere("the palms", _on(&"home", 6.0))
		await somewhere("the sandbar", _on(&"sandbar", 5.0))
		await somewhere("the gull rocks", _on(&"rocks", 8.0))
		await somewhere("the reef", func() -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(Places.ALL[&"reef"].at.x, -4.0, Places.ALL[&"reef"].at.y)))
		var wreck := world.get_node_or_null(^"Wreck")
		if wreck:
			for spot in ["TreasureSpot1", "TreasureSpot3", "BellSpot"]:
				var mark := wreck.find_child(spot, true, false) as Node3D
				if mark:
					await somewhere("the wreck, " + spot, func() -> Transform3D: return Transform3D(Basis.IDENTITY, mark.global_position + Vector3.UP * 0.5))
		var visits := Visits.of(world)
		if visits and visits.on_the_way == null and visits.send(&"jasper"):
			var boat := visits.trader(&"jasper").boat
			for i in 60 * 40:
				await get_tree().physics_frame
				if visits.on_the_way == null or i > 60 * 30 and boat.global_position.distance_to(ship.global_position) < 25.0:
					break
			await somewhere("beside a trader", func() -> Transform3D: return world.home_spot())
		if part == "":
			await _further("town")
			await _further("far")
		if not mates:
			nodes = get_tree().get_node_count()
			_memory("after one round")
	_memory("after two rounds")
	print("  %d things in the world after one round, %d after two" % [nodes, get_tree().get_node_count()])


## The town, and the places further out.
func _further(part: String) -> void:
	var town := TownPlace.of(world)
	var sites := Sites.of(world)
	if part == "town" and town:
		var spots := {"the market": Vector3(-48.6, 0.95, 18.6), "the job board": Vector3(-55.4, 0.95, 18.4), "the yard on deck": Vector3(-61.0, 8.8, -2.6), "the Stacks": Vector3(8.0, 14.0, 5.6),
			"the Hold": Vector3(-6.5, 0.95, -5.0), "the bridge": Vector3(-94.8, 24.4, -0.4)}
		for title: String in spots:
			await somewhere(title, func() -> Transform3D: return town.global_transform * Transform3D(Basis.IDENTITY, spots[title]))
	if part == "far":
		for one in [[&"light", "Lens"], [&"plane", "Cabin"], [&"pump", "PumpWork"], [&"arch", ""], [&"vanishing", ""]]:
			await somewhere("the %s" % one[0], func() -> Transform3D: return _at_site(sites, one[0], one[1]))
		Weather.bring_storm(-20.0, 200.0)
		await seconds(2.0)
		await somewhere("the raft in a storm", func() -> Transform3D: return world.home_spot())


func _at_site(sites: Sites, id: StringName, title: String) -> Transform3D:
	var at := sites.spot(id, title).origin if sites and title != "" else Vector3.INF
	if not at.is_finite() or at == Vector3.ZERO:
		var middle: Vector2 = Places.ALL[id].at
		at = Vector3(middle.x + 3.0, 0.5, middle.y + 3.0)
	return Transform3D(Basis.IDENTITY, at + Vector3(0.5, 0.3, 0.5))


func _memory(when: String) -> void:
	print("  %s: %.0f MB, %d objects, %d nodes outside the world" % [when, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])


## One of everything, on a raft that has room for it.
func a_full_raft() -> void:
	await raft(8, 6)
	var i := 0
	for kind in PIECES:
		if Catalogue.RECIPES.has(kind) and ship.deck.has_method("add_thing") and i < 24:
			var cell := Vector2i(-4 + (i * 2) % 8, -3 + (i * 2) / 8)
			if ship.deck.floors.has(cell) and ship.deck.floors[cell].thing == null and ResourceLoader.exists("res://scenes/pieces/%s.tscn" % kind):
				ship.deck.add_thing(kind, cell, 0)
			i += 1
	await seconds(1.0)


## A spot on foot, this far from the middle of a place.
func _on(place: StringName, off: float) -> Callable:
	return func() -> Transform3D:
		var middle: Vector2 = Places.ALL[place].at
		for turn in 12:
			var way := Vector2.from_angle(turn * TAU / 12.0) * off + middle
			var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(way.x, 40.0, way.y), Vector3(way.x, -3.0, way.y), 1 | 16))
			if not hit.is_empty() and hit.position.y > 0.4:
				return Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * 0.2)
		return world.home_spot()


func somewhere(name_of_it: String, where: Callable) -> void:
	_odd.clear()
	var spot: Transform3D = where.call()
	for who in world.players:
		who.go_home(spot.translated(Vector3(0.6 * who.number, 0.0, 0.0)))
		who.needs.health = 100.0
		who.needs.air = 100.0
		who.hands.turn_out()
		for tool in Hands.ORDER:
			if tool != &"map":
				who.hands.give(tool)
		for good: StringName in [&"timber", &"plastic", &"rope", &"scrap", &"stone", &"twine", &"metal", &"cloth", &"raw_fish"]:
			who.pockets.add_all({good: 12})
	var was: Array[Vector3] = []
	for who in world.players:
		was.append(who.global_position)
	for i in int(each * 60.0):
		_press(i)
		await get_tree().physics_frame
		for n in world.players.size():
			var at := world.players[n].global_position
			if not at.is_finite() or at.y < -45.0 or at.length() > 900.0:
				_odd.append("player %d is at %s" % [n + 1, at])
				world.players[n].go_home(world.home_spot())
			elif n < was.size() and at.distance_to(was[n]) > 6.0 and world.players[n].needs.health > 1.0:
				_far(n, was[n], at)
			if n < was.size():
				was[n] = at
		if _odd.size() > 5:
			break
	_let_all_go()
	await ticks(10)
	var able := 0
	for who in world.players:
		who.needs.health = 100.0
		who.go_home(world.home_spot(who))
	await ticks(40)
	for who in world.players: # everything that is open can be closed, and then there are legs again
		for i in 4:
			if who.controls.in_list or who.builder.active:
				if who == player:
					await tap(KEY_C)
				else:
					button(JOY_BUTTON_B, true, PAD)
					await ticks(3)
					button(JOY_BUTTON_B, false, PAD)
				await ticks(8)
		if who.mode == Player.Mode.WALK and not who.controls.in_list:
			able += 1
		else:
			_odd.append("player %d is left in mode %s, list %s, building %s" % [who.number + 1, Player.Mode.find_key(who.mode), who.controls.in_list, who.builder.active])
	check("%s, for %d s, %s" % [name_of_it, int(each), "one player" if world.players.size() == 1 else "two players"], _odd.is_empty() and able == world.players.size(), str(_odd.slice(0, 4)))


## Waking up in the bunk or being carried home is a jump as well, and those are fine. Anything else is not.
func _far(n: int, from: Vector3, to: Vector3) -> void:
	if to.distance_to(world.home_spot().origin) > 8.0:
		_odd.append("player %d jumped from %s to %s" % [n + 1, from.snapped(Vector3.ONE * 0.1), to.snapped(Vector3.ONE * 0.1)])


func _press(i: int) -> void:
	if randf() < 0.20:
		var one: Key = KEYS.pick_random()
		key(one, not _held.has(one))
	if randf() < 0.07:
		var one: MouseButton = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT].pick_random()
		mouse(one, not _held_buttons.has(one))
	if randf() < 0.10:
		var move := InputEventMouseMotion.new()
		move.screen_relative = Vector2(randf_range(-170, 170), randf_range(-60, 60))
		Input.parse_input_event(move)
	if two == null or not is_instance_valid(two):
		return
	if randf() < 0.20:
		var one: JoyButton = BUTTONS.pick_random()
		_down[one] = not _down.get(one, false)
		button(one, _down[one], PAD)
	if randf() < 0.07:
		trigger([JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT].pick_random(), float(randi() % 2), PAD)
	if randf() < 0.06:
		stick([JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y].pick_random(), randf_range(-1.0, 1.0), PAD)


func _let_all_go() -> void:
	let_go()
	for one: JoyButton in _down:
		button(one, false, PAD)
	_down.clear()
	if two:
		for axis: JoyAxis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
			stick(axis, 0.0, PAD)
