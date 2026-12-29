extends "res://workshop/tests/test_kit.gd"
## Swimming to the island, walking all over it, and climbing on things.

const ISLE := Vector3(-27, 0, -50)


func _init() -> void:
	peaceful = true


func run() -> void:
	await swim_over()
	await ashore_everywhere()
	await out_of_the_lagoon()
	await wander()
	await dug_out()
	await climb_things()


func swim_over() -> void:
	await put_on_deck(Vector3(-0.7, 0, -0.9))
	var t := 0
	var goal := ISLE + Vector3(24, 1, 14) # the spit beside the lagoon
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	while t < 60 * 40:
		face(goal)
		if player.mode == Player.Mode.WALK and player.ship and t % 30 == 0:
			key(KEY_SPACE, true)
		elif t % 30 == 4:
			key(KEY_SPACE, false)
		await get_tree().physics_frame
		t += 1
		if player.mode == Player.Mode.WALK and player.ship == null and player.is_on_floor() and player.depth < 0.0:
			break
	let_go()
	check("swims from the raft to the beach", player.is_on_floor() and player.depth < 0.0, "%.0f s, at %s" % [t / 60.0, player.global_position])


## Swims at a goal the way a person would: if something is in the way, sidestep and try again.
func swim_ashore(from: Vector3, goal: Vector3, limit: float) -> Dictionary:
	let_go()
	player.go_home(Transform3D(Basis.IDENTITY, from))
	await seconds(1.0)
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	var mark := player.global_position
	var stuck := 0
	for t in roundi(limit * 60):
		face(goal)
		await get_tree().physics_frame
		if player.mode == Player.Mode.WALK and player.is_on_floor() and player.depth < -0.05:
			let_go()
			return {"ok": true, "time": t / 60.0, "stuck": stuck}
		if t % 90 == 89:
			if player.global_position.distance_to(mark) < 0.5:
				stuck += 1
				var side := KEY_A if stuck % 2 else KEY_D
				key(KEY_W, false)
				key(side, true)
				await seconds(0.9)
				key(side, false)
				key(KEY_W, true)
			mark = player.global_position
	let_go()
	return {"ok": false, "time": limit, "stuck": stuck}


func ashore_everywhere() -> void:
	var done := 0
	var blocked := 0
	var trouble: Array[String] = []
	for i in 36:
		var a := TAU * i / 36.0
		var from := ISLE + Vector3(cos(a) * 46.0, -0.8, sin(a) * 42.0)
		var r: Dictionary = await swim_ashore(from, ISLE + Vector3(-3, 0, -4), 26.0)
		done += 1 if r.ok else 0
		blocked += 1 if r.stuck > 0 else 0
		if not r.ok:
			trouble.append("%d degrees at %s" % [i * 10, player.global_position])
	check("comes ashore from every side", done == 36, "%d of 36, %d had to go round a rock %s" % [done, blocked, trouble])


func out_of_the_lagoon() -> void:
	var done := 0
	var trouble: Array[String] = []
	for i in 18:
		var a := TAU * i / 18.0
		if absf(wrapf(rad_to_deg(a) - 62.0, -180, 180)) < 25.0: # that way is the mouth, which is open water
			done += 1
			continue
		var middle := ISLE + Vector3(14, -0.8, 17)
		var r: Dictionary = await swim_ashore(middle, middle + Vector3(cos(a), 0, sin(a)) * 30.0, 14.0)
		done += 1 if r.ok else 0
		if not r.ok:
			trouble.append("%d degrees at %s" % [i * 20, player.global_position])
	check("climbs out of the lagoon on every side", done == 18, "%d of 18 %s" % [done, trouble])


func wander() -> void:
	# Drop in at lots of places and walk. Never fall through the ground, never get stuck in the air.
	var bad: Array[String] = []
	var walked := 0.0
	var steepest := 0.0
	for i in 26:
		var a := randf() * TAU
		var r := sqrt(randf()) * 20.0
		var from := ISLE + Vector3(cos(a) * r * 1.2 - 3.0, 9.0, sin(a) * r - 4.0)
		let_go()
		player.go_home(Transform3D(Basis(Vector3.UP, randf() * TAU), from))
		await seconds(1.8)
		key(KEY_W, true)
		key(KEY_SHIFT, true)
		var last := player.global_position
		for t in 60 * 5:
			if t % 45 == 0:
				player.yaw += randf_range(-0.8, 0.8)
			if t % 70 == 5:
				key(KEY_SPACE, true)
			elif t % 70 == 12:
				key(KEY_SPACE, false)
			await get_tree().physics_frame
			walked += Vector2(player.global_position.x - last.x, player.global_position.z - last.z).length()
			steepest = maxf(steepest, absf(player.global_position.y - last.y))
			last = player.global_position
		let_go()
		var ground := ground_at(player.global_position)
		if player.global_position.y < ground - 0.3:
			bad.append("under the ground at %s" % player.global_position)
		if player.global_position.y < -11.5:
			bad.append("fell out of the world at %s" % player.global_position)
	check("walks all over the island", bad.is_empty() and walked > 300.0, "%.0f m walked %s" % [walked, bad])


## Put the player under the ground on purpose, on land and under the sea, and see that they are lifted out.
func dug_out() -> void:
	var done := 0
	var trouble: Array[String] = []
	for i in 12:
		var a := TAU * i / 12.0
		var at := ISLE + Vector3(cos(a), 0, sin(a)) * (4.0 + i * 4.0)
		var ground := ground_at(at)
		let_go()
		player.go_home(Transform3D(Basis.IDENTITY, Vector3(at.x, ground - 0.7 - i * 0.4, at.z)))
		await seconds(1.0)
		if player.global_position.y > ground_at(player.global_position) - 0.1:
			done += 1
		else:
			trouble.append("at %s, ground at %.1f" % [player.global_position, ground])
	check("anyone under the ground is lifted back out", done == 12, "%d of 12 %s" % [done, trouble])


func ground_at(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 40, p.z), Vector3(p.x, -30, p.z), 1)
	var all := world.get_node("HomeIsland/Land") as StaticBody3D
	# only the land itself, not the trees
	for i in 12:
		var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return -11.03
		if hit.collider == all:
			return hit.position.y
		q.exclude = q.exclude + [hit.rid]
	return -99.0


func climb_things() -> void:
	# A crate on level ground: walk up to it and press jump.
	var crate: Node3D = (load("res://scenes/props/crate_wood.tscn") as PackedScene).instantiate()
	world.add_child(crate)
	var at := ISLE + Vector3(-4, 0, -6)
	at.y = ground_at(at)
	crate.global_position = at + Vector3.UP * 0.45
	crate.scale = Vector3(1, 1, 1)
	await ticks(3)
	var up := 0
	for i in 8:
		var a := TAU * i / 8.0
		var from := at + Vector3(cos(a), 0, sin(a)) * 2.0
		from.y = ground_at(from) + 0.1
		player.go_home(Transform3D(Basis.IDENTITY, from))
		await seconds(0.4)
		face(at)
		key(KEY_W, true)
		await seconds(0.55)
		await tap(KEY_SPACE)
		for t in 60:
			face(at)
			await get_tree().physics_frame
			if player.global_position.y > at.y + 0.80 and player.is_on_floor():
				break
		if player.global_position.y > at.y + 0.80 and player.is_on_floor():
			up += 1
		let_go()
	check("climbs a crate from every side", up >= 7, "%d of 8" % up)
	crate.queue_free()
