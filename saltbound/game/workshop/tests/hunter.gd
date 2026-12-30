extends "res://workshop/tests/test_kit.gd"
## Somebody who hunts one of the animals with a name, with the keys and the mouse. The tests of the hunt build on this.

var jobs: Jobs
var job: Node # job_hunt.gd
var harmed := 0.0 # health lost
var bites := 0
var log_moves := false
var _was := &""


func _init() -> void:
	peaceful = true


## A note about this animal, taken from the board.
func take_note(what: StringName, twist := &"") -> void:
	if jobs.current:
		jobs.give_up()
	var d := {}
	for luck in 60:
		d = jobs.make(&"hunt", twist, luck)
		if d.beast == String(what):
			break
	jobs.offers.assign([d])
	jobs.take(0, player)
	job = jobs.current


func beast() -> NamedBeast:
	var b: Variant = job.get("beast") if is_instance_valid(job) else null
	return b if is_instance_valid(b) else null


func bait() -> BeastBait:
	return BeastBait.for_note(job, int(job.get("offer").id))


func in_the_water(at: Vector3) -> void:
	player.go_home(Transform3D(Basis.IDENTITY, at))
	player.mode = Player.Mode.SWIM


## Goes up to one of the signs and looks at it, with E.
func look_at_sign(s: HuntSign) -> void:
	var at := s.global_position
	in_the_water(at + Vector3(1.3, 0.5 if at.y < -3.0 else -0.9, 0.0))
	player.needs.set(&"air", 100.0)
	for i in 40:
		look_at_spot(s.global_position + Vector3.UP * 0.05)
		await ticks(1)
		if i > 6 and player.hud.use_label.visible and player.hud.use_label.text.contains("Look closer"):
			break
	if log_moves:
		print("    sign ", s.title, " at ", s.global_position, " me ", player.global_position, " mode ", player.mode, " sees ", player.hud.use_label.text if player.hud.use_label.visible else "nothing", ", the ground is at ", Dangers.of(world).ground_at(s.global_position))
	await tap(KEY_E)
	await ticks(3)


## Every sign there is, until they know enough.
func read_the_signs() -> void:
	for s: HuntSign in get_tree().get_nodes_in_group(&"hunt_signs"):
		if not s.read:
			await look_at_sign(s)


## Puts the raft beside the place, takes the bait and throws it in over the side.
func throw_it_in() -> void:
	var spot: Vector3 = job.get("_spot")
	ship.put_at(Vector2(spot.x - 5.0, spot.z), 0.0)
	await put_on_deck(Vector3(0, 0, 0))
	await seconds(1.0)
	var b := bait()
	if b == null:
		return
	player.go_home(Transform3D(Basis.IDENTITY, b.global_position + Vector3(0.9, -0.1, 0.0)))
	for i in 30:
		look_at_spot(b.global_position)
		await ticks(1)
		if i > 5 and player.hud.use_label.visible and player.hud.use_label.text.contains(b.title):
			break
	if log_moves:
		print("    bait at ", ship.to_local(b.global_position), " state ", b.state, " me ", on_deck(), " sees ", player.hud.use_label.text if player.hud.use_label.visible else "nothing")
	await tap(KEY_E)
	await ticks(8)
	if player.carrying == b:
		player.yaw = -PI * 0.5
		player.pitch = 0.1
		key(KEY_W, true)
		for i in 200:
			await ticks(1)
			if on_deck().x > 3.9:
				break
		key(KEY_W, false)
		await ticks(20)
		await click()
	await seconds(2.0)
	if log_moves:
		print("    thrown to ", ship.to_local(b.global_position), " state ", b.state, " wet ", b.get("_wet"), " carrying ", player.carrying)


## Plays the fight from the deck until it is over, or this many seconds have gone. True if it was won.
func fight(limit: float, wet := false) -> bool:
	player.hands.give(&"spear")
	player.hands.hold(&"spear")
	var clock := 0.0
	var next_stab := 0.0
	while clock < limit and is_instance_valid(job) and job.get("part") != &"won":
		await ticks(1)
		clock += 1.0 / 60.0
		next_stab -= 1.0 / 60.0
		var b := beast()
		if not is_instance_valid(b) or b.is_away():
			if job.get("part") == &"draw" and (bait() == null or not bait().is_out()):
				await throw_it_in()
			continue
		if log_moves and b.doing != _was:
			print("    %5.1f s  %-6s %s  act %d  %d hits  %.1f m" % [clock, b.doing, b.phase, b.act, b.wounds, b.global_position.distance_to(player.global_position)])
			_was = b.doing
		if player.needs.health < 30.0:
			player.needs.health = 100.0 # somebody bandages them
		var eye := player.camera.global_position
		var near := nearest_on(b, eye)
		look_at_spot(near)
		var far := eye.distance_to(near)
		if wet:
			swim_about(b, far)
		else:
			await walk_about(b, near, far)
		if b.doing == &"worn":
			key(KEY_E, player.camera.global_position.distance_to(b.hold_at()) < NamedBeast.REACH)
		elif far < 2.9 and next_stab <= 0.0:
			next_stab = 0.75
			mouse(MOUSE_BUTTON_LEFT, true)
			await ticks(3)
			mouse(MOUSE_BUTTON_LEFT, false)
	let_go()
	return is_instance_valid(job) and job.get("part") == &"won"


## The point on its middle line that is nearest to your eyes.
func nearest_on(b: NamedBeast, eye: Vector3) -> Vector3:
	var best := b.global_position
	for i in 9:
		var p := b.global_transform * Vector3(0, 0.1, lerpf(b.nose_at * 0.9, b.tail_at * 0.6, i / 8.0))
		if p.distance_to(eye) < best.distance_to(eye):
			best = p
	return best


## Back from the edge and down when it comes, and to the edge when it is slow.
func walk_about(b: NamedBeast, near: Vector3, far: float) -> void:
	var danger := (b.doing == &"rush" and b.phase == 1) or (b.doing == &"rise" and b.phase >= 1) or b.doing in [&"aim", &"dart", &"leap"]
	key(KEY_C, danger)
	var go := false
	if not danger and far > 2.3 and (b.is_open() or b.doing == &"worn"):
		var on := ship.to_local(player.global_position)
		var way := ship.global_basis.inverse() * (near - player.global_position)
		way.y = 0.0
		go = ship.deck.covers(on + way.normalized() * 0.45, 0.0)
	key(KEY_W, go)
	if player.mode == Player.Mode.SWIM: # overboard: back up
		await put_on_deck(Vector3.ZERO)


## In the water: face it, and to the side at the last moment.
func swim_about(b: NamedBeast, far: float) -> void:
	var coming := (b.doing == &"rush" and b.phase == 1 and far < 7.5) or (b.doing == &"rise" and b.phase >= 1) or (b.doing == &"dart" and far < 9.0)
	key(KEY_D, coming)
	key(KEY_SHIFT, coming)
	key(KEY_W, not coming and b.doing in [&"dazed", &"worn"] and far > 1.8)


func count_harm() -> void:
	player.needs.hurt.connect(func(much: float) -> void:
		harmed += much
		bites += 1)
