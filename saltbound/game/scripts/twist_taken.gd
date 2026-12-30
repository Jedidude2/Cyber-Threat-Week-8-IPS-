extends Twist
## Taken: somebody is there already, and they were first. Give them a share, do them a favour, wait until they are done, or work while
## they aren't looking. Four people, each with their own reasons. See skiff.gd.

const READY := true
const ABOUT := 70.0 ## metres: with the crew this near, the time they stay runs down

## What they are doing there, by the kind of job. It goes in front of what they say themselves.
const HERE_FOR: Dictionary[StringName, String] = {
	&"catch": "This is my fishing spot.", &"salvage": "That's my wreck, thank you.", &"delivery": "This landing's taken.", &"rescue": "I found them first. My boat's just a bit small.", &"hunt": "I'm watching that beast. From here. Not closer.",
	&"repair": "I was going to fix that. Any day now.", &"tow": "Finders keepers. I found that boat.", &"stakeout": "Nobody steals a thing while I sit here.", &"survey": "I'm already looking at this bit of sea.",
}

var skiff: Skiff
var fin: LostBoard

var _told := false
var _until_look := 0.0


static func on_the_board() -> String:
	return "Seen a small boat out that way already"


func kind() -> StringName:
	return StringName(str(job.offer.get("kind", "")))


func begin() -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = int(job.offer.get("seed", 1)) + 77
	var all := Skiff.PEOPLE.keys()
	var who := StringName(str(job.offer.get("there", all[luck.randi() % all.size()])))
	job.offer["there"] = String(who)
	Leftover.clear(_where(), 60.0, self)
	skiff = (load("res://scenes/jobs/skiff.tscn") as PackedScene).instantiate()
	skiff.id = who
	skiff.pays = int(job.offer.get("pays", 80))
	add_child(skiff)
	var at := _a_place(luck)
	skiff.put_at(at, luck.randf_range(-PI, PI))
	skiff.settled.connect(_on_settled)
	if who == &"dudley":
		fin = (load("res://scenes/jobs/lost_board.tscn") as PackedScene).instantiate()
		fin.about = skiff
		add_child(fin)
		fin.global_position = skiff.global_position + Vector3(LostBoard.ROUND, 0, 0)
		fin.caught.connect(func(who_got_it: Player) -> void: skiff.say(skiff.settle(&"favour", who_got_it), 6.0))


## Where the work is. Some things are not quite where the note says.
func _where() -> Vector2:
	var all: Variant = job.get("goods")
	if kind() in [&"tow", &"rescue"] and all is Array and not all.is_empty() and is_instance_valid(all[0]):
		return Vector2((all[0] as Node3D).global_position.x, (all[0] as Node3D).global_position.z)
	return Vector2(job.site.x, job.site.z)


## Deep water close to it, on the side of the town if there is any.
func _a_place(luck: RandomNumberGenerator) -> Vector2:
	var mid := _where()
	var chart := Visits.of(self).chart
	var space := get_world_3d().direct_space_state
	var to_town := mid.direction_to(Places.ALL[&"town"].at) if mid.distance_to(Places.ALL[&"town"].at) > 90.0 else mid.direction_to(Vector2.ZERO)
	var lean := luck.randf_range(-0.5, 0.5)
	for far: float in [8.0, 11.0, 14.0, 18.0, 23.0, 30.0, 38.0]:
		for i in 9:
			var way := to_town.rotated(lean + (i / 2 + i % 2) * 0.62 * (1.0 if i % 2 else -1.0))
			var at := mid + way * far
			if chart.hull_fits(space, at, way.angle(), 8.0, 7.0):
				return at
	return mid + to_town * 30.0


func tick(delta: float) -> void:
	if not is_instance_valid(skiff) or skiff.done:
		return
	var far := job.how_far(skiff.global_position)
	if far > ABOUT:
		return
	if not _told and far < 34.0:
		_told = true
		skiff.say(HERE_FOR.get(kind(), "I was here first.") + " " + "Come closer if you want to talk.", 6.0, 40.0)
		job.jobs.changed()
	if _told:
		skiff.waited += delta
	if skiff.waited > float(skiff.me().stays):
		skiff.say(skiff.settle(&"waited"), 6.0, 40.0)
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.5
		job.jobs.changed()


func _on_settled(how: StringName, _who: Player) -> void:
	if how == &"share":
		job.offer.pays = maxi(int(job.offer.pays) - skiff.share(), 5)
	if is_instance_valid(fin):
		fin.queue_free()
	job.jobs.changed()


func allows(_who: Player) -> bool:
	return not is_instance_valid(skiff) or not skiff.minds()


func why_not() -> String:
	if not is_instance_valid(skiff):
		return ""
	skiff.object()
	return "%s was here first. Talk to them" % skiff.me().name


func words(line: String, who: Player) -> String:
	if not is_instance_valid(skiff) or skiff.done or job.step == &"back":
		return line
	if Vector2(who.global_position.x - skiff.global_position.x, who.global_position.z - skiff.global_position.z).length() > ABOUT: # a mate in the town is not here
		return line
	if skiff.busy:
		return "%s\n%s" % [line.get_slice("\n", 0), skiff.me().sleeps]
	return "Somebody is here already\nTalk to %s, or wait for a good moment" % skiff.me().name


func clear_up() -> void:
	if is_instance_valid(fin):
		fin.queue_free()
	if is_instance_valid(skiff):
		skiff.done = true
		Leftover.leave(skiff, job.world, 14.0)


func pack() -> Dictionary:
	return {"done": skiff.done, "how": String(skiff.how), "waited": snappedf(skiff.waited, 0.1), "told": _told} if is_instance_valid(skiff) else {}


func unpack(d: Dictionary) -> void:
	_told = Saves.yes(d, "told")
	skiff.waited = Saves.number(d, "waited", 0.0, 0.0, 600.0)
	if Saves.yes(d, "done"):
		skiff.done = true
		skiff.how = StringName(str(d.get("how", "waited")))
		if is_instance_valid(fin):
			fin.queue_free()
