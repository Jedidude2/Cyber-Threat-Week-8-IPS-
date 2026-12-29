extends "res://workshop/tests/test_kit.gd"
## Saving, loading, damaged files, starting again and quitting. The player never presses anything to save.

const F := Saves.FOLDER

var said: Array[String] = []


func run() -> void:
	if OS.get_environment("SAVE_TEST") == "quit": # this is the second copy of the game that quitting() starts
		await quit_with_the_menu()
		return
	check("tests save nothing unless they ask", not world.saves.save_now() and not DirAccess.dir_exists_absolute(F))
	Saves.in_tests_too = true
	await round_trip()
	await from_stage_one()
	await by_itself()
	await three_copies()
	await damaged()
	await rubbish()
	await no_room_on_the_disk()
	for who: String in ["keyboard", "controller", "mouse"]:
		await start_again(who)
	await quitting()
	await a_plain_start()
	await how_long_it_takes()


# ---------------------------------------------------------------- helpers

func reopen(held_still := false) -> void:
	await open_world(held_still)
	said.clear()
	player.said.connect(func(text: String, _s: float) -> void: said.append(text))


func files() -> Array[String]:
	var out: Array[String] = []
	out.assign(DirAccess.get_files_at(F))
	return out


func number_in(title: String) -> int:
	var d := Saves.read(F + title)
	return -1 if d.is_empty() else int(d.number)


func write(title: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(F + title, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func wipe() -> void:
	for title in files():
		DirAccess.remove_absolute(F + title)


## What the game would save this moment, without the parts that change by themselves.
func now() -> String:
	var d: Dictionary = world.saves.call("_gather")
	return JSON.stringify(d, "\t")


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func press_key(code: Key) -> void:
	key(code, true)
	await frames(3)
	key(code, false)
	await frames(3)


func press(b: JoyButton) -> void:
	button(b, true)
	await frames(3)
	button(b, false)
	await frames(3)


func picked() -> String:
	var f := get_viewport().gui_get_focus_owner()
	return str(f.name) if f else "nothing"


## A raft with a bit of everything: an odd shape with a hole in it, things on it, bites, guards and full nets.
func odd_raft() -> void:
	var deck := ship.deck
	for x in range(-4, 5):
		for y in range(-3, 4):
			var cell := Vector2i(x, y)
			if not deck.floors.has(cell) and not (x == 2 and y == 1) and (x + y * 3) % 7 != 0:
				deck.add_floor(&"floor", cell)
	for cell: Vector2i in deck.floors.keys(): # drop whatever ended up on its own
		if not deck.floors.has(cell):
			continue
		if deck.open_sides(cell).size() == 4:
			deck.remove_floor(cell)
	deck.add_floor(&"net", Vector2i(-1, -4))
	deck.add_floor(&"net", Vector2i(0, -4))
	var drift := world.drift
	for kind: StringName in [&"plank", &"barrel", &"crate"]:
		(deck.floors[Vector2i(-1, -4)] as CatchNet).call("_catch", drift.make(kind))
	(deck.add_thing(&"still", Vector2i(1, 0), 1) as Still).full = 1.4
	var locker := deck.add_thing(&"locker", Vector2i(-2, 0), 3) as Locker
	locker.put(&"timber", 33)
	locker.put(&"scrap", 7)
	deck.add_thing(&"bunk", Vector2i(1, -1), 2)
	player.needs.until_tired = 120.0
	deck.guard(Vector2i(3, 0))
	var open := deck.bitable()
	deck.floors[open[0]].bitten()
	deck.floors[open[1]].bitten()
	deck.floors[open[1]].bitten()


# ---------------------------------------------------------------- the tests

func round_trip() -> void:
	await reopen()
	odd_raft()
	player.pockets.add_all({&"timber": 12, &"rope": 3, &"scrap": 1})
	player.hands.give(&"spear")
	player.needs.health = 71.5
	player.needs.water = 42.25
	world.drift.drop_bag(Vector3(20, 0, 15), {&"plastic": 9, &"rope": 2})
	world.drift.drop_bag(Vector3(-27, 3.2, -50), {&"timber": 4, &"tools": ["spear"]})
	await seconds(3.0)
	get_tree().paused = true
	var before := now()
	check("a big odd raft saves", world.saves.save_now() and files().has("raft_1.json"), "%d pieces, %d bytes" % [ship.deck.floors.size(), FileAccess.get_file_as_bytes(F + "raft_1.json").size()])
	var bags := world.drift.bags().size()
	await reopen(true)
	var after := now()
	check("and comes back exactly as it was", before == after and before.length() > 2000, first_difference(before, after))
	check("bags float where they were left", world.drift.bags().size() == bags and bags == 2, "%d" % world.drift.bags().size())
	await seconds(1.0)
	check("you start on the raft beside the bunk", player.ship == ship and player.is_on_floor() and ship.to_local(player.global_position).distance_to(Vector3(1.5 * 1.5, 0, -0.75)) < 0.8, "%s" % on_deck())
	check("with your spear in your hands", player.hands.holding == &"spear" and player.hands.has(&"hook"))
	var there := world.drift.bags().filter(func(f: Flotsam) -> bool: return f.global_position.y > 0.8)
	check("a bag left on the island lies on the ground", there.size() == 1, "%s" % str(world.drift.bags().map(func(f: Flotsam) -> String: return str(f.global_position))))
	key(KEY_ESCAPE, true) # the shapes under your feet and the saved ones agree
	key(KEY_ESCAPE, false)
	await frames(4)
	world.menu.close()


## A raft that was really built and saved in the first version that could save. Nobody should lose theirs to a new version.
func from_stage_one() -> void:
	wipe()
	write("raft_1.json", FileAccess.get_file_as_bytes("res://workshop/tests/old_saves/stage_1.json"))
	await reopen()
	var things := ship.deck.things().map(func(t: Node) -> String: return String(t.get(&"kind")))
	things.sort()
	check("a raft from stage 1 opens whole", ship.deck.floors.size() == 56 and things == ["bunk", "locker", "still"] and said.is_empty(), "%d floors, %s" % [ship.deck.floors.size(), things])
	check("with everything its owner had", player.pockets.goods.get(&"timber", 0) == 12 and player.pockets.goods.get(&"plastic", 0) == 7 and player.hands.has(&"hook") and player.hands.has(&"spear"), str(player.pockets.goods))
	check("and saves as a new one", world.saves.save_now() and int(Saves.read(F + "raft_1.json").version) == Saves.VERSION)
	wipe()


func first_difference(a: String, b: String) -> String:
	var x := a.split("\n")
	var y := b.split("\n")
	for i in mini(x.size(), y.size()):
		if x[i] != y[i]:
			return "line %d: %s became %s" % [i, x[i].strip_edges(), y[i].strip_edges()]
	return "%d and %d lines" % [x.size(), y.size()]


func by_itself() -> void:
	wipe()
	await reopen()
	await seconds(58.0)
	var early := files().size()
	await seconds(4.0)
	check("saves by itself after a minute", early == 0 and files().has("raft_1.json"), str(files()))
	var n := number_in("raft_1.json")
	await seconds(3.0)
	ship.deck.add_floor(&"floor", Vector2i(1, 0))
	await seconds(1.2)
	var soon := number_in("raft_1.json")
	await seconds(1.4)
	check("saves two seconds after building", soon == n and number_in("raft_1.json") == n + 1, "%d then %d" % [soon, number_in("raft_1.json")])
	ship.deck.remove_floor(Vector2i(1, 0))
	await seconds(2.6)
	check("and after taking apart", number_in("raft_1.json") == n + 2 and (Saves.read(F + "raft_1.json").deck as Array).size() == 4)
	await seconds(5.0)
	await press_key(KEY_ESCAPE)
	check("saves when the menu opens", world.menu.visible and number_in("raft_1.json") == n + 3, world.menu.help.text.replace("\n", " / "))
	await press_key(KEY_ESCAPE)
	await seconds(2.0)
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	check("saves when the window is closed", number_in("raft_1.json") == n + 4)
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	check("but not twice for the same moment", number_in("raft_1.json") == n + 4)


func three_copies() -> void:
	var n := number_in("raft_1.json")
	for i in 5:
		await seconds(0.5)
		player.pockets.add(&"rope", 1)
		world.saves.save_now()
	check("keeps the last three", number_in("raft_1.json") == n + 5 and number_in("raft_2.json") == n + 4 and number_in("raft_3.json") == n + 3 and files().size() == 3, str(files()))
	# The computer went off after the old files moved down and before the new one took its place.
	DirAccess.rename_absolute(F + "raft_1.json", F + "raft_new.json")
	await reopen()
	check("finishes a save that was cut short", world.saves.times == n + 5 and files().size() == 3 and number_in("raft_1.json") == n + 5, "number %d, %s" % [world.saves.times, files()])
	# Someone wants an older raft back, and puts its file first by hand.
	DirAccess.copy_absolute(F + "raft_3.json", F + "raft_1.json")
	await reopen()
	check("a file put back by hand is the one that counts", world.saves.times == n + 3, "number %d" % world.saves.times)


func damaged() -> void:
	var good := FileAccess.get_file_as_bytes(F + "raft_1.json")
	for how: String in ["half written", "empty", "zeros", "not a save"]:
		wipe()
		await reopen()
		for i in 3:
			player.pockets.add(&"timber", 1)
			world.saves.save_now()
		var bytes := FileAccess.get_file_as_bytes(F + "raft_1.json")
		match how:
			"half written": bytes = bytes.slice(0, bytes.size() / 2)
			"empty": bytes = PackedByteArray()
			"zeros": bytes.fill(0)
			"not a save": bytes = "{\"hello\": [1, 2, 3]}".to_utf8_buffer()
		write("raft_1.json", bytes)
		await reopen()
		await frames(5)
		var told := world.hud.message.text
		check("newest file %s: the one before it is used" % how, player.pockets.goods.get(&"timber", 0) == 2 and world.saves.times == 2, "timber %d, number %d" % [player.pockets.goods.get(&"timber", 0), world.saves.times])
		check("newest file %s: and you are told" % how, told.contains("damaged"), told)
		player.pockets.add(&"timber", 5)
		world.saves.save_now()
		check("newest file %s: the next save is good again" % how, number_in("raft_1.json") == 3 and files().has("damaged.json") and number_in("raft_2.json") == 2, str(files()))
		await reopen()
		await frames(5)
		check("newest file %s: told only once" % how, not world.hud.message.text.contains("damaged") and player.pockets.goods.get(&"timber", 0) == 7, world.hud.message.text)
	write("raft_3.json", good.slice(0, 40))
	await reopen()
	await frames(5)
	check("an old spare copy that is damaged is no news", not world.hud.message.text.contains("damaged") and player.pockets.goods.get(&"timber", 0) == 7, world.hud.message.text)
	wipe()
	for title in Saves.COPIES:
		write(title, good.slice(0, 40))
	await reopen()
	await frames(5)
	check("nothing readable at all: a new raft, and you are told", ship.deck.floors.size() == 4 and world.hud.message.text.contains("damaged"), world.hud.message.text)


## Files full of nonsense that is still proper JSON. None of it may stop the game or give someone an impossible raft.
func rubbish() -> void:
	wipe()
	await reopen()
	odd_raft()
	player.pockets.add_all({&"timber": 12, &"rope": 3})
	player.hands.give(&"spear")
	world.drift.drop_bag(Vector3(20, 0, 15), {&"plastic": 9, &"tools": ["spear"]})
	await seconds(1.0)
	world.saves.save_now()
	var good := FileAccess.get_file_as_string(F + "raft_1.json")
	var junk: Array = [null, true, -1, 1e300, 7.5, "", "floor", "x".repeat(300), [], [[[]]], {}, {"kind": 5}, [null, 3, "a"], {"deck": {}}, -99999999]
	var usable := 0
	var bad: Array[String] = []
	for i in 400:
		var d: Variant = JSON.parse_string(good)
		for k in 1 + i % 4:
			d = spoil(d, junk)
		write("spoilt.json", JSON.stringify(d).to_utf8_buffer())
		var got := Saves.read(F + "spoilt.json")
		if got.is_empty():
			continue
		usable += 1
		var wrong := impossible(got)
		if wrong != "":
			bad.append(wrong)
		if i % 25 == 0: # and now and then really play it
			DirAccess.copy_absolute(F + "spoilt.json", F + "raft_1.json")
			await reopen()
			await seconds(0.5)
			if not (player.ship == ship and player.is_on_floor() and ship.deck.floors.size() >= 4 and player.needs.health > 0.0):
				bad.append("could not play number %d" % i)
	check("400 spoilt files, and nothing impossible gets in", bad.is_empty() and usable > 100, "%d could still be used %s" % [usable, bad.slice(0, 5)])
	var wild := {"version": 99, "number": 5, "later": {"a": 1}, "deck": [
		{"x": 1, "y": 0, "kind": "floor", "bites": 50, "guard": 1, "thing": {"kind": "rocket", "turn": 1}},
		{"x": 1, "y": 0, "kind": "floor"}, {"x": 9, "y": 9, "kind": "floor"}, {"x": 500, "y": 0, "kind": "floor"},
		{"x": 0, "y": 0, "kind": "net", "bites": 2, "thing": {"kind": "still", "turn": -7, "holds": {"full": 900}}}],
		"bags": [{"loot": {"timber": 5}}, {"loot": {}}, 4], "people": [{"goods": {"timber": 5000, "gold": 3}, "tools": ["spear", "spear", "gun"], "holding": "gun", "health": -40, "water": "lots"}, {}, {}, {}, {}, {}]}
	wipe()
	write("raft_1.json", JSON.stringify(wild).to_utf8_buffer())
	await reopen(true)
	var still := ship.deck.floors[Vector2i(0, 0)].thing as Still
	check("numbers are brought back into range", ship.deck.floors.size() == 5 and ship.deck.floors[Vector2i(1, 0)].bites == FloorPiece.BITES - 1 and ship.deck.floors[Vector2i(0, 0)].bites == 0 and still and still.full == 3.0 and still.turn == 1,
		"%d pieces" % ship.deck.floors.size())
	check("and things this version doesn't know are left out", player.pockets.goods.get(&"timber", 0) == Pockets.MOST and player.hands.tools == [&"hook", &"spear"] and player.hands.holding == &"hook"
		and player.needs.health == Saves.LEAST_HEALTH and player.needs.water == 75.0 and world.drift.bags().size() == 1, "%s %s" % [player.pockets.goods, player.hands.tools])
	wipe()


## Swaps one thing somewhere in it for something that has no business being there.
func spoil(d: Variant, junk: Array) -> Variant:
	if randf() < 0.12 or not (d is Dictionary or d is Array) or d.is_empty():
		var j: Variant = junk.pick_random()
		return j.duplicate(true) if j is Dictionary or j is Array else j
	if d is Dictionary:
		var k: Variant = (d as Dictionary).keys().pick_random()
		if randf() < 0.1:
			(d as Dictionary).erase(k)
		else:
			d[k] = spoil(d[k], junk)
	else:
		var i := randi() % (d as Array).size()
		d[i] = spoil(d[i], junk)
	return d


func impossible(d: Dictionary) -> String:
	for p: Dictionary in d.deck:
		var cell := Vector2i(p.x, p.y)
		if not Deck.in_reach(cell) or p.bites < 0 or p.bites >= FloorPiece.BITES or p.kind not in ["floor", "net"]:
			return "piece %s" % p
	for who: Dictionary in d.people:
		if who.health < 1.0 or who.health > 100.0 or who.water < 0.0 or who.water > 100.0 or not who.tools.has("hook"):
			return "person %s" % who
		for kind: Variant in who.goods:
			if who.goods[kind] < 0 or who.goods[kind] > Pockets.MOST:
				return "goods %s" % who.goods
	for bag: Dictionary in d.bags:
		if not is_finite(bag.x) or absf(bag.x) > 500.0:
			return "bag %s" % bag
	return ""


func no_room_on_the_disk() -> void:
	wipe()
	await reopen()
	await seconds(1.0)
	world.saves.save_now()
	DirAccess.make_dir_absolute(F + Saves.FRESH) # a folder in the way is as good as a full disk
	await seconds(1.0)
	await press_key(KEY_ESCAPE) # the menu saves as it opens, and that is the first one to go wrong
	check("the menu says so when it can't save", world.menu.visible and world.menu.help.text.contains("can't be saved"), world.menu.help.text.replace("\n", " / "))
	await press_key(KEY_ESCAPE)
	check("so does the game", world.hud.message.text.contains("can't be saved"), world.hud.message.text)
	check("and the last good one is left alone", number_in("raft_1.json") == 1)
	DirAccess.remove_absolute(F + Saves.FRESH)
	await seconds(1.0)
	check("works again when there is room", world.saves.save_now() and number_in("raft_1.json") == 2 and world.saves.problem == "")


func click_on(line: Control) -> void:
	await point_at(line)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = middle_of(line)
		e.global_position = e.position
		Input.parse_input_event(e)
		await frames(3)


func point_at(line: Control) -> void:
	var m := InputEventMouseMotion.new()
	m.position = middle_of(line)
	m.global_position = m.position
	Input.parse_input_event(m)
	await frames(3)


func middle_of(line: Control) -> Vector2:
	return get_viewport().get_screen_transform() * line.get_global_rect().get_center()


## With real presses.
func start_again(who: String) -> void:
	wipe()
	await reopen()
	odd_raft()
	player.pockets.add(&"timber", 9)
	await seconds(2.5)
	var pieces := ship.deck.floors.size()
	var old := world
	var go := func(down: bool) -> void:
		match who:
			"keyboard": await press_key(KEY_DOWN if down else KEY_UP)
			"controller": await press(JOY_BUTTON_DPAD_DOWN if down else JOY_BUTTON_DPAD_UP)
			"mouse": await point_at(old.menu.quit if down else old.menu.again)
	var hit := func() -> void:
		match who:
			"keyboard": await press_key(KEY_ENTER)
			"controller": await press(JOY_BUTTON_A)
			"mouse": await click_on(old.menu.again)
	if who == "controller":
		await press(JOY_BUTTON_START)
	else:
		await press_key(KEY_ESCAPE)
	var lines := 0
	while who != "mouse" and picked() != "Again" and lines < 12:
		await go.call(true)
		lines += 1
	await hit.call()
	check("%s: the first press only asks" % who, world == old and world.menu.visible and world.menu.again.text.contains("Press again"), world.menu.again.text)
	await go.call(true)
	await go.call(false)
	check("%s: moving away puts it back" % who, world.menu.again.text == "Start again" and (who == "mouse" or picked() == "Again"), world.menu.again.text)
	await hit.call()
	check("%s: so it asks again" % who, is_instance_valid(old) and get_tree().current_scene == old and old.menu.again.text.contains("Press again"))
	await hit.call()
	check("%s: a double click is not an answer" % who, is_instance_valid(old) and get_tree().current_scene == old and old.menu.again.text.contains("Press again"))
	for i in 60:
		await get_tree().process_frame
	await hit.call()
	for i in 60:
		await get_tree().process_frame
		if get_tree().current_scene is World and get_tree().current_scene != old:
			break
	world = get_tree().current_scene
	player = world.player
	ship = world.ship
	controls = player.controls
	check("%s: the second press gives you a new raft" % who, world != old and not get_tree().paused and ship.deck.floors.size() == 4 and player.pockets.is_empty() and not world.menu.visible, "%d pieces" % ship.deck.floors.size())
	var high := 0.0
	for i in 30:
		await get_tree().physics_frame
		high = maxf(high, on_deck().y)
	check("%s: and the press doesn't make you jump" % who, high < 0.1 and player.is_on_floor(), "%.2f m" % high)
	var kept := Saves.read(F + Saves.BEFORE)
	check("%s: the old raft is put aside, not thrown away" % who, not kept.is_empty() and (kept.deck as Array).size() == pieces and files() == ["before.json"], str(files()))
	await seconds(1.0)
	world.saves.save_now()
	await reopen()
	check("%s: the new raft saves as usual" % who, ship.deck.floors.size() == 4 and world.saves.times >= 1, "number %d" % world.saves.times)


## Starts a second copy of the game that builds something and quits with the menu, then opens what it left behind.
func quitting() -> void:
	wipe()
	OS.set_environment("SAVE_TEST", "quit")
	var out := []
	var code := OS.execute(OS.get_executable_path(), ["--headless"] + this_game() + ["--fixed-fps", "60", "--script", "res://workshop/tests/run.gd", "--", "save"], out, true)
	OS.set_environment("SAVE_TEST", "")
	await reopen()
	check("quitting from the menu keeps everything", code == 0 and ship.deck.floors.size() == 5 and player.pockets.goods.get(&"rope", 0) == 6 and not str(out).contains("SCRIPT ERROR"),
		"exit code %d, %d pieces, %d rope" % [code, ship.deck.floors.size(), player.pockets.goods.get(&"rope", 0)])


## What to start a second time: this folder, or the exported game if MAIN_PACK says that is what is being tested.
func this_game() -> Array:
	var pack := OS.get_environment("MAIN_PACK")
	return ["--main-pack", pack] if pack != "" else ["--path", ProjectSettings.globalize_path("res://")]


## The game as people start it, with no test in sight: it has to save and carry on by itself.
func a_plain_start() -> void:
	wipe()
	var out := []
	var plain := ["--headless"] + this_game() + ["--fixed-fps", "60", "--quit-after", "3800"]
	OS.execute(OS.get_executable_path(), plain, out, true)
	var first := number_in("raft_1.json")
	OS.execute(OS.get_executable_path(), plain, out, true)
	var d := Saves.read(F + "raft_1.json")
	check("a plain start saves by itself, and the next one carries on from there", first == 1 and not d.is_empty() and d.number == 2 and d.played > 115.0 and not str(out).contains("SCRIPT ERROR"), "%s seconds played" % d.get("played"))


## Nobody should feel it happen.
func how_long_it_takes() -> void:
	wipe()
	await reopen()
	for x in range(-10, 10):
		for y in range(-10, 10):
			if not ship.deck.floors.has(Vector2i(x, y)):
				ship.deck.add_floor(&"floor", Vector2i(x, y))
	await seconds(1.0)
	var worst := 0.0
	for i in 4:
		player.pockets.add(&"timber", 1)
		var t := Time.get_ticks_usec()
		world.saves.save_now()
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
	print("        %d pieces: %.1f ms to save, %d bytes" % [ship.deck.floors.size(), worst, FileAccess.get_file_as_bytes(F + "raft_1.json").size()])
	check("the biggest raft still saves", number_in("raft_1.json") == 4)


func quit_with_the_menu() -> void:
	Saves.in_tests_too = true
	await reopen()
	ship.deck.add_floor(&"floor", Vector2i(1, 0))
	player.pockets.add(&"rope", 6)
	await seconds(0.3)
	await press_key(KEY_ESCAPE)
	await press_key(KEY_UP) # up from the top goes to the bottom
	if picked() != "Quit":
		get_tree().quit(3)
		return
	key(KEY_ENTER, true)
	await seconds(5.0)
	get_tree().quit(4) # it should never get this far
