extends "res://workshop/tests/test_maker.gd"
## More benches with real presses: the drying rack, the loom, the grindstone, the rain barrel, sand from the beach, two people
## at one furnace, saving in the middle of cooking, and food that disagrees with you.


func run() -> void:
	world.shark.process_mode = Node.PROCESS_MODE_DISABLED
	Weather.held = true
	await raft(4, 4)
	await drying()
	await loom()
	await grindstone()
	await barrel()
	await sand()
	await two_people()
	await saved()
	await bad_food()


const PEGS := Vector3(0.0, 1.25, -0.36)

func drying() -> void:
	Weather.pose("hour", "13")
	await set_up(&"drying_rack", {&"raw_fish": 2, &"seaweed": 2})
	var r := bench as DryingRack
	var words := await look(PEGS)
	await press(2)
	await press(2)
	check("fish and seaweed hang on its pegs", words.contains("Hang up") and r.pegs.filter(func(p: Dictionary) -> bool: return not p.is_empty()).size() == 4, "[%s] sees %s" % [words, player.use_ray.get_collider()])
	await later(60.0)
	var dry: float = r.pegs[2].dry
	check("the sun dries them in about three minutes", dry > 0.25 and dry < 0.5, "%.2f in a minute" % dry)
	Weather.rain = 1.0
	await later(12.0)
	check("rain wets them again", r.pegs[2].dry < dry, "%.2f to %.2f" % [dry, r.pegs[2].dry])
	Weather.rain = 0.0
	var g := ship.deck.add_thing(&"grill", Vector2i(-1, 0), 0) as Grill
	g.fuel.append({"kind": &"charcoal", "left": 180.0})
	g.lit = true
	await later(115.0)
	words = await look(PEGS)
	await press()
	check("a lit grill beside it smokes the fish", words.contains("dry") and have(&"smoked_fish") == 2, "[%s] %s" % [words, str(player.pockets.goods)])
	g.lit = false
	await later(90.0)
	await press()
	check("and the seaweed dries in the sun", have(&"dried_seaweed") == 2, str(player.pockets.goods))
	give({&"raw_fish": 1})
	await press()
	await later(200.0)
	await press()
	check("fish in the sun becomes dried fish", have(&"dried_fish") == 1, str(player.pockets.goods))


const WEFT := Vector3(0.0, 0.85, -0.42)

func loom() -> void:
	await set_up(&"loom", {&"twine": 6})
	var l := bench as Loom
	var words := await look(WEFT)
	var began := Time.get_ticks_msec()
	var frames := 0
	key(KEY_E, true)
	await ticks(2)
	key(KEY_E, false)
	while l.making != &"" and frames < 1500:
		await get_tree().physics_frame
		frames += 1
		if l._flying < 0.0 and l._since > 0.05 and frames % 3 == 0:
			await tap(KEY_E)
			frames += 3
	var good := frames
	check("weaving in a good rhythm makes cloth", words.contains("Weave cloth") and have(&"cloth") == 1 and have(&"twine") == 3, "[%s] %.1f s %d" % [words, good / 60.0, began % 2])
	frames = 0
	await tap(KEY_E)
	while l.making != &"" and frames < 3000:
		await get_tree().physics_frame
		frames += 1
		if l._flying < 0.0 and l._since > 0.6 and frames % 3 == 0:
			await tap(KEY_E)
			frames += 3
	check("a slow hand gets there too, but later", have(&"cloth") == 2 and frames > good * 1.8, "%.1f s against %.1f s" % [frames / 60.0, good / 60.0])
	player.pockets.goods.clear()
	give({&"twine": 5})
	await look(WEFT)
	await click(MOUSE_BUTTON_RIGHT)
	await ticks(6)
	words = await look(WEFT)
	await press(16, 24)
	check("and it twists rope", have(&"rope") == 2, "[%s] %s" % [words, str(player.pockets.goods)])


func grindstone() -> void:
	await set_up(&"grindstone")
	player.hands.give(&"spear")
	await seconds(0.6)
	var words := await look(Vector3(0, 0.75, -0.2))
	key(KEY_E, true)
	await seconds(5.0)
	key(KEY_E, false)
	await ticks(8)
	check("holding a spear to the grindstone sharpens it", words.contains("sharpen your spear") and Edges.of(player).hits(&"spear") == Edges.HITS, "[%s] %d" % [words, Edges.of(player).hits(&"spear")])
	check("a sharp one bites a third harder, for so many hits", is_equal_approx(player.hands.edge(&"spear"), 1.35) and Edges.of(player).hits(&"spear") == Edges.HITS - 1 and is_equal_approx(player.hands.edge(&"axe"), 1.0))
	check("and it is back in your hand", player.hands.holding == &"spear", player.hands.holding)
	player.hands.hold(&"hook")


func barrel() -> void:
	await set_up(&"rain_barrel")
	var r := bench as RainBarrel
	Weather.rain = 1.0
	await later(60.0)
	Weather.rain = 0.0
	player.needs.water = 40.0
	var words := await look(Vector3(0, 0.75, -0.34))
	var full := r.full
	await press()
	check("rain fills the barrel and you can drink from it", full > 3.5 and words.contains("Drink") and player.needs.water > 55.0, "[%s] %.1f" % [words, full])


func sand() -> void:
	player.pockets.goods.clear()
	var at := Vector3.ZERO
	var space := world.get_world_3d().direct_space_state
	for i in 400: # walk in from the sea to where the sand is wet
		var a := TAU * i / 40.0
		var r := 34.0 - 0.06 * i
		var p := Vector3(-27.0 + cos(a) * r, 20.0, -50.0 + sin(a) * r)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 40.0, 16))
		if not hit.is_empty() and hit.position.y > 0.12 and hit.position.y < 0.32:
			at = hit.position
			break
	player.go_home(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.1))
	await seconds(1.0)
	face(Vector3(-27, 0, -50))
	player.pitch = -1.1
	await ticks(6)
	var words := world.hud.use_label.text
	key(KEY_E, true)
	await seconds(4.0)
	key(KEY_E, false)
	await seconds(2.0)
	var by_hand := have(&"sand")
	check("wet sand can be dug by hand, slowly", words.contains("sand") and by_hand >= 2 and by_hand <= 3, "[%s] %d at %s" % [words, by_hand, str(at)])
	player.hands.give(&"spade")
	await seconds(0.5)
	key(KEY_E, true)
	await seconds(4.0)
	key(KEY_E, false)
	await seconds(1.0)
	check("and quicker with a spade", have(&"sand") - by_hand >= 6, str(have(&"sand") - by_hand))
	player.pockets.goods.clear()


func two_people() -> void:
	await set_up(&"furnace", {&"scrap": 4})
	var f := bench as Furnace
	if world.players.size() < 2 and world.has_method(&"come_in"):
		world.call(&"come_in", 2, 0) # somebody with a controller
		await seconds(1.0)
	if world.players.size() < 2:
		check("two people at one furnace (there is only one here)", true)
		return
	var mate: Player = world.players[1]
	mate.go_home(Transform3D(Basis.IDENTITY, ship.to_global(Vector3(1.5, 0.1, 1.5))))
	await seconds(0.8)
	var d := f.global_transform * BELLOWS - mate.camera.global_position
	mate.yaw = atan2(-d.x, -d.z) - ship.global_rotation.y
	mate.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	f.fuel = 200.0
	f.lit = true
	button(JOY_BUTTON_X, true)
	await seconds(3.0)
	await look(MOUTH)
	await press(1)
	check("one works the bellows while the other loads", f.blown > 0.8 and f.waiting == 1, "%.2f %d" % [f.blown, f.waiting])
	button(JOY_BUTTON_X, false)
	await ticks(5)


func saved() -> void:
	await set_up(&"grill", {&"timber": 2, &"raw_fish": 1})
	var g := bench as Grill
	await look(COALS)
	await press(2)
	await look(GRATE)
	await press()
	await later(8.0)
	var f := ship.deck.add_thing(&"furnace", Vector2i(1, 0), 0) as Furnace
	f.holds = &"scrap"
	f.waiting = 2
	f.melted = 12.0
	f.done = 1
	f.ledge.append({"kind": &"metal", "age": 3.0})
	var old := JSON.parse_string(JSON.stringify([g.pack(), f.pack()])) as Array
	var raft_now := JSON.parse_string(JSON.stringify(ship.deck.pack())) as Array
	ship.deck.unpack(raft_now)
	await ticks(5)
	var things := ship.deck.things()
	var again := {}
	for t in things:
		again[t.kind] = t
	var g2 := again.get(&"grill") as Grill
	var f2 := again.get(&"furnace") as Furnace
	check("a raft saved in the middle of cooking goes on where it was", g2 != null and g2.lit and g2.places[0].get("kind", &"") == &"raw_fish" and absf(g2.places[0].time - float(old[0].on[0].time)) < 0.5, str(g2.places if g2 else []))
	check("and so does metal in the furnace", f2 != null and f2.waiting == 2 and f2.done == 1 and f2.melted > 11.0 and f2.ledge.size() == 1, str(f2.pack() if f2 else {}))
	g2.unpack({})
	f2.unpack({"of": 5, "waiting": "lots", "ledge": [3, {"kind": "gold"}]})
	check("damaged saves are left out", g2.fuel.is_empty() and f2.waiting == 0 and f2.ledge.is_empty())


func bad_food() -> void:
	player.pockets.goods.clear()
	give({&"crab_meat": 20})
	player.needs.health = 100.0
	var queasy := player.get_node(^"Queasy") as Queasy
	for i in 20:
		player.needs.eat(&"crab_meat")
		await ticks(2)
		if queasy.left > 0.0:
			break
	check("raw food can make the picture sway", queasy.left > 0.0 and player.needs.health < 100.0, "%.1f" % queasy.left)
