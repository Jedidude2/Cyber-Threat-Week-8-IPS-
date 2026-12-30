extends Twist
## The directions were wrong. There is nothing where the note says, but something there tells you the truth: a sign that somebody has
## painted over, a bottle with a letter in it, or a gull on a buoy that isn't on any chart, which knows the way.

const READY := true
const CLUES: Array[String] = ["sign", "bottle", "gull"]
const HERE := 45.0 ## metres from where the note says that count as looking there
const OFF := Vector2(70.0, 240.0) ## how far the wrong place may lie from the right one

var told := Vector3.ZERO ## where the note says
var known := false ## they know better by now
var clue: Node3D = null


## A stakeout is on the one dock there is. Nobody can be wrong about that.
static func fits(kind: StringName) -> bool:
	return kind != &"stakeout"


static func change_offer(d: Dictionary, luck: RandomNumberGenerator, _from: Jobs) -> void:
	d.clue = CLUES[luck.randi() % CLUES.size()]
	var real := Jobs.where(d)
	var at := Vector2(real.x, real.z)
	var name_of := _place_in(d)
	if name_of == &"town": # it is somewhere on the docks, and begin() finds the wrong corner
		return
	if name_of == &"":
		var out := Vector2.RIGHT.rotated(luck.randf() * TAU) * luck.randf_range(95.0, 125.0)
		for i in 12:
			var to := Places.inside(at + out, -30.0)
			if not Places.close_to_any(to.x, to.y, 14.0) and to.distance_to(at) > 60.0:
				d.told = [snappedf(to.x, 0.1), snappedf(to.y, 0.1)]
				return
			out = out.rotated(0.55)
		d.told = [snappedf(at.x + 90.0, 0.1), snappedf(at.y, 0.1)]
		return
	var town: Vector2 = Places.ALL[&"town"].at
	var some: Array[StringName] = []
	for id in Places.ALL:
		var far := (Places.ALL[id].at as Vector2).distance_to(at)
		if id != name_of and id != &"town" and far > OFF.x and far < OFF.y:
			some.append(id)
	some.sort_custom(func(a: StringName, b: StringName) -> bool: return _way_round(town, a, at) < _way_round(town, b, at))
	if some.is_empty():
		some.append(&"rocks" if name_of != &"rocks" else &"arch")
	var wrong := some[luck.randi() % mini(some.size(), 3)]
	d.told = String(wrong)
	for key: String in ["title", "says"]:
		d[key] = String(d[key]).replace(String(Places.ALL[name_of].name), String(Places.ALL[wrong].name)).replace(JobNote.the(name_of), JobNote.the(wrong))


## The place a note is about, by its name in Places, or nothing if it is a spot in open sea.
static func _place_in(d: Dictionary) -> StringName:
	for key: String in ["where", "near"]:
		if d.get(key) is String and Places.ALL.has(StringName(d[key])):
			return StringName(d[key])
	return &""


static func _way_round(town: Vector2, by: StringName, to: Vector2) -> float:
	var at: Vector2 = Places.ALL[by].at
	return town.distance_to(at) + at.distance_to(to)


func begin() -> void:
	var note := job.offer
	if note.get("told") is String and Places.ALL.has(StringName(note.told)):
		told = Landing.beside(StringName(note.told), 0.3).origin
	elif note.has("told"):
		told = Jobs.where({"where": note.told})
	else: # another corner of the docks
		told = Vector3.INF
		for i in 3:
			var at := job.jobs.spot(StringName("Locker_%d" % (i + 1))).origin
			if at.is_finite() and (not told.is_finite() or at.distance_to(job.site) > told.distance_to(job.site)):
				told = at
		if not told.is_finite():
			told = job.jobs.place_of(&"board") + Vector3(8, 0, 0)
	job.arrived.connect(func() -> void: _learn(null))
	_put_clue()


func _put_clue() -> void:
	var kind := String(job.offer.get("clue", "sign"))
	if job.offer.get("told") == null: # a buoy or a bottle makes no sense on the docks
		kind = "sign"
	clue = (load("res://scenes/jobs/clue_%s.tscn" % kind) as PackedScene).instantiate()
	clue.set("twist", self)
	clue.position = Vector3(told.x, told.y if job.offer.get("told") == null else 0.0, told.z) # first, because a buoy stays where it starts
	add_child(clue)
	clue.call(&"point_to", job.site)


## Somebody adrift sends up a flare, and that is not where the note says.
func tick(_delta: float) -> void:
	if not known and job.get(&"found") == true:
		_learn(null)


## They have found out. "who" read it, if somebody did.
func _learn(who: Player) -> void:
	if known:
		return
	known = true
	if who:
		job.moved_on.emit()
	job.jobs.changed()


## Where it really is, in words.
func really() -> String:
	var place := _place_in(job.offer)
	if place != &"" and place != &"town":
		return JobNote.the(place)
	var by := job.site - told
	return "%d m %s of here" % [roundi(Vector2(by.x, by.z).length() / 10.0) * 10, Chart.way_in_words(by)]


func mark(at: Vector3) -> Vector3:
	if known or job.step != &"out" or job.is_there:
		return at
	if job.has_it or at.distance_to(job.site) < 20.0:
		return clue.call(&"mark", told) if is_instance_valid(clue) else told
	return at # something else comes first, such as fetching a crate


func words(line: String, who: Player) -> String:
	if known or job.step != &"out" or job.is_there:
		return line
	if Vector2(who.global_position.x - told.x, who.global_position.z - told.z).length() < HERE and is_instance_valid(clue):
		return "There is nothing here\n" + String(clue.call(&"words"))
	var place := _place_in(job.offer)
	if place != &"" and job.offer.get("told") is String:
		line = line.replace(JobNote.the(place), JobNote.the(StringName(job.offer.told)))
	return line


func pack() -> Dictionary:
	return {"known": known}


func unpack(d: Dictionary) -> void:
	known = Saves.yes(d, "known")
	if known and is_instance_valid(clue):
		clue.call(&"spent")
