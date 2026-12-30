extends SceneTree
## Takes pictures of the game with two players.
## Run:  godot --path game --fixed-fps 60 --script res://workshop/shoot_split.gd -- <folder> <width> <height> <word> [word ...]
## side  low    how the screen is shared, for the pictures that come after it          one   the second player leaves
## hour=21.5    the time of day                                                       goods=20  fills both pairs of pockets
## graphics=2   how good it looks, for all of them. 3 is what everyone gets, 2 is quicker to draw
## raft  under  menu  menu2  build  craft  land  down  far  offer  unplugged  words  feel  news  bag  meet  bagone  haul bed    each of these is a picture
## board  taken  talk  chart  card  waits  paid  folk     and these are in the town, with a job

const NAMES := ["raft", "under", "menu", "menu2", "build", "craft", "land", "down", "far", "offer", "unplugged", "words", "alone", "feel", "news", "bag", "meet", "bagone", "haul", "bed", "board", "taken", "talk", "chart", "card", "waits", "paid", "folk"]

var _folder := ""
var _way := "side"
var world: Node
var one: Node
var two: Node


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_folder = a[0]
	root.size = Vector2i(int(a[1]), int(a[2]))
	_run.call_deferred(a.slice(3))


func _run(words: PackedStringArray) -> void:
	var settings := root.get_node("Settings")
	settings.set("graphics", 3)
	for w in words:
		if w.begins_with("graphics="):
			settings.set("graphics", int(w.trim_prefix("graphics=")))
	settings.call("apply")
	(load("res://scripts/warm_up.gd") as GDScript).get("_kept")["not now"] = null
	_draw(false)
	change_scene_to_file("res://scenes/world.tscn")
	await process_frame
	await process_frame
	world = current_scene
	one = world.get("player")
	for n: String in ["still", "locker"]:
		(world.get("ship").get("deck") as Object).call("add_thing", StringName(n), Vector2i(0 if n == "still" else -1, -1), 0)
	await _wait(0.5)
	for w in words:
		if w in ["side", "low"]:
			_way = w
			settings.set("split", int(w == "low"))
			settings.call("apply")
			await _sit_down()
		elif w == "one":
			world.call("go_out")
			two = null
			await _wait(0.3)
		elif w.begins_with("hour="):
			root.get_node("Weather").call("pose", "hour", w.trim_prefix("hour="))
		elif w.begins_with("goods="):
			for who: Node in [one, two]:
				var all := {}
				for kind: StringName in load("res://scripts/catalogue.gd").GOODS:
					all[kind] = int(w.trim_prefix("goods="))
				(who.get("pockets") as Node).call("add_all", all, true)
		elif w in NAMES:
			await call("_" + w)
			await _keep(w)
			if w == "unplugged":
				Input.joy_connection_changed.emit(1, true)
			elif w == "offer":
				world.get_node("Screen/Seats").call("_show", 0)
			elif w == "down":
				(two.get("needs") as Node).call("recover")
				(two.get("mate") as Node).call("up_again")
	_draw(true)
	quit()


func _sit_down() -> void:
	if two == null:
		two = world.call("come_in", 2, 1) # a controller, number 1
		await _wait(0.3)


func _put(who: Node, at: Vector3, yaw: float, pitch := 0.0, aboard := true) -> void:
	var ship: Node3D = world.get("ship")
	var spot := ship.to_global(at + Vector3.UP * 0.05) if aboard else at
	who.call("go_home", Transform3D(Basis(Vector3.UP, deg_to_rad(yaw) + (ship.global_rotation.y if aboard else 0.0)), spot))
	who.set("pitch", deg_to_rad(pitch))


func _alone() -> void:
	_put(one, Vector3(-0.8, 0, 1.0), 30.0)
	await _wait(1.0)
	_put(one, Vector3(-0.8, 0, 1.0), 30.0)
	await _wait(0.4)


func _raft() -> void:
	_put(one, Vector3(-1.0, 0, 1.1), -25.0, -6.0)
	_put(two, Vector3(0.9, 0, -1.0), 150.0, -10.0)
	await _wait(1.2)


func _under() -> void:
	_put(one, Vector3(-9.0, -5.0, -14.0), -30.0, -8.0, false)
	_put(two, Vector3(0.9, 0, 1.0), 60.0, -12.0)
	await _wait(1.5)


func _land() -> void:
	_put(one, Vector3(-20.0, 3.0, -38.0), 40.0, 0.0, false)
	_put(two, Vector3(-18.5, 3.0, -39.0), 200.0, -5.0, false)
	await _wait(1.5)


func _menu() -> void:
	_raft()
	await _wait(1.2)
	(world.get("menu") as Node).call("open", -1, one)
	await _wait(0.1)


func _menu2() -> void:
	(world.get("menu") as Node).call("close")
	await _wait(0.2)
	(world.get("menu") as Node).call("open", 1, two)
	await _wait(0.1)


func _build() -> void:
	(world.get("menu") as Node).call("close")
	_put(one, Vector3(-0.9, 0, 0.9), 20.0, -30.0)
	_put(two, Vector3(0.9, 0, 0.9), -90.0, -35.0)
	await _wait(0.8)
	_put(one, Vector3(-0.9, 0, 0.9), 90.0, -35.0)
	_put(two, Vector3(0.9, 0, 0.9), -90.0, -35.0)
	await _wait(0.5)
	for who: Node in [one, two]:
		(who.get("builder") as Node).call("start", &"floor")
	await _wait(0.5)


func _craft() -> void:
	for who: Node in [one, two]:
		(who.get("builder") as Node).call("leave")
	await _wait(0.4)
	(one.get("hud") as Node).get_node("CraftList").call("show_list")
	(two.get("hud") as Node).get_node("CraftList").call("show_list")
	await _wait(0.6)


func _down() -> void:
	_put(one, Vector3(-1.2, 0, 1.25), -52.0, -30.0)
	_put(two, Vector3(0.7, 0, 0.9), 40.0, 0.0)
	await _wait(0.6)
	two.get("needs").call("harm", 500.0, &"cut")
	await _wait(1.5)


func _offer() -> void:
	var seats := world.get_node("Screen/Seats")
	seats.call("_offer", 1)
	await _wait(0.2)


func _unplugged() -> void:
	Input.joy_connection_changed.emit(1, false)
	await _wait(0.2)


func _words() -> void:
	for who: Node in [one, two]:
		who.call("say", "You passed out and came to on the raft\nWhat you carried is in a bag 12 m away. The gold marker shows where", 9.0)
	await _wait(0.3)


## They look at each other, across the raft.
func _meet() -> void:
	_put(one, Vector3(-1.15, 0, 1.15), -90.0, -8.0)
	_put(two, Vector3(1.15, 0, 1.15), 90.0, -8.0)
	await _wait(1.0)


## One lies in a bunk and waits, and the other looks on.
func _bed() -> void:
	_put(two, Vector3(0.7, 0.1, 0.9), 0.0)
	var bunk: Node3D = (world.get("ship").get("deck") as Object).call("add_thing", &"bunk", Vector2i(-1, 0), 0)
	world.call("_lie_and_wait", bunk, two)
	_put(one, Vector3(0.95, 0.05, 1.2), 72.0, -30.0)
	await _wait(1.6)


## One has the bag open, and the other looks on.
func _bagone() -> void:
	(one.get("pockets") as Node).call("add_all", {&"timber": 14, &"plastic": 9, &"rope": 22, &"scrap": 5, &"cloth": 4}, true)
	await _meet()
	(one.get("hud") as Node).get_node("BagScreen").call("open_at", &"bag")
	await _wait(0.7)


## One is in the water and looks up at the other, who can pull them aboard.
func _haul() -> void:
	(one.get("hud") as Node).get_node("BagScreen").call("close")
	_put(one, Vector3(-0.8, 0, 1.25), 180.0, -34.0)
	_put(two, Vector3(-0.8, -1.4, 2.8), 0.0, 30.0)
	await _wait(1.2)
	_put(one, Vector3(-0.8, 0, 1.25), 180.0, -34.0)
	two.set("pitch", 0.5)
	await _wait(0.4)


func _news() -> void:
	for who: Node in [one, two]:
		for kind: StringName in [&"timber", &"plastic", &"rope"]:
			(who.get("pockets") as Node).call("add", kind, 3)
	await _wait(0.4)


func _bag() -> void:
	for who: Node in [one, two]:
		(who.get("hud") as Node).get_node("BagScreen").call("open_at", &"bag")
	await _wait(0.6)


func _feel() -> void:
	root.get_node("Settings").set("rumble", 0) # so that both of them see it
	for who: Node in [one, two]:
		(load("res://scripts/feel.gd") as GDScript).call("play", who, &"bite", 1.0)
	await _wait(0.06)


func _far() -> void:
	_put(one, Vector3(-1.0, 0, 1.1), -25.0, -6.0)
	_put(two, Vector3(18.0, -1.2, 14.0), 40.0, 5.0, false)
	await _wait(1.0)


# ---------------------------------------------------------------- in the town, with a job

func _jobs() -> Node:
	return get_first_node_in_group(&"jobs")


## The two side by side before the job board, once the town has come up.
func _to_the_board() -> void:
	for i in 3:
		var at: Transform3D = _jobs().call("spot", &"Board")
		for who: Node in [one, two]:
			who.call("go_home", Transform3D(at.basis, at * Vector3(-0.6 if who == one else 0.6, 0.1, -2.1)).rotated_local(Vector3.UP, PI))
			who.set("pitch", 0.0)
		await _wait(1.2 if i < 2 else 0.4)


func _put_away() -> void:
	for who: Node in [one, two]:
		(who.get("hud") as Node).get_node("BagScreen").call("close")
		(who.get("hud") as Node).get_node("LogBook").call("close")
	await _wait(0.4)


## They read two different notes.
func _board() -> void:
	await _put_away()
	await _to_the_board()
	var jobs := _jobs()
	(jobs.get("offers") as Array).assign([jobs.call("make", &"stakeout", &"rivals", 3), jobs.call("make", &"survey", &"wrong", 5), jobs.call("make", &"tow", &"lie", 8)])
	jobs.emit_signal("board_changed")
	for who: Node in [one, two]:
		get_first_node_in_group(&"job_board").call("use", who)
	await _wait(0.9)
	((two.get("hud") as Node).get_node("BagScreen").call("page") as Object).set("at", 2)
	await _wait(0.8)


## One reads the note they are on, and the other sees what to do.
func _taken() -> void:
	await _put_away()
	await _to_the_board()
	_jobs().call("take", 1, one)
	await _wait(1.0)
	get_first_node_in_group(&"job_board").call("use", one)
	await _wait(1.2)


## Each of them talks to somebody.
func _talk() -> void:
	await _put_away()
	var folk := get_first_node_in_group(&"residents")
	for i in 2:
		for pair: Array in [[one, &"nan"], [two, &"pip"]]:
			var them: Node3D = folk.call("resident", pair[1])
			var ahead := (-them.global_basis.z).rotated(Vector3.UP, deg_to_rad(80.0) if pair[1] == &"pip" else 0.0)
			(pair[0] as Node).call("go_home", Transform3D(Basis.looking_at(-ahead), them.global_position + ahead * 1.7 + Vector3.UP * 0.05))
		await _wait(1.5)
	folk.call("talk", folk.call("resident", &"nan"), one)
	folk.call("talk", folk.call("resident", &"pip"), two)
	await _wait(0.8)
	for i in 8: # one hears it out, and the other still listens
		var page := (two.get("hud") as Node).get_node("BagScreen").get("guest") as Object
		if page and not (page.get("_after") as Array).is_empty():
			page.call("press", &"main")
		await _wait(0.3)


func _chart() -> void:
	await _put_away()
	await _to_the_board()
	if _jobs().get("current") == null:
		_jobs().call("take", 0, one)
	for who: Node in [one, two]:
		var book: Node = (who.get("hud") as Node).get_node("LogBook")
		book.call("show_book")
		for i in (book.get("_tabs") as Array).size():
			if book.get("_tabs")[i].title == "Chart":
				book.call("_turn_to", i, 0)
	await _wait(1.8)


## The longest thing that anybody writes on a card, and one with a drawing or a line struck out.
func _card() -> void:
	await _put_away()
	await _to_the_board()
	var card := load("res://scripts/paper_card.gd") as GDScript
	var longest := {}
	for story: Dictionary in ((load("res://scripts/twist_lie.gd") as GDScript).get_script_constant_map()["STORIES"] as Dictionary).values():
		if str(story.get("says", "")).length() > str(longest.get("says", "")).length():
			longest = story
	card.call("show_to", one, {"title": longest.get("title", ""), "says": str(longest.get("says", "")).replace("%s", "Nan Odell"), "hand": &"plain"}, 30.0)
	card.call("show_to", two, {"title": "That's only half", "says": "There's a tag on the buoy: \"And the crabs.\" That's the other half of the order, and it weighs as much as you do.", "hand": &"tug"}, 30.0)
	await _wait(1.2)


## Somebody waits to hear about it, with a mark over their head, and the two come from different sides.
func _waits() -> void:
	await _put_away()
	for who: Node in [one, two]:
		((who.get("hud") as Node).get_node("PaperCard") as Object).set("left", 0.0)
	var jobs := _jobs()
	if jobs.get("current"):
		jobs.call("give_up")
	var note: Dictionary = jobs.call("make", &"repair", &"", 7)
	jobs.call("_put_on", note)
	var job := jobs.get("current") as Node
	job.call("has_got")
	job.call("step_to", &"back")
	var them: Node3D = get_first_node_in_group(&"residents").call("resident", StringName(str(note.from)))
	for i in 2:
		for pair: Array in [[one, 4.5, 0.0], [two, 3.4, 35.0]]:
			var ahead := (-them.global_basis.z).rotated(Vector3.UP, deg_to_rad(pair[2]))
			(pair[0] as Node).call("go_home", Transform3D(Basis.looking_at(-ahead), them.global_position + ahead * float(pair[1]) + Vector3.UP * 0.05))
		await _wait(1.2)


func _paid() -> void:
	await _put_away()
	await _to_the_board()
	var jobs := _jobs()
	if jobs.get("current") == null:
		jobs.call("take", 0, one)
	await _wait(0.5)
	jobs.call("finish", one)
	await _wait(1.6)


## People with their names, in the market.
func _folk() -> void:
	await _put_away()
	var folk := get_first_node_in_group(&"residents")
	for i in 3:
		for pair: Array in [[one, &"nola"], [two, &"tug"]]:
			var them: Node3D = folk.call("resident", pair[1])
			if them == null:
				them = folk.call("resident", &"nan")
			var ahead := -them.global_basis.z
			(pair[0] as Node).call("go_home", Transform3D(Basis.looking_at(-ahead), them.global_position + ahead * 2.2 + Vector3.UP * 0.05))
		await _wait(1.0)


func _keep(title: String) -> void:
	_draw(true)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("%s/%s_%s.png" % [_folder, title, _way])
	print("saved ", title, "_", _way, " ", image.get_size())
	_draw(false)


## Vulkan can't skip a picture, so there it waits no longer than it has to.
func _wait(seconds: float) -> void:
	await create_timer(minf(seconds, 0.5) if RenderingServer.get_current_rendering_driver_name() == "vulkan" else seconds).timeout


func _draw(yes: bool) -> void:
	if RenderingServer.get_current_rendering_driver_name() != "vulkan":
		RenderingServer.render_loop_enabled = yes
