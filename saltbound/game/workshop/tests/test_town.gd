extends "res://workshop/tests/test_kit.gd"
## Container Town: coming alongside and tying up, walking to every marked spot, the goods lift, the doors, casting off,
## a second one of you in the same places, the rocks, and saving and loading at the berth.

const PAD := 1 ## the second player's controller

var town: TownPlace
var mooring: Mooring


func _init() -> void:
	peaceful = true


func run() -> void:
	town = TownPlace.of(player)
	check("the town is there", town != null)
	if town == null:
		return
	mooring = Mooring.of(player)
	await _spots_are_there()
	await _tie_up()
	if not OS.has_environment("QUICK"):
		await _walk_everywhere()
	await _ride_the_lift()
	await _cast_off()
	await _two_of_you()
	await _keep_clear_of_the_rocks()
	await _save_and_load()


# ---------------------------------------------------------------- helpers

## Puts the raft's mast at a point in the town's own frame, pointing this many degrees from its bow.
func raft_to(at: Vector3, turn: float, loose := true) -> void:
	var there := town.to_global(at)
	ship.put_at(Vector2(there.x, there.z), town.global_rotation.y + deg_to_rad(turn))
	var anchor := ship.get_node(^"Anchor") as Anchor
	if loose:
		anchor.stow()
		ship.set_free()
	await put_on_deck(Vector3(-0.75, 0.1, 0.75))


func level(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func stand_at(local: Vector3) -> void:
	player.go_home(Transform3D(Basis.IDENTITY, town.to_global(local) + Vector3.UP * 0.05))


## Walks there with the W key. Says how far off it ended up.
func walk_to(spot: Vector3, within := 0.45, most := 12.0) -> float:
	var clock := 0.0
	var stuck := 0.0
	var before := player.global_position
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	while clock < most:
		var off := spot - player.global_position
		var far := Vector2(off.x, off.z).length()
		if far < within and absf(off.y) < 0.8:
			break
		face(spot)
		await ticks(2)
		clock += 2.0 / 60.0
		stuck = stuck + 2.0 / 60.0 if player.global_position.distance_to(before) < 0.02 else 0.0
		before = player.global_position
		if stuck > 1.2:
			break
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	var left := spot - player.global_position
	return Vector2(left.x, left.z).length() + maxf(absf(left.y) - 0.5, 0.0)


## Follows the marked ways to a spot. Empty if it got there, or else what went wrong.
func go(to: Vector3, within := 0.6) -> String:
	var way := town.path(player.global_position, to)
	for i in way.size():
		var last := i == way.size() - 1
		var off := await walk_to(way[i], within if last else 0.45)
		if off > (within if last else 0.45) + 0.35:
			var at := town.to_local(player.global_position)
			var want := town.to_local(way[i])
			return "stopped at %.1f %.1f %.1f on the way to %.1f %.1f %.1f" % [at.x, at.y, at.z, want.x, want.y, want.z]
	return ""


# ---------------------------------------------------------------- the parts

func _spots_are_there() -> void:
	var missing: PackedStringArray = []
	var names: PackedStringArray = ["Nan", "Nan_night", "Tug", "Tug_night", "Pip", "Pip_night", "Marrow", "Cutter", "Board", "Berth", "OwnBerth", "TowIn", "DropOff", "Watch_1", "Watch_2"]
	for i in 18:
		names.append("Crowd_%02d" % (i + 1))
	for i in 3:
		names.append("Locker_%d" % (i + 1))
		names.append("Hide_%d" % (i + 1))
	for i in 6:
		names.append("Thief_%d" % (i + 1))
	for title in names:
		if not town.has_spot(title):
			missing.append(title)
	check("every marked spot is there", missing.is_empty(), ", ".join(missing))


func _tie_up() -> void:
	await raft_to(Vector3(-54, 0, 36), -90.0)
	await seconds(2.0)
	check("the rope lies ready on the raft", mooring.cleat.visible)
	await put_on_deck(ship.to_local(mooring.cleat.global_position) + ship.global_basis.inverse() * (town.global_basis.z * 1.1) + Vector3.UP * 0.2)
	await seconds(0.3)
	look_at_spot(mooring.cleat.global_position + Vector3.UP * 0.15)
	await seconds(0.3)
	key(KEY_E, true)
	await seconds(1.4)
	key(KEY_E, false)
	check("holding the button throws the ropes", mooring.is_tied())
	await seconds(14.0)
	check("and the raft is made fast", mooring.state == Mooring.State.TIED)
	var side := town.to_local(ship.to_global(Vector3(ship.deck.middle.x, 0, ship.deck.middle.y))).z - ship.deck.half.x
	check("its side lies along the quay", absf(side - 29.25) < 0.45, "%.2f" % side)
	await seconds(6.0)
	check("and stays there with nobody hauling an anchor", mooring.is_tied() and ship.speed() < 0.2)


func _walk_everywhere() -> void:
	await put_on_deck(Vector3(-0.75, 0.1, 0.75))
	await seconds(0.3)
	var off := await go(town.to_global(Vector3(-54, 0.9, 24)))
	check("you can step ashore from the raft", off == "", off)
	var known := Town.of(player)
	var not_there: PackedStringArray = []
	for what: StringName in Town._all_that_grows():
		var n := town.node_of(what)
		if n == null or n.visible:
			not_there.append(what)
			continue
		known.grow(what)
		if not n.visible or not (town.grows as TownGrows).fresh.has(what):
			not_there.append(what)
	check("everything a job can bring is there, and shows once it is earned", not_there.is_empty(), ", ".join(not_there))
	Weather.hour = 21.0 # the hold is open and everything can be reached
	Town.of(player).trust = 2
	await seconds(3.0)
	for title: String in ["Board", "Nan", "DropOff", "Locker_2", "Hide_1", "Thief_6", "Cutter", "Tug", "Pip", "Pip_night", "Marrow", "Crowd_06", "Crowd_10", "Crowd_16", "Watch_2", "Crowd_14"]:
		var spot := town.spot(title)
		var stand := spot.origin - spot.basis.z * (1.5 if title in ["Board", "Nan", "Tug", "Cutter", "Marrow", "Locker_2"] else 0.0)
		var wrong := await go(stand, 0.8)
		check("you can walk to %s" % title, wrong == "", wrong)
		if wrong != "":
			stand_at(town.to_local(stand))
			await seconds(0.4)
	# two places that weren't there before, with everything that has grown in the way
	stand_at(Vector3(1.0, 0.95, 19.4))
	await seconds(0.4)
	off = "%.2f" % await walk_to(town.to_global(Vector3(3.7, 0.9, 20.4)), 0.3)
	var far := await walk_to(town.to_global(Vector3(3.7, 0.9, 23.2)), 0.5)
	check("you can step into the boat that is a cafe", far < 0.8 and town.to_local(player.global_position).y > 0.7, "%.2f" % far)
	stand_at(Vector3(-6.0, 0.95, 23.4))
	await seconds(0.4)
	far = await walk_to(town.to_global(Vector3(-6.2, 0.9, 27.4)), 0.4)
	check("and through the jaw on to the jetty", far < 0.7, "%.2f" % far)
	check("what is new has gone up in front of somebody", (town.grows as TownGrows).fresh.size() < 12, str((town.grows as TownGrows).fresh))


func _ride_the_lift() -> void:
	var lift := town.get_node(^"Lift") as TownLift
	stand_at(Vector3(-76, 0.95, 21.6))
	await seconds(0.3)
	await walk_to(lift.global_position, 0.5)
	await seconds(0.5)
	look_at_spot((lift.get_node(^"LeverUp") as Node3D).global_position)
	await seconds(0.2)
	await tap(KEY_E)
	await seconds(9.0)
	check("the lift takes you to the deck", lift.stop == 1 and absf(player.global_position.y - 8.7) < 0.2, "%.2f" % player.global_position.y)
	Town.of(player).trust = 0
	await seconds(0.8)
	await tap(KEY_E)
	await seconds(1.0)
	check("strangers don't get to the bridge", lift.stop == 1 and not lift.is_moving())
	Town.of(player).trust = Town.TO_THE_BRIDGE
	await seconds(1.0)
	await tap(KEY_E)
	await seconds(12.0)
	check("and up to the bridge", lift.stop == 2 and absf(player.global_position.y - 24.3) < 0.2, "%.2f" % player.global_position.y)
	var off := await go(town.spot("Marrow").origin - town.spot("Marrow").basis.z * 1.5, 0.8)
	check("where the harbour office is a few steps away", off == "", off)


func _cast_off() -> void:
	var post := town.get_node(^"Mooring/Bollard3") as Node3D
	await put_on_deck(Vector3(-0.75, 0.1, 0.75))
	await seconds(0.5)
	await put_on_deck(ship.to_local(mooring.cleat.global_position) + ship.global_basis.inverse() * (town.global_basis.z * 1.1) + Vector3.UP * 0.2)
	await seconds(0.4)
	look_at_spot(mooring.cleat.global_position + Vector3.UP * 0.15)
	await seconds(0.3)
	key(KEY_E, true)
	await seconds(1.4)
	key(KEY_E, false)
	check("holding the button again casts off", not mooring.is_tied())
	await seconds(3.0)
	check("and the raft floats free", not ship.anchored)
	check("the bollards are there too", post != null)


func press(b: JoyButton, held := 0.05) -> void:
	button(b, true, PAD)
	await seconds(held)
	button(b, false, PAD)
	await ticks(3)


## Both walk the same way at once, the first with the keys and the second with a stick. Empty if both got there.
func go_together(two: Player, to: Vector3) -> String:
	var way := town.path(player.global_position, to)
	var next: Array[int] = [0, 0]
	var both: Array[Player] = [player, two]
	var clock := 0.0
	key(KEY_W, true)
	stick(JOY_AXIS_LEFT_Y, -1.0, PAD)
	while clock < 45.0 and next.min() < way.size():
		for i in 2:
			if next[i] >= way.size():
				continue
			var off := way[next[i]] - both[i].global_position
			both[i].yaw = atan2(-off.x, -off.z)
			if Vector2(off.x, off.z).length() < (0.5 if next[i] < way.size() - 1 else 1.2) and absf(off.y) < 0.9:
				next[i] += 1
				if next[i] == way.size():
					if i == 0:
						key(KEY_W, false)
					else:
						stick(JOY_AXIS_LEFT_Y, 0.0, PAD)
		await ticks(2)
		clock += 2.0 / 60.0
	key(KEY_W, false)
	stick(JOY_AXIS_LEFT_Y, 0.0, PAD)
	if next.min() >= way.size():
		return ""
	var late := next.find(next.min())
	var at := town.to_local(both[late].global_position)
	return "number %d stopped at %.1f %.1f %.1f" % [late + 1, at.x, at.y, at.z]


func _two_of_you() -> void:
	stand_at(Vector3(-30, 0.95, 20.4))
	await seconds(0.3)
	await press(JOY_BUTTON_START)
	await seconds(0.5)
	check("a second one of you joins in the town", world.players.size() == 2)
	if world.players.size() < 2:
		return
	var two: Player = world.players[1]
	two.needs.process_mode = Node.PROCESS_MODE_DISABLED
	two.go_home(Transform3D(Basis.IDENTITY, town.to_global(Vector3(-30.9, 0.95, 20.4))))
	await seconds(0.5)
	var wrong := await go_together(two, town.spot("Crowd_14").origin)
	check("you can take the stairs to the deck together", wrong == "", wrong)
	var lift := town.get_node(^"Lift") as TownLift
	lift.go_to(0)
	for i in 40:
		await seconds(1.0)
		if not lift.is_moving():
			break
	stand_at(town.to_local(lift.global_position) + Vector3(-0.6, 0.1, 0.4))
	two.go_home(Transform3D(Basis.IDENTITY, lift.global_position + town.global_basis * Vector3(0.6, 0.1, 0.4)))
	await seconds(0.5)
	var lever := (lift.get_node(^"LeverUp") as Node3D).global_position - two.camera.global_position
	two.yaw = atan2(-lever.x, -lever.z)
	two.pitch = atan2(lever.y, Vector2(lever.x, lever.z).length())
	await seconds(0.3)
	await press(JOY_BUTTON_X)
	await seconds(9.0)
	check("the second one can work the lift, and it takes both", absf(player.global_position.y - 8.7) < 0.2 and absf(two.global_position.y - 8.7) < 0.2, "%.2f %.2f" % [player.global_position.y, two.global_position.y])
	await raft_to(Vector3(-54, 0, 36), -90.0)
	await seconds(1.5)
	two.go_home(Transform3D(ship.global_basis, mooring.cleat.global_position + town.global_basis.z * 1.1 + Vector3.UP * 0.2))
	await seconds(0.6)
	var cleat := mooring.cleat.global_position + Vector3.UP * 0.15 - two.camera.global_position
	two.yaw = atan2(-cleat.x, -cleat.z) - (ship.global_rotation.y if two.ship else 0.0)
	two.pitch = atan2(cleat.y, Vector2(cleat.x, cleat.z).length())
	await seconds(0.3)
	await press(JOY_BUTTON_X, 1.4)
	check("and tie up the raft", mooring.is_tied())
	mooring.let_go()
	world.go_out()
	await seconds(0.5)


func _keep_clear_of_the_rocks() -> void:
	await raft_to(Vector3(56, 0, 58), 90.0)
	await seconds(1.0)
	var rock := town.to_global(Vector3(43, 0, 58))
	var nearest := INF
	for i in 240: # a hard push straight at it, for eight seconds
		var way := Vector2(rock.x - ship.global_position.x, rock.z - ship.global_position.z)
		if i < 60:
			ship.velocity = way.normalized() * 2.4
		nearest = minf(nearest, way.length())
		await ticks(2)
	check("a rock on the reef stops the raft", nearest > 3.4, "%.2f" % nearest)


func _save_and_load() -> void:
	await raft_to(Vector3(-54, 0, 36), 0.0)
	await seconds(1.0)
	mooring.tie_up(0)
	await seconds(12.0)
	check("tied up again, bow in", mooring.state == Mooring.State.TIED)
	var before := ship.global_position
	var kept := mooring.pack()
	var anchor := ship.get_node(^"Anchor") as Anchor
	var kept_anchor := anchor.pack()
	await raft_to(Vector3(-40, 0, 80), 30.0)
	mooring.let_go()
	await seconds(1.0)
	anchor.unpack(kept_anchor)
	mooring.unpack(kept)
	await seconds(1.0)
	check("after loading it lies at the berth", mooring.state == Mooring.State.TIED and level(ship.global_position - before) < 0.6, "%.2f" % level(ship.global_position - before))
