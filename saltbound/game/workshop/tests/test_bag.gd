extends "res://workshop/tests/test_kit.gd"
## The bag: opening it, its pages, moving things about, dropping them, lockers, clothes and what they do, bandages, making
## things at a bench, two people at once, and saving. All of it with real keys, a mouse and a controller.

const BOW := Vector2i(-1, -2)

var bag: BagScreen
var pouch: PouchPage
var wear: WearPage
var news: GoodsNews
var said: Array[String] = []


func _init() -> void:
	peaceful = true


func run() -> void:
	find_everything()
	var only_these := OS.get_environment("ONLY") # for trying out a few parts, such as ONLY=full,locker
	for part: Callable in [pages, moving, with_the_mouse, with_a_controller, dropping, full, backpack, locker, fish, clothes, what_clothes_do, healing, at_a_bench, lines_of_news, two_people, saving]:
		if only_these == "" or String(part.get_method()) in only_these.split(","):
			await part.call()


# ---------------------------------------------------------------- helpers

func find_everything() -> void:
	bag = BagScreen.of(player)
	pouch = bag.pages[&"bag"]
	wear = bag.pages[&"wear"]
	news = world.hud.get_node("GoodsNews")
	player.said.connect(func(text: String, _s: float) -> void: said.append(text))


## Stands on a raft with nothing on it, with the bag shut and only this in it.
func start_with(goods: Dictionary) -> void:
	let_go()
	if bag.open:
		await tap(KEY_TAB)
		await ticks(3)
	for thing in Loose.of(player).all():
		thing.free()
	await raft(4, 4)
	player.pockets.turn_out()
	player.pockets.fish.clear()
	player.outfit.worn = Outfit.START.duplicate()
	player.outfit.changed.emit()
	give(goods)
	said.clear()
	await put_on_deck(Vector3(0.75, 0, 0.75))
	player.pitch = 0.0
	await ticks(3)


func press(k: Key) -> void:
	await tap(k)
	await ticks(2)


func push(what: JoyButton) -> void:
	button(what, true)
	await ticks(3)
	button(what, false)
	await ticks(2)


## Opens the bag at this page with the keys.
func turn_to(which: StringName) -> void:
	if not bag.open:
		await press(KEY_TAB)
	for i in 3:
		if bag.now != which:
			await press(KEY_E)


## Walks from slot to slot until it is on this one.
func go_to(grid: SlotGrid, i: int) -> bool:
	for turn in 40:
		var page := bag.page()
		if page.on == grid and grid.at == i:
			return true
		var by := grid.position + grid.rect_of(i).get_center() - page.on.position - page.on.rect_of(page.on.at).get_center()
		var was := [page.on, page.on.at]
		if absf(by.x) > absf(by.y):
			await press(KEY_D if by.x > 0 else KEY_A)
		else:
			await press(KEY_S if by.y > 0 else KEY_W)
		if was == [page.on, page.on.at]: # nothing that way, so try the other
			if absf(by.x) > absf(by.y):
				await press(KEY_S if by.y > 0 else KEY_W)
			else:
				await press(KEY_D if by.x > 0 else KEY_A)
	return false


## What lies in the slots, such as "timber 20, , rope 3".
func lie(piles: Piles) -> String:
	piles.sort_out()
	var out: Array[String] = []
	for p in piles.piles:
		out.append("" if p.is_empty() else "%s %d" % [p.kind, p.n])
	while not out.is_empty() and out[-1] == "":
		out.pop_back()
	return ", ".join(out)


func mine() -> String:
	return lie(player.pockets.piles())


## How many of this there are anywhere: on you, in lockers, in sacks and adrift.
func everywhere(kind: StringName) -> int:
	var n: int = player.pockets.have(kind)
	for thing in Loose.of(player).all():
		if thing is Sack:
			n += int((thing as Sack).goods.get(kind, 0))
	for f in world.drift.all:
		if is_instance_valid(f) and not f.is_queued_for_deletion():
			n += int(f.loot.get(kind, 0))
	return n


func sacks() -> Array:
	return Loose.of(player).all().filter(func(c: Carried) -> bool: return c is Sack)


func move_mouse(by: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.screen_relative = by * maxf(get_tree().root.get_final_transform().get_scale().y, 0.1)
	Input.parse_input_event(move)
	await ticks(3)


## Moves the mouse until its pointer is on this slot.
func point_at(home: Control, spot: Vector2) -> void:
	for turn in 2:
		var to: Vector2 = home.get_global_transform() * spot - bag.get_global_transform().origin
		await move_mouse(to - bag.pointer.position if bag.pointer.visible else Vector2(2, 2))


# ---------------------------------------------------------------- opening it and turning pages

func pages() -> void:
	await start_with({&"timber": 5})
	await press(KEY_TAB)
	check("Tab opens the bag, at Make the first time", bag.open and bag.now == &"make" and controls.in_list and bag.sheet.visible)
	await press(KEY_E)
	check("E turns to the next page", bag.open and bag.now == &"wear" and wear.visible and not pouch.visible)
	await press(KEY_E)
	check("and on to the first", bag.now == &"bag" and pouch.visible and not wear.visible)
	await press(KEY_Q)
	check("Q turns back", bag.now == &"wear")
	await press(KEY_E)
	await press(KEY_TAB)
	check("Tab closes it", not bag.open and not controls.in_list)
	await seconds(0.3)
	check("and it is gone from the screen", not bag.sheet.visible)
	await press(KEY_I)
	check("it opens at the page you used last", bag.open and bag.now == &"bag")
	var spot := on_deck()
	key(KEY_W, true)
	key(KEY_SPACE, true)
	await seconds(0.4)
	let_go()
	check("your feet stay where they are", on_deck().distance_to(spot) < 0.03 and not get_tree().paused)
	await press(KEY_C)
	await press(KEY_C)
	check("C closes it", not bag.open)
	await ticks(20)
	player.go_home(Transform3D(Basis.IDENTITY, ship.to_global(Vector3(0, 0.0, -14.0))))
	await seconds(1.2)
	await press(KEY_TAB)
	check("it stays shut while you swim", player.mode == Player.Mode.SWIM and not bag.open and said.has("Climb out of the water first"), str(said))
	await start_with({&"timber": 5})
	await press(KEY_TAB)
	player.needs.gave_out.emit()
	await ticks(3)
	check("and shuts when you pass out", not bag.open)
	await seconds(4.0)


# ---------------------------------------------------------------- moving things about

func moving() -> void:
	await start_with({&"timber": 45, &"rope": 7})
	check("20 to a slot, and then another", mine() == "timber 20, timber 20, timber 5, rope 7", mine())
	await turn_to(&"bag")
	await go_to(pouch.goods, 0)
	await press(KEY_D)
	check("D goes a slot to the right", pouch.goods.at == 1)
	await press(KEY_S)
	check("S goes down a row", pouch.goods.at == 5)
	await go_to(pouch.goods, 3)
	await press(KEY_SPACE)
	await go_to(pouch.goods, 6)
	await press(KEY_SPACE)
	check("Space takes a pile and puts it somewhere else", mine() == "timber 20, timber 20, timber 5, , , , rope 7", mine())
	await go_to(pouch.goods, 0)
	await click(MOUSE_BUTTON_RIGHT)
	await go_to(pouch.goods, 4)
	await press(KEY_SPACE)
	check("right click takes half", mine() == "timber 10, timber 20, timber 5, , timber 10, , rope 7", mine())
	await go_to(pouch.goods, 4)
	await press(KEY_SPACE)
	await go_to(pouch.goods, 6)
	await press(KEY_SPACE)
	check("two different piles change places", mine() == "timber 10, timber 20, timber 5, , rope 7, , timber 10", mine())
	await go_to(pouch.goods, 2)
	await press(KEY_SPACE)
	await go_to(pouch.goods, 0)
	await click(MOUSE_BUTTON_RIGHT)
	check("right click puts down just one", mine() == "timber 11, timber 20, timber 4, , rope 7, , timber 10", mine())
	await press(KEY_SPACE)
	check("and Space the rest, on the same pile", mine() == "timber 15, timber 20, , , rope 7, , timber 10", mine())
	await go_to(pouch.goods, 6)
	await press(KEY_SPACE)
	await go_to(pouch.goods, 0)
	await press(KEY_SPACE)
	check("a pile never gets higher than 20", mine() == "timber 20, timber 20, , , rope 7, , timber 5", mine())
	await press(KEY_C)
	check("what is left in your fingers goes back first", bag.open and mine() == "timber 20, timber 20, , , rope 7, , timber 5", mine())
	await go_to(pouch.goods, 6)
	await press(KEY_SPACE)
	await press(KEY_TAB)
	await ticks(2)
	check("and shutting the bag loses nothing", not bag.open and mine() == "timber 20, timber 20, , , rope 7, , timber 5", mine())
	player.pockets.pay({&"timber": 7})
	check("paying takes from the last pile", mine() == "timber 20, timber 18, , , rope 7", mine())
	await turn_to(&"bag")
	player.needs.water = 50.0
	player.needs.food = 50.0
	give({&"coconut": 2})
	await go_to(pouch.goods, 2)
	await press(KEY_SPACE)
	check("Space eats what can be eaten", player.pockets.goods[&"coconut"] == 1 and player.needs.water > 60.0 and player.needs.food > 55.0, "%d left, water %.0f" % [player.pockets.goods[&"coconut"], player.needs.water])
	await press(KEY_TAB)
	player.needs.water = 100.0


func with_the_mouse() -> void:
	await start_with({&"timber": 12, &"rope": 7})
	await turn_to(&"make")
	await point_at(bag.tabs, Vector2(90, 24))
	check("the mouse brings up a pointer", bag.pointer.visible and bag.pointing)
	await click()
	await ticks(2)
	check("a click on a tab turns the page", bag.now == &"bag" and bag.open, bag.now)
	await point_at(pouch.goods, pouch.goods.rect_of(1).get_center())
	check("the slot under the pointer is the one you are on", pouch.goods.at == 1 and pouch.on == pouch.goods)
	await click()
	await point_at(pouch.goods, pouch.goods.rect_of(7).get_center())
	await click()
	check("click, and click again, moves a pile", mine() == "timber 12, , , , , , , rope 7", mine())
	await point_at(pouch.goods, pouch.goods.rect_of(0).get_center())
	await ticks(3)
	var spot := Vector2.ZERO
	for y in range(10, 460, 6): # find the row for taking half, as an eye would
		if pouch.card.act_at(Vector2(80, y)) == &"second":
			spot = Vector2(80, y + 6)
			break
	await point_at(pouch.card, spot)
	await click()
	await point_at(pouch.goods, pouch.goods.rect_of(2).get_center())
	await click()
	check("the words on the card can be clicked", mine() == "timber 6, , timber 6, , , , , rope 7", mine())
	await move_mouse(Vector2(-4000, -4000))
	var corner := bag.pointer.position
	await move_mouse(Vector2(9000, 9000))
	check("the pointer stays on your own screen", corner == Vector2.ZERO and Rect2(Vector2.ZERO, bag.size).has_point(bag.pointer.position))
	await click()
	check("and a click beside the bag does nothing", bag.open and mine() == "timber 6, , timber 6, , , , , rope 7")
	await press(KEY_D)
	check("the pointer goes when you use the keys", not bag.pointer.visible)
	await press(KEY_TAB)


func with_a_controller() -> void:
	await start_with({&"timber": 12, &"rope": 7})
	controls.kind = PlayerInput.Kind.CONTROLLER
	controls.controller = 0
	await push(JOY_BUTTON_Y)
	check("Y opens it at the last page", bag.open and bag.now == &"bag" and controls.using_controller)
	await push(JOY_BUTTON_RIGHT_SHOULDER)
	check("RB turns the page", bag.now == &"make")
	await push(JOY_BUTTON_LEFT_SHOULDER)
	check("and LB back", bag.now == &"bag")
	for i in pouch.goods.at:
		await push(JOY_BUTTON_DPAD_LEFT)
	await push(JOY_BUTTON_DPAD_RIGHT)
	check("the D-pad moves from slot to slot", pouch.goods.at == 1 and pouch.on == pouch.goods)
	await push(JOY_BUTTON_A)
	stick(JOY_AXIS_LEFT_Y, 1.0)
	await ticks(4)
	stick(JOY_AXIS_LEFT_Y, 0.0)
	await ticks(4)
	check("so does the stick", pouch.goods.at == 5, str(pouch.goods.at))
	await push(JOY_BUTTON_A)
	check("A moves a pile", mine() == "timber 12, , , , , rope 7", mine())
	trigger(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await ticks(3)
	trigger(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await push(JOY_BUTTON_DPAD_DOWN)
	await push(JOY_BUTTON_A)
	check("the left trigger takes half", mine() == "timber 12, , , , , rope 3, , , , rope 4", mine())
	await push(JOY_BUTTON_X)
	check("X drops a pile", mine() == "timber 12, , , , , rope 3" and sacks().size() == 1 and everywhere(&"rope") == 7, mine())
	await push(JOY_BUTTON_B)
	check("B closes it", not bag.open and not player.crouching)
	controls.kind = PlayerInput.Kind.ANYTHING


# ---------------------------------------------------------------- putting things down

func dropping() -> void:
	await start_with({&"timber": 30, &"rope": 7})
	player.yaw = 0.0
	await turn_to(&"bag")
	await go_to(pouch.goods, 0)
	await press(KEY_G)
	check("G puts a pile down in a sack", sacks().size() == 1 and sacks()[0].goods == {&"timber": 20} and mine() == ", timber 10, rope 7", "%s, sacks %d" % [mine(), sacks().size()])
	await go_to(pouch.goods, 2)
	await click(MOUSE_BUTTON_RIGHT)
	await press(KEY_G)
	check("half a pile goes in the same sack", sacks().size() == 1 and sacks()[0].goods == {&"timber": 20, &"rope": 4} and mine() == ", timber 10, rope 3", mine())
	await press(KEY_TAB)
	await seconds(1.5)
	var sack: Sack = sacks()[0]
	check("it comes to rest on the raft", sack.state == Carried.State.ABOARD, str(sack.state))
	look_at_spot(sack.global_position)
	await ticks(6)
	check("it says what is in it", player.get("_target") == sack and sack.prompt(player).contains("20 timber, 4 rope"), sack.prompt(player))
	await press(KEY_E)
	await ticks(3)
	check("E takes it all back", sacks().is_empty() and player.pockets.goods[&"timber"] == 30 and player.pockets.goods[&"rope"] == 7, mine())


## Nothing may ever get lost because the bag is full.
func full() -> void:
	var lots := {}
	for good: StringName in Catalogue.GOODS.keys().slice(0, Pockets.SLOTS):
		lots[good] = Pockets.PILE
	await start_with(lots)
	check("12 slots of 20", player.pockets.is_full() and player.pockets.piles().used() == Pockets.SLOTS)
	check("and then nothing more fits", player.pockets.add(&"timber", 3) == 3 and player.pockets.add(&"rubber", 2) == 2 and player.pockets.goods[&"timber"] == 20)
	player.pockets.pay({&"timber": 5})
	check("it takes what fits and says what doesn't", player.pockets.add(&"timber", 8) == 3 and player.pockets.goods[&"timber"] == 20)
	await seconds(0.8)
	check("a small sign says that it is full", news.get("_full") > 0.9)
	player.pockets.add_or_drop({&"timber": 6, &"rubber": 2})
	await ticks(3)
	check("what has nowhere to go lies at your feet", sacks().size() == 1 and sacks()[0].goods == {&"timber": 6, &"rubber": 2}, str(sacks()[0].goods if not sacks().is_empty() else {}))
	await seconds(1.2)
	player.pockets.pay({&"timber": 4})
	look_at_spot(sacks()[0].global_position)
	await ticks(6)
	await press(KEY_E)
	check("a sack keeps what does not fit", sacks().size() == 1 and sacks()[0].goods == {&"timber": 2, &"rubber": 2} and player.pockets.goods[&"timber"] == 20, str(sacks()[0].goods if not sacks().is_empty() else {}))
	player.pockets.pay({&"timber": 1})
	world.drift.process_mode = Node.PROCESS_MODE_INHERIT
	var plank := world.drift.drop(&"plank", ship.to_global(Vector3(5.5, 0.0, 0.75)), {&"timber": 3})
	await ticks(3)
	var before := everywhere(&"timber")
	plank.use(player)
	await seconds(1.0)
	check("and a plank stays in the sea with the rest of its timber", is_instance_valid(plank) and plank.state == Flotsam.State.ADRIFT and plank.loot == {&"timber": 2} and everywhere(&"timber") == before, str(plank.loot) if is_instance_valid(plank) else "gone")
	quiet()


func backpack() -> void:
	await start_with({&"backpack": 1, &"timber": 40})
	await turn_to(&"wear")
	await go_to(wear.right, WearPage.RIGHT.find(&"back"))
	await press(KEY_SPACE)
	check("Space on an empty slot goes to what fits", wear.on == wear.choices)
	await press(KEY_SPACE)
	check("a backpack gives 8 more slots", player.outfit.wears(&"backpack") and player.pockets.slots() == 20 and player.pockets.goods.get(&"backpack", 0) == 0, "%d slots" % player.pockets.slots())
	give({&"timber": 200, &"rope": 50})
	check("which can be filled", player.pockets.piles().used() == 15, "%d" % player.pockets.piles().used())
	var was := mine()
	await press(KEY_SPACE)
	check("you can't take it off while it holds something", player.outfit.wears(&"backpack") and mine() == was and bag.help.text.contains("Empty the backpack first"), bag.help.text)
	player.pockets.pay({&"timber": 100})
	await press(KEY_SPACE)
	check("empty it, and off it comes", not player.outfit.wears(&"backpack") and player.pockets.goods.get(&"backpack", 0) == 1 and player.pockets.slots() == 12 and player.pockets.goods[&"timber"] == 140, mine())
	await press(KEY_TAB)


func locker() -> void:
	await start_with({&"timber": 45, &"rope": 7, &"cloth": 3})
	var box := ship.deck.add_thing(&"locker", Vector2i(0, -1), 0) as Locker
	box.put(&"timber", 5)
	box.put(&"glass", 2)
	await ticks(3)
	look_at_spot(box.global_position + Vector3.UP * 0.4)
	await ticks(6)
	await press(KEY_E)
	var page := bag.guest as StorePage
	check("E opens a locker beside your bag", bag.open and page != null and page.mine.cells.size() == 20 and page.theirs.cells.size() == Locker.SLOTS)
	if page == null:
		return
	await go_to(page.mine, 3)
	await press(KEY_SPACE)
	check("Space moves a pile over", box.goods.get(&"rope", 0) == 7 and player.pockets.goods.get(&"rope", 0) == 0 and lie(box.piles) == "timber 5, glass 2, rope 7", lie(box.piles))
	await click(MOUSE_BUTTON_RIGHT)
	check("right click moves all that is in there already", box.goods[&"timber"] == 50 and player.pockets.goods.get(&"timber", 0) == 0 and player.pockets.goods[&"cloth"] == 3, lie(box.piles))
	await go_to(page.theirs, 1)
	await press(KEY_SPACE)
	check("Space takes a pile back", player.pockets.goods.get(&"glass", 0) == 2 and box.goods.get(&"glass", 0) == 0, mine())
	await press(KEY_G)
	check("G takes everything", box.piles.used() == 0 and player.pockets.goods[&"timber"] == 50 and player.pockets.goods[&"rope"] == 7, mine())
	await point_at(page.mine, page.mine.rect_of(0).get_center())
	var first: StringName = page.mine.cells[0].kind
	await click()
	check("the mouse works there too", box.goods.get(first, 0) > 0, "%s %s" % [first, lie(box.piles)])
	await press(KEY_TAB)
	check("Tab closes it", not bag.open and bag.guest == null)
	check("building takes from it", player.pockets.have(&"timber") == 50 and player.pockets.pay({&"timber": 50}) and box.goods.get(&"timber", 0) == 0)
	var lots := {}
	for good: StringName in Catalogue.GOODS.keys().slice(0, Pockets.SLOTS - 1):
		lots[good] = Pockets.PILE
	player.pockets.turn_out()
	for good: StringName in box.goods.keys():
		box.take(good, 999)
	give(lots)
	box.put(&"timber", 30)
	box.put(&"rubber", 4)
	await ticks(3)
	await press(KEY_E)
	await press(KEY_G)
	check("a full bag takes what fits and leaves the rest", player.pockets.goods[&"timber"] + int(box.goods[&"timber"]) == 50 and player.pockets.is_full() and int(player.pockets.goods.get(&"rubber", 0)) + int(box.goods.get(&"rubber", 0)) == 4, "%s | %s" % [mine(), lie(box.piles)])
	player.go_home(Transform3D(Basis.IDENTITY, ship.to_global(Vector3(-2.6, 0.05, 2.6))))
	await ticks(6)
	check("it closes when you are taken away from it", not bag.open)


func fish() -> void:
	await start_with({})
	player.pockets.add_fish(&"trevally", 5.0)
	player.pockets.add_fish(&"red_emperor", 2.0)
	await turn_to(&"bag")
	await go_to(pouch.fish, 0)
	await press(KEY_SPACE)
	check("a fish on your string can be cut up", player.pockets.fish.size() == 1 and player.pockets.goods.get(&"raw_fish", 0) == Pockets.portions(5.0), "%d pieces" % player.pockets.goods.get(&"raw_fish", 0))
	await press(KEY_G)
	await press(KEY_TAB)
	check("or put down whole", player.pockets.fish.is_empty() and sacks().size() == 1 and sacks()[0].fish.size() == 1)
	await seconds(1.2)
	look_at_spot(sacks()[0].global_position)
	await ticks(6)
	await press(KEY_E)
	check("and taken up again", player.pockets.fish.size() == 1 and player.pockets.fish[0].kilos == 2.0 and sacks().is_empty())


# ---------------------------------------------------------------- clothes

func clothes() -> void:
	await start_with({})
	var odd: Array[String] = []
	await turn_to(&"wear")
	for kind in Catalogue.WEAR:
		var slot := Catalogue.WEAR[kind]
		player.pockets.turn_out()
		player.outfit.worn.erase(slot)
		give({kind: 1})
		await ticks(14)
		var grid := wear.left if WearPage.LEFT.has(slot) else wear.right
		if not await go_to(grid, (WearPage.LEFT if grid == wear.left else WearPage.RIGHT).find(slot)):
			odd.append("no way to %s" % slot)
			continue
		await press(KEY_SPACE)
		await press(KEY_SPACE)
		if player.outfit.worn.get(slot, &"") != kind or player.pockets.goods.get(kind, 0) != 0:
			odd.append("%s does not go on" % kind)
		await press(KEY_SPACE)
		if player.outfit.worn.has(slot) or player.pockets.goods.get(kind, 0) != 1:
			odd.append("%s does not come off" % kind)
		if About.says(kind).length() < 12 or not Outfit.DOES.has(kind):
			odd.append("no words for %s" % kind)
	check("all %d pieces go on and come off" % Catalogue.WEAR.size(), odd.is_empty(), ", ".join(odd))
	player.pockets.turn_out()
	player.outfit.worn[&"body"] = &"work_shirt"
	give({&"wetsuit": 1})
	player.outfit.put_on(&"wetsuit")
	check("one takes the place of another", player.outfit.wears(&"wetsuit") and player.pockets.goods.get(&"work_shirt", 0) == 1 and player.pockets.goods.get(&"wetsuit", 0) == 0)
	await press(KEY_TAB)


## Puts on only this.
func only(kinds: Array) -> void:
	player.outfit.worn.clear()
	for kind: StringName in kinds:
		player.outfit.worn[Catalogue.WEAR[kind]] = kind
	player.outfit.changed.emit()


## How much of 100 health a hit takes.
func hit(from: StringName, where := &"") -> float:
	player.needs.health = 100.0
	player.needs.harm(20.0, from, where)
	var lost := 100.0 - player.needs.health
	player.needs.health = 100.0
	return lost


func what_clothes_do() -> void:
	await start_with({})
	var o := player.outfit
	only([])
	check("bare skin takes it all", is_equal_approx(hit(&"bite"), 20.0) and is_equal_approx(hit(&"sting"), 20.0) and o.swim_pace() == 1.0 and o.walk_pace() == 1.0 and o.breath() == 1.0 and o.thirst() == 1.0)
	only([&"shark_suit"])
	check("a steel suit stops 70 per cent of a bite", absf(hit(&"bite") - 6.0) < 0.1 and o.swim_pace() < 0.8, "%.1f" % hit(&"bite"))
	only([&"tyre_vest"])
	check("a tyre vest a third of a bite and half a knock", absf(hit(&"bite") - 13.4) < 0.1 and absf(hit(&"knock") - 10.0) < 0.1 and o.swim_pace() < 0.95)
	only([&"wetsuit"])
	check("a wetsuit half a sting, and a longer breath", absf(hit(&"sting") - 10.0) < 0.1 and o.breath() > 1.2 and o.thirst() > 1.0)
	only([&"welding_helmet"])
	check("a welding helmet a coconut on the head", hit(&"knock", &"head") < 2.5 and o.covers_sides() > 0.0, "%.1f" % hit(&"knock", &"head"))
	await seconds(1.2)
	var visor := player.hud.get_node("Visor") as Visor
	check("which is dark at the sides", visor.get("_shows") > 0.4 and visor.size.x > 100.0, "%.2f" % visor.get("_shows"))
	only([&"boots"])
	check("boots all harm to your feet", hit(&"sting", &"feet") == 0.0 and hit(&"cut", &"feet") == 0.0 and hit(&"bite") > 15.0 and o.swim_pace() < 1.0)
	only([&"mesh_gloves"])
	check("steel gloves all harm to your hands", hit(&"bite", &"hands") == 0.0 and hit(&"sting", &"hands") == 0.0)
	only([&"tyre_guards"])
	check("shin guards most harm to your legs", hit(&"bite", &"legs") < 5.5 and o.walk_pace() < 0.95)
	var shin := player.global_position + Vector3(0.1, 0.4, 0)
	check("and it knows a shin from a chest and a head", o.part_at(shin) == &"legs" and o.part_at(shin + Vector3.UP * 0.7) == &"" and o.part_at(shin + Vector3.UP * 1.3) == &"head")
	player.needs.health = 100.0
	Wits.of(player).bitten(null, 20.0, Vector3.FORWARD, shin)
	check("so a bite there hardly gets through", player.needs.health > 93.0, "%.1f" % player.needs.health)
	only([&"work_trousers"])
	check("trousers half a cut", hit(&"cut") < 12.0)
	only([&"dive_mask"])
	check("a mask lets you see", o.sees_clearly())
	Weather.hour = 12.0
	await ticks(3)
	only([&"palm_hat"])
	var hat := o.thirst()
	only([&"cap"])
	check("hats keep the sun off, and a wide one better", hat < o.thirst() and o.thirst() < 1.0, "%.2f %.2f" % [hat, o.thirst()])
	Weather.hour = 0.0
	await ticks(30)
	check("but not at night", o.thirst() == 1.0, "%.2f" % o.thirst())
	Weather.hour = Weather.START

	only([])
	var bare := await walks()
	only([&"flippers"])
	var clumsy := await walks()
	check("flippers are clumsy on deck", clumsy < bare * 0.75, "%.2f and %.2f m/s" % [bare, clumsy])
	only([])
	var plain := await swims()
	only([&"flippers"])
	var quick := await swims()
	only([&"shark_suit"])
	var slow := await swims()
	check("and fast in the water, where a steel suit is slow", quick > plain * 1.2 and slow < plain * 0.85, "%.2f, %.2f and %.2f m/s" % [plain, quick, slow])
	only([])
	var deep := await dives()
	only([&"life_jacket"])
	var held := await dives()
	check("nobody dives in a life jacket", deep > 1.5 and held < 0.6, "%.2f and %.2f m down" % [deep, held])
	only([])
	var floats := await hangs()
	only([&"shark_suit"])
	var sinks := await hangs()
	check("and a steel suit goes down by itself", floats < 0.5 and sinks > 0.5, "%.2f and %.2f m down" % [floats, sinks])


func walks() -> float:
	await put_on_deck(Vector3(-2.0, 0, 2.0))
	key(KEY_W, true)
	await seconds(0.4)
	var from := on_deck()
	await seconds(0.4)
	var went := on_deck().distance_to(from) / 0.4
	let_go()
	return went


func into_the_sea() -> void:
	let_go()
	player.velocity = Vector3.ZERO
	player.go_home(Transform3D(Basis.IDENTITY, ship.to_global(Vector3(14, -1.3, -14))))
	player.pitch = 0.0
	await seconds(1.5)


func swims() -> float:
	await into_the_sea()
	key(KEY_W, true)
	await seconds(1.5)
	var from := player.global_position
	await seconds(2.0)
	var went := Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length() / 2.0
	let_go()
	return went


func dives() -> float:
	await into_the_sea()
	key(KEY_C, true)
	await seconds(2.0)
	var down := player.depth - player.float_line
	let_go()
	return down


func hangs() -> float:
	await into_the_sea()
	await seconds(3.5)
	return player.depth - player.float_line


# ---------------------------------------------------------------- bandages

func healing() -> void:
	await start_with({&"bandage": 2})
	player.needs.process_mode = Node.PROCESS_MODE_INHERIT
	player.needs.set("_since_hurt", 0.0)
	player.needs.water = 100.0
	player.needs.health = 40.0
	await press(KEY_H)
	check("H uses one bandage", player.pockets.goods[&"bandage"] == 1 and player.first_aid.busy > 0.0)
	await seconds(0.6)
	check("your hands wrap it round", player.hands.shows(&"bandage"))
	await press(KEY_H)
	check("one at a time", player.pockets.goods[&"bandage"] == 1 and said.has("You are wrapped up already"), str(said))
	await seconds(1.9)
	player.needs.set("_since_hurt", 0.0)
	check("half way there after half the time", absf(player.needs.health - 58.0) < 4.0, "%.0f" % player.needs.health)
	await seconds(2.6)
	check("and 35 health after 5 seconds", absf(player.needs.health - 75.0) < 2.0, "%.0f" % player.needs.health)
	check("and your hook is back in your hands", player.hands.shows(&"hook"))
	player.pockets.turn_out()
	player.needs.health = 40.0
	await press(KEY_H)
	check("with none it says so", said[-1].contains("no bandage") and player.needs.health < 45.0, said[-1])
	give({&"bandage": 1})
	await turn_to(&"bag")
	await go_to(pouch.goods, 0)
	await press(KEY_SPACE)
	check("it can be used from the bag too", not bag.open and player.first_aid.left > 0.0 and player.pockets.goods.get(&"bandage", 0) == 0)
	await seconds(0.5)
	quiet()
	player.first_aid.stop()


# ---------------------------------------------------------------- making

func at_a_bench() -> void:
	await start_with({&"rubber": 6, &"cloth": 6, &"twine": 4})
	var list := bag.make
	var line := func(kind: StringName) -> int:
		for i in list._lines.size():
			if list._lines[i].kind == kind:
				return i
		return -1
	await turn_to(&"make")
	check("away from a bench, what needs one is left out", line.call(&"boots") < 0 and line.call(&"bandage") >= 0 and list._more > 5, "%d more" % list._more)
	await press(KEY_G)
	check("G shows it anyway", line.call(&"boots") >= 0 and list._lines[line.call(&"boots")].far)
	while list.at != line.call(&"boots"):
		await press(KEY_S if list.at < line.call(&"boots") else KEY_W)
	await press(KEY_SPACE)
	check("but it can't be made here", player.pockets.goods.get(&"boots", 0) == 0 and bag.help.text == "Stand beside a workbench to make this", bag.help.text)
	var bench := Thing.new()
	bench.kind = &"workbench"
	ship.add_child(bench)
	bench.position = on_deck() + Vector3(0, 0, -1.5)
	await ticks(20)
	await press(KEY_SPACE)
	check("beside a workbench it can", player.pockets.goods.get(&"boots", 0) == 1 and player.pockets.goods[&"rubber"] == 3 and bag.open, mine())
	bench.position += Vector3(0, 0, -4.0)
	await press(KEY_G)
	await ticks(20)
	check("and it is gone again when you walk off", line.call(&"boots") < 0)
	while list.at != line.call(&"net"):
		await press(KEY_S if list.at < line.call(&"net") else KEY_W)
	await press(KEY_D)
	var other: StringName = list._lines[list.at].group
	await press(KEY_A)
	check("left and right jump from group to group, back to where you were", other == &"tools" and list._lines[list.at].kind == &"net", "%s, then %s" % [other, list._lines[list.at].kind])
	bench.free()
	await press(KEY_TAB)
	BagScreen.open_bench(player, &"loom")
	await ticks(3)
	check("a bench can show only what is made there", bag.open and list._lines.all(func(l: Dictionary) -> bool: return Catalogue.RECIPES[l.kind].get("at", &"") == &"loom") and list._lines.size() > 4)
	await press(KEY_TAB)
	await turn_to(&"make")
	check("and only while you use it", line.call(&"floor") >= 0)
	await press(KEY_TAB)


# ---------------------------------------------------------------- the lines on the screen

func lines_of_news() -> void:
	await start_with({&"timber": 12})
	await seconds(4.0)
	player.pockets.add(&"timber", 2)
	await ticks(3)
	var lines: Array = news.get("_lines")
	check("a line says what you got", lines.size() == 1 and lines[0].kind == &"timber" and lines[0].n == 2)
	player.pockets.add(&"timber", 1)
	await ticks(3)
	lines = news.get("_lines")
	check("more of the same adds to it", lines.size() == 1 and lines[0].n == 3)
	for good: StringName in Catalogue.GOODS.keys().slice(1, 9):
		player.pockets.add(good, 1)
	await ticks(3)
	lines = news.get("_lines")
	check("never more than five", lines.size() == GoodsNews.LINES)
	await seconds(4.5)
	lines = news.get("_lines")
	check("and they go away", lines.is_empty(), str(lines.size()))


# ---------------------------------------------------------------- two people

func two_people() -> void:
	await start_with({&"timber": 12, &"rope": 7})
	var other: Player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	other.number = 1
	world.add_child(other)
	var screen: Hud = (load("res://scenes/hud.tscn") as PackedScene).instantiate()
	screen.player = other
	world.hud.get_parent().add_child(screen)
	player.camera.make_current()
	other.needs.process_mode = Node.PROCESS_MODE_DISABLED
	other.go_home(Transform3D(Basis.IDENTITY, ship.to_global(Vector3(-0.75, 0.05, 0.75))))
	controls.kind = PlayerInput.Kind.KEYBOARD
	other.controls.kind = PlayerInput.Kind.CONTROLLER
	other.controls.controller = 1
	other.pockets.add(&"coconut", 5, true)
	await ticks(10)
	var theirs := BagScreen.of(other)
	await turn_to(&"bag")
	button(JOY_BUTTON_Y, true, 1)
	await ticks(3)
	button(JOY_BUTTON_Y, false, 1)
	await ticks(3)
	check("two bags open at once", bag.open and theirs.open and bag.now == &"bag" and theirs.now == &"make")
	button(JOY_BUTTON_LEFT_SHOULDER, true, 1)
	await ticks(3)
	button(JOY_BUTTON_LEFT_SHOULDER, false, 1)
	await ticks(3)
	await go_to(pouch.goods, 0)
	await press(KEY_SPACE)
	await go_to(pouch.goods, 4)
	await press(KEY_SPACE)
	check("each one goes by its own buttons", theirs.now == &"bag" and bag.now == &"bag" and mine() == ", rope 7, , , timber 12" and lie(other.pockets.piles()) == "coconut 5", "%s | %s" % [mine(), lie(other.pockets.piles())])
	await press(KEY_TAB)
	check("and one can close without the other", not bag.open and theirs.open and other.controls.in_list and not controls.in_list)
	player.outfit.worn[&"head"] = &"cap"
	check("each has clothes of their own", not other.outfit.wears(&"cap"))
	screen.free()
	other.free()
	controls.kind = PlayerInput.Kind.ANYTHING


# ---------------------------------------------------------------- saving

func saving() -> void:
	await start_with({&"timber": 25, &"rope": 7, &"coconut": 3})
	player.outfit.worn = {&"body": &"wetsuit", &"back": &"backpack"} as Dictionary[StringName, StringName]
	await turn_to(&"bag")
	await go_to(pouch.goods, 2)
	await press(KEY_SPACE)
	await go_to(pouch.goods, 9)
	await press(KEY_SPACE)
	await go_to(pouch.goods, 3)
	await press(KEY_G)
	await press(KEY_TAB)
	await seconds(1.2)
	var box := ship.deck.add_thing(&"locker", Vector2i(-1, -1), 0) as Locker
	box.put(&"glass", 30)
	box.piles.shift(1, 6, 10)
	var was := [mine(), lie(box.piles), player.outfit.worn.duplicate()]
	Saves.in_tests_too = true
	var saved: bool = world.saves.save_now()
	await open_world()
	find_everything()
	await seconds(1.0)
	quiet()
	var boxes := ship.deck.things().filter(func(t: Thing) -> bool: return t is Locker)
	check("everything lies where it lay after saving and loading", saved and mine() == was[0] and not boxes.is_empty() and lie((boxes[0] as Locker).piles) == was[1], "%s | %s" % [mine(), was[0]])
	check("you still wear what you wore", player.outfit.worn == was[2] and player.pockets.slots() == 20, str(player.outfit.worn))
	check("and the sack is where you put it", sacks().size() == 1 and sacks()[0].goods == {&"coconut": 3}, str(sacks()[0].goods if not sacks().is_empty() else {}))
	Saves.in_tests_too = false
