extends "res://workshop/tests/test_kit.gd"
## The five new places at sea: you can sail up to each of them, get onto it, climb it, swim into it and come away again, and there is
## nowhere on them that you get stuck.
## ./test.sh sites               all of it
## PART=light ./test.sh sites    only the parts whose names are in there

const AROUND := {&"light": 10.0, &"plane": 11.0, &"pump": 9.0, &"arch": 24.0, &"vanishing": 15.0} ## metres to look for places to get stuck in
const STEPS := {&"light": 2.4, &"plane": 1.1, &"pump": 1.3, &"arch": 4.6, &"vanishing": 4.4} ## and how close together

var sites: Sites


func _init() -> void:
	peaceful = true


func run() -> void:
	Weather.held = true
	Weather.hour = 11.0
	sites = Sites.of(world)
	var only := OS.get_environment("PART")
	for part: String in ["light", "plane", "pump", "arch", "vanishing", "bells", "stuck"]:
		if only == "" or only.contains(part):
			await call("_" + part)
			let_go()


# ---------------------------------------------------------------- helpers

func _put(at: Vector3, look: Vector3) -> void:
	let_go()
	player.velocity = Vector3.ZERO
	player.go_home(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.06))
	await ticks(14)
	look_at_spot(look)
	await ticks(3)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Holds W and looks where it is going. True if it gets there.
func _walk_to(to: Vector3, near := 0.45, most := 8.0, hop := false) -> bool:
	var left := most
	var n := 0
	while left > 0.0 and _flat(player.global_position, to) > near:
		look_at_spot(Vector3(to.x, player.camera.global_position.y, to.z))
		key(KEY_W, true)
		if hop and n % 40 == 20:
			await tap(KEY_SPACE)
		await ticks(2)
		n += 1
		left -= 2.0 / 60.0
	key(KEY_W, false)
	await ticks(4)
	return _flat(player.global_position, to) <= near + 0.15


## Round something, always as far from its middle as the point it ends at.
func _walk_round(middle: Vector3, to: Vector3) -> bool:
	var out := Vector2(to.x - middle.x, to.z - middle.z)
	var from := Vector2(player.global_position.x - middle.x, player.global_position.z - middle.z)
	var turn := from.angle_to(out)
	for i in 8:
		var at := from.rotated(turn * (i + 1) / 8.0).normalized() * out.length()
		if not await _walk_to(Vector3(middle.x + at.x, to.y, middle.z + at.y), 0.4, 3.0):
			return false
	return true


## The same under water, where you go the way you look.
func _swim_to(to: Vector3, near := 0.6, most := 9.0) -> bool:
	var left := most
	while left > 0.0 and player.camera.global_position.distance_to(to) > near:
		player.needs.air = 100.0
		look_at_spot(to)
		key(KEY_W, true)
		await ticks(2)
		left -= 2.0 / 60.0
	key(KEY_W, false)
	return player.camera.global_position.distance_to(to) <= near + 0.1


## Walks at the rungs until there is a floor to stand on.
func _climb(rungs: Node3D, most := 14.0) -> bool:
	var top: float = rungs.global_position.y + float(rungs.get("tall"))
	var left := most
	var was_on := false
	while left > 0.0 and not (player.mode == Player.Mode.WALK and player.is_on_floor() and player.global_position.y > top - 0.35):
		look_at_spot(player.camera.global_position - rungs.global_basis.z * Vector3(4, 0, 4) + Vector3.UP * 0.6)
		key(KEY_W, true)
		await ticks(2)
		was_on = was_on or rungs.call("climb_height", player.global_position) > 1.0
		left -= 2.0 / 60.0
		if OS.has_environment("TRACE") and roundi((most - left) * 60.0) % 30 == 0:
			print("    ", rungs.to_local(player.global_position), " mode ", player.mode, " floor ", player.is_on_floor(), " top ", top, " y ", player.global_position.y)
	key(KEY_W, false)
	await ticks(4)
	return was_on and player.global_position.y > top - 0.4


## The raft goes at the place with some speed until it touches, and the player walks off its edge.
func _come_alongside(id: StringName, to: Vector3, from: Vector3) -> void:
	await raft(3, 3)
	var way := Vector2(to.x - from.x, to.z - from.z).normalized()
	ship.put_at(Vector2(from.x, from.z), atan2(-way.x, -way.y))
	await ticks(3)
	await put_on_deck(Vector3(0, 0.3, 0))
	var still := 0
	var last := ship.global_position
	for i in 700:
		ship.velocity = way * 1.6
		await ticks(1)
		still = still + 1 if ship.global_position.distance_to(last) < 0.004 else 0
		last = ship.global_position
		if still > 20 or _flat(ship.global_position, to) < 2.4:
			break
	ship.velocity = Vector2.ZERO
	var gap := _flat(ship.global_position, to)
	check("%s: the raft comes right up to it" % id, gap < 5.0, "%.1f m from its middle" % gap)
	key(KEY_SHIFT, true)
	var there := false
	for i in 240:
		look_at_spot(Vector3(to.x, player.camera.global_position.y, to.z))
		key(KEY_W, true)
		if player.ship and not ship.deck.covers(on_deck() + ship.global_basis.inverse() * Vector3(way.x, 0, way.y) * 0.35) and player.is_on_floor():
			key(KEY_SPACE, true)
		else:
			key(KEY_SPACE, false)
		await ticks(1)
		if player.ship == null and player.is_on_floor() and player.mode == Player.Mode.WALK:
			there = true
			break
	let_go()
	await ticks(6)
	check("%s: and you can jump across from its deck" % id, there, "%s mode %s" % [player.global_position, player.mode])


# ---------------------------------------------------------------- one after the other

func _light() -> void:
	var pier := sites.spot(&"light", "Pier")
	var ladder := sites.mark(&"light", "Ladder1Rungs")
	var out := Vector3(ladder.global_basis.z.x, 0, ladder.global_basis.z.z).normalized()
	await _come_alongside(&"light", pier.origin, pier.origin + out * 13.0)
	await _put(ladder.global_position + out * 1.3, ladder.global_position)
	check("light: up the ladder to the gallery", await _climb(ladder), str(player.global_position))
	var lens := sites.spot(&"light", "Lens").origin
	var door := sites.spot(&"light", "Door")
	var front := door.origin + Vector3(door.basis.z.x, 0, door.basis.z.z).normalized() * 1.1
	check("light: round the gallery to the door", await _walk_round(lens, front), "%.1f m" % _flat(player.global_position, front))
	check("light: and in", await _walk_to(door.origin - Vector3(door.basis.z.x, 0, door.basis.z.z) * 0.5, 0.35, 4.0), str(player.global_position - lens))
	var crank := sites.mark(&"light", "CrankUse") as Node3D
	if crank == null:
		crank = sites.mark(&"light", "Crank")
	look_at_spot(crank.global_position)
	Weather.hour = 21.0
	key(KEY_E, true)
	for i in 60:
		look_at_spot(crank.global_position)
		await ticks(5)
	key(KEY_E, false)
	check("light: the crank winds up the lamp", sites.lamp_burns())
	Weather.hour = 11.0
	# down again: over the edge and into the water
	await _put(sites.spot(&"light", "Gallery").origin, ladder.global_position)
	# the keeper's house, under water
	var way_in := sites.spot(&"light", "House").origin
	await _put(way_in, sites.spot(&"light", "Chest").origin)
	check("light: you can be in the keeper's house", player.mode == Player.Mode.SWIM, str(player.global_position))
	check("light: and swim to the chest", await _swim_to(sites.spot(&"light", "Chest").origin + Vector3.UP * 0.7, 1.1))


func _plane() -> void:
	var at := func(called: String) -> Vector3: return sites.spot(&"plane", called).origin
	await _put(at.call("DoorOut"), at.call("DoorIn"))
	check("plane: through the door", await _swim_to(at.call("DoorIn")), str(player.global_position - at.call("DoorIn")))
	for called: String in ["Aisle1", "Aisle2"]:
		check("plane: down the cabin, %s" % called, await _swim_to(at.call(called)), str(player.camera.global_position - at.call(called)))
	check("plane: into the nose", await _swim_to(at.call("Nose"), 1.1), str(player.camera.global_position - at.call("Nose")))
	var window := sites.spot(&"plane", "Window")
	await _swim_to(window.origin, 0.4, 4.0)
	check("plane: out by the front window", await _swim_to(window.origin + window.basis.z.normalized() * 2.2, 0.7), str(player.camera.global_position - window.origin))
	await _put(at.call("Aisle1"), at.call("DoorIn"))
	check("plane: back up the cabin", await _swim_to(at.call("DoorIn"), 0.8))
	check("plane: and out", await _swim_to(at.call("DoorOut"), 0.9))


func _pump() -> void:
	var landing := sites.spot(&"pump", "Landing")
	var out := Vector3(landing.basis.z.x, 0, landing.basis.z.z).normalized()
	await _come_alongside(&"pump", landing.origin, landing.origin + out * 12.0)
	var ladder := sites.mark(&"pump", "Ladder1Rungs")
	await _put(ladder.global_position + ladder.global_basis.z * 0.9, ladder.global_position)
	check("pump: up the ladder to the deck", await _climb(ladder), str(player.global_position))
	var work := sites.spot(&"pump", "PumpWork").origin
	await _walk_to(work + sites.spot(&"pump", "PumpWork").basis.z * 1.3, 0.4, 6.0) # round the pump itself
	check("pump: across the deck", await _walk_to(work, 0.6, 5.0), str(player.global_position - work))
	# from the water
	await _put(landing.origin + out * 3.0 - Vector3.UP * 2.0, landing.origin)
	look_at_spot(landing.origin + Vector3.UP * 1.2)
	key(KEY_W, true)
	key(KEY_SPACE, true)
	var up := false
	for i in 240:
		await ticks(1)
		look_at_spot(Vector3(landing.origin.x, player.camera.global_position.y, landing.origin.z))
		if i % 30 == 15:
			key(KEY_SPACE, false)
		elif i % 30 == 20:
			key(KEY_SPACE, true)
		if player.mode == Player.Mode.WALK and player.is_on_floor():
			up = true
			break
	let_go()
	check("pump: out of the water onto the landing", up, str(player.global_position))


func _arch() -> void:
	var arch := sites.place(&"arch")
	await raft(3, 5)
	var from := arch.to_global(Vector3(0, 0, 30))
	var to := arch.to_global(Vector3(0, 0, -30))
	var way := Vector2(to.x - from.x, to.z - from.z).normalized()
	ship.put_at(Vector2(from.x, from.z), atan2(-way.x, -way.y))
	await ticks(3)
	await put_on_deck(Vector3(0, 0.3, 0))
	var most := 0.0
	for i in 1900:
		ship.velocity = way * 2.4
		await ticks(1)
		most = maxf(most, absf(arch.to_local(ship.global_position).x))
		if arch.to_local(ship.global_position).z < -26.0:
			break
	check("arch: a raft of three by five sails right through", arch.to_local(ship.global_position).z < -20.0, "%s, %.1f m to the side at most" % [arch.to_local(ship.global_position), most])
	check("arch: with you on it", player.ship == ship)
	# the ledge with something on it
	var ledge := sites.spot(&"arch", "Ledge")
	await _put(ledge.origin, sites.spot(&"arch", "Chest").origin)
	check("arch: you can stand on the ledge", player.is_on_floor() and player.mode == Player.Mode.WALK, str(player.global_position - ledge.origin))


func _vanishing() -> void:
	var tide := sites.mark(&"vanishing", "Tide")
	if tide == null:
		tide = sites.place(&"vanishing").find_child("Tide", true, false)
	Weather.hour = 11.0
	await seconds(1.0)
	var top := sites.spot(&"vanishing", "Top").origin
	check("vanishing: bare at eleven", top.y > 0.25, "%.2f m above the water" % top.y)
	await _put(top, top + Vector3(4, 1, 0))
	check("vanishing: you can stand on it", player.is_on_floor() and player.mode == Player.Mode.WALK)
	check("vanishing: and walk to its edge", await _walk_to(sites.spot(&"vanishing", "Edge").origin, 0.6, 9.0), str(player.global_position))
	# out of the water onto the sand
	var edge := sites.spot(&"vanishing", "Edge").origin
	var out := (edge - top) * Vector3(1, 0, 1)
	await _put(top + out.normalized() * 17.0 - Vector3.UP * (top.y + 1.2), top)
	key(KEY_W, true)
	for i in 700:
		look_at_spot(Vector3(top.x, player.camera.global_position.y, top.z))
		await ticks(1)
		if player.mode == Player.Mode.WALK and player.is_on_floor() and _flat(player.global_position, top) < 6.0:
			break
	let_go()
	check("vanishing: you can wade ashore", player.mode == Player.Mode.WALK and _flat(player.global_position, top) < 6.5, "%.1f m" % _flat(player.global_position, top))
	# the tide comes with you on it
	await _put(top, top + Vector3(4, 1, 0))
	for h in 24:
		Weather.hour = 11.0 + h * 0.25
		await ticks(20)
	var under := sites.spot(&"vanishing", "Top").origin
	check("vanishing: under water at five", under.y < -0.5, "%.2f m" % under.y)
	check("vanishing: and you stand in it or float", player.global_position.y > under.y - 0.2, str(player.global_position))
	Weather.hour = 11.0


func _bells() -> void:
	var before := Vector3(0, 0, -150)
	for i in 5:
		var b := BellBuoy.number_of(world, i + 1)
		check("bell %d stands" % (i + 1), b != null and b.global_position.distance_to(before) < 110.0, "%.0f m from the one before" % (b.global_position.distance_to(before) if b else 0.0))
		if b:
			before = b.global_position
	var town := TownPlace.of(world)
	if town:
		check("and the last is near the way in", _flat(before, town.spot(&"Berth").origin) < 60.0, "%.0f m" % _flat(before, town.spot(&"Berth").origin))


# ---------------------------------------------------------------- nowhere to get stuck

func _stuck() -> void:
	var space := world.get_world_3d().direct_space_state
	for id: StringName in AROUND:
		var middle: Vector2 = Places.ALL[id].at
		var around: float = AROUND[id]
		var n := 0
		var bad: Array[String] = []
		var step: float = STEPS[id]
		var x := -around
		while x <= around:
			var z := -around
			while z <= around:
				var before := 99.0
				for from: float in [24.0, 4.2, -1.0]: # the top, the landing, and whatever is under water
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(middle.x + x, from, middle.y + z), Vector3(middle.x + x, -10.6, middle.y + z), 1))
					if hit.is_empty() or hit.normal.y < 0.72 or absf(before - (hit.position as Vector3).y) < 0.1:
						continue
					before = (hit.position as Vector3).y
					var body := CapsuleShape3D.new()
					body.radius = 0.28
					body.height = 1.6
					var q := PhysicsShapeQueryParameters3D.new()
					q.shape = body
					q.transform = Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * 0.98)
					q.collision_mask = 1
					if not space.intersect_shape(q, 1).is_empty():
						continue
					n += 1
					if not await _can_leave(hit.position):
						bad.append(str((hit.position as Vector3) - Vector3(middle.x, 0, middle.y)))
				z += step
			x += step
		check("%s: %d spots and none to get stuck in" % [id, n], bad.is_empty() and n > 5, ", ".join(bad.slice(0, 6)))


func _can_leave(at: Vector3) -> bool:
	let_go()
	player.velocity = Vector3.ZERO
	player.go_home(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.06))
	player.needs.air = 100.0
	await ticks(5)
	for i in 4:
		var from := player.global_position
		player.yaw = i * PI * 0.5 + 0.3
		player.pitch = 0.25
		key(KEY_W, true)
		await ticks(14)
		key(KEY_SPACE, true)
		await ticks(4)
		key(KEY_SPACE, false)
		await ticks(12)
		key(KEY_W, false)
		if player.global_position.distance_to(from) > 0.45:
			return true
	return false
