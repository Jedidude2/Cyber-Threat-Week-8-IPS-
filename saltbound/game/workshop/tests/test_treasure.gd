extends "res://workshop/tests/test_kit.gd"
## Finding things, with real presses: a bottle out of the sea, the map in it, the walk it shows, the hole and the chest, for each of the
## three maps. Digging in the wrong place, small things in the sand, the marble head in both arms, and all of it saved.

var crew: Crew
var loose: Loose
var hunt: TreasureHunt
var spade: SpadeTool
var dug: Array[StringName] = []


func _init() -> void:
	peaceful = true


func run() -> void:
	crew = Crew.of(player)
	loose = Loose.of(player)
	hunt = TreasureHunt.of(player)
	spade = player.hands.tool_named(&"spade") as SpadeTool
	hunt.dug.connect(func(_who: Player, what: StringName) -> void: dug.append(what))
	await what_is_hidden()
	await not_everywhere()
	await the_wrong_place()
	for i in 3:
		await one_map(i)
	await saving()
	await small_things()
	await the_marble_head()
	in_the_wreck()
	await more_maps()


func words() -> String:
	var hud := player.hud as Hud
	return hud.use_label.text if hud.use_label.visible else ""


func said() -> String:
	return (player.hud as Hud).message.text


func stand(at: Vector3, look: Vector3) -> void:
	let_go()
	player.go_home(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.1))
	await seconds(0.5)
	look_at_spot(look)
	await ticks(6)


func hold_spade() -> void:
	player.hands.give(&"spade")
	for i in 90:
		if player.hands.ready_to_use():
			break
		await ticks(1)


## Holds the button until this many spadefuls have come up.
func dig(times: int) -> void:
	dug.clear()
	mouse(MOUSE_BUTTON_LEFT, true)
	for i in times * 75 + 60:
		await get_tree().physics_frame
		if dug.size() >= times:
			break
	mouse(MOUSE_BUTTON_LEFT, false)
	await seconds(0.9)


func ground(place: StringName, x: float, z: float) -> Vector3:
	var l := hunt.land(place)
	return Vector3(x + l.middle.x, l.height(Vector2(x, z)), z + l.middle.y)


# ----------------------------------------------------------------

func what_is_hidden() -> void:
	check("three treasures are buried", hunt.spots.size() == 3, str(hunt.spots.map(func(s: Dictionary) -> String: return "%s at %s" % [s.what, s.place])))
	check("nobody has a map yet", hunt.maps().is_empty())
	check("the spade can be made", Catalogue.is_open(&"spade", crew))
	for s in hunt.spots:
		var l := hunt.land(s.place)
		check("the %s is in sand" % s.what, l.fits(s), "%.2f m up" % hunt.where(s).y)
	var head := loose.all().filter(func(c: Carried) -> bool: return c is TreasureItem and (c as TreasureItem).what == &"marble_head")
	check("the marble head waits under the reef", head.size() == 1 and head[0].global_position.y < -4.0, str(head[0].global_position.snappedf(0.1)) if not head.is_empty() else "none")


func not_everywhere() -> void:
	await put_on_deck(Vector3(0.7, 0, 0.7))
	await hold_spade()
	player.pitch = -1.0
	await ticks(4)
	await dig(1)
	check("not through the raft", dug.is_empty() and said().contains("Not through the raft"), said())
	var grass := ground(&"home", 0.0, 0.0)
	await stand(grass + Vector3(0, 0, 1.2), grass)
	await dig(1)
	check("not among roots", dug.is_empty() and said().contains("roots"), said())


func the_wrong_place() -> void:
	var at := ground(&"home", 24.0, 14.0)
	await stand(at + Vector3(-1.0, 0, 0.6), at)
	var had: int = player.pockets.goods.get(&"sand", 0)
	await dig(3)
	check("three spadefuls in the wrong place", dug.size() == 3 and hunt.holes.size() == 1 and hunt.holes[0].stage == 3, str(dug))
	check("each gives sand or something better", player.pockets.goods.get(&"sand", 0) == had + 3, str(player.pockets.goods.get(&"sand", 0)))
	await dig(1)
	check("then it is as deep as it goes", hunt.holes[0].stage == 3 and said().contains("deep"), said())
	hunt.holes[0].age = TreasureHunt.FILLS_IN - 1.0
	await seconds(12.0)
	check("and the wind fills it in", hunt.holes.is_empty() or not is_instance_valid(hunt.holes[0]))


## A bottle comes past, you grab it, pull the cork, and follow the map.
func one_map(number: int) -> void:
	await empty_hands()
	await put_on_deck(Vector3(-0.9, 0, 0.7), PI * 0.5)
	world.drift.process_mode = Node.PROCESS_MODE_INHERIT # the sea brings things again
	var bottle := hunt.send_bottle()
	bottle.global_position = ship.to_global(Vector3(-2.5, 0.0, 0.7))
	bottle.settle()
	await ticks(4)
	look_at_spot(bottle.global_position)
	await ticks(4)
	check("a bottle floats by", words().contains("bottle"), words())
	await tap(KEY_E)
	await seconds(0.6)
	check("grab it and it is in your hand", player.carrying is MapBottle)
	world.drift.process_mode = Node.PROCESS_MODE_DISABLED
	await ticks(20)
	await click()
	await seconds(2.4)
	check("pull the cork and there is a map in your hands", player.carrying == null and player.hands.holding == &"map" and hunt.maps().size() == number + 1)
	var tool := player.hands.tool_named(&"map") as MapTool
	check("it is the new one", tool.which == hunt.maps()[-1] and tool._paper.visible)
	mouse(MOUSE_BUTTON_LEFT, true)
	await seconds(1.0)
	check("hold it up to read it", tool.reading())
	mouse(MOUSE_BUTTON_LEFT, false)
	# follow it: from the first mark over the second, and on for so many paces
	var way: Dictionary = tool._sheet.way
	var l := tool._sheet.land
	var a: Vector2 = l.marks[way.a].at
	var b: Vector2 = l.marks[way.b].at
	var on := (b - a).normalized()
	var x := b + on * float(way.paces) * LandMap.PACE
	var start := b + on * (float(way.paces) * LandMap.PACE - 2.6)
	var from := Vector3(start.x + l.middle.x, l.height(start), start.y + l.middle.y)
	await stand(from, Vector3(x.x + l.middle.x, l.height(x) + 0.6, x.y + l.middle.y))
	key(KEY_W, true)
	for i in 120:
		await get_tree().physics_frame
		if Vector2(player.global_position.x - l.middle.x, player.global_position.z - l.middle.y).distance_to(b) > float(way.paces) * LandMap.PACE - 0.9:
			break
	let_go()
	await seconds(0.3)
	await hold_spade()
	look_at_spot(Vector3(x.x + l.middle.x, l.height(x), x.y + l.middle.y))
	await ticks(6)
	await dig(3)
	check("the third spadeful knocks on wood", dug.size() == 3 and dug[2] == &"wood", "%s %s" % [str(dug), said()])
	await seconds(3.5)
	var chests := loose.all().filter(func(c: Carried) -> bool: return c is Chest and (c as Chest).what == StringName(way.what))
	check("a chest comes up", chests.size() == 1)
	if chests.is_empty():
		return
	var box := chests[0] as Chest
	check("and rests beside the hole", box.global_position.y > l.height(x) + 0.05 and Vector2(box.global_position.x - l.middle.x, box.global_position.z - l.middle.y).distance_to(x) < 1.9, str(box.global_position.snappedf(0.01)))
	look_at_spot(box.global_position)
	await ticks(8)
	if not words().contains("Pry"):
		await stand(box.global_position + Vector3(on.x, 0, on.y) * -1.1, box.global_position)
	check("it has to be pried open", words().contains("Pry the chest open"), words())
	await tap(KEY_E)
	await seconds(1.8)
	check("the lid is up", box.lid == Chest.Lid.OPEN)
	await tap(KEY_E)
	await seconds(0.5)
	check("take the %s" % way.what, player.carrying is TreasureItem and (player.carrying as TreasureItem).what == StringName(way.what) and crew.treasure.has(StringName(way.what)))
	check("a card shows it on your screen", (player.hud.get_node(^"FindCard") as FindCard).visible)
	await seconds(3.6)
	await empty_hands()
	look_at_spot(box.global_position)
	await ticks(6)
	player.pockets.goods.erase(&"old_coin")
	await tap(KEY_E)
	await ticks(6)
	check("and the coins under it", player.pockets.goods.get(&"old_coin", 0) >= 5, str(player.pockets.goods))
	check("that map is done with", not hunt.open_maps().has(tool.which) or hunt.spots[tool.which].out)
	box.queue_free()


func empty_hands() -> void:
	let_go()
	if player.carrying:
		player.hand_over().queue_free()
	await ticks(3)


func saving() -> void:
	hunt.dig(player, ground(&"home", 24.0, 12.0), Vector3.UP)
	await ticks(3)
	var kept: Variant = JSON.parse_string(JSON.stringify(hunt.pack()))
	var open: int = kept.holes.size()
	var spots := hunt.spots.duplicate(true)
	hunt.unpack({})
	await ticks(3)
	check("an older save has what is still to find", hunt.maps().is_empty() and hunt.holes.is_empty() and hunt.spots.is_empty(), str(hunt.spots))
	hunt.unpack(kept)
	await ticks(3)
	check("maps and spots are saved", hunt.spots.size() == spots.size() and hunt.maps().size() == 3 and hunt.open_maps().is_empty() and hunt.spots[1].paces == spots[1].paces)
	check("so are holes", open > 0 and hunt.holes.size() == open and hunt.holes[-1].stage == 1, "%d and %d" % [open, hunt.holes.size()])
	hunt.unpack({"spots": [4, {"place": "moon"}, {"place": "home", "a": 77, "b": -3, "paces": "x", "goods": {"gold": 1}}], "holes": [{"x": "y"}], "hidden": 3, "finds": [{"kind": "crown"}]})
	await ticks(3)
	check("a damaged one does no harm", hunt.spots.size() >= 1)
	hunt.unpack(kept)
	await ticks(3)
	var before := loose.all().size()
	var things: Variant = JSON.parse_string(JSON.stringify(loose.pack()))
	loose.unpack(things)
	await seconds(1.0)
	check("treasure that lies about is saved once", loose.all().size() == before, "%d and %d" % [before, loose.all().size()])


func small_things() -> void:
	var f := hunt._put_find(&"old_coin", ground(&"home", 25.0, 14.0))
	await stand(f.global_position + Vector3(-0.9, 0, 0), f.global_position)
	await ticks(6)
	check("a coin lies in the sand", words().contains("Pick up the old coin"), words())
	var had: int = player.pockets.goods.get(&"old_coin", 0)
	await tap(KEY_E)
	await seconds(0.5)
	check("pick it up", player.pockets.goods.get(&"old_coin", 0) == had + 1 and not is_instance_valid(f))
	var n := hunt.finds().size()
	hunt.wash_up_one()
	check("the sea washes up another", hunt.finds().size() == n + 1)


func the_marble_head() -> void:
	var head := loose.all().filter(func(c: Carried) -> bool: return c is TreasureItem and (c as TreasureItem).what == &"marble_head")[0] as TreasureItem
	check("it lies still where it was put", head.resting)
	await stand(ground(&"home", 22.0, 14.0), Vector3.ZERO)
	player.take_up(head)
	await ticks(4)
	check("it takes both arms", player.carrying == head and head.grips() == ([&"cradle", &"cradle"] as Array[StringName]))
	await seconds(3.6)
	key(KEY_W, true)
	await seconds(1.0)
	var slow := Vector2(player.velocity.x, player.velocity.z).length()
	let_go()
	check("and it is heavy", slow < 3.0 and slow > 0.5, "%.1f m/s" % slow)
	await click(MOUSE_BUTTON_RIGHT)
	await seconds(3.0)
	check("put it down and it stays", player.carrying == null and head.resting and head.global_position.y > -1.0, str(head.global_position.snappedf(0.1)))


## Called late, so that they have had time to fall if there is nothing under them.
func in_the_wreck() -> void:
	for id: StringName in [&"brass_compass", &"pocket_watch", &"bronze_shark", &"ship_bell"]:
		var mark := hunt.spot(TreasureHunt.LYING[id][0], TreasureHunt.LYING[id][1])
		var there := loose.all().filter(func(c: Carried) -> bool: return (c is TreasureItem and (c as TreasureItem).what == id) or (c is Chest and (c as Chest).what == id))
		check("the %s lies in the wreck" % id, mark != null and there.size() == 1 and (there[0] as Find).resting and there[0].global_position.distance_to(mark.global_position) < 1.0,
				"no mark" if mark == null else "%d there, %s" % [there.size(), there[0].global_position.snappedf(0.1) - mark.global_position.snappedf(0.1) if not there.is_empty() else ""])


func more_maps() -> void:
	for id: StringName in Treasures.ALL:
		if not crew.treasure.has(id):
			crew.found(id, player)
	var n := hunt.spots.size()
	var which := hunt.open_bottle(player)
	check("after all eight there are new maps", which == n and hunt.spots[n].what == "" and int(hunt.spots[n].goods.old_coin) >= 9, str(hunt.spots[-1]))
	check("each leads to clear sand", hunt.land(hunt.spots[n].place).fits(hunt.spots[n]))
	check("and the next one is a good while off", hunt._until_bottle > 1200.0)
