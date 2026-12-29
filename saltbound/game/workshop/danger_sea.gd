extends SceneTree
## Pictures of the animals at work, seen with the player's own eyes: the sign, the strike and the bite.
## Run:  godot --path game --fixed-fps 60 --script res://workshop/danger_sea.gd -- <folder> <width> <height> [name ...]
## Names: tiger bull hammer white eel trigger stone ray

var _folder := ""
var _who: Player
var _all: Dangers
var _at := Vector3.ZERO
var _look: Callable = Callable()


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_folder = a[0]
	root.size = Vector2i(int(a[1]), int(a[2]))
	_run.call_deferred(a.slice(3))


func _run(names: PackedStringArray) -> void:
	var settings := root.get_node("Settings")
	settings.set("graphics", 3)
	settings.call("apply")
	(load("res://scripts/warm_up.gd") as GDScript).get("_kept")["not now"] = null
	_draw(false)
	change_scene_to_file("res://scenes/world.tscn")
	await process_frame
	await process_frame
	var world := current_scene as World
	_who = world.player
	_all = Dangers.of(world)
	_who.needs.process_mode = Node.PROCESS_MODE_DISABLED
	world.shark.process_mode = Node.PROCESS_MODE_DISABLED
	world.shark.hide()
	physics_frame.connect(_keep)
	for n in names:
		_look = Callable()
		_all.set("_claims", {})
		match n:
			"tiger": await _hunter("TigerShark", n)
			"bull": await _hunter("BullShark", n)
			"hammer": await _hunter("Hammerhead", n)
			"white": await _whitetip(world)
			"eel": await _eel()
			"trigger": await _trigger()
			"stone": await _stone()
			"ray": await _ray()
	quit()


func _one(title: String) -> Node3D:
	return _all.find_child(title + "*", false, false) as Node3D


func _keep() -> void:
	_who.needs.health = 100.0
	if _at != Vector3.ZERO:
		_who.global_position = _at
		_who.velocity = Vector3.ZERO
	if _look.is_valid():
		var d: Vector3 = _look.call() - _who.camera.global_position
		_who.yaw = atan2(-d.x, -d.z)
		_who.pitch = atan2(d.y, Vector2(d.x, d.z).length())


func _stand(at: Vector3, look: Callable) -> void:
	_at = Vector3.ZERO
	_who.go_home(Transform3D(Basis.IDENTITY, at))
	_at = at
	_look = look
	await _until(func() -> bool: return false, 0.8)


func _until(done: Callable, longest: float) -> bool:
	for i in int(longest * 60.0):
		if done.call():
			return true
		await physics_frame
	return done.call()


func _take(title: String) -> void:
	paused = true
	_draw(true)
	for i in 3:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(title) + ".png")
	print("saved ", title)
	_draw(false)
	paused = false


func _draw(yes: bool) -> void:
	RenderingServer.render_loop_enabled = yes


## Off the edge of the reef garden, with the sand below.
func _hunter(title: String, short: String) -> void:
	var s := _one(title) as Predator
	var eyes := func() -> Vector3: return s.global_position + s.global_basis.z * -0.6
	await _stand(Vector3(75 - 25, -6.5, 75 + 12), eyes)
	s.come(_who, 16.0)
	s.bold = 0.6
	_look = func() -> Vector3: return s.global_position
	await _until(func() -> bool: return s.global_position.distance_to(_at) < 8.5 and absf(s.global_basis.z.dot((_at - s.global_position).normalized())) < 0.75, 14.0)
	await _take(short + "_1")
	s.set("state", Predator.State.STRIKE)
	s.set("_until", 5.0)
	if s is BullShark:
		(s as BullShark).bumps = 1
	if s is TigerShark:
		_look = Callable() # don't stare it down
	await _until(func() -> bool:
		if s is TigerShark:
			(s as TigerShark).watched_for = 0.0
			_look = eyes
		return (s.global_transform * s.mouth).distance_to(_who.camera.global_position) < 1.9, 6.0)
	await _take(short + "_2")
	await _until(func() -> bool:
		if s is TigerShark:
			(s as TigerShark).watched_for = 0.0
		return s.state == Predator.State.HOLD, 3.0)
	await _until(func() -> bool: return false, 0.22)
	await _take(short + "_3")
	s.leave(999.0)


func _whitetip(world: World) -> void:
	var s := world.shark
	s.process_mode = Node.PROCESS_MODE_INHERIT
	var ship := world.ship
	var eyes := func() -> Vector3: return s.global_position + s.global_basis.z * -0.5
	await _stand(ship.to_global(Vector3(7, -2.6, 6)), eyes)
	s.clock = 400.0
	_all.trust = 0.0
	s.call("_arrive")
	await _until(func() -> bool: return s.state == Shark.State.CIRCLE and s.global_position.distance_to(_at) < 9.5 and absf(s.global_basis.z.dot((_at - s.global_position).normalized())) < 0.5, 40.0)
	await _take("white_1")
	await _until(func() -> bool: return s.state == Shark.State.STRIKE and (s.global_transform * Shark.MOUTH).distance_to(_who.camera.global_position) < 2.9, 60.0)
	await _take("white_2")
	s.leave(999.0)


func _eel() -> void:
	var e := _one("Moray") as Moray
	var out := -e.global_basis.z
	var look := func() -> Vector3: return e.to_global(e.get("_head"))
	await _stand(e.global_position + out * 2.7 - Vector3.UP * 1.3, look)
	await _take("eel_1")
	_at = e.global_position + out * 1.75 - Vector3.UP * 1.3
	await _until(func() -> bool: return false, 0.7)
	await _take("eel_2")
	_at = e.global_position + out * 0.85 - Vector3.UP * 1.3
	await _until(func() -> bool: return e.state == Moray.State.HOLD, 3.0)
	await _until(func() -> bool: return false, 0.2)
	await _take("eel_3")


func _trigger() -> void:
	var t := _one("Triggerfish") as Triggerfish
	var look := func() -> Vector3: return (t.get_node("Fish") as Node3D).global_position
	await _stand(t.global_position + Vector3(1.6, 0.9, 1.6), look)
	await _until(func() -> bool: return false, 0.9)
	await _take("trigger_1")
	await _until(func() -> bool: return t.state == Triggerfish.State.CHARGE and look.call().distance_to(_who.camera.global_position) < 1.0, 6.0)
	await _take("trigger_2")


func _stone() -> void:
	var s := _one("StonefishStoneSpot2")
	await _stand(s.global_position + Vector3(0.9, -0.4, 0.9), func() -> Vector3: return s.global_position)
	await _take("stone_1")


func _ray() -> void:
	var r := _one("StingrayRaySpot1") as Stingray
	var look := func() -> Vector3: return r.global_position
	await _stand(r.global_position + Vector3(1.3, 0.2, 1.3), look)
	r.set("state", Stingray.State.HIDDEN)
	await _take("ray_1")
	_at = Vector3.ZERO
	r.startle()
	_at = r.global_position + Vector3(1.3, 0.2, 1.3)
	await _until(func() -> bool: return false, 1.5)
	await _take("ray_2")
