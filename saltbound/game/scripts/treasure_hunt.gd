class_name TreasureHunt
extends Node3D
## Everything that is hidden, and everything that is being dug up. Get it from anywhere with  TreasureHunt.of(node)
##
## It puts the treasure of the wreck and the reef in its place, buries the rest, sends bottles with maps in them past the raft,
## looks after the holes people dig, and lets the sea wash small things out of the sand. All of it is saved.

signal dug(who: Player, what: StringName) ## one spadeful came up. what: "sand", "wood", "chest", "find" or "nothing"
signal map_found(which: int, who: Player)

const KEPT_AS := "treasure_hunt"

## Which mark each treasure waits at. The marks are put there by the wreck and the reef: see spot()
const LYING: Dictionary[StringName, Array] = {
	&"brass_compass": [&"Wreck", "TreasureSpot4"], &"pocket_watch": [&"Wreck", "TreasureSpot2"], &"bronze_shark": [&"Wreck", "TreasureSpot1"],
	&"ship_bell": [&"Wreck", "BellSpot"], &"marble_head": [&"ReefGarden", "TreasureSpot1"],
}
const BURIED: Array[StringName] = [&"spider_shell", &"silver_goblets", &"old_dagger"] ## in the order their maps turn up

const HIT := 1.15 ## metres. Dig this close to the spot and you find it
const NEAR := 3.2 ## and this close you can tell that the sand has been moved before
const SPADEFULS := 3
const APART := 0.75 ## a spadeful this close to a hole goes into that hole
const HOLES := 14 ## the most at one time
const FILLS_IN := 300.0 ## seconds until the wind has filled a hole in

const FIRST_BOTTLE := 200.0 ## seconds of play until the first bottle comes past
const NEXT_BOTTLE := 330.0 ## and after a map is found, until the next
const MISSED := 150.0 ## or after one went by
const LATER := 1500.0 ## once all eight treasures are found, a new map this often
const ASHORE := 420.0 ## seconds between things that the sea washes out of the sand
const MOST_ASHORE := 5
const SMALL := {&"old_coin": 62, &"shark_tooth": 24, &"medal": 8, &"gold_ring": 6} ## what turns up, and how likely each is

@export var lands: Array[LandMap] = []

var spots: Array[Dictionary] = [] ## {"place", "a", "b", "paces", "what", "goods", "map" somebody has the map, "out" it is dug up}
var hidden: Array[StringName] = [] ## treasure that has been put in its place already
var holes: Array[Hole] = []

var _until_bottle := FIRST_BOTTLE
var _until_ashore := 90.0
var _until_tidy := 3.0
var _was_wet := 0.0
var _bottle: Flotsam = null
var _told := false
var _dice := RandomNumberGenerator.new()
var _ready_to_go := false


static func of(node: Node) -> TreasureHunt:
	return node.get_tree().get_first_node_in_group(&"treasure_hunt") as TreasureHunt


func _enter_tree() -> void:
	add_to_group(&"treasure_hunt")
	add_to_group(&"kept")


func _ready() -> void:
	_dice.randomize()
	_bury_the_first()
	_start.call_deferred() # once the rest of the world is there, and whatever was saved is back


func _start() -> void:
	_hide_the_rest()
	_ready_to_go = true


# ---------------------------------------------------------------- places

func land(place: StringName) -> LandMap:
	for l in lands:
		if l.place == place:
			return l
	return null


## The land this point in the world is on, or null.
func land_at(at: Vector3) -> LandMap:
	for l in lands:
		var p := Vector2(at.x, at.z) - l.middle
		if l.inside(p) and l.height(p) > -1.5:
			return l
	return null


## Where a spot is in the world. Its height is that of the ground.
func where(d: Dictionary) -> Vector3:
	var l := land(StringName(d.place))
	if l == null:
		return Vector3.INF
	var p := l.spot_of(d)
	return Vector3(p.x + l.middle.x, l.height(p), p.y + l.middle.y)


## A mark that somebody else put into the world, such as TreasureSpot1 in the wreck.
func spot(home: StringName, mark: String) -> Node3D:
	var place := get_tree().current_scene.find_child(home, false, false)
	return place.find_child(mark, true, false) as Node3D if place else null


# ---------------------------------------------------------------- hiding things

func _bury_the_first() -> void:
	if not spots.is_empty():
		return
	for id in BURIED:
		var l := land(Treasures.ALL[id].place)
		if l == null or l.first.is_empty():
			continue
		var d := l.first.duplicate()
		d.merge({"place": String(l.place), "what": String(id), "goods": _riches(5, 9), "map": false, "out": false, "order": 0})
		spots.append(d)


## What lies in the wreck and under the reef. Each is put there once.
func _hide_the_rest() -> void:
	var crew := Crew.of(self)
	for id in LYING:
		if hidden.has(id):
			continue
		var mark := spot(LYING[id][0], LYING[id][1])
		if mark == null or (crew and crew.treasure.has(id)):
			continue
		hidden.append(id)
		if _is_about(id): # never two of the same
			continue
		var at := mark.global_transform.orthonormalized() # the floor there may well be on a slant
		if Treasures.ALL[id].how == &"chest":
			var box := Loose.of(self).drop(&"chest", at) as Chest
			box.fill(id, _riches(6, 10))
			box.lie_here(at.translated_local(Vector3.UP * box.size.y * 0.5))
		else:
			var thing := Loose.of(self).drop(StringName("treasure_" + id), at) as TreasureItem
			thing.lie_here(at.translated_local(Vector3.UP * thing.lies_at()))


## Is it lying about somewhere, or in a chest, or in somebody's arms, or on show?
func _is_about(id: StringName) -> bool:
	for c in Loose.of(self).all():
		if (c is TreasureItem and (c as TreasureItem).what == id) or (c is Chest and (c as Chest).what == id):
			return true
	return get_tree().get_nodes_in_group(&"cabinets").any(func(c: TrophyCabinet) -> bool: return c.treasure.has(id))


## Every now and then: everybody has the maps, and a treasure that got lost before anybody had it is back where it was.
func _tidy() -> void:
	if not maps().is_empty():
		for p: Player in get_tree().get_nodes_in_group(&"players"):
			if not p.hands.has(&"map"):
				p.hands.give_back(["map"])
	var crew := Crew.of(self)
	for id in LYING:
		if hidden.has(id) and crew and not crew.treasure.has(id) and not _is_about(id):
			hidden.erase(id)
	_hide_the_rest()


## Coins and other things worth having.
func _riches(least: int, most: int) -> Dictionary:
	var goods := {"old_coin": _dice.randi_range(least, most)}
	for i in 3:
		var kind: String = [["metal", 2, 4], ["glass", 2, 4], ["cloth", 2, 4], ["scrap", 3, 6], ["rope", 3, 6], ["medal", 1, 1], ["rubber", 1, 3]].pick_random()[0]
		goods[kind] = goods.get(kind, 0) + (1 if kind == "medal" else _dice.randi_range(2, 4))
	return goods


# ---------------------------------------------------------------- bottles and maps

func _physics_process(delta: float) -> void:
	if not _ready_to_go:
		return
	for i in range(holes.size() - 1, -1, -1):
		if not is_instance_valid(holes[i]): # the wind has filled it in
			holes.remove_at(i)
	_look_for_bottle(delta)
	_wash_up(delta)
	_until_tidy -= delta
	if _until_tidy <= 0.0:
		_until_tidy = 8.0
		_tidy()


## The maps that somebody has found, in the order they were found. Each is a number in "spots".
func maps() -> Array[int]:
	var out: Array[int] = []
	for i in spots.size():
		if spots[i].map:
			out.append(i)
	out.sort_custom(func(a: int, b: int) -> bool: return int(spots[a].get("order", a)) < int(spots[b].get("order", b)))
	return out


## The maps that still lead to something.
func open_maps() -> Array[int]:
	return maps().filter(func(i: int) -> bool: return not spots[i].out)


func _look_for_bottle(delta: float) -> void:
	if is_instance_valid(_bottle) and not _bottle.is_queued_for_deletion():
		if not _told and maps().is_empty(): # the first one is easy to miss
			for p: Player in get_tree().get_nodes_in_group(&"players"):
				if p.global_position.distance_to(_bottle.global_position) < 13.0:
					_told = true
					p.say("A corked bottle is drifting past, with something rolled up in it", 6.0)
		return
	if _bottle != null: # it is gone: taken aboard, or carried off by the current
		_bottle = null
		_until_bottle = MISSED if _next_spot() >= 0 else LATER
	var pace := delta
	if _next_spot() < 0 and not _all_found():
		pace = 0.0 # nothing new to say until the rest have been dug up or brought home
	elif Loose.of(self) and Loose.of(self).all().any(func(c: Carried) -> bool: return c is MapBottle):
		pace = 0.0 # there is one lying about that nobody has opened
	_until_bottle -= pace
	if _until_bottle > 0.0:
		return
	var drift := Drift.of(self)
	if drift == null or drift.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	_bottle = send_bottle()


## Puts a bottle in the current, on its way past the raft.
func send_bottle() -> Flotsam:
	var drift := Drift.of(self)
	var f := drift.make(&"map_bottle")
	drift._put(f, -drift.upstream * 0.8, _dice.randf_range(-7.0, 7.0))
	return f


func _next_spot() -> int:
	for i in spots.size():
		if not spots[i].map and not spots[i].out:
			return i
	return -1


func _all_found() -> bool:
	var crew := Crew.of(self)
	return crew != null and Treasures.ALL.keys().all(func(id: StringName) -> bool: return crew.treasure.has(id))


## Somebody has pulled the cork. Gives back which map was in it.
func open_bottle(who: Player) -> int:
	var i := _next_spot()
	if i < 0:
		i = _bury_more()
	if i < 0:
		return -1
	spots[i].map = true
	spots[i]["order"] = maps().size()
	_until_bottle = NEXT_BOTTLE if _next_spot() >= 0 else LATER
	map_found.emit(i, who)
	_until_tidy = minf(_until_tidy, 0.5) # the others get to see it as well
	return i


## A new chest somewhere, after the first ones are found.
func _bury_more() -> int:
	var all: Array[Dictionary] = []
	for l in lands:
		for d in l.choices():
			d["place"] = String(l.place)
			if not spots.any(func(s: Dictionary) -> bool: return not s.out and where(s).distance_to(where(d)) < 4.0):
				all.append(d)
	if all.is_empty():
		return -1
	var d: Dictionary = all[_dice.randi() % all.size()]
	d.merge({"what": "", "goods": _riches(9, 18), "map": false, "out": false, "order": 0})
	while spots.size() > 24: # the oldest ones that are done with
		var old := spots.find_custom(func(s: Dictionary) -> bool: return s.out)
		if old < 0:
			break
		spots.remove_at(old)
	spots.append(d)
	return spots.size() - 1


# ---------------------------------------------------------------- digging

## Why nobody can dig here, or nothing if they can. "hit" is what a ray found.
func trouble(hit: Dictionary) -> String:
	if hit.is_empty():
		return "There is nothing to dig here"
	var body := hit.collider as CollisionObject3D
	if body is Ship:
		return "Not through the raft"
	if body == null or (body.collision_layer & Player.GROUND == 0 and not body.is_in_group(&"sand")):
		return "Too hard to dig here"
	var at: Vector3 = hit.position
	if at.y < 0.2:
		return "The sea would fill it as fast as you dig"
	if (hit.normal as Vector3).y < 0.80:
		return "It is too steep here"
	var l := land_at(at)
	if l and not body.is_in_group(&"sand") and not l.is_sand(Vector2(at.x, at.z) - l.middle):
		return "Too many roots here. Try the sand"
	return ""


func hole_near(at: Vector3, within := APART) -> Hole:
	var best: Hole = null
	for h in holes:
		if is_instance_valid(h) and not h.closing and h.global_position.distance_to(at) < within:
			within = h.global_position.distance_to(at)
			best = h
	return best


## One spadeful out of the ground here.
func dig(who: Player, at: Vector3, normal: Vector3) -> StringName:
	var hole := hole_near(at)
	if hole and hole.stage >= SPADEFULS:
		who.say("That is as deep as it goes", 2.0)
		dug.emit(who, &"nothing")
		return &"nothing"
	if hole == null:
		hole = _new_hole(at, normal, who)
	hole.deeper()
	var here := _spot_at(hole.global_position)
	if here < 0:
		who.pockets.add(&"sand", 1)
		if hole.stage == SPADEFULS:
			var close := _nearest_spot(hole.global_position)
			if close < NEAR:
				who.say("This sand has been dug before. You are very close", 4.0)
			elif _dice.randf() < 0.30:
				_turn_up(hole, who)
				dug.emit(who, &"find")
				return &"find"
		dug.emit(who, &"sand")
		return &"sand"
	if hole.stage < SPADEFULS:
		who.pockets.add(&"sand", 1)
		dug.emit(who, &"sand")
		return &"sand"
	hole.show_lid()
	who.sounds.play("dig_done", -6.0)
	who.controls.rumble(0.7, 0.4, 0.18)
	who.shake(0.25)
	spots[here].out = true
	_lift_chest(hole, spots[here], who)
	dug.emit(who, &"wood")
	return &"wood"


func _spot_at(at: Vector3) -> int:
	for i in spots.size():
		if not spots[i].out:
			var p := where(spots[i])
			if Vector2(p.x - at.x, p.z - at.z).length() < HIT:
				return i
	return -1


func _nearest_spot(at: Vector3) -> float:
	var least := INF
	for s in spots:
		if not s.out:
			var p := where(s)
			least = minf(least, Vector2(p.x - at.x, p.z - at.z).length())
	return least


func _new_hole(at: Vector3, normal: Vector3, who: Player, stage := 0, age := 0.0) -> Hole:
	while holes.size() >= HOLES:
		var old: Hole = holes.pop_front()
		if is_instance_valid(old):
			old.fill_in()
	var h: Hole = (load("res://scenes/treasure/hole.tscn") as PackedScene).instantiate()
	add_child(h)
	var away := Vector3.RIGHT
	if who:
		away = who.global_position - at
	h.open(at, normal, away, stage, age)
	holes.append(h)
	return h


## The chest comes up out of the hole and comes to rest beside it, on the far side from whoever dug.
func _lift_chest(hole: Hole, d: Dictionary, who: Player) -> void:
	var facing := who.global_position - hole.global_position
	var turned := Basis(Vector3.UP, atan2(facing.x, facing.z))
	var box := Loose.of(self).drop(&"chest", Transform3D(turned, hole.global_position + Vector3.DOWN * 0.6)) as Chest
	box.fill(StringName(d.what), d.goods.duplicate())
	box.rise(hole.global_position + Vector3.DOWN * 0.52, hole.global_position + Vector3.UP * 0.34, hole)


## Something small in the last spadeful.
func _turn_up(hole: Hole, who: Player) -> void:
	var kind := _small()
	var f := _put_find(kind, hole.heap_top())
	f.pop_up()
	who.say("There is something in the sand", 3.0)


# ---------------------------------------------------------------- small things in the sand

func _small() -> StringName:
	var n := _dice.randi() % 100
	for kind: StringName in SMALL:
		n -= SMALL[kind]
		if n < 0:
			return kind
	return &"old_coin"


func finds() -> Array[SmallFind]:
	var out: Array[SmallFind] = []
	for n in get_children():
		if n is SmallFind and not n.is_queued_for_deletion():
			out.append(n as SmallFind)
	return out


func _put_find(kind: StringName, at: Vector3) -> SmallFind:
	var f: SmallFind = (load("res://scenes/treasure/find_%s.tscn" % kind) as PackedScene).instantiate()
	add_child(f)
	f.global_position = at
	f.rotation.y = _dice.randf() * TAU
	f.reset_physics_interpolation()
	return f


## Now and then the waves wash something out, and a good deal of rain does it all at once.
func _wash_up(delta: float) -> void:
	var weather := get_node_or_null(^"/root/Weather")
	var rain: float = weather.get(&"rain") if weather else 0.0
	_was_wet = maxf(_was_wet - delta * 0.004, 0.0)
	if rain > 0.3:
		_was_wet = 1.0
	_until_ashore -= delta
	var washed := 0
	if _was_wet > 0.0 and rain < 0.08:
		_was_wet = 0.0
		washed = _dice.randi_range(3, 5)
	elif _until_ashore <= 0.0:
		_until_ashore = ASHORE * _dice.randf_range(0.7, 1.3)
		washed = 1
	for i in washed:
		if finds().size() < MOST_ASHORE + (4 if washed > 1 else 0):
			wash_up_one()


func wash_up_one(place := &"") -> SmallFind:
	var some := lands.filter(func(l: LandMap) -> bool: return (place == &"" or l.place == place) and l.sand.has(1))
	var from := _dice.randi_range(0, 9)
	for i in some.size(): # up on the rocks there is sand, but no waves
		var l: LandMap = some[(from + i) % some.size()]
		var p := l.some_sand(_dice)
		if p.is_finite():
			return _put_find(_small(), Vector3(p.x + l.middle.x, l.height(p) + 0.004, p.y + l.middle.y))
	return null


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	var dug_out := []
	for h in holes:
		if is_instance_valid(h) and not h.closing:
			dug_out.append(h.pack())
	var small := []
	for f in finds():
		small.append({"kind": String(f.kind), "x": snappedf(f.global_position.x, 0.01), "y": snappedf(f.global_position.y, 0.01), "z": snappedf(f.global_position.z, 0.01)})
	return {"spots": spots.duplicate(true), "hidden": hidden.map(func(id: StringName) -> String: return String(id)), "holes": dug_out, "finds": small, "bottle": snappedf(_until_bottle, 1.0)}


func unpack(d: Dictionary) -> void:
	for h in holes:
		if is_instance_valid(h):
			h.queue_free()
	holes.clear()
	for f in finds():
		f.queue_free()
	hidden.clear()
	for id: Variant in Saves.list(d, "hidden"):
		if id is String and LYING.has(StringName(id)) and not hidden.has(StringName(id)):
			hidden.append(StringName(id))
	spots.clear()
	for one: Variant in Saves.list(d, "spots").slice(0, 40):
		if one is Dictionary and land(StringName(Saves.word(one, "place"))) != null:
			var what := Saves.word(one, "what")
			spots.append({
				"place": Saves.word(one, "place"), "a": int(Saves.number(one, "a", 0, 0, 9)), "b": int(Saves.number(one, "b", 1, 0, 9)), "paces": int(Saves.number(one, "paces", 6, 1, 40)),
				"what": what if Treasures.ALL.has(StringName(what)) else "", "goods": Saves.clean_goods(Saves.part(one, "goods"), 60),
				"map": Saves.yes(one, "map"), "out": Saves.yes(one, "out"), "order": int(Saves.number(one, "order", 0, 0, 999)),
			})
	var had := spots.map(func(s: Dictionary) -> String: return s.what)
	var before := spots.duplicate()
	spots.clear()
	_bury_the_first() # any that this save knows nothing about yet
	var crew := Crew.of(self)
	spots = spots.filter(func(s: Dictionary) -> bool: return not had.has(s.what) and not (crew and crew.treasure.has(StringName(s.what))))
	spots = before + spots
	for one: Variant in Saves.list(d, "holes").slice(0, HOLES):
		if one is Dictionary:
			var at := Vector3(Saves.number(one, "x", 0, -900, 900), Saves.number(one, "y", 0, -20, 90), Saves.number(one, "z", 0, -900, 900))
			var up := Vector3(Saves.number(one, "nx", 0, -1, 1), Saves.number(one, "ny", 1, 0.5, 1), Saves.number(one, "nz", 0, -1, 1)).normalized()
			var h := _new_hole(at, up, null, int(Saves.number(one, "stage", 1, 1, SPADEFULS)), Saves.number(one, "age", 0, 0, FILLS_IN))
			h.rotation.y = Saves.number(one, "turn", 0, -TAU, TAU)
			if Saves.yes(one, "lid"):
				h.show_lid()
	for one: Variant in Saves.list(d, "finds").slice(0, 20):
		if one is Dictionary and SMALL.has(StringName(Saves.word(one, "kind"))):
			_put_find(StringName(Saves.word(one, "kind")), Vector3(Saves.number(one, "x", 0, -900, 900), Saves.number(one, "y", 0, -20, 90), Saves.number(one, "z", 0, -900, 900)))
	_until_bottle = Saves.number(d, "bottle", FIRST_BOTTLE, 0, LATER)
	if _ready_to_go: # not while the world is still being put together. _start() does it then
		_hide_the_rest.call_deferred() # once everything else that was saved is back
