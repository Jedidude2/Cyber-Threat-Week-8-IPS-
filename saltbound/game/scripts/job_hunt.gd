extends Job
## Hunt: an animal that has a name in the harbour. Find what it has left behind, draw it out with the right bait at the hour when
## it hunts, and have it out with it, from the raft or in the water. Each of the three goes about it in its own way and each
## ends in its own way: see old_rags.gd, carpenter.gd and lamplighter.gd. What you bring back is for the cabinet.

const READY := true
const CLUES := 3 ## things you have to know before you can draw it out. Asking somebody in the town counts as one
const NEAR_BAIT := 38.0 ## metres: somebody has to be this close to the bait
const COMES_IN := Vector2(11.0, 17.0) ## seconds from the bait going in until something comes
const ORDER: Array[StringName] = [&"rags", &"lamplighter", &"carpenter"]

const BEASTS: Dictionary[StringName, Dictionary] = {
	&"rags": {"name": "Old Rags", "scene": "old_rags", "where": &"pump", "hours": Vector2(16.0, 8.0), "bait": &"bait_tub", "trophy": &"harpoon", "she": "She", "her": "her",
		"says": "Tiger shark, big as a skiff, with a fin like a torn flag. She has had two of my buoys and a good bucket. Get her off the pump platform.",
		"signs": ["board", "buoy", "turtle"],
		"tells": ["Half a metre from one side of the bite to the other. That is no small shark", "Pulled under and let go again. The teeth are like the edge of a saw, so it is a tiger shark",
			"An old bite, healed over. It got away because it dived. She comes up from below"],
		"plan": "Throw the tub in at the mark, over deep water", "hour": "She hunts from four in the afternoon until morning",
		"won": "The old harpoon is out. She sinks away, and she has no reason to come back", "over": "Old Rags is gone, and nobody had to kill her. This was in her side"},
	&"lamplighter": {"name": "The Lamplighter", "scene": "lamplighter", "where": &"light", "hours": Vector2(17.5, 6.5), "bait": &"bait_plate", "trophy": &"jaw", "she": "He", "her": "him",
		"says": "Barracuda as long as a man. He has moved into the drowned light and goes for anything that shines. Lost a watch and nearly the hand.",
		"signs": ["lure", "lamp", "shoal"],
		"tells": ["Steel wire, bitten through. Only a barracuda goes for a thing like that, because it shines", "Tooth marks on the brass. He took it for a fish. He wants whatever flashes in the dark",
			"They hug the wall and none of them looks out to sea. He hangs out there, where the shade begins"],
		"plan": "Hang the bright plate in the water at the mark", "hour": "He hunts from dusk until dawn",
		"won": "That was the Lamplighter. His jaw is for the cabinet, and there is a good meal in the rest", "over": "The Lamplighter is out. Here is his jaw, spoon and all"},
	&"carpenter": {"name": "The Carpenter", "scene": "carpenter", "where": &"vanishing", "hours": Vector2(15.0, 21.0), "bait": &"bait_ticker", "trophy": &"tag", "she": "He", "her": "him",
		"says": "Hammerhead, six metres. He follows the rays, and where he hunts nobody dares to wade. Put a tag on him, so we know where he is. Don't kill him.",
		"signs": ["dent", "spines", "ray"],
		"tells": ["A dent in the sand as wide as a door. He holds rays down with that head", "Ray spines, broken off short. He has a beard of them by now and doesn't mind",
			"It is dug in up to the eyes and doesn't move. He hears their hearts through the sand. Something that ticks would bring him"],
		"plan": "Drop the ticker at the mark, where the sand is", "hour": "He hunts from three in the afternoon until dark",
		"won": "Number one is on his fin. He swims off as if nothing had happened", "over": "The Carpenter wears tag number one. This is the other half"},
}

## What people in the town have to say about them.
const TALK: Dictionary[StringName, Dictionary] = {
	&"rags": {&"nan": "Throw out fish scraps and she's there by dark. I stopped doing it.", &"tug": "That harpoon in her side has been there since before my time. I would be cross too.",
		&"pip": "She goes round and round first. When you can't see her any more, that's when you move.", &"marrow": "She has never touched the town. The platform I can't spare.", &"cutter": "She swallowed a number plate once. I'd pay for that."},
	&"lamplighter": {&"nan": "I lost a ladle to him. A good one, polished.", &"tug": "He comes dead straight. Can't turn once he goes. I'd stand aside and hit him after.",
		&"pip": "He jumped right over a boat last week! Everybody lay down flat.", &"marrow": "Take off your rings before you put a hand in that water.", &"cutter": "He has a spoon on his lip. Watch for it to flash."},
	&"carpenter": {&"nan": "The rays come in close to shore when he is about. That is how you know.", &"tug": "I'll lend you floats. Every spear that holds drags one along, and he tires.",
		&"pip": "He swims on his side! Nobody believed me until they saw it.", &"marrow": "I want him marked, not dead. Without him the rays eat every clam on the banks.", &"cutter": "He won't look at you twice, until you hurt him."},
}

var goods: Array[Node3D] = [] ## what you bring back, once you have it
var part := &"tracks" ## then &"draw", &"fight" and &"won"
var beast: NamedBeast = null
var wounds := 0
var read: Array[int] = [] ## numbers of the signs somebody has looked at
var asked := false ## somebody in the town has told them something

var _d: Dictionary
var _signs: Array[HuntSign] = []
var _spot := Vector3.INF # where it can be drawn out
var _bait: BeastBait = null
var _given := false # they have had the bait
var _without := 0.0
var _drawn := 0.0
var _comes := 14.0
var _hushed := false
var _first := true


static func make_offer(d: Dictionary, luck: RandomNumberGenerator, from: Jobs) -> void:
	var tales := Tales.of(from)
	var least := 1e6
	for what in ORDER:
		least = minf(least, tales.beaten.get(what, 0) if tales else 0)
	var some := ORDER.filter(func(what: StringName) -> bool: return (tales.beaten.get(what, 0) if tales else 0) <= least)
	var what: StringName = some[luck.randi() % some.size()]
	var b := BEASTS[what]
	d.beast = String(what)
	d.where = String(b.where)
	d.title = String(b.name) if least < 1.0 else "%s is back" % b.name
	d.says = String(b.says)
	if d.get("from") == "marrow" and Town.of(from) and not Town.of(from).bridge_is_open(): # she doesn't see strangers
		d.from = "tug"


func begin() -> void:
	_d = BEASTS[_what()]
	_comes = randf_range(COMES_IN.x, COMES_IN.y)


func _what() -> StringName:
	var what := StringName(str(offer.get("beast", "rags")))
	return what if BEASTS.has(what) else &"rags"


# ---------------------------------------------------------------- all the time

func tick(delta: float) -> void:
	if _first: # the sea bed is there by now
		_first = false
		_spot = find_water(_what(), site)
		if part == &"tracks":
			_lay_the_signs()
	if step == &"out" and is_there:
		step_to(&"work")
	if step == &"back":
		_mind_what_you_won()
		return
	_mind_the_bait(delta)
	match part:
		&"tracks":
			if clues() >= CLUES:
				_know_enough()
		&"draw":
			_wait_for_it(delta)
		&"fight":
			if not is_instance_valid(beast) or beast.is_away():
				part = &"draw"
				_drawn = 0.0
				jobs.changed()


func clues() -> int:
	return read.size() + int(asked)


# ---------------------------------------------------------------- one: what it has left behind

## Three things, spread round the place it lives at, the same for the same note.
func _lay_the_signs() -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = int(offer.get("seed", 1))
	var wide: float = Places.ALL[_d.where].wide
	var a := luck.randf() * TAU
	for i in 3:
		var path := "res://scenes/jobs/sign_%s.tscn" % _d.signs[i]
		var s := (load(path) as PackedScene).instantiate() as HuntSign
		s.job = self
		s.number = i
		s.read = read.has(i)
		add_child(s)
		_signs.append(s)
		var at := site
		var fair := Vector3.INF # deep enough, if nothing better turns up
		for k in 14:
			var out := Vector2.from_angle(a + i * TAU / 3.0 + luck.randf_range(-0.4, 0.4) + k * 0.6) * (wide + luck.randf_range(9.0, 17.0))
			at = site + Vector3(out.x, 0.0, out.y)
			var low := _low(at)
			if low < (-1.6 if s.floats else -2.0) and (s.floats or low > -11.5):
				if _is_open(at, 0.0 if s.floats else low + 2.0, 3.4 if s.swims > 0.0 else 1.7):
					fair = at
					break
				if not fair.is_finite():
					fair = at
		s.rotation.y = luck.randf() * TAU
		s.put(fair if fair.is_finite() else at)


## Can you swim up to a thing here from every side?
func _is_open(at: Vector3, high: float, wide: float) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = wide
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	ask.transform.origin = Vector3(at.x, high + (0.0 if high < 0.0 else -0.4), at.z)
	ask.collision_mask = 1
	return world.ship.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty()


## Somebody has had a look at one of them.
func look_at_sign(s: HuntSign, who: Player) -> void:
	who.say(_d.tells[s.number], 7.0)
	who.sounds.play("page", -16.0)
	who.controls.rumble(0.1, 0.15, 0.1)
	if not s.read:
		s.read = true
		read.append(s.number)
		jobs.changed()


func _know_enough() -> void:
	part = &"draw"
	_drawn = 0.0
	tell_all("That is enough to go on. %s.\n%s." % [_d.hour, _d.plan], 8.0)
	jobs.changed()


# ---------------------------------------------------------------- two: the right place, the right hour and the right bait

## It is put on your raft when you take the job, and again if the sea has taken it.
func _mind_the_bait(delta: float) -> void:
	if not is_instance_valid(_bait) or _bait.is_queued_for_deletion():
		_bait = BeastBait.for_note(self, int(offer.id))
	if _bait:
		_without = 0.0
		return
	_without += delta
	if _without < (0.3 if not _given else 4.0):
		return
	_without = 0.0
	var ship := world.ship
	var at := Transform3D(Basis.IDENTITY, Deck.centre_of(ship.deck.clear_cell()))
	_bait = Loose.of(self).drop(_d.bait, ship.global_transform * at, Vector3.ZERO, {"wanted_by": int(offer.id)}) as BeastBait
	_bait.global_transform = ship.global_transform * at.translated(Vector3.UP * (_bait.size.y * 0.5 + 0.01))
	_bait.settle_on(ship)
	if _given:
		tell_all("The sea has your %s. There is another on the raft" % _bait.title, 5.0)
	else:
		tell_all("There is a %s on your raft. You will need it for %s" % [_bait.title, _d.name], 6.0)
	_given = true


## Is this the time of day it hunts at?
func is_its_hour() -> bool:
	var h: Vector2 = _d.hours
	return Weather.hour > h.x or Weather.hour < h.y if h.x > h.y else Weather.hour > h.x and Weather.hour < h.y


func _wait_for_it(delta: float) -> void:
	if _bait == null or not _bait.is_out() or not is_its_hour() or not _is_good_water(_bait.global_position):
		_drawn = 0.0
		return
	var who := nearest(_bait.global_position)
	if who == null or who.global_position.distance_to(_bait.global_position) > NEAR_BAIT:
		return
	if twist and not twist.allows(who):
		if Engine.get_physics_frames() % 60 == 0:
			who.hint(twist.why_not())
		return
	_drawn += delta
	if _drawn > 4.0 and not _hushed:
		_hushed = true
		if Birds.of(self):
			Birds.of(self).startle(_bait.global_position, 60.0)
		tell_all("It has gone quiet. Even the gulls have left", 5.0)
	if _drawn > _comes:
		_send_for_it(who)


## Near enough to where it lives, and deep enough for it.
func _is_good_water(at: Vector3) -> bool:
	return Vector2(at.x - _spot.x, at.z - _spot.z).length() < 34.0 and _low(at) < -3.0


func _send_for_it(who: Player) -> void:
	if not is_instance_valid(beast):
		beast = (load("res://scenes/jobs/%s.tscn" % _d.scene) as PackedScene).instantiate() as NamedBeast
		add_child(beast)
		beast.was_hit.connect(_on_hit)
		beast.learned.connect(_on_learned)
		beast.worn_out.connect(func() -> void: tell_all(beast.words(world.players[0]), 6.0))
		beast.ended.connect(_on_ended)
	beast.wounds = wounds
	beast.ground = _spot
	if beast.come_to(_bait, who):
		part = &"fight"
		_hushed = false
		jobs.changed()
	else:
		_drawn = 0.0


# ---------------------------------------------------------------- three: the fight

func _on_hit(who: Player, left: int) -> void:
	wounds = beast.wounds
	if left > 0:
		who.say(["", "One more and %s is done" % String(_d.she).to_lower(), "%s is getting tired" % _d.she].get(left) if left < 3 else "That went in. %s breaks off" % _d.she, 2.5)
	jobs.changed()


func _on_learned(act: int) -> void:
	tell_all("%s has learned something. %s" % [_d.name, "Watch the water under you" if act == 1 else "Now anything can happen"], 5.0)


func _on_ended(who: Player) -> void:
	part = &"won"
	wounds = 0
	if Tales.of(self):
		Tales.of(self).beat(_what())
	var at := Transform3D(Basis.IDENTITY, who.camera.global_position - who.camera.global_basis.z * 0.6)
	var won := Loose.of(self).drop(StringName("trophy_" + String(_d.trophy)), at, Vector3.ZERO, {"wanted_by": int(offer.id)}) as Trophy
	goods.assign([won])
	if who.carrying == null:
		who.take_up(won)
	if who.carrying != won and is_instance_valid(world.ship): # no hand free, or still climbing out of the water: it lands on the raft
		won.let_go(world.ship.global_transform * Transform3D(Basis.IDENTITY, Deck.centre_of(world.ship.deck.clear_cell()) + Vector3.UP * 0.6), Vector3.ZERO)
	if _what() == &"lamplighter":
		who.pockets.add_all({&"raw_fish": 4}, true)
	who.sounds.play("done", -12.0)
	tell_all(_d.won, 8.0)
	has_got()
	step_to(&"back")


## After a saved game it is lying about somewhere.
func _mind_what_you_won() -> void:
	goods = goods.filter(func(g: Variant) -> bool: return is_instance_valid(g) and not g.is_queued_for_deletion())
	if goods.is_empty():
		var won := Trophy.for_note(self, int(offer.id))
		if won:
			goods.assign([won])


# ---------------------------------------------------------------- where the water is right

func _low(at: Vector3) -> float:
	var all := Dangers.of(self)
	return all.ground_at(at) if all else -11.0


## A place to draw it out: deep for the tiger shark, sand not too far down for the hammerhead, close to the wall for the barracuda.
func find_water(what: StringName, middle: Vector3) -> Vector3:
	var wide: float = Places.ALL[BEASTS[what].where].wide
	var best := middle + Vector3(wide + 20.0, 0.0, 0.0)
	var most := -1e6
	for i in 16:
		var out := Vector2.from_angle(TAU * i / 16.0 + 0.4)
		for far: float in ([22.0, 32.0] if what == &"rags" else ([7.0, 10.0] if what == &"lamplighter" else [8.0, 14.0, 20.0, 27.0])):
			var p := middle + Vector3(out.x, 0.0, out.y) * (wide + far)
			var low := _low(p)
			if low > -4.0 or Dangers.is_town_water(p, 20.0):
				continue
			var score := -low if what != &"carpenter" else 8.0 - absf(-low - 6.0)
			for q in 6: # room to swim all round
				var near := Vector2.from_angle(TAU * q / 6.0) * 11.0
				score -= 1.2 if _low(p + Vector3(near.x, 0.0, near.y)) > -3.0 else 0.0
			score -= far * 0.02
			if score > most:
				most = score
				best = p
	return best


# ---------------------------------------------------------------- what to do now

func mark() -> Vector3:
	if step == &"back":
		if not goods.is_empty() and not _have_it():
			return goods[0].global_position
		return pays_at()
	if step == &"out":
		return site
	if part == &"tracks":
		var best := site
		var least := 1e6
		for s in _signs:
			if is_instance_valid(s) and not s.read and how_far(s.global_position) < least:
				least = how_far(s.global_position)
				best = s.global_position
		return best
	if is_instance_valid(_bait) and _bait.is_out() and _is_good_water(_bait.global_position):
		return _bait.global_position
	return _spot if _spot.is_finite() else site


## Is what you won with you, or on your raft?
func _have_it() -> bool:
	if goods.is_empty() or not is_instance_valid(goods[0]):
		return false
	var it := goods[0] as Carried
	return it.state == Carried.State.HELD or it.aboard != null


func words(who: Player) -> String:
	var place := String(Places.ALL[_d.where].name)
	place = place.left(1).to_lower() + place.substr(1)
	if step == &"back":
		if not _have_it() and not goods.is_empty():
			return "Pick up %s\nThe mark shows where it is" % (goods[0] as Trophy).title
		return "Go back to %s\nTake %s along" % [JobNote.name_of(StringName(offer.from)), (goods[0] as Trophy).title if not goods.is_empty() else "what you have"]
	if part == &"tracks":
		if step == &"out":
			return "Look for %s at %s\nPeople in the town may know something too" % [_d.name, place]
		return "Look for signs of %s\nYou know %d of %d things" % [_d.name, clues(), CLUES]
	if part == &"fight" and is_instance_valid(beast):
		return "%s, %s\n%s" % [_d.name, ["fresh", "hurt", "angry"][beast.act] if beast.doing != &"worn" else "beaten", beast.words(who)]
	if not is_its_hour():
		return "Wait for %s\n%s. A bunk passes the time" % [_d.name, _d.hour]
	if is_instance_valid(_bait) and _bait.is_out():
		if not _is_good_water(_bait.global_position):
			return "Take the %s to the mark\nNothing will come for it here" % _bait.title
		return "Stay close to the %s\nGet a spear ready" % _bait.title
	return "Draw %s out\n%s" % [_d.name, _d.plan]


func hands_over() -> String:
	return _d.over


func options_for(resident: StringName, who: Player) -> Array[Dictionary]:
	if step == &"back":
		if resident != StringName(offer.get("from", "")):
			return []
		if goods.is_empty() or not _is_near_town(goods[0]):
			return [{"say": "%s is gone, but I have nothing to show for it" % _d.name, "do": func() -> void: jobs.finish(who, 0.6), "first": true, "answer": "Then I'll have to take your word for it. Part of the money, for your word."}]
		return [{"say": hands_over(), "do": func() -> void: _be_paid(who), "first": true, "answer": "So it's true. Keep that. It belongs in a cabinet."}]
	if part == &"tracks" and TALK[_what()].has(resident):
		return [{"say": "What do you know about %s?" % _d.name, "do": _be_told, "answer": TALK[_what()][resident]}]
	return []


func _is_near_town(what: Node3D) -> bool:
	return is_instance_valid(what) and what.global_position.distance_to(pays_at()) < 180.0


func _be_told() -> void:
	if not asked:
		asked = true
		jobs.changed()


func _be_paid(who: Player) -> void:
	for g in goods:
		if g is Trophy:
			(g as Trophy).wanted_by = 0
	jobs.finish(who)


func clear_up() -> void:
	if is_instance_valid(beast):
		beast.leave(0.0)
	var bait := BeastBait.for_note(self, int(offer.id))
	if bait:
		if bait.holder:
			bait.holder.hand_over()
		bait.queue_free()


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	return {"part": String(part), "wounds": wounds, "read": read.duplicate(), "asked": asked, "given": _given}


func unpack(d: Dictionary) -> void:
	var was := StringName(Saves.word(d, "part"))
	part = was if was in [&"tracks", &"draw", &"won"] else (&"draw" if was == &"fight" else &"tracks") # it goes off while the game is closed
	wounds = int(Saves.number(d, "wounds", 0, 0, 20))
	asked = Saves.yes(d, "asked")
	_given = Saves.yes(d, "given")
	read.clear()
	for n: Variant in Saves.list(d, "read"):
		if (n is float or n is int) and int(n) in [0, 1, 2] and not read.has(int(n)):
			read.append(int(n))
