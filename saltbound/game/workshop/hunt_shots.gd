extends Node
## The scenes for hunt_sea.gd, one after the other.

var _folder := ""
var _who: Player
var _world: World
var _jobs: Jobs
var _at := Vector3.ZERO ## where the player is kept, or zero for wherever they are
var _on_deck := false ## and whether that is measured from the raft
var _look: Callable = Callable()


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_folder = a[0]
	_run(a.slice(3) if OS.get_environment("FEW") != "1" else PackedStringArray(["baits"]) + a.slice(3)) # FEW=1: one picture of each thing


func _run(names: PackedStringArray) -> void:
	Settings.graphics = 3
	Settings.apply()
	(load("res://scripts/warm_up.gd") as GDScript).get("_kept")["not now"] = null # drawing one of everything takes minutes without a graphics card
	_draw(false)
	get_tree().change_scene_to_file("res://scenes/world.tscn")
	for i in 3:
		await get_tree().process_frame
	_world = get_tree().current_scene as World
	_who = _world.player
	_jobs = Jobs.of(_world)
	_who.needs.process_mode = Node.PROCESS_MODE_DISABLED
	_world.shark.process_mode = Node.PROCESS_MODE_DISABLED
	_world.shark.hide()
	get_tree().physics_frame.connect(_keep)
	for n in names:
		_look = Callable()
		_at = Vector3.ZERO
		match n:
			"rags", "lamplighter", "carpenter": await _beast(StringName(n))
			"signs": await _signs()
			"dock": await _dock()
			"berth": await _berth()
			"baits": await _baits()
	get_tree().quit()


func _keep() -> void:
	_who.needs.health = 100.0
	if _at != Vector3.ZERO:
		_who.global_position = _world.ship.to_global(_at) if _on_deck else _at
		_who.velocity = Vector3.ZERO
	if _look.is_valid():
		var d: Vector3 = _look.call() - _who.camera.global_position
		_who.yaw = atan2(-d.x, -d.z)
		_who.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.4, 1.4)


func _until(done: Callable, longest: float) -> bool:
	for i in int(longest * 60.0):
		if done.call():
			return true
		await get_tree().physics_frame
	return done.call()


func _wait(seconds: float) -> void:
	await _until(func() -> bool: return false, seconds)


func _take(title: String) -> void:
	get_tree().paused = true
	_draw(true)
	for i in 3:
		await RenderingServer.frame_post_draw
	get_window().get_texture().get_image().save_png(_folder.path_join(title) + ".png")
	print("saved ", title)
	_draw(false)
	get_tree().paused = false


func _draw(yes: bool) -> void:
	RenderingServer.render_loop_enabled = yes


func _in_the_water(at: Vector3) -> void:
	_at = Vector3.ZERO
	_who.go_home(Transform3D(Basis.IDENTITY, at))
	_who.mode = Player.Mode.SWIM
	_on_deck = false
	_at = at


func _aboard(at: Vector3) -> void:
	_at = Vector3.ZERO
	_who.go_home(Transform3D(Basis.IDENTITY, _world.ship.to_global(at + Vector3.UP * 0.05)))
	await _wait(0.6) # and from there on the raft carries them


func _note(kind: StringName, wanted: Callable) -> Job:
	if _jobs.current:
		_jobs.give_up()
	var d := {}
	for luck in 80:
		d = _jobs.make(kind, &"", luck)
		if wanted.call(d):
			break
	_jobs._put_on(d)
	return _jobs.current


## The angle between the way it swims and the way to the player. 0 is side on.
func _side_on(s: NamedBeast) -> float:
	return absf(s.global_basis.z.dot((_who.camera.global_position - s.global_position).normalized()))


func _beast(what: StringName) -> void:
	Weather.hour = {&"rags": 17.0, &"lamplighter": 18.6, &"carpenter": 16.0}[what]
	var short := {&"rags": "rags", &"lamplighter": "lamp", &"carpenter": "carp"}[what] as String
	var job := _note(&"hunt", func(d: Dictionary) -> bool: return d.beast == String(what))
	await _wait(0.6)
	job.set("part", &"draw")
	job.step = &"work"
	var spot: Vector3 = job.get("_spot")
	var ship := _world.ship
	ship.put_at(Vector2(spot.x - 5.5, spot.z), 0.0)
	_who.hands.give(&"spear")
	_who.hands.hold(&"spear")
	await _aboard(Vector3(2.1, 0.0, 0.0))
	await _wait(0.6)
	var bait: BeastBait = job.get("_bait")
	bait.let_go(Transform3D(Basis.IDENTITY, Vector3(spot.x + 2.0, 0.2, spot.z)), Vector3.ZERO)
	await _wait(3.0)
	job.set("_drawn", 99.0)
	await _until(func() -> bool: return is_instance_valid(job.get("beast")), 4.0)
	var s := job.get("beast") as NamedBeast
	if s == null:
		print("nothing came for ", what)
		return
	s.grit = 1000
	var body := func() -> Vector3: return s.global_position + Vector3.UP * 0.15 + _who.camera.global_basis.x * 0.9 # not right behind the spear
	_look = body
	var far := func() -> float: return s.global_position.distance_to(_who.camera.global_position)
	var lamp := what == &"lamplighter"
	var one := OS.get_environment("FEW") == "1"
	if not (one and lamp):
		await _until(func() -> bool: return s.doing in [&"round", &"take"] and s.global_position.y > s.call(&"_top") - 0.12 and far.call() < 8.0 and _side_on(s) < 0.45, 40.0)
		print("  from the raft, ", s.doing, " at ", far.call())
		await _take(short + "_raft_1")
	if one and not lamp:
		s.leave(0.0)
		_jobs.give_up()
		return
	if not OS.has_environment("FEW"):
		await _until(func() -> bool: return s.doing in [&"aim", &"take", &"rush", &"rise"] and s.since > 0.9, 30.0)
		print("  it is about to ", s.doing)
		await _take(short + "_raft_2")
	if not OS.has_environment("FEW"):
		await _until(func() -> bool: return s.doing in [&"dazed", &"take"] and s.since > 0.5 and far.call() < 7.0, 40.0)
		print("  now it does ", s.doing)
		await _take(short + "_raft_3")
	_in_the_water(Vector3(spot.x + 6.0, -1.6, spot.z + 2.0))
	s.begin(&"hang" if lamp else &"round", 9.0)
	await _until(func() -> bool: return far.call() > (2.4 if lamp else 4.0) and far.call() < (4.2 if lamp else 6.5) and _side_on(s) < 0.45, 40.0)
	print("  in the water, ", s.doing, " at ", far.call())
	await _take(short + "_wet_1")
	if OS.has_environment("FEW"):
		s.leave(0.0)
		_jobs.give_up()
		return
	await _until(func() -> bool: return far.call() < (4.0 if lamp else 6.0) and _side_on(s) > 0.8 and s.global_basis.z.dot(s.global_position - _who.camera.global_position) > 0.0, 40.0)
	print("  coming, ", s.doing, " at ", far.call())
	await _take(short + "_wet_2")
	s.grit = 1
	s.set("_since_hit", 9.0)
	s.hurt(_who)
	await _wait(3.0)
	_in_the_water(s.global_transform * (s.handle + Vector3(1.9, 0.2, 0.3)))
	_look = func() -> Vector3: return s.global_transform * s.handle
	await _wait(0.8)
	await _take(short + "_worn")
	s.leave(0.0)
	_jobs.give_up()


## What they leave behind, all nine.
func _signs() -> void:
	Weather.hour = 13.0
	for what: StringName in [&"rags", &"lamplighter", &"carpenter"]:
		var job := _note(&"hunt", func(d: Dictionary) -> bool: return d.beast == String(what))
		await _wait(0.6)
		for s: HuntSign in job.get("_signs"):
			_in_the_water(s.global_position + Vector3(1.5, 0.55 if s.global_position.y < -3.0 else -0.6, 0.7))
			_look = func() -> Vector3: return s.global_position
			await _wait(0.7)
			await _take("sign_%s_%d" % [what, s.number + 1])


## What goes into the water for them, and what is won.
func _baits() -> void:
	Weather.hour = 13.0
	await _aboard(Vector3(-0.4, 0.0, 0.0))
	var here := -1.1
	for what: StringName in [&"bait_tub", &"bait_plate", &"bait_ticker"]:
		Loose.of(_world).drop(what, _world.ship.global_transform * Transform3D(Basis.IDENTITY, Vector3(1.4, 0.3, here)), Vector3.ZERO, {})
		here += 1.0
	_look = func() -> Vector3: return _world.ship.to_global(Vector3(1.4, 0.3, -0.1))
	await _wait(1.5)
	await _take("baits")
	for what: StringName in [&"trophy_harpoon", &"trophy_jaw", &"trophy_tag"]:
		var t := Loose.of(_world).drop(what, _world.ship.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.6, 0.8, 0.0)), Vector3.ZERO, {}) as Carried
		await _wait(0.2)
		_who.take_up(t)
		await _wait(0.8)
		await _take(String(what))
		_who.put_down()
		await _wait(0.3)


func _hidden_at(which: StringName, look: Vector3) -> void:
	var at := _jobs.spot(which).origin
	_at = Vector3.ZERO
	_who.go_home(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.05))
	_on_deck = false
	_who.kept_down = true
	_look = func() -> Vector3: return look
	await _wait(0.8)


func _dock() -> void:
	Weather.hour = 22.4
	var job := _note(&"stakeout", func(_d: Dictionary) -> bool: return true)
	await _wait(0.5)
	var lockers: Array[Transform3D] = job.get("_lockers")
	var middle := lockers[1].origin + Vector3.UP * 0.6
	await _hidden_at(&"Hide_1", middle)
	job.step = &"work"
	await _wait(1.0)
	await _take("dock_1_empty")
	for what: StringName in [&"watch", &"drunk", &"cat"]:
		job.set("_plan", [{"at": float(job.get("clock")) + 0.2, "do": what}, {"at": 1e9, "do": &"cat"}] as Array[Dictionary])
		await _until(func() -> bool: return is_instance_valid(job.get("_busy")), 5.0)
		var w := job.get("_busy") as Node3D
		if w == null:
			print("no ", what)
			continue
		await _until(func() -> bool: return is_instance_valid(w) and w.global_position.distance_to(middle) < 3.0, 60.0)
		if is_instance_valid(w):
			_look = func() -> Vector3: return w.global_position + Vector3.UP * (0.3 if what == &"cat" else 1.0) if is_instance_valid(w) else middle
			await _wait(1.0)
			await _take("dock_2_%s" % what)
			w.queue_free()
			await _wait(0.2)
	_look = func() -> Vector3: return middle
	job.set("_plan", [{"at": float(job.get("clock")) + 0.2, "do": &"thief"}, {"at": 1e9, "do": &"cat"}] as Array[Dictionary])
	await _until(func() -> bool: return is_instance_valid(job.get("thief")), 5.0)
	var t := job.get("thief") as Thief
	var them := func() -> Vector3: return t.global_position + Vector3.UP * 1.0 if is_instance_valid(t) else middle
	await _until(func() -> bool: return t.global_position.distance_to(middle) < 9.0, 60.0)
	_look = them
	await _wait(0.3)
	await _take("dock_3_comes")
	await _until(func() -> bool: return t.doing == &"take", 80.0)
	await _wait(1.0)
	await _take("dock_4_at_it")
	_at = Vector3.ZERO
	_who.kept_down = false
	_who.go_home(Transform3D(Basis.IDENTITY, t.global_position + (_jobs.spot(&"Hide_1").origin - t.global_position).normalized() * 1.5 + Vector3.UP * 0.05))
	_look = func() -> Vector3: return t.global_position + Vector3.UP * 1.45 if is_instance_valid(t) else middle
	await _wait(0.1)
	t.use(_who)
	await _wait(1.6)
	await _take("dock_5_caught")
	_jobs.give_up()


## A raft at the visitors' berth, and somebody on it.
func _berth() -> void:
	Weather.hour = 23.0
	var place := TownPlace.of(_world)
	var at := _jobs.spot(&"Berth").origin
	_world.ship.put_at(Vector2(at.x, at.z) + Vector2(place.global_basis.z.x, place.global_basis.z.z) * 4.0, place.global_rotation.y)
	await _wait(0.5)
	var locker := _world.ship.deck.add_thing(&"locker", _world.ship.deck.clear_cell(), 0) as Locker
	locker.put(&"timber", 20)
	Mooring.of(_world).tie_up(0)
	await _wait(8.0)
	var thieves := NightThieves.of(_world)
	thieves.warned = true
	print("sent ", thieves.send())
	var t := thieves.thief
	if t == null:
		return
	await _until(func() -> bool: return t.on == _world.ship and t.doing == &"take", 120.0)
	_at = Vector3.ZERO
	var town := _jobs.spot(&"Watch_1").origin
	_who.go_home(Transform3D(Basis.IDENTITY, town + Vector3.UP * 0.05))
	_look = func() -> Vector3: return t.global_position + Vector3.UP * 0.9
	await _wait(0.5)
	await _take("berth_1")
