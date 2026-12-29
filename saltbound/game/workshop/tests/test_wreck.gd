extends "res://workshop/tests/test_kit.gd"
## The shipwreck: every room can be reached and left again, and one breath is enough. Then the whole job from the generator to
## the plans on the bridge, with real key presses, and what is left of it after a save.

var wreck: Wreck
var stern: Node3D
var least_air := 100.0


func _init() -> void:
	peaceful = true


func run() -> void:
	wreck = Wreck.of(self)
	stern = wreck.stern
	player.needs.process_mode = Node.PROCESS_MODE_INHERIT
	marks()
	rooms("with somebody standing in the doorway")
	await engine()
	await plug()
	await switch()
	await fuse()
	await out_and_up()
	await bridge()
	loot()
	rooms("after she has shifted, and again with somebody in the doorway")
	saving()


# ---------------------------------------------------------------- helpers

## A spot aboard, measured like tools/wreck_ship.py does: to starboard, up from the keel, forward from the stern.
func aboard(x: float, y: float, f: float) -> Vector3:
	return stern.global_transform * Vector3(x, y, -f)


func look_to(at: Vector3) -> void:
	var d := at - player.camera.global_position
	player.yaw = atan2(-d.x, -d.z)
	player.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.5, 1.5)


func put(at: Vector3) -> void:
	let_go()
	player.go_home(Transform3D(Basis.IDENTITY, at))
	player.needs.health = 100.0
	player.needs.water = 100.0
	player.needs.food = 100.0
	await ticks(8)


## Swims or walks there. False if it takes too long, which is what being stuck looks like. low: with the button to crouch or dive.
func go(at: Vector3, most := 7.0, near := 0.55, backwards := false, low := false) -> bool:
	var there := false
	key(KEY_S if backwards else KEY_W, true)
	for i in roundi(most * 60.0):
		look_to(at)
		if backwards:
			player.yaw += PI
			player.pitch = -player.pitch
		# nobody dives backwards without this button. And low is along the floor, not down past the hole you want to go through
		key(KEY_C, player.camera.global_position.y > at.y + (0.6 if backwards else -0.3) and (backwards or low))
		await get_tree().physics_frame
		least_air = minf(least_air, player.needs.air)
		var eyes := player.camera.global_position
		var off := at - eyes
		if player.mode != Player.Mode.SWIM:
			off.y = maxf(absf(off.y) - 1.3, 0.0) # on your feet only the floor you are on counts
		elif low:
			off.y = maxf(absf(off.y) - 1.8, 0.0)
		if off.length() < near:
			there = true
			break
	key(KEY_S if backwards else KEY_W, false)
	key(KEY_C, false)
	if not there:
		print("      stopped at %s, wanted %s, %s" % [_local(player.camera.global_position), _local(at), Player.Mode.keys()[player.mode]])
	return there


func _local(at: Vector3) -> String:
	var p := stern.global_transform.affine_inverse() * at
	return "(%.1f, %.1f, f %.1f)" % [p.x, p.y, -p.z]


func way(steps: Array[Vector3], most := 7.0) -> bool:
	for s in steps:
		if not await go(s, most):
			let_go()
			return false
	return true


## Looks at a thing until you hang still in front of it. In the water you glide on for a while.
func turn_to(thing: Node3D) -> void:
	for i in 150:
		look_to(thing.global_position)
		await get_tree().physics_frame
		if i > 10 and player.velocity.length() < 0.35 and player.get(&"_target") == thing:
			return
	print("      %s is out of reach from %s, which looks at %s" % [thing.name, _local(player.camera.global_position), player.get(&"_target")])


func up_for_air() -> bool:
	for i in 90:
		if not player.eyes_under:
			return true
		await get_tree().physics_frame
	return false


func hold_e(s: float) -> void:
	key(KEY_E, true)
	await seconds(s)
	key(KEY_E, false)
	await ticks(3)


# ---------------------------------------------------------------- the place

func marks() -> void:
	print("what other builders look for")
	var all := true
	for title: String in ["TreasureSpot1", "TreasureSpot2", "TreasureSpot3", "TreasureSpot4", "BellSpot", "FishSpot1", "DangerSpot1"]:
		all = all and wreck.find_child(title, true, false) is Marker3D
	check("places for treasure, the bell, fish and trouble", all)
	var bell := wreck.find_child("BellSpot", true, false) as Node3D
	check("the bell's place is on the sea bed", bell.global_position.y < -9.0 and bell.global_position.y > -11.2, "%.1f" % bell.global_position.y)


## Fills the water and the rooms with swimmers, one arm's length apart, starting from the open sea. The doorway on deck does not
## count, so every room is reached some other way, and nobody can be shut in by somebody who stands in it.
func rooms(when: String) -> void:
	print("rooms, ", when)
	var space := player.get_world_3d().direct_space_state
	var body := SphereShape3D.new()
	body.radius = 0.34
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = body
	ask.collision_mask = 1
	const STEP := 0.40
	var free := {}
	var queue: Array[Vector3i] = [Vector3i(-22, 16, 40)]
	var home := stern.global_transform
	free[queue[0]] = true
	var i := 0
	while i < queue.size():
		var c := queue[i]
		i += 1
		for d: Vector3i in [Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
			var n := c + d
			if free.has(n) or n.x < -22 or n.x > 15 or n.y < 0 or n.y > 31 or n.z < 4 or n.z > 84:
				continue
			if absf(n.x * STEP) < 1.0 and n.y * STEP > 9.8 and n.y * STEP < 12.4 and absf(n.z * STEP - 8.0) < 0.5:
				continue
			ask.transform = Transform3D(Basis.IDENTITY, home * Vector3(n.x * STEP, n.y * STEP, -n.z * STEP))
			if n.x < -16 or space.intersect_shape(ask, 1).is_empty(): # out there is only water
				free[n] = true
				queue.append(n)
			else:
				free[n] = false
	var reached := func(x: float, y: float, f: float) -> bool:
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for df in range(-1, 2):
					if free.get(Vector3i(roundi(x / STEP) + dx, roundi(y / STEP) + dy, roundi(f / STEP) + df), false):
						return true
		return false
	var spots := {
		"the lobby": Vector3(2.4, 11.0, 10.5), "the captain's cabin": Vector3(0.5, 11.0, 16.5), "the corridor": Vector3(0, 8.6, 17.0), "the mess": Vector3(-3.6, 9.2, 13.0),
		"the first cabin": Vector3(2.4, 8.6, 13.9), "the second": Vector3(2.4, 8.6, 16.3), "the third": Vector3(2.4, 8.6, 18.6), "the stairwell": Vector3(-1.4, 8.7, 18.0),
		"the engine room": Vector3(3.2, 3.4, 16.2), "the shaft with air in it": Vector3(-2.3, 9.0, 6.8), "the hold": Vector3(0.8, 4.0, 28.0),
	}
	var missed := PackedStringArray()
	for title: String in spots:
		var s: Vector3 = spots[title]
		if not reached.call(s.x, s.y, s.z):
			missed.append(title)
	check("you can get to every room and out again", missed.is_empty(), "%d places%s" % [i, "" if missed.is_empty() else ", not " + ", ".join(missed)])


# ---------------------------------------------------------------- the job

func engine() -> void:
	print("the generator")
	await put(aboard(-7.8, 7.6, 8.5))
	var up := await go(aboard(-4.4, 11.0, 8.2), 8.0, 0.7)
	await seconds(0.8)
	check("you can climb aboard from the water", up and player.mode == Player.Mode.WALK, Player.Mode.keys()[player.mode])
	check("and walk to the shed on the stern", await way([aboard(-4.4, 11, 4.6), aboard(0.6, 11, 4.9), aboard(2.25, 11, 3.9)]))
	var g := stern.get_node(^"Generator") as WreckThing
	await turn_to(g)
	check("the button tells you what to do", player.get(&"_target") == g and g.prompt(player).contains("Hold"))
	await hold_e(0.8)
	await seconds(1.0)
	check("one short pull is not enough", not wreck.running)
	await turn_to(g)
	await hold_e(2.8)
	check("hold it and she starts", wreck.running)
	await seconds(3.5)
	check("lamps come on along the cable as far as the first break", absf(wreck.power - wreck.ends[0]) < 0.001, "%.2f" % wreck.power)


func plug() -> void:
	print("the first break")
	check("into the lobby and down the stairs", await way([aboard(0.0, 11, 6.6), aboard(0, 11, 9.0), aboard(0, 9, 12.9)]))
	check("into the mess", await way([aboard(-0.2, 8.8, 13.5), aboard(-1.9, 8.9, 13.55)]))
	var p := wreck.get_node(^"Plug") as WreckPlug
	await turn_to(p)
	await tap(KEY_E)
	await ticks(4)
	check("the loose plug comes with you", player.carrying == p)
	check("back to the socket", await way([aboard(-0.2, 8.8, 13.6), aboard(-0.1, 9.0, 15.1)]))
	await turn_to(stern.get_node(^"Junction") as Node3D)
	await tap(KEY_E)
	await ticks(4)
	check("and in it goes", wreck.fixed[0] and player.carrying == null)
	await seconds(4.5)
	check("the light runs on to the second", absf(wreck.power - wreck.ends[1]) < 0.001, "%.2f" % wreck.power)


func switch() -> void:
	print("the second break")
	least_air = 100.0
	check("along the corridor and down to the engine room", await way([aboard(0, 8.6, 17.9), aboard(-1.5, 8.4, 18.0), aboard(-2.5, 6.6, 17.8), aboard(0.6, 5.6, 17.6), aboard(3.4, 3.2, 15.6)]))
	var s := stern.get_node(^"Breaker") as WreckThing
	await turn_to(s)
	await hold_e(0.7)
	await seconds(0.6)
	check("the switch springs back if you let go", not wreck.fixed[1] and s.how_far < 0.1)
	await turn_to(s)
	await hold_e(3.0)
	check("and stays down if you don't", wreck.fixed[1])
	check("that took less than half a breath", least_air > 50.0, "%.0f left" % least_air)


func fuse() -> void:
	print("the third break")
	check("through the bulkhead into the hold", await way([aboard(3.0, 2.5, 18.3), aboard(2.6, 2.4, 20.9), aboard(2.8, 2.6, 22.9)]))
	var found: WreckFuse = null
	for t in Loose.of(self).all():
		if t is WreckFuse:
			found = t
	check("the spare fuse lies in its box", found != null and found.global_position.distance_to(aboard(2.9, 1.36, 24.0)) < 0.4)
	await turn_to(found)
	await tap(KEY_E)
	await ticks(4)
	check("you can take it with you", player.carrying == found)
	check("to the empty holder", await way([aboard(3.4, 3.4, 26.3)]))
	await turn_to(stern.get_node(^"FuseBox") as Node3D)
	await tap(KEY_E)
	await ticks(4)
	check("and it fits", wreck.fixed[2] and player.carrying == null)
	check("with air to spare for a slow swimmer", least_air > 30.0, "%.0f left" % least_air)


func out_and_up() -> void:
	print("the way out")
	await seconds(3.0)
	check("the door of the bridge opens by itself", wreck.door_open)
	check("the hatch takes a while to slide", await go(aboard(0.8, 5.6, 27.4), 5.0))
	await seconds(3.0)
	check("then you go straight up through it", await go(aboard(0.5, 9.5, 27.4), 7.0, 0.7) and await up_for_air(), "%.0f air left" % least_air)
	check("nothing has hurt you", player.needs.health > 95.0, "%.0f" % player.needs.health)
	var fall := stern.get_node(^"Fall") as Node3D
	check("the way you came is shut", fall.transform.origin.distance_to(wreck.fallen.origin) < 0.05)


func bridge() -> void:
	print("the bridge")
	check("back on deck", await way([aboard(-3.0, 10.2, 23.0), aboard(-4.5, 11, 18.6)], 9.0) and player.mode == Player.Mode.WALK)
	check("round to the stairs", await way([aboard(-4.5, 11, 9.0), aboard(-4.3, 11, 4.4), aboard(0.0, 11, 4.2), aboard(4.35, 11, 4.0)], 9.0))
	check("up to the bridge", await way([aboard(4.35, 13, 8.6), aboard(1.6, 14, 10.6), aboard(1.6, 14, 13.6), aboard(-1.9, 14, 15.3)], 9.0))
	var c := stern.get_node(^"Chart") as WreckThing
	await turn_to(c)
	await tap(KEY_E)
	await ticks(4)
	var crew := Crew.of(self)
	check("the plans of a rudder and a sail are yours", crew.knows(&"tiller") and crew.knows(&"sail"))


func loot() -> void:
	print("things to find")
	var cloth := 0
	var count := 0
	for n in get_tree().get_nodes_in_group(&"wreck_things"):
		var t := n as WreckThing
		if t.kind == &"locker":
			count += 1
			cloth += int(t.goods.get(&"cloth", 0))
			for kind: StringName in t.goods:
				if not Catalogue.GOODS.has(kind):
					check("there is such a thing as " + kind, false)
	check("lockers and boxes, with cloth enough for a sail", count >= 12 and cloth >= int(Catalogue.RECIPES[&"sail"].cost[&"cloth"]), "%d of them, %d cloth" % [count, cloth])
	var light := stern.get_node(^"Torch") as WreckThing
	light.use(player)
	check("the head torch by the first dark doorway is yours", player.needs.has_torch and not light.usable(player))
	var one := stern.get_node(^"LootLocker5") as WreckThing
	var before := player.pockets.have(&"rope")
	one.use(player)
	check("you get what is in them, once", player.pockets.have(&"rope") == before + 2 and not one.usable(player))


func saving() -> void:
	print("saving")
	var d: Dictionary = JSON.parse_string(JSON.stringify(wreck.pack()))
	wreck.unpack({})
	check("an old save finds her dark", not wreck.running and wreck.power == 0.0 and not wreck.door_open)
	wreck.unpack(d)
	check("and a new one just as you left her", wreck.running and wreck.door_open and wreck.fixed == [true, true, true] and wreck.taken.has("LootLocker5"))
	wreck.unpack({"running": 3, "fixed": "no", "taken": [1, null]})
	check("a damaged one does no harm", not wreck.running and wreck.taken.is_empty())
