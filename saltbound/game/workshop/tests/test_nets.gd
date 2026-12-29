extends "res://workshop/tests/test_kit.gd"
## Nets catch what drifts into them. And ten minutes of the current: does it pile up or run dry, and how much of
## each good comes past? Those last numbers are the ones to look at when things cost too much or too little.

var _way: Vector2


func _init() -> void:
	peaceful = true


func run() -> void:
	_way = world.drift.way.normalized()
	world.drift.process_mode = Node.PROCESS_MODE_INHERIT
	world.drift.set_physics_process(false) # nothing new comes, but what is there still drifts
	await nets()
	await ten_minutes()


func nets() -> void:
	await raft(2, 2)
	clear_the_sea()
	ship.deck.add_floor(&"net", Vector2i(-2, -1))
	ship.deck.add_floor(&"net", Vector2i(-2, 0))
	var net := ship.deck.floors[Vector2i(-2, 0)] as CatchNet
	var other := ship.deck.floors[Vector2i(-2, -1)] as CatchNet
	for i in 24:
		var f := world.drift.make([&"plank", &"can", &"rope"][i % 3])
		f.global_position = net.global_position - Vector3(_way.x, 0, _way.y) * (2.0 + i * 0.7) + Vector3(-_way.y, 0, _way.x) * (0.9 * sin(i * 2.0) - 0.7)
		f.settle()
	await seconds(28.0)
	var held := net.held.size() + other.held.size()
	check("nets catch what drifts into them, up to six things each", net.held.size() == CatchNet.ROOM and other.held.size() >= 1 and other.held.size() <= CatchNet.ROOM, "%d and %d" % [net.held.size(), other.held.size()])
	var moved := 0.0
	var from := net.held.map(func(f: Flotsam) -> Vector3: return net.to_local(f.global_position))
	await seconds(4.0)
	for i in net.held.size():
		moved = maxf(moved, net.to_local(net.held[i].global_position).distance_to(from[i]))
	check("what is in a net stays there", moved < 0.001 and net.held.size() + other.held.size() >= held, "moved %.1f mm" % (moved * 1000))
	# empty one by looking at it and pressing the button
	var expect := {}
	for f in net.held:
		for k: StringName in f.loot:
			expect[k] = expect.get(k, 0) + f.loot[k]
	await put_on_deck(Vector3(-0.7, 0, 0.75), PI / 2.0)
	look_at_spot(net.global_position)
	await ticks(4)
	var words := world.hud.use_label.text
	await tap(KEY_E)
	await seconds(1.6)
	check("one press empties a net into your pockets", words.contains("Empty the net") and net.held.is_empty() and same(player.pockets.goods, expect), "[%s] %s" % [words, Catalogue.in_words(player.pockets.goods)])
	# full pockets leave the rest where it is
	player.pockets.goods = {&"timber": 20, &"plastic": 20, &"rope": 20, &"scrap": 20} as Dictionary[StringName, int]
	var before := other.held.size()
	look_at_spot(other.global_position)
	await ticks(4)
	await tap(KEY_E)
	await seconds(1.0)
	check("with full pockets it stays in the net", other.held.size() == before and before > 0)
	player.pockets.goods.clear()
	# losing the net lets everything go again
	var loose := other.held.duplicate()
	ship.deck.remove_floor(Vector2i(-2, -1))
	await seconds(1.0)
	var free := loose.filter(func(f: Variant) -> bool: return is_instance_valid(f) and ((f as Flotsam).state == Flotsam.State.ADRIFT or net.held.has(f))) # the net next to it may get some
	check("when a net goes, what it held drifts on", free.size() == loose.size() and not loose.is_empty(), "%d of %d" % [free.size(), loose.size()])
	await put_on_deck(Vector3(-0.7, 0, 0.75), 0.0)
	key(KEY_A, true)
	await seconds(0.25)
	key(KEY_A, false)
	await seconds(0.5)
	check("you can stand on a net", player.is_on_floor() and Deck.cell_at(on_deck()) == Vector2i(-2, 0), "%s" % on_deck())


func same(a: Dictionary, b: Dictionary) -> bool:
	for k: StringName in Catalogue.GOODS:
		if int(a.get(k, 0)) != int(b.get(k, 0)):
			return false
	return true


## Leave it running and look in every second. How much comes past, and does it pile up or run out?
## Two nets hang on the side the current comes from, and get emptied before they are full.
func ten_minutes() -> void:
	await open_world()
	world.drift.process_mode = Node.PROCESS_MODE_INHERIT
	await raft(3, 3)
	var hung: Array[CatchNet] = []
	for y: int in [-1, 0]:
		ship.deck.add_floor(&"net", Vector2i(-2, y))
		hung.append(ship.deck.floors[Vector2i(-2, y)])
	world.drift._ready() # the things it begins with, which a peaceful test sweeps away
	var fewest := 999
	var most := 0
	var dry := 0.0
	var driest := 0.0
	var seen := {}
	var goods := {}
	var within := {}
	var netted := {}
	var in_nets := 0
	var minutes := 10.0
	for t in roundi(minutes * 60):
		await seconds(1.0)
		var here := 0
		for f in world.drift.all:
			if not is_instance_valid(f):
				continue
			var d := f.global_position.distance_to(ship.global_position)
			if d < 20.0:
				here += 1
				if not within.has(f.get_instance_id()):
					within[f.get_instance_id()] = true
					seen[f.kind] = seen.get(f.kind, 0) + 1
					count(goods, f.loot)
		for net in hung:
			if net.held.size() >= 3:
				for f in net.held:
					in_nets += 1
					count(netted, f.loot)
					f.state = Flotsam.State.TAKEN
					f.queue_free()
				net.held.clear()
		dry = 0.0 if here > 0 else dry + 1.0
		driest = maxf(driest, dry)
		fewest = mini(fewest, world.drift.get_child_count())
		most = maxi(most, world.drift.get_child_count())
	print("  within reach of a throw, each minute:  %s   %s" % [rates(goods, minutes), seen])
	print("  two nets on the side it comes from, each minute:  %s   (%.1f things)" % [rates(netted, minutes), in_nets / minutes])
	check("the current never piles up and never runs out", fewest > 8 and most < 70, "between %d and %d things in the water" % [fewest, most])
	check("there is always something coming within reach", driest < 25.0, "longest wait %.0f s" % driest)
	check("enough of everything comes past to build with", goods.get(&"timber", 0) > 60 and goods.get(&"plastic", 0) > 60 and goods.get(&"rope", 0) > 25 and goods.get(&"scrap", 0) >= 4, str(goods))
	check("nets help, but don't do all the work", in_nets / minutes > 0.5 and in_nets / minutes < 5.0)


func count(into: Dictionary, loot: Dictionary) -> void:
	for k: StringName in loot:
		into[k] = into.get(k, 0) + loot[k]


func rates(goods: Dictionary, minutes: float) -> String:
	var out: Array[String] = []
	for k in Catalogue.GOODS:
		out.append("%s %.1f" % [k, goods.get(k, 0) / minutes])
	return ", ".join(out)
