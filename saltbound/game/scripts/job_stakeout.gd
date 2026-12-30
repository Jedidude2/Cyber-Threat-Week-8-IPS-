extends Job
## Stakeout: something goes missing from the lockers on the dock, night after night. Sit behind a crate in the dark, keep still,
## and don't jump up for the cat. When somebody has their hand in a locker, be quick. There are two ways off the dock, so two people
## do better than one. And when you have them by the collar you have to choose.

const READY := true
const DARK := Vector2(20.0, 4.5) ## the hours when it can happen
const SITS := 1.3 ## metres from a hiding spot
const STILL := 0.5 ## metres a second
const QUIET_FIRST := Vector2(9.0, 13.0) ## seconds before the first thing stirs
const BETWEEN := Vector2(9.0, 14.0) ## and between one and the next, while nobody walks about
const TRIES := 3 ## times they come back before they have had enough of this dock

const WHAT: Array[Dictionary] = [
	{"from": "nan", "title": "Mangoes with legs", "inside": "dried mangoes", "says": "Three nights running a bag of dried mangoes has walked off from my locker at the end dock. Mangoes don't walk. Sit there tonight and see who does."},
	{"from": "nan", "title": "My good knives", "inside": "kitchen knives", "says": "Two of my good knives are gone, and the third will be tonight. End dock, my locker. Hide, keep still, and don't frighten them off too soon."},
	{"from": "tug", "title": "Spark plugs", "inside": "spark plugs", "says": "Somebody helps himself to my spark plugs. End dock, after eight. Wait until he has his hand in the locker. Before that he is only out for a walk."},
	{"from": "tug", "title": "Copper going missing", "inside": "copper wire", "says": "I am missing forty metres of copper wire. That is not a mistake, that is a customer. Sit on the end dock tonight and send him to me."},
]
## Who it turns out to be, and what they say for themselves.
const WHO: Array[Dictionary] = [
	{"name": "a deckhand off the grey trawler", "says": "My boat is laid up and nobody pays me. I was going to put it back. Most of it.",
		"look": {"body": &"a", "skin": Color(0.72, 0.50, 0.38), "hair": Color(0.20, 0.13, 0.09), "shirt": Color(0.16, 0.20, 0.24), "leather": Color(0.22, 0.18, 0.16), "trousers": Color(0.14, 0.15, 0.18)}},
	{"name": "a girl from the outer boats", "says": "It's for my brother. He is ill, and medicine costs more than we have.",
		"look": {"body": &"b", "skin": Color(0.86, 0.64, 0.50), "hair": Color(0.45, 0.24, 0.12), "shirt": Color(0.24, 0.16, 0.20), "leather": Color(0.30, 0.22, 0.16), "trousers": Color(0.18, 0.20, 0.24)}},
	{"name": "an old cook without a kitchen", "says": "Forty years I cooked for this town. Now they won't even look at me. Go on, then.",
		"look": {"body": &"a", "skin": Color(0.88, 0.68, 0.56), "hair": Color(0.70, 0.69, 0.66), "shirt": Color(0.26, 0.24, 0.20), "leather": Color(0.25, 0.20, 0.16), "trousers": Color(0.20, 0.19, 0.18)}},
]

var goods: Array[Node3D] = [] ## what they were after, once you have it back
var part := &"wait" ## then &"thief" once they are on the dock, &"choice", and &"won"
var clock := 0.0 ## seconds of keeping still so far tonight
var tries := 0 ## times they got away
var thief: Thief = null
var chose := &"" ## &"over" or &"go"

var _hides: Array[Vector3] = []
var _lockers: Array[Transform3D] = []
var _plan: Array[Dictionary] = []
var _busy: Node3D = null # the cat, the drunk or the watch, whoever is about
var _hiding: Array[Player] = []
var _luck := RandomNumberGenerator.new()
var _what: Dictionary
var _who: Dictionary
var _told_wait := false
var _up := 0.0 # seconds since anybody was hidden
var _until_heart := 0.0


static func make_offer(d: Dictionary, luck: RandomNumberGenerator, _from: Jobs) -> void:
	var some := WHAT.filter(func(w: Dictionary) -> bool: return w.from == d.from)
	if some.is_empty():
		some = WHAT
	var w: Dictionary = some[luck.randi() % some.size()]
	d.from = w.from
	d.title = w.title
	d.says = w.says
	d.inside = w.inside
	d.where = "town"


func begin() -> void:
	_luck.seed = int(offer.get("seed", 1))
	_what = WHAT[0]
	for w in WHAT:
		if w.title == offer.get("title"):
			_what = w
	_who = WHO[_luck.randi() % WHO.size()]
	site = _spot(&"Hide_2")
	_find_the_dock()


func _spot(called: StringName) -> Vector3:
	var at := jobs.spot(called).origin
	return at if at.is_finite() else site


func _find_the_dock() -> void:
	_hides.clear()
	_lockers.clear()
	for i in 3:
		_hides.append(_spot(StringName("Hide_%d" % (i + 1))))
		_lockers.append(jobs.spot(StringName("Locker_%d" % (i + 1))))


func is_dark() -> bool:
	return Weather.hour > DARK.x or Weather.hour < DARK.y


## A bunk makes the day go by.
func wake_at() -> float:
	return -1.0 if is_dark() or step == &"back" else DARK.x + 0.1


# ---------------------------------------------------------------- all the time

func tick(delta: float) -> void:
	if step == &"out" and is_there:
		step_to(&"work")
	if step == &"back":
		_mind_the_goods()
		return
	if step != &"work":
		return
	_see_who_hides()
	match part:
		&"wait": _wait(delta)
		&"thief": _watch_the_thief(delta)
		&"choice":
			if not is_instance_valid(thief):
				_on_chosen(&"go", nearest(site))


func _see_who_hides() -> void:
	_hiding.clear()
	for who in world.players:
		if who.needs.health > 0.0 and hide_of(who) >= 0 and who.crouching:
			_hiding.append(who)
			if not who.kept_down:
				who.kept_down = true # nobody can hold a button for three minutes
			elif who.controls.take(&"crouch") or who.controls.take(&"jump") or who.controls.held(&"sprint"):
				who.kept_down = false
		else:
			who.kept_down = false


## The hiding spot somebody is at, or -1.
func hide_of(who: Player) -> int:
	for i in _hides.size():
		var off := _hides[i] - who.global_position
		if Vector2(off.x, off.z).length() < SITS and absf(off.y) < 1.6:
			return i
	return -1


func _is_still(who: Player) -> bool:
	return Vector2(who.velocity.x, who.velocity.z).length() < STILL and not Thief.has_light(who)


# ---------------------------------------------------------------- one: sitting in the dark

## What will stir tonight, and when. The order is different for each note, and for each try.
func _make_a_plan() -> void:
	_plan.clear()
	var kinds: Array[StringName] = [&"cat", &"drunk", &"watch"]
	for i in kinds.size(): # shuffled the same way for the same note
		var k := _luck.randi() % kinds.size()
		var was := kinds[i]
		kinds[i] = kinds[k]
		kinds[k] = was
	var at := _luck.randf_range(QUIET_FIRST.x, QUIET_FIRST.y)
	for i in (2 if tries == 0 else 1): # each of them takes a good half minute
		_plan.append({"at": at, "do": kinds[i]})
		at += _luck.randf_range(BETWEEN.x, BETWEEN.y)
	_plan.append({"at": at, "do": &"thief"})


func _wait(delta: float) -> void:
	if not is_dark():
		return
	if twist and not _hiding.is_empty() and not twist.allows(_hiding[0]):
		_hiding[0].hint(twist.why_not())
		return
	if _hiding.is_empty():
		_up += delta
		if _up > 25.0 and clock > 0.0 and not _told_wait: # nobody will come while people walk about here
			_told_wait = true
			tell_all("Nobody will show up while you stand about in the open", 4.0)
		return
	_up = 0.0
	if _plan.is_empty():
		_make_a_plan()
	if clock == 0.0:
		tell_all("Now you wait. Whatever you hear, don't jump up too soon", 5.0)
	if not is_instance_valid(_busy):
		clock += delta
	if not _plan.is_empty() and clock > float(_plan[0].at) and not is_instance_valid(_busy):
		var next: Dictionary = _plan.pop_front()
		match StringName(next.do):
			&"cat": _send_the_cat()
			&"drunk": _send_the_drunk()
			&"watch": _send_the_watch()
			&"thief": _send_the_thief()


func _points(from: Vector3, over: Array[Vector3]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var at := from
	for to in over:
		out.append_array(DockWalker.way_in_town(self, at, to))
		at = to
	return out


## Where somebody stands at a locker.
func _at_locker(i: int) -> Vector3:
	var l := _lockers[i % _lockers.size()]
	return l.origin - l.basis.z * 0.62


func _send_the_cat() -> void:
	var cat := (load("res://scenes/jobs/dock_cat.tscn") as PackedScene).instantiate() as DockCat
	add_child(cat)
	cat.people = world.players
	var from := _spot(&"Thief_4")
	var near := _hides[maxi(hide_of(_hiding[0]), 0)] if not _hiding.is_empty() else _hides[0]
	cat.go([_at_locker(2) + Vector3.UP * 0.0, _at_locker(0), from, near + (from - near).normalized() * 0.8, _spot(&"Thief_3")] as Array[Vector3], 1)
	_busy = cat


func _walker(scene: String, from: Vector3) -> DockWalker:
	var w := (load("res://scenes/jobs/%s.tscn" % scene) as PackedScene).instantiate() as DockWalker
	add_child(w)
	w.stand_at(from)
	_busy = w
	return w


## Somebody who has had one too many. Leans on the lockers, tries to open one with a song, and goes home.
func _send_the_drunk() -> void:
	var from := _way_out(1)
	var w := _walker("dock_drunk", from)
	WorldSounds.play_at(&"accordion", from, -16.0)
	w.walk(_points(from, [_spot(&"Thief_4"), _at_locker(0)]))
	await w.there
	if not is_instance_valid(w):
		return
	w.act = &"lean"
	w.turn_to(_lockers[0].origin)
	WorldSounds.play_at(&"locker_rattle", w.global_position + Vector3.UP * 0.7, -9.0)
	WorldSounds.play_at(&"knock", w.global_position + Vector3.UP * 0.7, -14.0, 1.2)
	await get_tree().create_timer(4.0, false).timeout
	if not is_instance_valid(w):
		return
	tell_all("\"Wrong door. They keep moving my door.\"", 4.0)
	w.act = &"stand"
	w.walk(_points(w.global_position, [_spot(&"Thief_4"), from]))
	await w.there
	if is_instance_valid(w):
		w.queue_free()


## The harbour watch on its round, with a lamp that shines into every corner.
func _send_the_watch() -> void:
	var from := _way_out(1)
	var w := _walker("dock_watch", from)
	w.walk(_points(from, [_spot(&"Thief_4"), _at_locker(1)]))
	await w.there
	if not is_instance_valid(w):
		return
	w.turn_to(w.global_position + Vector3(2.0, 0.0, 2.0))
	await get_tree().create_timer(3.0, false).timeout
	if not is_instance_valid(w):
		return
	var seen := world.players.filter(func(p: Player) -> bool: return p.global_position.distance_to(w.global_position) < 12.0 and not (p in _hiding and _is_still(p)))
	if not seen.is_empty():
		w.turn_to((seen[0] as Player).global_position)
		tell_all("\"Oh, it's you. I heard. Get down then, or nobody will come.\"", 5.0)
	w.walk(_points(w.global_position, [_spot(&"Thief_4"), from]))
	await w.there
	if is_instance_valid(w):
		w.queue_free()


# ---------------------------------------------------------------- two: there is somebody

## The ways off the dock. 0 is the end of the jetty, 1 the way back to the market.
func _way_out(which: int) -> Vector3:
	if which == 0:
		return _spot(&"Thief_6")
	var place := get_tree().get_first_node_in_group(&"town_place")
	if place is Node3D and place.has_method(&"path"): # round the corner and into the dark hold
		return (place as Node3D).to_global(Vector3(-12.0, _spot(&"Thief_4").y - (place as Node3D).global_position.y, 12.0))
	return _spot(&"Thief_1")


func _send_the_thief() -> void:
	part = &"thief"
	thief = (load("res://scenes/jobs/thief.tscn") as PackedScene).instantiate() as Thief
	thief.look = _who.look
	add_child(thief)
	thief.people = world.players
	thief.hides = _hides
	thief.out_by = _run_away
	var from := _way_out(_luck.randi() % 2)
	thief.stand_at(from)
	var first := _luck.randi() % 3
	var second := (first + 1) % 3
	thief.then(&"walk", 0.0, _points(from, [_spot(&"Thief_4")]))
	thief.then(&"look", 3.4)
	thief.then(&"walk", 0.0, _points(_spot(&"Thief_4"), [_at_locker(first)]))
	thief.then(&"look", 1.8)
	thief.then(&"try", 2.8, [], _lockers[first].origin)
	thief.then(&"walk", 0.0, [_at_locker(second)] as Array[Vector3])
	thief.then(&"take", 8.0, [], _lockers[second].origin)
	thief.then(&"look", 1.4)
	thief.then(&"walk", 0.0, _points(_at_locker(second), [_spot(&"Thief_4"), from]), Vector3.INF, 1.7)
	thief.then(&"off")
	thief.at_it.connect(func() -> void: jobs.changed())
	thief.has_it.connect(func() -> void: tell_all("They have it. Now or never!", 3.0))
	thief.bolted.connect(_on_bolted)
	thief.caught.connect(_on_caught)
	thief.away.connect(_on_away)
	WorldSounds.play_at(&"creak", from, -9.0)
	jobs.changed()


## Along the way out that nobody is standing in. The points are measured in the world.
func _run_away() -> Array[Vector3]:
	var best: Array[Vector3] = []
	var most := -1.0
	for i in 2:
		var points := _points(thief.global_position, [_way_out(i)])
		var free := 99.0
		var at := thief.global_position
		for p in points:
			for who in world.players:
				var near := Geometry3D.get_closest_point_to_segment(who.global_position, at, p)
				free = minf(free, near.distance_to(who.global_position))
			at = p
		free += randf() * 0.8
		if free > most:
			most = free
			best = points
	return best


func _watch_the_thief(delta: float) -> void:
	if not is_instance_valid(thief):
		_start_again()
		return
	_until_heart -= delta
	for who in _hiding:
		var far := who.global_position.distance_to(thief.global_position)
		if far < 9.0 and _until_heart <= 0.0:
			_until_heart = lerpf(0.55, 1.1, far / 9.0)
			Feel.play(who, &"heartbeat", clampf(1.0 - far / 11.0, 0.2, 0.9))


func _on_bolted(_by: Player) -> void:
	if thief.loaded or thief.touched:
		tell_all("They have seen you. After them!", 3.0)
	else:
		tell_all("Too soon. They were only looking about", 4.0)
	jobs.changed()


func _on_away() -> void:
	if part != &"thief":
		return
	var had_it := thief.loaded
	thief.queue_free()
	thief = null
	tries += 1
	if tries >= TRIES:
		if Tales.of(self):
			Tales.of(self).got_away += 1
		jobs.fail("They got away for the third time, and they won't be back")
		return
	tell_all("They got away with it. But there is more in those lockers, so they will be back" if had_it else "Gone, with empty hands. They will try again later tonight. Get down again", 6.0)
	_start_again()


func _start_again() -> void:
	part = &"wait"
	clock = 1.0
	_plan.clear()
	_told_wait = false
	jobs.changed()


func _on_caught(who: Player) -> void:
	if not thief.touched: # nothing to hold them for
		who.say("\"What? I'm only out for a walk.\" And you have nothing on them", 5.0)
		thief.send_off(_way_out(1), 2.2)
		return
	part = &"choice"
	for p in world.players:
		p.kept_down = false
	who.sounds.play("done", -14.0)
	tell_all("You have caught %s.\n\"%s\"" % [_who.name, _who.says], 9.0)
	_put_down_the_goods()
	Collar.on(thief, _way_out(1), _way_out(0)).chosen.connect(_on_chosen)
	jobs.changed()


## What they were after lies at their feet.
func _put_down_the_goods() -> void:
	var at := thief.global_transform.translated_local(Vector3(0.55, 0.35, -0.1))
	var c := Loose.of(self).drop(&"cargo_loot", at, Vector3.ZERO, {"wanted_by": int(offer.id)}) as Cargo
	c.wanted_by = int(offer.id)
	_name_the_bag(c)
	goods.assign([c])


func _name_the_bag(c: Cargo) -> void:
	c.inside = String(offer.get("inside", _what.inside))
	c.title = "bag of %s" % c.inside


# ---------------------------------------------------------------- three: what to do with them

func _on_chosen(what: StringName, _who_chose: Player) -> void:
	if part != &"choice":
		return
	chose = what
	part = &"won"
	tell_all("You blow the whistle. The watch will come and get them" if what == &"over" else "\"I won't forget this.\" And they are gone", 5.0)
	has_got()
	step_to(&"back")


func _mind_the_goods() -> void:
	goods = goods.filter(func(g: Variant) -> bool: return is_instance_valid(g) and not g.is_queued_for_deletion())
	if goods.is_empty():
		for c in Cargo.for_note(self, int(offer.id)):
			_name_the_bag(c) # a saved game keeps the bag, and not what it is called
			goods.append(c)


# ---------------------------------------------------------------- what to do now

func mark() -> Vector3:
	if step == &"back":
		if not goods.is_empty() and (goods[0] as Carried).state != Carried.State.HELD and goods[0].global_position.distance_to(pays_at()) > 9.0:
			return goods[0].global_position
		return pays_at()
	if part == &"thief" and is_instance_valid(thief) and thief.doing == &"run":
		return thief.global_position
	if part == &"choice" and is_instance_valid(thief):
		return thief.global_position
	if step == &"work" and _hiding.is_empty() and part == &"wait":
		var best := _hides[0]
		for h in _hides:
			if how_far(h) < how_far(best):
				best = h
		return best
	return site


func words(who: Player) -> String:
	if step == &"back":
		if goods.is_empty():
			return "Go and tell %s\nSay how it went" % JobNote.name_of(StringName(offer.from))
		if (goods[0] as Carried).state != Carried.State.HELD:
			return "Pick up the %s\nIt goes back to %s" % [(goods[0] as Carried).title, JobNote.name_of(StringName(offer.from))]
		return "Take it back to %s\nCarry it over yourself" % JobNote.name_of(StringName(offer.from))
	if step == &"out":
		return "Go to the end dock in the town\nBe there after eight at night"
	match part:
		&"choice":
			return "You have them. What now?\nHand them over, or let them go"
		&"thief":
			if not is_instance_valid(thief):
				return ""
			if thief.doing == &"run":
				return "Stop them!\nGrab them, or get in their way"
			if thief.is_busy() or thief.loaded:
				return "Now! Get them before they are off\nGrab them, or cut off their way"
			if who not in _hiding or not _is_still(who):
				return "Somebody is coming. Get down\nCrouch and keep still"
			return "Somebody is coming\nWait until they have a hand in a locker"
	if not is_dark():
		return "Wait for the dark\nThey come after eight. A bunk passes the time"
	if who not in _hiding:
		return "Hide behind a crate on the dock\nGo to the mark and crouch"
	if not _is_still(who):
		return "Keep still\nWhoever moves is seen"
	if is_instance_valid(_busy):
		return "Is that them?\nLook before you jump"
	return "Watch the lockers\nKeep still and listen"


func hands_over() -> String:
	return "Here is your bag of %s" % offer.get("inside", "things")


func options_for(resident: StringName, who: Player) -> Array[Dictionary]:
	if step != &"back" or resident != StringName(offer.get("from", "")):
		return []
	var near := false
	for g in goods:
		near = near or (is_instance_valid(g) and g.global_position.distance_to(pays_at()) < 12.0)
	if not near and not goods.is_empty():
		return [{"say": "I caught them. Your things are still on the dock", "do": func() -> void: pass, "answer": "Then you know what comes next. Bring them here."}]
	if goods.is_empty():
		return [{"say": "I caught them, but your things are gone", "do": func() -> void: jobs.finish(who, 0.6), "first": true, "answer": "Gone is gone. At least it stops now. Here, part of it."}]
	var answer := "Good. The watch will find them honest work. That's the worst thing they can think of." if chose == &"over" else "You let them go. Hm. Well, it is all here, so I never asked."
	return [{"say": hands_over(), "do": _be_paid.bind(who), "first": true, "answer": answer}]


func _be_paid(who: Player) -> void:
	for g in goods:
		if is_instance_valid(g):
			var c := g as Cargo
			if c.holder:
				c.holder.hand_over()
			c.queue_free()
	goods.clear()
	jobs.finish(who)


func clear_up() -> void:
	for who in world.players:
		who.kept_down = false
	for c in Cargo.for_note(self, int(offer.id)):
		if c.holder:
			c.holder.hand_over()
		c.queue_free()


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	return {"part": "won" if part == &"won" else "wait", "clock": clock, "tries": tries, "chose": String(chose)}


func unpack(d: Dictionary) -> void:
	part = &"won" if Saves.word(d, "part") == "won" else &"wait"
	clock = maxf(Saves.number(d, "clock", 0.0, 0.0, 1e4) - 20.0, 0.0)
	tries = int(Saves.number(d, "tries", 0, 0, 9))
	var c := StringName(Saves.word(d, "chose"))
	chose = c if c in [&"over", &"go"] else &""
