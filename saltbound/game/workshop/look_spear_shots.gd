extends Node
## Takes pictures of spearfishing in the real world, with the real tools and fish. look_spear.gd starts it.
## The shots are the names of the functions below: drawn flying hit fight arms string gun_low gun_aim gun_load gun_out above below edge nosy

const OPEN := Vector3(75.0, -4.2, 104.0) ## beside the reef garden, looking at it

var folder := ""
var world: World
var player: Player
var hunt: Hunt


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var a := OS.get_cmdline_user_args()
	folder = a[0]
	get_tree().root.size = Vector2i(int(a[1]), int(a[2]))
	_run.call_deferred(a.slice(3))


func _run(shots: PackedStringArray) -> void:
	var settings := get_node("/root/Settings")
	settings.set("graphics", 3)
	settings.call("apply")
	(load("res://scripts/warm_up.gd") as GDScript).get("_kept")["not now"] = null
	_draw(false)
	get_tree().change_scene_to_file("res://scenes/world.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	world = get_tree().current_scene as World
	player = world.player
	hunt = Hunt.of(world)
	hunt.set_physics_process(false)
	world.shark.process_mode = Node.PROCESS_MODE_DISABLED
	get_node("/root/Weather").call("pose", "hour", "11")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for s in shots:
		for f: WildFish in get_tree().get_nodes_in_group(&"hunted"):
			f.end()
		player.hands.drop_everything()
		hold(false)
		aim(false)
		await wait(0.6)
		await call(s)
		await picture(s)
		hold(false)
		aim(false)
	_draw(true)
	get_tree().quit()


func _draw(yes: bool) -> void:
	RenderingServer.render_loop_enabled = yes


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func picture(title: String) -> void:
	_draw(true)
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [folder, title])
	print("saved ", title)
	_draw(false)


func hold(down: bool) -> void:
	press(MOUSE_BUTTON_LEFT, down)


func aim(down: bool) -> void:
	press(MOUSE_BUTTON_RIGHT, down)


func press(b: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)


func dive(at := OPEN, tool := &"spear", down := -0.04) -> void:
	player.go_home(Transform3D(Basis.IDENTITY, at))
	player.mode = Player.Mode.SWIM
	player.needs.air = 100.0
	player.hands.give(tool)
	await wait(0.9)
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.pitch = down
	player.yaw = 0.0
	await wait(0.1)


func put(kind: StringName, kilos: float, ahead: Vector3, facing := PI * 0.42, frozen := true) -> WildFish:
	var f := WildFish.make(kind, kilos)
	hunt.add_child(f)
	f.settle(player.camera.global_transform * ahead, facing)
	f.home = f.place().origin
	if frozen:
		f.set_physics_process(false)
	return f


func look(f: WildFish, along := 0.0) -> void:
	var d := f.place() * Vector3(0, 0, along * f.metres) - player.camera.global_position
	player.yaw = atan2(-d.x, -d.z)
	player.pitch = atan2(d.y, Vector2(d.x, d.z).length())


# ---------------------------------------------------------------- the shots

func drawn() -> void:
	await dive()
	put(&"coral_trout", 5.0, Vector3(0.35, -0.1, -2.6))
	hold(true)
	await wait(0.8)


func flying() -> void:
	await dive()
	put(&"trevally", 14.0, Vector3(1.6, 0.3, -4.6))
	hold(true)
	await wait(0.7)
	hold(false)
	await wait(0.18)


func hit() -> void:
	await dive()
	var f := put(&"coral_trout", 6.0, Vector3(0.1, -0.1, -2.5))
	hold(true)
	await wait(0.65)
	look(f)
	hold(false)
	await wait(0.10)
	f.set_physics_process(true)
	await wait(0.22)


func fight() -> void:
	await dive()
	var f := put(&"mahi_mahi", 12.0, Vector3(0.1, -0.1, -2.5))
	hold(true)
	await wait(0.65)
	look(f)
	hold(false)
	await wait(0.10)
	f.set_physics_process(true)
	await wait(1.4)
	hold(true)
	await wait(0.4)
	look(f)


func arms() -> void:
	await dive()
	var f := put(&"coral_trout", 5.0, Vector3(0.0, -0.05, -2.0))
	hold(true)
	await wait(0.65)
	look(f, -0.33)
	hold(false)
	await wait(0.10)
	f.set_physics_process(true)
	await wait(0.4)
	hold(true)
	for i in 300:
		await get_tree().physics_frame
		if player.hands.spear.in_arms:
			break
	hold(false)
	await wait(0.7)


func string() -> void:
	await dive()
	for one: Array in [[&"coral_trout", 4.0], [&"red_emperor", 5.0], [&"mahi_mahi", 8.0]]:
		FishString.of(player).hang(one[0], one[1])
	player.pitch = -0.75
	player.yaw = 0.7
	await wait(1.6)


func gun_low() -> void:
	await dive(OPEN, &"spear_gun")
	(player.hands.tool_named(&"spear_gun") as SpearGunTool).loaded = 1.0
	await wait(0.4)


func gun_aim() -> void:
	await dive(OPEN, &"spear_gun")
	put(&"barracuda", 12.0, Vector3(0.0, 0.0, -5.5))
	(player.hands.tool_named(&"spear_gun") as SpearGunTool).loaded = 1.0
	aim(true)
	await wait(0.9)


func gun_load() -> void:
	await dive(OPEN, &"spear_gun")
	(player.hands.tool_named(&"spear_gun") as SpearGunTool).loaded = 0.0
	hold(true)
	await wait(1.55)


func gun_out() -> void:
	await dive(OPEN, &"spear_gun")
	(player.hands.tool_named(&"spear_gun") as SpearGunTool).loaded = 1.0
	await wait(0.3)
	hold(true)
	await wait(0.1)
	hold(false)
	await wait(0.22)


## The same fish from over the water and from under it.
func above() -> void:
	player.go_home(world.home_spot())
	player.hands.give(&"spear")
	await wait(0.5)
	var at := player.global_position
	for i in 60: # walk out over the deck until there is only water below
		var next := at + Vector3(-0.1 * i, 0.0, 0.0)
		var under := PhysicsRayQueryParameters3D.create(next + Vector3.UP, next + Vector3.DOWN * 0.6, 1 | 2 | 16, [player.get_rid()])
		if player.get_world_3d().direct_space_state.intersect_ray(under).is_empty():
			player.global_position = next + Vector3(0.40, 0.02, 0.0)
			break
	await wait(0.4)
	var f := WildFish.make(&"mahi_mahi", 12.0)
	hunt.add_child(f)
	f.settle(player.global_position + Vector3(-2.6, -2.2, -0.5), 1.2)
	f.set_physics_process(false)
	await wait(0.2)
	look(f)
	aim(true)
	hold(true)
	await wait(0.7)


func below() -> void:
	await dive(OPEN)
	put(&"mahi_mahi", 12.0, Vector3(0.3, 0.7, -2.7))
	put(&"trevally", 20.0, Vector3(-1.9, 0.1, -4.4), 1.2)
	player.pitch = 0.12


func edge() -> void:
	await drawn()
	Feel.play(player, &"bite")
	await wait(0.1)


func nosy() -> void:
	await dive(Vector3(75.0, -9.0, 104.0))
	await wait(1.0)
	for i in 3:
		put([&"coral_trout", &"trevally", &"barracuda"][i], 0.0, Vector3(-2.0 + 2.0 * i, 0.3, -3.4 - 0.6 * i), 1.3 - 0.5 * i)
