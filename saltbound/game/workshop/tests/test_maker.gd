extends "res://workshop/tests/test_kit.gd"
## The benches, each from building it to using what it makes, with real presses: the grill and its pot, the furnace with its
## bellows and red metal, and the workbench. test_loom.gd has the rest of them.

const AT := Vector2i(0, 0)
var bench: Bench


func _init() -> void:
	peaceful = true


func run() -> void:
	world.shark.process_mode = Node.PROCESS_MODE_DISABLED
	Weather.held = true
	await raft(4, 4)
	await built_by_hand()
	await grill()
	await stew()
	await furnace()
	await red_metal()
	await workbench()


# ---------------------------------------------------------------- helpers

## Puts a bench on the raft, stands in front of it, and leaves nobody holding anything.
func set_up(kind: StringName, goods := {}) -> void:
	let_go()
	var work := BenchWork.of(player)
	if work.is_busy():
		work.finish()
	for t in ship.deck.things():
		ship.deck.remove_thing(Deck.cell_at(ship.to_local(t.global_position)))
	await ticks(2)
	player.pockets.goods.clear()
	player.pockets.changed.emit()
	give(goods)
	bench = ship.deck.add_thing(kind, AT, 0) as Bench
	await put_on_deck(Vector3(0.75, 0, 1.62))


## Looks at a part of the bench and gives back the hint on the screen.
func look(at: Vector3) -> String:
	look_at_spot(bench.global_transform * at)
	await ticks(4)
	return world.hud.use_label.text if world.hud.use_label.is_visible_in_tree() else ""


## Time goes by for the benches only, which is much quicker to work out than the whole sea.
func later(long: float) -> void:
	for i in int(long * 30.0):
		for t in ship.deck.things():
			if t is Bench:
				t._physics_process(1.0 / 30.0)
	await ticks(3)


func press(times := 1, apart := 6) -> void:
	for i in times:
		await tap(KEY_E)
		await ticks(apart)


func have(kind: StringName) -> int:
	return player.pockets.goods.get(kind, 0)


# ---------------------------------------------------------------- the tests

func built_by_hand() -> void:
	player.pockets.goods.clear()
	give({&"stone": 4, &"scrap": 2})
	await put_on_deck(Vector3(0.75, 0, 1.62))
	player.pitch = -0.9
	player.builder.start(&"grill")
	await seconds(0.4)
	await click()
	await seconds(0.6)
	var things := ship.deck.things()
	check("a grill is built like any other piece", things.size() == 1 and things[0] is Grill and have(&"stone") == 0, str(things.size()))
	player.builder.leave()
	await seconds(0.3)


const GRATE := Vector3(0.0, 0.54, -0.10)
const COALS := Vector3(0.0, 0.10, 0.18)
const POT := Vector3(0.0, 0.62, -0.42)

func grill() -> void:
	await set_up(&"grill", {&"timber": 3, &"raw_fish": 3, &"crab_meat": 1})
	var g := bench as Grill
	var words := await look(COALS)
	await press()
	var lights := await look(COALS)
	await press()
	check("timber goes on the fire, and a second press lights it", words.contains("timber") and lights.contains("Light") and g.lit and have(&"timber") == 2, "[%s] [%s]" % [words, lights])
	await look(GRATE)
	await press(3)
	click(MOUSE_BUTTON_RIGHT)
	await ticks(8)
	await press(1)
	check("three fish and a crab claw lie on it", g._count(0, 99) == 4 and have(&"raw_fish") == 0 and have(&"crab_meat") == 0, str(g.places))
	await later(12.0)
	var half := (g._food[0][&"raw_fish"].material_override as ShaderMaterial).get_shader_parameter(&"done") as float
	check("they change colour as they cook", half > 0.2 and half < 0.8, "%.2f" % half)
	await later(17.0)
	words = await look(GRATE)
	check("and it says when they are ready", words.contains("ready"), words)
	await press()
	check("one press takes all four", have(&"grilled_fish") == 3 and have(&"grilled_crab") == 1 and g._count(0, 999) == 0, str(player.pockets.goods))
	give({&"raw_fish": 1})
	await press()
	g.fuel[0].left = 90.0
	await later(70.0)
	words = await look(GRATE)
	await press()
	check("left too long it burns to charcoal", words.contains("burnt") and have(&"charcoal") == 1, "[%s]" % words)
	g.fuel[0].left = 1.0
	await seconds(1.5)
	check("and the fire goes out when nothing is left to burn", not g.lit and g.fuel.is_empty())
	give({&"raw_fish": 1})
	await press()
	await look(COALS)
	await press(2)
	await seconds(3.0)
	var now: float = g.places[0].time
	check("charcoal burns three times as long", g.lit and g.fuel[0].kind == &"charcoal" and is_equal_approx(Grill.FUEL[&"charcoal"], Grill.FUEL[&"timber"] * 3.0) and now > 0.0, str(g.fuel))
	# whole fish from the string
	player.pockets.goods.clear()
	player.pockets.fish.clear()
	player.pockets.add_fish(&"coral_trout", 4.0)
	words = await look(GRATE)
	await press()
	check("a whole fish is cut up right here", words.to_lower().contains("coral trout") and player.pockets.fish.is_empty() and have(&"raw_fish") == Pockets.portions(4.0) - 1, "[%s] %s" % [words, str(player.pockets.goods)])
	Weather.rain = 1.0
	await seconds(4.0)
	check("rain cools the fire but doesn't put it out", g.lit and g.heat < 0.7, "%.2f" % g.heat)
	Weather.rain = 0.0


func stew() -> void:
	await set_up(&"grill", {&"timber": 2, &"raw_fish": 2, &"seaweed": 1, &"coconut": 1})
	var g := bench as Grill
	await look(COALS)
	await press(3)
	await look(POT)
	await press(4)
	check("two fish, seaweed and a coconut fill the pot", g._pot_is_full() and player.pockets.is_empty(), str(g.pot))
	await later(40.0)
	var words := await look(POT)
	await press(2)
	check("and it makes two bowls of stew", words.contains("stew") and have(&"stew") == 2 and g.bowls == 0, "[%s]" % words)
	player.needs.food = 30.0
	player.needs.eat(&"stew")
	check("which fill you up", player.needs.food >= 79.0, "%.0f" % player.needs.food)


const MOUTH := Vector3(-0.26, 0.66, 0.20)
const STOKE := Vector3(-0.26, 0.18, 0.42)
const LEDGE := Vector3(-0.26, 0.55, 0.28)
const BELLOWS := Vector3(0.50, 0.50, 0.14)

func furnace() -> void:
	await set_up(&"furnace", {&"timber": 6, &"sand": 4})
	var f := bench as Furnace
	var words := await look(STOKE)
	await press(2)
	check("the furnace takes timber and is lit", words.contains("timber") and f.lit and f.fuel > 40.0, "[%s] %.0f" % [words, f.fuel])
	words = await look(MOUTH)
	await press(2)
	check("two lots of sand go in", words.contains("sand") and f.waiting == 2 and f.holds == &"sand" and have(&"sand") == 0, "[%s] %d" % [words, f.waiting])
	await later(8.0)
	var slow := f.melted
	await seconds(4.0)
	slow = f.melted - slow
	words = await look(BELLOWS)
	key(KEY_E, true)
	await seconds(4.0)
	f.melted = 1.0
	var fast := f.melted
	await seconds(4.0)
	fast = f.melted - fast
	key(KEY_E, false)
	check("somebody at the bellows makes it twice as fast", words.contains("bellows") and fast > slow * 1.9, "[%s] %.1f and %.1f in 4 s" % [words, slow, fast])
	check("and their hand is on the handle", BenchWork.of(player).bench == f)
	f.fuel = 200.0
	await later(45.0)
	words = await look(MOUTH)
	await press(2, 12)
	check("glass is drawn out glowing onto the ledge", words.contains("glass") and f.ledge.size() == 2 and f.done == 0, "[%s] %s" % [words, str(f.ledge)])
	words = await look(LEDGE)
	await press()
	check("it is too hot to touch at first", words.contains("hot") and have(&"glass") == 0, words)
	await later(22.0)
	await look(LEDGE)
	await press(2, 12)
	check("and then you pick it up", have(&"glass") == 2 and f.ledge.is_empty(), str(player.pockets.goods))
	# charcoal needs no fuel
	f.fuel = 0.0
	f.lit = false
	await look(MOUTH)
	await press(1)
	await look(STOKE)
	words = await look(STOKE)
	await press(1)
	await later(35.0)
	await look(MOUTH)
	await press(1)
	check("timber burns down to charcoal by itself", words.contains("Light") and have(&"charcoal") == 2, "[%s] %s" % [words, str(player.pockets.goods)])


func red_metal() -> void:
	await set_up(&"furnace", {&"scrap": 8})
	var f := bench as Furnace
	f.fuel = 290.0
	f.heat = 1.0
	f.lit = true
	await look(MOUTH)
	await press(3)
	check("three lots of scrap go in", f.waiting == 3 and have(&"scrap") == 2, str(f.waiting))
	var anvil := ship.deck.add_thing(&"workbench", Vector2i(1, 0), 0) as Workbench
	await later(100.0)
	check("and melt", f.done == 3, "%d" % f.done)
	for i in 3:
		await put_on_deck(Vector3(0.75, 0, 1.62))
		bench = f
		await look(MOUTH)
		await press()
		await look(LEDGE)
		await press()
		var held := BenchWork.of(player).has_bar()
		await put_on_deck(Vector3(2.25, 0, 1.62))
		bench = anvil
		var words := await look(Vector3(0, 0.98, -0.30))
		await press(1, 20)
		var started: bool = anvil.job.get("what", "") == "hammer"
		await press(4, 30)
		check("bar %d goes red hot in the tongs from the ledge to the workbench and is hammered" % (i + 1), held and words.contains("Hammer") and started and anvil.job.is_empty(), "[%s] %s" % [words, str(anvil.job)])
	check("three of them make one to spare", have(&"metal") == 4, str(player.pockets.goods))
	# too late
	f.ledge.append({"kind": &"metal", "age": 60.0})
	await put_on_deck(Vector3(0.75, 0, 1.62))
	bench = f
	var cold := await look(LEDGE)
	await press()
	check("a bar left to go cold is just a bar", cold.contains("metal bar") and have(&"metal") == 5 and not BenchWork.of(player).has_bar(), cold)


func workbench() -> void:
	await set_up(&"workbench", {&"timber": 3, &"metal": 2, &"rubber": 2, &"rope": 2})
	var w := bench as Workbench
	var before := player.hands.has(&"spear_gun")
	player.builder.make(&"spear_gun")
	await ticks(30)
	check("making something fine starts the work on the bench", w.job.get("what", "") == "make" and have(&"metal") == 2 and not before, str(w.job))
	var words := await look(Vector3(0, 0.98, -0.30))
	await press(1, 30)
	await press(1, 30)
	var on_beat: float = w.job.get("blows", 0.0)
	await press(1, 30)
	await ticks(20)
	check("three blows on the beat do it, and only then is it paid for", words.contains("spear gun") and on_beat > 2.0 and w.job.is_empty() and player.hands.has(&"spear_gun") and have(&"metal") == 0, "[%s] %.1f %s" % [words, on_beat, str(w.job)])
	player.hands.hold(&"hook")
	give({&"timber": 3, &"metal": 2, &"rubber": 2, &"rope": 2})
	player.hands.tools.erase(&"spear_gun")
	player.builder.make(&"spear_gun")
	await ticks(30)
	for i in 4:
		await click()
		await ticks(66)
	check("out of time it takes four, and it still works", w.job.is_empty() and player.hands.has(&"spear_gun"), str(w.job))
	player.hands.hold(&"hook")
	player.hands.tools.erase(&"spear_gun")
	for t in ship.deck.things():
		ship.deck.remove_thing(Deck.cell_at(ship.to_local(t.global_position)))
	await ticks(3)
	give({&"timber": 3, &"metal": 2, &"rubber": 2, &"rope": 2})
	player.builder.make(&"spear_gun")
	await ticks(5)
	check("without a bench close by it can't be made", not player.hands.has(&"spear_gun") and have(&"metal") == 2)
	await set_up(&"workbench")
	player.pockets.add_fish(&"red_emperor", 6.0)
	await look(Vector3(0, 0.98, -0.30))
	await press(1, 20)
	await press(4, 32)
	check("a fish is cut into portions on it", player.pockets.fish.is_empty() and have(&"raw_fish") == Pockets.portions(6.0), str(player.pockets.goods))
