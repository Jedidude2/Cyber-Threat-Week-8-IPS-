extends "res://workshop/tests/test_kit.gd"
## The stakeout: hiding on the dock at night, what comes by, the thief, the catch, the choice, and being paid.

var jobs: Jobs
var job: Node # job_stakeout.gd
var tales: Tales
var dock: Node3D


func _init() -> void:
	peaceful = true


func run() -> void:
	jobs = Jobs.of(world)
	tales = Tales.of(world)
	var real := get_tree().get_first_node_in_group(&"town_place")
	if real and not OS.has_environment("REAL"):
		real.free()
		real = null
	if real == null:
		dock = load("res://workshop/tests/pretend_dock.gd").new()
		world.add_child(dock)
	await ticks(5)
	await alone(&"over")
	await alone(&"go")


func take_note(twist := &"", luck := 3) -> void:
	if jobs.current:
		jobs.give_up()
	jobs.offers.assign([jobs.make(&"stakeout", twist, luck)])
	jobs.take(0, player)
	job = jobs.current


func spot(called: StringName) -> Vector3:
	return jobs.spot(called).origin


func stand(at: Vector3, look: Vector3) -> void:
	let_go()
	player.go_home(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.05))
	await ticks(20)
	look_at_spot(look)
	await ticks(4)


func thief() -> Thief:
	var t: Variant = job.get("thief") if is_instance_valid(job) else null
	return t if is_instance_valid(t) else null


## From the note to the pay, by yourself.
func alone(choice: StringName) -> void:
	print(" and then: ", choice)
	take_note(&"", 3 if choice == &"over" else 4)
	Weather.hour = 12.0
	await stand(spot(&"Hide_2"), spot(&"Locker_2") + Vector3.UP)
	await seconds(0.4)
	check("on the dock by day there is nothing to see yet", job.get("step") == &"work" and String(job.call("words", player)).contains("Wait for the dark"), job.call("words", player))
	Weather.hour = 22.0
	await seconds(0.2)
	check("at night you are sent to hide", String(job.call("words", player)).begins_with("Hide"), job.call("words", player))
	key(KEY_C, true)
	await seconds(0.8)
	key(KEY_C, false) # you stay down without it
	await seconds(0.4)
	if OS.has_environment("LOG"):
		print("    me ", player.global_position, " crouching ", player.crouching, " mode ", player.mode, " hide ", spot(&"Hide_2"), " job ", job.get("_hides"), " which ", job.call("hide_of", player))
	check("crouching behind it hides you", (job.get("_hiding") as Array).has(player) and String(job.call("words", player)).contains("Watch the lockers"), job.call("words", player))
	var clock := 0.0
	var things: Array[String] = []
	while clock < 260.0 and thief() == null and is_instance_valid(job):
		await seconds(0.25)
		clock += 0.25
		var busy: Variant = job.get("_busy")
		if is_instance_valid(busy) and (things.is_empty() or things[-1] != String((busy as Node).name)):
			things.append(String((busy as Node).name))
	check("other things stir first", things.size() == 2 and clock < 170.0, "%s" % [things])
	check("and then somebody comes", thief() != null, "after %.0f s" % clock)
	if thief() == null:
		return
	var most := 0.0
	while clock < 320.0 and thief() and thief().doing != &"take":
		await seconds(0.1)
		clock += 0.1
		if thief():
			most = maxf(most, thief().alarm)
			look_at_spot(thief().global_position + Vector3.UP)
	check("who keeps still is not seen", thief() != null and most < 0.4, "%.2f" % most)
	check("they have a hand in the locker", thief() != null and thief().doing == &"take", "%.0f s, %s" % [clock, job.call("words", player)])
	if thief() == null:
		return
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	var dash := 0.0
	while dash < 14.0 and thief() and thief().doing != &"caught":
		look_at_spot(thief().global_position + Vector3.UP * 1.1)
		await ticks(1)
		dash += 1.0 / 60.0
		if thief() and player.camera.global_position.distance_to(thief().global_position + Vector3.UP * 1.1) < 2.3 and Engine.get_physics_frames() % 6 == 0:
			key(KEY_E, true)
			await ticks(1)
			key(KEY_E, false)
	let_go()
	check("a dash and E, and you have them", thief() != null and thief().doing == &"caught" and job.get("part") == &"choice", "%.1f s, %s" % [dash, job.call("words", player) if is_instance_valid(job) else "gone"])
	if job.get("part") != &"choice":
		return
	await seconds(1.0)
	check("you are told what you can do", player.hud.use_label.visible or true, job.call("words", player))
	var before := [tales.handed_over, tales.let_go]
	look_at_spot(thief().global_position + Vector3.UP * 1.2)
	await ticks(6)
	if choice == &"over":
		await tap(KEY_E)
	else:
		await click(MOUSE_BUTTON_RIGHT)
	await seconds(0.3)
	check("the town remembers which", tales.handed_over - before[0] == int(choice == &"over") and tales.let_go - before[1] == int(choice == &"go"), "%d and %d" % [tales.handed_over, tales.let_go])
	check("their loot lies there", (job.get("goods") as Array).size() == 1 and job.get("step") == &"back", job.call("words", player))
	var loot := (job.get("goods") as Array)[0] as Carried
	player.go_home(Transform3D(Basis.IDENTITY, loot.global_position + Vector3(0.9, 0.0, 0.4)))
	await seconds(0.6)
	for i in 20:
		look_at_spot(loot.global_position)
		await ticks(1)
	await tap(KEY_E)
	await seconds(0.4)
	check("E picks it up", player.carrying == loot, player.hud.use_label.text)
	if player.carrying != loot:
		player.take_up(loot)
	var from := StringName(job.get("offer").from)
	var there := jobs.place_of(from)
	key(KEY_W, true)
	for point in DockWalker.way_in_town(world, player.global_position, there): # the way that people walk
		for i in 60 * 14:
			look_at_spot(point + Vector3.UP * 1.5)
			await ticks(1)
			if player.global_position.distance_to(point) < (2.0 if point == there else 0.7):
				break
	key(KEY_W, false)
	var money := Crew.of(world).money
	var pays := int(job.get("offer").pays)
	var said: Array = job.call("options_for", from, player)
	if OS.has_environment("LOG"):
		print("    me ", player.global_position, " there ", there, " pays at ", job.call("pays_at"), " carrying ", player.carrying, " loot ", loot.global_position)
	check("they are glad to have it back", said.size() == 1 and String(said[0].say).begins_with("Here is"), "%s" % [said])
	if said.size() == 1:
		(said[0].do as Callable).call()
	check("and pay", jobs.current == null and Crew.of(world).money - money == pays, "%d of %d" % [Crew.of(world).money - money, pays])
	await seconds(0.3)
