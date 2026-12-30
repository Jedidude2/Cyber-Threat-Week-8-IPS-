class_name ChartInk
extends RefCounted
## The pen that every sea chart is drawn with: the tiny one on a note, the big one in the log book, and the little pictures of
## places and jobs. A picture is some lines in a square from -1 to 1.

const WORLD := Rect2(-190, -565, 540, 730) ## what a whole chart shows, x and z in metres

static var _shores: Dictionary[StringName, Array] = {} # lines in the world, not too many points
static var _hunt: TreasureHunt = null
static var SIGNS: Dictionary[StringName, Array] = {
	&"wreck": [[Vector2(-1, -0.05), Vector2(-0.72, 0.45), Vector2(0.52, 0.62), Vector2(1, 0.12), Vector2(0.4, 0.06), Vector2(0.2, 0.2), Vector2(-1, -0.05)], [Vector2(-0.18, 0.12), Vector2(-0.44, -0.95)], [Vector2(-0.68, -0.42), Vector2(-0.06, -0.58)], [Vector2(0.45, 0.06), Vector2(0.62, -0.42)], _waves(0.86)],
	&"reef": [[Vector2(0, 0.7), Vector2(0.02, -0.1), Vector2(-0.24, -0.66)], [Vector2(0.01, 0.15), Vector2(0.32, -0.5)], [Vector2(-0.55, 0.7), Vector2(-0.6, 0.1), Vector2(-0.86, -0.28)], [Vector2(-0.58, 0.3), Vector2(-0.32, -0.08)], [Vector2(0.55, 0.7), Vector2(0.62, 0.2), Vector2(0.9, -0.24)], [Vector2(0.6, 0.35), Vector2(0.4, 0.02)], _waves(0.9)],
	&"light": [[Vector2(-0.34, 0.7), Vector2(-0.18, -0.42), Vector2(0.18, -0.42), Vector2(0.34, 0.7)], [Vector2(-0.30, -0.42), Vector2(0.30, -0.42)], [Vector2(-0.15, -0.42), Vector2(-0.15, -0.74), Vector2(0.15, -0.74), Vector2(0.15, -0.42)], [Vector2(-0.22, -0.74), Vector2(0, -1.0), Vector2(0.22, -0.74), Vector2(-0.22, -0.74)], [Vector2(0.36, -0.64), Vector2(0.98, -0.86)], [Vector2(0.38, -0.52), Vector2(1.0, -0.42)], [Vector2(-0.36, -0.64), Vector2(-0.98, -0.86)], [Vector2(-0.38, -0.52), Vector2(-1.0, -0.42)], [Vector2(-0.28, 0.1), Vector2(0.27, 0.02)], _waves(0.84)],
	&"plane": [[Vector2(0, -0.95), Vector2(0.13, -0.6), Vector2(0.12, 0.5), Vector2(0, 0.92), Vector2(-0.12, 0.5), Vector2(-0.13, -0.6), Vector2(0, -0.95)], [Vector2(0.13, -0.42), Vector2(1, -0.12), Vector2(0.98, 0.10), Vector2(0.12, -0.02)], [Vector2(-0.13, -0.42), Vector2(-0.62, -0.26), Vector2(-0.54, -0.12), Vector2(-0.68, 0.02), Vector2(-0.12, -0.02)], [Vector2(0.06, 0.66), Vector2(0.42, 0.78), Vector2(0.05, 0.82)], [Vector2(-0.06, 0.66), Vector2(-0.42, 0.78), Vector2(-0.05, 0.82)]],
	&"pump": [[Vector2(-0.86, 0.0), Vector2(0.86, -0.02)], [Vector2(-0.62, 0.0), Vector2(-0.74, 0.80)], [Vector2(0.62, 0.0), Vector2(0.74, 0.80)], [Vector2(-0.66, 0.24), Vector2(0.70, 0.56)], [Vector2(0.65, 0.22), Vector2(-0.70, 0.58)], [Vector2(-0.58, 0.0), Vector2(-0.58, -0.46), Vector2(0.06, -0.46), Vector2(0.06, 0.0)], [Vector2(0.36, 0.0), Vector2(0.36, -0.86), Vector2(0.50, -0.86), Vector2(0.50, 0.0)], [Vector2(0.43, -0.9), Vector2(0.60, -1.0), Vector2(0.80, -0.92)], _waves(0.88)],
	&"arch": [[Vector2(-0.95, 0.72), Vector2(-0.86, 0.0), Vector2(-0.52, -0.56), Vector2(0.0, -0.80), Vector2(0.55, -0.62), Vector2(0.86, -0.1), Vector2(0.96, 0.72)], [Vector2(-0.42, 0.72), Vector2(-0.40, 0.18), Vector2(-0.14, -0.18), Vector2(0.18, -0.16), Vector2(0.40, 0.2), Vector2(0.44, 0.72)], [Vector2(0.55, -0.3), Vector2(0.72, 0.1)], [Vector2(-0.70, 0.1), Vector2(-0.62, 0.42)], _waves(0.88)],
	&"vanishing": [[Vector2(-0.95, 0.12), Vector2(-0.72, -0.10)], [Vector2(-0.52, -0.24), Vector2(-0.18, -0.34)], [Vector2(0.06, -0.36), Vector2(0.40, -0.30)], [Vector2(0.62, -0.20), Vector2(0.90, 0.04)], [Vector2(0.88, 0.22), Vector2(0.60, 0.38)], [Vector2(0.36, 0.46), Vector2(0.02, 0.50)], [Vector2(-0.24, 0.48), Vector2(-0.56, 0.40)], [Vector2(-0.18, 0.06), Vector2(-0.04, 0.0), Vector2(0.10, 0.06)], [Vector2(0.22, 0.16), Vector2(0.36, 0.10), Vector2(0.50, 0.16)]],
	&"town": [[Vector2(-0.95, 0.72), Vector2(-0.95, 0.34), Vector2(-0.12, 0.34), Vector2(-0.12, 0.72), Vector2(-0.95, 0.72)], [Vector2(-0.02, 0.72), Vector2(-0.02, 0.34), Vector2(0.84, 0.34), Vector2(0.84, 0.72), Vector2(-0.02, 0.72)], [Vector2(-0.62, 0.34), Vector2(-0.62, -0.06), Vector2(0.22, -0.06), Vector2(0.22, 0.34)], [Vector2(0.54, 0.34), Vector2(0.54, -0.94), Vector2(-0.52, -0.94)], [Vector2(-0.44, -0.94), Vector2(-0.44, -0.46)], [Vector2(0.54, -0.60), Vector2(0.20, -0.94)], [Vector2(0.54, -0.94), Vector2(0.88, -0.80), Vector2(0.54, -0.60)], _waves(0.90)],
	&"buoy": [[Vector2(-0.62, 0.44), Vector2(0.62, 0.44), Vector2(0.36, 0.72), Vector2(-0.36, 0.72), Vector2(-0.62, 0.44)], [Vector2(-0.34, 0.44), Vector2(-0.05, -0.52)], [Vector2(0.34, 0.44), Vector2(0.05, -0.52)], [Vector2(-0.22, 0.04), Vector2(0.22, 0.04)], _ring(0.20, Vector2(0, -0.72), 9), _waves(0.92)],
	&"spot": [_ring(0.42, Vector2.ZERO, 11), [Vector2(-0.10, -0.10), Vector2(0.10, 0.10)], [Vector2(0.10, -0.10), Vector2(-0.10, 0.10)]],
	&"rumour": [[Vector2(-0.42, -0.46), Vector2(-0.30, -0.78), Vector2(0.02, -0.94), Vector2(0.36, -0.80), Vector2(0.46, -0.48), Vector2(0.30, -0.18), Vector2(0.04, 0.06), Vector2(0.0, 0.36)], _ring(0.07, Vector2(0.0, 0.70), 7), _waves(1.02)],
	&"home": [[Vector2(-0.95, 0.5), Vector2(-0.5, 0.2), Vector2(0.4, 0.16), Vector2(0.95, 0.5)], [Vector2(0.05, 0.18), Vector2(0.02, -0.3), Vector2(0.16, -0.7)], [Vector2(0.16, -0.7), Vector2(-0.2, -0.86), Vector2(-0.5, -0.6)], [Vector2(0.16, -0.7), Vector2(0.55, -0.9), Vector2(0.8, -0.62)], [Vector2(0.16, -0.7), Vector2(-0.2, -0.5), Vector2(-0.3, -0.2)], [Vector2(0.16, -0.7), Vector2(0.52, -0.5), Vector2(0.56, -0.2)], _waves(0.78)],
	&"sandbar": [[Vector2(-0.95, 0.3), Vector2(-0.4, 0.0), Vector2(0.3, -0.06), Vector2(0.95, 0.3)], [Vector2(-0.3, 0.02), Vector2(-0.22, -0.34)], [Vector2(-0.2, 0.0), Vector2(-0.06, -0.3)], [Vector2(0.24, 0.12), Vector2(0.44, 0.12)], _waves(0.62)],
	&"rocks": [[Vector2(-0.9, 0.6), Vector2(-0.74, 0.0), Vector2(-0.42, -0.3), Vector2(-0.14, 0.14), Vector2(-0.02, 0.6)], [Vector2(-0.06, 0.4), Vector2(0.16, -0.5), Vector2(0.46, -0.74), Vector2(0.76, -0.1), Vector2(0.92, 0.6)], [Vector2(0.44, -0.4), Vector2(0.56, 0.1)], [Vector2(-0.70, -0.62), Vector2(-0.54, -0.76), Vector2(-0.42, -0.62), Vector2(-0.30, -0.76), Vector2(-0.14, -0.62)], _waves(0.80)],
	# what a job is about, for the corner of a note
	&"job_catch": [[Vector2(-0.95, 0.02), Vector2(-0.62, -0.34), Vector2(-0.12, -0.46), Vector2(0.36, -0.26), Vector2(0.62, 0.0), Vector2(0.98, -0.42), Vector2(0.88, 0.02), Vector2(0.98, 0.44), Vector2(0.62, 0.04), Vector2(0.34, 0.30), Vector2(-0.14, 0.46), Vector2(-0.62, 0.32), Vector2(-0.95, 0.02)], _ring(0.05, Vector2(-0.62, -0.06), 6), [Vector2(-0.36, -0.26), Vector2(-0.28, 0.0), Vector2(-0.36, 0.26)], [Vector2(-0.95, 0.02), Vector2(-1.0, -0.5), Vector2(-0.86, -1.0)]],
	&"job_salvage": [[Vector2(0.0, -1.0), Vector2(0.0, -0.36)], _ring(0.16, Vector2(0, -0.22), 9), [Vector2(0.0, -0.06), Vector2(0.03, 0.34), Vector2(0.30, 0.52), Vector2(0.14, 0.84), Vector2(-0.24, 0.84), Vector2(-0.46, 0.56), Vector2(-0.42, 0.26), Vector2(-0.58, 0.44)], [Vector2(0.4, -0.6), Vector2(0.7, -0.6), Vector2(0.7, -0.3), Vector2(0.4, -0.3), Vector2(0.4, -0.6)]],
	&"job_delivery": [[Vector2(-0.80, -0.34), Vector2(0.02, -0.70), Vector2(0.82, -0.36), Vector2(0.80, 0.48), Vector2(0.0, 0.88), Vector2(-0.80, 0.48), Vector2(-0.80, -0.34), Vector2(0.0, 0.02), Vector2(0.82, -0.36)], [Vector2(0.0, 0.02), Vector2(0.0, 0.88)], [Vector2(-0.40, -0.52), Vector2(0.42, -0.17), Vector2(0.42, 0.10)]],
	&"job_rescue": [_ring(0.86, Vector2.ZERO, 22), _ring(0.44, Vector2.ZERO, 16), [Vector2(-0.70, -0.52), Vector2(-0.36, -0.26)], [Vector2(0.70, -0.52), Vector2(0.36, -0.26)], [Vector2(-0.70, 0.52), Vector2(-0.36, 0.26)], [Vector2(0.70, 0.52), Vector2(0.36, 0.26)]],
	&"job_hunt": [[Vector2(-0.80, 0.42), Vector2(-0.52, -0.16), Vector2(-0.10, -0.66), Vector2(0.38, -0.86), Vector2(0.24, -0.34), Vector2(0.30, 0.10), Vector2(0.54, 0.42)], [Vector2(0.62, 0.26), Vector2(0.86, -0.12), Vector2(0.92, 0.36)], _waves(0.56), _waves(0.84)],
	&"job_repair": [[Vector2(-0.90, 0.62), Vector2(0.22, -0.38), Vector2(0.18, -0.70), Vector2(0.48, -0.96), Vector2(0.56, -0.62), Vector2(0.86, -0.56), Vector2(0.98, -0.88), Vector2(1.0, -0.40), Vector2(0.72, -0.16), Vector2(0.42, -0.18), Vector2(-0.68, 0.88), Vector2(-0.90, 0.62)], _ring(0.07, Vector2(-0.72, 0.66), 7)],
	&"job_tow": [[Vector2(-1.0, 0.18), Vector2(-0.88, 0.50), Vector2(-0.40, 0.50), Vector2(-0.24, 0.14), Vector2(-1.0, 0.18)], [Vector2(-0.70, 0.16), Vector2(-0.70, -0.12), Vector2(-0.46, -0.12), Vector2(-0.46, 0.15)], [Vector2(-0.24, 0.18), Vector2(0.02, 0.34), Vector2(0.30, 0.20)], [Vector2(0.30, 0.10), Vector2(0.44, 0.52), Vector2(0.92, 0.46), Vector2(1.0, 0.0), Vector2(0.30, 0.10)], [Vector2(0.62, 0.06), Vector2(0.52, -0.80), Vector2(0.92, -0.10)], _waves(0.74)],
	&"job_stakeout": [[Vector2(-0.98, 0.0), Vector2(-0.56, -0.38), Vector2(0.0, -0.52), Vector2(0.56, -0.38), Vector2(0.98, 0.0), Vector2(0.56, 0.36), Vector2(0.0, 0.48), Vector2(-0.56, 0.36), Vector2(-0.98, 0.0)], _ring(0.34, Vector2.ZERO, 14), _ring(0.12, Vector2.ZERO, 8), [Vector2(-0.74, -0.52), Vector2(-0.88, -0.76)], [Vector2(0.0, -0.70), Vector2(0.0, -0.98)], [Vector2(0.74, -0.52), Vector2(0.88, -0.76)]],
	&"job_survey": [[Vector2(-0.52, 0.92), Vector2(-0.04, -0.62)], [Vector2(0.52, 0.92), Vector2(0.04, -0.62)], _ring(0.14, Vector2(0, -0.76), 9), [Vector2(-0.31, 0.24), Vector2(0.0, 0.34), Vector2(0.31, 0.24)], [Vector2(-0.95, 0.60), Vector2(-0.68, 0.72)], [Vector2(0.68, 0.72), Vector2(0.95, 0.60)]],
	&"serpent": [[Vector2(-1.0, 0.30), Vector2(-0.86, -0.02), Vector2(-0.70, 0.0), Vector2(-0.60, 0.30)], [Vector2(-0.42, 0.30), Vector2(-0.28, -0.14), Vector2(-0.08, -0.14), Vector2(0.04, 0.30)], [Vector2(0.20, 0.30), Vector2(0.30, -0.24), Vector2(0.44, -0.66), Vector2(0.72, -0.78), Vector2(0.98, -0.60), Vector2(0.74, -0.52), Vector2(0.62, -0.30), Vector2(0.60, 0.30)], _ring(0.035, Vector2(0.70, -0.66), 5), [Vector2(0.98, -0.60), Vector2(1.12, -0.66)], _waves(0.46)],
	&"rose": [[Vector2(0, -0.95), Vector2(0.14, -0.14), Vector2(0.72, 0), Vector2(0.14, 0.14), Vector2(0, 0.72), Vector2(-0.14, 0.14), Vector2(-0.72, 0), Vector2(-0.14, -0.14), Vector2(0, -0.95), Vector2(0, 0.72)], [Vector2(-0.72, 0), Vector2(0.72, 0)], _ring(0.46, Vector2.ZERO, 20)],
}


static func _ring(r: float, at: Vector2, many: int) -> Array:
	var out := []
	for i in many + 1:
		out.append(at + Vector2.from_angle(TAU * i / many - 0.7) * r * (1.0 + 0.05 * sin(i * 2.3)))
	return out


static func _waves(y: float) -> Array:
	var out := []
	for i in 9:
		out.append(Vector2(-1.0 + i * 0.25, y + (0.06 if i % 2 else -0.05)))
	return out


## One of the little pictures. upto: how much of it the pen has drawn, 0 to 1.
static func picture(on: CanvasItem, what: StringName, at: Vector2, big: float, ink: Color, thick := 2.4, upto := 1.0) -> void:
	scrawl(on, SIGNS.get(what, SIGNS[&"spot"]), Transform2D(0.0, Vector2(big, big), 0.0, at), ink, thick, upto)


static func scrawl(on: CanvasItem, lines: Array, place: Transform2D, ink: Color, thick: float, upto := 1.0) -> void:
	var left := INF
	if upto < 1.0:
		left = 0.0
		for line: Variant in lines:
			for i in range(1, line.size()):
				left += (line[i] as Vector2).distance_to(line[i - 1])
		left *= maxf(upto, 0.0)
	for line: Variant in lines:
		if left <= 0.0:
			return
		var out: PackedVector2Array = [place * (line[0] as Vector2)]
		for i in range(1, line.size()):
			var from: Vector2 = line[i - 1]
			var to: Vector2 = line[i]
			var long := maxf(from.distance_to(to), 0.0001)
			out.append(place * from.lerp(to, minf(left / long, 1.0)))
			left -= long
			if left <= 0.0:
				break
		on.draw_polyline(out, ink, thick, true)


## Where a point of the world, x and z, comes on a chart of this size that shows this much of the world.
static func spot(at: Vector2, on: Rect2, world := WORLD) -> Vector2:
	return on.get_center() + (at - world.get_center()) * scale_of(on, world)


static func scale_of(on: Rect2, world := WORLD) -> float:
	return minf(on.size.x / world.size.x, on.size.y / world.size.y)


## Where land meets water round a place, in the world, or nothing if nobody has measured it.
static func shore(near: Node, place: StringName) -> Array:
	var hunt := TreasureHunt.of(near)
	if hunt != _hunt:
		_hunt = hunt
		_shores.clear()
	if _shores.has(place) or hunt == null:
		return _shores.get(place, [])
	var out := []
	var land := hunt.land(place)
	if land:
		for line in land.shore:
			var some: PackedVector2Array = []
			for p in line:
				if some.is_empty() or some[-1].distance_to(p + land.middle) > 1.7:
					some.append(p + land.middle)
			if some.size() > 4:
				if line[0].distance_to(line[-1]) < 2.0:
					some.append(some[0])
				out.append(some)
	_shores[place] = out
	return out


## A place the way it lies on a chart: its true coast, or its picture. big: how large the picture is, in dots.
static func place(on: CanvasItem, id: StringName, look: StringName, r: Rect2, big: float, ink: Color, thick: float, upto := 1.0, world := WORLD) -> void:
	var s := scale_of(r, world)
	var lines := shore(on, id)
	if lines.is_empty():
		picture(on, look, spot(Places.ALL[id].at, r, world), big, ink, thick, upto)
		return
	scrawl(on, lines, Transform2D(0.0, Vector2(s, s), 0.0, spot(Vector2.ZERO, r, world)), ink, thick, upto)


## A cross made in two strokes.
static func cross(on: CanvasItem, at: Vector2, big: float, thick := 4.0, colour := JobNote.RED) -> void:
	on.draw_line(at + Vector2(-0.9, -1.0) * big, at + Vector2(1.0, 0.85) * big, colour, thick, true)
	on.draw_line(at + Vector2(0.95, -0.9) * big, at + Vector2(-1.0, 1.0) * big, colour, thick, true)


## A tiny chart for a note: the coast you go past, the town, and a cross. Whoever drew it wasn't too careful.
static func tiny(on: CanvasItem, r: Rect2, to: Vector3, ink: Color, luck: int) -> void:
	on.draw_rect(r, Color(ink, 0.07))
	for i in 4: # a frame drawn without a ruler
		var a: Vector2 = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)][i]
		var b: Vector2 = [Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position][i]
		var off := Vector2(sin(luck * 0.7 + i), cos(luck * 1.3 + i)) * 2.0
		on.draw_line(a + off - (b - a).normalized() * 3.0, b - off + (b - a).normalized() * 3.0, Color(ink, 0.8), 2.2, true)
	var inner := r.grow(-r.size.x * 0.05)
	var big := inner.size.y * 0.058
	var faint := Color(ink, 0.72)
	for id: StringName in Places.ALL:
		if id != &"town":
			place(on, id, id, inner, big, faint, 1.5)
	place(on, &"town", &"town", inner, big * 1.25, ink, 2.0)
	var x := spot(Vector2(to.x, to.z), inner)
	x = x.clamp(r.position + Vector2(8, 8), r.end - Vector2(8, 8))
	on.draw_arc(x, big * 1.9, 0.4, TAU + 0.1, 18, Color(JobNote.RED, 0.9), 2.4, true)
	cross(on, x, big * 0.85, maxf(big * 0.34, 3.0))
