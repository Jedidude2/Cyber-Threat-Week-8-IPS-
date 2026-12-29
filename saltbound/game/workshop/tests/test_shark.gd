extends "res://workshop/tests/test_kit.gd"
## The shark and the raft: when it comes, how it shows itself, what it bites, and how you get rid of it.
## What it does to people in the water is in test_shark_water.gd.

const FIN_TIP := Vector3(0, Shark.FIN_TOP, 0.115)

var shark: Shark
var bites: Array[float] = [] ## when each bite of the last attack came
var gone: Array[Vector2i] = [] ## pieces it has torn off
var said := 0
var struck := 0
var scared := 0


func run() -> void:
	await comes_on_time()
	await leaves_the_first_four()
	await eats_what_it_may()
	await can_be_hit_from_the_deck()
	await three_hits()
	await the_hook()
	await stops_and_goes_away()


## A new game with these pieces added to the first four, nothing adrift, no thirst, and someone on the deck.
func fresh(extra: Array[Vector2i]) -> void:
	await open_world()
	clear_the_sea()
	world.drift.process_mode = Node.PROCESS_MODE_DISABLED
	player.needs.process_mode = Node.PROCESS_MODE_DISABLED
	await raft(Deck.FIRST + extra)
	await put_on_deck(Vector3(-0.7, 0, 0.7))
	shark = world.shark
	bites.clear()
	gone.clear()
	said = 0
	struck = 0
	scared = 0
	shark.bit.connect(func(_c: Vector2i) -> void: bites.append(shark.clock))
	shark.tore_off.connect(func(c: Vector2i) -> void:
		bites.append(shark.clock)
		gone.append(c))
	shark.driven_off.connect(func(_p: Player) -> void: scared += 1)
	player.said.connect(func(words: String, _s: float) -> void: said += int(words == Shark.WARNING))
	player.struck.connect(func(_c: Node) -> void: struck += 1)


## Lets the game run until something is so. Gives up after this many seconds.
func until(what: Callable, limit: float) -> bool:
	for i in int(limit * 60.0):
		if what.call():
			return true
		await get_tree().physics_frame
	return what.call()


func is_now(s: Shark.State) -> bool:
	return shark.state == s


## Long enough for a press or a turn of the head to count. These tests also work at two pictures a second.
func a_moment() -> void:
	for i in 2:
		await get_tree().process_frame
	await ticks(2)


## False when there are so few pictures a second that nobody could be quick.
func quick() -> bool:
	return get_process_delta_time() < 0.1


## Looks at a spot on its body, stabs with a real press of F, and says whether it went in.
func stab(where: Vector3) -> bool:
	var before := struck
	look_at_spot(shark.global_transform * where)
	await a_moment()
	look_at_spot(shark.global_transform * where)
	key(KEY_F, true)
	await until(func() -> bool: return struck > before, 0.7)
	key(KEY_F, false)
	return struck > before


## Skips the waiting: it turns up, comes in close and goes for the raft as soon as it can.
func attack() -> bool:
	bites.clear()
	shark.clock = maxf(shark.clock, 300.0)
	if is_now(Shark.State.AWAY):
		shark.set("_until", 0.0)
		await until(is_now.bind(Shark.State.CIRCLE), 1.0)
	await until(func() -> bool: return is_now(Shark.State.LINE_UP) or (is_now(Shark.State.CIRCLE) and far_out() < ship.deck.half.length() + 12.0), 25.0)
	if is_now(Shark.State.CIRCLE):
		shark.set("_until", 0.0)
	return await until(is_now.bind(Shark.State.CHARGE), 45.0)


## Makes the chewed pieces good, so that the next attack starts from nothing.
func mend() -> void:
	for cell in ship.deck.floors:
		ship.deck.floors[cell].bites = 0
		ship.deck.floors[cell].refresh()


func far_out() -> float:
	var d := shark.global_position - ship.to_global(Vector3(ship.deck.middle.x, 0, ship.deck.middle.y))
	return Vector2(d.x, d.z).length()


## Stands the player by the edge it is coming for. "back" is how far from the edge, "along" how far to one side.
func stand_by(back: float, along: float) -> void:
	var cell: Vector2i = shark.get("_cell")
	var side: Vector2i = shark.get("_side")
	var out := Vector3(side.x, 0, side.y)
	var at := Deck.centre_of(cell) + out * (Deck.CELL * 0.5 - back) + Vector3(-side.y, 0, side.x) * along
	player.go_home(Transform3D(Basis.IDENTITY, ship.to_global(at + Vector3.UP * 0.05)))


# ---------------------------------------------------------------- the tests

func comes_on_time() -> void:
	await fresh([Vector2i(1, 0), Vector2i(1, -1), Vector2i(-1, 1)])
	var when := {}
	shark.seen.connect(func() -> void: when["seen"] = when.get("seen", shark.clock))
	var here := 0 # steps spent circling close by
	var showing := 0
	var out := 0.0
	var tallest := 0.0
	var near := 99.0
	var far := 0.0
	var fastest_turn := 0.0
	var before := shark.global_basis
	var arrived := false
	while shark.clock < 96.0:
		await get_tree().physics_frame
		if is_now(Shark.State.CIRCLE):
			arrived = arrived or far_out() < 14.5
			if arrived:
				here += 1
				var tip := shark.global_transform * FIN_TIP
				var up: float = tip.y - float(sea.call("height_at", tip.x, tip.z))
				tallest = maxf(tallest, up)
				if up > 0.15:
					showing += 1
					out += up
				near = minf(near, far_out())
				far = maxf(far, far_out())
				fastest_turn = maxf(fastest_turn, before.get_rotation_quaternion().angle_to(shark.global_basis.get_rotation_quaternion()))
		before = shark.global_basis
	check("its fin first shows after about a minute", when.get("seen", 0.0) > 52.0 and when.get("seen", 0.0) < 72.0, "%.0f s" % when.get("seen", 0.0))
	check("it circles where you can see it", near > 7.5 and far < 16.0 and here > 600, "%.1f to %.1f m out for %.0f s" % [near, far, here / 60.0])
	check("the fin stands well out of the water", showing > here * 0.6 and absf(out / maxi(showing, 1) - 0.35) < 0.08 and tallest < 0.6, "%.2f m on average, %.0f%% of the time" % [out / maxi(showing, 1), 100.0 * showing / maxi(here, 1)])
	check("it turns smoothly", rad_to_deg(fastest_turn) * 60.0 < 130.0, "at most %.0f degrees a second" % (rad_to_deg(fastest_turn) * 60.0))
	check("nothing has been bitten", bites.is_empty() and ship.deck.floors.size() == 7)


func leaves_the_first_four() -> void:
	await fresh([])
	shark.clock = 290.0
	shark.set("_until", 0.0)
	var worst := Shark.State.AWAY
	for visit in 2:
		await until(is_now.bind(Shark.State.CIRCLE), 1.0)
		for i in 60 * 55:
			await get_tree().physics_frame
			if shark.state in [Shark.State.LINE_UP, Shark.State.CHARGE, Shark.State.BITE]:
				worst = shark.state
			if is_now(Shark.State.AWAY):
				shark.set("_until", 0.0)
				break
	check("a raft of only the first four pieces is left alone", worst == Shark.State.AWAY and bites.is_empty() and ship.deck.floors.size() == 4)


## One of each: empty, a locker with something in it, a net, a guard and a bunk. It should take the first two over a few
## visits, the plain one first, and never touch the last three or the pieces round the mast.
func eats_what_it_may() -> void:
	const PLAIN := Vector2i(1, 0)
	const NET := Vector2i(0, -2)
	const LOCKER := Vector2i(-1, 1)
	const GUARDED := Vector2i(1, -1)
	const BUNK := Vector2i(-2, -1)
	await fresh([PLAIN, LOCKER, GUARDED, BUNK])
	ship.deck.add_floor(&"net", NET)
	ship.deck.guard(GUARDED)
	ship.deck.add_thing(&"bunk", BUNK, 0)
	var locker: Locker = ship.deck.add_thing(&"locker", LOCKER, 0)
	locker.goods[&"timber"] = 7
	locker.goods[&"rope"] = 3
	var warned: Array[float] = []
	var gaps: Array[float] = []
	var planks := 0
	var bag := {}
	for n in 2:
		var before := world.drift.all.size()
		if not await attack():
			break
		var started := shark.clock
		await until(func() -> bool: return not (shark.state in [Shark.State.CHARGE, Shark.State.BITE]), 14.0)
		if bites.size() == 3:
			warned.append(bites[0] - started)
			gaps.append(bites[1] - bites[0])
			gaps.append(bites[2] - bites[1])
		for f in world.drift.all.slice(before):
			planks += int(f.kind == &"plank" and f.loot.get(&"timber", 0) == 1)
			if f.is_bag():
				bag = f.loot
		await until(is_now.bind(Shark.State.AWAY), 16.0)
	print("  took %s, warned %s, gaps %s" % [gone, warned, gaps])
	check("it takes the pieces it may, one at a time, and the locker last", gone == [PLAIN, LOCKER], str(gone))
	check("you get about three seconds to reach the edge", not warned.is_empty() and warned.min() > 2.6 and warned.max() < 4.6, "%.1f to %.1f s from the start of its run to the first bite" % [warned.min(), warned.max()] if not warned.is_empty() else "")
	check("three bites, with time to act in between", gaps.size() == 4 and gaps.min() > shark.bite_gap - 0.1 and gaps.max() < shark.bite_gap + 0.1, str(gaps))
	check("planks float off", planks == 4, "%d" % planks)
	check("what was in the locker waits in a bag", int(bag.get(&"timber", 0)) == 7 and int(bag.get(&"rope", 0)) == 3, str(bag))
	check("the words come twice at most", said == 2, "%d times in %d attacks" % [said, gone.size()])
	var left_alone := not await attack()
	check("nets, guarded pieces, bunks and the first four are left alone", left_alone and ship.deck.floors.size() == 7 and ship.deck.floors.has(NET) and ship.deck.floors.has(GUARDED) and ship.deck.floors.has(BUNK))


## Stands someone at the edge and has them press F, from close to the edge and further back, to both sides.
func can_be_hit_from_the_deck() -> void:
	await fresh([Vector2i(1, 0), Vector2i(1, -1), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1)])
	player.hands.give(&"spear")
	var landed := 0
	var missed := ""
	var spots: Array[Vector2] = [Vector2(0.3, 0.0), Vector2(0.6, 0.6), Vector2(0.9, -0.6), Vector2(1.2, 0.0)]
	for spot in spots:
		if not await attack():
			missed += " no attack"
			continue
		var cell: Vector2i = shark.get("_cell")
		stand_by(spot.x, spot.y)
		await until(func() -> bool: return bites.size() >= 1, 8.0)
		await ticks(12)
		if await stab(Vector3(0, 0.1, -0.7)) and is_now(Shark.State.BACK_OFF) and ship.deck.floors.has(cell):
			landed += 1
		else:
			missed += " %s" % spot
		shark.leave(0.0)
		mend()
	check("a stab from the deck reaches it, and it lets go at once", landed == spots.size(), "%d of %d.%s" % [landed, spots.size(), missed])
	await how_much_can_be_reached()


## While it holds on: from how much of the deck near it, and how far off its middle, does a stab still land?
func how_much_can_be_reached() -> void:
	await attack()
	await until(func() -> bool: return bites.size() >= 1, 10.0)
	await ticks(20)
	var side: Vector2i = shark.get("_side")
	var out := Vector3(side.x, 0, side.y)
	var across := Vector3(-side.y, 0, side.x)
	var edge := Deck.centre_of(shark.get("_cell")) + out * Deck.CELL * 0.5
	var aims := {"head": Vector3(0, 0.1, -1.0), "back": Vector3(0, 0.15, -0.3), "fin": Vector3(0, 0.55, 0.05)}
	var tally := {}
	var row := ""
	for back: float in [0.2, 0.5, 0.8, 1.1, 1.4, 1.8]:
		row += "\n    %.1f m from the edge:" % back
		for along: float in [-1.5, -1.0, -0.5, 0.0, 0.5, 1.0, 1.5]:
			var eye := ship.to_global(edge - out * back + across * along + Vector3.UP * 1.62)
			var marks := ""
			for a: String in aims:
				var aim: Vector3 = shark.global_transform * (aims[a] as Vector3)
				if shark.touched_by(eye, eye + (aim - eye).normalized() * SpearTool.REACH, 0.30):
					marks += a[0]
					if back <= 1.1 and absf(along) <= 1.0:
						tally[a] = tally.get(a, 0) + 1
			row += "  %-3s" % (marks if marks != "" else ".")
	print("  h, b and f are the head, back and fin within reach of a spear, from 1.5 m left to 1.5 m right of it" + row)
	check("its head is within reach from anywhere near", tally.get("head", 0) == 20, "%d of 20 places" % tally.get("head", 0))
	check("and mostly its back too", tally.get("back", 0) >= 12, "%d of 20 places" % tally.get("back", 0))


func three_hits() -> void:
	await fresh([Vector2i(1, 0), Vector2i(1, -1)])
	player.hands.give(&"spear")
	var let_go_after: Array[float] = []
	for n in 3:
		if not await attack():
			break
		stand_by(0.7, 0.2)
		await until(func() -> bool: return is_now(Shark.State.BITE) and shark.get("_hold") >= 1.0, 8.0)
		await ticks(5)
		if await stab(Vector3(0, 0.1, -0.7)):
			let_go_after.append(0.0 if not is_now(Shark.State.BITE) else 1.0)
		if n < 2:
			await until(is_now.bind(Shark.State.CIRCLE), 12.0)
	check("one hit makes it let go", let_go_after == [0.0, 0.0, 0.0] and ship.deck.floors.size() == 6)
	check("a quick hit saves the boards", bites.is_empty() or not quick())
	check("three hits and it has had enough", struck == 3 and scared == 1, "%d hits, sent off %d times" % [struck, scared])
	var gave_up := shark.clock
	await until(is_now.bind(Shark.State.AWAY), 16.0)
	var went := shark.clock
	var back := await until(func() -> bool: return not is_now(Shark.State.AWAY), shark.scared_for.y + 5.0)
	check("then it stays away for a good while", back and went - gave_up < 15.0 and shark.clock - went > shark.scared_for.x - 12.0 and shark.clock - went < shark.scared_for.y + 2.0, "gone after %.0f s, back after %.0f s" % [went - gave_up, shark.clock - went])


## A hook on the nose. It counts for nothing in the end, but it does make it let go.
func the_hook() -> void:
	await fresh([Vector2i(1, 0), Vector2i(1, -1)])
	await tap(KEY_1)
	await attack()
	stand_by(1.0, 0.0)
	await until(func() -> bool: return is_now(Shark.State.BITE) and shark.get("_hold") >= 1.0, 8.0)
	look_at_spot(shark.global_transform * Vector3(0, 0.1, -0.6))
	key(KEY_F, true)
	await a_moment()
	await ticks(8)
	look_at_spot(shark.global_transform * Vector3(0, 0.0, -0.6))
	key(KEY_F, false)
	var off := await until(is_now.bind(Shark.State.BACK_OFF), 1.0)
	check("a hook startles it", off and shark.hits == 0 and ship.deck.floors.size() == 6)
	check("and it thinks again before it comes back", await until(is_now.bind(Shark.State.CIRCLE), 8.0))


func stops_and_goes_away() -> void:
	await fresh([Vector2i(1, 0), Vector2i(1, -1)])
	await attack()
	await until(is_now.bind(Shark.State.BITE), 8.0)
	await tap(KEY_ESCAPE)
	await a_moment()
	var was := shark.clock
	var at := shark.global_position
	await seconds(4.0)
	check("the menu stops it", get_tree().paused and shark.clock == was and shark.global_position == at)
	await tap(KEY_ESCAPE)
	await seconds(0.5)
	check("and closing the menu lets it go on", not get_tree().paused and shark.clock > was)
	shark.leave(30.0)
	was = shark.clock
	await ticks(1)
	var p := shark.global_position
	check("resting sends it away at once", is_now(Shark.State.AWAY) and not shark.visible and not shark.touched_by(p + Vector3.UP, p - Vector3.UP, 0.5))
	await until(func() -> bool: return not is_now(Shark.State.AWAY), 40.0)
	check("for as long as it was told", absf(shark.clock - was - 30.0) < 0.5, "%.1f s" % (shark.clock - was))
	var kept := shark.pack()
	shark.unpack({"clock": 1234.5, "said": 2.0})
	check("it can be saved and brought back", kept.has("clock") and shark.clock == 1234.5 and shark.pack() == {"clock": 1234.5, "said": 2})
