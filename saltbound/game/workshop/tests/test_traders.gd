extends "res://workshop/tests/test_kit.gd"
## The three boats that come by to trade: how they come and go, standing on them, and buying and selling with real presses.

var visits: Visits
var trader: Trader
var boat: Visitor


## Something with a live fish in it, held in both arms.
class Tub:
	extends Carried
	var fish := {"kind": &"coral_trout", "kilos": 4.0, "by": 0}

	func take_fish() -> Dictionary:
		var one := fish
		fish = {}
		return one

	func put_fish(_one: Dictionary) -> bool:
		return false


## A treasure in the hand.
class Lump:
	extends Carried
	var what := &"brass_compass"


func _init() -> void:
	peaceful = true


func run() -> void:
	visits = world.get_node("Traders")
	Saves.in_tests_too = false
	visits.until_next = 9999.0
	await finds_its_way()
	await comes_and_lies_there()
	await can_be_climbed()
	await trades_by_keys()
	await says_no()
	await trades_by_mouse_and_controller()
	await sells_fish_and_treasure()
	await orders()
	await two_at_once()
	await waits_for_you()
	await minds_the_weather()
	await gets_cross()
	await remembers()


func until(what: Callable, limit: float) -> bool:
	for i in int(limit * 30.0):
		if what.call():
			return true
		await ticks(2)
	return what.call()


## The long way over the water without the waiting: the boat goes on by itself, as fast as the computer can work it out.
func hurry(going_on: Callable) -> void:
	for i in 30 * 240:
		if not going_on.call():
			return
		boat._physics_process(1.0 / 30.0)
		if i % 900 == 899:
			await ticks(1)


func bring(kind: StringName) -> void:
	if visits.on_the_way:
		visits.on_the_way.boat.put_away()
		visits.on_the_way = null
	visits.send(kind)
	trader = visits.trader(kind)
	boat = trader.boat
	boat.be_at_berth()
	await ticks(30)


func money() -> int:
	return Crew.of(world).money


func purse(n: int) -> void:
	Crew.of(world).earn(n - money())


func page() -> TradePage:
	var bag := BagScreen.of(player)
	return bag.guest as TradePage if bag.open else null


## Goes to the slot with this in it, one key press at a time.
func go_to(kind: StringName, left_side: bool) -> bool:
	for i in 40:
		var p := page()
		if p == null:
			return false
		var grid := p.mine if left_side else p.theirs
		var some := p._have if left_side else p._get
		var want := -1
		for k in some.size():
			if some[k].kind == kind and some[k].sort != &"order":
				want = k
		if want < 0:
			return false
		if p.on == grid and grid.at == want:
			return true
		var code := KEY_RIGHT
		if p.on != grid:
			code = KEY_LEFT if left_side else KEY_RIGHT
		else:
			var here := Vector2i(grid.at % grid.columns, grid.at / grid.columns)
			var there := Vector2i(want % grid.columns, want / grid.columns)
			code = (KEY_DOWN if there.y > here.y else KEY_UP) if there.y != here.y else (KEY_RIGHT if there.x > here.x else KEY_LEFT)
		await tap(code)
		await ticks(3)
	return false


func stand_by_the_skipper() -> void:
	player.go_home(Transform3D(Basis.IDENTITY, boat.to_global(trader.stands[0] + Vector3(0.0, 0.05, -1.35))))
	await seconds(0.8)
	await until(func() -> bool: return not trader.skipper.walking, 6.0)
	look_at_spot(trader.skipper.global_position + Vector3(0, 1.1, 0))
	await ticks(6)


# ---------------------------------------------------------------- the boat

func finds_its_way() -> void:
	visits.chart.feel_all(world.get_world_3d().direct_space_state)
	var space := world.get_world_3d().direct_space_state
	var touched := 0
	var late := 0
	var worst := ""
	var kinds: Array[StringName] = [&"nola", &"jasper", &"boof"]
	for i in 20:
		if i == 14: # the last six come for somebody who is ashore
			player.go_home(Transform3D(Basis.IDENTITY, Vector3(-24, 6, -30)))
			await seconds(1.5)
			await until(func() -> bool: return player.is_on_floor(), 3.0)
		var t := visits.trader(kinds[i % 3])
		var b := t.boat
		if not b.come(ship, world.players, visits.chart):
			late += 1
			continue
		var steps := 0
		var bad := false
		while b.state == Visitor.Way.COMING and steps < 30 * 200:
			b._physics_process(1.0 / 30.0)
			steps += 1
			if steps % 10 == 0 and not visits.chart.hull_fits(space, b.at, b.faces, b.long * 0.92, b.wide * 0.9):
				bad = true
				worst = "%s at %s" % [t.kind, b.at.round()]
		if b.state != Visitor.Way.LYING:
			late += 1
			worst = "%s still %s, %.0f m off after %d s" % [t.kind, Visitor.Way.keys()[b.state], b.at.distance_to(b.berth_at), steps / 30]
		b.leave()
		steps = 0
		while b.state == Visitor.Way.GOING and steps < 30 * 200:
			b._physics_process(1.0 / 30.0)
			steps += 1
			if steps % 10 == 0 and not visits.chart.hull_fits(space, b.at, b.faces, b.long * 0.92, b.wide * 0.9):
				bad = true
				worst = "%s leaving at %s" % [t.kind, b.at.round()]
		if b.state != Visitor.Way.AWAY:
			late += 1
			worst = "%s still going" % t.kind
		touched += int(bad)
	check("twenty boats come and go without touching land, rock or wreck", touched == 0, "%d touched, %s" % [touched, worst])
	check("and every one of them gets there and gets away", late == 0, "%d did not, %s" % [late, worst])
	visits.on_the_way = null
	await put_on_deck(Vector3(-0.7, 0, 0.7))


func comes_and_lies_there() -> void:
	await put_on_deck(Vector3(-0.7, 0, 0.7))
	check("nothing is about at first", visits.on_the_way == null and not visits.trader(&"nola").boat.visible)
	visits.until_next = 0.5
	visits.last = &"boof"
	player.pockets.fish = [{"kind": &"coral_trout", "kilos": 4.0}]
	check("a boat sets out by itself", await until(func() -> bool: return visits.on_the_way != null, 4.0))
	trader = visits.on_the_way
	if trader == null:
		return
	boat = trader.boat
	check("not the one that came last", trader.kind != &"boof", String(trader.kind))
	check("it starts far off", boat.global_position.distance_to(ship.global_position) > 600.0)
	await hurry(func() -> bool: return boat.distance_to(player.global_position) > 206.0)
	await ticks(20)
	check("the horn goes while it is still a way off", trader._horned and boat.distance_to(player.global_position) > 150.0)
	await hurry(func() -> bool: return boat.distance_to(player.global_position) > 72.0)
	var waved := false
	var took := 0.0
	while boat.state != Visitor.Way.LYING and took < 90.0:
		await ticks(6)
		took += 0.1
		waved = waved or trader.skipper.waving > 0.0
	check("it lies beside the raft in the end", boat.is_here(), "%.0f s" % took)
	check("somebody waves on the way in", waved)
	var gap := boat.at.distance_to(boat.berth_at)
	check("where it should", gap < 1.5, "%.2f m off" % gap)
	var card := SpeechCard.of(player)
	check("and they say hello", card.left > 0.0 and card.who_says == trader.title(), card.line)
	var low := INF
	var high := -INF
	var least := INF
	for i in 60:
		await ticks(6)
		low = minf(low, boat.global_position.y)
		high = maxf(high, boat.global_position.y)
		least = minf(least, boat.distance_to(ship.global_position))
	check("it bobs", high - low > 0.03, "%.2f m" % (high - low))
	check("and never bumps the raft", least > ship.deck.half.x + 2.0, "%.1f m" % least)
	player.pockets.fish.clear()


func can_be_climbed() -> void:
	for kind: StringName in [&"nola", &"jasper", &"boof"]:
		await bring(kind)
		var from: Vector3 = {&"nola": Vector3(3.4, -0.6, 2.1), &"jasper": Vector3(1.9, -0.6, 6.4), &"boof": Vector3(4.0, -0.6, 0.6)}[kind]
		var to: Vector3 = {&"nola": Vector3(0.0, 0.8, 2.1), &"jasper": Vector3(1.9, 0.6, 2.0), &"boof": Vector3(0.0, 0.6, 0.6)}[kind]
		var start := boat.to_global(from)
		start.y = sea.height_at(start.x, start.z) - player._floats_at() # afloat, or they would drop in, go deep and pass under it
		player.go_home(Transform3D(Basis.IDENTITY, start))
		await ticks(20)
		key(KEY_W, true)
		var up := await until(func() -> bool:
			face(boat.to_global(to))
			player.pitch = 0.05
			return player.ship == boat, 8.0)
		key(KEY_W, false)
		check("%s: up out of the water and aboard" % kind, up, str(boat.to_local(player.global_position).snappedf(0.1)))
		if not up:
			continue
		await seconds(0.6)
		player.go_home(Transform3D(Basis.IDENTITY, boat.to_global(trader.stands[0] + Vector3(0.0, 0.05, -1.35))))
		await seconds(0.8)
		var was := boat.to_local(player.global_position)
		await seconds(3.0)
		var slid := boat.to_local(player.global_position).distance_to(was)
		check("%s: you stand still on it" % kind, player.ship == boat and slid < 0.06, "%.3f m" % slid)
		was = boat.to_local(player.global_position)
		player.yaw = PI / 2.0
		key(KEY_W, true)
		await seconds(0.45)
		key(KEY_W, false)
		await ticks(20)
		check("%s: and can walk" % kind, boat.to_local(player.global_position).distance_to(was) > 0.5 and player.ship == boat, "%.2f m" % boat.to_local(player.global_position).distance_to(was))


# ---------------------------------------------------------------- trading

func trades_by_keys() -> void:
	await bring(&"boof")
	player.pockets.goods.clear()
	give({&"scrap": 5, &"timber": 3})
	purse(0)
	await stand_by_the_skipper()
	check("looking at them offers a trade", player._target != null and str(player._target.call(&"prompt", player)).begins_with("Trade with"), str(player._target))
	await tap(KEY_E)
	await ticks(20)
	check("E opens the trade page", page() != null)
	if page() == null:
		return
	check("going to the scrap", await go_to(&"scrap", true))
	var pays: int = page()._slot().get("price", 0)
	await tap(KEY_SPACE)
	await ticks(6)
	check("one press sells one", player.pockets.goods.get(&"scrap", 0) == 4 and money() == pays, "%d scrap, $%d" % [player.pockets.goods.get(&"scrap", 0), money()])
	await click(MOUSE_BUTTON_RIGHT)
	await ticks(6)
	check("the other button sells the lot", player.pockets.goods.get(&"scrap", 0) == 0 and money() == pays * 5, "$%d" % money())
	trader.stock = {&"rubber": {"n": 7, "price": 10, "scarce": false}, &"glass": {"n": 1, "price": 9, "scarce": true}}
	purse(65)
	await ticks(20)
	check("going to the rubber", await go_to(&"rubber", false))
	await tap(KEY_SPACE)
	await ticks(6)
	check("one press buys one", player.pockets.goods.get(&"rubber", 0) == 1 and money() == 55, "%d, $%d" % [player.pockets.goods.get(&"rubber", 0), money()])
	await click(MOUSE_BUTTON_RIGHT)
	await ticks(6)
	check("the other button buys five", player.pockets.goods.get(&"rubber", 0) == 6 and money() == 5 and trader.stock[&"rubber"].n == 1, "%d, $%d" % [player.pockets.goods.get(&"rubber", 0), money()])


func says_no() -> void:
	if page() == null:
		return
	await tap(KEY_SPACE)
	await ticks(6)
	check("no money, no rubber", player.pockets.goods.get(&"rubber", 0) == 6 and money() == 5)
	purse(500)
	full_bag()
	var had := player.pockets.have(&"rubber")
	await ticks(20)
	await go_to(&"rubber", false)
	await tap(KEY_SPACE)
	await ticks(6)
	check("a full bag buys nothing", page()._slot().get("kind", &"") == &"rubber" and player.pockets.have(&"rubber") == had and money() == 500, "$%d" % money())
	await tap(KEY_TAB)
	await ticks(10)
	check("Tab closes it", page() == null and not controls.in_list)
	player.pockets.goods.clear()


func trades_by_mouse_and_controller() -> void:
	await bring(&"jasper")
	give({&"cloth": 6})
	purse(100)
	await stand_by_the_skipper()
	await tap(KEY_E)
	await ticks(20)
	if page() == null:
		check("Jasper trades", false)
		return
	# the mouse: push the pointer onto the first slot on the left, and click
	var bag := BagScreen.of(player)
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(3, 0)
	Input.parse_input_event(e)
	await ticks(4)
	var want := page().mine.position + page().mine.rect_of(0).get_center()
	for i in 60:
		var now := bag.pointer.position
		var to := bag.sheet.position + (page().position + want) * bag.sheet.scale
		var by := (to - now)
		if by.length() < 8.0:
			break
		e = InputEventMouseMotion.new()
		e.relative = by.limit_length(60.0) * 0.6
		Input.parse_input_event(e)
		await ticks(2)
	var had: int = player.pockets.goods.get(&"cloth", 0)
	await click()
	await ticks(6)
	check("a click on the cloth sells one", player.pockets.goods.get(&"cloth", 0) == had - 1 and money() > 100, "%d cloth, $%d" % [player.pockets.goods.get(&"cloth", 0), money()])
	# a controller
	trader.stock = {&"twine": {"n": 9, "price": 3, "scarce": false}}
	await ticks(20)
	for i in 6:
		if page().on == page().theirs:
			break
		button(JOY_BUTTON_DPAD_RIGHT, true)
		await ticks(3)
		button(JOY_BUTTON_DPAD_RIGHT, false)
		await ticks(3)
	for i in 6:
		if page()._slot().get("kind", &"") == &"twine" and page()._slot().sort != &"order": # they may have asked for twine themselves
			break
		button(JOY_BUTTON_DPAD_RIGHT, true)
		await ticks(3)
		button(JOY_BUTTON_DPAD_RIGHT, false)
		await ticks(3)
	button(JOY_BUTTON_A, true)
	await ticks(3)
	button(JOY_BUTTON_A, false)
	await ticks(6)
	check("A buys one", player.pockets.goods.get(&"twine", 0) == 1, str(page()._slot()))
	trigger(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await ticks(6)
	trigger(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await ticks(6)
	check("the left trigger buys five", player.pockets.goods.get(&"twine", 0) == 6, "%d" % player.pockets.goods.get(&"twine", 0))
	button(JOY_BUTTON_B, true)
	await ticks(3)
	button(JOY_BUTTON_B, false)
	await ticks(10)
	check("B closes it", page() == null)


func sells_fish_and_treasure() -> void:
	await bring(&"nola")
	player.pockets.goods.clear()
	purse(0)
	player.pockets.fish = [{"kind": &"red_emperor", "kilos": 6.0}]
	var tub := Tub.new()
	world.add_child(tub)
	await stand_by_the_skipper()
	player.take_up(tub)
	await ticks(6)
	look_at_spot(trader.skipper.global_position + Vector3(0, 1.1, 0))
	await ticks(6)
	await tap(KEY_E)
	await ticks(20)
	if page() == null:
		check("Nola trades", false)
		return
	check("a live fish and a dead one are both there", page()._have.size() == 2, str(page()._have.size()))
	await go_to(&"red_emperor", true)
	await tap(KEY_SPACE)
	await ticks(8)
	var dead := money()
	check("sells the one on the string", player.pockets.fish.is_empty() and dead >= 40, "$%d" % dead)
	await go_to(&"coral_trout", true)
	await tap(KEY_SPACE)
	await ticks(8)
	check("and the live one, for more than a dead one", tub.fish.is_empty() and money() - dead > 40, "$%d" % (money() - dead))
	await tap(KEY_TAB)
	await ticks(10)
	player.hand_over()
	tub.queue_free()
	await bring(&"boof")
	purse(0)
	var find := Lump.new()
	world.add_child(find)
	await stand_by_the_skipper()
	player.take_up(find)
	await ticks(4)
	look_at_spot(trader.skipper.global_position + Vector3(0, 1.1, 0))
	await ticks(6)
	await tap(KEY_E)
	await ticks(20)
	await go_to(&"brass_compass", true)
	await tap(KEY_SPACE)
	await ticks(8)
	check("a treasure asks first", player.carrying == find and money() == 0 and page().card.about.has("warn"))
	await tap(KEY_SPACE)
	await ticks(8)
	check("and sells the second time", player.carrying == null and money() >= 90, "$%d" % money())
	await tap(KEY_TAB)
	await ticks(10)


func orders() -> void:
	await bring(&"boof")
	player.pockets.goods.clear()
	purse(0)
	for t in visits.traders():
		visits.memory(t.kind).order = {}
	visits.memory(&"boof").order = {"goods": &"scrap", "n": 4, "words": "Fourteen scrap metal", "pays": 60, "taken": false}
	await stand_by_the_skipper()
	await tap(KEY_E)
	await ticks(20)
	if page() == null:
		check("the note can be read", false)
		return
	page().on = page().mine
	for i in 4:
		if page().on == page().theirs and page().theirs.at == 0:
			break
		await tap(KEY_RIGHT if page().on == page().mine else KEY_LEFT)
		await ticks(3)
	await tap(KEY_SPACE)
	await ticks(8)
	check("a press takes the note", visits.memory(&"boof").order.get("taken", false) and visits.open_orders().size() == 1, str(page()._slot().get("sort", "")))
	await tap(KEY_SPACE)
	await ticks(8)
	check("nothing is paid for nothing", money() == 0)
	give({&"scrap": 5})
	await ticks(20)
	for i in 4:
		if page().on == page().theirs and page().theirs.at == 0:
			break
		await tap(KEY_RIGHT if page().on == page().mine else KEY_LEFT)
		await ticks(3)
	await tap(KEY_SPACE)
	await ticks(8)
	check("handing it over pays", money() == 60 and player.pockets.goods.get(&"scrap", 0) == 1 and visits.memory(&"boof").order.is_empty(), "$%d" % money())
	await tap(KEY_TAB)
	await ticks(10)


func two_at_once() -> void:
	var two := world.come_in(PlayerInput.Kind.CONTROLLER, 1)
	two.needs.process_mode = Node.PROCESS_MODE_DISABLED
	await ticks(10)
	await bring(&"boof")
	purse(100)
	player.pockets.goods.clear()
	trader.stock = {&"glass": {"n": 1, "price": 9, "scarce": false}}
	visits.memory(&"boof").order = {}
	await stand_by_the_skipper()
	two.go_home(Transform3D(Basis.IDENTITY, boat.to_global(trader.stands[0] + Vector3(1.15, 0.05, -0.55))))
	await seconds(0.8)
	var way := trader.skipper.global_position + Vector3(0, 1.1, 0) - two.camera.global_position
	two.yaw = atan2(-way.x, -way.z) - (two.ship.global_rotation.y if two.ship else 0.0)
	two.pitch = atan2(way.y, Vector2(way.x, way.z).length())
	await ticks(6)
	check("both are aboard", player.ship == boat and two.ship == boat and boat.aboard().size() == 2)
	await tap(KEY_E)
	button(JOY_BUTTON_X, true, 1)
	await ticks(3)
	button(JOY_BUTTON_X, false, 1)
	await ticks(20)
	var a := page()
	var b := BagScreen.of(two).guest as TradePage if BagScreen.of(two).open else null
	check("both can trade at once", a != null and b != null, "%s, %s, %s" % [a, b, two._target])
	if a and b:
		for p: TradePage in [a, b]:
			p.on = p.theirs
			p.theirs.at = 0
		key(KEY_SPACE, true)
		button(JOY_BUTTON_A, true, 1)
		await ticks(4)
		key(KEY_SPACE, false)
		button(JOY_BUTTON_A, false, 1)
		await ticks(10)
		var got := player.pockets.have(&"glass") + two.pockets.have(&"glass")
		check("only one of them gets the last pane", got == 1 and money() == 91, "%d, $%d" % [got, money()])
	await tap(KEY_TAB)
	button(JOY_BUTTON_B, true, 1)
	await ticks(3)
	button(JOY_BUTTON_B, false, 1)
	await ticks(10)
	check("and both close theirs", page() == null and not BagScreen.of(two).open)
	world.go_out()
	await ticks(5)


# ---------------------------------------------------------------- going

func waits_for_you() -> void:
	await bring(&"nola")
	trader.left = 62.0
	await stand_by_the_skipper()
	await seconds(4.0)
	check("a last call one minute before", trader._called)
	trader.left = 0.5
	await seconds(8.0)
	check("it does not go with you aboard", boat.is_here() and player.ship == boat)
	await put_on_deck(Vector3(-0.7, 0, 0.7))
	check("and goes when you are off", await until(func() -> bool: return boat.state == Visitor.Way.GOING, 4.0))
	await seconds(3.0)
	await hurry(func() -> bool: return boat.state == Visitor.Way.GOING)
	await ticks(4)
	check("over the horizon, and then it is not there at all", boat.state == Visitor.Way.AWAY and not boat.visible and not boat.can_process())
	check("the next is a while off", visits.on_the_way == null and visits.until_next > 400.0, "%.0f s" % visits.until_next)
	var same := false
	for i in 60:
		same = same or visits._whose_turn() == &"nola"
	check("and it won't be her again", not same)


func minds_the_weather() -> void:
	Weather.rain = 1.0
	visits.until_next = 0.2
	await seconds(1.5)
	check("nobody comes in a storm", visits.on_the_way == null and visits.until_next > 5.0, "%.0f s until they look again" % visits.until_next)
	Weather.rain = 0.0
	visits.until_next = 0.2
	check("but when it clears", await until(func() -> bool: return visits.on_the_way != null, 4.0))


func gets_cross() -> void:
	await bring(&"jasper")
	visits.memory(&"jasper").trust = 0.6
	player.hands.give(&"spear")
	player.go_home(Transform3D(Basis.IDENTITY, boat.to_global(Vector3(0.9, 0.85, -1.2))))
	await seconds(0.8)
	look_at_spot(boat.to_global(Vector3(0.9, 0.6, -2.4)))
	for i in 3:
		await click()
		await seconds(1.0)
	check("hit twice, they have had enough", trader.angry and visits.memory(&"jasper").trust < 0.4, "%.2f" % visits.memory(&"jasper").trust)
	await put_on_deck(Vector3(-0.7, 0, 0.7))
	check("and go", await until(func() -> bool: return boat.state == Visitor.Way.GOING, 6.0))


func remembers() -> void:
	Saves.in_tests_too = true
	visits.memory(&"nola").trust = 0.5
	visits.memory(&"nola").visits = 3
	visits.memory(&"nola").order = Market.new_order(&"nola", {})
	visits.memory(&"nola").order.taken = true
	visits.last = &"boof"
	purse(77)
	var words: String = visits.memory(&"nola").order.words
	world.saves.save_now()
	await open_world()
	visits = world.get_node("Traders")
	var m := visits.memory(&"nola")
	check("they remember you", is_equal_approx(m.trust, 0.5) and m.visits == 3 and visits.last == &"boof", str(m))
	check("and what they asked for", m.order.get("words", "") == words and m.order.get("taken", false))
	check("and the money is still there", money() == 77, "$%d" % money())
	Saves.in_tests_too = false
