extends "res://workshop/tests/test_kit.gd"
## Thieves at the visitors' berth, in the real town: the watch warns you, somebody comes when nobody is near, and you can catch them
## and have it all back. Nobody comes to a berth of your own.

var thieves: NightThieves
var moor: Mooring
var locker: Locker


func _init() -> void:
	peaceful = true


func run() -> void:
	thieves = NightThieves.of(world)
	moor = Mooring.of(world)
	check("they are in the game", thieves != null and moor != null)
	await raft(4, 4)
	for t in ship.deck.things():
		ship.deck.take_out(t)
	locker = ship.deck.add_thing(&"locker", Vector2i(1, 1), 0) as Locker
	locker.goods.clear()
	locker.put(&"timber", 20)
	locker.put(&"rope", 8)
	Weather.hour = 12.0
	var berth := Jobs.of(world).spot(&"Berth").origin
	var out := TownPlace.of(world).global_basis.z
	ship.put_at(Vector2(berth.x + out.x * 4.0, berth.z + out.z * 4.0), TownPlace.of(world).global_rotation.y)
	await put_on_deck(Vector3.ZERO)
	moor.tie_up(0)
	await seconds(9.0)
	check("tied up at the visitors' berth", thieves.is_open())
	await seconds(1.0)
	check("by day nobody says a thing", not thieves.warned)
	Weather.hour = 18.0
	await seconds(1.0)
	check("in the evening the watch warns you", thieves.warned)
	Weather.hour = 23.5
	thieves.peace_until = 0.0
	await seconds(22.0)
	check("nobody comes while you are aboard", thieves.thief == null)
	await he_gets_away()
	await caught_at_it()
	thieves.peace_until = 0.0
	moor.at = &"OwnBerth"
	moor.state = Mooring.State.TIED
	check("and nobody steals at your own berth", not thieves.is_open())


func away_to(at: Vector3) -> void:
	player.go_home(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.1))
	await seconds(0.5)


func he_gets_away() -> void:
	await away_to(Jobs.of(world).spot(&"Locker_3").origin)
	var clock := 0.0
	while thieves.thief == null and clock < 60.0: # the dice say when
		await seconds(0.5)
		clock += 0.5
		if clock > 18.0:
			thieves.set("_rolled", false)
	check("somebody comes once you are away", thieves.thief != null, "after %.0f s" % clock)
	if thieves.thief == null:
		return
	var low := 9.0
	var on_deck_for := 0.0
	clock = 0.0
	while is_instance_valid(thieves.thief) and clock < 150.0:
		await seconds(0.25)
		clock += 0.25
		if is_instance_valid(thieves.thief):
			low = minf(low, thieves.thief.global_position.y)
			on_deck_for += 0.25 if thieves.thief.on == ship else 0.0
	check("they walk aboard and off again", on_deck_for > 8.0 and low > 0.1, "%.0f s on deck, %.0f s in all, lowest %.2f" % [on_deck_for, clock, low])
	check("some of the plain goods are gone", locker.goods.get(&"timber", 0) < 20 and not thieves.missing.is_empty(), "%s, gone %s" % [locker.goods, thieves.missing])
	await put_on_deck(Vector3.ZERO)
	await seconds(1.0)
	check("you find out when you come back", thieves.missing.is_empty())


func caught_at_it() -> void:
	locker.goods.clear()
	locker.put(&"timber", 20)
	await away_to(Jobs.of(world).spot(&"Locker_3").origin)
	check("sent for another one", thieves.send())
	var t := thieves.thief
	var clock := 0.0
	while is_instance_valid(t) and not t.loaded and clock < 90.0:
		await seconds(0.25)
		clock += 0.25
	check("they have your timber", is_instance_valid(t) and t.loaded and locker.goods.get(&"timber", 0) < 20, "%s" % [thieves.loot])
	var took := int(thieves.loot.get(&"timber", 0))
	player.go_home(Transform3D(Basis.IDENTITY, t.global_position + Vector3(0.9, 0.2, 0.6)))
	for i in 40:
		look_at_spot(t.global_position + Vector3.UP * 1.1)
		await ticks(1)
		if i > 3 and player.hud.use_label.visible and player.hud.use_label.text.contains("Grab"):
			break
	await tap(KEY_E)
	await ticks(6)
	check("E, and you have them", t.doing == &"caught", player.hud.use_label.text)
	var sacks := get_tree().get_nodes_in_group(&"loose").filter(func(n: Node) -> bool: return n is Sack)
	check("and all of it back", sacks.size() == 1 and int((sacks[0] as Sack).goods.get(&"timber", 0)) == took, "%s of %d" % [(sacks[0] as Sack).goods if sacks.size() else {}, took])
	await seconds(1.0) # two may grab at once, so the button waits a moment
	look_at_spot(t.global_position + Vector3.UP * 1.2)
	await ticks(6)
	await tap(KEY_E)
	await seconds(0.5)
	check("E once more hands them over", Tales.of(world).handed_over == 1, player.hud.use_label.text)
	clock = 0.0
	while is_instance_valid(t) and clock < 60.0:
		await seconds(0.5)
		clock += 0.5
	check("the watch comes and takes them away", not is_instance_valid(t), "%.0f s" % clock)
	check("and it is quiet for a long time", thieves.peace_until > NightThieves.now() + 100.0)
