class_name RoofShape
extends RefCounted
## Works out the shape of a roof from nothing but which pieces of it there are.
##
## Every part of a roof is as high as it is far from the nearest edge. That makes hips, ridges and valleys fall out by
## themselves, whatever the house looks like. Each piece is cut in four and every quarter in two, along the fold.
## A piece that has been worked out once is kept, so a roof of forty pieces is mostly put together from old ones.

const HALF := Deck.CELL / 2.0
const RISE := 0.5 ## how much higher the roof is one quarter further in
const STEEPEST := 5 ## quarters from the edge where it stops rising
const EAVE := 0.36 ## how far it sticks out past the walls
const THICK: Dictionary[StringName, float] = {&"roof_palm": 0.15, &"roof_tin": 0.03}
const CORNERS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(2, 0), Vector2i(2, 2), Vector2i(0, 2)] ## of a piece, in quarters, the way round that a clock goes
const POLE_SIDES := 5

static var _kept: Dictionary[Array, Array] = {}


## One list of corners being filled in.
class Sheet:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var tints := PackedColorArray()

	func corner(p: Vector3, n: Vector3, uv: Vector2, tint: Color) -> void:
		points.append(p)
		normals.append(n)
		uvs.append(uv)
		tints.append(tint)

	func mesh() -> ArrayMesh:
		if points.is_empty():
			return null
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = points
		a[Mesh.ARRAY_NORMAL] = normals
		a[Mesh.ARRAY_TEX_UV] = uvs
		a[Mesh.ARRAY_COLOR] = tints
		var st := SurfaceTool.new()
		st.create_from_arrays(a)
		st.generate_tangents()
		return st.commit()


# ---------------------------------------------------------------- how high it is where

## For every corner and middle of these pieces, how many quarters it is from the open air. "closed" says whether a place
## without a roof piece counts as roofed all the same, because the house goes on there.
static func heights(cells: Dictionary, closed: Callable) -> Dictionary:
	var out := {}
	var todo := {}
	for cell: Vector2i in cells:
		for x in 3:
			for y in 3:
				todo[cell * 2 + Vector2i(x, y)] = true
	var edge: Array[Vector2i] = []
	for p: Vector2i in todo:
		var open := false
		for c in _touching(p):
			open = open or not (cells.has(c) or closed.call(c, cells))
		if open:
			out[p] = 0
			edge.append(p)
	var far := 0
	while not edge.is_empty():
		far += 1
		var next: Array[Vector2i] = []
		for p in edge:
			for x in range(-1, 2):
				for y in range(-1, 2):
					var q := p + Vector2i(x, y)
					if todo.has(q) and not out.has(q):
						out[q] = mini(far, STEEPEST)
						next.append(q)
		edge = next
	for p: Vector2i in todo: # nothing open anywhere near it
		if not out.has(p):
			out[p] = STEEPEST
	return out


## The pieces that touch a point counted in quarters.
static func _touching(p: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(floori((p.x - 1) / 2.0), floori(p.x / 2.0) + 1):
		for y in range(floori((p.y - 1) / 2.0), floori(p.y / 2.0) + 1):
			out.append(Vector2i(x, y))
	return out


## Everything that decides what one piece looks like: nine heights, which sides are open, which way its corners lean out,
## and where a ridge runs along its bow or left side.
static func describe(cell: Vector2i, cells: Dictionary, high: Dictionary, closed: Callable) -> Array:
	var h := PackedInt32Array()
	for y in 3:
		for x in 3:
			h.append(high[cell * 2 + Vector2i(x, y)])
	var open := 0
	for i in 4:
		var c := cell + Deck.SIDES[i]
		if not cells.has(c) and not closed.call(c, cells):
			open |= 1 << i
	var lean := PackedInt32Array()
	for at in CORNERS:
		var corner := cell + at / 2 # the corner of four pieces
		var out := Vector2i.ZERO
		for c: Vector2i in [corner - Vector2i.ONE, corner - Vector2i(0, 1), corner, corner - Vector2i(1, 0)]:
			if cells.has(c):
				for side in Deck.SIDES:
					var n := c + side
					if (n.x == corner.x or n.x == corner.x - 1) and (n.y == corner.y or n.y == corner.y - 1) and not cells.has(n) and not closed.call(n, cells):
						out += side
		out = out.clampi(-1, 1)
		lean.append_array([out.x, out.y])
	var ridge := 0
	for i in 2: # along the bow side, and along the left one
		for k in 2:
			var a := cell * 2 + (Vector2i(k, 0) if i == 0 else Vector2i(0, k))
			var b := a + (Vector2i(1, 0) if i == 0 else Vector2i(0, 1))
			var over := Vector2i(0, 1) if i == 0 else Vector2i(1, 0)
			if high[a] == high[b] and high.has(a - over) and high.has(b - over) and high[a] > high[a - over] and high[a] > high[b - over] and high[a] > high[a + over] and high[b] > high[b + over]:
				ridge |= 1 << (i * 2 + k)
	return [h, open, lean, ridge]


# ---------------------------------------------------------------- one piece

## The meshes for one piece: what covers it, and the poles that hold it up. The third is its solid top, as a list of corners.
static func piece(look: StringName, like: Array) -> Array:
	var key := [look, like]
	if not _kept.has(key):
		_kept[key] = _make(look, like)
	return _kept[key]


static func _make(look: StringName, like: Array) -> Array:
	var h: PackedInt32Array = like[0]
	var open: int = like[1]
	var lean: PackedInt32Array = like[2]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(like)
	var cover := Sheet.new()
	var poles := Sheet.new()
	var top := PackedVector3Array()
	var thick := THICK[look]
	var at := func(x: int, y: int) -> Vector3: return Vector3((x - 1) * HALF, h[y * 3 + x] * RISE, (y - 1) * HALF)
	for x in 2:
		for y in 2:
			var a: Vector3 = at.call(x, y)
			var b: Vector3 = at.call(x + 1, y)
			var c: Vector3 = at.call(x + 1, y + 1)
			var d: Vector3 = at.call(x, y + 1)
			var fold := absf(a.y - c.y) >= absf(b.y - d.y)
			var shade := 0.80 if look == &"roof_palm" else rng.randf_range(0.84, 1.06)
			for t: Array in ([[a, b, c], [a, c, d]] if fold else [[a, b, d], [b, c, d]]):
				_flat(cover, look, t[0], t[1], t[2], thick, shade, rng)
				top.append_array([t[0] + Vector3.UP * thick, t[1] + Vector3.UP * thick, t[2] + Vector3.UP * thick])
			_poles(poles, a, b, c, d, fold)
			var up := Vector3.UP * (thick + 0.01)
			if fold and a.y != c.y and is_equal_approx(b.y, d.y) and (b.y + d.y) < (a.y + c.y) + 0.01 and minf(a.y, c.y) == minf(b.y, d.y):
				_ridge(cover, look, a + up, c + up, rng)
			elif not fold and b.y != d.y and is_equal_approx(a.y, c.y) and minf(b.y, d.y) == minf(a.y, c.y):
				_ridge(cover, look, b + up, d + up, rng)
	# Ridges inside the piece, and the ones along two of its sides. The other two belong to its neighbours.
	var up := Vector3.UP * (thick + 0.01)
	for k in 2:
		if h[3 + k] == h[4 + k] and h[3 + k] > h[k] and h[4 + k] > h[k + 1] and h[3 + k] > h[6 + k] and h[4 + k] > h[7 + k]:
			_ridge(cover, look, (at.call(k, 1) as Vector3) + up, (at.call(k + 1, 1) as Vector3) + up, rng)
		if h[1 + 3 * k] == h[4 + 3 * k] and h[1 + 3 * k] > h[3 * k] and h[4 + 3 * k] > h[3 + 3 * k] and h[1 + 3 * k] > h[2 + 3 * k] and h[4 + 3 * k] > h[5 + 3 * k]:
			_ridge(cover, look, (at.call(1, k) as Vector3) + up, (at.call(1, k + 1) as Vector3) + up, rng)
		if like[3] & (1 << k):
			_ridge(cover, look, (at.call(k, 0) as Vector3) + up, (at.call(k + 1, 0) as Vector3) + up, rng)
		if like[3] & (4 << k):
			_ridge(cover, look, (at.call(0, k) as Vector3) + up, (at.call(0, k + 1) as Vector3) + up, rng)
	for i in 4:
		if open & (1 << i):
			_eave(cover, poles, top, look, i, lean, thick, rng)
	return [cover.mesh(), poles.mesh(), top]


## A bare triangle of roof, seen from above, and the same from below.
static func _flat(s: Sheet, look: StringName, a: Vector3, b: Vector3, c: Vector3, thick: float, shade: float, rng: RandomNumberGenerator) -> void:
	var n := (c - a).cross(b - a).normalized()
	var down := Vector3(n.x, 0.0, n.z)
	down = down.normalized() if down.length() > 0.01 else Vector3(0, 0, 1)
	var along := Vector3(-down.z, 0.0, down.x)
	var up := Vector3.UP * thick
	var stretch := 1.0 / maxf(n.y, 0.3)
	var uv := func(p: Vector3) -> Vector2: return Vector2(p.dot(along), p.dot(down) * stretch) * 0.6 + Vector2(0.5, 0.5)
	for p: Vector3 in [a, b, c]:
		s.corner(p + up, n, uv.call(p), Color(shade, shade, shade))
	for p: Vector3 in [a, c, b]:
		s.corner(p, -n, uv.call(p), Color(0.62, 0.62, 0.62))
	if look == &"roof_palm":
		_courses(s, a + up, b + up, c + up, n, down, along, rng)


## Bundles of leaf laid over one another in rows, each a little proud of the row below.
static func _courses(s: Sheet, a: Vector3, b: Vector3, c: Vector3, n: Vector3, down: Vector3, along: Vector3, rng: RandomNumberGenerator) -> void:
	var fall := (down - n * down.dot(n)).normalized() # down the slope
	if n.y > 0.999:
		fall = down
	var low := 1e6
	var high := -1e6
	for p: Vector3 in [a, b, c]:
		low = minf(low, p.dot(down))
		high = maxf(high, p.dot(down))
	var first := ceilf((low + 0.02) / 0.25) * 0.25 - 0.02
	while first < high:
		# where this row crosses the triangle
		var from := 1e6
		var to := -1e6
		for edge: Array in [[a, b], [b, c], [c, a]]:
			var u := (edge[0] as Vector3).dot(down)
			var v := (edge[1] as Vector3).dot(down)
			if (u - first) * (v - first) <= 0.0 and not is_equal_approx(u, v):
				var across := (edge[0] as Vector3).lerp(edge[1], (first - u) / (v - u)).dot(along)
				from = minf(from, across)
				to = maxf(to, across)
		var x := from + rng.randf_range(0.0, 0.05)
		while x < to:
			var wide := rng.randf_range(0.15, 0.23)
			var long := rng.randf_range(0.29, 0.38)
			var root := along * (x + wide * 0.4) + down * (first + rng.randf_range(-0.03, 0.03))
			root.y = a.y - ((root - a).x * n.x + (root - a).z * n.z) / n.y
			_bundle(s, root + n * 0.008, fall.rotated(n, rng.randf_range(-0.10, 0.10)), n, wide, long, 0.045, rng)
			x += wide * 0.80
		first += 0.25


## One bundle, wide where it is tied and ragged at the tip.
static func _bundle(s: Sheet, root: Vector3, fall: Vector3, n: Vector3, wide: float, long: float, proud: float, rng: RandomNumberGenerator) -> void:
	var side := fall.cross(n).normalized() * wide * 0.5
	var tip := root + fall * long + n * proud
	var tone := rng.randf_range(0.86, 1.10)
	var warm := rng.randf_range(0.93, 1.03)
	var dark := Color(tone * 0.66, tone * 0.66 * warm, tone * 0.62)
	var light := Color(tone * 1.04, tone * 1.04 * warm, tone)
	var u := rng.randf()
	var face := (n + fall * -0.12).normalized()
	var mid := tip + side * rng.randf_range(-0.3, 0.3)
	var spots: Array[Vector3] = [root - side, root + side, tip + side * rng.randf_range(0.55, 0.95), mid + fall * rng.randf_range(0.01, 0.05), tip - side * rng.randf_range(0.55, 0.95)]
	var uvs: Array[Vector2] = [Vector2(u, 0), Vector2(u + wide, 0), Vector2(u + wide * 0.9, long), Vector2(u + wide * 0.5, long * 1.1), Vector2(u + wide * 0.1, long)]
	for t: Array in [[0, 2, 1], [0, 3, 2], [0, 4, 3]]:
		for i: int in t:
			s.corner(spots[i], face, uvs[i] * 0.6, dark if i < 2 else light)


## What runs along a fold: a thick roll of leaf, or a bent strip of metal.
static func _ridge(s: Sheet, look: StringName, a: Vector3, b: Vector3, rng: RandomNumberGenerator) -> void:
	if look == &"roof_palm":
		_pole(s, a + Vector3.UP * 0.02, b + Vector3.UP * 0.02, 0.085, Color(0.92, 0.88, 0.80), 0.6)
		var way := (b - a).normalized()
		var side := way.cross(Vector3.UP).normalized()
		var x := 0.05
		while x < a.distance_to(b): # leaf folded over it to both sides
			for sign: float in [-1.0, 1.0]:
				var fall := (side * sign + Vector3.DOWN * 0.62).normalized()
				_bundle(s, a + way * (x + rng.randf_range(-0.03, 0.03)) + Vector3.UP * 0.105, fall, (side * sign * 0.5 + Vector3.UP).normalized(), 0.21, rng.randf_range(0.27, 0.34), 0.03, rng)
			x += 0.155
	else:
		_pole(s, a, b, 0.045, Color(0.86, 0.80, 0.74), 0.6)


## The part that sticks out past the wall on one open side.
static func _eave(s: Sheet, poles: Sheet, top: PackedVector3Array, look: StringName, side: int, lean: PackedInt32Array, thick: float, rng: RandomNumberGenerator) -> void:
	var out := Vector3(Deck.SIDES[side].x, 0, Deck.SIDES[side].y)
	var first := CORNERS[side]
	var last := CORNERS[(side + 1) % 4]
	var spots: Array[Vector3] = []
	var outer: Array[Vector3] = []
	for k in 3:
		var p := Vector2(first).lerp(Vector2(last), k / 2.0)
		var here := Vector3((p.x - 1.0) * HALF, 0.0, (p.y - 1.0) * HALF)
		var way := out
		if k != 1:
			var i := (side + (1 if k == 2 else 0)) % 4
			way = Vector3(lean[i * 2], 0, lean[i * 2 + 1])
		spots.append(here)
		outer.append(here + way * EAVE + Vector3.DOWN * EAVE * RISE / HALF)
	var up := Vector3.UP * thick
	for k in 2:
		var a := spots[k]
		var b := spots[k + 1]
		var c := outer[k + 1]
		var d := outer[k]
		_flat(s, look, d, c, b, thick, 0.86, rng)
		_flat(s, look, d, b, a, thick, 0.86, rng)
		top.append_array([d + up, c + up, b + up, d + up, b + up, a + up])
		var cut := Color(0.7, 0.68, 0.62)
		for t: Array in [[c + up, d + up, d], [c + up, d, c]]: # the cut edge
			for p: Vector3 in t:
				s.corner(p, out, Vector2(p.dot(out.cross(Vector3.UP)), p.y) * 0.6, cut)
		if look == &"roof_palm": # a ragged fringe hangs over it
			var way := (c - d).normalized()
			var x := rng.randf_range(0.0, 0.08)
			var fall := (out * 0.55 + Vector3.DOWN).normalized()
			while x < d.distance_to(c):
				_bundle(s, d + way * x + up * 0.8 - out * 0.02, fall.rotated(out, rng.randf_range(-0.16, 0.16)), (out + Vector3.UP * 0.5).normalized(), rng.randf_range(0.13, 0.20), rng.randf_range(0.24, 0.40), 0.0, rng)
				x += 0.105
		_pole(poles, (a + b) * 0.5 + Vector3.DOWN * 0.03, (c + d) * 0.5 + Vector3.DOWN * 0.03, 0.034, Color(0.9, 0.86, 0.8), 0.385)


## The poles that hold up one quarter: one that runs up the slope or along the fold, and one across.
static func _poles(s: Sheet, a: Vector3, b: Vector3, c: Vector3, d: Vector3, fold: bool) -> void:
	var under := Vector3.DOWN * 0.03
	var tint := Color(0.92, 0.88, 0.82)
	var x := absf(a.y - b.y) + absf(d.y - c.y) # how much it climbs from left to right
	var z := absf(a.y - d.y) + absf(b.y - c.y)
	if x > 0.01 and z > 0.01:
		_pole(s, (a if fold else b) + under, (c if fold else d) + under, 0.042, tint, 0.385)
	elif x > 0.01:
		_pole(s, (a + d) * 0.5 + under, (b + c) * 0.5 + under, 0.034, tint, 0.385)
		_pole(s, (b if b.y > a.y else a) + under * 2.4, (c if b.y > a.y else d) + under * 2.4, 0.028, tint, 0.385)
	else:
		_pole(s, (a + b) * 0.5 + under, (d + c) * 0.5 + under, 0.034, tint, 0.385)
		if z > 0.01:
			_pole(s, (d if d.y > a.y else a) + under * 2.4, (c if d.y > a.y else b) + under * 2.4, 0.028, tint, 0.385)


static func _pole(s: Sheet, a: Vector3, b: Vector3, thick: float, tint: Color, scale: float) -> void:
	var way := (b - a).normalized()
	var side := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized()
	var up := side.cross(way)
	var long := a.distance_to(b)
	for i in POLE_SIDES:
		var one := (i + 0.5) * TAU / POLE_SIDES
		var two := (i + 1.5) * TAU / POLE_SIDES
		var n1 := side * cos(one) + up * sin(one)
		var n2 := side * cos(two) + up * sin(two)
		var v1 := 0.42 + 0.16 * i / POLE_SIDES
		var v2 := 0.42 + 0.16 * (i + 1) / POLE_SIDES
		for p: Array in [[a + n1 * thick, n1, Vector2(0, v1)], [a + n2 * thick, n2, Vector2(0, v2)], [b + n2 * thick, n2, Vector2(long * scale, v2)],
				[a + n1 * thick, n1, Vector2(0, v1)], [b + n2 * thick, n2, Vector2(long * scale, v2)], [b + n1 * thick, n1, Vector2(long * scale, v1)]]:
			s.corner(p[0], p[1], p[2], tint)


# ---------------------------------------------------------------- a whole roof

## Joins pieces into one mesh for each paint. "pieces" is a list of [mesh, where it goes].
static func join(pieces: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	var any := false
	for p: Array in pieces:
		if p[0]:
			st.append_from(p[0], 0, p[1])
			any = true
	return st.commit() if any else null
