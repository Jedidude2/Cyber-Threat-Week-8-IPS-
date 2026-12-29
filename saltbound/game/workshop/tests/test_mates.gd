extends "res://workshop/tests/test_split.gd"
## Two people at the same thing.

func run() -> void:
	get_tree().root.size = Vector2i(1280, 720)
	seats = world.get_node("Screen/Seats")
	controls.claim(0)
	await press(JOY_BUTTON_RIGHT_SHOULDER, 0)
	await join()
	check("there are two of them", two != player and world.players.size() == 2)
	ship.deck.add_floor(&"floor", Vector2i(1, 0))
	ship.deck.add_floor(&"floor", Vector2i(1, -1))
	await side_by_side()
	await locker()
	await tiller()
	await one_bunk()
	await crab_and_trade()


func total(box: Locker, kind: StringName) -> int:
	return player.pockets.goods.get(kind, 0) + two.pockets.goods.get(kind, 0) + box.goods.get(kind, 0)


func locker() -> void:
	var box := ship.deck.add_thing(&"locker", Vector2i(1, 0), 0) as Locker
	player.pockets.goods.clear()
	two.pockets.goods.clear()
	box.put(&"timber", 40)
	await seconds(0.3)
	box.use(player)
	box.use(two)
	await seconds(0.6)
	var a := player.hud.get_node("BagScreen") as BagScreen
	var b := two.hud.get_node("BagScreen") as BagScreen
	check("both have the locker open", a.open and b.open)
	a.page().press(&"third")
	b.page().press(&"main")
	b.page().press(&"third")
	await seconds(0.4)
	check("nothing doubled or lost when both take", total(box, &"timber") == 40, "%d" % total(box, &"timber"))
	box.put(&"rope", 5)
	world.go_out()
	await seconds(0.5)
	check("the other leaves with it open", world.players.size() == 1 and a.open)
	await join()
	b = two.hud.get_node("BagScreen")
	await side_by_side()
	box.use(two)
	await seconds(0.3)
	hurt_badly(two)
	await seconds(0.6)
	check("going down shuts it", not b.open and two.mate.is_down() and not two.controls.in_list)
	two.needs.recover()
	two.mate.up_again()
	calm(two)
	box.use(two)
	await seconds(0.3)
	box.take(&"rope", 99)
	box.take(&"timber", 99)
	ship.deck.take_out(box)
	await seconds(0.5)
	check("the locker is taken away while both look in it", not a.open and not b.open and not player.controls.in_list and not two.controls.in_list)


func tiller() -> void:
	var t := ship.deck.add_thing(&"tiller", Vector2i(1, 0), 0) as Tiller
	await seconds(0.4)
	await side_by_side()
	t.use(two)
	t.use(player)
	await seconds(0.3)
	check("one holds the tiller and not both", two.holding_on == t and player.holding_on == null and two.hands.holding == &"" or two.holding_on == t and player.holding_on == null, "%s %s" % [two.holding_on, player.holding_on])
	world.go_out()
	await seconds(0.4)
	player.go_home(Transform3D(Basis(Vector3.UP, ship.global_rotation.y), ship.to_global(Vector3(0.3, 0.05, 0.7))))
	await seconds(0.3)
	t.use(player)
	await seconds(0.2)
	check("it is free when the holder leaves", player.holding_on == t)
	await join()
	await side_by_side()
	world.swap_places()
	await seconds(0.6)
	check("changing places leaves nobody stuck to it", (player.holding_on == null) == (t._holder == null) and t._holder == null, "holder %s, one %s, two %s" % [t._holder, player.holding_on, two.holding_on])
	world.swap_places() # and back again, so that each has their own controller
	await seconds(0.3)
	await side_by_side()
	t.use(two)
	await seconds(0.2)
	hurt_badly(two)
	await seconds(0.4)
	check("going down lets go", two.holding_on == null and t._holder == null)
	two.needs.recover()
	two.mate.up_again()
	calm(two)
	ship.deck.take_out(t)
	await seconds(0.3)


func apart() -> float:
	return Vector2(player.global_position.x - two.global_position.x, player.global_position.z - two.global_position.z).length()


func one_bunk() -> void:
	var bunk := ship.deck.add_thing(&"bunk", Vector2i(1, -1), 0) as Bunk
	await seconds(0.4)
	await side_by_side()
	two.needs.until_tired = 0.0
	player.needs.until_tired = 0.0
	bunk.use(two)
	await seconds(1.2)
	bunk.use(player)
	await seconds(4.0)
	check("one bunk for both: both get up", player.mode == Player.Mode.WALK and two.mode == Player.Mode.WALK and not player.controls.asleep and not two.controls.asleep)
	check("and not inside each other", apart() > 0.45, "%.2f m apart" % apart())
	var at := two.global_position
	for way: Array in [[JOY_AXIS_LEFT_Y, -1.0], [JOY_AXIS_LEFT_X, -1.0], [JOY_AXIS_LEFT_X, 1.0]]:
		stick(way[0], way[1], PAD)
		await seconds(0.3)
		stick(way[0], 0.0, PAD)
	check("and can walk off", two.global_position.distance_to(at) > 0.3 and two.global_position.y > -0.5, "%.2f" % two.global_position.distance_to(at))
	# the second leaves while the first waits in bed
	two.needs.until_tired = 0.0
	player.needs.until_tired = 0.0
	await side_by_side()
	bunk.use(player)
	await seconds(1.0)
	world.go_out()
	await seconds(1.0)
	check("the other leaves while you wait in bed", player.mode == Player.Mode.WALK and not player.controls.in_list and player.hud.fader.modulate.a < 0.05 and not player.controls.asleep, "%d %.2f" % [player.mode, player.hud.fader.modulate.a])
	await join()
	two.needs.until_tired = 0.0
	player.needs.until_tired = 0.0
	await side_by_side()
	bunk.use(two)
	await seconds(1.0)
	world.go_out()
	await seconds(1.0)
	await join()
	check("leaving from bed and coming back", two.mode == Player.Mode.WALK and two.hud.fader.modulate.a < 0.05 and not two.controls.in_list, "%d %.2f %s" % [two.mode, two.hud.fader.modulate.a, two.controls.in_list])


func crab_and_trade() -> void:
	await side_by_side()
	var visits := world.get_node("Traders")
	visits.call("send", &"nola", INF)
	var t: Trader = visits.call("trader", &"nola")
	t.boat.call("be_at_berth")
	await seconds(1.0)
	t.use(player)
	t.use(two)
	await seconds(0.6)
	var a := player.hud.get_node("BagScreen") as BagScreen
	var b := two.hud.get_node("BagScreen") as BagScreen
	check("both trade at once", a.open and b.open)
	Crew.of(world).earn(1000)
	var kind := &""
	for k: StringName in t.stock:
		if Catalogue.GOODS.has(k) and t.stock[k].n > 0:
			kind = k
			break
	t.stock[kind].n = 1
	player.pockets.goods.clear()
	two.pockets.goods.clear()
	for page: Object in [a.page(), b.page()]:
		page.refresh()
		page.on = page.theirs
		var cells: Array = page.theirs.cells
		for i in cells.size():
			if cells[i].get("kind", &"") == kind:
				page.theirs.at = i
	var money: int = Crew.of(world).money
	a.page().press(&"main")
	b.page().press(&"main")
	check("the last one is sold once", player.pockets.goods.get(kind, 0) + two.pockets.goods.get(kind, 0) == 1 or kind == &"", "%s %d %d, stock %s, paid %d" % [kind, player.pockets.goods.get(kind, 0), two.pockets.goods.get(kind, 0), t.stock[kind].n, money - Crew.of(world).money])
	hurt_badly(two)
	await seconds(0.5)
	check("going down shuts the trade", not b.open)
	two.needs.recover()
	two.mate.up_again()
	calm(two)
	visits.set("on_the_way", null)
	t.boat.call("put_away")
	await seconds(0.5)
	check("the boat going shuts it for the other", not a.open and not player.controls.in_list)
