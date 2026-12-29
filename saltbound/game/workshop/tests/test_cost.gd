extends "res://workshop/tests/test_kit.gd"
## How much work the scripts are, with a big raft in busy water. Best run by itself:  ./test.sh cost
## Times are in thousandths of a millisecond. A picture every 60th of a second leaves 16,700 for everything.
## Each script is timed in six goes and the quickest counts, so that other programs don't spoil it.

const LIMIT_STEP := 2500.0 ## for one step of the game, all scripts together
const LIMIT_FRAME := 1200.0 ## and for one picture


func run() -> void:
	await raft(10, 10)
	var kinds: Array[StringName] = [&"still", &"locker", &"bunk"]
	for i in 20:
		var cell := Vector2i(i % 5 * 2 - 5, i / 5 * 2 - 4)
		if ship.deck.floors.has(cell) and ship.deck.floors[cell].thing == null:
			ship.deck.add_thing(kinds[i % 3], cell, i % 4)
	for i in 10:
		ship.deck.add_floor(&"net", Vector2i(-6, i - 5))
	clear_the_sea()
	await put_on_deck(Vector3(0.7, 0, 0.7))
	for i in 60:
		var a := TAU * i / 60.0
		var f := world.drift.make()
		f.global_position = ship.global_position + Vector3(cos(a), 0, sin(a)) * (9.0 + i % 9 * 2.0)
	world.shark.clock = 100.0 # call it up
	world.shark.set("_until", 0.0)
	await seconds(9.0)
	print("  %d things adrift, %d pieces, %d things on deck, the shark is %s" % [world.drift.all.size(), ship.deck.floors.size(), ship.deck.things().size(), "away" if world.shark.state == Shark.State.AWAY else "here"])
	var step := measure(&"_physics_process", "each step of the game")
	var frame := measure(&"_process", "each picture")
	check("a step of the game is cheap enough", step < LIMIT_STEP, "%.2f ms of the 16.7 there are" % (step / 1000.0))
	check("and so is a picture", frame < LIMIT_FRAME, "%.2f ms" % (frame / 1000.0))
	var whole := INF
	for go in 6:
		var t := Time.get_ticks_usec()
		await ticks(48)
		whole = minf(whole, (Time.get_ticks_usec() - t) / 48.0)
	print("  a step and a picture with the engine's own work, but nothing drawn: %.0f" % whole)
	var least := INF
	for go in 6:
		var t := Time.get_ticks_usec()
		for i in 500:
			sea.call("height_at", i * 0.37, i * 0.11)
		least = minf(least, (Time.get_ticks_usec() - t) / 500.0)
	print("  asking for the height of the sea once: %.1f" % least)
	one_time_jobs()


## Jobs that are done in a single step. Any one that takes too long is a hitch you can feel.
func one_time_jobs() -> void:
	var deck := ship.deck
	var spots: Array[Vector2i] = []
	for i in 6:
		spots.append(Vector2i(5, i - 3))
	var jobs := {
		"put a piece on": func(i: int) -> void: deck.add_floor(&"floor", spots[i]),
		"put a thing on it": func(i: int) -> void: deck.add_thing(&"locker", spots[i], 0),
		"would it hang together without a piece": func(i: int) -> void: deck.holds_without(spots[i]),
		"take the piece off again": func(i: int) -> void: deck.remove_floor(spots[i]),
		"bring something in on the current": func(_i: int) -> void: world.drift.make(),
		"get the whole raft ready to be saved": func(_i: int) -> void: deck.pack(),
	}
	var worst := 0.0
	for title: String in jobs:
		var least := INF
		for i in 6:
			var t := Time.get_ticks_usec()
			(jobs[title] as Callable).call(i)
			least = minf(least, Time.get_ticks_usec() - t)
		worst = maxf(worst, least)
		print("    %-40s %6.0f" % [title, least])
	check("no single job makes the game stumble", worst < 5000.0, "%.2f ms at most" % (worst / 1000.0))


## Calls every script's own function a number of times and adds up what each one took.
func measure(what: StringName, title: String) -> float:
	var cost := {}
	var count := {}
	for n in get_tree().root.find_children("*", "", true, false):
		var s := n.get_script() as GDScript
		if s == null or n == self or not n.has_method(what) or s.resource_path.contains("workshop"):
			continue
		if not (n.is_physics_processing() if what == &"_physics_process" else n.is_processing()) or not n.can_process():
			continue
		var name_of := s.resource_path.get_file()
		var least := INF
		for go in 6:
			var t := Time.get_ticks_usec()
			for i in 48: # some things only do their dear work every 12th or 16th step
				n.call(what, 1.0 / 60.0)
			least = minf(least, (Time.get_ticks_usec() - t) / 48.0)
		cost[name_of] = cost.get(name_of, 0.0) + least
		count[name_of] = count.get(name_of, 0) + 1
	var names := cost.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return cost[a] > cost[b])
	var total := 0.0
	for k: String in names:
		total += cost[k]
	print("  %s: %.0f" % [title, total])
	for k: String in names.slice(0, 10):
		print("    %-20s %6.0f   (%d of them, %.1f each)" % [k, cost[k], count[k], cost[k] / count[k]])
	return total
