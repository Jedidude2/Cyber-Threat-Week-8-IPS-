extends "res://workshop/tests/test_kit.gd"
## Fish that swim by themselves: ten minutes in a tank and in a pond without leaving it, spinning or sliding, and all they can be told to do.

const STEP := 1.0 / 60.0

var luck := 1 ## another number and the fish decide otherwise

var _kinds: Array[StringName] = []


func _init() -> void:
	peaceful = true


func run() -> void:
	for kind in Species.ALL:
		if ResourceLoader.exists("res://scenes/catch/fish_%s.tscn" % kind):
			_kinds.append(kind)
	check("every fish on the list has been drawn", _kinds.size() == Species.ALL.size(), "%d of %d" % [_kinds.size(), Species.ALL.size()])
	await tank()
	await pond()
	await many()
	await told()
	await caught()


## Runs these fish by hand for some seconds, far faster than the game would, and watches them.
func watch(fish: Array[LiveFish], long: float, box: AABB, radius := 0.0) -> Dictionary:
	var out := 0.0
	var slide := 0.0
	var spin := 0.0
	var went := {}
	var turned := {}
	var last := {}
	for i in fish.size():
		var f := fish[i]
		f.set_process(false)
		f._dice.seed = luck * 100 + i # the same every time
		went[f] = 0.0
		turned[f] = 0.0
		last[f] = f.rotation.y
	var t := 0.0
	while t < long:
		t += STEP
		for f in fish:
			var was := f.position
			f._process(STEP)
			var move := f.position - was
			went[f] += move.length()
			# sideways, for its size, a second
			slide = maxf(slide, absf(move.dot(f.basis.x)) / STEP / f.metres)
			for end: float in [-0.5, 0.42]:
				var p := f.position + f.basis.z * f.metres * end
				if radius > 0.0:
					out = maxf(out, Vector2(p.x, p.z).length() - radius)
					out = maxf(out, maxf(p.y - box.end.y, box.position.y - p.y))
				else:
					out = maxf(out, maxf((box.position - p)[(box.position - p).max_axis_index()], (p - box.end)[(p - box.end).max_axis_index()]))
			# turning one way: add up how far it has gone round without turning back, and let it fade
			var d := wrapf(f.rotation.y - float(last[f]), -PI, PI)
			last[f] = f.rotation.y
			turned[f] = turned[f] * exp(-STEP / 5.0) + d
			spin = maxf(spin, absf(turned[f]))
	return {"out": out, "slide": slide, "spin": spin, "went": went}


func home() -> Node3D:
	var n := Node3D.new()
	world.add_child(n)
	return n


func tank() -> void:
	var box := AABB(Vector3(-0.70, 0.05, -0.32), Vector3(1.40, 0.62, 0.64))
	var n := home()
	n.position = Vector3(3, 2, 3)
	var fish: Array[LiveFish] = []
	for kind in _kinds:
		if Species.ALL[kind].home == &"tank" or _kinds.size() < 6:
			if Species.ALL[kind].long < 0.5:
				var f := LiveFish.make(kind)
				n.add_child(f)
				f.live_in(box)
				fish.append(f)
	while fish.size() < 6:
		var f := LiveFish.make(fish[0].kind)
		n.add_child(f)
		f.live_in(box)
		fish.append(f)
	var saw := watch(fish, 600.0, box)
	check("ten minutes in a tank and no nose or tail has left it", saw.out < 0.004, "%.1f mm at most" % (maxf(saw.out, 0.0) * 1000.0))
	check("none of them slides sideways", saw.slide < 0.35, "%.2f lengths a second at most" % saw.slide)
	check("none of them spins", saw.spin < TAU * 1.25, "%.1f turns at most" % (saw.spin / TAU))
	for f in fish:
		check("the %s keeps moving" % f.kind, float(saw.went[f]) > 2.0, "%.0f m in ten minutes" % float(saw.went[f]))
	n.queue_free()
	await ticks(2)


func pond() -> void:
	var box := AABB(Vector3(-7, -3, -7), Vector3(14, 3, 14))
	var n := home()
	var fish: Array[LiveFish] = []
	for kind in _kinds:
		if Species.ALL[kind].long > 0.5:
			for i in 2 if Species.ALL[kind].long < 1.5 else 1:
				var f := LiveFish.make(kind)
				n.add_child(f)
				f.live_in_pond(Vector3.ZERO, 7.0, -3.0, 0.0)
				fish.append(f)
	var saw := watch(fish, 600.0, box, 7.0)
	check("ten minutes in a pond and none has left it", saw.out < 0.02, "%.0f mm at most" % (maxf(saw.out, 0.0) * 1000.0))
	check("none of the big ones slides", saw.slide < 0.35, "%.2f lengths a second at most" % saw.slide)
	check("none of the big ones spins", saw.spin < TAU * 1.25, "%.1f turns at most" % (saw.spin / TAU))
	n.queue_free()
	await ticks(2)


func many() -> void:
	var n := home()
	var fish: Array[LiveFish] = []
	for i in 40:
		var f := LiveFish.make(_kinds[i % _kinds.size()])
		n.add_child(f)
		f.live_in_pond(Vector3.ZERO, 7.0, -3.0, 0.0)
		f.set_process(false)
		fish.append(f)
	var before := Time.get_ticks_usec()
	for i in 240:
		for f in fish:
			f._process(STEP)
	var each := (Time.get_ticks_usec() - before) / 240.0 / 1000.0
	check("forty fish cost little", each < 3.0, "%.2f ms a picture" % each)
	n.queue_free()
	await ticks(2)


func told() -> void:
	var n := home()
	var f := LiveFish.make(&"barracuda", 12.0)
	n.add_child(f)
	f.live_in_pond(Vector3.ZERO, 9.0, -4.0, 0.0)
	check("a heavier one is longer", f.metres > 1.21, "%.2f m" % f.metres)
	f.position = Vector3(0, -2, 0)
	f.flee(f.global_position + Vector3(0, 0, -1))
	watch([f] as Array[LiveFish], 1.5, AABB())
	check("it runs from what scares it", f.position.z > 1.5, "%.1f m away" % f.position.z)
	f.forget()
	f.position = Vector3(0, -2, 0)
	f._scared = 0.0
	var lure := Vector3(3.0, -2.0, -2.0)
	f.come_to(lure, 9.0)
	watch([f] as Array[LiveFish], 8.0, AABB())
	check("it comes to look at a lure, and faces it", f.nose().distance_to(lure) < f.metres * 0.6 and (-f.global_basis.z).dot((lure - f.global_position).normalized()) > 0.9, "%.2f m from it" % f.nose().distance_to(lure))
	var shut := []
	f.snapped_at.connect(func(at: Vector3) -> void: shut.append(at))
	var prey := Vector3(-3.0, -1.5, 2.0)
	f.strike(prey)
	var open := 0.0
	for i in 150:
		f._process(STEP)
		open = maxf(open, f._open)
		if not shut.is_empty():
			break
	check("it strikes with its mouth open, and the jaws shut on it", open > 0.8 and shut.size() == 1 and (shut[0] as Vector3).distance_to(prey) < 0.35, "%.2f m off" % (shut[0].distance_to(prey) if shut.size() else -1.0))
	var mouth := Vector3(2, -1, 2)
	for i in 120:
		mouth += Vector3(0.02, 0.0, 0.0)
		f.led(mouth, 0.8)
		f._process(STEP)
	check("on a line its mouth stays on the hook and its body comes along behind", f.nose().distance_to(mouth) < 0.02 and (-f.global_basis.z).x > 0.95)
	f.let_go()
	f.hit_by(f.global_position, f.global_position + Vector3(2, 0, 0))
	watch([f] as Array[LiveFish], 0.3, AABB())
	check("a spear makes it bend and bleed", absf(f._around) > 0.5 and f._bleeds > 0.0)
	f.die()
	watch([f] as Array[LiveFish], 20.0, AABB())
	check("a dead one turns belly up and drifts to the top", f.global_basis.y.y < -0.8 and f.position.y > -0.5 and f._limp > 0.9, "%.1f m down" % -f.position.y)
	n.queue_free()
	await ticks(2)


func caught() -> void:
	var f := LiveFish.make(&"clownfish")
	player.camera.add_child(f)
	f.position = Vector3(0, -0.1, -0.5)
	f.held(player)
	var most := 0.0
	for i in 600:
		f._process(STEP)
		most = maxf(most, f._thrash)
	check("in your hands it stays put, flops, and is painted for the hands", f.position.is_equal_approx(Vector3(0, -0.1, -0.5)) and most > 0.6 and f._body.layers == player.own_layer)
	f.queue_free()
	await ticks(2)
