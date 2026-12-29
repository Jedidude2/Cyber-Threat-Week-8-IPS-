extends "res://workshop/tests/test_kit.gd"
## The current: things slide round the raft and never through it, whatever its shape. See test_nets for what comes past.

var _way: Vector2


func _init() -> void:
	peaceful = true


func run() -> void:
	_way = world.drift.way.normalized()
	world.drift.process_mode = Node.PROCESS_MODE_INHERIT
	world.drift.set_physics_process(false) # nothing new comes, but what is there still drifts
	await slides_round()
	await pieces_with_things_in_the_way()


## Puts a crowd of things upstream of the raft, right across its width, and lets them come.
func slides_round() -> void:
	var core := Deck.FIRST.duplicate()
	var shapes := {
		"2 by 2": core,
		"8 by 8": block(-4, -4, 8, 8),
		"L": core + block(-1, 1, 1, 5) + block(0, 5, 4, 1),
		"ring with a hole": block(-1, -2, 4, 4).filter(func(c: Vector2i) -> bool: return c != Vector2i(1, 0)),
		"a bay facing the current": block(-1, -3, 3, 7) + block(-4, -3, 3, 1) + block(-4, 3, 3, 1),
	}
	for title: String in shapes:
		var cells: Array[Vector2i] = []
		cells.assign(shapes[title])
		await raft(cells)
		clear_the_sea()
		var middle := ship.to_global(Vector3(ship.deck.middle.x, 0, ship.deck.middle.y))
		var wide := ship.deck.half.length() + 1.0
		var mine: Array[Flotsam] = []
		for i in 40:
			var f := world.drift.make([&"plank", &"can", &"box", &"rope", &"barrel", &"crate", &"pallet", &"lifebuoy"][i % 8])
			var along := -(wide + 1.5 + i % 5 * 1.6)
			var side := lerpf(-wide, wide, i / 39.0)
			f.global_position = middle + Vector3(_way.x, 0, _way.y) * along + Vector3(-_way.y, 0, _way.x) * side
			f.settle()
			mine.append(f)
		var inside := 0
		var deepest := 0.0
		var jump := 0.0
		var last := {}
		for t in 60 * 55:
			await get_tree().physics_frame
			for f in world.drift.all:
				if f.state != Flotsam.State.ADRIFT:
					continue
				var p := ship.to_local(f.global_position)
				if last.has(f): # not yet if it came along just now, like a bottle with a map
					jump = maxf(jump, Vector2(p.x - last[f].x, p.z - last[f].z).length())
				last[f] = p
				if absf(p.x) < 12.0 and absf(p.z) < 12.0 and ship.deck.covers(p):
					inside += 1
					var c := Deck.centre_of(Deck.cell_at(p))
					deepest = maxf(deepest, 0.75 - maxf(absf(p.x - c.x), absf(p.z - c.z)))
		var behind := 0
		for f in mine: # a bottle with a map may have come along since
			if not is_instance_valid(f):
				continue
			var d := f.global_position - ship.to_global(Vector3(ship.deck.middle.x, 0, ship.deck.middle.y))
			if Vector2(d.x, d.z).dot(_way) < wide + 0.5:
				behind += 1
		check("%s: things bump along the side, never through it" % title, inside == 0, "%d times under the deck, at most %.2f m in" % [inside, deepest])
		check("%s: and none jump" % title, jump < 0.09, "at most %.0f mm in a step" % (jump * 1000))
		if title.begins_with("a bay"):
			world.drift.set_physics_process(true) # this is what clears things away
			world.drift.set("_until_next", 1000.0)
			await seconds(55.0)
			world.drift.set_physics_process(false)
			var left := world.drift.all.filter(func(f: Variant) -> bool: return is_instance_valid(f)).size()
			check("%s: what gathers in it sinks in the end" % title, behind > 0 and left <= 2, "%d of 40 were in it after 55 s, %d a minute later" % [behind, left])
		else:
			check("%s: they all go past" % title, behind == 0, "%d of 40 still there after 55 s" % behind)


func block(x: int, y: int, wide: int, long: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in wide:
		for j in long:
			out.append(Vector2i(x + i, y + j))
	return out


## Building where something is floating must not leave it stuck under the new boards.
func pieces_with_things_in_the_way() -> void:
	await raft(10, 10)
	clear_the_sea()
	var lost := world.drift.make(&"box")
	lost.global_position = ship.to_global(Vector3(0.4, -0.5, 0.4))
	lost.settle()
	await seconds(9.0)
	check("something right under a big raft comes out", not ship.deck.covers(ship.to_local(lost.global_position)), "at %s" % ship.to_local(lost.global_position))
	lost.global_position = ship.to_global(Vector3(0.4, 0.2, 0.4))
	lost.let_go()
	await seconds(1.0)
	check("something let go on the boards goes over the side", not ship.deck.covers(ship.to_local(lost.global_position)) and lost.state == Flotsam.State.ADRIFT, "at %s" % ship.to_local(lost.global_position))
	await raft(2, 2)
	clear_the_sea()
	var list: Array[Flotsam] = []
	for cell: Vector2i in [Vector2i(1, 0), Vector2i(1, -1), Vector2i(-2, 0), Vector2i(0, 1)]:
		var f := world.drift.make(&"box")
		f.global_position = ship.to_global(Deck.centre_of(cell))
		f.settle()
		list.append(f)
		ship.deck.add_floor(&"floor", cell)
	await seconds(4.0)
	var under := 0
	for f in list:
		under += 1 if ship.deck.covers(ship.to_local(f.global_position)) else 0
	check("things in the way of a new piece slide out from under it", under == 0, "%d of 4 still under" % under)
