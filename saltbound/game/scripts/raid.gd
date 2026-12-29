class_name Raid
extends Node3D
## Now and then a boat with two or three raiders comes for what you keep ashore. A horn and a boat on the horizon tell you well
## before. They take plain materials from the lockers they can walk to, so walls and a shut door keep them out. They run from
## a spear, or from anybody who walks up and stares them down. Nobody comes while all of you are away.

enum Stage { QUIET, COMING, ASHORE, LEAVING }

const ON := true ## false means there are no raids at all
const KEPT_AS := "raid"
const BODY := "res://scenes/body.tscn"
const BOAT := "res://scenes/house/raiders_boat.tscn"
const PLAIN: Array[StringName] = [&"timber", &"plastic", &"rope", &"scrap", &"cloth", &"glass", &"stone", &"twine", &"palm_leaf", &"sand", &"charcoal"] ## what they take
const FIRST := 900.0 ## seconds at home with something worth taking before the first raid
const BETWEEN := Vector2(1300.0, 2000.0) ## and before each one after that
const WORTH := 24 ## how much of the plain goods there has to be in the lockers
const SHARE := 0.3 ## the most one of them takes of any one thing
const HOME := 45.0 ## metres from the house that still count as being at home
const AWAY := 80.0 ## when everybody is further off than this they turn round
const OUT := 150.0 ## metres off the beach where the boat comes into sight
const SAILING := 2.4 ## metres a second
const LOOKS: Array[Dictionary] = [
	{"body": &"a", "skin": Color(0.78, 0.55, 0.42), "hair": Color(0.16, 0.12, 0.10), "shirt": Color(0.30, 0.13, 0.12), "leather": Color(0.24, 0.20, 0.18), "trousers": Color(0.18, 0.18, 0.20)},
	{"body": &"b", "skin": Color(0.62, 0.42, 0.30), "hair": Color(0.55, 0.30, 0.14), "shirt": Color(0.20, 0.22, 0.24), "leather": Color(0.36, 0.25, 0.16), "trousers": Color(0.30, 0.25, 0.18)},
	{"body": &"a", "skin": Color(0.90, 0.68, 0.54), "hair": Color(0.62, 0.60, 0.56), "shirt": Color(0.34, 0.34, 0.20), "leather": Color(0.20, 0.17, 0.15), "trousers": Color(0.16, 0.20, 0.22)},
]
const WORN: Array[Dictionary] = [
	{&"body": &"tyre_vest", &"legs": &"work_trousers", &"feet": &"boots", &"head": &"cap"},
	{&"body": &"work_shirt", &"legs": &"work_trousers", &"feet": &"boots", &"hands": &"work_gloves"},
	{&"body": &"", &"legs": &"tyre_guards", &"feet": &"boots", &"head": &"welding_helmet"},
]

var stage := Stage.QUIET
var wait := FIRST ## seconds left, counted only while somebody is at home and there is something to take
var land: Land
var world: World
var boat: Node3D = null
var raiders: Array[Raider] = []
var taken: Dictionary[StringName, int] = {}

var _from := Vector3.ZERO # where the boat comes from
var _beach := Vector3.ZERO # and where it runs up on the sand
var _along := 0.0 # metres from there
var _until_look := 0.0
var _busy := false # working out a way takes a few frames
var _ran := false
var _seen := 0.0


func _ready() -> void:
	add_to_group(&"kept")
	world = get_parent() as World
	land = Land.of(self)
	set_process(ON and world != null and land != null and ResourceLoader.exists(BODY))


func _process(delta: float) -> void:
	match stage:
		Stage.QUIET:
			_until_look -= delta
			if _until_look > 0.0 or _busy:
				return
			_until_look = 1.0
			if Visits.of(self) and Visits.of(self).on_the_way: # one boat at a time
				return
			if _somebody_within(HOME) and _worth() >= WORTH:
				wait -= 1.0
				if wait <= 0.0:
					come()
		Stage.COMING:
			_along = maxf(_along - SAILING * delta, 0.0)
			_float(1.0)
			if not _somebody_within(AWAY):
				_leave()
			elif _along <= 0.0 and not _busy:
				_land_them()
		Stage.ASHORE:
			_float(1.0)
			_seen += delta
			if not _somebody_within(AWAY): # not while you are all away, so what they hold goes back
				_put_back()
				_leave()
			elif (_seen > 6.0 or not raiders.is_empty()) and raiders.all(func(r: Raider) -> bool: return r.doing == Raider.Doing.GONE):
				for r in raiders:
					for kind in r.bag:
						taken[kind] = taken.get(kind, 0) + r.bag[kind]
				if not taken.is_empty():
					_tell("They got away with %s" % words_for(taken), 6.0)
				elif _ran:
					_tell("You drove them off", 5.0)
				else:
					_tell("The raiders found no way in and left", 5.0)
				_leave()
		Stage.LEAVING:
			_along += SAILING * 1.5 * delta
			_float(-1.0)
			if _along > OUT:
				boat.queue_free()
				boat = null
				stage = Stage.QUIET


# ---------------------------------------------------------------- what is there to take

func _plots() -> Array[Plot]:
	return land.plots.filter(func(p: Plot) -> bool: return not p.deck.floors.is_empty())


func _lockers(plot: Plot) -> Array[Locker]:
	var out: Array[Locker] = []
	for thing in plot.deck.things():
		if thing is Locker and plain_in(thing as Locker) > 0:
			out.append(thing as Locker)
	return out


func plain_in(locker: Locker) -> int:
	var n := 0
	for kind in PLAIN:
		n += locker.goods.get(kind, 0)
	return n


func _worth() -> int:
	var n := 0
	for plot in _plots():
		for locker in _lockers(plot):
			n += plain_in(locker)
	return n


## Is one of you this close to a house?
func _somebody_within(far: float) -> bool:
	for who in world.players:
		if is_instance_valid(who):
			for plot in _plots():
				if who.global_position.distance_to(plot.to_global(Deck.centre_of(plot.deck.floors.keys()[0]))) < far:
					return true
	return false


## What one of them takes out of a locker: some of the two or three things there is most of.
func take_from(locker: Locker) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	var kinds := PLAIN.filter(func(k: StringName) -> bool: return locker.goods.get(k, 0) > 2)
	kinds.sort_custom(func(a: StringName, b: StringName) -> bool: return locker.goods[a] > locker.goods[b])
	for kind: StringName in kinds.slice(0, 3):
		var n := locker.take(kind, clampi(roundi(locker.goods[kind] * SHARE), 1, 10))
		if n > 0:
			out[kind] = n
	return out


## Puts what a raider had in a sack on the ground.
func drop(goods: Dictionary, at: Vector3) -> void:
	var sack := Loose.of(self).drop(&"sack", Transform3D(Basis(Vector3.UP, randf() * TAU), at + Vector3.UP * 0.6), Vector3.ZERO) as Sack
	for kind: StringName in goods:
		sack.goods[kind] = sack.goods.get(kind, 0) + int(goods[kind])


func somebody_ran() -> void:
	_ran = true
	for r in raiders: # it takes the heart out of the others
		if is_instance_valid(r) and not r.scared:
			r.startle()


func _put_back() -> void:
	for r in raiders:
		if is_instance_valid(r.locker):
			for kind in r.bag:
				r.locker.put(kind, r.bag[kind])
		r.bag = {}


static func words_for(goods: Dictionary) -> String:
	var parts: Array[String] = []
	for kind: StringName in goods:
		parts.append("%d %s" % [goods[kind], Catalogue.GOODS[kind].to_lower()])
	return parts[0] if parts.size() == 1 else ", ".join(parts.slice(0, -1)) + " and " + parts[-1]


func _tell(text: String, seconds: float) -> void:
	for who in world.players:
		if is_instance_valid(who):
			who.say(text, seconds)


# ---------------------------------------------------------------- the boat

## The boat comes into sight.
func come() -> void:
	_busy = true
	var spot := await _find_a_beach()
	_busy = false
	wait = randf_range(BETWEEN.x, BETWEEN.y)
	if spot.is_empty() or stage != Stage.QUIET:
		return
	_from = spot[0]
	_beach = spot[1]
	_along = _from.distance_to(_beach)
	_ran = false
	_seen = 0.0
	taken.clear()
	raiders.clear()
	boat = (load(BOAT) as PackedScene).instantiate() as Node3D
	add_child(boat)
	for i in _crew():
		var body := (load(BODY) as PackedScene).instantiate() as Node3D
		boat.add_child(body)
		body.position = Vector3(0.0, 0.28, -0.7 + i * 0.75)
		_dress(body, i)
		body.set(&"act", &"sit")
	_float(1.0)
	stage = Stage.COMING
	WorldSounds.play_at(&"boat_horn", boat.global_position.lerp(world.player.global_position, 0.7), 2.0, 0.8)
	WorldSounds.loop(&"engine_run", boat, -10.0, 9.0, 130.0)
	_tell("A boat on the horizon, coming for your stores. Shut the door, or be there to face them", 9.0)


func _crew() -> int:
	return 2 if _worth() < 120 else 3


func _dress(body: Node, i: int) -> void:
	if body.has_method(&"wear"):
		body.call(&"wear", LOOKS[i % LOOKS.size()])
		body.call(&"dress", WORN[i % WORN.size()])


## Sets the boat on the water at its place along the way.
func _float(ahead: float) -> void:
	var out := (_from - _beach).normalized()
	var p := _beach + out * _along
	var side := out.cross(Vector3.UP)
	var y := Sea.height_at(p.x, p.z)
	var pitch := Sea.height_at(p.x + out.x, p.z + out.z) - Sea.height_at(p.x - out.x, p.z - out.z)
	var roll := Sea.height_at(p.x + side.x, p.z + side.z) - Sea.height_at(p.x - side.x, p.z - side.z)
	var floor_here := land.ground_at(p)
	p.y = maxf(y, floor_here + 0.12)
	var turn := lerp_angle(boat.rotation.y, atan2(out.x * ahead, out.z * ahead), 1.0 if _along > OUT - 1.0 and ahead > 0.0 else 0.03)
	boat.global_transform = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, pitch * 0.3 * ahead) * Basis(Vector3.BACK, roll * 0.3), p)


## [where the boat comes from, where it lands], or nothing if there is no clear water.
func _find_a_beach() -> Array[Vector3]:
	var best: Array[Vector3] = []
	var least := 1e6
	var plots := _plots()
	if plots.is_empty():
		return best
	var home := plots[0].to_global(Deck.centre_of(plots[0].deck.floors.keys()[0]))
	for i in 24:
		if i % 3 == 0:
			await get_tree().physics_frame
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 24.0)
		var far := 0
		for d in range(70, 4, -1): # in from the sea until it touches
			if land.ground_at(home + way * d) > -0.45:
				far = d
				break
		if far < 8 or far > 66:
			continue
		var shore := Vector3(home.x, 0.0, home.z) + way * (far + 1.6)
		var clear := true
		for d in range(4, int(OUT), 4):
			if land.ground_at(shore + way * d) > -0.7:
				clear = false
		var raft := world.ship.global_position
		var line := Geometry3D.get_closest_point_to_segment(Vector3(raft.x, 0.0, raft.z), shore, shore + way * OUT)
		if clear and line.distance_to(Vector3(raft.x, 0.0, raft.z)) > 14.0 and far < least:
			least = far
			best = [shore + way * OUT, shore]
	return best


# ---------------------------------------------------------------- ashore

func _land_them() -> void:
	_busy = true
	var ways := await _find_ways()
	_busy = false
	if stage != Stage.COMING:
		return
	stage = Stage.ASHORE
	WorldSounds.play_at(&"scrape", boat.global_position, -8.0, 0.8)
	var n := 0
	for body: Node in boat.get_children():
		if body.has_method(&"wear"):
			(body as Node3D).visible = ways.is_empty()
			n += 1
	if ways.is_empty(): # they look and there is no way to any of it
		return
	for i in n:
		var one: Array = ways[i % ways.size()]
		var r := Raider.new()
		r.raid = self
		r.locker = one[0]
		r.way.assign(one[1])
		r.on_sand.assign(one[2])
		r.set_process(false)
		add_child(r)
		_dress(r.body, i)
		raiders.append(r)
		get_tree().create_timer(0.6 + i * 1.6, false).timeout.connect(r.set_process.bind(true))


func _leave() -> void:
	for r in raiders:
		if is_instance_valid(r):
			r.queue_free()
	raiders.clear()
	for body: Node in boat.get_children():
		if body.has_method(&"wear"):
			(body as Node3D).visible = true
	stage = Stage.LEAVING


## Every locker they can walk to, as [locker, the points on the way, which of those are on the sand].
func _find_ways() -> Array[Array]:
	var out: Array[Array] = []
	for plot in _plots():
		var lockers := _lockers(plot)
		if lockers.is_empty():
			continue
		var grid := await _map(plot)
		for locker in lockers:
			if not is_instance_valid(locker):
				continue
			var way := _way_to(plot, locker, grid)
			if not way.is_empty():
				out.append([locker, way[0], way[1]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return plain_in(a[0]) > plain_in(b[0]))
	return out


## Where you can walk between the beach and the house, in squares of a metre.
func _map(plot: Plot) -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	var box := Rect2(_beach.x, _beach.z, 0, 0)
	for cell in plot.deck.floors:
		var p := plot.to_global(Deck.centre_of(cell))
		box = box.expand(Vector2(p.x, p.z))
	box = box.grow(9.0)
	grid.region = Rect2i(box)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var ball := SphereShape3D.new()
	ball.radius = 0.42
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	ask.collision_mask = 3 # trees, rocks and what is built
	var space := get_world_3d().direct_space_state
	for y in range(grid.region.position.y, grid.region.end.y):
		if y % 4 == 0:
			await get_tree().physics_frame
		for x in range(grid.region.position.x, grid.region.end.x):
			var h := land.ground_at(Vector3(x, 0, y))
			ask.transform = Transform3D(Basis.IDENTITY, Vector3(x, h + 0.95, y))
			if h < -1.0 or not space.intersect_shape(ask, 1).is_empty():
				grid.set_point_solid(Vector2i(x, y))
	return grid


## [the points, which of them are on the sand] from the boat to a locker, or nothing.
func _way_to(plot: Plot, locker: Locker, grid: AStarGrid2D) -> Array:
	var deck := plot.deck
	var goal := Deck.cell_at(plot.to_local(locker.global_position))
	var back: Dictionary[Vector2i, Vector2i] = {goal: goal} # each floor piece, and the next one on the way to the locker
	var line: Array[Vector2i] = [goal]
	var best: Array = []
	var least := 1e6
	while not line.is_empty():
		var cell: Vector2i = line.pop_front()
		for side in 4:
			var next: Vector2i = cell + Deck.SIDES[side]
			if not _is_open(deck, cell, side):
				continue
			if deck.floors.has(next):
				if not back.has(next) and deck.floors[next].thing == null:
					back[next] = cell
					line.append(next)
				continue
			var outside := _foot(plot, cell, side)
			if outside == Vector3.INF:
				continue
			var path := grid.get_point_path(_free(grid, _beach), _free(grid, outside))
			if path.is_empty() or path.size() + back.size() * 0.1 >= least:
				continue
			least = path.size()
			var points: Array[Vector3] = []
			var sand: Array[bool] = []
			for p in path:
				points.append(Vector3(p.x, maxf(land.ground_at(Vector3(p.x, 0, p.y)), -0.9), p.y))
				sand.append(true)
			points.append(outside)
			sand.append(true)
			var edge := Deck.centre_of(cell) + Vector3(Deck.SIDES[side].x, 0, Deck.SIDES[side].y) * 0.68
			points.append(plot.to_global(edge))
			sand.append(false)
			var c := cell
			while c != goal:
				points.append(plot.to_global(Deck.centre_of(c)))
				sand.append(false)
				c = back[c]
			best = [points, sand]
	return best


## Can you walk over this edge of a floor piece? Not through a wall or a shut door.
func _is_open(deck: Deck, cell: Vector2i, side: int) -> bool:
	var part: Frame.Part = deck.frame.parts.get(Frame.edge(cell, side, 0))
	return part == null or (part.node is Door and (part.node as Door).open)


## The ground at the bottom of the steps on this edge, or just off it where the floor is low. INF if it is too high to climb.
func _foot(plot: Plot, cell: Vector2i, side: int) -> Vector3:
	var out := Vector3(Deck.SIDES[side].x, 0, Deck.SIDES[side].y)
	var up := plot.global_position.y - land.ground_at(plot.to_global(Deck.centre_of(cell) + out * 1.4))
	var far := 1.45
	if plot.deck.frame.parts.get(Vector4i(cell.x, cell.y, Frame.Place.SIDE + side, 0)) != null:
		far = 1.1 + up * 1.43
	elif up > 0.55:
		return Vector3.INF
	var p := plot.to_global(Deck.centre_of(cell) + out * far)
	p.y = land.ground_at(p)
	return p


## The nearest square to this place that is free.
func _free(grid: AStarGrid2D, at: Vector3) -> Vector2i:
	var middle := Vector2i(roundi(at.x), roundi(at.z))
	var best := middle
	var least := 1e6
	for y in range(-4, 5):
		for x in range(-4, 5):
			var c := middle + Vector2i(x, y)
			if grid.is_in_boundsv(c) and not grid.is_point_solid(c) and Vector2(c.x - at.x, c.y - at.z).length() < least:
				least = Vector2(c.x - at.x, c.y - at.z).length()
				best = c
	return best


# ---------------------------------------------------------------- saving

func pack() -> Dictionary:
	var carried := {}
	for r in raiders:
		if is_instance_valid(r):
			for kind in r.bag:
				carried[String(kind)] = carried.get(String(kind), 0) + r.bag[kind]
	return {"wait": wait, "carried": carried}


## A raid that was going on is over when you come back, and what they had in their hands is in a locker again.
func unpack(d: Dictionary) -> void:
	wait = Saves.number(d, "wait", FIRST, 60.0, BETWEEN.y)
	var carried := Saves.part(d, "carried")
	if not carried.is_empty():
		_give_back.call_deferred(carried)


func _give_back(carried: Dictionary) -> void:
	for plot in _plots():
		for thing in plot.deck.things():
			if thing is Locker:
				for kind: Variant in carried:
					if kind is String and StringName(kind) in PLAIN:
						(thing as Locker).put(StringName(kind), int(Saves.number(carried, kind, 0.0, 0.0, 60.0)))
				return
