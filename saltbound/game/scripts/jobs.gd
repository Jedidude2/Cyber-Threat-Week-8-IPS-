class_name Jobs
extends Node3D
## Paid work: the three notes on the board in Container Town, and the one job you have taken off it.
## Get it from anywhere with  Jobs.of(node)
##
## Nine kinds of job and eight twists make 72 different notes. Each kind is a script of its own, job_<kind>.gd, and each twist
## is twist_<name>.gd. One that isn't there yet, or whose READY is false, is never on the board.

signal board_changed
signal taken_on(job: Job)
signal moved_on(job: Job) ## there is something else to do now, or somewhere else to go
signal finished(job: Job, pay: int)
signal failed(job: Job, why: String)

const KEPT_AS := "jobs"
const NOTES := 3 ## on the board at a time
const NEW_AT := 6.0 ## the hour the board gets its new notes
const NIGHT_AT := 13.0 ## and the hour that something for the night goes up, so that nobody has to wait all day for the dark
const HARD := 1.3 ## a twist that makes at least this much of the pay is hard enough for the harbour desk
const DESK_PAYS := 1.5
const A_LONG_WAY: Array[StringName] = [&"catch", &"salvage", &"delivery", &"repair", &"survey"] ## for these the way there is most of the time it takes
const FAR_OFF := Vector2(190.0, 600.0) ## metres from the town, from the nearest places to the far ones
const FAR_PAYS := Vector2(0.85, 1.35) ## and what that makes of the pay

## What each kind pays by itself, and who asks for it. The names of people are in residents.gd.
const KINDS: Dictionary[StringName, Dictionary] = {
	&"catch": {"pays": 70, "from": [&"nan"]}, &"salvage": {"pays": 95, "from": [&"tug", &"pip"]}, &"delivery": {"pays": 120, "from": [&"nan", &"pip"]},
	&"rescue": {"pays": 85, "from": [&"nan", &"marrow"]}, &"hunt": {"pays": 130, "from": [&"tug", &"marrow"]}, &"repair": {"pays": 80, "from": [&"tug"]},
	&"tow": {"pays": 105, "from": [&"tug"]}, &"stakeout": {"pays": 75, "from": [&"nan", &"tug"]}, &"survey": {"pays": 60, "from": [&"pip"]},
}
## And what each twist makes of that. A harder one pays more.
const TWISTS: Dictionary[StringName, float] = {
	&"storm": 1.5, &"rivals": 1.6, &"cargo": 1.35, &"wrong": 1.2, &"taken": 1.25, &"heavy": 1.4, &"night": 1.3, &"lie": 1.15,
}

## A hint of trouble at the bottom of a note, for twists that don't say anything on the board themselves. None gives it away.
const HINTS: Dictionary[StringName, Array] = {
	&"storm": ["Go soon. My knee is never wrong.", "I'd take a coat.", "The gulls have all gone inland. Funny, that."],
	&"rivals": ["Keep this to yourself. I should have.", "You're not the first to ask about it today.", "Somebody tore the last note off the board."],
	&"cargo": ["Don't leave it next to your bed.", "It was fine this morning.", "Wash your hands after."],
	&"wrong": ["At least I think that's the place.", "My cousin told me where. He's mostly sober.", "The chart got wet, but you can make it out."],
	&"taken": ["Knock first.", "There may be somebody about.", "If anyone asks, you've got a letter from me."],
	&"heavy": ["Eat something first.", "Bring rope. And a friend, if you've got one.", "It was a big one, last I saw."],
	&"night": ["No use going early.", "They keep funny hours out there.", "Bring a light."],
	&"lie": ["No need to look too closely.", "Don't ask Tug about it.", "It's all above board. Mostly."],
}

## Each is {"id", "kind", "twist", "from", "pays", "seed", "title", "says", "where"} and whatever that kind adds.
var offers: Array[Dictionary] = []
var desk := {} ## the harder note on Ines Marrow's desk, once she sees you. Empty when there is none
var current: Job = null
var errand: Node = null ## something to do that never was on the board, such as the supply run. It has mark() and words(who), and they show while no job is on
var done: Dictionary[StringName, int] = {} ## how many of each kind
var dealt_on := -1 ## the day the notes went up
var night_on := -1 ## and the day the last one for the night did

var _next_id := 1
var _last := "" # the pair that was taken last
var _scripts: Dictionary[String, GDScript] = {}

@onready var world: World = get_parent()


static func of(node: Node) -> Jobs:
	return node.get_tree().get_first_node_in_group(&"jobs") as Jobs


func _enter_tree() -> void:
	add_to_group(&"jobs")
	add_to_group(&"kept")
	add_to_group(&"talkers") # residents.gd asks everyone in here for something to say


func _process(delta: float) -> void:
	if current:
		if not current.is_there and current.step == &"out" and current.how_far(current.site) < Job.HERE:
			current.is_there = true
			current.arrived.emit()
		current.tick(delta)
		if current and current.twist:
			current.twist.tick(delta)
	var today := Weather.day if Weather.hour >= NEW_AT else Weather.day - 1
	if today != dealt_on:
		dealt_on = today
		deal()
	if night_on != Weather.day and Weather.hour >= NIGHT_AT and Weather.hour < 18.0:
		night_on = Weather.day
		_deal_night()


# ---------------------------------------------------------------- the board

## The script for a kind of job or a twist, or null if it isn't ready.
func script_for(sort: String, what: StringName) -> GDScript:
	var path := "res://scripts/%s_%s.gd" % [sort, what]
	if not _scripts.has(path):
		_scripts[path] = load(path) if ResourceLoader.exists(path) else null
	var it := _scripts[path]
	return it if it and it.get_script_constant_map().get("READY", false) else null


## Puts up new notes: three different kinds, and never the pair that was done last.
func deal() -> void:
	var kinds: Array[StringName] = []
	var twists: Array[StringName] = []
	for kind in KINDS:
		var script := script_for("job", kind)
		if script and script.is_fair(self):
			kinds.append(kind)
	for twist in TWISTS:
		var script := script_for("twist", twist)
		if script and script.is_fair_now() and twist != &"night":
			twists.append(twist)
	kinds.shuffle()
	kinds.sort_custom(func(a: StringName, b: StringName) -> bool: return done.get(a, 0) < done.get(b, 0)) # what you have done least comes first
	offers.clear()
	for kind in kinds:
		if offers.size() >= NOTES:
			break
		var some := twists.filter(func(t: StringName) -> bool: return "%s %s" % [kind, t] != _last and script_for("twist", t).fits(kind))
		offers.append(make(kind, some.pick_random() if not some.is_empty() else &""))
	_deal_desk(kinds, twists)
	board_changed.emit()


## In the afternoon one note for the coming night goes up, in the place of another if the board is full.
func _deal_night() -> void:
	var script := script_for("twist", &"night")
	if script == null:
		return
	var some: Array[StringName] = []
	for kind in KINDS:
		var job := script_for("job", kind)
		if job and job.is_fair(self) and script.fits(kind) and _last != "%s night" % kind:
			some.append(kind)
	if some.is_empty():
		return
	var up := offers.map(func(o: Dictionary) -> String: return o.kind)
	var other := some.filter(func(k: StringName) -> bool: return not up.has(String(k)))
	var kind: StringName = (some if other.is_empty() else other).pick_random()
	var note := make(kind, &"night")
	if up.has(String(kind)): # never two of the same kind
		offers[up.find(String(kind))] = note
	elif offers.size() >= NOTES:
		offers[randi() % offers.size()] = note
	else:
		offers.append(note)
	board_changed.emit()


## One note that is not on the board, with a harder twist, from Ines Marrow herself. It pays half as much again.
func _deal_desk(kinds: Array[StringName], twists: Array[StringName]) -> void:
	desk = {}
	var hard := twists.filter(func(t: StringName) -> bool: return TWISTS[t] >= HARD)
	if kinds.is_empty() or hard.is_empty():
		return
	var kind: StringName = kinds.pick_random()
	var some := hard.filter(func(t: StringName) -> bool: return "%s %s" % [kind, t] != _last and script_for("twist", t).fits(kind))
	if some.is_empty():
		return
	desk = make(kind, some.pick_random())
	desk.from = "marrow"
	desk.pays = roundi(int(desk.pays) * DESK_PAYS / 5.0) * 5


func make(kind: StringName, twist: StringName, luck_seed := randi()) -> Dictionary:
	var luck := RandomNumberGenerator.new()
	luck.seed = luck_seed
	var from: Array = KINDS[kind].from
	var town := Town.of(self)
	if town and not town.bridge_is_open(): # Ines Marrow doesn't see strangers, so she could never pay them
		from = from.filter(func(who: StringName) -> bool: return who != &"marrow")
	var d := {"id": _next_id, "kind": String(kind), "twist": String(twist), "from": String(from[luck.randi() % from.size()]), "seed": luck_seed,
		"pays": roundi(KINDS[kind].pays * TWISTS.get(twist, 1.0) * luck.randf_range(0.92, 1.1) / 5.0) * 5, "title": String(kind).capitalize(), "says": "", "where": "rocks"}
	_next_id += 1
	script_for("job", kind).make_offer(d, luck, self)
	var trouble := script_for("twist", twist) if twist != &"" else null
	if trouble:
		trouble.change_offer(d, luck, self)
		var hints: Array = HINTS.get(twist, [""])
		var said: String = trouble.on_the_board()
		d.hint = said if said != "" else String(hints[luck.randi() % hints.size()])
	if kind in A_LONG_WAY:
		var way := Vector2(where(d).x, where(d).z).distance_to(Places.ALL[&"town"].at)
		d.pays = roundi(int(d.pays) * lerpf(FAR_PAYS.x, FAR_PAYS.y, clampf(inverse_lerp(FAR_OFF.x, FAR_OFF.y, way), 0.0, 1.0)) / 5.0) * 5
	for key: String in d: # a saved game only knows numbers with a point, so a fresh note has them too
		if d[key] is int and not key in ["id", "pays", "seed"]:
			d[key] = float(d[key])
		elif d[key] is Array:
			d[key] = (d[key] as Array).map(func(one: Variant) -> Variant: return float(one) if one is int else one)
	return d


## A number for a note that a twist writes itself.
func next_id() -> int:
	_next_id += 1
	return _next_id - 1


func take(which: int, _who: Player = null) -> bool:
	if current or which < 0 or which >= offers.size():
		return false
	var d := offers[which]
	offers.remove_at(which)
	_take_on(d)
	return true


## The note on the harbour desk.
func take_desk(_who: Player = null) -> bool:
	if current or desk.is_empty():
		return false
	var d := desk
	desk = {}
	_take_on(d)
	return true


func _take_on(d: Dictionary) -> void:
	_last = "%s %s" % [d.kind, d.twist]
	_put_on(d)
	taken_on.emit(current)
	board_changed.emit()
	world.saves.soon()


func _put_on(d: Dictionary) -> void:
	current = script_for("job", d.kind).new()
	current.name = "Job"
	current.offer = d
	current.jobs = self
	current.world = world
	current.site = where(d)
	var twist := script_for("twist", d.twist) if d.twist != "" else null
	if twist:
		current.twist = twist.new()
		current.twist.name = "Twist"
		current.twist.job = current
		current.add_child(current.twist)
	add_child(current)
	current.moved_on.connect(func() -> void: moved_on.emit(current))
	current.begin()
	if current.twist:
		current.twist.begin()


## Where a note sends you: a name in Places, or its own [x, z].
static func where(d: Dictionary) -> Vector3:
	var w: Variant = d.get("where")
	if w is Array and (w as Array).size() >= 2:
		return Vector3(float(w[0]), 0.0, float(w[1]))
	var at: Vector2 = Places.ALL.get(StringName(str(w)), Places.ALL[&"rocks"]).at
	return Vector3(at.x, 0.0, at.y)


# ---------------------------------------------------------------- the one you have

## Where to go now, after the twist has had its say. INF for nowhere.
func mark() -> Vector3:
	if current == null:
		return errand.call(&"mark") if is_instance_valid(errand) else Vector3.INF
	var at := current.mark()
	return current.twist.mark(at) if current.twist else at


func words(who: Player) -> String:
	if current == null:
		return errand.call(&"words", who) if is_instance_valid(errand) else ""
	var line := current.words(who)
	return current.twist.words(line, who) if current.twist else line


func options_for(resident: StringName, who: Player) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if current:
		out.append_array(current.options_for(resident, who))
		if current.twist:
			out = current.twist.rework(out, resident, who)
			out.append_array(current.twist.options_for(resident, who))
	elif resident == &"marrow" and Town.of(self).bridge_is_open() and not desk.is_empty():
		out.append({"say": "Is there a note on your desk?", "do": func() -> void: BoardPage.open_for(who, null, true)})
	return out


## The hour a bunk should wake them at, because the job they have waits for it. -1 when it makes no difference.
func wake_at() -> float:
	if current == null:
		return -1.0
	return maxf(current.wake_at(), current.twist.wake_at() if current.twist else -1.0)


## Everything that has to do with the job, for the compass and the chart: [{"at", "what"}]. The first is the mark itself.
func marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var at := mark()
	if at.is_finite():
		out.append({"at": at, "what": &"job"})
	var other := current.twist.other_mark() if current and current.twist else Vector3.INF
	if other.is_finite():
		out.append({"at": other, "what": &"other"})
	return out


## Does the job you have on send you to this one now, to be paid or to show them something?
func leads_to(resident: StringName) -> bool:
	if current == null or current.step != &"back":
		return false
	return StringName(str(current.offer.get("from", ""))) == resident or (current.twist != null and current.twist.leads_to(resident))


## Something about it has changed: save it and show it.
func changed() -> void:
	moved_on.emit(current)
	world.saves.soon()


## Done, and paid. "share" is for when you get less, or more, than the note said.
func finish(_who: Player = null, share := 1.0) -> void:
	if current == null:
		return
	var job := current
	var next := {}
	if job.twist:
		share = job.twist.pays(share)
		next = job.twist.what_next()
	var pay := roundi(int(job.offer.pays) * share)
	var kind := StringName(job.offer.kind)
	_put_down()
	if pay > 0:
		Crew.of(self).earn(pay)
	if KINDS.has(kind) and not job.offer.get("second", false): # the second load of a job is not another job
		done[kind] = done.get(kind, 0) + 1
		var town := Town.of(self)
		if town:
			town.did_a_job(kind)
	finished.emit(job, pay)
	job.queue_free()
	if not next.is_empty():
		_put_on(next)
		taken_on.emit(current)
	world.saves.soon()


func fail(why: String) -> void:
	if current == null:
		return
	var job := current
	_put_down()
	failed.emit(job, why)
	for who in world.players: # or it would be gone without a word
		who.say(why, 6.0)
	job.queue_free()
	world.saves.soon()


## They have had enough of it. Nobody minds, but the note is gone.
func give_up() -> void:
	fail("You let it go")


func _put_down() -> void:
	var job := current
	if job.twist:
		job.twist.clear_up()
	job.clear_up()
	current = null


## Where a resident or the board is, or the middle of the town while that isn't known.
func place_of(resident: StringName) -> Vector3:
	for n in get_tree().get_nodes_in_group(&"town_spots"):
		if n.has_method(&"place_of"):
			var at: Vector3 = n.call(&"place_of", resident)
			if at != Vector3.INF:
				return at
	var called := String(resident).to_pascal_case()
	for title: String in ([called + "_night", called] if Weather.is_night() else [called]): # the marks in the town say where they usually are
		var at := spot(StringName(title)).origin
		if at.is_finite() and _has_spot(title):
			return at
	var town: Vector2 = Places.ALL[&"town"].at
	return Vector3(town.x, 0.0, town.y)


func _has_spot(called: String) -> bool:
	var town := get_tree().get_first_node_in_group(&"town_place")
	return town != null and (not town.has_method(&"has_spot") or town.call(&"has_spot", called))


## A spot in the town by its name, such as &"DropOff". Not finite while there is no town.
func spot(called: StringName) -> Transform3D:
	var town := get_tree().get_first_node_in_group(&"town_place")
	return town.call(&"spot", String(called)) if town else Transform3D(Basis.IDENTITY, Vector3.INF)


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	var out := {"offers": offers.duplicate(true), "desk": desk.duplicate(true), "done": done.duplicate(), "dealt_on": dealt_on, "night_on": night_on, "next_id": _next_id, "last": _last}
	if current:
		out.job = {"offer": current.offer.duplicate(true), "step": String(current.step), "is_there": current.is_there, "has_it": current.has_it,
			"own": current.pack(), "twist": current.twist.pack() if current.twist else {}}
	return out


func unpack(d: Dictionary) -> void:
	if current:
		var old := current
		_put_down()
		old.queue_free()
	offers.clear()
	for one: Variant in Saves.list(d, "offers"):
		if one is Dictionary and _is_good(one) and offers.size() < NOTES:
			offers.append(one)
	desk = Saves.part(d, "desk")
	if not desk.is_empty() and not _is_good(desk):
		desk = {}
	done.clear()
	for kind in KINDS:
		var n := int(Saves.number(Saves.part(d, "done"), kind, 0, 0, 1e5))
		if n > 0:
			done[kind] = n
	dealt_on = int(Saves.number(d, "dealt_on", -1, -1, 1e6))
	night_on = int(Saves.number(d, "night_on", -1, -1, 1e6))
	_next_id = int(Saves.number(d, "next_id", 1, 1, 1e9))
	_last = Saves.word(d, "last")
	var job := Saves.part(d, "job")
	var note := Saves.part(job, "offer")
	if not note.is_empty() and _is_good(note):
		_put_on(note)
		var step := StringName(Saves.word(job, "step"))
		current.step = step if Job.STEPS.has(step) else &"out"
		current.is_there = Saves.yes(job, "is_there")
		current.has_it = Saves.yes(job, "has_it")
		current.unpack(Saves.part(job, "own"))
		if current and current.twist:
			current.twist.unpack(Saves.part(job, "twist"))


## A note from a file that can't be trusted: is it one we could have written?
func _is_good(d: Dictionary) -> bool:
	for key: String in ["kind", "twist", "from", "title", "says"]:
		if not d.get(key) is String:
			return false
	for key: String in ["id", "pays", "seed"]:
		if not (d.get(key) is float or d.get(key) is int):
			return false
	if (not KINDS.has(StringName(d.kind)) and d.kind != "rest") or script_for("job", d.kind) == null or (d.twist != "" and script_for("twist", d.twist) == null):
		return false
	d.id = int(d.id)
	d.pays = clampi(int(d.pays), 0, 2000)
	d.seed = int(d.seed)
	return d.get("where") is String or (d.get("where") is Array and (d.where as Array).size() >= 2 and (d.where as Array).all(func(n: Variant) -> bool: return n is float or n is int))
