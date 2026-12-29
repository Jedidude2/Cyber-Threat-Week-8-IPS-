class_name Hunt
extends Node3D
## The wild fish. Puts real ones where their kind lives, at the hours they are about, and only ever where nobody can see it
## happen. It also passes on what a fish would notice: noise, blood, and what has gone on in a place lately.
##
##   Hunt.of(node).noise(where, loud)       a splash, a knock on rock, a shot. loud from 0 to 1
##   Hunt.of(node).smell(where, strength)   blood in the water. Goes to every shark that has smell(where, strength)

const KEPT_AS := "hunt"
const MOST := 20 ## wild fish at a time, all over the world
const COMES := 62.0 ## a place is filled once someone is this close to its edge
const GOES := 70.0 ## a fish this far from everybody is taken away
const BLIND := 40.0 ## nobody can see further than this under water
const EVERY := 0.35 ## seconds between putting one in
const BACK_AFTER := 240.0 ## seconds until a place has another one for each that was caught
const FORGETS := 200.0 ## seconds until a frightened place has calmed right down
const TRICK := "Lie still on the bottom and hold your fire. Fish are nosy, and come to look at you"

## How many of each kind go about together, least and most, and how many such lots a place holds.
const MANY: Dictionary[StringName, Vector3i] = {
	&"coral_trout": Vector3i(1, 1, 3), &"red_emperor": Vector3i(2, 3, 1), &"trevally": Vector3i(3, 4, 1), &"barracuda": Vector3i(1, 1, 2),
	&"mahi_mahi": Vector3i(2, 3, 1), &"maori_wrasse": Vector3i(1, 1, 1), &"lionfish": Vector3i(1, 1, 1), &"mandarinfish": Vector3i(1, 1, 1),
	&"blue_tang": Vector3i(3, 4, 1), &"butterflyfish": Vector3i(2, 2, 1), &"moorish_idol": Vector3i(2, 2, 1), &"clownfish": Vector3i(2, 2, 1),
}
const CHANCE: Array[float] = [1.0, 0.75, 0.45, 0.35] ## by how rare it is, see Species
const LAGOON := Vector3(-13.0, 0.0, -33.0)

var told: Array[String] = [] ## what the game has explained already

var _clock := 0.0
var _until := 1.0
var _lists: Dictionary[StringName, Dictionary] = {} # place: {"wants": [{"kind", "many"}], "rolled": when}
var _caught: Array[Dictionary] = [] # {"at": place, "kind", "until": clock}
var _spooked: Dictionary[StringName, float] = {}
var _told_at := -99.0


static func of(node: Node) -> Hunt:
	return node.get_tree().get_first_node_in_group(&"hunt") as Hunt


func _enter_tree() -> void:
	add_to_group(&"hunt")
	add_to_group(&"kept")


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		_listen_to(p)
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is Player:
			_listen_to.call_deferred(n))


## What people do that a fish can hear.
func _listen_to(p: Player) -> void:
	if not is_instance_valid(p) or p.has_meta(&"heard_by_fish"):
		return
	p.set_meta(&"heard_by_fish", true)
	p.splashed.connect(func(speed: float) -> void: noise(p.global_position, clampf(speed / 9.0, 0.25, 1.0)))
	p.needs.breathed_out.connect(_air_from.bind(p))


# ---------------------------------------------------------------- what fish and sharks notice

func noise(where: Vector3, loud: float) -> void:
	for f: WildFish in get_tree().get_nodes_in_group(&"hunted"):
		f.heard(where, loud)


func smell(where: Vector3, strength: float) -> void:
	for n in get_tree().get_nodes_in_group(&"sharks"):
		if n.has_method(&"smell"):
			n.call(&"smell", where, strength)


## Something has happened here, and everything that lives here is more careful for a while.
func spook(place: StringName, how_much: float) -> void:
	_spooked[place] = clampf(spooked(place) + how_much, 0.0, 1.0)


func spooked(place: StringName) -> float:
	return _spooked.get(place, 0.0)


## Explains something once and never again. True if this was the time.
func tell(who: Player, what: String, words: String, seconds := 6.0) -> bool:
	if told.has(what):
		return false
	told.append(what)
	who.say(words, seconds)
	return true


# ---------------------------------------------------------------- who lives where

## How likely this kind is to be about at this hour, from 0 to 1.
static func about_now(kind: StringName, hour: float) -> float:
	match Species.ALL[kind].when as StringName:
		&"day": return 1.0 if hour > 5.3 and hour < 18.9 else 0.0
		&"night": return 1.0 if hour > 19.0 or hour < 5.0 else 0.0
		&"dusk": return 1.0 if (hour > 15.5 and hour < 20.8) or (hour > 4.4 and hour < 8.0) else 0.35
	return 1.0


func _hour() -> float:
	var weather := get_node_or_null(^"/root/Weather")
	return float(weather.get(&"hour")) if weather else 17.0


## Puts together who is here for this visit.
func _roll(place: StringName) -> Dictionary:
	var wants: Array[Dictionary] = []
	for kind in Species.ALL:
		if not (Species.ALL[kind].lives as Array).has(place):
			continue
		var odds := CHANCE[int(Species.ALL[kind].rare)] * about_now(kind, _hour())
		if kind == &"maori_wrasse": # there is only the one, and it is always somewhere on its round
			odds = 0.85 * about_now(kind, _hour())
		var m := MANY[kind]
		for i in m.z:
			if randf() < odds and not _is_caught(place, kind, i):
				wants.append({"kind": kind, "many": randi_range(m.x, m.y), "out": false})
	wants.shuffle()
	return {"wants": wants, "rolled": _clock, "hour": _hour()}


func _is_caught(place: StringName, kind: StringName, already: int) -> bool:
	var n := 0
	for c in _caught:
		if c.at == place and c.kind == kind and c.until > _clock:
			n += 1
	return n > already


## The middle of a place, and how far out from there its fish live.
func _middle(place: StringName) -> Vector3:
	if place == &"lagoon":
		return LAGOON
	var at: Vector2 = Places.ALL[place].at
	return Vector3(at.x, 0.0, at.y)


func _wide(place: StringName) -> float:
	return 6.0 if place == &"lagoon" else float(Places.ALL[place].wide)


# ---------------------------------------------------------------- every step

## Somebody lets out some air. You see it go, and so do the fish.
func _air_from(how_much: float, who: Player) -> void:
	noise(who.camera.global_position, 0.30 * how_much)
	var mouth := who.camera.global_transform * Vector3(0.07, -0.20, -0.42)
	SpearBits.bubbles(self, mouth, mouth + Vector3.UP * (0.10 + 0.25 * how_much), int(4 + 16 * how_much), 0.8 + 0.5 * how_much)


func _physics_process(delta: float) -> void:
	_clock += delta
	for place in _spooked:
		_spooked[place] = maxf(_spooked[place] - delta / FORGETS, 0.0)
	_until -= delta
	if _until > 0.0:
		return
	_until = EVERY
	_tidy()
	_teach()
	var fish := get_tree().get_nodes_in_group(&"hunted").size()
	if fish >= MOST:
		return
	for place: StringName in [&"reef", &"wreck", &"rocks", &"lagoon", &"sandbar"]:
		if not _anyone_near(place):
			if _lists.has(place) and _clock - float(_lists[place].rolled) > 120.0:
				_lists.erase(place)
			continue
		if not _lists.has(place) or absf(_hour() - float(_lists[place].hour)) > 4.0:
			_lists[place] = _roll(place)
		for one: Dictionary in _lists[place].wants:
			if not one.out and _put_in(place, one.kind, one.many):
				one.out = true
				return
	_fill_the_open()


## The things that nobody would guess, each said once: how to draw the band, that fish come to you, and that water bends light.
func _teach() -> void:
	if told.has("trick") and told.has("above"):
		return
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		if not p.hands.tool_named(p.hands.holding) is HuntTool:
			continue
		var c := p.controls
		if p.eyes_under and p.hands.holding == &"spear" and tell(p, "draw", "Hold [%s] to draw the band back, and let go to shoot" % c.button_name(&"use_tool")):
			_told_at = _clock
			return
		if _clock - _told_at < 14.0:
			continue
		if p.eyes_under and not told.has("trick") and _big_one_near(p, 13.0):
			tell(p, "trick", TRICK, 8.0)
			_told_at = _clock
		elif p.mode == Player.Mode.WALK and not told.has("above") and _big_one_near(p, 7.5):
			tell(p, "above", "Hold [%s] and draw to shoot from up here. Aim under the fish, because water bends light and it is deeper than it looks" % c.button_name(&"aim"), 8.0)
			_told_at = _clock


func _big_one_near(p: Player, far: float) -> bool:
	for f: WildFish in get_tree().get_nodes_in_group(&"hunted"):
		if f.kilos >= 1.0 and not f.is_dead() and f.place().origin.distance_to(p.camera.global_position) < far:
			return true
	return false


func _anyone_near(place: StringName) -> bool:
	var middle := _middle(place)
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		if Vector2(p.global_position.x - middle.x, p.global_position.z - middle.z).length() < _wide(place) + COMES * (0.5 if place == &"lagoon" else 1.0):
			return true
	return false


## Out at sea it is the floating things that draw them.
func _fill_the_open() -> void:
	if _clock < 25.0 or randf() > 0.12 or _count(&"open") >= 5:
		return
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var here := p.global_position
		if Places.close_to_any(here.x, here.z, 14.0):
			continue
		var things: Array[Node3D] = []
		var drift := Drift.of(self)
		if drift:
			for f in drift.near(here, 38.0):
				things.append(f)
		var world := get_tree().current_scene as World
		if world and world.ship and world.ship.global_position.distance_to(here) < 45.0:
			things.append(world.ship)
		if things.is_empty():
			continue
		var kind: StringName = [&"mahi_mahi", &"mahi_mahi", &"barracuda", &"trevally"].pick_random()
		if randf() > about_now(kind, _hour()) or _count_kind(kind, &"open") > 0 or _is_caught(&"open", kind, 0):
			continue
		var by := things.pick_random() as Node3D
		var spot := _unseen_spot(by.global_position, 22.0, 34.0, Vector2(-1.6, -3.5))
		if spot.is_finite():
			_add_lot(kind, randi_range(MANY[kind].x, MANY[kind].y), &"open", spot, by)
			return


func _count(place: StringName) -> int:
	var n := 0
	for f: WildFish in get_tree().get_nodes_in_group(&"hunted"):
		n += int(f.lives_at == place)
	return n


func _count_kind(kind: StringName, place: StringName) -> int:
	var n := 0
	for f: WildFish in get_tree().get_nodes_in_group(&"hunted"):
		n += int(f.lives_at == place and f.kind == kind)
	return n


## Takes away those that nobody is near, and the dead ones that have drifted off.
func _tidy() -> void:
	for f: WildFish in get_tree().get_nodes_in_group(&"hunted"):
		if f.is_on():
			continue
		var at := f.place().origin
		var least := INF
		for p: Player in get_tree().get_nodes_in_group(&"players"):
			least = minf(least, p.camera.global_position.distance_to(at))
		if least > GOES or ((f.leaving or f.is_dead()) and least > 12.0 and unseen(at)):
			for place in _lists: # there is room for it again the next time somebody comes
				for one: Dictionary in _lists[place].wants:
					if place == f.lives_at and one.kind == f.kind and least > GOES:
						one.out = false
			f.end()


# ---------------------------------------------------------------- putting them in

## Can nobody see this spot?
func unseen(at: Vector3, near := 13.0) -> bool:
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var eyes := p.camera.global_transform
		var off := at - eyes.origin
		var far := off.length()
		if far < near:
			return false
		if far > BLIND or (off / far).dot(-eyes.basis.z) < 0.25:
			continue
		if not p.eyes_under and at.y < -3.0 and far > 24.0: # you can't look far into the sea from above
			continue
		var aside := eyes.basis.x * 0.45
		for spot: Vector3 in [at, at + aside, at - aside, at + Vector3.UP * 0.3]: # a fish is longer than a dot
			if _ray(eyes.origin, spot).is_empty():
				return false
	return true


func _ray(from: Vector3, to: Vector3, mask := 1 | 2 | 16) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))


## Is this open water, and not the inside of a rock? Rock is a thin skin that only stops rays from outside, so a point that has
## rock over it as seen from above, but none as seen from below, is inside it.
func _is_water(at: Vector3, room := 0.35) -> bool:
	if at.y > -0.5:
		return false
	var above := _ray(Vector3(at.x, 3.0, at.z), at)
	if not above.is_empty():
		var up := _ray(at, Vector3(at.x, 3.0, at.z))
		if up.is_empty():
			return false
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK, Vector3.DOWN, Vector3.UP]:
		if not _ray(at, at + way * room).is_empty():
			return false
	return true


## Somewhere between two distances from a point, in open water, that nobody can see just now. Infinite if there is none.
func _unseen_spot(from: Vector3, near: float, far: float, deep: Vector2, tries := 10) -> Vector3:
	for i in tries:
		var off := Vector2.from_angle(randf() * TAU) * randf_range(near, far)
		var at := Vector3(from.x + off.x, randf_range(deep.y, deep.x), from.z + off.y)
		var floor_ := _ray(Vector3(at.x, at.y, at.z), at + Vector3.DOWN * 14.0)
		if not floor_.is_empty() and at.y - (floor_.position as Vector3).y < 0.6:
			continue
		if _is_water(at) and unseen(at):
			return at
	return Vector3.INF


## Puts one lot of a kind into a place. False if there was no good spot this time.
func _put_in(place: StringName, kind: StringName, many: int) -> bool:
	var middle := _middle(place)
	var wide := _wide(place)
	match WildFish.WAYS.get(kind, WildFish.SMALL).does as StringName:
		&"ledge":
			var spot := _ledge(middle, wide)
			if not spot.has("home"):
				return false
			var f := _add(kind, place, spot.home)
			f.hole = spot.hole
			return true
		&"pack", &"round":
			var spot := _unseen_spot(middle, wide * 0.3, wide + 8.0, Vector2(-2.5, -6.0))
			if not spot.is_finite():
				return false
			_add_lot(kind, many, place, spot, null)
			return true
		&"hang":
			var spot := _unseen_spot(middle, wide * 0.3, wide + 6.0, Vector2(-1.8, -5.0))
			if not spot.is_finite():
				return false
			_add(kind, place, spot)
			return true
		&"deep":
			var spot := _low_spot(middle, wide * 0.3, wide + 6.0, 1.3, -5.0)
			if not spot.is_finite():
				return false
			_add_lot(kind, many, place, spot, null)
			return true
	var spot := _low_spot(middle, 0.5 if place == &"lagoon" else wide * 0.2, wide * 0.95, 0.75, -1.0)
	if not spot.is_finite():
		return false
	_add_lot(kind, many, place, spot, null)
	return true


## A spot just over the bottom, or over the top of a rock.
func _low_spot(middle: Vector3, near: float, far: float, over: float, deepest_top: float) -> Vector3:
	for i in 10:
		var off := Vector2.from_angle(randf() * TAU) * randf_range(near, far)
		var from := Vector3(middle.x + off.x, -0.3, middle.z + off.y)
		var down := _ray(from, Vector3(from.x, -12.0, from.z))
		if down.is_empty() or (down.position as Vector3).y > deepest_top - over * 0.5:
			continue
		var at: Vector3 = down.position + Vector3.UP * over
		if _is_water(at, 0.25) and unseen(at):
			return at
	return Vector3.INF


## Somewhere with rock overhead and a way out: {"home", "hole"}. If there is no such thing here, beside the foot of a rock will do.
func _ledge(middle: Vector3, wide: float) -> Dictionary:
	for i in 14:
		var off := Vector2.from_angle(randf() * TAU) * randf_range(1.0, wide)
		var at := Vector3(middle.x + off.x, randf_range(-9.0, -2.0), middle.z + off.y)
		var roof := _ray(at, at + Vector3.UP * 2.2)
		var side := {}
		var way := Vector3.ZERO
		for k in 8: # the closest wall is the back of the hole
			var to := Vector3(cos(k * TAU / 8.0), 0.0, sin(k * TAU / 8.0))
			var hit := _ray(at, at + to * 1.8)
			if not hit.is_empty() and (side.is_empty() or at.distance_to(hit.position) < at.distance_to(side.position)):
				side = hit
				way = to
		if (roof.is_empty() and (side.is_empty() or i < 9)) or not _is_water(at, 0.22) or not unseen(at):
			continue
		var hole := at
		if not side.is_empty():
			hole = at.move_toward(side.position, maxf(at.distance_to(side.position) - 0.3, 0.0))
		var home := at - way * 0.45 if _ray(at, at - way * 0.8).is_empty() else at
		if unseen(home):
			return {"home": home, "hole": hole}
	return {}


func _add_lot(kind: StringName, many: int, place: StringName, spot: Vector3, by: Node3D) -> void:
	var lot: Array[WildFish] = []
	var does := WildFish.WAYS.get(kind, WildFish.SMALL).does as StringName
	var rounds: Array[Vector3] = []
	if does in [&"pack", &"round"] and place != &"open":
		rounds = _rounds(kind, place)
	for i in many:
		var off := Vector3.ZERO
		for tries in (6 if i > 0 else 0): # the others go round the first one, but not where that would show
			var next := Vector3(randf_range(-0.8, 0.8), randf_range(-0.3, 0.3), randf_range(-0.8, 0.8)) * (1.0 + 0.5 * i)
			if _ray(spot, spot + next * 1.3).is_empty() and unseen(spot + next):
				off = next
				break
		var f := _add(kind, place, spot + off, _giant() if kind == &"maori_wrasse" else 0.0)
		f.home = spot
		f.about = by if does == &"cruise" else null
		f.rounds = rounds
		if place == &"open" and does == &"pack": # past what floats, off into the blue, and round again
			for off_there: Vector3 in [Vector3(9, -2.5, 3), Vector3(-4, -4, 19), Vector3(-15, -3.5, -5), Vector3(3, -3, -13)]:
				f.rounds.append(Vector3(by.global_position.x, 0.0, by.global_position.z) + off_there)
		f._next = f._nearest_round(spot) if not f.rounds.is_empty() else 0
		lot.append(f)
	if does == &"pack":
		for f in lot:
			f.pack = lot


func _add(kind: StringName, place: StringName, spot: Vector3, weighs := 0.0) -> WildFish:
	var f := WildFish.make(kind, weighs if weighs > 0.0 else Species.weigh(kind))
	f.lives_at = place
	add_child(f)
	f.settle(spot)
	return f


## The humphead wrasse of the reef garden is a very old one.
func _giant() -> float:
	return snappedf(randf_range(52.0, 95.0), 0.5)


## The way a pack or an old giant takes round a place.
func _rounds(kind: StringName, place: StringName) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var garden := get_tree().current_scene.get_node_or_null(^"ReefGarden") if place == &"reef" else null
	if garden and kind == &"maori_wrasse":
		for i in range(1, 7):
			var spot := garden.get_node_or_null("FishSpot%d" % i) as Node3D
			if spot and _is_water(spot.global_position, 0.3):
				out.append(spot.global_position)
	var middle := _middle(place)
	var wide := _wide(place)
	if out.size() < 3:
		var start := randf() * TAU
		for i in 9:
			var a := start + TAU * i / 9.0
			for tries in 5:
				var r := wide * randf_range(0.55, 1.05) + 2.0
				var at := Vector3(middle.x + cos(a) * r, randf_range(-6.0, -2.4), middle.z + sin(a) * r)
				if _is_water(at, 0.8):
					out.append(at)
					break
	else: # round, and not back and forth
		out.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2(a.z - middle.z, a.x - middle.x) < atan2(b.z - middle.z, b.x - middle.x))
	if randf() < 0.5:
		out.reverse()
	return out


## Somebody has one in their hands. It is a while before another of its kind moves in.
func landed(f: WildFish) -> void:
	_caught.append({"at": f.lives_at, "kind": f.kind, "until": _clock + BACK_AFTER * (6.0 if f.kind == &"maori_wrasse" else 1.0)})
	while _caught.size() > 40:
		_caught.pop_front()


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	var gone := []
	for c in _caught:
		if c.until > _clock:
			gone.append({"at": String(c.at), "kind": String(c.kind), "left": snappedf(c.until - _clock, 1.0)})
	return {"told": told.duplicate(), "caught": gone}


func unpack(d: Dictionary) -> void:
	told.clear()
	for t: Variant in Saves.list(d, "told"):
		if t is String and (t as String).length() < 24 and told.size() < 20:
			told.append(t)
	_caught.clear()
	for c: Variant in Saves.list(d, "caught"):
		if c is Dictionary and Species.ALL.has(StringName(str((c as Dictionary).get("kind", "")))) and _caught.size() < 40:
			_caught.append({"at": StringName(str((c as Dictionary).get("at", ""))), "kind": StringName(str((c as Dictionary).get("kind", ""))), "until": _clock + Saves.number(c, "left", 60.0, 0.0, 3000.0)})
	_lists.clear()
