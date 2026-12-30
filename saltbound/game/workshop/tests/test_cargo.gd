extends "res://workshop/tests/test_kit.gd"
## The twist where the cargo itself is trouble, with every one of the nine kinds of job: it leaks, smokes or stinks, you see it on the
## thing, and E does something about it. A kind that isn't there yet is stood in for by a pretend one.

var jobs: Jobs
var pretend: Array[StringName] = []


func _init() -> void:
	peaceful = true


func run() -> void:
	jobs = Jobs.of(world)
	load("res://workshop/tests/stand_in_town.gd").stand(world)
	for kind in Jobs.KINDS:
		if jobs.script_for("job", kind) == null:
			jobs._scripts["res://scripts/job_%s.gd" % kind] = load("res://workshop/tests/job_pretend.gd")
			pretend.append(kind)
	print("  pretend ones: %s" % [pretend])
	Weather.hour = 10.0
	await raft(4, 4)
	await ticks(5)
	check("it is ready", jobs.script_for("twist", &"cargo") != null)
	for kind in Jobs.KINDS:
		if not OS.has_environment("ONLY") or String(kind) in OS.get_environment("ONLY").split(","):
			await try_it(kind)
	await burns_through()
	await the_sea_puts_it_out()


func put_on(kind: StringName, luck := 5) -> Job:
	if jobs.current:
		jobs.give_up()
	jobs._put_on(jobs.make(kind, &"cargo", luck))
	return jobs.current


## Something to carry for a job that has not got as far as having any.
func have_something(job: Job) -> Node3D:
	var goods: Variant = job.get(&"goods")
	if job.offer.kind == "catch" and job.get(&"kind"):
		return Loose.of(world).drop(&"fish_bucket", ship.global_transform * Transform3D(Basis.IDENTITY, Vector3(1.6, 0.4, 0.8)), Vector3.ZERO, {"fish": {"kind": String(job.get(&"kind")), "kilos": 0.4}})
	if job.offer.kind == "rescue" and job.get(&"them"):
		var them := job.get(&"them") as Castaway
		ship.put_at(Vector2(them.global_position.x + 4.0, them.global_position.z), 0.0)
		them.come_aboard(player)
		return them
	if goods is Array and not (goods as Array).is_empty() and is_instance_valid(goods[0]):
		return goods[0]
	var what := &"trophy_jaw" if job.offer.kind == "hunt" else (&"cargo_loot" if job.offer.kind == "stakeout" else &"cargo_cups")
	var c := Loose.of(world).drop(what, ship.global_transform * Transform3D(Basis.IDENTITY, Vector3(1.6, 0.4, 0.8)), Vector3.ZERO, {"wanted_by": int(job.offer.id)})
	if goods is Array:
		(goods as Array).assign([c])
	return c


## Beside it on the raft, or in the water next to it, looking at it. The raft goes up and down, so it is looked for all the time.
func go_up_to(t: Trouble) -> void:
	for k in 3: # a wave may move it, or them. Then they go up to it again
		var on := ship.to_local(t.global_position)
		if ship.deck.covers(on, 0.2):
			var side := -signf(on.x) if absf(on.x) > 0.8 else 1.0
			await put_on_deck(Vector3(on.x + side * 1.2, 0.0, on.z))
		else:
			player.go_home(Transform3D(Basis.IDENTITY, t.global_position + Vector3(1.6, -0.9, 0.0)))
		await look_for(t, 24)
		var sees := player.hud.use_label.text if player.hud.use_label.visible else "nothing"
		if OS.has_environment("LOG") or (k == 2 and sees == "nothing"):
			print("    it is at ", ship.to_local(t.global_position), " me ", on_deck(), " mode ", player.mode, " sees ", sees)
		if sees != "nothing":
			return


func look_for(t: Trouble, much: int) -> void:
	for i in much:
		look_at_spot(t.global_position)
		await ticks(1)


## E, until it is better.
func see_to(t: Trouble) -> void:
	for i in 5:
		if t.bad:
			await look_for(t, 3)
			await tap(KEY_E)
			await look_for(t, 18)


func try_it(kind: StringName) -> void:
	var job := put_on(kind)
	await put_on_deck(Vector3(-1.5, 0, 0))
	var twist := job.twist
	var how: StringName = twist.call("_what").how
	if not twist.call("_what").has("own"):
		var it := have_something(job)
		if it is Carried and (it as Carried).state != Carried.State.ABOARD:
			(it as Carried).let_go(ship.global_transform * Transform3D(Basis.IDENTITY, Vector3(1.6, 0.5, 0.8)), Vector3.ZERO)
	await seconds(0.8 if kind != &"rescue" else 4.0)
	job.step_to(&"back")
	job.has_got()
	for i in 60:
		await seconds(0.25)
		if twist.get("trouble"):
			break
	var t := twist.get("trouble") as Trouble
	check("%s: it %s" % [kind, how], t != null and t.bad and is_instance_valid(t.target), "%s" % [t.target if t else null])
	if t == null:
		return
	await seconds(1.4)
	var shown: bool = {&"leaks": t._drip.emitting or (t._film != null and t._film.much > 0.0), &"smokes": t._smoke.emitting, &"stinks": t._flies.emitting}[how]
	check("%s: and you can see that" % kind, shown and t.global_position.distance_to(t.call("_middle")) < 0.5)
	var says := jobs.words(player)
	check("%s: you are told what to do about it" % kind, says.contains(String(twist.call("_what").line).get_slice(".", 1).strip_edges()), says)
	player.pockets.goods.clear()
	await go_up_to(t)
	var asks := player.hud.use_label.text if player.hud.use_label.visible else ""
	if how != &"smokes":
		await tap(KEY_E)
		await ticks(4)
		check("%s: it needs a cloth" % kind, t.bad and asks.contains("You need a cloth"), asks)
		give({&"cloth": 3})
		await go_up_to(t)
	await see_to(t)
	check("%s: E mends it for now" % kind, not t.bad and t.fixed == 1, "%s, %s" % [player.hud.use_label.text, jobs.words(player)])
	var file: Dictionary = JSON.parse_string(JSON.stringify(jobs.pack()))
	t.set("_holds", 0.3)
	await seconds(0.8)
	check("%s: and then it starts again" % kind, t.bad)
	await go_up_to(t)
	await see_to(t)
	check("%s: the second time it holds" % kind, t.is_over())
	if kind in pretend or kind in [&"delivery", &"stakeout", &"hunt"]:
		var kept := t.fixed
		if not twist.call("_what").has("own"):
			jobs.unpack(file)
			await seconds(1.2)
			var again := jobs.current.twist.get("trouble") as Trouble if jobs.current and jobs.current.twist else null
			check("%s: a saved game remembers it" % kind, again == null and jobs.current.twist.get("_until") > -2.0 or again.fixed == 1 or kept < 1, "%s" % [file.get("job", {}).get("twist")])
	jobs.give_up()
	await seconds(0.2)
	for c in Loose.of(world).all():
		c.free()


func burns_through() -> void:
	var job := put_on(&"delivery")
	have_something(job)
	job.step_to(&"back")
	job.has_got()
	for i in 60:
		await seconds(0.25)
		if job.twist.get("trouble"):
			break
	var t := job.twist.get("trouble") as Trouble
	t.burnt = 0.985
	await seconds(2.6)
	check("nobody does a thing, and it burns through", jobs.current == null)
	await seconds(0.3)


func the_sea_puts_it_out() -> void:
	var job := put_on(&"delivery")
	var it := have_something(job) as Carried
	job.step_to(&"back")
	job.has_got()
	for i in 60:
		await seconds(0.25)
		if job.twist.get("trouble"):
			break
	var t := job.twist.get("trouble") as Trouble
	await put_on_deck(Vector3(2.2, 0, 0), -PI * 0.5)
	if it.state == Carried.State.ABOARD or it.state == Carried.State.LOOSE:
		player.take_up(it)
	await seconds(3.4)
	check("you can't hold it for long", player.carrying == null)
	it.let_go(Transform3D(Basis.IDENTITY, ship.to_global(Vector3(6.5, 0.3, 0.0))), Vector3.ZERO)
	await seconds(1.5)
	check("thrown into the sea it goes out", not t.bad and t.fixed == 1)
	jobs.give_up()
