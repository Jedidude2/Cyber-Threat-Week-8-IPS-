extends "res://workshop/tests/test_kit.gd"
## Plays the start of the game the way a person would, with real key presses, and writes down what happened and when.
## This is for judging the pace: how long until each thing gets built, and how often there is nothing to do.
##
## godot --headless --path game --fixed-fps 60 --script res://workshop/tests/run.gd -- playthrough minutes=20 seed=1 skill=0.6

const EYES := 2.05 ## height of your eyes above the water, standing on the raft
const NOWHERE := Vector2i(99, 99)

var minutes := 20.0
var skill := 0.6 ## 0 is someone new to games, 1 hardly ever misses
var clock := 0.0
var notes: Array[String] = []
var firsts: Dictionary[String, float] = {}
var got: Dictionary[StringName, int] = {}
var thrown := 0
var landed_something := 0
var hauled := 0
var idle := 0.0 ## seconds with nothing within reach
var busy := 0.0
var knocked := 0
var outs := 0
var lowest_water := 100.0
var full_for := 0.0
var stabs := 0
var lost := 0
var made_so_far := 0
var chased := 0
var size_at: Array[int] = []
var _until_net := 0.0
var _looked := false
var _saw_it := false
var _last_minute := -1
var _rng := RandomNumberGenerator.new()


func run() -> void:
	for word in OS.get_cmdline_user_args():
		if word.begins_with("minutes="): minutes = word.get_slice("=", 1).to_float()
		if word.begins_with("seed="): _rng.seed = word.get_slice("=", 1).to_int()
		if word.begins_with("skill="): skill = word.get_slice("=", 1).to_float()
	seed(_rng.seed)
	await open_world()
	player.pockets.got.connect(func(kind: StringName, n: int) -> void: got[kind] = got.get(kind, 0) + n)
	player.hooked.connect(func(_f: Flotsam) -> void: hauled += 1)
	player.needs.hurt.connect(func(_a: float) -> void: knocked += 1)
	player.needs.gave_out.connect(func() -> void:
		outs += 1
		note("PASSED OUT"))
	player.made.connect(func(kind: StringName) -> void:
		made_so_far += 1
		first("first " + kind))
	world.shark.seen.connect(func() -> void: note("the shark is about"))
	world.shark.tore_off.connect(func(_c: Vector2i) -> void:
		lost += 1
		note("the shark took a piece"))
	world.shark.driven_off.connect(func(_p: Player) -> void:
		chased += 1
		note("DROVE THE SHARK OFF"))
	player.said.connect(func(text: String, _s: float) -> void: note("said: " + text))
	player.goals.changed.connect(func() -> void: note("goal: " + player.goals.now))
	note("goal: " + player.goals.now)
	while clock < minutes * 60.0:
		await turn_of_play()
	print("---- %d minutes, skill %.1f, seed %d" % [roundi(minutes), skill, _rng.seed])
	for n in notes:
		print(n)
	var line := "SHORT seed %d skill %.1f |" % [_rng.seed, skill]
	for what in ["still", "drink", "spear", "floor", "fight", "net", "locker", "guard", "bunk"]:
		line += " %s %s" % [what, "%d:%02d" % [int(firsts["first " + what] / 60.0), int(firsts["first " + what]) % 60] if firsts.has("first " + what) else "never"]
	print(line + " | pieces at 5, 10, 15, 20 min %s | took %d, driven off %d" % [str(size_at), lost, chased])
	print("  threw %d times, %d brought something, %d things in all" % [thrown, landed_something, hauled])
	print("  goods: %s   pieces: %d   things: %d" % [str(got), ship.deck.floors.size(), ship.deck.things().size()])
	print("  nothing to do: %d s of %d   pockets full of something: %d s" % [roundi(idle), roundi(clock), roundi(full_for)])
	print("  hurt %d times, passed out %d times, lowest water %d, %d stabs, %d pieces lost" % [knocked, outs, roundi(lowest_water), stabs, lost])
	check("played to the end", clock >= minutes * 60.0)


## One thing at a time: whatever matters most just now.
func turn_of_play() -> void:
	if player.controls.asleep or player.mode == Player.Mode.CLIMB:
		await wait(0.2)
	elif player.mode == Player.Mode.SWIM:
		await swim_home()
	elif not (await fight() or await look_after_yourself() or await build_something()):
		await fish_something_out()


func look_after_yourself() -> bool:
	if player.needs.water < 55.0:
		for t in ship.deck.things():
			if t is Still and (t as Still).full >= 1.0:
				await use_it(t, t.global_position + Vector3.UP * 0.5)
				first("first drink")
				return true
	if player.needs.health < 45.0 or (clock > 600.0 and not firsts.has("first rest")):
		for t in ship.deck.things():
			if t is Bunk and player.needs.can_rest():
				await use_it(t, t.global_position + Vector3.UP * 0.4)
				await wait(3.5)
				first("first rest")
				return true
	for cell in ship.deck.floors:
		var net := ship.deck.floors[cell] as CatchNet
		if net and net.held.size() >= 3 and _until_net < clock:
			_until_net = clock + 25.0
			await use_it(net, net.global_position)
			first("first net emptied")
			return true
	return false


## Walks up to something, looks at it and presses the button.
func use_it(what: Node3D, spot: Vector3) -> void:
	var there := ship.to_local(what.global_position)
	var here := on_deck()
	if flat(there - here).length() > 1.7:
		var stand := there + (here - there).normalized() * 1.2
		if not ship.deck.covers(stand):
			stand = Deck.centre_of(ship.deck.clear_cell())
		await walk_to(stand)
	await turn_to(spot, 0.004)
	await wait(0.15)
	await tap(KEY_E)
	await wait(0.4)


# ---------------------------------------------------------------- the shark

## Is it at the raft, and has a person noticed? Some see it coming. Everyone feels the first bite.
func under_attack() -> bool:
	var shark := world.shark
	if player.ship == null or not player.hands.has(&"spear"):
		return false
	if shark.state == Shark.State.CHARGE:
		if not _looked:
			_looked = true
			_saw_it = _rng.randf() < skill
		return _saw_it
	_looked = false
	var piece := ship.deck.floors.get(shark._cell) as FloorPiece
	return shark.state == Shark.State.BITE and piece != null and (_saw_it or piece.bites > 0)


func fight() -> bool:
	var shark := world.shark
	if not under_attack():
		return false
	first("first fight")
	await wait(lerpf(1.3, 0.4, skill)) # noticing it
	if player.hands.holding != &"spear":
		await tap(KEY_2)
		await wait(0.4)
	var limit := clock + 90.0
	while clock < limit and player.ship != null:
		if shark.state == Shark.State.CHARGE or shark.state == Shark.State.BITE:
			await run_at_it()
		elif shark.hits > 0 and shark.visible: # it will be back, so stand ready
			if flat(on_deck()).length() > 2.0:
				await walk_to(Deck.centre_of(ship.deck.clear_cell()))
			await turn_to(shark.global_position, 0.05)
			await wait(0.2)
		else:
			break
	key(KEY_SHIFT, false)
	await tap(KEY_1)
	await wait(0.4)
	return true


## Runs to the edge it is chewing and stabs.
func run_at_it() -> void:
	var shark := world.shark
	var piece := ship.deck.floors.get(shark._cell) as FloorPiece
	if piece == null:
		await wait(0.1)
		return
	if flat(piece.global_position - player.global_position).length() > 1.6:
		key(KEY_SHIFT, true)
		await walk_to(Deck.centre_of(shark._cell), 1.3)
		key(KEY_SHIFT, false)
	var its_head := shark.to_global(Shark.MOUTH + Vector3(0.0, 0.05, 0.25))
	await turn_to(its_head, 0.03)
	if player.camera.global_position.distance_to(its_head) < SpearTool.REACH:
		await click()
		stabs += 1
	await wait(0.12)


func swim_home() -> void:
	note("swimming")
	var limit := clock + 40.0
	while player.mode == Player.Mode.SWIM and clock < limit:
		await turn_to(ship.global_position + Vector3.UP * 0.4, 0.02)
		key(KEY_W, true)
		key(KEY_SPACE, true)
		await wait(0.3)
	let_go()
	await wait(0.6)


# ---------------------------------------------------------------- making and building

## What a person following the goals would make next.
func next_thing() -> StringName:
	var deck := ship.deck
	var stands := func(kind: StringName) -> int: return deck.things().filter(func(t: Thing) -> bool: return t.kind == kind).size()
	var nets := deck.floors.values().filter(func(p: FloorPiece) -> bool: return p.kind == &"net").size()
	var guards := deck.floors.values().filter(func(p: FloorPiece) -> bool: return p.guarded).size()
	var pieces := deck.floors.size() - nets
	if stands.call(&"still") == 0: return &"still"
	if not player.hands.has(&"spear"): return &"spear"
	if pieces < 6: return &"floor"
	if nets < 1: return &"net"
	if stands.call(&"locker") == 0 and player.pockets.have(&"scrap") > 0: return &"locker"
	if guards < 1 and player.pockets.have(&"scrap") > 1: return &"guard"
	if pieces < 10: return &"floor"
	if stands.call(&"bunk") == 0: return &"bunk"
	if nets < 1 + pieces / 8: return &"net"
	if guards < pieces / 5 and player.pockets.have(&"scrap") > 1: return &"guard"
	if stands.call(&"still") < 1 + pieces / 20: return &"still"
	if stands.call(&"locker") < 1 + pieces / 16: return &"locker"
	return &"floor"


func build_something() -> bool:
	if player.ship == null:
		return false
	for cell in ship.deck.floors: # put right what the shark has been at
		if ship.deck.floors[cell].bites > 0 and player.pockets.have(&"timber") > 1:
			await open_and_pick(&"floor")
			await place_at(cell)
			await tap(KEY_C)
			first("first mend")
			return true
	var kind := next_thing()
	var cost: Dictionary = Catalogue.RECIPES[kind].cost
	if not player.pockets.can_pay(cost): # still saving for that, so build floor with whatever is left over
		var floor_cost: Dictionary = Catalogue.RECIPES[&"floor"].cost
		for good: StringName in floor_cost:
			if player.pockets.have(good) < floor_cost[good] + int(cost.get(good, 0)):
				return false
		if not player.hands.has(&"spear"):
			return false
		kind = &"floor"
		cost = floor_cost
	if kind == &"floor" and ship.deck.floors.size() > 8 and player.pockets.have(&"timber") < 8: # save up, then build a few at once
		return false
	var had := made_so_far
	if not await open_and_pick(kind):
		note("could not pick %s from the list" % kind)
		return false
	if Catalogue.RECIPES[kind].goes == &"hand":
		await wait(0.6)
		await tap(KEY_1)
		return true
	for i in 6:
		var cell := spot_for(kind)
		if cell == NOWHERE or not await place_at(cell):
			break
		if kind != &"floor" or not player.pockets.can_pay(cost):
			break
	if player.builder.active:
		await tap(KEY_C)
	await wait(0.3)
	if made_so_far == had:
		note("meant to make a %s and made nothing, spot %s" % [kind, spot_for(kind)])
		return false
	return true


## Opens the list, goes to the line and presses the button.
func open_and_pick(kind: StringName) -> bool:
	var list: CraftList = world.hud.get_node("CraftList")
	await tap(KEY_TAB)
	await wait(lerpf(1.2, 0.3, skill)) # reading it
	if not list.open:
		return false
	var want := list.line_of(kind)
	if want < 0: # it isn't in the list, so it can't be made now
		await tap(KEY_TAB)
		return false
	for i in 60:
		if list.at == want:
			break
		await tap(KEY_S if want > list.at else KEY_W)
		await wait(lerpf(0.25, 0.1, skill))
	await tap(KEY_SPACE)
	await wait(0.2)
	if Catalogue.RECIPES[kind].goes == &"hand":
		return player.hands.has(kind)
	return player.builder.active


func spot_for(kind: StringName) -> Vector2i:
	var deck := ship.deck
	var up := ship.global_basis.inverse() * Vector3(-world.drift.flow.x, 0.0, -world.drift.flow.y).normalized()
	var best := NOWHERE
	var least := 1e6
	var cells: Array[Vector2i] = []
	match Catalogue.RECIPES[kind].goes:
		&"beside": cells = deck.free_cells()
		&"on": cells.assign(deck.floors.keys().filter(func(c: Vector2i) -> bool: return deck.floors[c].kind == &"floor" and deck.floors[c].thing == null))
		&"round": cells.assign(deck.bitable().filter(func(c: Vector2i) -> bool: return deck.floors[c].bites == 0))
	for c in cells:
		var at := Deck.centre_of(c)
		var cost := flat(at).length() + 0.15 * flat(at - on_deck()).length()
		if kind == &"net": # out in front, where things come from
			cost = -at.dot(up) + 0.4 * absf(at.dot(up.cross(Vector3.UP)))
		if Catalogue.RECIPES[kind].goes == &"on" and flat(at - on_deck()).length() < 1.1:
			cost += 5.0
		if cost < least:
			least = cost
			best = c
	return best


## Walks near enough, looks at the spot and clicks.
func place_at(cell: Vector2i) -> bool:
	var at := Deck.centre_of(cell)
	var b := player.builder
	for attempt in 3:
		if not b.active:
			return false
		if flat(at - on_deck()).length() > 2.6 or (attempt > 0 and flat(at - on_deck()).length() < 1.3):
			var stand := at.lerp(Vector3.ZERO, 0.35) if attempt == 0 else Deck.centre_of(Deck.FIRST[attempt])
			for i in 8: # step back until there is deck to stand on
				if ship.deck.covers(stand) and flat(stand - at).length() > 1.2:
					break
				stand = stand.lerp(Vector3.ZERO, 0.3)
			await walk_to(stand)
		if under_attack():
			return false
		await turn_to(ship.to_global(at + Vector3(0, 0.02, 0)), 0.01)
		await wait(lerpf(0.4, 0.12, skill))
		if b.found and b.cell == cell and b.trouble() == "":
			var before := made_so_far
			var bites: int = ship.deck.floors[cell].bites if ship.deck.floors.has(cell) else 0
			await click()
			await wait(0.25)
			if made_so_far > before or (ship.deck.floors.has(cell) and ship.deck.floors[cell].bites < bites):
				return true
	note("could not place %s at %s, got %s %s, standing at %s: %s   floors %s" % [b.kind, cell, b.found, b.cell, on_deck().snappedf(0.1), b.trouble(), ship.deck.floors.keys()])
	return false


# ---------------------------------------------------------------- the hook

func fish_something_out() -> void:
	if player.mode != Player.Mode.WALK or player.ship == null:
		await wait(0.2)
		return
	var f := best_target()
	if f == null:
		idle += 0.25
		await wait(0.25)
		return
	busy += 0.1
	await wait(lerpf(0.55, 0.15, skill)) # noticing it
	if not is_instance_valid(f):
		return
	# Aim where it will be. A better player leads it better.
	var spot := f.global_position
	var away := flat(spot - player.global_position)
	var power := power_for(away.length() + 0.5)
	var ahead := world.drift.flow * (0.85 * power + 0.55 + away.length() / 14.0) * lerpf(0.55, 1.0, skill)
	spot += Vector3(ahead.x, 0.0, ahead.y)
	await turn_to(Vector3(spot.x, 0.0, spot.z))
	away = flat(spot - player.global_position)
	power = clampf(power_for(away.length() + 0.4) + _rng.randfn(0.0, lerpf(0.10, 0.03, skill)), 0.05, 1.0)
	mouse(MOUSE_BUTTON_LEFT, true)
	await wait(HookTool.WIND_UP * power)
	mouse(MOUSE_BUTTON_LEFT, false)
	thrown += 1
	first("first throw")
	var before := hauled
	var hook := player.hands.hook
	var limit := clock + 4.0
	while hook.state != HookTool.State.OUT and clock < limit:
		await wait(0.05)
	if under_attack():
		return
	if "aim" in OS.get_cmdline_user_args() and is_instance_valid(f):
		var me := flat(player.global_position)
		var to_it := flat(f.global_position) - me
		var landed := flat(hook.head.global_position) - me
		print("throw %d  wanted %.1f m, landed %.1f m, it was at %.1f m, off to the side %.2f m, power %.2f, state %d" % [thrown, away.length(), landed.length(), to_it.length(), landed.normalized().cross(to_it), power, hook.state])
	await wait(lerpf(0.35, 0.1, skill))
	mouse(MOUSE_BUTTON_LEFT, true)
	limit = clock + 9.0
	while hook.state == HookTool.State.OUT and clock < limit and not under_attack():
		await wait(0.05)
	mouse(MOUSE_BUTTON_LEFT, false)
	if hauled > before:
		landed_something += 1
		first("first catch")
	await wait(_rng.randf_range(0.4, lerpf(3.2, 0.9, skill))) # a look at what came in, and at the view


## The nearest thing worth throwing at, up to a comfortable throw away.
func best_target() -> Flotsam:
	var best: Flotsam = null
	var least := 1e6
	for f in world.drift.all:
		if not is_instance_valid(f) or f.state != Flotsam.State.ADRIFT:
			continue
		var there := flat(f.global_position - player.global_position)
		var far := there.length()
		if far > lerpf(15.0, 21.0, skill) or far < 2.2:
			continue
		var cost := far - float({&"crate": 7.0, &"barrel": 4.5, &"pallet": 3.0}.get(f.kind, 0.0)) * (0.4 + skill)
		for good: StringName in f.loot:
			if Catalogue.GOODS.has(good) and player.pockets.is_full() and player.pockets.piles().room_for(good) == 0:
				cost += 6.0
		if cost < least:
			least = cost
			best = f
	return best


## How long to hold the button for a throw that comes down this far away, when you look straight at the spot.
func power_for(away: float) -> float:
	var low := 0.0
	var high := 1.0
	for i in 12:
		var p := (low + high) * 0.5
		if throw_length(p, away) < away:
			low = p
		else:
			high = p
	return (low + high) * 0.5


func throw_length(power: float, away: float) -> float:
	var up := -atan2(EYES, away) + deg_to_rad(11.0)
	var v := lerpf(HookTool.SLOWEST, HookTool.FASTEST, power)
	var vy := v * sin(up)
	var t := (vy + sqrt(vy * vy + 2.0 * HookTool.GRAVITY * EYES)) / HookTool.GRAVITY
	return v * cos(up) * t + 0.35


# ---------------------------------------------------------------- moving like a person

## Moves the mouse until the player looks at a spot, at a speed a person could, stopping a little off.
func turn_to(spot: Vector3, close := 0.0) -> void:
	var miss := deg_to_rad(lerpf(2.2, 0.5, skill)) if close == 0.0 else close
	var off := Vector2(_rng.randfn(0.0, miss), _rng.randfn(0.0, miss * 0.6))
	for i in 240:
		var d := spot - player.camera.global_position
		var facing := player.yaw + (player.ship.global_rotation.y if player.ship else 0.0)
		var want := Vector2(wrapf(atan2(-d.x, -d.z) + off.x - facing, -PI, PI), atan2(d.y, Vector2(d.x, d.z).length()) + off.y - player.pitch)
		if want.length() < 0.012:
			return
		var most := lerpf(2.6, 5.5, skill) / 60.0
		var step := (want * 0.22).limit_length(most)
		if step.length() < 0.004:
			step = want.limit_length(0.004)
		var e := InputEventMouseMotion.new()
		e.screen_relative = Vector2(-step.x, -step.y) / controls.mouse_turn
		e.relative = e.screen_relative
		Input.parse_input_event(e)
		await wait(1.0 / 60.0)


## Walks to a spot on the deck, measured from the mast, and goes round holes and corners to get there.
func walk_to(there: Vector3, near := 0.35) -> bool:
	for cell in way_round(Deck.cell_at(on_deck()), Deck.cell_at(there)):
		if not await walk_straight(Deck.centre_of(cell), 0.45):
			return false
	return await walk_straight(there, near)


## The floor pieces to step on in between, when the straight line would go over the side.
func way_round(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var floors := ship.deck.floors
	var safe := true
	var from := on_deck()
	for i in range(1, 12):
		var c := Deck.cell_at(from.lerp(Deck.centre_of(b), i / 12.0))
		safe = safe and floors.has(c) and (floors[c].thing == null or c == a or c == b)
	if safe or not floors.has(a) or not floors.has(b):
		return out
	var came: Dictionary[Vector2i, Vector2i] = {a: a}
	var line: Array[Vector2i] = [a]
	while not line.is_empty() and not came.has(b):
		var c: Vector2i = line.pop_front()
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if floors.has(c + side) and not came.has(c + side) and (floors[c + side].thing == null or c + side == b):
				came[c + side] = c
				line.append(c + side)
	var at := b
	while came.has(at) and came[at] != a and at != a:
		at = came[at]
		out.push_front(at)
	return out


## Goes round the mast if it is in the way.
func walk_straight(there: Vector3, near := 0.35) -> bool:
	var was := on_deck()
	var stuck := 0
	for i in 40:
		if player.ship == null:
			return false
		var here := on_deck()
		var way := flat(there - here)
		if way.length() < near:
			key(KEY_W, false)
			return true
		var past := flat(-here) # the mast, from here
		var along := past.dot(way.normalized())
		if along > 0.0 and along < way.length() and absf(past.cross(way.normalized())) < 0.55:
			var side := signf(past.cross(way.normalized()) + 0.001)
			way = way.normalized().rotated(side * 0.9) * minf(way.length(), 1.0)
		var goal_there := player.ship.to_global(here + Vector3(way.x, 0.0, way.y))
		var facing := player.global_basis.inverse() * (goal_there - player.global_position)
		if absf(atan2(facing.x, -facing.z)) > 0.3: # stop before turning round, or you walk off the edge
			key(KEY_W, false)
			await wait(0.1)
		await turn_to(goal_there + Vector3.UP * 1.2, 0.02)
		if player.ship == null:
			key(KEY_W, false)
			return false
		key(KEY_W, true)
		await wait(clampf(way.length() / player.walk_speed * 0.5, 0.05, 0.25))
		if player.ship == null:
			break
		stuck = stuck + 1 if flat(on_deck() - was).length() < 0.05 else 0
		was = on_deck()
		if stuck >= 2: # something is in the way, so step round it
			var around := KEY_A if _rng.randf() < 0.5 else KEY_D
			key(around, true)
			await wait(0.35)
			key(around, false)
			stuck = 0
	key(KEY_W, false)
	return false


static func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


# ---------------------------------------------------------------- keeping notes

func wait(s: float) -> void:
	var n := maxi(roundi(s * 60.0), 1)
	for i in n:
		await get_tree().physics_frame
		clock += 1.0 / 60.0
		lowest_water = minf(lowest_water, player.needs.water)
		if player.pockets.is_full():
			full_for += 1.0 / 60.0
	var m := int(clock / 60.0)
	if m != _last_minute:
		_last_minute = m
		if m > 0 and m % 5 == 0:
			size_at.append(ship.deck.floors.size())
		var carried := []
		for good in Catalogue.GOODS:
			carried.append(str(player.pockets.have(good)))
		note("minute %d   goods %s   pieces %d   water %d   health %d" % [m, " ".join(carried), ship.deck.floors.size(), player.needs.water, player.needs.health])


func first(what: String) -> void:
	if not firsts.has(what):
		firsts[what] = clock
		note(what.to_upper())


func note(what: String) -> void:
	notes.append("  %2d:%02d  %s" % [int(clock / 60.0), int(clock) % 60, what])
