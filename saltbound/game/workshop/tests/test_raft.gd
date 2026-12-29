extends "res://workshop/tests/test_kit.gd"
## Rafts of every shape: how they float, what happens as they grow and get bitten, and walking over the joins.

var _shapes := {}


func _init() -> void:
	peaceful = true
	var core := Deck.FIRST.duplicate()
	_shapes["2 by 2"] = core
	_shapes["one wide, eight long"] = core + line(Vector2i(0, 1), Vector2i(0, 1), 8)
	_shapes["L"] = core + line(Vector2i(0, 1), Vector2i(0, 1), 5) + line(Vector2i(1, 5), Vector2i(1, 0), 4)
	_shapes["plus"] = core + line(Vector2i(0, 1), Vector2i(0, 1), 4) + line(Vector2i(0, -2), Vector2i(0, -1), 4) + line(Vector2i(1, 0), Vector2i(1, 0), 4) + line(Vector2i(-2, 0), Vector2i(-1, 0), 4)
	_shapes["ring with a hole"] = block(-1, -2, 4, 4).filter(func(c: Vector2i) -> bool: return c != Vector2i(1, 0))
	_shapes["12 by 12"] = block(-6, -6, 12, 12)
	_shapes["as long as they come"] = block(-1, -11, 2, 22)


func line(from: Vector2i, step: Vector2i, count: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in count:
		out.append(from + step * i)
	return out


func block(x: int, y: int, wide: int, long: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in wide:
		for j in long:
			out.append(Vector2i(x + i, y + j))
	return out


func run() -> void:
	for rough: float in [1.0, 2.2]:
		sea.set("roughness", rough)
		await floats(rough)
	sea.set("roughness", 1.0)
	await grows_and_shrinks()
	await seams()
	await hole()
	await leans()
	never_cut_in_two()
	await saved_and_loaded()


func floats(rough: float) -> void:
	for title: String in _shapes:
		await raft(_shapes[title])
		await seconds(1.0)
		var lean := 0.0
		var highest_water := -9.0
		var wettest := 0.0 # share of the time that any part of the deck is under
		var least := 9.0
		var spin := 0.0
		var step := 0.0
		var before := corners()
		var count := 60 * 25
		for i in count:
			await get_tree().physics_frame
			lean = maxf(lean, rad_to_deg(ship.global_basis.y.angle_to(Vector3.UP)))
			spin = maxf(spin, absf(rad_to_deg(ship.global_rotation.y)))
			var now := corners()
			for k in now.size():
				step = maxf(step, now[k].distance_to(before[k]))
			before = now
			if i % 5 == 0:
				var over := -9.0
				for cell: Vector2i in ship.deck.floors:
					var p := ship.to_global(Deck.centre_of(cell))
					var h: float = float(sea.call("height_at", p.x, p.z)) - p.y
					over = maxf(over, h)
				highest_water = maxf(highest_water, over)
				least = minf(least, over)
				wettest += 5.0 / count if over > 0.0 else 0.0
		var limit := 6.5 if rough < 1.5 else 12.0
		check("sea %.1f, %s: rides the waves" % [rough, title], lean < limit and spin < 25.0 and step < 0.09 and ship.global_position.is_finite(),
			"leans up to %.1f, turns up to %.1f degrees, no part moves faster than %.1f m/s" % [lean, spin, step * 60.0])
		check("sea %.1f, %s: stays dry" % [rough, title], highest_water < (0.12 if rough < 1.5 else 0.55), "water at most %.2f m over the boards, over them %.0f%% of the time" % [highest_water, wettest * 100.0])


## The four corners of the raft, in the world.
func corners() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var d := ship.deck
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			out.append(ship.to_global(Vector3(d.middle.x + d.half.x * x, 0, d.middle.y + d.half.y * z)))
	return out


## Someone stands still while pieces come and go right beside them. Nothing may jump, neither the deck nor the person.
func grows_and_shrinks() -> void:
	await raft(2, 2)
	await put_on_deck(Vector3(0.75, 0, 0.75))
	await seconds(1.0)
	var usual := await largest_step(3.0, Callable())
	var worst := 0.0
	var gap := 0.0
	var slid := 0.0
	var from := on_deck()
	var added: Array[Vector2i] = []
	for cell in block(1, -3, 4, 6) + block(-4, 1, 5, 5):
		added.append(cell)
		worst = maxf(worst, await largest_step(0.15, func() -> void: ship.deck.add_floor(&"floor", cell)))
		gap = maxf(gap, absf(on_deck().y))
	slid = Vector2(on_deck().x - from.x, on_deck().z - from.z).length()
	check("adding pieces beside someone moves nothing suddenly", worst < usual + 0.012 and gap < 0.01 and slid < 0.02,
		"largest step %.1f mm against %.1f mm usually, feet at most %.1f mm off, slid %.1f mm" % [worst * 1000, usual * 1000, gap * 1000, slid * 1000])
	added.reverse()
	worst = 0.0
	for cell in added:
		worst = maxf(worst, await largest_step(0.15, func() -> void: ship.deck.remove_floor(cell)))
		gap = maxf(gap, absf(on_deck().y))
	check("losing pieces beside someone moves nothing suddenly", worst < usual + 0.012 and gap < 0.01 and player.ship == ship,
		"largest step %.1f mm, feet at most %.1f mm off" % [worst * 1000, gap * 1000])
	# and when the piece under your feet goes, you go in, and can climb out again
	ship.deck.add_floor(&"floor", Vector2i(1, 0))
	await put_on_deck(Vector3(2.25, 0, 0.75))
	ship.deck.remove_floor(Vector2i(1, 0))
	await seconds(1.5)
	var fell := player.mode == Player.Mode.SWIM
	var away := player.global_position.distance_to(ship.to_global(Vector3(2.25, -1, 0.75)))
	face(ship.global_position)
	key(KEY_W, true)
	for i in 60 * 8:
		face(ship.global_position)
		await get_tree().physics_frame
		if player.mode == Player.Mode.WALK and player.ship == ship and player.is_on_floor():
			break
	let_go()
	check("when the piece you stand on goes, you fall in and climb back", fell and away < 2.0 and player.ship == ship, "%.1f m from where it was" % away)
	await bitten_while_standing_on_it()


func bitten_while_standing_on_it() -> void:
	ship.deck.add_floor(&"floor", Vector2i(1, 0))
	await put_on_deck(Vector3(2.25, 0, 0.75))
	var piece := ship.deck.floors[Vector2i(1, 0)]
	var worst := 0.0
	for i in 2:
		worst = maxf(worst, await largest_step(1.5, piece.bitten))
	check("a bite shakes the boards but not your footing", worst < 0.02 and player.is_on_floor() and absf(on_deck().y) < 0.01 and piece.bites == 2, "largest step %.1f mm" % (worst * 1000))
	await raft(2, 2)


## The furthest that the player, or any corner of the raft as it was, moves between two steps.
func largest_step(for_seconds: float, act: Callable) -> float:
	var marks: Array[Vector3] = [Vector3(1.4, 0, 1.4), Vector3(-1.4, 0, 1.4), Vector3(1.4, 0, -1.4), Vector3(-1.4, 0, -1.4)]
	var last := marks.map(func(m: Vector3) -> Vector3: return ship.to_global(m))
	var me := player.global_position
	var worst := 0.0
	if act.is_valid():
		act.call()
	for i in roundi(for_seconds * 60):
		await get_tree().physics_frame
		for k in marks.size():
			var now := ship.to_global(marks[k])
			worst = maxf(worst, now.distance_to(last[k]))
			last[k] = now
		worst = maxf(worst, player.global_position.distance_to(me))
		me = player.global_position
	return worst


## Walks and sprints up and down over the joins of a patchwork raft with nets in it.
func seams() -> void:
	var cells := block(-4, -4, 8, 8)
	cells = cells.filter(func(c: Vector2i) -> bool: return not c in [Vector2i(3, -4), Vector2i(-4, 3), Vector2i(-4, -4), Vector2i(2, 1), Vector2i(-3, -1)]) # so that it can't be one big box
	await raft(cells)
	for c: Vector2i in [Vector2i(2, 1), Vector2i(-3, -1), Vector2i(3, -4)]:
		ship.deck.add_floor(&"net", c)
	await ticks(2)
	var boxes := ship.find_children("*", "CollisionShape3D", false, false).size()
	for sprint: bool in [false, true]:
		var bumps := 0
		var slowest := 99.0
		var most := 0.0
		var stuck: Array[String] = []
		for lane in 16: # along, across, and at an angle to the joins
			var a := -5.4 + lane % 8 * 1.5 + 0.35 * (lane % 3 - 1)
			var from := Vector3(a, 0, 5.0) if lane < 8 else Vector3(-5.0, 0, a)
			var facing := (0.0 if lane < 8 else -PI / 2.0) + 0.12 * (lane % 3 - 1)
			if not ship.deck.covers(from) or absf(from.x) < 0.5 or absf(from.z) < 0.5:
				continue
			await put_on_deck(from, facing)
			if sprint:
				key(KEY_SHIFT, true)
			key(KEY_W, true)
			await seconds(0.45)
			var want := player.sprint_speed if sprint else player.walk_speed
			for i in 60 * 4:
				await get_tree().physics_frame
				var p := on_deck()
				if not ship.deck.covers(p + Basis(Vector3.UP, facing) * Vector3.FORWARD * 0.6) or player.mode != Player.Mode.WALK:
					break
				var speed := Vector2(player.velocity.x, player.velocity.z).length()
				slowest = minf(slowest, speed / want)
				most = maxf(most, absf(p.y))
				if absf(p.y) > 0.012 or not player.is_on_floor():
					bumps += 1
				if speed < want * 0.9 and stuck.size() < 6:
					stuck.append("%.2v at %.1f m/s" % [Vector2(p.x, p.z), speed])
					break
			let_go()
		check("%s over the joins and nets is smooth" % ("sprinting" if sprint else "walking"), bumps == 0 and slowest > 0.9,
			"%d solid parts, %d bumps, never slower than %.0f%%, feet at most %.1f mm off %s" % [boxes, bumps, slowest * 100.0, most * 1000.0, stuck])


## A gap in the middle of the deck is open water: you can drop into it and get out on every side.
func hole() -> void:
	await raft(_shapes["ring with a hole"])
	var middle := Deck.centre_of(Vector2i(1, 0))
	var fell := 0
	var out := 0
	var trouble: Array[String] = []
	for i in 8:
		var a := TAU * i / 8.0
		await put_on_deck(middle + Vector3(cos(a), 0, sin(a)) * 1.35)
		face(ship.to_global(middle))
		key(KEY_W, true)
		for t in 60 * 3:
			await get_tree().physics_frame
			if player.mode == Player.Mode.SWIM:
				break
		key(KEY_W, false)
		await seconds(1.0)
		var in_it := Deck.cell_at(on_deck()) == Vector2i(1, 0)
		fell += 1 if player.mode == Player.Mode.SWIM and in_it else 0
		if not in_it:
			trouble.append("%d went under the boards to %s" % [i, on_deck()])
		player.yaw = a - ship.global_rotation.y
		key(KEY_W, true)
		for t in 60 * 5:
			await get_tree().physics_frame
			if player.mode == Player.Mode.WALK and player.ship == ship and player.is_on_floor():
				break
		let_go()
		if player.ship == ship and player.mode == Player.Mode.WALK:
			out += 1
		else:
			trouble.append("%d still in the water at %s" % [i, on_deck()])
	check("you can fall into a gap in the deck and climb out", fell >= 7 and out == 8, "%d fell in, %d of 8 got out %s" % [fell, out, trouble])


func leans() -> void:
	var said: Array[String] = []
	var ok := true
	for size: int in [2, 4, 8]:
		await raft(size, size)
		var edge := size * 0.75 - 0.45
		var tips: Array[float] = []
		for side: float in [-1.0, 1.0]:
			await put_on_deck(Vector3(edge * side, 0, 0.6))
			await seconds(1.5)
			var total := 0.0
			for i in 60 * 12:
				await get_tree().physics_frame
				total += ship.global_basis.x.y # above 0 when the right side is up
			tips.append(rad_to_deg(total / 720.0))
		var lean := (tips[0] - tips[1]) * 0.5
		said.append("%.1f degrees on %d by %d" % [lean, size, size])
		ok = ok and lean > 0.0 and lean < 5.0 and (size > 2 or lean > 0.5) and (size < 8 or lean < 1.0)
	check("your side of the raft goes down, less on a bigger one", ok, ", ".join(said))


## holds_without is what keeps the shark and the player from cutting the raft in two. Check it against counting.
func never_cut_in_two() -> void:
	var wrong := 0
	var asked := 0
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for i in 25:
		var cells: Dictionary[Vector2i, bool] = {}
		for c in Deck.FIRST:
			cells[c] = true
		while cells.size() < 24: # grow a ragged shape one piece at a time
			var from: Vector2i = cells.keys()[dice.randi() % cells.size()]
			var to := from + Deck.SIDES[dice.randi() % 4]
			if absi(to.x) < 9 and absi(to.y) < 9:
				cells[to] = true
		var list := []
		for c in cells:
			list.append({"x": c.x, "y": c.y, "kind": "floor"})
		ship.deck.unpack(list)
		for c in cells:
			asked += 1
			var rest := cells.duplicate()
			rest.erase(c)
			var whole := count_joined(rest) == rest.size() and not c in Deck.FIRST
			if ship.deck.holds_without(c) != whole:
				wrong += 1
		for c in ship.deck.bitable():
			if not ship.deck.holds_without(c) or ship.deck.open_sides(c).is_empty():
				wrong += 1
	check("nothing that can be bitten off holds the rest together", wrong == 0, "%d pieces checked, %d wrong" % [asked, wrong])


func count_joined(cells: Dictionary[Vector2i, bool]) -> int:
	var seen := {Vector2i(0, 0): true}
	var todo: Array[Vector2i] = [Vector2i(0, 0)]
	if not cells.has(Vector2i(0, 0)):
		return 0
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		for s in Deck.SIDES:
			if cells.has(at + s) and not seen.has(at + s):
				seen[at + s] = true
				todo.append(at + s)
	return seen.size()


func saved_and_loaded() -> void:
	await raft(5, 4)
	var deck := ship.deck
	deck.add_floor(&"net", Vector2i(3, 0))
	deck.add_thing(&"still", Vector2i(1, 1), 2)
	deck.add_thing(&"locker", Vector2i(-2, -2), 3)
	deck.add_thing(&"bunk", Vector2i(2, -1), 1)
	deck.guard(Vector2i(-2, 1))
	deck.floors[Vector2i(2, 1)].bites = 2
	(deck.floors[Vector2i(1, 1)].thing as Still).full = 1.5
	(deck.floors[Vector2i(-2, -2)].thing as Locker).goods = {&"timber": 7, &"scrap": 2}
	await ticks(3)
	var solids := ship.get_shape_owners().size()
	var before := JSON.stringify(deck.pack())
	var read: Variant = JSON.parse_string(before)
	await raft(2, 2)
	deck.unpack(read)
	await ticks(3)
	var after := JSON.stringify(deck.pack())
	check("a saved raft comes back the same", sorted(before) == sorted(after), "%d letters, then %d" % [before.length(), after.length()])
	check("and just as solid", ship.get_shape_owners().size() == solids and deck.floors.size() == 21, "%d solid parts, then %d" % [solids, ship.get_shape_owners().size()])
	# whatever a damaged file says, there is somewhere to stand
	deck.unpack([])
	await put_on_deck(Vector3(-0.7, 0, 0.7))
	check("an empty list still gives the first four pieces", deck.floors.size() == 4 and player.is_on_floor() and player.ship == ship)


## The pieces may come back in another order, which does not matter.
func sorted(text: String) -> Array:
	var list: Array = JSON.parse_string(text)
	var words := list.map(func(d: Dictionary) -> String: return JSON.stringify(d, "", true))
	words.sort()
	return words
