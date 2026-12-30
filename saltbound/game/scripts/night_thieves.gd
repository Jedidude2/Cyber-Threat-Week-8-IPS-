class_name NightThieves
extends Node
## Thieves at the visitors' berth. When your raft lies there after dark and nobody is near it, somebody may come and try its
## lockers. It is rare, the harbour watch warns you first, and they only take plain goods. Come back in time, catch them, and you
## have it all back. Nobody steals at a berth of your own. Get it from anywhere with  NightThieves.of(node)

const KEPT_AS := "night_thieves"
const HOURS := Vector2(21.0, 4.0) ## when they are about
const WARNS_FROM := 16.0 ## the hour from which the watch says something
const ALONE := 13.0 ## metres round the raft that have to be empty
const QUIET := 16.0 ## and for this many seconds
const CHANCE := 0.6 ## of it happening on a night when it can
const PEACE := Vector2(30.0, 50.0) ## hours until the next one may come
const LONG_PEACE := 190.0 ## and after you have caught one
const HEARD := 48.0 ## metres that a rattling locker carries at night

var warned := false
var peace_until := 0.0 ## in the hours of Town.now()
var thief: Thief = null
var loot: Dictionary[StringName, int] = {} ## what they have on them
var missing: Dictionary[StringName, int] = {} ## gone for good, and nobody has noticed yet

var _until := 0.0
var _quiet := 0.0
var _rolled := false # the dice for tonight
var _from := Vector3.ZERO
var _locker: Locker = null

@onready var world := get_tree().current_scene as World


static func of(node: Node) -> NightThieves:
	return node.get_tree().get_first_node_in_group(&"night_thieves") as NightThieves


func _enter_tree() -> void:
	add_to_group(&"night_thieves")
	add_to_group(&"kept")


func _raid() -> Raid:
	for n in get_tree().get_nodes_in_group(&"kept"):
		if n is Raid:
			return n
	return null


static func now() -> float:
	return Weather.day * 24.0 + Weather.hour


static func is_late() -> bool:
	return Weather.hour > HOURS.x or Weather.hour < HOURS.y


## Where it can happen: tied up at the visitors' berth.
func is_open() -> bool:
	var m := Mooring.of(self)
	return m != null and m.is_tied() and not m.is_at_home()


func _physics_process(delta: float) -> void:
	_until -= delta
	if _until > 0.0:
		return
	_until = 0.5
	if world == null or world.ship == null:
		return
	_notice_what_is_gone()
	if is_instance_valid(thief) or not is_open():
		_quiet = 0.0
		return
	if not warned:
		if Weather.hour > WARNS_FROM or Weather.hour < HOURS.y:
			_warn()
		return
	if not is_late():
		_rolled = false
		return
	if _rolled or now() < peace_until or _lockers().is_empty():
		return
	for who in world.players:
		if who.ship == world.ship or who.global_position.distance_to(world.ship.global_position) < ALONE:
			_quiet = 0.0
			return
	_quiet += 0.5
	if _quiet > QUIET:
		_rolled = true
		if randf() < CHANCE:
			send()


func _warn() -> void:
	warned = true
	peace_until = now() + 4.0
	for who in world.players:
		who.say("The harbour watch calls over: \"Visitors' berth? Somebody goes round the lockers here at night. Keep an eye on yours.\"", 9.0)


## Those with something plain in them that is worth the trouble.
func _lockers() -> Array[Locker]:
	var out: Array[Locker] = []
	for t in world.ship.deck.things():
		if t is Locker and Raid.PLAIN.any(func(kind: StringName) -> bool: return (t as Locker).goods.get(kind, 0) > 2):
			out.append(t)
	return out


# ---------------------------------------------------------------- somebody comes

## Sends one. False if there is no way for them to get aboard.
func send() -> bool:
	var some := _lockers()
	if some.is_empty() or is_instance_valid(thief):
		return false
	_locker = some.pick_random()
	var quay := _quay()
	var over := _over_the_deck(quay, _locker)
	if over.is_empty():
		return false
	_from = _out_of_sight(quay)
	thief = (load("res://scenes/jobs/thief.tscn") as PackedScene).instantiate() as Thief
	add_child(thief)
	thief.people = world.players
	thief.out_by = _run_away
	thief.stand_at(_from)
	thief.then(&"walk", 0.0, DockWalker.way_in_town(self, _from, quay))
	thief.then(&"look", 3.0)
	thief.then(&"aboard")
	thief.then(&"walk", 0.0, over, Vector3.INF, 1.0)
	thief.then(&"look", 1.2)
	var at := world.ship.to_local(_locker.global_position)
	thief.then(&"try", 2.6, [], at)
	thief.then(&"take", 6.5, [], at)
	var back := over.duplicate()
	back.reverse()
	thief.then(&"walk", 0.0, back, Vector3.INF, 1.5)
	thief.then(&"ashore")
	thief.then(&"walk", 0.0, DockWalker.way_in_town(self, quay, _from), Vector3.INF, 1.7)
	thief.then(&"off")
	thief.at_it.connect(_on_rattle)
	thief.has_it.connect(_on_has_it)
	thief.bolted.connect(func(_by: Player) -> void: _tell_near("They have seen you. After them!", 3.0))
	thief.caught.connect(_on_caught)
	thief.away.connect(_on_away)
	peace_until = now() + randf_range(PEACE.x, PEACE.y)
	loot.clear()
	return true


## The boards that the raft lies at.
func _quay() -> Vector3:
	var ways := DockWalker.way_in_town(self, world.ship.global_position, world.ship.global_position)
	return ways[0] if ways.size() > 1 else Jobs.of(self).spot(&"Berth").origin


## Somewhere in the town that nobody is near, and not too close to the raft.
func _out_of_sight(quay: Vector3) -> Vector3:
	var best := quay + Vector3(12.0, 0.0, 0.0)
	var most := -1e6
	for called: StringName in [&"Thief_1", &"Thief_4", &"Thief_5", &"Thief_6", &"DropOff"]:
		var p := Jobs.of(self).spot(called).origin
		var least := minf(p.distance_to(quay), 40.0)
		for who in world.players:
			least = minf(least, who.global_position.distance_to(p) * 1.3)
		if p.is_finite() and least > most:
			most = least
			best = p
	return best


## From the quay over the deck to beside the locker, measured from the raft. Empty if there is no way.
func _over_the_deck(quay: Vector3, locker: Locker) -> Array[Vector3]:
	var ship := world.ship
	var deck := ship.deck
	var to := Deck.cell_at(ship.to_local(locker.global_position))
	var from := ship.to_local(quay)
	var start := to
	var least := 1e6
	for cell in deck.floors:
		if deck.floors[cell].thing != null or deck.open_sides(cell).is_empty():
			continue
		var middle := Deck.centre_of(cell)
		var far := Vector2(middle.x - from.x, middle.z - from.z).length()
		if far < least:
			least = far
			start = cell
	var came: Dictionary[Vector2i, Vector2i] = {start: start}
	var queue: Array[Vector2i] = [start]
	var end := start
	var nearest := 1e6
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		var far := Vector2(c - to).length()
		if far < nearest:
			nearest = far
			end = c
		if far <= 1.01:
			break
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + side
			if came.has(n) or not deck.floors.has(n) or deck.floors[n].thing != null or not _is_free(Deck.centre_of(c), Deck.centre_of(n)):
				continue
			came[n] = c
			queue.append(n)
	if nearest > 1.5:
		return []
	var out: Array[Vector3] = []
	var at := end
	while at != start:
		out.push_front(Deck.centre_of(at))
		at = came[at]
	out.push_front(Deck.centre_of(start))
	return out


func _is_free(a: Vector3, b: Vector3) -> bool:
	var ship := world.ship
	var ask := PhysicsRayQueryParameters3D.create(ship.to_global(a + Vector3.UP * 0.9), ship.to_global(b + Vector3.UP * 0.9), 1 | 2)
	return ship.get_world_3d().direct_space_state.intersect_ray(ask).is_empty()


func _run_away() -> Array[Vector3]:
	var quay := _quay()
	var out: Array[Vector3] = []
	if is_instance_valid(thief.on):
		thief.set_on(null)
		out.append(quay)
	out.append_array(DockWalker.way_in_town(self, quay if not out.is_empty() else thief.global_position, _from))
	return out


func _tell_near(text: String, seconds: float) -> void:
	for who in world.players:
		if is_instance_valid(thief) and who.global_position.distance_to(thief.global_position) < HEARD:
			who.say(text, seconds)


func _on_rattle() -> void:
	if thief.doing == &"try":
		_tell_near("Was that one of your lockers?", 4.0)


func _on_has_it() -> void:
	var raid := _raid()
	if raid and is_instance_valid(_locker):
		loot = raid.take_from(_locker)


func _on_caught(who: Player) -> void:
	if not loot.is_empty() and _raid():
		_raid().drop(loot, thief.global_position + (who.global_position - thief.global_position).normalized() * 0.5)
		who.say("You have them, and all of it back: %s" % Raid.words_for(loot), 7.0)
	elif thief.touched:
		who.say("You have them, before they could take a thing", 5.0)
	else:
		who.say("\"I was only looking.\" At your raft, at this hour", 5.0)
	loot.clear()
	peace_until = now() + LONG_PEACE
	Collar.on(thief, Jobs.of(self).spot(&"Watch_1").origin, _from).chosen.connect(func(what: StringName, by: Player) -> void:
		by.say("The watch will take it from here" if what == &"over" else "\"You won't see me at your raft again.\"", 5.0))


func _on_away() -> void:
	for kind in loot:
		missing[kind] = missing.get(kind, 0) + loot[kind]
	if not loot.is_empty() and Tales.of(self):
		Tales.of(self).got_away += 1
	loot.clear()
	thief.queue_free()
	thief = null


## You only find out when you come back aboard.
func _notice_what_is_gone() -> void:
	if missing.is_empty() or is_instance_valid(thief):
		return
	for who in world.players:
		if who.ship == world.ship:
			who.say("Somebody has been at your locker. Gone: %s" % Raid.words_for(missing), 8.0)
			missing.clear()
			return


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	return {"warned": warned, "peace_until": peace_until, "loot": loot.duplicate(), "missing": missing.duplicate()}


func unpack(d: Dictionary) -> void:
	warned = Saves.yes(d, "warned")
	peace_until = Saves.number(d, "peace_until", 0.0, 0.0, 1e7)
	missing = _plain(Saves.part(d, "missing"))
	var had := _plain(Saves.part(d, "loot"))
	if not had.is_empty(): # the game was closed while they had it. It goes back where it was
		_put_back.call_deferred(had)


func _plain(d: Dictionary) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for kind: Variant in d:
		if (kind is String or kind is StringName) and StringName(kind) in Raid.PLAIN:
			out[StringName(kind)] = int(Saves.number(d, kind, 0, 0, 200))
	return out


func _put_back(goods: Dictionary) -> void:
	for t in world.ship.deck.things():
		if t is Locker:
			for kind: StringName in goods:
				(t as Locker).put(kind, goods[kind])
			return
