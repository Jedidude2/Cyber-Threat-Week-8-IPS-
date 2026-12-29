extends Node
## Sets up what look_fishing.gd takes pictures of. It is a script of its own because it can only be read once the game is there.

var world: Node
var player: Player
var rod: RodTool
var folder := ""


func run(to: String, what: PackedStringArray) -> void:
	folder = to
	var tree := get_tree()
	Settings.graphics = 3
	Settings.apply()
	(load("res://scripts/warm_up.gd") as GDScript).get("_kept")["not now"] = null
	tree.change_scene_to_file("res://scenes/world.tscn")
	await tree.process_frame
	await tree.process_frame
	seed(5)
	world = tree.current_scene
	player = world.get("player")
	player.hands.give(&"rod")
	rod = player.hands.tool_named(&"rod") as RodTool
	player.needs.process_mode = Node.PROCESS_MODE_DISABLED
	(world.get("shark") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	await wait(2.5)
	for w in what:
		if w.contains("="):
			Weather.pose(w.get_slice("=", 0), w.get_slice("=", 1))
			continue
		if w in ["fight", "hot", "run", "jump", "under", "wait", "beside"]:
			await out_there(w)
		else:
			await call(w)
		await picture(w)
	tree.quit()


## Nothing is drawn while it waits, or a second would take a minute without a graphics card.
func wait(seconds: float) -> void:
	_draw(false)
	await get_tree().create_timer(seconds).timeout


func _draw(yes: bool) -> void:
	if RenderingServer.get_current_rendering_driver_name() != "vulkan":
		RenderingServer.render_loop_enabled = yes


func picture(title: String) -> void:
	_draw(true)
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [folder, title])
	print("saved ", title)
	_draw(false)


func stand(at := Vector3(0.9, 0.3, 0.9), yaw := -1.224, pitch := -0.10) -> void:
	if player.carrying:
		player.hand_over().queue_free()
	rod.put_away()
	player.go_home(Transform3D(Basis(Vector3.UP, yaw), at))
	player.pitch = pitch
	await wait(0.7)


func rest() -> void:
	await stand()


func swing() -> void:
	await stand()
	rod.state = RodTool.State.SWINGING
	rod._held_for = 0.8
	rod.power = 0.8
	rod.process_mode = Node.PROCESS_MODE_DISABLED
	await wait(0.4)
	rod.process_mode = Node.PROCESS_MODE_INHERIT


func out_there(what: String) -> void:
	await stand()
	player.pockets.add(&"raw_fish", 3, true)
	rod.power = 0.62
	rod._cast()
	await wait(2.6)
	if what == "wait":
		return
	rod.coming = {"fight": &"trevally", "hot": &"trevally", "run": &"trevally", "jump": &"mahi_mahi", "beside": &"trevally"}.get(what, &"trevally")
	rod._kilos = 18.0
	if what == "under":
		rod._take()
		await wait(0.35)
		return
	rod._hook_it()
	var f := rod.fight
	if what == "jump":
		for i in 600:
			await get_tree().process_frame
			f._slack = 0.0
			f._shaken = 0.0
			if f.act != &"jump":
				f._begin(&"jump")
			f._left = maxf(f._left, f._long * 0.45)
			player.pitch = -0.05
			if f.high > 1.3 and i > 60:
				return
		return
	if what == "beside":
		f.spirit = 0.0
		rod._at = player.global_position + player.global_basis * Vector3(0, 0, 0) + Vector3(sin(1.224), 0, -cos(1.224)) * 1.7
		await wait(0.6)
		player.pitch = -0.9
		await wait(0.3)
		return
	f._begin(&"circle" if what != "run" else &"run")
	f._side = 1.0
	player.yaw += 0.35
	for i in 70:
		f._left = 1.0
		f._strain = 0.0
		f.tight = {"fight": 0.55, "hot": 0.98, "run": 0.80}[what]
		f.swims = 0.9
		f.spirit = 0.7
		await get_tree().process_frame


func arms(kind: StringName, kilos: float) -> BigFish:
	await stand(Vector3(0.0, 0.3, 0.9), -0.6, -0.12)
	return BigFish.hand_to(player, {"kind": kind, "kilos": kilos, "by": 0})


func big() -> void:
	await arms(&"trevally", 18.0)
	await wait(0.8)


func small() -> void:
	await arms(&"clownfish", 0.05)
	await wait(0.8)


func dead() -> void:
	(await arms(&"coral_trout", 5.0)).air = 0.1
	await wait(2.5)


func tub() -> void:
	await stand(Vector3(0.0, 0.3, 0.9), -0.6, -0.55)
	var t := Loose.of(player).drop(&"fish_bucket", player.global_transform) as FishBucket
	t.put_fish({"kind": &"blue_tang", "kilos": 0.35, "by": 0})
	player.take_up(t)
	await wait(1.0)


func well() -> void:
	await stand(Vector3(-0.75, 0.3, 1.1), 0.0, -0.75)
	var deck := (world.get("ship") as Ship).deck
	var w := deck.floors[Vector2i(-1, -1)].thing as LiveWell
	if w == null:
		w = deck.add_thing(&"live_well", Vector2i(-1, -1), 0) as LiveWell
	w.fish.clear()
	w.put_fish({"kind": &"trevally", "kilos": 18.0, "by": 0})
	await wait(1.2)


func scoop() -> void:
	await well()
	var w := (world.get("ship") as Ship).deck.floors[Vector2i(-1, -1)].thing as LiveWell
	w.fish.clear()
	for kind: StringName in [&"clownfish", &"blue_tang", &"lionfish"]:
		w.put_fish({"kind": kind, "kilos": (Species.ALL[kind].kilos as Vector3).y, "by": 0})
	await wait(1.5)


func card() -> void:
	await arms(&"barracuda", 9.0)
	Crew.of(player).caught(&"barracuda", 9.0, player)
	await wait(1.0)


func book() -> void:
	await stand()
	for kind: StringName in [&"clownfish", &"trevally", &"blue_tang", &"mahi_mahi", &"lionfish"]:
		Crew.of(player).caught(kind, (Species.ALL[kind].kilos as Vector3).y, player)
	await wait(6.0)
	LogBook.of(player).at = 1
	LogBook.of(player).show_book()
	await wait(0.6)


func book2() -> void:
	LogBook.of(player)._turn_to(1, 1)
	await wait(0.6)


func shoal() -> void:
	LogBook.of(player).close()
	await stand()
	Shoals.of(player).gather(player.global_position + Vector3(sin(1.224), 0, -cos(1.224)) * 38.0, 200.0)
	await wait(14.0)
