extends "res://workshop/tests/test_kit.gd"
## Fishing with real presses: cast, wait, strike, fight every kind of fish and land it, lose some, and keep them alive in a tub
## and a live well. Then the log book, and saving.

const OUT := -1.224 ## facing the way the current goes, clear of the island

var rod: RodTool
var how := &"" ## how the last one was lost


func _init() -> void:
	peaceful = true


func run() -> void:
	rod = player.hands.tool_named(&"rod") as RodTool
	rod.lost.connect(func(why: StringName) -> void: how = why)
	player.hands.give(&"rod")
	world.get_node("Shoals").set_physics_process(false)
	await ready_on_deck()
	await casting()
	await where_nothing_bites()
	await waiting_for_a_bite()
	await too_soon_and_too_late()
	await every_kind()
	await losing_them()
	await small_ones()
	await big_ones()
	await in_the_live_well()
	await saving()
	await putting_it_away()
	await a_shoal()
	await the_book()
	await with_a_controller()


func ready_on_deck(at := Vector3(0.9, 0, 0.9), facing := OUT) -> void:
	if player.carrying:
		var thing := player.hand_over()
		thing.queue_free()
	if rod.state != RodTool.State.IN_HAND:
		await click(MOUSE_BUTTON_RIGHT)
		await seconds(0.6)
	await put_on_deck(at, facing)
	player.pitch = -0.08
	for i in 120:
		if player.hands.ready_to_use() and rod.state == RodTool.State.IN_HAND:
			break
		await get_tree().physics_frame


## Swings back until it is this strong and lets go. True once the float is in the water.
func cast(power := 1.0, sweet := false) -> bool:
	mouse(MOUSE_BUTTON_LEFT, true)
	for i in 200:
		await get_tree().physics_frame
		if rod.state == RodTool.State.SWINGING and (rod.sweet if sweet else rod.power >= power):
			break
	mouse(MOUSE_BUTTON_LEFT, false)
	for i in 400:
		await get_tree().physics_frame
		if rod.state in [RodTool.State.WAITING, RodTool.State.STRANDED]:
			break
	return rod.state == RodTool.State.WAITING


func far() -> float:
	return Vector2(rod._at.x - player.global_position.x, rod._at.z - player.global_position.z).length()


## Brings this kind to the hook, and waits until it has it.
func bring(kind: StringName, kilos := 0.0) -> bool:
	rod._until = 0.2
	for i in 60:
		await get_tree().physics_frame
		if rod.bite == RodTool.Bite.TOUCHING:
			break
	rod.coming = kind
	rod._kilos = kilos if kilos > 0.0 else (Species.ALL[kind].kilos as Vector3).y
	for i in 600:
		await get_tree().physics_frame
		if rod.bite == RodTool.Bite.UNDER:
			return true
	return false


## Hooks one of this kind for certain.
func hook(kind: StringName, kilos := 0.0) -> bool:
	if not await cast(0.55):
		return false
	if not await bring(kind, kilos):
		return false
	await ticks(12)
	await click()
	await ticks(2)
	return rod.state == RodTool.State.FIGHTING


## Someone who watches the gauge: winds while the needle is low, lets go near the red, and looks the other way to the fish.
func fight_it(most := 150.0) -> float:
	var holding := false
	var t := 0.0
	while t < most and rod.state == RodTool.State.FIGHTING:
		var f := rod.fight
		var want := f.tight < (0.92 if f.act == &"dive" else 0.80) and not f.in_air
		if want != holding:
			holding = want
			mouse(MOUSE_BUTTON_LEFT, want)
		look_at_spot(rod._at)
		player.yaw += 0.42 * signf(f.swims)
		player.pitch = clampf(player.pitch, -0.6, 0.1)
		await get_tree().physics_frame
		t += 1.0 / 60.0
	mouse(MOUSE_BUTTON_LEFT, false)
	return t


## And lifts it out if it is a big one.
func lift_it() -> void:
	if rod.state == RodTool.State.BESIDE:
		look_at_spot(rod._at)
		await ticks(20)
		await tap(KEY_E)
	for i in 180:
		await get_tree().physics_frame
		if player.carrying:
			break
	await ticks(10)


func catch_one(kind: StringName, kilos := 0.0) -> bool:
	for i in 4:
		await ready_on_deck()
		if await hook(kind, kilos):
			await fight_it()
			await lift_it()
			if player.carrying is BigFish:
				return true
	return false


# ---------------------------------------------------------------- casting

func casting() -> void:
	check("the rod is in both hands", player.hands.shows(&"rod") and rod.state == RodTool.State.IN_HAND)
	give({&"raw_fish": 3})
	var ok := await cast(0.12)
	var short := far()
	check("a flick drops it close by", ok and short > 2.0 and short < 9.0, "%.1f m" % short)
	check("bait goes on the hook by itself", rod.bait == &"raw_fish" and player.pockets.goods[&"raw_fish"] == 2)
	await click(MOUSE_BUTTON_RIGHT)
	await seconds(0.7)
	check("bait nobody ate comes back", rod.state == RodTool.State.IN_HAND and player.pockets.goods[&"raw_fish"] == 3)
	await cast(0.90)
	var long := far()
	await click(MOUSE_BUTTON_RIGHT)
	await seconds(0.7)
	ok = await cast(1.0, true)
	var best := far()
	check("a full swing goes a long way", long > 18.0 and long < 30.0, "%.1f m" % long)
	check("and further at the right moment", ok and best > long + 1.0, "%.1f m" % best)
	var tip := rod._tip
	check("the line starts at the tip of the rod", tip.distance_to(player.camera.global_position) > 1.4 and tip.distance_to(player.camera.global_position) < 2.8, "%.2f m off" % tip.distance_to(player.camera.global_position))
	var high := []
	for i in 60:
		await ticks(3)
		high.append(rod._at.y - Sea.height_at(rod._at.x, rod._at.z))
	check("the float rides the waves", (high.max() as float) < 0.2 and (high.min() as float) > -0.25, "%.2f to %.2f" % [high.min(), high.max()])
	mouse(MOUSE_BUTTON_LEFT, true)
	var from := far()
	await seconds(1.5)
	var after := far()
	mouse(MOUSE_BUTTON_LEFT, false)
	check("holding the button winds it in", after < from - 3.0, "%.1f to %.1f m" % [from, after])
	await click(MOUSE_BUTTON_RIGHT)
	await seconds(0.7)
	mouse(MOUSE_BUTTON_LEFT, true)
	await seconds(0.4)
	await click(MOUSE_BUTTON_RIGHT)
	check("the other button calls a cast off", rod.state == RodTool.State.IN_HAND)
	mouse(MOUSE_BUTTON_LEFT, false)
	await seconds(0.3)


func where_nothing_bites() -> void:
	await ready_on_deck(Vector3(-1.1, 0, 0.9), OUT)
	player.pitch = -1.2
	var said := [""]
	var hear := func(text: String, _s: float) -> void: said[0] = text
	player.said.connect(hear)
	await cast(0.05)
	check("on the deck it says so", rod.state == RodTool.State.STRANDED and String(said[0]).contains("water"), said[0])
	await click(MOUSE_BUTTON_RIGHT)
	await seconds(0.7)
	player.said.disconnect(hear)


func waiting_for_a_bite() -> void:
	await ready_on_deck()
	await cast(0.8)
	var t := 0.0
	var touched := 0
	var before := rod.bite
	while t < 45.0 and rod.bite != RodTool.Bite.UNDER:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if rod.bite == RodTool.Bite.TOUCHING and before == RodTool.Bite.NONE:
			touched += 1
		before = rod.bite
	check("something bites by itself", rod.bite == RodTool.Bite.UNDER and touched > 0, "a %s after %.0f s" % [rod.coming, t])
	await ticks(14)
	check("the float is pulled right under", rod._at.y < Sea.height_at(rod._at.x, rod._at.z) - 0.35)
	rod._until = 0.0
	await ticks(3)
	await click(MOUSE_BUTTON_RIGHT)
	await seconds(0.7)


func too_soon_and_too_late() -> void:
	give({&"raw_fish": 5})
	await ready_on_deck()
	await cast(0.5)
	rod._until = 0.2
	for i in 60:
		await get_tree().physics_frame
		if rod.bite == RodTool.Bite.TOUCHING:
			break
	how = &""
	await click()
	check("too soon and it swims off", how == &"early" and rod.state == RodTool.State.WAITING and rod.bite == RodTool.Bite.NONE)
	check("with the bait still on", rod.bait == &"raw_fish")
	await bring(&"barracuda")
	await seconds(RodTool.STRIKE_WITHIN + 0.15)
	check("too late and it takes the bait", how == &"late" and rod.bait == &"" and rod.state == RodTool.State.WAITING)
	await click(MOUSE_BUTTON_RIGHT)
	await seconds(0.7)


# ---------------------------------------------------------------- the fight

func every_kind() -> void:
	var crew := Crew.of(player)
	for kind in Species.ALL:
		var landed := false
		var tries := 0
		var took := 0.0
		var why := ""
		while not landed and tries < 4:
			tries += 1
			await ready_on_deck()
			how = &""
			if not await hook(kind):
				why += "no hook "
				continue
			took = await fight_it()
			if how != &"":
				why += "%s after %.0f s " % [how, took]
			await lift_it()
			landed = player.carrying is BigFish
		var right: bool = landed and (player.carrying as BigFish).fish.get("kind") == kind and int(crew.best(kind).get("count", 0)) >= 1
		check("a %s can be landed" % kind, right, "%.0f s, try %d %s" % [took, tries, why])


func losing_them() -> void:
	await ready_on_deck()
	await hook(&"trevally", 20.0)
	var before := rod.line_left
	how = &""
	mouse(MOUSE_BUTTON_LEFT, true)
	for i in 900:
		await get_tree().physics_frame
		if how != &"":
			break
	mouse(MOUSE_BUTTON_LEFT, false)
	check("holding on through a run snaps the line", how == &"snapped" and rod.line_left < before, "%s, %.0f m left" % [how, rod.line_left])
	await seconds(1.0)
	check("and the rod is still in your hand", player.hands.holding == &"rod" and rod.state == RodTool.State.IN_HAND)
	await ready_on_deck()
	await hook(&"butterflyfish")
	how = &""
	for i in 3600:
		await get_tree().physics_frame
		if how != &"":
			break
	check("a slack line loses the hook", how == &"slipped", how)
	await ready_on_deck()
	await hook(&"coral_trout")
	how = &""
	for i in 1800:
		await get_tree().physics_frame
		if how != &"":
			break
	check("left alone, a coral trout gets into the reef", how == &"reef", how)


# ---------------------------------------------------------------- what you do with them

func small_ones() -> void:
	check("a small one is in one hand", await catch_one(&"clownfish") and player.carrying.grips()[1] == &"none" and player.carrying.slows == 0.0)
	await click()
	await ticks(5)
	check("it can go on the string", player.carrying == null and player.pockets.fish.size() == 1 and player.pockets.fish[0].kind == &"clownfish")
	player.pockets.fish.clear()
	await ready_on_deck(Vector3(0.0, 0, 0.9), 0.0)
	give({&"plastic": 10, &"rope": 10, &"timber": 10})
	player.builder.make(&"fish_bucket")
	await ticks(10)
	check("the tub is made straight into your arms", player.carrying is FishBucket)
	await click(MOUSE_BUTTON_RIGHT)
	await seconds(2.0)
	var tub := get_tree().get_nodes_in_group(&"loose").filter(func(n: Node) -> bool: return n is FishBucket)[0] as FishBucket
	check("it stands on the deck", tub.state == Carried.State.ABOARD and tub.global_basis.y.y > 0.95, str(tub.state))
	var fish := BigFish.hand_to(player, {"kind": &"blue_tang", "kilos": 0.4, "by": 0})
	look_at_spot(tub.global_position)
	await ticks(10)
	await tap(KEY_E)
	await ticks(5)
	check("a small fish goes in the tub", tub.fish.get("kind") == &"blue_tang" and player.carrying == null and not is_instance_valid(fish))
	await tap(KEY_E)
	await ticks(10)
	check("and the tub can be carried with it", player.carrying == tub)
	await seconds(50.0)
	check("it lives in there", tub.fish.get("kind") == &"blue_tang")
	player.yaw = 0.0
	player.pitch = 0.0
	await click()
	await seconds(1.0)
	var out := get_tree().get_nodes_in_group(&"loose").filter(func(n: Node) -> bool: return n is BigFish)
	check("tipping it out puts the fish on the deck", tub.fish.is_empty() and not tub.full and out.size() == 1, "%d fish" % out.size())
	for f: Node in out:
		f.queue_free()
	await seconds(2.0)
	check("the tub fills up again near the sea", tub.full)
	tub.take_fish()
	player.hand_over()
	tub.queue_free()


func big_ones() -> void:
	await ready_on_deck(Vector3(0.0, 0, 0.0), 0.0)
	var fish := BigFish.hand_to(player, {"kind": &"trevally", "kilos": 18.0, "by": 0})
	await ticks(10)
	check("a big one takes both arms", player.carrying == fish and fish.grips() == ([&"cradle", &"cradle"] as Array[StringName]) and fish.slows > 0.25, "%.2f slower" % fish.slows)
	await seconds(30.0)
	check("it is still alive after 30 seconds", not fish.fish.is_empty() and fish._body.life < 0.35)
	await seconds(11.0)
	check("and dead after 40", fish.fish.is_empty() and not fish.meat.is_empty())
	var had: int = player.pockets.goods.get(&"raw_fish", 0)
	player.pockets.goods[&"raw_fish"] = 0
	await click()
	await ticks(4)
	check("then it is cut up for the pan", player.pockets.goods.get(&"raw_fish", 0) == Pockets.portions(18.0) and player.carrying == null, "%d, had %d" % [player.pockets.goods.get(&"raw_fish", 0), had])
	await raft(4, 6)
	await ready_on_deck(Vector3(0.0, 0, 3.6), 0.0)
	fish = BigFish.hand_to(player, {"kind": &"coral_trout", "kilos": 5.0, "by": 0})
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	for i in 180:
		await get_tree().physics_frame
		if player.carrying == null:
			break
	let_go()
	check("run with it and it slips out", player.carrying == null and is_instance_valid(fish) and not fish.is_queued_for_deletion())
	fish.queue_free()
	await ready_on_deck(Vector3(1.2, 0, 0.0), -PI * 0.5)
	fish = BigFish.hand_to(player, {"kind": &"barracuda", "kilos": 9.0, "by": 0})
	await ticks(5)
	player.pitch = 0.1
	await click()
	await seconds(1.2)
	check("in the sea it swims away", not is_instance_valid(fish) or fish.is_queued_for_deletion())


func in_the_live_well() -> void:
	await raft(4, 6)
	await ready_on_deck(Vector3(-0.75, 0, 1.4), 0.0)
	var well := ship.deck.add_thing(&"live_well", Vector2i(-1, 0), 0) as LiveWell
	await ticks(5)
	var fish := BigFish.hand_to(player, {"kind": &"trevally", "kilos": 18.0, "by": 0})
	look_at_spot(well.global_position + well.global_basis * Vector3(0, 0.45, -0.1))
	await ticks(12)
	await tap(KEY_E)
	await ticks(5)
	check("a big fish goes in the live well", well.fish.size() == 1 and player.carrying == null and not is_instance_valid(fish), str(player.use_ray.get_collider()))
	await seconds(60.0)
	check("and lives there", well.fish.size() == 1 and not well._swimmers[0].is_dead())
	check("no room for another", not well.has_room_for({"kind": &"clownfish", "kilos": 0.04, "by": 0}))
	await tap(KEY_E)
	await ticks(10)
	check("it comes out into your arms again", player.carrying is BigFish and (player.carrying as BigFish).fish.kilos == 18.0 and well.fish.is_empty())
	(player.carrying as BigFish).take_fish()
	for i in 3:
		check("small one %d fits" % (i + 1), well.put_fish({"kind": &"clownfish", "kilos": 0.04, "by": 0}))
	check("but not a fourth", not well.put_fish({"kind": &"clownfish", "kilos": 0.04, "by": 0}))
	var tub := Loose.of(player).drop(&"fish_bucket", player.global_transform) as FishBucket
	player.take_up(tub)
	await ticks(10)
	await tap(KEY_E)
	await ticks(5)
	check("the tub scoops one out", tub.fish.get("kind") == &"clownfish" and well.fish.size() == 2)
	await tap(KEY_E)
	await ticks(5)
	check("and tips it in again", tub.fish.is_empty() and well.fish.size() == 3)
	player.hand_over()
	tub.queue_free()


func saving() -> void:
	var well := ship.deck.things().filter(func(t: Thing) -> bool: return t is LiveWell)[0] as LiveWell
	var loose := Loose.of(player)
	var tub := loose.drop(&"fish_bucket", Transform3D(Basis.IDENTITY, ship.to_global(Vector3(0.5, 0.4, 2.0)))) as FishBucket
	tub.put_fish({"kind": &"lionfish", "kilos": 0.8, "by": 1})
	await seconds(1.5)
	var deck: Variant = JSON.parse_string(JSON.stringify(ship.deck.pack()))
	var things: Variant = JSON.parse_string(JSON.stringify(loose.pack()))
	well.fish.clear()
	ship.deck.unpack(deck)
	loose.unpack(things)
	await seconds(0.5)
	well = ship.deck.things().filter(func(t: Thing) -> bool: return t is LiveWell)[0] as LiveWell
	check("the live well keeps its fish", well.fish.size() == 3 and well.fish[0].kind == &"clownfish" and absf(well.fish[0].kilos - 0.04) < 0.001)
	tub = loose.all().filter(func(n: Carried) -> bool: return n is FishBucket)[0] as FishBucket
	check("so does the tub", tub.fish.get("kind") == &"lionfish" and tub.fish.by == 1)
	well.unpack({"fish": [{"kind": "dragon"}, 4, {"kind": "trevally", "kilos": 1e9}, {"kind": "clownfish"}]})
	check("a damaged save does no harm", well.fish.size() == 1 and well.fish[0].kilos <= 83.0)
	well.unpack({"fish": [{"kind": "trevally", "kilos": 18.0}]})
	ship.deck.remove_thing(Vector2i(-1, 0))
	await seconds(0.3)
	check("a well that goes leaves its fish on the deck", loose.all().any(func(n: Carried) -> bool: return n is BigFish and (n as BigFish).fish.get("kind") == &"trevally"))
	for n in loose.all():
		n.queue_free()
	rod.line_left = 30.0
	var kept: Variant = JSON.parse_string(JSON.stringify(rod.pack()))
	rod.unpack({})
	check("a new rod has a full reel", rod.line_left == RodTool.FULL)
	rod.unpack(kept)
	check("the line left on the reel is kept", rod.line_left == 30.0)
	rod.unpack({})


# ---------------------------------------------------------------- the rest

func putting_it_away() -> void:
	give({&"raw_fish": 4})
	await ready_on_deck(Vector3(0.9, 0, 0.9))
	var had: int = player.pockets.goods[&"raw_fish"]
	await cast(0.6)
	player.hands.give(&"spear")
	await tap(KEY_1)
	await seconds(0.3)
	check("changing tools brings the line in", rod.state == RodTool.State.IN_HAND and not rod.line.visible and player.pockets.goods[&"raw_fish"] == had)
	player.hands.hold(&"rod")
	await ready_on_deck()
	await hook(&"trevally")
	player.go_home(Transform3D(Basis.IDENTITY, Vector3(6.0, -1.5, 8.0)))
	await seconds(0.5)
	check("so does falling in, with a fish on", rod.state == RodTool.State.IN_HAND and rod.fight == null and player.mode == Player.Mode.SWIM)
	await ready_on_deck()
	await cast(0.6)
	await tap(KEY_ESCAPE)
	await ticks(10)
	world.menu.close()
	await ticks(5)
	check("and so does the menu", rod.state == RodTool.State.IN_HAND)


func a_shoal() -> void:
	var shoals := Shoals.of(player)
	check("it finds a place for a shoal", shoals.gather())
	var off := Vector2(shoals.where.x, shoals.where.z).length()
	check("60 to 140 metres off, in open water", off > 55.0 and off < 145.0 and not Places.close_to_any(shoals.where.x, shoals.where.z, 10.0), "%.0f m" % off)
	shoals.gather(ship.global_position + Vector3(12.0, 0, 4.0), 60.0)
	shoals.set_physics_process(true)
	await seconds(9.0)
	check("fish bite faster there", shoals.near(shoals.where.x, shoals.where.z) > 0.9 and Bites.wait(&"", 1.0) < 12.0)
	shoals.left = 0.0
	await seconds(9.0)
	check("and then it breaks up", shoals.amount == 0.0 and not shoals.foam.visible)
	shoals.set_physics_process(false)


func the_book() -> void:
	await ready_on_deck()
	var book := LogBook.of(player)
	await tap(KEY_J)
	await seconds(0.4)
	check("the book opens", book.open and book.book.visible and player.controls.in_list)
	check("and the game goes on behind it", not get_tree().paused)
	var was := book.at
	await tap(KEY_S)
	await ticks(5)
	check("the keys move through it", book.at != was, str(book.at))
	await tap(KEY_SPACE)
	await seconds(0.4)
	check("and turn the page", book.tab == 1 and book.at == 0)
	var page := Control.new()
	book.add_page("Notes", page)
	for i in 9: # other pages may come first
		if not page.visible:
			await tap(KEY_SPACE)
			await seconds(0.4)
	check("somebody else's page fits in", book.tab >= 2 and page.visible and page.size == LogBook.PAGE)
	await tap(KEY_J)
	await seconds(0.4)
	check("it closes again", not book.open and not player.controls.in_list)
	var card := player.hud.get_node("CatchCard") as CatchCard
	Crew.of(player).fish.erase(&"red_emperor")
	Crew.of(player).caught(&"red_emperor", 6.0, player)
	await seconds(0.5)
	check("landing one shows a card", card.card.visible and card.news.text == "First one" and card.title.text == "Red emperor")


func with_a_controller() -> void:
	player.controls.kind = PlayerInput.Kind.CONTROLLER
	await ready_on_deck()
	stick(JOY_AXIS_RIGHT_X, 0.4)
	await ticks(2)
	stick(JOY_AXIS_RIGHT_X, 0.0)
	await ticks(5)
	trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await seconds(0.6)
	check("the trigger swings the rod back", rod.state == RodTool.State.SWINGING)
	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await seconds(2.5)
	check("and letting go casts", rod.state in [RodTool.State.WAITING, RodTool.State.STRANDED], str(rod.state))
	trigger(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await ticks(4)
	trigger(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await seconds(0.7)
	check("the other trigger brings it back", rod.state == RodTool.State.IN_HAND)
	var book := LogBook.of(player)
	button(JOY_BUTTON_DPAD_LEFT, true)
	await ticks(3)
	button(JOY_BUTTON_DPAD_LEFT, false)
	await seconds(0.4)
	for i in 9: # it opens where it was last closed, so leaf through to the fish
		button(JOY_BUTTON_A, true)
		await ticks(3)
		button(JOY_BUTTON_A, false)
		await seconds(0.4)
		if book.tab == 0:
			break
	var was := book.at
	button(JOY_BUTTON_DPAD_DOWN, true)
	await ticks(3)
	button(JOY_BUTTON_DPAD_DOWN, false)
	await ticks(5)
	var moved := book.at != was and book.tab == 0
	button(JOY_BUTTON_B, true)
	await ticks(3)
	button(JOY_BUTTON_B, false)
	await ticks(5)
	check("the book works with a controller", moved and not book.open, "at %d on %d" % [book.at, book.tab])
