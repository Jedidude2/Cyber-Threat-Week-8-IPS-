class_name SeaChart
extends RefCounted
## A map of where the water is deep enough for a boat, and the way through it.
##
## It feels for the bottom with a few rays at a time, so making it never holds up the game. Call feel() every physics step
## until "done" is true, or feel_all() to have it at once. Then way() finds a route that keeps well clear of land.

const CELL := 6.0 ## metres
const FROM := Vector2i(-58, -137) ## the first cell. The map reaches a little beyond the end of the sea, see places.gd
const SIZE := Vector2i(160, 194) ## and this many cells from there
const DEEP := 2.0 ## how much water a boat wants under its waterline, in metres
const SOLID := 1 | 16 ## rocks, trees and wreckage, and the land and sea bed
const KEEP_OFF := 2.3 ## cells between a route and anything that is too shallow

var done := false

var _next := 0
var _shallow := PackedByteArray()
var _found: Array[Vector2i] = []
var _widened := 0
var _grid := AStarGrid2D.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _box := PhysicsShapeQueryParameters3D.new()


func _init() -> void:
	_shallow.resize(SIZE.x * SIZE.y)
	_grid.region = Rect2i(FROM, SIZE)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	_ray.collision_mask = SOLID
	_ray.hit_from_inside = true
	var shape := BoxShape3D.new()
	shape.size = Vector3(CELL, DEEP + 1.5, CELL)
	_box.shape = shape
	_box.collision_mask = SOLID


func feel_all(space: PhysicsDirectSpaceState3D) -> void:
	while not done:
		feel(space, 2000)


func feel(space: PhysicsDirectSpaceState3D, cells := 18) -> void:
	if done:
		return
	for i in cells:
		if _next < _shallow.size():
			var cell := FROM + Vector2i(_next % SIZE.x, _next / SIZE.x)
			if _is_shallow(space, _centre(cell)):
				_shallow[_next] = 1
				_found.append(cell)
			_next += 1
		elif _widened < _found.size():
			_widen(_found[_widened])
			_widened += 1
		else:
			done = true
			return


func _is_shallow(space: PhysicsDirectSpaceState3D, at: Vector2) -> bool:
	_ray.from = Vector3(at.x, 9.0, at.y)
	_ray.to = Vector3(at.x, -DEEP, at.y)
	if not space.intersect_ray(_ray).is_empty():
		return true
	_box.transform.origin = Vector3(at.x, (1.5 - DEEP) / 2.0, at.y)
	return not space.intersect_shape(_box, 1).is_empty()


func _widen(cell: Vector2i) -> void:
	for x in range(-4, 5):
		for y in range(-4, 5):
			var c := cell + Vector2i(x, y)
			var far := Vector2(x, y).length()
			if far > 4.3 or not _grid.is_in_boundsv(c):
				continue
			if far <= KEEP_OFF:
				_grid.set_point_solid(c, true)
			else:
				_grid.set_point_weight_scale(c, 4.0)


# ---------------------------------------------------------------- questions

static func _centre(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * CELL


## What the map covers, in metres, less a little at the edge.
static func area() -> Rect2:
	return Rect2(Vector2(FROM) * CELL, Vector2(SIZE) * CELL).grow(-CELL * 3.0)


## Somebody from off the map comes onto it here, on their way to a point that is on it.
static func way_in(from: Vector2, to: Vector2) -> Vector2:
	var all := area()
	if all.has_point(from) or not all.has_point(to):
		return from
	var out := 0.0
	var in_ := 1.0
	for i in 12:
		var t := (out + in_) / 2.0
		if all.has_point(from.lerp(to, t)):
			in_ = t
		else:
			out = t
	return from.lerp(to, in_)


static func _cell(at: Vector2) -> Vector2i:
	return Vector2i((at / CELL).floor())


## May a boat's middle be here? Off the map it is all deep.
func is_open(at: Vector2) -> bool:
	var c := _cell(at)
	return not _grid.is_in_boundsv(c) or not _grid.is_point_solid(c)


## How much of the straight line between two points is open, 0 to 1.
func open_line(from: Vector2, to: Vector2) -> float:
	var n := maxi(int(from.distance_to(to) / 3.0), 1)
	var good := 0
	for i in n + 1:
		good += 1 if is_open(from.lerp(to, float(i) / n)) else 0
	return float(good) / (n + 1)


## A route from one point to another, with a point about every two metres. "round" is somewhere to keep "clear" metres away
## from, such as the raft. Empty if there is no way through.
func way(from: Vector2, to: Vector2, round := Vector2.INF, clear := 0.0) -> PackedVector2Array:
	var all := area()
	var a := _nearest_open(from.clamp(all.position, all.end))
	var b := _nearest_open(to.clamp(all.position, all.end))
	var shut: Array[Vector2i] = []
	if clear > 0.0:
		var r := ceili(clear / CELL)
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				var c := _cell(round) + Vector2i(x, y)
				if _grid.is_in_boundsv(c) and c != a and c != b and not _grid.is_point_solid(c) and _centre(c).distance_to(round) < clear:
					_grid.set_point_solid(c, true)
					shut.append(c)
	var cells := _grid.get_id_path(a, b)
	var line := PackedVector2Array([from])
	if cells.is_empty():
		for c in shut:
			_grid.set_point_solid(c, false)
		return PackedVector2Array()
	# Pull it straight wherever nothing is in the way.
	var points := PackedVector2Array([from])
	for c in cells.slice(1):
		points.append(_centre(c))
	points.append(to)
	var here := 0
	while here < points.size() - 1:
		var on := here + 1
		var reach := mini(here + 40, points.size() - 1)
		for k in range(reach, here + 1, -3):
			if _straight(points[here], points[k]):
				on = k
				break
		line.append(points[on])
		here = on
	for c in shut:
		_grid.set_point_solid(c, false)
	return smooth(line)


func _straight(a: Vector2, b: Vector2) -> bool:
	var n := maxi(int(a.distance_to(b) / 2.5), 1)
	for i in n + 1:
		if not is_open(a.lerp(b, float(i) / n)):
			return false
	return true


## Points every two metres along a line, with its corners rounded off.
static func smooth(line: PackedVector2Array, corner := 9) -> PackedVector2Array:
	var fine := PackedVector2Array()
	for i in line.size() - 1:
		var n := maxi(int(line[i].distance_to(line[i + 1]) / 2.0), 1)
		for k in n:
			fine.append(line[i].lerp(line[i + 1], float(k) / n))
	fine.append(line[line.size() - 1])
	for turn in 2:
		var next := fine.duplicate()
		var sum := Vector2.ZERO
		for i in fine.size():
			var r := mini(mini(i, fine.size() - 1 - i), corner)
			sum = Vector2.ZERO
			for k in range(i - r, i + r + 1):
				sum += fine[k]
			next[i] = sum / (r * 2 + 1)
		fine = next
	return fine


func _nearest_open(at: Vector2) -> Vector2i:
	var c := _cell(at)
	for r in 14:
		var best := Vector2i.ZERO
		var least := INF
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				var one := c + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == r and _grid.is_in_boundsv(one) and not _grid.is_point_solid(one) and _centre(one).distance_to(at) < least:
					least = _centre(one).distance_to(at)
					best = one
		if least < INF:
			return best
	return c


## Would a hull this long and wide float here, pointing this way? Feels under it right now, so it knows about everything solid.
func hull_fits(space: PhysicsDirectSpaceState3D, at: Vector2, yaw: float, long: float, wide: float) -> bool:
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2(-ahead.y, ahead.x)
	for i in 5:
		for k in 3:
			var p := at + ahead * long * 0.56 * (i / 2.0 - 1.0) + side * wide * 0.62 * (k - 1.0)
			_ray.from = Vector3(p.x, 6.0, p.y)
			_ray.to = Vector3(p.x, -1.7, p.y)
			if not space.intersect_ray(_ray).is_empty():
				return false
	return true
