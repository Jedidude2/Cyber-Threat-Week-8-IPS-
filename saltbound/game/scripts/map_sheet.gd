class_name MapSheet
extends Control
## A treasure map, drawn with a pen on old paper. No words and no numbers. It shows the island from above, with the same island
## from the sea over it, what stands out on it, and the way: stand at one mark, look past the next, and count the footprints.

const SIZE := Vector2(1024, 768)
const INK := Color(0.155, 0.095, 0.065)
const FAINT := Color(0.155, 0.095, 0.065, 0.50)
const RED := Color(0.60, 0.11, 0.07)
const SUNSET := Vector2(0.883, -0.469) ## the way the sun goes down

var land: LandMap
var way := {} ## the spot: see LandMap.spot_of()
var done := false ## somebody has dug it up

var _dice := RandomNumberGenerator.new()
var _grain := FastNoiseLite.new()
var _scale := 10.0 # dots for each metre
var _home := Vector2.ZERO # the middle of the island on the paper
var _count := 0
var _paper := load("res://assets/textures/map_paper.webp") as Texture2D # kept, or it is gone before it is drawn


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grain.frequency = 0.045


func show_way(new_land: LandMap, new_way: Dictionary, is_done := false) -> void:
	land = new_land
	way = new_way
	done = is_done
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(_paper, Rect2(Vector2.ZERO, SIZE), false)
	if land == null:
		return
	_dice.seed = hash(String(land.place)) + int(way.get("paces", 0)) * 7
	_count = 0
	_measure()
	_sea()
	_land()
	_from_the_sea()
	_sun()
	_the_way()


# ---------------------------------------------------------------- where things go

func _measure() -> void:
	var low := Vector2(INF, INF)
	var high := -low
	for line in land.shore:
		for p in line:
			var q := land.on_paper(p)
			low = low.min(q)
			high = high.max(q)
	if low.x > high.x:
		low = Vector2(-20, -20)
		high = -low
	var room := Rect2(190, 262, 650, 430)
	_scale = minf(room.size.x / maxf(high.x - low.x, 1.0), room.size.y / maxf(high.y - low.y, 1.0))
	_home = room.get_center() - (low + high) * 0.5 * _scale


func _at(p: Vector2) -> Vector2:
	return _home + land.on_paper(p) * _scale


# ---------------------------------------------------------------- the pen

## A line that somebody drew: it wavers, and it is thicker where the pen went slowly.
func _pen(points: PackedVector2Array, wide: float, colour := INK, shake := 1.3, gaps := 0.0) -> void:
	_count += 1
	var off := _count * 61.7
	var last := Vector2.INF
	var gone := 0.0
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var n := maxi(int(a.distance_to(b) / 7.0), 1)
		for k in n + (1 if i == points.size() - 2 else 0):
			var p := a.lerp(b, float(k) / n)
			var q := p + Vector2(_grain.get_noise_2d(gone * 4.0, off), _grain.get_noise_2d(gone * 4.0, off + 300.0)) * shake * 2.4
			var press := 0.72 + 0.55 * absf(_grain.get_noise_2d(gone * 1.6, off + 700.0)) * 2.0
			if last.is_finite() and not (gaps > 0.0 and _grain.get_noise_2d(gone * 2.6, off + 900.0) > 0.32 - gaps):
				draw_line(last, q, colour, wide * press, true)
				if wide > 3.0:
					draw_circle(q, wide * press * 0.5, colour)
			gone += 7.0
			last = q


func _blob(points: PackedVector2Array, fill: Color, line := 2.6) -> void:
	draw_colored_polygon(points, fill)
	var shut := points.duplicate()
	shut.append(points[0])
	_pen(shut, line, INK, 0.7)


# ---------------------------------------------------------------- land and water

func _sea() -> void:
	for line in land.shoals:
		_pen(_line(line), 1.5, FAINT, 1.0, 0.22)
	for i in 26: # little waves
		var p := Vector2(_dice.randf_range(70, 954), _dice.randf_range(250, 706))
		var back := (p - _home) / _scale
		var there := Vector2(land.down.y, -land.down.x) * back.x + land.down * back.y
		if land.height(there) > -2.6 or p.x < 210 and p.y > 560:
			continue
		var w := _dice.randf_range(12, 22)
		_pen(PackedVector2Array([p + Vector2(-w, 2), p + Vector2(-w * 0.5, -3), p + Vector2(0, 2), p + Vector2(w * 0.5, -3), p + Vector2(w, 2)]), 1.6, FAINT, 0.6)


func _line(from: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in from:
		out.append(_at(p))
	return out


func _land() -> void:
	for line in land.shore:
		var out := _line(line)
		if out.size() > 8 and out[0].distance_to(out[-1]) < 8.0:
			draw_colored_polygon(out, Color(0.72, 0.52, 0.27, 0.16))
	for line in land.rises:
		_pen(_line(line), 1.3, FAINT, 0.8, 0.30)
	for i in land.strokes.size() / 2:
		var a := _at(land.strokes[i * 2])
		var b := _at(land.strokes[i * 2 + 1])
		draw_line(a, a.lerp(b, 0.55), FAINT, 1.9, true)
		draw_line(a.lerp(b, 0.55), b, FAINT, 1.0, true)
	for line in land.shore:
		_pen(_line(line), 4.2, INK, 1.2)
	for r in land.rocks:
		_rock(_at(r), 5.5)
	var some: Array[Vector2] = []
	some.assign(land.trees)
	some.sort_custom(func(p: Vector2, q: Vector2) -> bool: return land.on_paper(p).y < land.on_paper(q).y)
	for t in some:
		_palm(_at(t), 25.0, 0.0, 1.9)
	for m in land.marks:
		_mark(m.look, _at(m.at), 62.0)


## What you see as you come in from the sea. Everything stands right above where it is on the map.
func _from_the_sea() -> void:
	var line := PackedVector2Array()
	var low := INF
	var high := -INF
	var top := 0.0
	for p in land.skyline:
		top = maxf(top, p.y)
		if p.y > 0.02:
			low = minf(low, p.x)
			high = maxf(high, p.x)
	if low > high:
		return
	const LEVEL := 196.0
	var up := minf(_scale * 1.55, (LEVEL - 58.0) / maxf(top, 1.0)) # hills look bigger from a small boat, as long as they fit
	for p in land.skyline:
		if p.x >= low - 0.6 and p.x <= high + 0.6:
			line.append(Vector2(_home.x + p.x * _scale, LEVEL - maxf(p.y, 0.0) * up))
	var body := line.duplicate()
	body.append(Vector2(line[-1].x, LEVEL + 1.0))
	body.append(Vector2(line[0].x, LEVEL + 1.0))
	draw_colored_polygon(body, Color(0.72, 0.52, 0.27, 0.20))
	var some: Array[Vector2] = []
	some.assign(land.trees)
	some.sort_custom(func(p: Vector2, q: Vector2) -> bool: return land.on_paper(p).y < land.on_paper(q).y)
	for t in some:
		_palm(Vector2(_home.x + land.on_paper(t).x * _scale, LEVEL - land.height(t) * up), 48.0, 0.0, 1.9)
	for m in land.marks:
		if m.look == &"arch":
			_opening(Vector2(_home.x + land.on_paper(m.at).x * _scale, LEVEL), 7.0 * _scale, 6.6 * up)
		if float(m.tall) > 0.8:
			_mark(m.look, Vector2(_home.x + land.on_paper(m.at).x * _scale, LEVEL - land.height(m.at) * up), clampf(float(m.tall) * 11.0, 24.0, 70.0))
	for i in line.size() - 1: # shade on the slopes
		if i % 3 == 0 and line[i].y < LEVEL - 14.0:
			var down := _dice.randf_range(0.35, 0.8) * (LEVEL - line[i].y)
			draw_line(line[i] + Vector2(1, 3), line[i] + Vector2(-5, 3 + down), FAINT, 1.2, true)
	_pen(line, 3.0, INK, 0.8)
	_pen(PackedVector2Array([Vector2(line[0].x - 96, LEVEL + 1), Vector2(line[-1].x + 96, LEVEL + 1)]), 2.6, INK, 0.8)
	for i in 3:
		var y := LEVEL + 9.0 + i * 7.0
		_pen(PackedVector2Array([Vector2(line[0].x - 70 + i * 24, y), Vector2(line[-1].x + 70 - i * 30, y)]), 1.4, FAINT, 1.0, 0.45)


## Where the sun goes down, so that you can turn the map the right way round.
func _sun() -> void:
	var to := land.on_paper(SUNSET).normalized()
	var from := Vector2(512, 478)
	var far := minf(410.0 / maxf(absf(to.x), 0.01), 236.0 / maxf(absf(to.y), 0.01))
	var at := from + to * far
	at = Vector2(clampf(at.x, 108, 916), clampf(at.y, 262, 690))
	var half := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		half.append(at + Vector2(cos(a), sin(a)) * 23.0)
	draw_colored_polygon(half, Color(0.72, 0.30, 0.10, 0.42))
	_pen(half, 2.6, INK, 0.5)
	for i in 7:
		var a := PI + PI * (i + 0.5) / 7.0
		var way_out := Vector2(cos(a), sin(a))
		_pen(PackedVector2Array([at + way_out * 30.0, at + way_out * (40.0 if i % 2 == 0 else 46.0)]), 2.2, INK, 0.4)
	_pen(PackedVector2Array([at + Vector2(-46, 1), at + Vector2(46, 1)]), 2.4, INK, 0.6)
	_pen(PackedVector2Array([at + Vector2(-26, 9), at + Vector2(30, 9)]), 1.5, FAINT, 0.6)
	# and an arrow the way it goes
	var tail := at + Vector2(0, 26) - to * 34.0
	var tip := at + Vector2(0, 26) + to * 30.0
	_pen(PackedVector2Array([tail, tip]), 2.2, INK, 0.5)
	for turned: float in [2.55, -2.55]:
		_pen(PackedVector2Array([tip, tip + to.rotated(turned) * 13.0]), 2.2, INK, 0.3)


# ---------------------------------------------------------------- the way to the spot

func _the_way() -> void:
	if land.marks.size() < 2 or way.is_empty():
		return
	var a := _at(land.marks[int(way.a) % land.marks.size()].at)
	var b := _at(land.marks[int(way.b) % land.marks.size()].at)
	var x := _at(land.spot_of(way))
	var on := (b - a).normalized()
	# an eye beside the first mark, and the line it looks along
	var side := Vector2(-on.y, on.x)
	var eye := a - on * 40.0
	eye = Vector2(clampf(eye.x, 70, 954), clampf(eye.y, 236, 704))
	if land.marks[int(way.a) % land.marks.size()].get("far", false): # nobody can stand there, so look back at it from the other side
		on = -on
		side = -side
		eye = x + (x - b).normalized() * 44.0
		_eye(eye, (a - b).normalized())
		on = -on
		eye = a - on * 4.0
	else:
		_eye(eye, on)
	var from := eye + on * 24.0
	var long := from.distance_to(b)
	var gone := 0.0
	while gone < long - 10.0:
		var far_from_a := absf((from + on * gone).distance_to(a))
		if far_from_a > 20.0:
			draw_line(from + on * gone, from + on * minf(gone + 9.0, long), RED, 2.4, true)
		gone += 16.0
	# one footprint for each pace
	var paces := int(way.paces)
	for i in paces:
		var p := b.lerp(x, (i + 0.62) / paces) + side * (3.8 if i % 2 == 0 else -3.8)
		_foot(p, on, clampf(_scale * 0.62, 5.0, 11.0))
	_cross(x, 15.0)
	# and the same again in the corner, big enough to count, in fives
	var wide := 0.0
	for i in paces:
		wide += 21.0 + (14.0 if i % 5 == 4 else 0.0)
	var at := Vector2(512 - wide * 0.5, 716)
	for i in paces:
		_foot(at + Vector2(0, 4 if i % 2 == 0 else -4), Vector2.RIGHT, 9.0)
		at.x += 21.0 + (14.0 if i % 5 == 4 else 0.0)
	_cross(at + Vector2(10, 0), 10.0)
	if done:
		draw_arc(x, 27.0, 0.3, TAU + 0.1, 28, INK, 3.0, true)
		draw_arc(x, 31.0, 0.0, TAU - 0.4, 28, INK, 1.8, true)


func _cross(at: Vector2, big: float) -> void:
	_pen(PackedVector2Array([at + Vector2(-big, -big * 0.9), at + Vector2(big * 0.9, big)]), big * 0.38, RED, 0.5)
	_pen(PackedVector2Array([at + Vector2(big, -big), at + Vector2(-big * 0.95, big * 0.9)]), big * 0.38, RED, 0.5)


func _foot(at: Vector2, on: Vector2, long: float) -> void:
	var side := Vector2(-on.y, on.x)
	for part: Array in [[0.18, 0.34], [-0.42, 0.25]]: # the ball of the foot and the heel
		var c := at + on * long * float(part[0])
		var shape := PackedVector2Array()
		for i in 10:
			var t := TAU * i / 10.0
			shape.append(c + on * cos(t) * long * float(part[1]) * 1.25 + side * sin(t) * long * float(part[1]) * 0.86)
		draw_colored_polygon(shape, RED)


func _eye(at: Vector2, on: Vector2) -> void:
	var side := Vector2(-on.y, on.x)
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	for i in 9:
		var t := lerpf(-1.0, 1.0, i / 8.0)
		var bend := 1.0 - t * t
		top.append(at + Vector2(t * 17.0, -9.0 * bend))
		low.append(at + Vector2(t * 17.0, 7.5 * bend))
	var all := top.duplicate()
	var back := low.duplicate()
	back.reverse()
	all.append_array(back)
	draw_colored_polygon(all, Color(0.95, 0.89, 0.74))
	_pen(top, 2.8, INK, 0.3)
	_pen(low, 1.8, INK, 0.3)
	draw_circle(at + on * 4.5, 5.2, INK)
	draw_circle(at + on * 4.5 + Vector2(-1.5, -2), 1.5, Color(0.95, 0.89, 0.74))
	for i: int in [2, 4, 6]:
		_pen(PackedVector2Array([top[i], top[i] + Vector2((i - 4) * 1.6, -6.0)]), 1.6, INK, 0.2)
	draw_line(at + on * 21.0 + side * 4.0, at + on * 26.0, RED, 2.2, true)
	draw_line(at + on * 21.0 - side * 4.0, at + on * 26.0, RED, 2.2, true)


# ---------------------------------------------------------------- little drawings. "at" is where each one meets the ground

func _mark(look: StringName, at: Vector2, tall: float) -> void:
	match look:
		&"palm_lean": _palm(at, tall * 1.05, 0.75, 3.0)
		&"palm": _palm(at, tall * 1.05, 0.12, 3.0)
		&"stump": _stump(at, tall * 0.62)
		&"split_rock": _split_rock(at, tall * 0.62)
		&"container": _container(at, tall * 0.75)
		&"dinghy": _dinghy(at, tall * 0.8)
		&"umbrella": _umbrella(at, tall * 0.9)
		&"arch": _arch(at, tall)
		&"spire": _spire(at, tall)
		&"cairn": _cairn(at, tall * 0.72)
		_: _rock(at, tall * 0.3)


func _palm(at: Vector2, tall: float, lean: float, line: float) -> void:
	var trunk := PackedVector2Array()
	for i in 6:
		var t := i / 5.0
		trunk.append(at + Vector2(lean * tall * (t * 0.55 + 0.45 * t * t) + sin(t * 2.6) * tall * 0.04, -tall * t * (1.0 - 0.25 * lean)))
	_pen(trunk, line * 1.25, INK, 0.3)
	var top := trunk[-1]
	for i in 7:
		var a := lerpf(-PI * 1.08, PI * 0.08, i / 6.0)
		var way_out := Vector2(cos(a), sin(a) * 0.62)
		var long := tall * 0.40
		var leaf := PackedVector2Array([top, top + way_out * long * 0.55 + Vector2(0, -long * 0.06), top + way_out * long + Vector2(0, long * 0.34)])
		_pen(leaf, line * 0.85, INK, 0.25)
		if tall > 40.0:
			for k in 3:
				var p := leaf[1].lerp(leaf[2], k / 3.0)
				draw_line(p, p + Vector2(way_out.x * 2.0, tall * 0.07), INK, line * 0.42, true)


func _rock(at: Vector2, big: float) -> void:
	var shape := PackedVector2Array()
	for p: Array in [[-1.1, 0.0], [-0.95, -0.7], [-0.3, -1.15], [0.5, -0.95], [1.05, -0.35], [1.15, 0.0]]:
		shape.append(at + Vector2(p[0], p[1]) * big)
	_blob(shape, Color(0.80, 0.70, 0.52), maxf(big * 0.24, 1.5))
	for i in 3:
		draw_line(at + Vector2(0.35 + i * 0.25, -0.7 + i * 0.16) * big, at + Vector2(0.15 + i * 0.25, -0.12) * big, FAINT, maxf(big * 0.12, 1.0), true)


func _split_rock(at: Vector2, tall: float) -> void:
	for side: float in [-1.0, 1.0]:
		var shape := PackedVector2Array()
		for p: Array in [[0.10, 0.02], [0.24, -0.98], [0.62, -0.92], [1.02, -0.45], [1.10, 0.03]]:
			shape.append(at + Vector2(float(p[0]) * side, float(p[1]) * (1.0 if side > 0.0 else 0.88)) * tall)
		_blob(shape, Color(0.80, 0.70, 0.52), 3.0)
		for i in 4:
			var x := (0.34 + i * 0.17) * side
			draw_line(at + Vector2(x, -0.72 + i * 0.12) * tall, at + Vector2(x - 0.08 * side, -0.10) * tall, INK if side > 0.0 else FAINT, 1.5, true)
	_pen(PackedVector2Array([at + Vector2(-0.10, 0.0) * tall, at + Vector2(0.0, -0.25) * tall, at + Vector2(0.10, 0.0) * tall]), 2.2, INK, 0.3)


func _stump(at: Vector2, tall: float) -> void:
	var w := tall * 0.52
	var body := PackedVector2Array([at + Vector2(-w * 1.55, 0), at + Vector2(-w * 1.02, -tall * 0.24), at + Vector2(-w * 0.94, -tall * 0.72), at + Vector2(w * 0.94, -tall * 0.72),
		at + Vector2(w * 1.02, -tall * 0.24), at + Vector2(w * 1.6, 0), at + Vector2(w * 0.7, -tall * 0.06), at + Vector2(0, tall * 0.05), at + Vector2(-w * 0.75, -tall * 0.05)])
	_blob(body, Color(0.76, 0.62, 0.42), 2.8)
	for ring: float in [1.0, 0.62, 0.28]:
		var top := PackedVector2Array()
		for i in 17:
			var t := TAU * i / 16.0
			top.append(at + Vector2(cos(t) * w * 0.96 * ring, -tall * 0.72 + sin(t) * w * 0.36 * ring))
		if ring == 1.0:
			draw_colored_polygon(top.slice(0, 16), Color(0.91, 0.81, 0.62))
		_pen(top, 2.8 if ring == 1.0 else 1.5, INK, 0.3)
	for i in 4:
		var x := lerpf(-0.6, 0.7, i / 3.0) * w
		draw_line(at + Vector2(x, -tall * 0.44), at + Vector2(x * 1.15, -tall * 0.12), FAINT, 1.6, true)


func _container(at: Vector2, tall: float) -> void:
	var a := at + Vector2(-tall * 0.95, 0)
	var front := PackedVector2Array([a, a + Vector2(0, -tall * 0.62), a + Vector2(tall * 1.35, -tall * 0.50), a + Vector2(tall * 1.35, tall * 0.10)])
	var end := PackedVector2Array([front[3], front[2], front[2] + Vector2(tall * 0.42, -tall * 0.16), front[3] + Vector2(tall * 0.42, -tall * 0.18)])
	_blob(front, Color(0.74, 0.44, 0.28), 2.8)
	_blob(end, Color(0.62, 0.38, 0.26), 2.8)
	_pen(PackedVector2Array([front[1], front[1] + Vector2(tall * 0.42, -tall * 0.14), end[2]]), 2.4, INK, 0.3)
	for i in 8:
		var k := (i + 0.7) / 8.4
		draw_line(front[0].lerp(front[3], k) + Vector2(0, -3), front[1].lerp(front[2], k) + Vector2(0, 3), INK, 1.4, true)


func _dinghy(at: Vector2, tall: float) -> void:
	var hull := PackedVector2Array([at + Vector2(-1.0, -0.42) * tall, at + Vector2(-0.72, 0.02) * tall, at + Vector2(0.55, 0.06) * tall, at + Vector2(1.08, -0.52) * tall, at + Vector2(0.5, -0.30) * tall, at + Vector2(-0.55, -0.28) * tall])
	_blob(hull, Color(0.78, 0.62, 0.42), 3.0)
	for k: float in [0.33, 0.66]:
		_pen(PackedVector2Array([hull[0].lerp(hull[1], k), hull[5].lerp(hull[1], k) + Vector2(tall * 0.2, tall * 0.04), hull[4].lerp(hull[2], k), hull[3].lerp(hull[2], k)]), 1.6, INK, 0.3)
	_pen(PackedVector2Array([hull[0], at + Vector2(0.0, -0.56) * tall, hull[3]]), 2.4, INK, 0.3)


func _umbrella(at: Vector2, tall: float) -> void:
	var top := at + Vector2(tall * 0.16, -tall)
	_pen(PackedVector2Array([at, top]), 2.8, INK, 0.3)
	var shade := PackedVector2Array([top + Vector2(-0.62, 0.36) * tall, top + Vector2(-0.38, 0.06) * tall, top + Vector2(0.0, -0.06) * tall, top + Vector2(0.42, 0.12) * tall, top + Vector2(0.60, 0.46) * tall,
		top + Vector2(0.34, 0.34) * tall, top + Vector2(0.02, 0.36) * tall, top + Vector2(-0.30, 0.30) * tall])
	_blob(shade, Color(0.80, 0.42, 0.26), 2.8)
	for k: int in [5, 6, 7]:
		_pen(PackedVector2Array([shade[k], top + Vector2(0, -0.06) * tall]), 1.6, INK, 0.3)


func _arch(at: Vector2, tall: float) -> void:
	var shape := PackedVector2Array()
	for p: Array in [[-0.95, 0.0], [-0.86, -0.55], [-0.45, -0.92], [0.15, -1.0], [0.70, -0.74], [0.95, -0.30], [1.0, 0.0], [0.50, 0.02], [0.42, -0.38], [0.08, -0.58], [-0.28, -0.46], [-0.42, 0.02]]:
		shape.append(at + Vector2(p[0], p[1]) * tall * 0.8)
	_blob(shape, Color(0.80, 0.70, 0.52), 3.0)
	for i in 4:
		draw_line(at + Vector2(0.62 + i * 0.08, -0.55 + i * 0.11) * tall * 0.8, at + Vector2(0.58 + i * 0.08, -0.08) * tall * 0.8, FAINT, 1.5, true)


func _spire(at: Vector2, tall: float) -> void:
	var shape := PackedVector2Array()
	for p: Array in [[-0.46, 0.0], [-0.38, -0.42], [-0.20, -0.72], [-0.02, -1.0], [0.16, -0.82], [0.24, -0.45], [0.44, -0.18], [0.50, 0.0]]:
		shape.append(at + Vector2(p[0], p[1]) * tall)
	_blob(shape, Color(0.80, 0.70, 0.52), 3.0)
	for i in 5:
		draw_line(at + Vector2(0.04 + i * 0.07, -0.74 + i * 0.13) * tall, at + Vector2(-0.02 + i * 0.08, -0.08) * tall, FAINT, 1.5, true)
	_pen(PackedVector2Array([at + Vector2(-0.20, -0.72) * tall, at + Vector2(-0.10, -0.40) * tall, at + Vector2(-0.18, -0.10) * tall]), 1.8, INK, 0.4)


func _cairn(at: Vector2, tall: float) -> void:
	var y := 0.0
	for one: Array in [[0.46, 0.30], [0.38, 0.26], [0.29, 0.20], [0.20, 0.15], [0.12, 0.11]]:
		var stone := PackedVector2Array()
		for k in 11:
			var a := TAU * k / 11.0
			stone.append(at + Vector2(cos(a) * float(one[0]) * (1.0 + 0.10 * sin(k * 2.3 + y * 9.0)), -y - float(one[1]) * 0.5 + sin(a) * float(one[1]) * 0.56) * tall)
		_blob(stone, Color(0.80, 0.70, 0.52), 2.4)
		y += float(one[1]) * 0.92


## A way through the rock, as you see it from the water.
func _opening(at: Vector2, wide: float, tall: float) -> void:
	var shape := PackedVector2Array()
	for i in 11:
		var a := PI + PI * i / 10.0
		shape.append(at + Vector2(cos(a) * wide * 0.5, sin(a) * tall))
	_blob(shape, Color(0.87, 0.79, 0.62), 2.4)
