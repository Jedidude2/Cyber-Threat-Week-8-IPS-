extends "res://workshop/tests/test_kit.gd"
## Two people on one screen: coming in and going out, their own controls, menus, things and pictures.

const PAD := 1 ## the second player's controller
const OTHER := 4 ## and a third one

var two: Player
var seats: Seats
var list_one: CraftList
var said_two: Array[String] = []


func _init() -> void:
	peaceful = true
	has_a_pad = false


func run() -> void:
	get_tree().root.size = Vector2i(1280, 720)
	seats = world.get_node("Screen/Seats")
	await whose_is_it()
	await joining_with_start()
	await two_pictures()
	await both_move()
	await both_craft()
	await both_build()
	await whose_menu()
	await no_controller()
	await leaving()
	await from_the_menu()
	await with_the_keyboard()
	await going_down()
	await hauled_aboard()
	await both_rest()
	await kept()


func press(b: JoyButton, pad := PAD) -> void:
	button(b, true, pad)
	await ticks(3)
	button(b, false, pad)
	await ticks(3)


func one_player() -> bool:
	return world.players.size() == 1 and world.views == null and not get_tree().root.disable_3d


# ---------------------------------------------------------------- coming in

func whose_is_it() -> void:
	await put_on_deck(Vector3(-0.8, 0, 1.0))
	await tap(KEY_1)
	check("nothing to ask while nobody touches another controller", not seats.box.visible and one_player())
	var yaw := player.yaw
	stick(JOY_AXIS_RIGHT_X, 1.0, PAD)
	stick(JOY_AXIS_LEFT_Y, -1.0, PAD)
	await seconds(0.6)
	check("a stick on nobody's controller turns and moves no one", is_equal_approx(player.yaw, yaw) and player.velocity.length() < 0.05 and not controls.using_controller)
	stick(JOY_AXIS_RIGHT_X, 0.0, PAD)
	stick(JOY_AXIS_LEFT_Y, 0.0, PAD)
	await press(JOY_BUTTON_X)
	check("a button on it brings up the card", seats.card == Seats.Card.OFFER and seats.box.visible and seats.lines.text.contains("second player"), seats.lines.text.replace("\n", " / "))
	await seconds(Seats.OFFER_TIME + 0.5)
	check("which goes away by itself", seats.card == Seats.Card.NONE and not seats.box.visible)
	await press(JOY_BUTTON_X)
	await press(JOY_BUTTON_B)
	check("B gives it to the first player", seats.card == Seats.Card.NONE and controls.claimed == [PAD] and one_player())
	stick(JOY_AXIS_LEFT_Y, -1.0, PAD)
	await seconds(0.4)
	stick(JOY_AXIS_LEFT_Y, 0.0, PAD)
	check("and then it moves them", controls.using_controller and on_deck().distance_to(Vector3(-0.8, 0, 1.0)) > 0.4, "%s" % on_deck())
	key(KEY_W, true)
	await seconds(0.3)
	let_go()
	check("and so does the keyboard, as before", not controls.using_controller)
	controls.claimed.clear()
	await press(JOY_BUTTON_Y)
	await press(JOY_BUTTON_A)
	two = world.players[-1]
	check("A joins as the second player", world.players.size() == 2 and two != player and two.number == 1 and two.controls.controller == PAD and two.controls.kind == PlayerInput.Kind.CONTROLLER)
	check("they start with the hook, on the raft", two.hands.tools == [&"hook"] and two.pockets.is_empty() and ship.deck.covers(ship.to_local(two.global_position)))
	check("not on top of the first one", two.global_position.distance_to(player.global_position) > 0.7, "%.1f m apart" % two.global_position.distance_to(player.global_position))
	world.go_out()
	await ticks(3)


func joining_with_start() -> void:
	controls.claim(0)
	await press(JOY_BUTTON_RIGHT_SHOULDER, 0)
	check("the first player is on a controller", controls.using_controller)
	await press(JOY_BUTTON_START)
	check("Start on another one joins at once", world.players.size() == 2 and not world.menu.visible and world.players[1].controls.controller == PAD)
	two = world.players[1]
	calm(two)
	await seconds(0.5)
	check("the first player still has theirs", controls.has_controller(0) and not controls.has_controller(PAD) and not two.controls.has_controller(0))


## Nothing makes this one hungry in the middle of a test.
func calm(who: Player) -> void:
	who.needs.health = 100.0
	who.needs.water = 100.0
	who.needs.process_mode = Node.PROCESS_MODE_DISABLED


func two_pictures() -> void:
	var views := get_tree().get_nodes_in_group(&"views")
	check("a picture for each, and none for the window itself", views.size() == 2 and get_tree().root.disable_3d and player.camera.get_viewport() == views[0] and two.camera.get_viewport() == views[1])
	check("hands are only in the right one", (player.camera.cull_mask & player.own_layer) != 0 and (player.camera.cull_mask & two.own_layer) == 0 and (two.camera.cull_mask & two.own_layer) != 0 and (two.camera.cull_mask & player.own_layer) == 0)
	check("each sees the other's body and not their own", (player.camera.cull_mask & two.body_layer) != 0 and (player.camera.cull_mask & player.body_layer) == 0 and (two.camera.cull_mask & player.body_layer) != 0 and (two.camera.cull_mask & two.body_layer) == 0)
	var astray := 0
	for who: Player in [player, two]:
		var body := who.get_node_or_null(^"Body")
		var parts := body.find_children("*", "VisualInstance3D", true, false) if body else []
		astray += int(parts.is_empty())
		for part: VisualInstance3D in parts:
			astray += int(part.layers != who.body_layer)
	check("everybody has a body, all of it on its own layer", astray == 0, "%d astray" % astray)
	var seas := world.find_children("*", "Ocean", true, false)
	await seconds(0.2)
	check("a sea for each of them", seas.size() == 2 and seas[0].layers != seas[1].layers)
	var half := player.hud.size
	check("side by side, the screens fit next to each other", absf(half.x * 2.0 - world.get_viewport().get_visible_rect().size.x) < 20.0 and two.hud.position.x > half.x and two.hud.size.is_equal_approx(half), "%s and %s" % [half, two.hud.position])
	Settings.split = Settings.STACKED
	Settings.apply()
	await ticks(2)
	check("or one above the other", two.hud.position.y > player.hud.size.y and two.hud.position.x == 0.0 and player.hud.is_low(), "%s and %s" % [player.hud.size, two.hud.position])
	var middle := player.camera.unproject_position(player.camera.global_position - player.camera.global_basis.z * 5.0)
	check("a place in the world is found on your own screen", middle.distance_to(player.hud.size * 0.5) < 3.0, "%s" % middle)
	Settings.split = Settings.SIDE_BY_SIDE
	Settings.apply()
	await ticks(2)


# ---------------------------------------------------------------- at the same time

func both_move() -> void:
	await put_on_deck(Vector3(-0.8, 0, 1.0))
	two.go_home(Transform3D(Basis(Vector3.UP, ship.global_rotation.y), ship.to_global(Vector3(0.8, 0.05, 1.0))))
	await seconds(0.4)
	var a := ship.to_local(player.global_position)
	var b := ship.to_local(two.global_position)
	stick(JOY_AXIS_LEFT_Y, -1.0, 0)
	stick(JOY_AXIS_LEFT_X, -0.4, PAD)
	stick(JOY_AXIS_RIGHT_X, 0.6, PAD)
	var yaw := player.yaw
	await seconds(0.3)
	stick(JOY_AXIS_LEFT_Y, 0.0, 0)
	stick(JOY_AXIS_LEFT_X, 0.0, PAD)
	stick(JOY_AXIS_RIGHT_X, 0.0, PAD)
	var moved_a := ship.to_local(player.global_position) - a
	var moved_b := ship.to_local(two.global_position) - b
	check("both walk at once, each their own way", moved_a.z < -0.4 and absf(moved_a.x) < 0.1 and moved_b.x < -0.05 and moved_b.z > -0.15, "%s and %s" % [moved_a, moved_b])
	check("and only the one who turns the stick looks round", is_equal_approx(player.yaw, yaw) and absf(two.yaw) > 0.1)
	var high := 0.0
	button(JOY_BUTTON_A, true, PAD)
	await ticks(3)
	button(JOY_BUTTON_A, false, PAD)
	for i in 20:
		await get_tree().physics_frame
		high = maxf(high, on_deck().y)
	check("one jumps and the other does not", high < 0.15 and not two.is_on_floor(), "%.2f" % high)
	await seconds(0.8)


func both_craft() -> void:
	give({&"timber": 12, &"rope": 6, &"scrap": 6, &"plastic": 6})
	two.pockets.add_all({&"timber": 12, &"rope": 6, &"scrap": 6, &"plastic": 6}, true)
	list_one = player.hud.get_node("CraftList")
	var list_two := two.hud.get_node("CraftList") as CraftList
	await press(JOY_BUTTON_Y, 0)
	await press(JOY_BUTTON_Y, PAD)
	check("both have their list open", list_one.open and list_two.open)
	list_one.at = 0
	list_two.at = 0
	await press(JOY_BUTTON_DPAD_DOWN, PAD)
	await press(JOY_BUTTON_DPAD_DOWN, PAD)
	check("one goes down their list and the other's stays", list_two.at == 2 and list_one.at == 0, "%d and %d" % [list_two.at, list_one.at])
	await go_to_line(list_two, &"spear", PAD)
	await press(JOY_BUTTON_A, PAD)
	check("one makes a spear, and pays for it alone", two.hands.has(&"spear") and not player.hands.has(&"spear") and player.pockets.goods[&"timber"] == 12 and two.pockets.goods[&"timber"] < 12)
	check("the other's list is still open", list_one.open and not list_two.open)
	await press(JOY_BUTTON_B, 0)
	check("B closes it, and nobody crouches", not list_one.open and not player.crouching and not two.crouching)


func go_to_line(list: CraftList, kind: StringName, pad: int) -> void:
	for i in 40:
		if list._lines[list.at].kind == kind:
			return
		await press(JOY_BUTTON_DPAD_DOWN, pad)


func both_build() -> void:
	await put_on_deck(Vector3(-0.9, 0, 0.8), PI * 0.5)
	two.go_home(Transform3D(Basis(Vector3.UP, ship.global_rotation.y - PI * 0.5), ship.to_global(Vector3(0.9, 0.05, 0.8))))
	player.pitch = -0.5
	two.pitch = -0.5
	await seconds(0.5)
	var before := ship.deck.floors.size()
	for who: Player in [player, two]:
		var pad := 0 if who == player else PAD
		var list := who.hud.get_node("CraftList") as CraftList
		await press(JOY_BUTTON_Y, pad)
		list.at = 0
		await go_to_line(list, &"floor", pad)
		await press(JOY_BUTTON_A, pad)
	await seconds(0.3)
	check("both are building", player.builder.active and two.builder.active and player.builder.found and two.builder.found and player.builder.cell != two.builder.cell, "%s and %s" % [player.builder.cell, two.builder.cell])
	var drawn_for := {}
	for g: Node3D in get_tree().root.find_children("*", "Ghost", true, false):
		for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			drawn_for[m.layers] = true
	check("each sees only their own drawing", drawn_for.size() == 2 and drawn_for.has(player.own_layer) and drawn_for.has(two.own_layer), str(drawn_for.keys()))
	trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0, 0)
	await ticks(3)
	_pulled.clear()
	trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0, PAD)
	await ticks(3)
	_pulled.clear()
	stick(JOY_AXIS_TRIGGER_RIGHT, 0.0, 0)
	stick(JOY_AXIS_TRIGGER_RIGHT, 0.0, PAD)
	await seconds(0.3)
	check("and each puts down a floor piece", ship.deck.floors.size() == before + 2, "%d more" % (ship.deck.floors.size() - before))
	for pad: int in [0, PAD]:
		await press(JOY_BUTTON_B, pad)
	check("and leaves", not player.builder.active and not two.builder.active)


# ---------------------------------------------------------------- the menu

func whose_menu() -> void:
	var menu := world.menu
	await press(JOY_BUTTON_START, PAD)
	check("the menu comes up on the half of whoever pressed it", menu.visible and menu.who == two and is_equal_approx(menu.part.position.x, two.hud.position.x) and get_tree().paused, "%s" % menu.part.position)
	check("over a picture that is dim on both halves", (menu.get_node("Shade") as Control).size.x > two.hud.size.x * 1.9)
	var line := get_viewport().gui_get_focus_owner()
	await press(JOY_BUTTON_DPAD_DOWN, 0)
	stick(JOY_AXIS_LEFT_Y, 1.0, 0)
	await ticks(8)
	stick(JOY_AXIS_LEFT_Y, 0.0, 0)
	await press(JOY_BUTTON_A, 0)
	await press(JOY_BUTTON_B, 0)
	check("the other one's buttons do nothing in it", menu.visible and get_viewport().gui_get_focus_owner() == line)
	await press(JOY_BUTTON_DPAD_DOWN, PAD)
	check("their own do", get_viewport().gui_get_focus_owner() != line)
	await press(JOY_BUTTON_START, 0)
	check("the other one's Start brings it over to them", menu.visible and menu.who == player and menu.part.position.x == 0.0)
	await press(JOY_BUTTON_B, 0)
	await seconds(0.3)
	check("and B closes it", not menu.visible and not get_tree().paused and player.hud.visible and two.hud.visible and not player.crouching)


func no_controller() -> void:
	Input.joy_connection_changed.emit(PAD, false)
	await ticks(2)
	check("a missing controller stops the game and asks for another", seats.card == Seats.Card.UNPLUGGED and get_tree().paused and seats.box.visible and seats.box.position.x > player.hud.size.x, seats.lines.text.replace("\n", " / "))
	await press(JOY_BUTTON_A, 0)
	check("the other one's A is no answer", seats.card == Seats.Card.UNPLUGGED)
	await press(JOY_BUTTON_A, OTHER)
	check("A on another one goes on with that", seats.card == Seats.Card.NONE and not get_tree().paused and two.controls.controller == OTHER)
	var at := two.yaw
	stick(JOY_AXIS_RIGHT_X, 0.8, OTHER)
	await seconds(0.2)
	stick(JOY_AXIS_RIGHT_X, 0.0, OTHER)
	check("and it works", not is_equal_approx(two.yaw, at))
	Input.joy_connection_changed.emit(OTHER, false)
	await ticks(2)
	Input.joy_connection_changed.emit(PAD, true)
	await ticks(2)
	check("plugging one in is enough", seats.card == Seats.Card.NONE and not get_tree().paused and two.controls.controller == PAD)


# ---------------------------------------------------------------- going out, and coming back

func leaving() -> void:
	two.pockets.goods.assign({&"timber": 7, &"rope": 3})
	two.pockets.changed.emit()
	two.needs.health = 66.0
	two.outfit.unpack({"worn": {}})
	Input.joy_connection_changed.emit(PAD, false)
	await ticks(2)
	await press(JOY_BUTTON_B, 0)
	await ticks(3)
	check("or the one who is left goes on alone", one_player() and seats.card == Seats.Card.NONE and not get_tree().paused and player.hud.size == get_viewport().get_visible_rect().size)
	check("with their own camera and their own sea", player.camera == player.head and get_viewport().get_camera_3d() == player.head and world.find_children("*", "Ocean", true, false).size() == 1 and (world.get_node("Ocean") as Ocean).layers == 1)
	check("and the shadows as they were", world.sun.directional_shadow_max_distance == 90.0)
	await press(JOY_BUTTON_START, PAD)
	two = world.players[-1]
	calm(two)
	check("someone who comes back still has their things", world.players.size() == 2 and two.pockets.goods.get(&"timber", 0) == 7 and two.pockets.goods.get(&"rope", 0) == 3 and two.hands.has(&"spear"), "%s %s" % [two.pockets.goods, two.hands.tools])


func from_the_menu() -> void:
	var menu := world.menu
	await press(JOY_BUTTON_START, PAD)
	check("the menu has a line for leaving", menu.second.is_visible_in_tree() and menu.second.text.contains("leaves"), menu.second.text)
	await press(JOY_BUTTON_DPAD_DOWN, PAD)
	await press(JOY_BUTTON_A, PAD)
	await ticks(3)
	check("which does it", one_player() and not menu.visible and not get_tree().paused)
	await press(JOY_BUTTON_START, 0)
	check("alone, the line asks for a second player", menu.second.text == "Second player" and menu.who == null and not menu.split.is_visible_in_tree())
	await press(JOY_BUTTON_DPAD_DOWN, 0)
	await press(JOY_BUTTON_A, 0)
	check("then it waits for the other controller", seats.card == Seats.Card.WAIT and menu.visible)
	await press(JOY_BUTTON_B, 0)
	check("B goes back to the menu", seats.card == Seats.Card.NONE and menu.visible)
	await press(JOY_BUTTON_A, 0)
	await press(JOY_BUTTON_A, PAD)
	check("any button on it joins, and the game goes on", world.players.size() == 2 and not menu.visible and not get_tree().paused and world.players[1].controls.controller == PAD)
	world.go_out()
	await ticks(3)
	# somebody alone with one controller, who opens the menu with it, clicks with the mouse and hands it over
	var theirs := controls.claimed.duplicate()
	controls.claimed.assign([PAD])
	await press(JOY_BUTTON_START, PAD)
	var had := controls.using_controller and menu.visible
	menu.pad.pad = -1
	menu.second.pressed.emit()
	await ticks(2)
	await press(JOY_BUTTON_A, PAD)
	check("hand over your only controller and you are shown the keyboard's names", had and world.players.size() == 2 and controls.claimed.is_empty() and not controls.using_controller and world.players[1].controls.using_controller and player.hud.hints.text.contains("W A S D") and world.players[1].hud.hints.text.contains("Left stick"), player.hud.hints.text.get_slice("\n", 0))
	world.go_out()
	await ticks(3)
	controls.claimed.assign(theirs)


func with_the_keyboard() -> void:
	await press(JOY_BUTTON_START, 0)
	await press(JOY_BUTTON_DPAD_DOWN, 0)
	await press(JOY_BUTTON_A, 0)
	await tap(KEY_SPACE)
	await ticks(3)
	two = world.players[-1]
	check("a key joins with the keyboard, when the first player has a controller", world.players.size() == 2 and two.controls.kind == PlayerInput.Kind.KEYBOARD and controls.kind == PlayerInput.Kind.CONTROLLER and controls.controller == 0)
	calm(two)
	await seconds(0.8)
	var a := player.yaw
	var b := two.yaw
	var e := InputEventMouseMotion.new()
	e.screen_relative = Vector2(200, 0)
	e.relative = Vector2(200, 0)
	Input.parse_input_event(e)
	await ticks(3)
	check("the mouse turns only them", is_equal_approx(player.yaw, a) and absf(wrapf(two.yaw - b, -PI, PI)) > 0.2)
	await tap(KEY_ESCAPE)
	check("Escape opens the menu on their half", world.menu.visible and world.menu.who == two)
	await tap(KEY_ESCAPE)
	world.go_out()
	await ticks(3)
	check("when they leave the first player has the keyboard again as well", controls.kind == PlayerInput.Kind.ANYTHING and controls.has_controller(0))


func join() -> void:
	await press(JOY_BUTTON_START, PAD)
	two = world.players[-1]
	calm(two)
	said_two.clear()
	two.said.connect(func(words: String, _s: float) -> void: said_two.append(words))
	await seconds(0.5)


# ---------------------------------------------------------------- looking after each other

## Puts both of them on the deck, a metre apart, with the first one looking at the second.
func side_by_side() -> void:
	await put_on_deck(Vector3(-0.9, 0, 0.7))
	two.go_home(Transform3D(Basis(Vector3.UP, ship.global_rotation.y), ship.to_global(Vector3(0.3, 0.05, 0.7))))
	await seconds(0.5)


func hurt_badly(who: Player) -> void:
	who.needs.process_mode = Node.PROCESS_MODE_INHERIT
	who.needs.harm(500.0, &"cut")


func going_down() -> void:
	await join()
	await side_by_side()
	two.pockets.goods.assign({&"rope": 4})
	hurt_badly(two)
	await seconds(1.0)
	check("out of health, with a mate about, you go down and keep your things", two.mode == Player.Mode.DOWN and two.mate.is_down() and two.pockets.goods.get(&"rope", 0) == 4 and world.drift.bags().is_empty())
	check("you lie low and are told what happens", two.camera.global_position.y - two.global_position.y < 0.7 and two.hud.use_label.text.contains("mate"), two.hud.use_label.text.replace("\n", " / "))
	check("the picture is dim", two.hud.fader.modulate.a > 0.2 and player.hud.fader.modulate.a < 0.05)
	var at := two.global_position
	stick(JOY_AXIS_LEFT_Y, -1.0, PAD)
	await seconds(0.5)
	stick(JOY_AXIS_LEFT_Y, 0.0, PAD)
	check("you can't walk", ship.to_local(two.global_position).distance_to(ship.to_local(at)) < 0.3 and two.mode == Player.Mode.DOWN)
	look_at_spot(two.global_position + Vector3.UP * 0.2)
	await ticks(3)
	check("your mate sees what to do", player.hud.use_label.visible and player.hud.use_label.text.contains("help your mate"), player.hud.use_label.text)
	button(JOY_BUTTON_X, true, 0)
	await seconds(2.0)
	check("a ring fills while they hold the button", player.mate.held_for > 0.4 and player.mate.held_for < 0.6 and player.hud.sight.power > 0.4, "%.2f" % player.mate.held_for)
	button(JOY_BUTTON_X, false, 0)
	await ticks(4)
	check("letting go starts it again", player.mate.held_for == 0.0 and two.mate.is_down())
	button(JOY_BUTTON_X, true, 0)
	await seconds(4.2)
	button(JOY_BUTTON_X, false, 0)
	await seconds(0.7)
	check("after four seconds you are up again", two.mode == Player.Mode.WALK and not two.mate.is_down() and absf(two.needs.health - 30.0) < 3.0 and two.hud.fader.modulate.a < 0.05, "health %.0f" % two.needs.health)
	hurt_badly(two)
	await seconds(1.0)
	var left := two.mate.down_for
	await seconds(left + 5.0)
	check("if nobody comes you pass out as always", not two.mate.is_down() and two.mode == Player.Mode.WALK and two.needs.health > 40.0 and world.drift.bags().size() == 1 and two.pockets.is_empty(), "health %.0f, %d bags" % [two.needs.health, world.drift.bags().size()])
	clear_the_sea()
	hurt_badly(two)
	await seconds(0.5)
	hurt_badly(player)
	await seconds(5.0)
	check("with both of them down, both pass out", not two.mate.is_down() and not player.mate.is_down() and player.needs.health > 40.0 and two.needs.health > 40.0 and not world.get("_out_cold"))
	hurt_badly(two)
	await seconds(0.4)
	button(JOY_BUTTON_X, true, PAD)
	await seconds(1.9)
	button(JOY_BUTTON_X, false, PAD)
	await seconds(3.5)
	check("or you hold the button to pass out now", not two.mate.is_down() and two.needs.health > 40.0)
	calm(player)
	calm(two)


func hauled_aboard() -> void:
	await side_by_side()
	await put_on_deck(Vector3(-0.8, 0, 1.25), PI)
	two.go_home(Transform3D(Basis(Vector3.UP, ship.global_rotation.y), ship.to_global(Vector3(-0.8, -1.4, 2.7))))
	await seconds(0.6)
	check("one is in the water", two.mode == Player.Mode.SWIM, "%s" % ship.to_local(two.global_position))
	look_at_spot(two.head.global_position)
	two.pitch = -0.6
	await ticks(3)
	check("someone who looks down is not pulled up", player.mate.words == "", player.mate.words)
	for i in 6:
		_look(two, player.global_position + Vector3.UP * 1.1)
		look_at_spot(two.head.global_position)
		await ticks(1)
	check("a swimmer who looks up at you can be", player.hud.use_label.text.contains("Pull your mate"), player.hud.use_label.text)
	button(JOY_BUTTON_X, true, 0)
	await ticks(3)
	button(JOY_BUTTON_X, false, 0)
	await seconds(1.2)
	check("one press, and they are aboard", two.mode == Player.Mode.WALK and two.ship == ship and two.is_on_floor(), "%s" % ship.to_local(two.global_position))
	two.go_home(Transform3D(Basis(Vector3.UP, ship.global_rotation.y), ship.to_global(Vector3(-0.8, -1.4, 2.7))))
	await seconds(0.3)
	hurt_badly(two)
	await seconds(1.5)
	check("someone who is down floats", two.mode == Player.Mode.DOWN and absf(two.depth - 0.16) < 0.3 and not two.eyes_under, "%.2f m deep" % two.depth)
	for i in 4:
		look_at_spot(two.head.global_position)
		await ticks(1)
	button(JOY_BUTTON_X, true, 0)
	await ticks(3)
	button(JOY_BUTTON_X, false, 0)
	await seconds(1.2)
	check("and can be pulled aboard, still down", two.mode == Player.Mode.DOWN and two.mate.is_down() and two.ship == ship, "%s" % ship.to_local(two.global_position))
	for i in 4:
		look_at_spot(two.global_position + Vector3.UP * 0.2)
		await ticks(1)
	button(JOY_BUTTON_X, true, 0)
	await seconds(4.3)
	button(JOY_BUTTON_X, false, 0)
	await seconds(0.3)
	check("and helped up there", two.mode == Player.Mode.WALK and two.needs.health > 25.0)
	calm(two)
	var mark := player.hud.get_node("MateMark") as MateMark
	check("a mark shows where your mate is", mark.visible and mark.size == player.hud.size)


func _look(who: Player, spot: Vector3) -> void:
	var d := spot - who.head.global_position
	who.yaw = atan2(-d.x, -d.z) - (who.ship.global_rotation.y if who.ship else 0.0)
	who.pitch = atan2(d.y, Vector2(d.x, d.z).length())


func both_rest() -> void:
	ship.deck.add_floor(&"floor", Vector2i(1, 0))
	ship.deck.add_floor(&"floor", Vector2i(1, -1))
	var bunks := [ship.deck.add_thing(&"bunk", Vector2i(1, 0), 0) as Bunk, ship.deck.add_thing(&"bunk", Vector2i(1, -1), 0) as Bunk]
	await seconds(0.5)
	two.needs.until_tired = 0.0
	player.needs.until_tired = 0.0
	var hour: float = Weather.hour
	bunks[0].use(two)
	await seconds(1.5)
	check("one who lies down rests alone, and no time goes by", two.mode == Player.Mode.DOWN and absf(Weather.hour - hour) < 0.3 and two.needs.health == 100.0 and not two.mate.is_down() and player.hud.fader.modulate.a < 0.05, "%d, hour %.2f and %.2f, health %.0f, %.2f" % [two.mode, hour, Weather.hour, two.needs.health, player.hud.fader.modulate.a])
	check("they are told what it waits for", two.hud.message.text.contains("your mate lies down"), two.hud.message.text.replace("\n", " / "))
	await press(JOY_BUTTON_X, PAD)
	await seconds(1.0)
	check("and can get up again", two.mode == Player.Mode.WALK and two.hud.fader.modulate.a < 0.05 and not two.controls.in_list)
	two.needs.until_tired = 0.0
	bunks[0].use(two)
	await seconds(1.0)
	bunks[1].use(player)
	await seconds(4.0)
	check("when both lie down the hours go by", absf(Weather.hour - fposmod(hour + 3.0, 24.0)) < 0.1 or Weather.hour < 7.0, "%.1f, then %.1f" % [hour, Weather.hour])
	check("and both wake up", two.mode == Player.Mode.WALK and player.mode == Player.Mode.WALK and two.hud.fader.modulate.a < 0.05 and player.hud.fader.modulate.a < 0.05 and not two.controls.in_list and not two.controls.asleep and not player.controls.asleep)


# ---------------------------------------------------------------- saving

func kept() -> void:
	Saves.in_tests_too = true
	two.pockets.goods.assign({&"plastic": 9})
	two.hands.tools.assign([&"hook", &"spear"])
	player.pockets.goods.assign({&"timber": 5})
	check("a raft with two people on it is saved", world.saves.save_now())
	await open_world()
	seats = world.get_node("Screen/Seats")
	await seconds(1.0)
	check("one person comes back to it alone", one_player() and player.pockets.goods.get(&"timber", 0) == 5 and player.pockets.goods.get(&"plastic", 0) == 0, str(player.pockets.goods))
	controls.claim(0)
	await tap(KEY_1)
	await join()
	check("and the second one still has their things", two.pockets.goods.get(&"plastic", 0) == 9 and two.hands.has(&"spear"), "%s %s" % [two.pockets.goods, two.hands.tools])
	two.pockets.goods.assign({&"plastic": 8})
	world.go_out()
	await ticks(3)
	check("saving after they have left keeps them too", world.saves.save_now() or world.saves.problem == "")
	await open_world()
	seats = world.get_node("Screen/Seats")
	await seconds(1.0)
	await press(JOY_BUTTON_RIGHT_SHOULDER, 0)
	check("a controller that is touched before anything else is the first player's, without a question", controls.claimed == [0] and controls.using_controller and not seats.box.visible)
	await join()
	check("as they were when they left", two.pockets.goods.get(&"plastic", 0) == 8, str(two.pockets.goods))
	# the first player leaves: the one who stays is the first from now on, with their own things
	player.pockets.goods.assign({&"timber": 3})
	controls.kind = PlayerInput.Kind.CONTROLLER
	controls.controller = 0
	Input.joy_connection_changed.emit(0, false)
	await ticks(2)
	await press(JOY_BUTTON_B, PAD)
	await ticks(5)
	check("when the first player leaves, the other one goes on as they were", one_player() and player.pockets.goods.get(&"plastic", 0) == 8 and controls.has_controller(PAD), "%s %s" % [player.pockets.goods, controls.claimed])
	check("and the first one's things are kept", int(world.saves.person(1).goods.get(&"timber", 0)) == 3, str(world.saves.person(1).goods))
	Saves.in_tests_too = false
