extends "res://workshop/tests/test_kit.gd"
## The parts everything else leans on: things you carry, tools by name, food, the crew's record, places and saving them all.


func _init() -> void:
	peaceful = true


func run() -> void:
	await carrying()
	await afloat()
	await tools()
	await eating()
	crew()
	places()
	keeping()


func crate(at: Vector3) -> Carried:
	return Loose.of(world).drop(&"crate", Transform3D(Basis.IDENTITY, at))


func carrying() -> void:
	print("carrying")
	await raft(6, 6)
	await put_on_deck(Vector3(0.75, 0, 0.75))
	var c := crate(ship.to_global(Vector3(0.75, 1.0, -0.9)))
	await seconds(2.0)
	check("a crate dropped on the deck comes to rest there", c.state == Carried.State.ABOARD and c.aboard == ship, "state %d, %s" % [c.state, ship.to_local(c.global_position)])
	var at := ship.to_local(c.global_position)
	check("on the boards, not in them", absf(at.y - 0.125) < 0.06, "%.3f up" % at.y)
	await seconds(3.0)
	check("and stays exactly there", ship.to_local(c.global_position).distance_to(at) < 0.001)
	look_at_spot(c.global_position)
	await ticks(5)
	await tap(KEY_E)
	await ticks(3)
	check("one press takes it up", player.carrying == c and c.state == Carried.State.HELD)
	await seconds(0.8)
	check("tools are away while you carry", not player.hands.ready_to_use() or player.hands.shows(&"load"))
	check("it is in front of you", c.global_position.distance_to(player.camera.global_position) < 1.1, "%.2f m" % c.global_position.distance_to(player.camera.global_position))
	var from := on_deck()
	player.yaw = PI
	key(KEY_W, true)
	await seconds(0.7)
	key(KEY_W, false)
	var walked := on_deck().distance_to(from)
	check("you walk slower with it", walked > 0.8 and walked < 0.7 * player.walk_speed, "%.2f m" % walked)
	await click(MOUSE_BUTTON_RIGHT)
	check("the other button puts it down", player.carrying == null and c.state == Carried.State.LOOSE)
	await seconds(2.0)
	check("on the deck again", c.state == Carried.State.ABOARD, "state %d" % c.state)
	check("and the hook comes back to your hand", player.hands.shows(&"hook"))
	look_at_spot(c.global_position)
	await ticks(5)
	await tap(KEY_E)
	await ticks(5)
	face(ship.to_global(Vector3(0, 0, 40)))
	player.pitch = 0.2
	await seconds(0.3)
	await click()
	check("you can throw it", player.carrying == null and c.linear_velocity.length() > 2.0, "%.1f m/s" % c.linear_velocity.length())


func afloat() -> void:
	print("afloat")
	var c := crate(Vector3(14, 1.5, 14))
	await seconds(6.0)
	var low := INF
	var high := -INF
	for i in 120:
		await ticks(3)
		var over := c.global_position.y - Sea.height_at(c.global_position.x, c.global_position.z)
		low = minf(low, over)
		high = maxf(high, over)
	check("a light crate floats", low > -0.2 and high < 0.25, "%.2f to %.2f m over the water" % [low, high])
	var stone := crate(Vector3(18, 0.5, 14))
	stone.density = 2.0
	stone.mass *= 2.0 / 0.35
	await seconds(9.0)
	check("a heavy one sinks to the bottom and lies there", stone.global_position.y < -10.0 and stone.global_position.y > -11.2 and stone.linear_velocity.length() < 0.5, "%.1f m down" % -stone.global_position.y)
	await put_on_deck(Vector3(2.2, 0, 0))
	var held := crate(ship.to_global(Vector3(2.2, 0.6, 1.2)))
	player.take_up(held)
	await ticks(3)
	player.go_home(Transform3D(Basis.IDENTITY, Vector3(30, 0.5, 5)))
	check("being moved puts it down", player.carrying == null)
	player.take_up(held)
	await seconds(1.5)
	check("and so does falling in the water", player.mode == Player.Mode.SWIM and player.carrying == null and held.state == Carried.State.LOOSE)
	await put_on_deck(Vector3(0.75, 0, 0.75))


func tools() -> void:
	print("tools")
	player.hands.give(&"spear")
	await seconds(0.6)
	await tap(KEY_1)
	await seconds(0.6)
	check("1 is the hook", player.hands.holding == &"hook" and player.hands.shows(&"hook"))
	await tap(KEY_2)
	await seconds(0.6)
	check("2 is the next tool you own", player.hands.holding == &"spear" and player.hands.shows(&"spear"))
	await tap(KEY_3)
	await ticks(3)
	check("a number with nothing behind it does nothing", player.hands.holding == &"spear")
	check("a tool nobody has made yet harms nothing", player.hands.tool_named(&"nothing") == null)
	var in_hands := func(v: Node) -> bool: return player.hands.right.is_ancestor_of(v) or player.hands.left.is_ancestor_of(v)
	check("only you see your hands", (player.hands.find_children("*", "VisualInstance3D", true, false) as Array).all(func(v: VisualInstance3D) -> bool:
		return v.layers == player.own_layer or (v.layers == 1 and not in_hands.call(v)))) # a line in the water is there for everyone
	check("and you never see your own body", player.camera.cull_mask & player.body_layer == 0 and player.camera.cull_mask & player.own_layer != 0 and player.camera.cull_mask & 1 != 0)


func eating() -> void:
	print("eating")
	player.needs.food = 40.0
	player.needs.water = 50.0
	give({&"coconut": 2})
	check("eating uses one up and helps", player.needs.eat(&"coconut") and player.pockets.goods[&"coconut"] == 1 and player.needs.food == 48.0 and player.needs.water == 72.0)
	check("you can't eat timber", not player.needs.eat(&"timber"))
	player.needs.process_mode = Node.PROCESS_MODE_INHERIT
	player.needs.food = 0.0
	player.needs.water = 90.0
	player.needs.health = 90.0
	await seconds(3.0)
	check("nothing in you at all does harm, slowly", player.needs.health < 90.0 and player.needs.health > 86.0, "%.1f" % player.needs.health)
	check("and slows you down", player.needs.pace() < 0.9)
	player.needs.process_mode = Node.PROCESS_MODE_DISABLED
	player.needs.health = 100.0
	player.needs.food = 90.0


func crew() -> void:
	print("the crew")
	var c := Crew.of(world)
	var news := []
	c.new_catch.connect(func(kind: StringName, _k: float, _w: Player, what: StringName) -> void: news.append([kind, what]))
	c.caught(&"coral_trout", 3.0, player)
	c.caught(&"coral_trout", 2.0, player)
	c.caught(&"coral_trout", 5.0, player)
	check("the crew remembers the best of each fish", c.best(&"coral_trout").best == 5.0 and c.best(&"coral_trout").count == 3 and news == [[&"coral_trout", &"first"], [&"coral_trout", &""], [&"coral_trout", &"best"]], str(news))
	check("a blueprint opens a recipe", not Catalogue.is_open(&"head_torch", c) and not c.knows(&"head_torch"))
	c.learn(&"head_torch", player)
	check("once it is learned it stays", c.knows(&"head_torch"))
	c.earn(30)
	check("money can't go below nothing", c.spend(20) and not c.spend(20) and c.money == 10)
	check("every fish and treasure is complete", Species.ALL.values().all(func(s: Dictionary) -> bool: return s.has_all(["name", "long", "kilos", "home", "lives", "when", "rare", "fight", "pays", "hint"]))
		and Treasures.ALL.values().all(func(t: Dictionary) -> bool: return t.has_all(["name", "place", "how", "pays", "hint"]) and Places.ALL.has(t.place)))
	var fine := true
	for kind in Species.ALL:
		for i in 200:
			var k := Species.weigh(kind)
			fine = fine and k >= Species.ALL[kind].kilos.x - 0.01 and k <= Species.ALL[kind].kilos.z + 0.01
	check("no fish is smaller or bigger than it can be", fine)
	check("every recipe is paid for with goods there are", Catalogue.RECIPES.values().all(func(r: Dictionary) -> bool: return r.cost.keys().all(func(g: StringName) -> bool: return Catalogue.GOODS.has(g))))


func places() -> void:
	print("places")
	var calm := true
	for id in Places.SHELTERS:
		var at: Vector2 = Places.ALL[id].at
		calm = calm and sea.calm_at(at.x, at.y) < 0.45
	check("the water is calm round each place", calm and sea.calm_at(0, 160) > 0.95)
	check("the nearest place is found", Places.nearest(-27, -50) == &"home" and Places.nearest(140, -60) == &"wreck" and not Places.close_to_any(0, 160))


func keeping() -> void:
	print("keeping")
	for c in Loose.of(world).all():
		c.free()
	var here := crate(ship.to_global(Vector3(-0.75, 0.2, -0.75)))
	here.settle_on(ship)
	crate(Vector3(60, 0.0, 20))
	var saved: Variant = JSON.parse_string(JSON.stringify({"loose": Loose.of(world).pack(), "crew": Crew.of(world).pack(), "outfit": player.outfit.pack()}))
	Loose.of(world).unpack(saved.loose)
	var every := Loose.of(world).all()
	check("things lying about are put back", every.size() == 2, str(every.size()))
	check("one of them on the deck", every.filter(func(c: Carried) -> bool: return c.aboard == ship).size() == 1)
	var c := Crew.of(world)
	c.unpack({})
	check("a new crew starts with nothing", c.money == 0 and c.fish.is_empty() and c.blueprints.is_empty())
	c.unpack(saved.crew)
	check("and an old one gets it all back", c.money == 10 and c.best(&"coral_trout").best == 5.0 and c.knows(&"head_torch"))
	c.unpack({"money": "lots", "fish": {"coral_trout": 4, "dragon": {"count": 3}}, "blueprints": [5, "tiller", "tiller", "moon"], "treasure": []})
	check("a damaged record does no harm", c.money == 0 and c.fish.is_empty() and c.blueprints == [&"tiller"])
	player.outfit.unpack({"worn": {"head": "palm_hat", "feet": "palm_hat", "hands": 4}})
	check("clothes only go where they fit", player.outfit.worn == {&"head": &"palm_hat"} and player.outfit.wears(&"palm_hat") and not player.outfit.wears(&"boots"), str(player.outfit.worn))
	player.outfit.unpack(saved.outfit)
	Loose.of(world).unpack({"things": [4, {"kind": "../world"}, {"kind": "crate", "at": ["x", 1e99]}, {"kind": "crate"}]})
	check("damaged things are left out or put somewhere safe", Loose.of(world).all().all(func(t: Carried) -> bool: return t.global_position.is_finite()))
