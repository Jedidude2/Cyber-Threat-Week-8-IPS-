extends "res://workshop/tests/test_kit.gd"
## Showing what you have found, with real presses: small fish into a tank and out again, three tanks that join up, the cabinet
## both ways, the pond in the lagoon with its gate, and all of it saved.

const HOME := Vector3(-27, 0, -50)

var crew: Crew
var loose: Loose


func _init() -> void:
	peaceful = true


func run() -> void:
	crew = Crew.of(player)
	loose = Loose.of(player)
	await raft(6, 6)
	await a_tank()
	await joined_tanks()
	await tanks_saved()
	await a_cabinet()
	await a_full_cabinet()
	await cabinet_saved()
	await on_land()
	await building_the_pond()
	await big_fish_in_the_pond()
	await the_gate()
	await pond_saved()


func empty_hands() -> void:
	let_go()
	if player.carrying:
		player.hand_over().queue_free()
	await ticks(3)


func tank_at(x: int) -> FishTank:
	return ship.deck.floors[Vector2i(x, -1)].thing as FishTank


## Stands in front of the tank on this piece and looks into it.
func before_tank(x: int) -> void:
	await put_on_deck(Vector3((x + 0.5) * 1.5, 0, -0.02), 0.0)
	look_at_spot(ship.to_global(Vector3((x + 0.5) * 1.5, 0.95, -1.05)))
	await ticks(8)


## What the screen says somebody can do.
func words() -> String:
	var hud := player.hud as Hud
	return hud.use_label.text if hud.use_label.visible else ""


func press_use() -> void:
	await tap(KEY_E)
	await ticks(6)


# ---------------------------------------------------------------- tanks

func a_tank() -> void:
	check("the tank can be made", Catalogue.is_open(&"tank", crew) and Catalogue.is_open(&"cabinet", crew))
	ship.deck.add_thing(&"tank", Vector2i(-1, -1), 0)
	await ticks(4)
	var tank := tank_at(-1)
	check("one tank has both its ends", tank._left.visible and tank._right.visible)
	await before_tank(-1)
	check("an empty one says so", words().contains("empty tank"), words())
	var tub := loose.drop(&"fish_bucket", Transform3D(Basis.IDENTITY, ship.to_global(Vector3(1.5, 0.5, 2.0)))) as FishBucket
	tub.put_fish({"kind": &"blue_tang", "kilos": 0.35, "by": 0})
	player.take_up(tub)
	await ticks(10)
	check("with a fish in the tub it says pour", words().contains("Pour the blue tang in"), words())
	await press_use()
	check("a small fish goes from the tub into the tank", tank.fish.size() == 1 and tub.fish.is_empty() and tank._swimmers.size() == 1)
	check("and the tub is still in your arms", player.carrying == tub)
	await seconds(3.0)
	var at := tank._swimmers[0].position
	check("it swims about inside", tank.water().grow(0.02).has_point(at), str(at))
	tub.full = true
	await ticks(4)
	check("an empty tub scoops", words().contains("Scoop up the blue tang"), words())
	await press_use()
	check("and takes it out again", tank.fish.is_empty() and tub.fish.get("kind") == &"blue_tang" and tank._swimmers.is_empty())
	await press_use()
	check("and back in", tank.fish.size() == 1)
	await empty_hands()
	BigFish.hand_to(player, {"kind": &"clownfish", "kilos": 0.04, "by": 1})
	await ticks(8)
	await press_use()
	check("one straight from your hand works too", tank.fish.size() == 2 and player.carrying == null, words())
	await ticks(10)
	look_at_spot(tank._swimmers[1].global_position)
	await ticks(6)
	check("look at a fish and you can read its name and weight", words().contains("Clown anemonefish, 40 g") or words().contains("Blue tang, 350 g"), words())
	for i in 300: # the one that has just gone in needs a moment
		if tank._swimmers.all(func(f: LiveFish) -> bool: return f._scared <= 0.0):
			break
		await ticks(1)
	await press_use()
	check("empty hands feed them, and they come for it", tank._swimmers.any(func(f: LiveFish) -> bool: return f._asked > 1.0) and (tank.get_node(^"Food") as CPUParticles3D).emitting)
	BigFish.hand_to(player, {"kind": &"trevally", "kilos": 18.0, "by": 0})
	await ticks(8)
	check("a trevally is too big", words().contains("needs a pond"), words())
	await press_use()
	check("and stays in your arms", player.carrying is BigFish and tank.fish.size() == 2)
	await empty_hands()


func joined_tanks() -> void:
	ship.deck.add_thing(&"tank", Vector2i(1, -1), 0)
	await ticks(4)
	check("two with a gap are two tanks", tank_at(-1)._run.size() == 1 and tank_at(1)._run.size() == 1)
	ship.deck.add_thing(&"tank", Vector2i(0, -1), 0)
	await ticks(4)
	var a := tank_at(-1)
	var c := tank_at(1)
	check("the one between joins them up", a._run.size() == 3 and c._run == a._run)
	check("only the outside ends are left", a._left.visible and not a._right.visible and not tank_at(0)._left.visible and not tank_at(0)._right.visible and c._right.visible)
	check("the water runs right through", absf(a.water().size.x - 4.4) < 0.05, "%.2f m" % a.water().size.x)
	for i in 14:
		c.put_fish({"kind": [&"clownfish", &"butterflyfish", &"mandarinfish"][i % 3], "kilos": 0.05, "by": 0})
	await seconds(12.0)
	var low := INF
	var high := -INF
	for f in a._swimmers:
		low = minf(low, f.position.x)
		high = maxf(high, f.position.x)
	check("the fish use all of it", a._swimmers.size() == 16 and high - low > 1.6, "%d fish over %.1f m" % [a._swimmers.size(), high - low])
	c.put_fish({"kind": &"clownfish", "kilos": 0.05, "by": 0})
	c.put_fish({"kind": &"clownfish", "kilos": 0.05, "by": 0})
	check("three tanks hold eighteen", not c.put_fish({"kind": &"clownfish", "kilos": 0.05, "by": 0}) and a.all_fish().size() == 18)
	var had := tank_at(0).fish.size()
	ship.deck.remove_thing(Vector2i(0, -1))
	await seconds(0.6)
	var out := loose.all().filter(func(n: Carried) -> bool: return n is BigFish)
	check("take the middle one away and its fish are on the deck", had > 0 and out.size() == had, "%d of %d" % [out.size(), had])
	check("and there are two tanks again", a._run.size() == 1 and c._run.size() == 1 and a._right.visible and c._left.visible)
	for f: Node in out:
		f.queue_free()
	await ticks(3)


func tanks_saved() -> void:
	var before := tank_at(-1).fish.size()
	var kept: Variant = JSON.parse_string(JSON.stringify(ship.deck.pack()))
	ship.deck.unpack(Saves.clean_deck(kept, false))
	await ticks(6)
	var tank := tank_at(-1)
	check("tanks and their fish are saved", tank.fish.size() == before and before > 0 and tank._swimmers.size() == before, "%d fish" % before)
	check("nothing is left lying about", loose.all().filter(func(n: Carried) -> bool: return n is BigFish).is_empty())
	tank.unpack({"fish": [{"kind": "dragon"}, 4, {"kind": "trevally", "kilos": 18.0}, {"kind": "clownfish"}], "look": 99})
	check("a damaged save does no harm", tank.fish.size() == 1 and tank.look == 2)
	ship.deck.remove_thing(Vector2i(-1, -1))
	ship.deck.remove_thing(Vector2i(1, -1))
	await seconds(0.5)
	for n in loose.all():
		n.queue_free()


# ---------------------------------------------------------------- the cabinet

var cabinet: TrophyCabinet


func before_cabinet() -> void:
	await put_on_deck(Vector3(0.75, 0, 0.25), 0.0)
	look_at_spot(cabinet.global_position + Vector3(0, 0.95, -0.5))
	await ticks(8)


func a_cabinet() -> void:
	ship.deck.add_thing(&"cabinet", Vector2i(0, -1), 0)
	cabinet = ship.deck.floors[Vector2i(0, -1)].thing as TrophyCabinet
	await put_on_deck(Vector3(-3.5, 0, 3.5), 0.0)
	await seconds(1.0)
	check("its doors are shut when nobody is there", absf(cabinet._left_door.rotation.y) < 0.05)
	await before_cabinet()
	await seconds(1.5)
	check("and open when somebody comes", cabinet._left_door.rotation.y < -1.3 and cabinet._right_door.rotation.y > 1.3)
	look_at_spot(cabinet.global_transform * TrophyCabinet._place(&"brass_compass").origin)
	await ticks(6)
	check("an empty place gives its hint", words().contains("Where a ship is steered from"), words())
	var compass := loose.drop(&"treasure_brass_compass", Transform3D(Basis.IDENTITY, ship.to_global(Vector3(0.75, 0.4, 0.9))))
	await seconds(0.8)
	player.yaw = PI
	look_at_spot(compass.global_position)
	await ticks(6)
	await press_use()
	check("pick up a treasure", player.carrying == compass, words())
	check("the crew knows it is found", crew.treasure.has(&"brass_compass"))
	await seconds(3.5)
	look_at_spot(cabinet.global_position + Vector3(0, 0.95, -0.5))
	await ticks(8)
	check("it can go in its place", words().contains("Put the brass compass in its place"), words())
	await press_use()
	check("and there it stands", cabinet.treasure == ([&"brass_compass"] as Array[StringName]) and player.carrying == null and cabinet._models[&"brass_compass"].get_meta(&"real"))
	look_at_spot(cabinet.global_transform * TrophyCabinet._place(&"brass_compass").origin)
	await ticks(6)
	check("look at it to take it out", words().contains("Take the brass compass out"), words())
	await press_use()
	check("it is in your hand again", player.carrying is TreasureItem and cabinet.treasure.is_empty())
	await seconds(0.8)
	await press_use()
	check("and back in", cabinet.treasure.size() == 1)


func a_full_cabinet() -> void:
	for id: StringName in Treasures.ALL:
		if cabinet.treasure.has(id):
			continue
		var thing := loose.drop(StringName("treasure_" + id), Transform3D(Basis.IDENTITY, ship.to_global(Vector3(0.75, 0.9, 0.9))))
		player.take_up(thing)
		await ticks(6)
		await press_use()
	check("all eight go in", cabinet.treasure.size() == 8 and cabinet.get_node(^"Plate").visible, str(cabinet.treasure))
	player.pockets.goods.clear()
	give({&"old_coin": 12, &"shark_tooth": 2})
	look_at_spot(cabinet.to_global(Vector3(0.28, 1.31, -0.5)))
	await ticks(6)
	check("coins and teeth go in the dishes", words().contains("Put in") and words().contains("12 old coin"), words())
	await press_use()
	check("they are out of your pockets and in there", cabinet.goods.get(&"old_coin") == 12 and player.pockets.goods.get(&"old_coin", 0) == 0 and cabinet.get_node(^"Coins").visible)
	await press_use()
	check("and out again", player.pockets.goods.get(&"old_coin", 0) == 12 and cabinet.goods.is_empty())
	await press_use()
	crew.caught(&"lionfish", 1.1, player)
	await seconds(0.4)
	check("the cards show the heaviest", (cabinet.get_node(^"Cards/Lionfish/Weight") as Label3D).text == "1.1 kg", (cabinet.get_node(^"Cards/Lionfish/Weight") as Label3D).text)
	check("and nothing for a fish nobody has caught", (cabinet.get_node(^"Cards/MaoriWrasse/Weight") as Label3D).text == "")


## Treasure that lies about on the raft. More of it waits under the reef and in the wreck.
func treasure_here() -> Array:
	return loose.all().filter(func(n: Carried) -> bool: return n is TreasureItem and n.global_position.distance_to(ship.global_position) < 15.0)


func cabinet_saved() -> void:
	var kept: Variant = JSON.parse_string(JSON.stringify(ship.deck.pack()))
	ship.deck.unpack(Saves.clean_deck(kept, false))
	await seconds(0.4)
	cabinet = ship.deck.floors[Vector2i(0, -1)].thing as TrophyCabinet
	check("the cabinet is saved", cabinet.treasure.size() == 8 and cabinet.goods.get(&"old_coin") == 12)
	check("without a second set of treasure on the deck", treasure_here().is_empty(), str(treasure_here()))
	ship.deck.remove_thing(Vector2i(0, -1))
	await seconds(1.0)
	var out := treasure_here()
	check("take it apart and the treasures are still there", out.size() == 8, "%d" % out.size())
	for n: Node in out:
		n.queue_free()
	await ticks(3)


# ---------------------------------------------------------------- the same in a house on land

func on_land() -> void:
	var land := Land.of(player)
	var at := Vector3(-30.0, 0.0, -54.0)
	at.y = land.ground_at(at) + 0.6
	var plot := land.new_plot(Transform3D(Basis(Vector3.UP, 0.6), at))
	for x in 3:
		plot.deck.add_floor(&"floor", Vector2i(x, 0))
	for x in 2:
		plot.deck.add_thing(&"tank", Vector2i(x, 0), 0)
	(plot.deck.add_thing(&"cabinet", Vector2i(2, 0), 0) as TrophyCabinet).put_in(&"old_dagger")
	await ticks(6)
	var tank := plot.deck.floors[Vector2i(0, 0)].thing as FishTank
	check("tanks join up in a house on land too", tank._run.size() == 2, str(tank._run.size()))
	tank.put_fish({"kind": &"moorish_idol", "kilos": 0.3, "by": 0})
	land.unpack(JSON.parse_string(JSON.stringify(land.pack())))
	await seconds(0.5)
	var things := Land.all_things(player).filter(func(t: Thing) -> bool: return t is FishTank or t is TrophyCabinet)
	check("and are saved there, with what is in them", things.size() == 3 and things.any(func(t: Thing) -> bool: return t is FishTank and (t as FishTank).fish.size() == 1)
			and things.any(func(t: Thing) -> bool: return t is TrophyCabinet and (t as TrophyCabinet).treasure.has(&"old_dagger")), "%d things" % things.size())
	check("and nothing has fallen out", loose.all().filter(func(n: Carried) -> bool: return (n is BigFish or n is TreasureItem) and n.global_position.distance_to(at) < 12.0).is_empty())
	land.unpack({})
	await seconds(0.3)


# ---------------------------------------------------------------- the pond

var pond: Pond


func on_island(x: float, z: float, look: Vector3) -> void:
	let_go()
	var at := HOME + Vector3(x, pond.land.height(Vector2(x, z)) + 0.1, z)
	player.go_home(Transform3D(Basis.IDENTITY, at))
	await seconds(0.6)
	look_at_spot(HOME + look)
	await ticks(8)


func building_the_pond() -> void:
	pond = Pond.of(player)
	check("the lagoon has a mark for a gate", pond != null and not pond.built and pond._mark.visible)
	await on_island(14.9, 27.9, Vector3(16.4, 0.7, 28.2))
	player.pockets.goods.clear()
	await ticks(4)
	check("it says what is missing", words().contains("You still need") and words().contains("10 timber"), words())
	await press_use()
	check("nothing happens without it", not pond.built)
	give({&"timber": 12, &"rope": 5, &"twine": 6})
	await ticks(6)
	await press_use()
	check("with ten timber, four rope and six twine it is built", pond.built and pond._gate.visible and not pond._mark.visible)
	check("and paid for", player.pockets.goods.get(&"timber", 0) == 2 and player.pockets.goods.get(&"rope", 0) == 1 and player.pockets.goods.get(&"twine", 0) == 0, str(player.pockets.goods))
	await seconds(2.0)


func big_fish_in_the_pond() -> void:
	await on_island(10.6, 27.9, Vector3(10.6, 1.75, 26.6))
	BigFish.hand_to(player, {"kind": &"trevally", "kilos": 24.0, "by": 0})
	await ticks(8)
	check("a big fish can go in", words().contains("Let the giant trevally go in the pond"), words())
	await press_use()
	check("and does", pond.fish.size() == 1 and player.carrying == null and pond._swimmers.size() == 1)
	BigFish.hand_to(player, {"kind": &"clownfish", "kilos": 0.04, "by": 0})
	await ticks(8)
	check("a small one is told where it belongs", words().contains("belongs in a tank"), words())
	await empty_hands()
	# straight into the water from the bank
	await on_island(8.2, 23.2, Vector3(12.0, 0.4, 18.0))
	BigFish.hand_to(player, {"kind": &"barracuda", "kilos": 11.0, "by": 1})
	await ticks(8)
	await click()
	await seconds(2.0)
	check("one thrown in from the shore lives there too", pond.fish.size() == 2, "%d in the pond" % pond.fish.size())
	await seconds(12.0)
	var fine := true
	for f in pond._swimmers:
		var deep := pond.land.height(Vector2(f.position.x, f.position.z))
		fine = fine and f.position.y < 0.0 and f.position.y > deep - 0.1 and Vector2(f.position.x - 14.0, f.position.z - 17.0).length() < 7.5
	check("they swim in the lagoon, above its floor", fine, str(pond._swimmers.map(func(f: LiveFish) -> Vector3: return f.position.snappedf(0.1))))
	check("the board shows both", (pond._board.get_node(^"Plates/Plate2") as Node3D).visible and not (pond._board.get_node(^"Plates/Plate3") as Node3D).visible)
	await on_island(10.0, 28.1, Vector3(10.6, 1.75, 26.6))
	look_at_spot((pond._board.get_node(^"Plates/Plate2") as Node3D).global_position)
	await ticks(8)
	check("read one by its board", words().contains("11.0 kg") and words().contains("your mate"), words())
	await press_use()
	check("and net it out", pond.fish.size() == 1 and player.carrying is BigFish and (player.carrying as BigFish).fish.kind == &"barracuda")
	await press_use()
	check("and back", pond.fish.size() == 2, words())


func the_gate() -> void:
	await on_island(13.6, 29.1, Vector3(14.57, 0.9, 29.33))
	check("the gate warns", words().contains("let all 2 fish out"), words())
	await press_use()
	check("the first press only says so", not pond.open and (player.hud as Hud).message.text.contains("Press again"))
	await press_use()
	check("the second one opens it", pond.open)
	await seconds(2.0)
	check("it lifts", pond._door.position.y > 1.2)
	await seconds(14.0)
	check("and they are gone", pond.fish.is_empty() and pond._swimmers.is_empty())
	await press_use()
	check("it shuts again", not pond.open)
	await seconds(2.0)
	check("all the way", pond._door.position.y < 0.05)
	await press_use()
	check("an empty pond needs no warning", pond.open)
	await press_use()


func pond_saved() -> void:
	pond.put_fish({"kind": &"maori_wrasse", "kilos": 60.0, "by": 1})
	pond.put_fish({"kind": &"coral_trout", "kilos": 4.0, "by": 0})
	var kept: Variant = JSON.parse_string(JSON.stringify(pond.pack()))
	pond.unpack({})
	check("an old save has no pond", not pond.built and pond.fish.is_empty() and pond._swimmers.is_empty())
	pond.unpack(kept)
	check("the pond and its fish are saved", pond.built and pond.fish.size() == 2 and pond.fish[0].kind == &"maori_wrasse" and pond.fish[0].by == 1 and pond._swimmers.size() == 2)
	for i in 14:
		pond.put_fish({"kind": &"coral_trout", "kilos": 4.0, "by": 0})
	check("twelve is all it holds", pond.fish.size() == 12)
	pond.unpack({"built": true, "fish": [3, {"kind": "clownfish"}, {"kind": "trevally", "kilos": -5}], "open": "maybe"})
	check("a damaged one does no harm", pond.built and pond.fish.size() <= 1)
