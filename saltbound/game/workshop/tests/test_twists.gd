extends "res://workshop/tests/test_kit.gd"
## Two of the twists with every one of the nine kinds of job: wrong directions, and only at night. test_twists_two.gd has two more. A kind
## that isn't there yet is stood in for by a pretend one.

var jobs: Jobs
var town: Town
var pier: Node3D
var pretend: Array[StringName] = []


func _init() -> void:
	peaceful = true


func run() -> void:
	await begin()
	for twist: StringName in [&"wrong", &"night", &"heavy", &"lie"]:
		check("%s is ready" % twist, jobs.script_for("twist", twist) != null)
	check("a stakeout is always at night, and always on the same dock", kinds(&"wrong").size() == 8 and kinds(&"night").size() == 6 and not kinds(&"night").has(&"stakeout"))
	await wrong_directions()
	await only_at_night()


func begin() -> void:
	jobs = Jobs.of(world)
	town = Town.of(world)
	pier = load("res://workshop/tests/stand_in_town.gd").stand(world)
	for kind in Jobs.KINDS:
		if jobs.script_for("job", kind) == null:
			jobs._scripts["res://scripts/job_%s.gd" % kind] = load("res://workshop/tests/job_pretend.gd")
			pretend.append(kind)
	print("  pretend ones: %s" % [pretend])
	Weather.hour = 10.0
	await ticks(5)


## The kinds this twist goes with.
func kinds(twist: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for kind in Jobs.KINDS:
		if jobs.script_for("twist", twist).fits(kind):
			out.append(kind)
	return out


func put_on(kind: StringName, twist: StringName, luck: int) -> Job:
	if jobs.current:
		jobs.give_up()
	town.unpack({})
	jobs._put_on(jobs.make(kind, twist, luck))
	return jobs.current


## Puts the player in the water beside something, looking at it.
func swim_to(at: Vector3, off := Vector3(0, 0, 1.9)) -> void:
	player.go_home(Transform3D(Basis.IDENTITY, Vector3(at.x, -1.3, at.z) + off))
	await ticks(12)
	look_at_spot(at)
	await ticks(8)


func wrong_directions() -> void:
	var clues := {}
	var luck := 0
	for kind in kinds(&"wrong"):
		luck += 1
		if jobs.current:
			jobs.give_up()
		player.go_home(Transform3D(Basis.IDENTITY, Vector3(-60, -1.3, 60)))
		look_at_spot(Vector3(-60, 0, 160))
		var job := put_on(kind, &"wrong", luck)
		job.offer.clue = ["sign", "bottle", "gull"][luck % 3]
		var twist := job.twist
		if twist.clue: # the one this test wants
			twist.clue.free()
			twist._put_clue()
		await ticks(4)
		clues[job.offer.clue] = true
		var real := job.site
		var told: Vector3 = twist.told
		var far := Vector2(real.x - told.x, real.z - told.z).length()
		if kind != &"stakeout" or kind in pretend:
			check("%s: the note is wrong by a good way" % kind, far > 45.0 and far < 330.0, "%.0f m, %s" % [far, job.offer.get("told")])
			check("%s: and not in the middle of land" % kind, Places.far_from(Places.nearest(told.x, told.z), told.x, told.z) > float(Places.ALL[Places.nearest(told.x, told.z)].wide) + 5.0)
		var fetched := kind == &"delivery" or kind == &"survey" and not kind in pretend # something from the dock comes first
		job.has_it = kind == &"delivery" or job.has_it # it is on the raft by now
		if fetched:
			job.goods[0].state = Carried.State.HELD
		check("%s: the mark is where the note says" % kind, jobs.mark().distance_to(told) < 3.0, "%s %s" % [jobs.mark(), told])
		var spot: Vector3 = twist.clue.global_position + Vector3.UP * (1.5 if job.offer.clue == "sign" else 0.2)
		if job.offer.clue == "gull":
			await swim_to(told, Vector3(0, 0, 24))
			var says := jobs.words(player)
			check("%s: there is nothing but a gull" % kind, says.begins_with("There is nothing here") and says.contains("gull"), says)
			await swim_to(told, Vector3(0, 0, 6))
			await seconds(1.0)
			var bird := twist.clue as GuideGull
			check("%s: it takes off" % kind, bird.doing == GuideGull.Doing.FLIES)
			var began := Vector2(bird.at.x - real.x, bird.at.z - real.z).length()
			await seconds(8.0)
			var now := Vector2(bird.at.x - real.x, bird.at.z - real.z).length()
			check("%s: and the mark goes with it, to the right place" % kind, now < began - 25.0 and jobs.mark().distance_to(Vector3(bird.at.x, 0, bird.at.z)) < 1.0, "%.0f, then %.0f m" % [began, now])
			for i in 80:
				await seconds(1.0)
				if twist.known:
					break
		else:
			await swim_to(spot)
			var says := jobs.words(player)
			check("%s: nothing but a %s" % [kind, job.offer.clue], says.begins_with("There is nothing here"), says)
			await tap(KEY_E)
			await ticks(5)
			check("%s: you can read it" % kind, PaperCard.of(player).left > 2.0 and String(PaperCard.of(player).card.says).contains(twist.really()), str(PaperCard.of(player).card))
		check("%s: now they know" % kind, twist.known and not jobs.words(player).begins_with("There is nothing here"))
		if kind != &"delivery":
			check("%s: and the mark is right" % kind, jobs.mark().distance_to(job.mark()) < 0.1)
		if fetched and is_instance_valid(job.goods[0]):
			job.goods[0].state = Carried.State.LOOSE
	check("all three clues", clues.size() == 3)


func only_at_night() -> void:
	var luck := 20
	for kind in kinds(&"night"):
		luck += 1
		Weather.hour = 14.0
		var job := put_on(kind, &"night", luck)
		var twist := job.twist
		await ticks(3)
		check("%s: not by day" % kind, not twist.allows(player) and twist.why_not() != "")
		var sign_of: Node3D = twist.sign_of
		if (sign_of.get_node("Post") as Node3D).visible:
			await stand_by(sign_of.global_position + Vector3.UP * 0.4)
		else:
			await swim_to(sign_of.global_position + Vector3.UP * 0.6)
		job.is_there = true
		await tap(KEY_E)
		await ticks(4)
		check("%s: there are signs of it" % kind, twist.seen and PaperCard.of(player).card.says == twist.signs()[0], player.hud.use_label.text)
		if job.step != &"back" and not job.has_it:
			check("%s: what to do is wait" % kind, jobs.words(player).contains("bunk"), jobs.words(player))
		Weather.hour = 19.6
		await ticks(5)
		check("%s: after dark it can be had" % kind, twist.allows(player) and not jobs.words(player).contains("bunk") and player.hud.message.text == twist.signs()[1], player.hud.message.text)
		await until(func() -> bool: return sign_of.light.visible, 2.0)
		check("%s: and there is a light" % kind, sign_of.light.visible and (sign_of.ring.visible or not sign_of.get_node("Buoy").visible))
	Weather.hour = 10.0


## Waits for something, but no longer than this many seconds.
func until(what: Callable, most: float) -> void:
	for i in int(most * 10.0):
		if what.call():
			return
		await ticks(6)


func stand_by(at: Vector3) -> void:
	player.go_home(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.3, -1.3)))
	await ticks(15)
	look_at_spot(at)
	await ticks(6)
