extends "res://workshop/tests/test_kit.gd"
## What tests about jobs have in common: walking about in the real town, talking to the people who live there, and picking things up
## with real keys. The others extend this one.

var jobs: Jobs
var town: Town


func find_them() -> void:
	jobs = Jobs.of(world)
	town = Town.of(world)


## Puts the player's feet here, looking at a point.
func stand(at: Vector3, look: Vector3) -> void:
	player.go_home(Transform3D(Basis.IDENTITY, at))
	await ticks(20)
	look_at_spot(look)
	await ticks(6)


## In front of a spot in the town, so far off, looking at it.
func stand_before(called: StringName, off: float, high := 1.5) -> void:
	var t := jobs.spot(called)
	await stand(t * Vector3(0, 0.1, -off), t.origin + Vector3.UP * high)


## Ties the raft up, near enough, where the dock ends in front of a spot. Gives back how far that is.
func raft_by(called: StringName) -> float:
	var t := jobs.spot(called)
	var out := 0.0
	while out < 25.0:
		out += 0.25
		var from := t * Vector3(0, 1.5, -out)
		var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.9, 1 | 16)
		if world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			break
	var at := t * Vector3(0, 0, -out - 1.75)
	ship.put_at(Vector2(at.x, at.z), t.basis.get_euler().y)
	await ticks(5)
	return out


## Walks straight to a point with the W key, for so many ticks at the most, until "there" says so.
func walk_to(at: Vector3, most: int, there: Callable, hops: Array[int] = []) -> void:
	look_at_spot(at)
	key(KEY_W, true)
	for i in most:
		await ticks(1)
		for h in hops:
			if i == h:
				key(KEY_SPACE, true)
			elif i == h + 6:
				key(KEY_SPACE, false)
		if there.call():
			break
	let_go()


## Looks at something until the prompt has these words in it, and presses the button. A wave can take it out from under your eyes.
func use_it(thing: Node3D, words: String, up := 0.0) -> bool:
	for i in 90:
		look_at_spot(thing.global_position + Vector3.UP * up)
		await ticks(1)
		if i > 4 and player.hud.use_label.visible and player.hud.use_label.text.contains(words):
			key(KEY_E, true)
			for k in 6:
				if is_instance_valid(thing):
					look_at_spot(thing.global_position + Vector3.UP * up)
				await ticks(1)
			key(KEY_E, false)
			await ticks(8)
			return true
	return false


## Turns somebody's eyes to a point. For the one who sits at the keys there is look_at_spot().
func look_with(p: Player, at: Vector3) -> void:
	var way := at - p.camera.global_position
	p.yaw = atan2(-way.x, -way.z) - (p.ship.global_rotation.y if p.ship else 0.0)
	p.pitch = atan2(way.y, Vector2(way.x, way.z).length())


## Walks up to one of the people of the town and talks to them with real keys: E, Space until they have had their say, then down to
## the line that begins like this, and Space. Gives back whether that line was there.
func talk_to(who: StringName, says: String) -> bool:
	var folk := Residents.of(world)
	var them := folk.resident(who)
	for i in 40: # the town may still be filling up
		if them.is_here():
			break
		await ticks(5)
	var ahead := -them.global_basis.z
	var off := {&"pip": [80.0, 1.7], &"marrow": [0.0, 2.1]}.get(who, [0.0, 1.7]) as Array
	player.go_home(Transform3D(Basis.IDENTITY, them.global_position + ahead.rotated(Vector3.UP, deg_to_rad(off[0])) * float(off[1]) + Vector3.UP * 0.05))
	await seconds(0.7)
	look_at_spot(them.figure.face())
	await ticks(8)
	await tap(KEY_E)
	await ticks(20)
	var bag := BagScreen.of(player)
	var page := bag.guest as TalkPage if bag.open else null
	check("%s has a word with you" % them.title, page != null, player.hud.use_label.text)
	if page == null:
		return false
	for i in 12:
		if page._after.is_empty():
			break
		await tap(KEY_SPACE)
		await ticks(6)
	for i in 14:
		if page.at < page._choices.size() and (page._choices[page.at].say as String).begins_with(says):
			await tap(KEY_SPACE)
			await ticks(6)
			return true
		await tap(KEY_DOWN)
		await ticks(3)
	check("%s hears about it: %s" % [them.title, says], false, str(page._choices.map(func(o: Dictionary) -> String: return o.say)))
	return false


## Closes whatever is open.
func walk_away() -> void:
	var bag := BagScreen.of(player)
	if bag.open:
		await tap(KEY_TAB)
		await ticks(20)
	if bag.open:
		bag.close()
	await ticks(10)
