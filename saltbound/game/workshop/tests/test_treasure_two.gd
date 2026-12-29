extends "res://workshop/tests/test_kit.gd"
## Two people on one hunt. The second one joins on a controller of their own and pulls the cork, and then both have the map.
## A treasure puts its card on the finder's own screen only, and a tank tells each of them who caught what.

const PAD := 1 ## the second player's controller

var two: Player


func _init() -> void:
	peaceful = true


func run() -> void:
	await raft(4, 4)
	await press(JOY_BUTTON_Y)
	await press(JOY_BUTTON_A)
	two = world.players[-1]
	check("two people are aboard", world.players.size() == 2 and two != player)
	if two == player:
		return
	await seconds(1.0)
	await one_map_for_both()
	await a_card_of_their_own()
	await one_tank()


func press(b: JoyButton) -> void:
	button(b, true, PAD)
	await ticks(3)
	button(b, false, PAD)
	await ticks(3)


func in_front_of(who: Player) -> Transform3D:
	return who.global_transform.translated_local(Vector3(0, 1.0, -0.7))


func one_map_for_both() -> void:
	var hunt := TreasureHunt.of(player)
	two.take_up(Loose.of(two).drop(&"map_bottle", in_front_of(two)))
	await seconds(0.6)
	trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0, PAD)
	await ticks(6)
	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0, PAD)
	await seconds(2.4)
	check("the second one pulls the cork with the trigger", hunt.maps().size() == 1 and two.hands.holding == &"map")
	await seconds(0.8)
	check("and the first one has the map as well", player.hands.has(&"map") and player.hands.holding != &"map")
	trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0, PAD)
	await seconds(1.0)
	var theirs := two.hands.tool_named(&"map") as MapTool
	var mine := player.hands.tool_named(&"map") as MapTool
	check("only the one who holds it up is reading", theirs.reading() and not mine.reading())
	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0, PAD)
	await ticks(4)


func a_card_of_their_own() -> void:
	two.take_up(Loose.of(two).drop(&"treasure_brass_compass", in_front_of(two)))
	await seconds(1.4)
	check("the finder gets the card", (two.hud.get_node(^"FindCard") as FindCard).visible)
	check("and the other one doesn't", not (player.hud.get_node(^"FindCard") as FindCard).visible)
	check("it counts for both", Crew.of(player).treasure.has(&"brass_compass") and Crew.of(two) == Crew.of(player))
	two.hand_over().queue_free()
	await ticks(3)


func one_tank() -> void:
	ship.deck.add_thing(&"tank", Vector2i(0, -1), 0)
	await ticks(4)
	var tank := ship.deck.floors[Vector2i(0, -1)].thing as FishTank
	tank.put_fish({"kind": &"blue_tang", "kilos": 0.35, "by": two.number})
	check("a fish says who caught it, to each of them", FishTank.about(tank.fish[0], two).ends_with("by you") and FishTank.about(tank.fish[0], player).ends_with("by your mate"), FishTank.about(tank.fish[0], player))
