extends "res://workshop/tests/test_kit.gd"
## The list of things to make, and build mode, worked with real keys, a mouse and a controller.
##
## No price is written in here. They all come from the catalogue and from Builder.MEND, so change those as you like.

const BOW := Vector2i(-1, -2) ## the empty cell in front of the first four

var bag: BagScreen
var list: CraftList
var panel: BuildPanel
var b: Builder
var plenty: Dictionary[StringName, int] = {} ## all that fits in your pockets
var made: Array[StringName] = []
var mends := 0 ## how many times the game said that something was mended
var noise := "" ## the first thing that happened when nothing should have


func _init() -> void:
	peaceful = true
	for good: StringName in Catalogue.GOODS.keys().slice(0, Pockets.SLOTS): # a full pile in every slot
		plenty[good] = Pockets.PILE


func run() -> void:
	find_everything()
	prices()
	await the_list()
	await fits_half_a_screen()
	await closing()
	await picking()
	await every_piece()
	await turning()
	await not_enough()
	await taking_apart()
	await mending()
	await guard_on_a_chewed_piece()
	await nets_keep_teeth_off()
	await in_the_way()
	await edges()
	await leaving()
	await over_a_gap()
	await with_a_controller()
	await by_hand()
	await mashing(false)
	await mashing(true)


# ---------------------------------------------------------------- helpers

func find_everything() -> void:
	bag = BagScreen.of(player)
	list = world.hud.get_node("CraftList")
	panel = list.get_node("Panel")
	b = player.builder
	player.made.connect(func(kind: StringName) -> void: made.append(kind))
	player.mended.connect(func() -> void: mends += 1)


## A small raft with nothing on it, only the hook in your hands, and this much in your pockets.
func start_with(goods: Dictionary, cells: Array = Deck.FIRST, at := Vector3(0.75, 0, 0.75)) -> void:
	let_go()
	if not idle(): # the last part left the list or build mode on
		await tap(KEY_C)
		await ticks(3)
	await raft(cells)
	player.hands.turn_out()
	player.hands.hook.put_away()
	player.pockets.turn_out()
	give(goods)
	made.clear()
	mends = 0
	await put_on_deck(at)
	player.pitch = 0.0
	await ticks(3)


func pocket(kind: StringName) -> int:
	return player.pockets.goods.get(kind, 0)


## Is this what is in your pockets, no more and no less?
func carrying(goods: Dictionary) -> bool:
	for good in Catalogue.GOODS:
		if pocket(good) != int(goods.get(good, 0)):
			return false
	return true


func fill_up() -> void:
	player.pockets.turn_out()
	give(plenty)


func cost(kind: StringName) -> Dictionary:
	return Catalogue.RECIPES[kind].cost


## Some goods and some more. Use -1 to take the second lot away.
func plus(some: Dictionary, more: Dictionary, times := 1) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for good in Catalogue.GOODS:
		out[good] = int(some.get(good, 0)) + int(more.get(good, 0)) * times
	return out


## One too few of the first thing it takes, and none of the rest.
func almost(kind: StringName) -> Dictionary[StringName, int]:
	var first: StringName = cost(kind).keys()[0]
	return {first: int(cost(kind)[first]) - 1}


## How many of these one person can carry the goods for.
func fits(kind: StringName) -> int:
	var most := 99
	for good: StringName in cost(kind):
		most = mini(most, Catalogue.CARRY / int(cost(kind)[good]))
	return most


## What the game should say when you want this and have only that.
func need_words(goods: Dictionary, have := {}) -> String:
	var parts: Array[String] = []
	for good in Catalogue.GOODS:
		var short := int(goods.get(good, 0)) - int(have.get(good, 0))
		if short > 0:
			parts.append("%d more %s" % [short, Catalogue.GOODS[good].to_lower()])
	var start := ", ".join(parts.slice(0, -1))
	return "You need " + (start + " and " if start != "" else "") + parts[-1]


## Looks at a cell of the raft, so far above its middle.
func aim_at(cell: Vector2i, high := 0.0) -> void:
	look_at_spot(ship.to_global(Deck.centre_of(cell) + Vector3.UP * high))
	await ticks(3)


## Opens the list and goes to a line, the way a person would.
func go_to_line(kind: StringName) -> void:
	if not list.open:
		await tap(KEY_TAB)
		await ticks(2)
	if not list.open: # the bag opens at the page you had last, and that may be another one
		list.show_list()
		await ticks(2)
	var want := line_of(kind)
	for i in 400:
		if want < 0 or list.at == want:
			break
		await tap(KEY_S if want > list.at else KEY_W)
		await ticks(2)


func line_of(kind: StringName) -> int:
	for i in list._lines.size():
		if list._lines[i].kind == kind:
			return i
	return -1


func pick(kind: StringName) -> void:
	await go_to_line(kind)
	await tap(KEY_SPACE)
	await ticks(3)


## Goes through the pieces in build mode until this one comes up.
func change_to(kind: StringName) -> void:
	for i in Builder.GROUPS.size():
		if Builder.group_of(b.kind) != Builder.group_of(kind):
			await tap(KEY_T)
			await ticks(2)
	for i in Builder.pieces().size():
		if b.kind != kind:
			await tap(KEY_X)
			await ticks(2)


## Holds the button that takes things apart.
func hold_e(time := 0.7) -> void:
	key(KEY_E, true)
	await seconds(time)
	key(KEY_E, false)
	await ticks(3)


## Did the goals hear about this one thing, once?
func told(kind: StringName) -> bool:
	return made.size() == 1 and made[0] == kind


func idle() -> bool:
	return not b.active and not bag.open and not controls.in_list


func says(words: String) -> bool:
	return panel.says.text.contains(words)


## Walks from piece to piece with the W key, going round any gaps.
func walk_to_cell(goal: Vector2i) -> bool:
	if not ship.deck.floors.has(goal): # that would be a walk into the sea
		return false
	var from := Deck.cell_at(on_deck())
	var came: Dictionary[Vector2i, Vector2i] = {goal: goal}
	var todo: Array[Vector2i] = [goal]
	while not todo.is_empty() and not came.has(from):
		var at: Vector2i = todo.pop_front()
		for s in Deck.SIDES:
			if ship.deck.floors.has(at + s) and not came.has(at + s):
				came[at + s] = at
				todo.append(at + s)
	if not came.has(from):
		return false
	while from != goal:
		from = came[from]
		if not await walk_straight(Deck.centre_of(from)):
			return false
	return true


func walk_straight(to: Vector3) -> bool:
	for i in 150:
		var d := (to - on_deck()) * Vector3(1, 0, 1)
		if d.length() < 0.22:
			break
		face(ship.to_global(to))
		key(KEY_W, true)
		await ticks(1)
	key(KEY_W, false)
	return ((to - on_deck()) * Vector3(1, 0, 1)).length() < 0.5


# ---------------------------------------------------------------- the list

## The rest of this file goes by the prices in the catalogue, so they have to make sense.
func prices() -> void:
	var odd: Array[String] = []
	for kind in Catalogue.RECIPES:
		if cost(kind).is_empty():
			odd.append("%s is free" % kind)
		for good: StringName in cost(kind):
			if not Catalogue.GOODS.has(good) or cost(kind)[good] < 1 or cost(kind)[good] > Catalogue.CARRY:
				odd.append("%s takes %d %s" % [kind, cost(kind)[good], good])
	check("one person can carry the goods for each thing", odd.is_empty(), ", ".join(odd))
	var less := false
	var more := false
	for good in Catalogue.GOODS:
		less = less or Builder.MEND.get(good, 0) < cost(&"floor").get(good, 0)
		more = more or Builder.MEND.get(good, 0) > cost(&"floor").get(good, 0)
	check("a mend costs less than a new floor piece", less and not more, Catalogue.in_words(Builder.MEND))


func the_list() -> void:
	await start_with({})
	var mouse_was := Input.mouse_mode
	var at_first := list.at
	key(KEY_TAB, true)
	await ticks(2)
	check("Tab opens the list at once", list.open and controls.in_list and list.list.visible, "line %d" % at_first)
	key(KEY_TAB, false)
	var sea_was: float = sea.get("time")
	var spot := on_deck()
	var faced := player.yaw
	key(KEY_W, true)
	key(KEY_A, true)
	await seconds(0.5)
	let_go()
	check("the game goes on behind it", not get_tree().paused and float(sea.get("time")) > sea_was + 0.4 and Input.mouse_mode == mouse_was)
	check("and your feet stay where they are", on_deck().distance_to(spot) < 0.03, "%.3f m" % on_deck().distance_to(spot))
	while list.at > 0:
		await tap(KEY_W)
		await ticks(2)
	await tap(KEY_S)
	await ticks(2)
	check("S goes down one line", list.at == 1)
	await tap(KEY_DOWN)
	await ticks(2)
	check("so does the down arrow", list.at == 2)
	key(KEY_S, true)
	key(KEY_S, false) # let go before the next picture
	await ticks(3)
	check("and a tap too quick to see", list.at == 3, "line %d" % list.at)
	await tap(KEY_UP)
	await ticks(2)
	await tap(KEY_UP)
	await click(MOUSE_BUTTON_WHEEL_UP)
	check("the up arrow and the wheel go up", list.at == 0, "line %d" % list.at)
	await click(MOUSE_BUTTON_WHEEL_DOWN)
	check("the wheel goes down", list.at == 1)
	await point_at_line(3)
	check("the mouse has a pointer that moves it too, and not your head", list.at == 3 and bag.pointer.visible and is_equal_approx(player.yaw, faced), "line %d" % list.at)
	key(KEY_S, true)
	await seconds(0.6 + 0.12 * list._lines.size()) # the more there is to make, the longer it takes
	key(KEY_S, false)
	check("holding S runs to the end and stops", list.at == list._lines.size() - 1, "line %d of %d" % [list.at, list._lines.size()])
	await tap(KEY_B)
	await ticks(3)
	check("B does nothing while the list is open", list.open and not b.active)
	await tap(KEY_TAB)
	await ticks(2)
	check("Tab closes it", idle())
	await seconds(0.3)
	check("and it is gone from the screen", not list.list.visible)

	key(KEY_S, true) # already walking backwards when it opens
	await seconds(0.2)
	while list.at > 2:
		list.at = 2 # start in the middle
	await tap(KEY_TAB)
	await seconds(0.6)
	check("a key that was already down doesn't run the list", list.at == 2, "line %d" % list.at)
	key(KEY_S, false)
	await ticks(3)
	await tap(KEY_S)
	await ticks(2)
	check("until it is pressed again", list.at == 3)
	await tap(KEY_TAB)

	await start_with(plenty)
	await go_to_line(&"floor")
	key(KEY_W, true) # still going up the list when it is picked
	await ticks(20)
	await tap(KEY_SPACE)
	var spot_then := on_deck()
	await seconds(0.4)
	var stayed := on_deck().distance_to(spot_then) < 0.05
	key(KEY_W, false)
	await ticks(3)
	key(KEY_W, true)
	await seconds(0.3)
	key(KEY_W, false)
	check("a key meant for the list doesn't walk you off afterwards", b.active and stayed and on_deck().distance_to(spot_then) > 0.4, "%.2f m" % on_deck().distance_to(spot_then))
	await tap(KEY_C)
	await put_on_deck(Vector3(0.75, 0, 1.2))
	key(KEY_W, true) # walking all along
	await ticks(6)
	await tap(KEY_TAB)
	await tap(KEY_TAB)
	spot_then = on_deck()
	await seconds(0.4)
	key(KEY_W, false)
	check("but if you were walking, you walk on", idle() and on_deck().distance_to(spot_then) > 0.6, "%.2f m" % on_deck().distance_to(spot_then))


## Moves the mouse until its pointer is on this line.
func point_at_line(i: int) -> void:
	for turn in 3: # the first bit only brings it up
		var spot: Vector2 = list.list.position + (list.view.position + Vector2(300, list._lines[i].y - list._scroll + 30.0)) * list.list.scale
		await move_mouse(spot - bag.pointer.position if bag.pointer.visible else Vector2(2, 2))


## "by" is in the measure of the screen parts, not of the window.
func move_mouse(by: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.screen_relative = by * maxf(get_tree().root.get_final_transform().get_scale().y, 0.1)
	Input.parse_input_event(move)
	await ticks(3)


## There is room for it on half of a split screen, side by side or one above the other.
func fits_half_a_screen() -> void:
	await start_with(plenty)
	await tap(KEY_TAB)
	await seconds(0.3)
	var fine := true
	for half: Vector2 in [Vector2(960, 1080), Vector2(1920, 540), Vector2(1440, 1080), Vector2(1920, 1080), Vector2(960, 540)]:
		bag.size = half
		list.size = half
		await ticks(3)
		var room := Rect2(Vector2.ZERO, half)
		var sheet := Rect2(bag.sheet.position, bag.sheet.size * bag.sheet.scale)
		fine = fine and room.encloses(sheet)
		for c: Control in [list.view, bag.help, bag.tabs]:
			var home: Control = list.list if c == list.view else bag.sheet
			fine = fine and sheet.encloses(Rect2(home.position + c.position * home.scale, c.size * home.scale))
		for c: Control in [panel.get_node("Box"), panel.buttons]:
			fine = fine and room.encloses(Rect2(Vector2(half.x / 2.0, half.y) + c.position * panel.scale, c.size * panel.scale))
	list.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	check("the list and the panel fit on half a screen", fine)
	await tap(KEY_TAB)


## Each way out, with the button kept down afterwards. None of them may do anything in the game.
func closing() -> void:
	await start_with(plenty)
	for way: Array in [["Tab", KEY_TAB, 0], ["C", KEY_C, 0], ["right click", 0, MOUSE_BUTTON_RIGHT]]:
		await tap(KEY_TAB)
		await ticks(3)
		if way[1]:
			key(way[1], true)
		else:
			mouse(way[2], true)
		await ticks(2)
		var shut := idle()
		var quiet_after := await nothing_happens(0.5)
		if way[1]:
			key(way[1], false)
		else:
			mouse(way[2], false)
		quiet_after = quiet_after and await nothing_happens(0.3)
		check("%s closes it and does nothing else" % way[0], shut and quiet_after, noise)
	key(KEY_C, true)
	await seconds(0.3)
	check("C crouches again when it is pressed again", player.crouching)
	key(KEY_C, false)
	await seconds(0.3)
	for way: Array in [["Space", KEY_SPACE, 0], ["left click", 0, MOUSE_BUTTON_LEFT], ["F", KEY_F, 0]]:
		player.hands.turn_out()
		fill_up()
		await go_to_line(&"spear")
		if way[1]:
			key(way[1], true)
		else:
			mouse(way[2], true)
		await ticks(3)
		var got := player.hands.has(&"spear") and idle()
		var quiet_after := await nothing_happens(0.6)
		let_go()
		quiet_after = quiet_after and await nothing_happens(0.3)
		check("%s makes a spear and does nothing else" % way[0], got and quiet_after, noise)


## Watches for a while: no jump, no crouch, no throw, no stab, no building. Says what it was in "noise".
func nothing_happens(time: float) -> bool:
	noise = ""
	for i in roundi(time * 60.0):
		await get_tree().physics_frame
		if noise != "": continue
		if player.crouching: noise = "a crouch"
		elif absf(on_deck().y) >= 0.08 or player.mode != Player.Mode.WALK: noise = "off the deck"
		elif player.hands.hook.state != HookTool.State.IN_HAND: noise = "the hook went out"
		elif not player.hands.spear._done: noise = "a stab"
		elif not idle(): noise = "the list or build mode came up"
	return noise == ""


func picking() -> void:
	check("what is missing is put in plain words", Builder.short_words({&"rope": 1}) == "You need 1 more rope"
			and Builder.short_words({&"rope": 1, &"timber": 2}) == "You need 2 more timber and 1 more rope"
			and Builder.short_words({&"timber": 2, &"plastic": 1, &"rope": 3}) == "You need 2 more timber, 1 more plastic and 3 more rope")
	await start_with(almost(&"spear"))
	await pick(&"spear")
	check("a spear you can't pay for isn't made", list.open and not player.hands.has(&"spear") and carrying(almost(&"spear")) and made.is_empty())
	check("and it says what is missing", list.help.text == need_words(cost(&"spear"), almost(&"spear")), list.help.text)
	player.pockets.turn_out()
	give(almost(&"still"))
	await pick(&"still")
	check("nor does a still start build mode", list.open and not b.active and list.help.text == need_words(cost(&"still"), almost(&"still")), list.help.text)
	player.pockets.turn_out()
	give(cost(&"spear"))
	await pick(&"spear")
	check("with just enough it is made at once", idle() and player.hands.has(&"spear") and player.hands.holding == &"spear" and told(&"spear"))
	check("and paid for", player.pockets.is_empty(), str(player.pockets.goods))
	fill_up()
	await pick(&"spear")
	check("one spear is enough", list.open and carrying(plenty) and told(&"spear") and list.help.text == "You already have one", list.help.text)
	player.hands.turn_out()
	await pick(&"spear")
	check("with more than enough it takes only what it costs", player.hands.has(&"spear") and carrying(plus(plenty, cost(&"spear"), -1)), str(player.pockets.goods))
	fill_up()
	await pick(&"net")
	check("picking a net starts build mode with a net", b.active and b.kind == &"net" and not list.open)
	await tap(KEY_C)
	await ticks(2)
	await tap(KEY_B)
	await ticks(2)
	check("B goes straight back to it", b.active and b.kind == &"net")
	await tap(KEY_B)
	await ticks(2)
	check("and out again", idle())


# ---------------------------------------------------------------- building

func every_piece() -> void:
	await start_with(plenty)
	for one: Array in [[&"floor", BOW], [&"net", Vector2i(0, -2)], [&"guard", BOW], [&"still", BOW], [&"locker", Vector2i(-1, -1)], [&"bunk", Vector2i(0, -1)]]:
		var kind: StringName = one[0]
		var cell: Vector2i = one[1]
		fill_up()
		await pick(kind)
		await aim_at(cell)
		var right_spot := b.active and b.found and b.cell == cell and b.trouble() == ""
		await get_tree().process_frame
		var seen: bool = b._ghost.visible and b._ghost.kind == kind
		await click()
		await seconds(0.3)
		var piece: FloorPiece = ship.deck.floors.get(cell)
		var there := piece != null
		match Catalogue.RECIPES[kind].goes:
			&"beside": there = there and piece.kind == kind
			&"on": there = there and piece.thing != null and piece.thing.kind == kind
			&"round": there = there and piece.guarded
		var paid := carrying(plus(plenty, cost(kind), -1))
		check("%s: found the spot, drew it, built it, paid once, told the goals" % kind, right_spot and seen and there and paid and told(kind),
				"spot %s drawn %s there %s paid %s %s" % [right_spot, seen, there, paid, b.trouble()])
		check("  and you can keep building", b.active)
		made.clear()
		await tap(KEY_C)
	await seconds(0.3)
	check("none of it threw you about", player.mode == Player.Mode.WALK and player.ship == ship and absf(on_deck().y) < 0.05)
	check("your hands are back to the hook", player.hands.hook.state == HookTool.State.IN_HAND)

	await start_with(almost(&"floor"))
	var locker := ship.deck.add_thing(&"locker", Vector2i(-1, -1), 0) as Locker
	for good in Catalogue.GOODS:
		locker.goods[good] = Catalogue.LOCKER
	var all := plus(almost(&"floor"), locker.goods)
	await pick(&"floor")
	await aim_at(BOW)
	await click()
	await ticks(5)
	check("a locker aboard pays for what your pockets can't", ship.deck.floors.has(BOW) and player.pockets.is_empty() and locker.goods == plus(all, cost(&"floor"), -1), str(locker.goods))


## Things face whoever builds them, from every side, and turn a quarter at a time.
func turning() -> void:
	var cells: Array = Deck.FIRST.duplicate()
	for x in range(-3, 3):
		for y in range(-3, 3):
			if not cells.has(Vector2i(x, y)):
				cells.append(Vector2i(x, y))
	await start_with(plenty, cells)
	var cell := Vector2i(1, 1)
	var fine := true
	for from: Vector3 in [Vector3(0, 0, 1.4), Vector3(1.4, 0, 0), Vector3(0, 0, -1.4), Vector3(-1.4, 0, 0)]:
		fill_up()
		await put_on_deck(Deck.centre_of(cell) + from)
		await pick(&"still")
		await aim_at(cell)
		await click()
		await ticks(20)
		var t := ship.deck.floors[cell].thing
		var front := t.transform.basis.z if t else Vector3.ZERO
		fine = fine and front.dot(from.normalized()) > 0.99
		await tap(KEY_C)
		if t:
			ship.deck.remove_thing(cell)
	check("a still faces you from all four sides", fine)
	await put_on_deck(Deck.centre_of(cell) + Vector3(0, 0, 1.4))
	fill_up()
	await pick(&"still")
	await aim_at(cell)
	var faced := b.turn
	await click(MOUSE_BUTTON_RIGHT)
	check("right click turns it a quarter", b.turn == (faced + 1) % 4)
	await tap(KEY_R)
	await ticks(1)
	check("and R another quarter", b.turn == (faced + 2) % 4)
	await click()
	await ticks(20)
	check("it is built the way it was turned", ship.deck.floors[cell].thing != null and ship.deck.floors[cell].thing.turn == (faced + 2) % 4)
	fill_up()
	await click()
	await ticks(3)
	check("clicking twice doesn't build two", ship.deck.things().size() == 1 and carrying(plenty) and not b.found and says("nothing on it"), panel.says.text)
	await aim_at(cell + Vector2i(-1, 0))
	check("but the next piece along is ready for one", b.found and b.cell == cell + Vector2i(-1, 0))
	var tool := player.hands.holding
	await click(MOUSE_BUTTON_WHEEL_DOWN)
	await ticks(1)
	var next := b.kind
	await click(MOUSE_BUTTON_WHEEL_UP)
	await ticks(1)
	check("the wheel changes the piece, there and back", next != &"still" and Builder.group_of(next) == &"things" and b.kind == &"still" and player.hands.holding == tool, "%s, %s" % [next, b.kind])
	await tap(KEY_C)


func not_enough() -> void:
	await start_with(almost(&"floor"))
	await tap(KEY_B)
	await ticks(2)
	await change_to(&"floor")
	await aim_at(BOW)
	check("you can look without the goods", b.active and b.found and b.trouble() == "")
	await click()
	await ticks(3)
	check("but not build", ship.deck.floors.size() == 4 and carrying(almost(&"floor")) and made.is_empty() and b.active)
	check("and it says what is missing", panel.says.text == need_words(cost(&"floor"), almost(&"floor")), panel.says.text)
	var many := mini(2, fits(&"floor"))
	give(plus(plus({}, cost(&"floor"), many), almost(&"floor"), -1))
	for i in many * 2: # twice as many clicks as there are goods for
		await click()
		await seconds(0.2)
	check("it builds until the goods run out", ship.deck.floors.size() == 4 + many and made.size() == many and player.pockets.is_empty(), "%d pieces" % ship.deck.floors.size())
	await tap(KEY_C)


func taking_apart() -> void:
	await start_with({}, Deck.FIRST + [BOW])
	ship.deck.guard(BOW)
	ship.deck.add_thing(&"still", BOW, 0)
	await tap(KEY_B)
	await aim_at(BOW, 0.5)
	check("looking at a still offers to take it apart", b.undo.get("kind") == &"still" and panel.buttons.text.contains("take apart the water still"), panel.buttons.text)
	await tap(KEY_E)
	await seconds(0.6)
	check("a tap isn't enough", ship.deck.floors[BOW].thing != null)
	key(KEY_E, true)
	await seconds(0.3)
	check("a ring fills while you hold", panel.ring.visible and panel.ring.power > 0.3 and panel.ring.power < 0.9, "%.2f" % panel.ring.power)
	await seconds(1.5)
	check("holding it takes only the still", ship.deck.floors[BOW].thing == null and ship.deck.floors[BOW].guarded)
	key(KEY_E, false)
	check("and gives back all it cost", carrying(cost(&"still")), str(player.pockets.goods))
	player.pockets.turn_out()
	await ticks(3)
	await aim_at(BOW)
	await hold_e()
	check("then the guard", ship.deck.floors.has(BOW) and not ship.deck.floors[BOW].guarded and carrying(cost(&"guard")), str(player.pockets.goods))
	player.pockets.turn_out()
	await hold_e()
	check("then the floor piece", not ship.deck.floors.has(BOW) and carrying(cost(&"floor")), str(player.pockets.goods))
	player.pockets.turn_out()
	await aim_at(Vector2i(-1, -1))
	check("the first four stay for good", b.undo.is_empty())
	ship.deck.add_floor(&"floor", BOW).bitten()
	await aim_at(BOW)
	await hold_e()
	check("a chewed one gives back less, by what a mend costs", not ship.deck.floors.has(BOW) and carrying(plus(cost(&"floor"), Builder.MEND, -1)), str(player.pockets.goods))
	await tap(KEY_C)

	await start_with({}, Deck.FIRST + [BOW, Vector2i(-1, -3)])
	await tap(KEY_B)
	await aim_at(BOW)
	await hold_e()
	check("a piece that holds another stays", ship.deck.floors.has(BOW) and says("holds the rest"), panel.says.text)
	await tap(KEY_C)

	await start_with({}, Deck.FIRST + [BOW], Deck.centre_of(BOW))
	await tap(KEY_B)
	player.pitch = -1.5
	await ticks(3)
	await hold_e()
	check("so does the one you stand on", ship.deck.floors.has(BOW) and says("Step off it"), panel.says.text)
	await tap(KEY_C)

	# Some in your pockets and some in the locker. With what the locker cost, it comes to just as much as you can carry.
	var mine: Dictionary[StringName, int] = {}
	for good in Catalogue.GOODS:
		mine[good] = (int(plenty.get(good, 0)) - int(cost(&"locker").get(good, 0))) / 4
	var inside := plus(plus(plenty, cost(&"locker"), -1), mine, -1)
	await start_with(mine)
	var locker := ship.deck.add_thing(&"locker", Vector2i(-1, -1), 0) as Locker
	locker.goods = inside.duplicate()
	await tap(KEY_B)
	await aim_at(Vector2i(-1, -1), 0.4)
	await hold_e()
	check("a locker gives back what was in it", ship.deck.things().is_empty() and carrying(plenty), str(player.pockets.goods))
	player.pockets.turn_out()
	give(mine)
	inside[&"timber"] += 1
	locker = ship.deck.add_thing(&"locker", Vector2i(-1, -1), 0) as Locker
	locker.goods = inside.duplicate()
	await hold_e()
	check("but not if that is one more than you can carry", ship.deck.things().size() == 1 and carrying(mine) and locker.goods == inside and says("no room for the timber"), panel.says.text)
	await tap(KEY_C)

	await start_with({})
	world.drift.process_mode = Node.PROCESS_MODE_INHERIT
	var net := ship.deck.add_floor(&"net", BOW) as CatchNet
	var caught := {&"timber": 2}
	var plank := world.drift.drop(&"plank", ship.to_global(Deck.centre_of(BOW)) + Vector3.DOWN * 0.3, caught.duplicate())
	await seconds(0.5)
	check("a plank drifts into the net", net.held.size() == 1 and net.held[0] == plank)
	await tap(KEY_B)
	await aim_at(BOW)
	await hold_e()
	await seconds(0.6)
	check("a net gives back its catch too", not ship.deck.floors.has(BOW) and carrying(plus(cost(&"net"), caught)), str(player.pockets.goods))
	await tap(KEY_C)
	quiet()


## Any piece that goes in the water mends a chewed one, whatever kind that is, and for no more than a mend costs.
func mending() -> void:
	await start_with(plus({}, Builder.MEND, 2), Deck.FIRST + [BOW])
	var piece := ship.deck.floors[BOW]
	var boards := piece.get_node("Boards") as MeshInstance3D
	var whole := boards.mesh
	piece.bitten()
	piece.bitten()
	var chewed := boards.mesh
	await tap(KEY_B)
	await ticks(2)
	await change_to(&"floor")
	await aim_at(BOW)
	check("a chewed piece can be mended", b.mending and b.cell == BOW and panel.title.text == "Mend the floor piece", panel.title.text)
	await click()
	await ticks(30)
	check("for the price of a mend", piece.bites == 0 and carrying(Builder.MEND) and boards.mesh == whole and chewed != whole, str(player.pockets.goods))
	check("and then it can be left alone", not b.mending)
	check("the goals hear of a mend, and not of a new piece", mends == 1 and made.is_empty(), "%d mended, made %s" % [mends, made])
	await tap(KEY_C)

	await start_with(Builder.MEND)
	await pick(&"floor")
	check("with nothing to mend, the goods for a mend don't get you a floor piece", list.open and not b.active and list.help.text == need_words(cost(&"floor"), Builder.MEND), list.help.text)
	var lines := brightness()
	check("and its line is faint", lines[&"floor"] < 1.0, "%.2f" % lines[&"floor"])
	ship.deck.add_floor(&"floor", BOW).bitten()
	await seconds(0.3)
	lines[&"floor"] = 1.0
	check("with something to mend it is bright, and the other lines are as they were", brightness() == lines, str(brightness().values()))
	await pick(&"floor")
	check("and then they are enough to pick it", b.active and b.kind == &"floor")
	await aim_at(BOW + Vector2i(1, 0))
	await click()
	await ticks(3)
	check("but not to build a new one", b.found and not b.mending and ship.deck.floors.size() == 5 and carrying(Builder.MEND) and panel.says.text == need_words(cost(&"floor"), Builder.MEND), panel.says.text)

	fill_up()
	await change_to(&"net")
	await aim_at(BOW)
	await get_tree().process_frame
	check("a net in your hands will mend a floor piece", b.mending and panel.title.text == "Mend the floor piece" and b._ghost.visible and b._ghost.kind == &"floor", panel.title.text)
	await click()
	await ticks(5)
	piece = ship.deck.floors[BOW]
	check("and it stays a floor piece", piece.kind == &"floor" and piece.bites == 0 and carrying(plus(plenty, Builder.MEND, -1)) and mends == 1 and made.is_empty(), str(player.pockets.goods))

	await start_with(plenty)
	piece = ship.deck.add_floor(&"net", BOW)
	piece.bitten()
	await pick(&"floor")
	await aim_at(BOW)
	await get_tree().process_frame
	check("a floor piece in your hands will mend a net", b.mending and panel.title.text == "Mend the catch net" and b._ghost.visible and b._ghost.kind == &"net", panel.title.text)
	await click()
	await ticks(5)
	check("and it stays a net", ship.deck.floors[BOW] == piece and piece.kind == &"net" and piece.bites == 0 and carrying(plus(plenty, Builder.MEND, -1)) and mends == 1 and made.is_empty(), str(player.pockets.goods))
	fill_up()
	await aim_at(BOW + Vector2i(1, 0))
	await click()
	await ticks(5)
	check("a new piece is not a mend", told(&"floor") and mends == 1, "%d mended, made %s" % [mends, made])
	await tap(KEY_C)


## How bright each line of the list is. A faint one can't be picked now.
func brightness() -> Dictionary[StringName, float]:
	var out: Dictionary[StringName, float] = {}
	for line in list._lines:
		out[line.kind] = 1.0 if line.can else 0.45
	return out


## You have to mend it first, wherever on it you look, and the guard never goes on the piece next to it instead.
func guard_on_a_chewed_piece() -> void:
	var cells: Array = []
	for x in range(-2, 2):
		for y in range(-2, 2):
			cells.append(Vector2i(x, y))
	var edge := Deck.centre_of(BOW) + Vector3.FORWARD * Deck.CELL / 2.0
	for back: Array in [["from the piece behind it", Vector3(-0.75, 0, -0.75)], ["from two behind", Vector3(-0.75, 0, 0.75)], ["standing on it", Vector3(-0.75, 0, -2.0)]]:
		await start_with(plenty, cells, back[1])
		ship.deck.floors[BOW].bitten()
		await pick(&"guard")
		var wrong: Array[String] = []
		for past: float in [-1.1, -0.6, -0.2, 0.1, 0.4]: # metres past the outside edge
			look_at_spot(ship.to_global(edge + Vector3.FORWARD * past))
			await ticks(3)
			await click()
			await ticks(3)
			if b.found or b.trouble() != "Mend that piece first" or not says(b.trouble()) or not made.is_empty():
				wrong.append("%.1f m past the edge: %s" % [past, b.trouble() if not b.found else "a guard on %s" % b.cell])
		check("no guard on a chewed piece, %s" % back[0], wrong.is_empty() and carrying(plenty), ", ".join(wrong))
		await change_to(&"floor")
		await aim_at(BOW)
		await click()
		await ticks(5)
		await change_to(&"guard")
		fill_up()
		look_at_spot(ship.to_global(edge + Vector3.FORWARD * 0.1))
		await ticks(3)
		await click()
		await ticks(5)
		check("  and it goes on once that is mended", mends == 1 and told(&"guard") and ship.deck.floors[BOW].guarded and carrying(plus(plenty, cost(&"guard"), -1)), b.trouble())
		await tap(KEY_C)


## The shark leaves nets alone, so a floor piece with nets on all its open sides is safe.
func nets_keep_teeth_off() -> void:
	var cells: Array = []
	for x in range(-1, 2):
		for y in range(-1, 2):
			cells.append(Vector2i(x, y))
	await start_with({}, cells)
	var corner := Vector2i(1, 1)
	var open_before := ship.deck.bitable().has(corner) and ship.deck.bitable().size() == 5
	for at: Vector2i in [Vector2i(2, 0), Vector2i(2, 1), Vector2i(0, 2)]: # they hang on each other, so the corner is not what holds them
		ship.deck.add_floor(&"net", at)
	var still_open := ship.deck.bitable().has(corner)
	ship.deck.add_floor(&"net", Vector2i(1, 2))
	var left := ship.deck.bitable()
	check("nets on every open side keep the shark off a floor piece, and off the nets", open_before and still_open and ship.deck.holds_without(corner)
			and left.size() == 2 and left.has(Vector2i(1, -1)) and left.has(Vector2i(-1, 1)), str(left))
	ship.deck.remove_floor(Vector2i(1, 2))
	check("until one of them goes", ship.deck.bitable().has(corner))


func in_the_way() -> void:
	await start_with(plenty)
	await pick(&"locker")
	player.pitch = -1.5
	await ticks(3)
	check("not where you stand", b.cell == Vector2i(0, 0) and b.in_the_way, b.trouble())
	await click()
	await ticks(3)
	check("clicking there only says so", ship.deck.things().is_empty() and says("in the way") and carrying(plenty), panel.says.text)
	await tap(KEY_C)

	var swimmer := AnimatableBody3D.new()
	swimmer.sync_to_physics = false
	swimmer.collision_layer = 4
	var body := CollisionShape3D.new()
	body.shape = CapsuleShape3D.new()
	(body.shape as CapsuleShape3D).radius = 0.3
	(body.shape as CapsuleShape3D).height = 1.75
	swimmer.add_child(body)
	world.add_child(swimmer)
	swimmer.global_position = ship.to_global(Deck.centre_of(BOW) + Vector3(0, -0.9, 0.1))
	await pick(&"floor")
	await aim_at(BOW)
	check("nor on top of somebody in the water", b.cell == BOW and b.in_the_way, b.trouble())
	swimmer.queue_free()
	await ticks(3)
	check("fine once they have gone", b.trouble() == "")
	await tap(KEY_C)

	for cell: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0)]:
		ship.deck.add_thing(&"locker", cell, 0)
	await pick(&"still")
	player.pitch = -1.5
	await ticks(3)
	await click()
	await ticks(3)
	check("no way to wall yourself in", b.active and ship.deck.things().size() == 3 and carrying(plenty), b.trouble())
	await tap(KEY_C)
	ship.deck.add_floor(&"net", Vector2i(0, 1))
	await put_on_deck(Deck.centre_of(Vector2i(0, 1)))
	await pick(&"still")
	await aim_at(Vector2i(0, 0))
	await click()
	await ticks(3)
	check("and one piece is always left clear to stand on", ship.deck.things().size() == 3 and says("Leave one floor piece clear"), panel.says.text)
	await tap(KEY_C)


## You can only build so far from the mast, and only where you can reach.
func edges() -> void:
	var cells: Array = Deck.FIRST.duplicate()
	for x in range(1, Deck.FARTHEST):
		cells.append(Vector2i(x, 0))
	await start_with(plenty, cells, Deck.centre_of(Vector2i(Deck.FARTHEST - 1, 0)))
	await pick(&"floor")
	var past := false
	for turn in 16:
		player.yaw = turn * TAU / 16.0
		player.pitch = -0.6
		await ticks(18)
		past = past or (b.found and not Deck.in_reach(b.cell))
	check("nothing past the furthest piece", b.active and not past)
	await start_with(plenty)
	await pick(&"floor")
	player.pitch = 1.2
	await ticks(3)
	check("nothing in the sky", b.active and not b.found and not b._ghost.visible, b.trouble())
	await click()
	await ticks(2)
	check("and a click there costs nothing", b.active and carrying(plenty) and ship.deck.floors.size() == 4 and player.hands.hook.state == HookTool.State.IN_HAND)
	await tap(KEY_C)


# ---------------------------------------------------------------- getting out

func leaving() -> void:
	for way: Array in [["C", KEY_C], ["Tab", KEY_TAB], ["B", KEY_B]]:
		await start_with(plenty)
		await tap(KEY_B)
		await ticks(2)
		var was := b.active
		key(way[1], true)
		await ticks(2)
		var out := not b.active
		var quiet_after := await nothing_happens(0.5)
		key(way[1], false)
		quiet_after = quiet_after and await nothing_happens(0.3)
		check("%s leaves build mode and does nothing else" % way[0], was and out and quiet_after, noise)

	await pick(&"floor")
	await aim_at(BOW)
	mouse(MOUSE_BUTTON_LEFT, true) # built with the button still down
	await seconds(0.2)
	await tap(KEY_C)
	check("a click that built something doesn't wind up the hook", await nothing_happens(0.5) and ship.deck.floors.has(BOW) and player.hands.holding == &"hook", noise)
	mouse(MOUSE_BUTTON_LEFT, false)
	check("or throw it", await nothing_happens(0.5), noise)

	await start_with(plenty)
	await tap(KEY_B)
	player.yaw = 0.0
	key(KEY_W, true)
	for i in 240:
		await get_tree().physics_frame
		if player.mode == Player.Mode.SWIM:
			break
	await ticks(2)
	check("walking off the edge leaves build mode", player.mode == Player.Mode.SWIM and idle() and not b._ghost.visible)
	let_go()
	await tap(KEY_B)
	await ticks(2)
	check("no building from the water", not b.active)
	await tap(KEY_TAB)
	await ticks(2)
	check("and no list there", not list.open)

	await start_with(plenty, Deck.FIRST + [BOW], Deck.centre_of(BOW))
	await tap(KEY_TAB)
	await ticks(3)
	var was_open := list.open
	ship.deck.remove_floor(BOW) # bitten off under your feet
	for i in 120:
		await get_tree().physics_frame
		if player.mode == Player.Mode.SWIM:
			break
	await ticks(2)
	check("falling in shuts the list", was_open and player.mode == Player.Mode.SWIM and idle())

	for what: Array in [["build mode", KEY_B], ["the list", KEY_TAB]]:
		await start_with(plenty)
		await tap(what[1])
		await ticks(3)
		var on := b.active or list.open
		await tap(KEY_ESCAPE)
		await get_tree().create_timer(0.1).timeout
		var menu_up := world.menu.visible and get_tree().paused and idle()
		key(KEY_ESCAPE, true)
		await get_tree().create_timer(0.05).timeout
		key(KEY_ESCAPE, false)
		await get_tree().create_timer(0.1).timeout
		var spot := on_deck()
		key(KEY_W, true)
		await seconds(0.3)
		key(KEY_W, false)
		check("the menu leaves %s, and all is well after it" % what[0], on and menu_up and not get_tree().paused and idle() and on_deck().distance_to(spot) > 0.3)

	for what: Array in [["build mode", KEY_B], ["the list", KEY_TAB]]:
		await start_with(plenty)
		player.needs.process_mode = Node.PROCESS_MODE_INHERIT
		await tap(what[1])
		await ticks(3)
		var on := b.active or list.open
		player.needs.harm(500.0)
		await ticks(2)
		var out := idle()
		await seconds(4.0)
		check("passing out leaves %s" % what[0], on and out and idle() and player.mode == Player.Mode.WALK and player.needs.health > 0.0)
		quiet()


## Jumping from one part of the raft to another doesn't put the hammer away, and you can change pieces on the way.
func over_a_gap() -> void:
	var far := Vector2i(2, 1)
	await start_with(plenty, Deck.FIRST + [Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), far, Vector2i(2, 0)], Vector3(0.3, 0, 2.25))
	ship.deck.floors[far].bitten()
	await pick(&"guard")
	key(KEY_W, true)
	var jumped := false
	for i in 180: # looking at the chewed piece until there is nothing underfoot
		look_at_spot(ship.to_global(Deck.centre_of(far)))
		if on_deck().x > 1.2 and not jumped:
			jumped = true
			key(KEY_SPACE, true)
		await get_tree().physics_frame
		if player.ship == null:
			break
	var before := b.trouble()
	key(KEY_X, true)
	await ticks(3)
	var off := player.ship == null and not b.found
	var after := b.trouble()
	for i in 60:
		await get_tree().physics_frame
		if player.is_on_floor():
			break
	let_go()
	await ticks(5)
	check("you can jump a gap in build mode", off and player.ship == ship and b.active and Deck.cell_at(on_deck()) == far, "off the deck on the way: %s, now %s" % [off, on_deck()])
	check("and change to another piece in the air", before == "Mend that piece first" and b.kind != &"guard" and Builder.group_of(b.kind) == &"floors" and after != before, "%s, then %s" % [before, after])
	await tap(KEY_C)


# ---------------------------------------------------------------- the same with a controller

func with_a_controller() -> void:
	await start_with(plenty)
	controls.kind = PlayerInput.Kind.CONTROLLER
	controls.controller = 0
	await push(JOY_BUTTON_Y)
	check("Y opens the list", list.open and controls.using_controller)
	check("with the right button names", list.help.text.contains("[A]") and list.help.text.contains("[Y]"), list.help.text)
	while list.at > 0:
		await push(JOY_BUTTON_DPAD_UP)
	await push(JOY_BUTTON_DPAD_DOWN)
	check("the D-pad moves it", list.at == 1)
	await push(JOY_BUTTON_DPAD_UP)
	check("and up on it doesn't start build mode", list.at == 0 and not b.active)
	stick(JOY_AXIS_LEFT_Y, 1.0)
	await ticks(3)
	var one := list.at
	await seconds(0.55)
	stick(JOY_AXIS_LEFT_Y, 0.0)
	await ticks(3)
	check("the stick moves one line, then runs", one == 1 and list.at >= 3, "%d, then %d" % [one, list.at])
	await push(JOY_BUTTON_LEFT_SHOULDER)
	await push(JOY_BUTTON_RIGHT_SHOULDER)
	button(JOY_BUTTON_B, true)
	await ticks(2)
	var out := idle()
	var quiet_after := await nothing_happens(0.5)
	button(JOY_BUTTON_B, false)
	check("B closes it without crouching", out and quiet_after and await nothing_happens(0.3), noise)
	await push(JOY_BUTTON_Y)
	trigger(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await ticks(2)
	out = idle()
	trigger(JOY_AXIS_TRIGGER_LEFT, 0.0)
	check("so does the left trigger", out)

	await push(JOY_BUTTON_Y)
	while list.at > 0:
		await push(JOY_BUTTON_DPAD_UP)
	button(JOY_BUTTON_A, true)
	await ticks(2)
	var building := b.active and b.kind == &"floor"
	var jumped := false
	for i in 30:
		await get_tree().physics_frame
		jumped = jumped or on_deck().y > 0.08
	button(JOY_BUTTON_A, false)
	check("A picks a floor piece without jumping", building and not jumped)
	await aim_at(BOW)
	check("the panel names the controller's buttons", panel.buttons.text.contains("[RT]  build") and panel.buttons.text.contains("[B]  leave") and panel.buttons.text.contains("[LB  RB]  change"), panel.buttons.text)
	trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await seconds(0.3)
	check("the right trigger builds one, however long it is held", ship.deck.floors.size() == 5 and ship.deck.floors.has(BOW))
	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await push(JOY_BUTTON_RIGHT_SHOULDER)
	check("RB changes to the next piece", b.kind == &"net")
	await push(JOY_BUTTON_LEFT_SHOULDER)
	check("LB goes back", b.kind == &"floor")
	for i in Builder.GROUPS.size():
		if Builder.group_of(b.kind) != &"things":
			await push(JOY_BUTTON_DPAD_DOWN)
	check("down on the pad changes the group", b.kind == &"still", b.kind)
	await aim_at(BOW)
	var faced := b.turn
	trigger(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await ticks(3)
	trigger(JOY_AXIS_TRIGGER_LEFT, 0.0)
	check("the left trigger turns it", b.turn == (faced + 1) % 4)
	for i in Builder.GROUPS.size():
		if Builder.group_of(b.kind) != &"floors":
			await push(JOY_BUTTON_DPAD_DOWN)
	button(JOY_BUTTON_X, true)
	await seconds(0.7)
	button(JOY_BUTTON_X, false)
	check("holding X takes a piece apart", ship.deck.floors.size() == 4 and carrying(plenty))
	button(JOY_BUTTON_B, true)
	await ticks(2)
	out = idle()
	quiet_after = await nothing_happens(0.5)
	button(JOY_BUTTON_B, false)
	check("B leaves without crouching", out and quiet_after and await nothing_happens(0.3), noise)
	await push(JOY_BUTTON_Y)
	stick(JOY_AXIS_LEFT_Y, 1.0) # still pushed down the list when it closes
	await ticks(6)
	await push(JOY_BUTTON_Y)
	var spot := on_deck()
	await seconds(0.4)
	var stayed := idle() and on_deck().distance_to(spot) < 0.05
	stick(JOY_AXIS_LEFT_Y, 0.0)
	await ticks(3)
	stick(JOY_AXIS_LEFT_Y, -1.0)
	await seconds(0.3)
	stick(JOY_AXIS_LEFT_Y, 0.0)
	check("a stick meant for the list doesn't walk you off either", stayed and on_deck().distance_to(spot) > 0.4, "%.2f m" % on_deck().distance_to(spot))
	await push(JOY_BUTTON_DPAD_UP)
	check("up on the D-pad starts build mode", b.active)
	await push(JOY_BUTTON_DPAD_UP)
	check("and leaves it", idle())
	controls.kind = PlayerInput.Kind.ANYTHING
	await push(JOY_BUTTON_DPAD_UP)
	var pad_words := panel.buttons.text
	key(KEY_SHIFT, true)
	await ticks(2)
	key(KEY_SHIFT, false)
	check("the names change as soon as you touch the keyboard", pad_words.contains("[RT]") and panel.buttons.text.contains("[Left click]"), panel.buttons.text)
	await tap(KEY_C)


func push(what: JoyButton) -> void:
	button(what, true)
	await ticks(3)
	button(what, false)
	await ticks(2)


# ---------------------------------------------------------------- the whole job

## Grows the raft to 6 by 6, one click at a time and walking all the way, then walks over every piece of it.
func by_hand() -> void:
	await start_with(plenty)
	await tap(KEY_B)
	await ticks(2)
	await change_to(&"floor")
	var todo: Array[Vector2i] = []
	for x in range(-3, 3):
		for y in range(-3, 3):
			if not Deck.FIRST.has(Vector2i(x, y)):
				todo.append(Vector2i(x, y))
	var missed := 0
	var worst := 0.0
	while not todo.is_empty() and missed < 5:
		# the closest one that touches the raft
		var me := on_deck()
		var here := Vector2i.ZERO
		var next := Vector2i(99, 99)
		var nearest := 1e6
		for cell in todo:
			for s in Deck.SIDES:
				if ship.deck.floors.has(cell + s) and Deck.centre_of(cell + s).distance_to(me) + Deck.centre_of(cell).length() * 0.3 < nearest:
					nearest = Deck.centre_of(cell + s).distance_to(me) + Deck.centre_of(cell).length() * 0.3
					next = cell
					here = cell + s
		if not player.pockets.can_pay(cost(&"floor")):
			fill_up()
		if not await walk_to_cell(here):
			missed += 1
			continue
		await aim_at(next)
		await click()
		await ticks(4)
		worst = maxf(worst, absf(on_deck().y))
		if ship.deck.floors.has(next):
			todo.erase(next)
		else:
			missed += 1
	check("a 6 by 6 raft, built by hand", ship.deck.floors.size() == 36 and missed == 0 and b.active, "%d pieces, %d misses" % [ship.deck.floors.size(), missed])
	check("nobody was knocked about while it grew", worst < 0.06 and player.mode == Player.Mode.WALK, "%.3f m" % worst)
	await tap(KEY_C)
	var stuck := 0
	worst = 0.0
	for y in range(-3, 3):
		for i in 6:
			if not await walk_to_cell(Vector2i(i - 3 if y % 2 == 0 else 2 - i, y)):
				stuck += 1
			worst = maxf(worst, absf(on_deck().y))
	check("and walked over from end to end", stuck == 0 and worst < 0.06 and player.mode == Player.Mode.WALK, "stuck %d times, %.3f m" % [stuck, worst])


## Somebody hits everything at once for a while, with the sea alive and the raft being bitten to pieces.
## Nothing may break, and at the end it must all still work.
func mashing(pad: bool) -> void:
	let_go()
	peaceful = false
	await open_world()
	find_everything()
	if pad:
		controls.kind = PlayerInput.Kind.CONTROLLER
	var keys: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_C, KEY_TAB, KEY_B, KEY_E, KEY_Q, KEY_G, KEY_F, KEY_R, KEY_X, KEY_Z, KEY_1, KEY_2, KEY_SHIFT]
	var buttons: Array[JoyButton] = [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER,
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
	var down := {}
	var odd: Array[String] = []
	var most := 0
	var opened := 0
	var built := 0
	var wet := 0
	var book := LogBook.of(player)
	for i in 60 * 45:
		if randf() < 0.20:
			if pad:
				var one: JoyButton = buttons.pick_random()
				down[one] = not down.get(one, false)
				button(one, down[one])
			else:
				var one: Key = keys.pick_random()
				key(one, not _held.has(one))
		if randf() < (0.15 if b.active else 0.06):
			if pad:
				var axis: JoyAxis = [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT].pick_random()
				trigger(axis, 1.0 - _pulled.get(axis, 0.0))
			else:
				var one: MouseButton = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT].pick_random()
				mouse(one, not _held_buttons.has(one))
		if randf() < 0.05 and pad:
			stick([JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y].pick_random(), randf_range(-1.0, 1.0))
		if randf() < 0.10 and not pad:
			var move := InputEventMouseMotion.new()
			move.screen_relative = Vector2(randf_range(-150, 150), randf_range(-60, 60))
			Input.parse_input_event(move)
		if i % 90 == 0:
			give(plenty)
			look_at_spot(ship.to_global(Deck.centre_of((ship.deck.free_cells() if i % 180 == 0 else ship.deck.floors.keys()).pick_random())))
		if i % 260 == 259: # bitten through, whatever is on it
			var weak := ship.deck.bitable()
			if not weak.is_empty():
				ship.deck.remove_floor(weak.pick_random())
		if i % 70 == 69 and not ship.deck.bitable().is_empty():
			ship.deck.floors[ship.deck.bitable().pick_random()].bitten()
		if i % 420 == 419 or player.mode == Player.Mode.SWIM and i % 100 == 0:
			player.go_home(world.home_spot())
		await get_tree().physics_frame
		most = maxi(most, ship.deck.floors.size())
		opened += int(bag.open)
		built += int(b.active)
		if (bag.open or book.open) != controls.in_list: odd.append("the bag is %s, the log book %s and the buttons think otherwise" % ["open" if bag.open else "shut", "open" if book.open else "shut"])
		if bag.open and book.open: odd.append("two books open")
		if bag.open and b.active: odd.append("both at once")
		wet = wet + 1 if player.mode == Player.Mode.SWIM and (b.active or bag.open) else 0
		if wet > 1: odd.append("busy in the water")
		for good in Catalogue.GOODS:
			if pocket(good) < 0 or pocket(good) > Pockets.MOST: odd.append("%d %s" % [pocket(good), good])
	for one: JoyButton in down:
		button(one, false)
	for axis: JoyAxis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		trigger(axis, 0.0)
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
		stick(axis, 0.0)
	let_go()
	await ticks(5)
	var solids := 0
	for cell in ship.deck.floors:
		var t := ship.deck.floors[cell].thing
		if t:
			solids += t.solids.size()
	var loose := ship.find_children("*", "CollisionShape3D", false, false).filter(func(s: Node) -> bool: return not s in ship.deck._shapes and not s.has_meta(&"of_a_house")).size() - solids
	check("45 seconds of mashing %s breaks nothing" % ("a controller" if pad else "the keys"), odd.is_empty() and opened > 60 and built > 60,
			"%d steps in the list, %d building, up to %d pieces  %s" % [opened, built, most, odd.slice(0, 3)])
	controls.kind = PlayerInput.Kind.ANYTHING
	quiet()
	await start_with(plenty)
	await pick(&"floor")
	await aim_at(BOW)
	await click()
	await ticks(5)
	check("and it all still works after", b.active and ship.deck.floors.size() == 5 and loose == 1, "%d solid shapes besides the deck and the things on it" % loose)
	await tap(KEY_C)
