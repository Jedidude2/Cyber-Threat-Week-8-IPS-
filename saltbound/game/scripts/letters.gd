class_name Letters
extends RefCounted
## Words and pictures drawn straight onto a Control, so that everything on the screen looks as if one hand made it: light
## letters with an ink edge on dark things, and plain ink on paper. Call these from inside _draw().

const INK := Color(0.04, 0.05, 0.07)
const PAPER := Color(0.95, 0.93, 0.86)
const GOLD := Color(0.98, 0.72, 0.26)
const WARN := Color(1.0, 0.62, 0.42)
const FADED := Color(0.36, 0.28, 0.19) ## small print on paper
const RUST := Color(0.66, 0.17, 0.07) ## a warning on paper
const GOOD := Color(0.09, 0.38, 0.36) ## something good on paper

enum { LEFT, MIDDLE, RIGHT }

static var _fonts: Array[Font] = []
static var _pictures: Dictionary[StringName, Texture2D] = {}


## heading: the thick letters, for names and titles.
static func font(heading := false) -> Font:
	if _fonts.is_empty():
		_fonts = [load("res://assets/fonts/label.woff2"), load("res://assets/fonts/marker.woff2")]
	return _fonts[int(heading)]


## The picture of anything you can carry, make or catch. It is only looked for once.
static func picture(kind: StringName) -> Texture2D:
	if not _pictures.has(kind):
		var fish := "res://assets/icons/fish_%s.png" % kind
		_pictures[kind] = load(fish) if Species.ALL.has(kind) and ResourceLoader.exists(fish) else Catalogue.icon(kind)
	return _pictures[kind]


## Has somebody drawn this? If not, picture() is only a plain box, and its name says more.
static func has_picture(kind: StringName) -> bool:
	return kind == &"locker" or picture(kind) != picture(&"locker")


## A picture that is part of the bag itself, such as "ui_slot".
static func sheet(title: StringName) -> Texture2D:
	if not _pictures.has(title):
		_pictures[title] = load("res://assets/textures/%s.webp" % title)
	return _pictures[title]


static func wide(text: String, size: int, heading := false) -> float:
	return font(heading).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


static func high(size: int, heading := false) -> float:
	return font(heading).get_height(size)


## Writes one line. "at" is the top of it, and its left end, its middle or its right end. Gives back how wide it is.
static func write(on: CanvasItem, text: String, at: Vector2, size: int, colour := PAPER, edge := 8, line_up := LEFT, heading := false) -> float:
	var f := font(heading)
	var long := wide(text, size, heading)
	var base := Vector2(at.x - long * [0.0, 0.5, 1.0][line_up], at.y + f.get_ascent(size))
	if edge > 0:
		on.draw_string_outline(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, edge, Color(INK, colour.a))
	on.draw_string(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)
	return long


## The biggest size up to this one that the words fit in.
static func fitting(text: String, size: int, room: float, heading := false) -> int:
	while size > 14 and wide(text, size, heading) > room:
		size -= 1
	return size


## Breaks words up into lines that are no wider than this.
static func break_up(text: String, size: int, room: float) -> PackedStringArray:
	var out: PackedStringArray = []
	var line := ""
	for word in text.split(" ", false):
		var longer := word if line == "" else line + " " + word
		if line != "" and wide(longer, size) > room:
			out.append(line)
			line = word
		else:
			line = longer
	if line != "":
		out.append(line)
	return out


## The biggest size up to this one that all the lines fit in this room with.
static func size_for(text: String, size: int, room: Vector2) -> int:
	while size > 17 and break_up(text, size, room.x).size() * high(size) * 0.98 > room.y:
		size -= 1
	return size


## Writes as many lines as it takes, and gives back where the next one would start.
static func write_all(on: CanvasItem, text: String, at: Vector2, size: int, room: float, colour := INK, edge := 0) -> float:
	for line in break_up(text, size, room):
		write(on, line, at, size, colour, edge)
		at.y += high(size) * 0.98
	return at.y


## The cap of a key or a button with its name on it. "at" is its top left corner. Gives back how wide it is.
static func key(on: CanvasItem, title: String, at: Vector2, tall := 34.0, lit := false) -> float:
	var size := roundi(tall * 0.66)
	var long := maxf(wide(title, size) + tall * 0.56, tall)
	var box := Rect2(at, Vector2(long, tall))
	on.draw_style_box(_cap(INK, tall * 0.26), Rect2(box.position + Vector2(-2, -2), box.size + Vector2(4, 6)))
	on.draw_style_box(_cap(GOLD if lit else PAPER, tall * 0.20), box.grow(-1.5))
	write(on, title, Vector2(at.x + long * 0.5, at.y + (tall - high(size)) * 0.5), size, INK, 0, MIDDLE)
	return long


static var _caps: Dictionary[Array, StyleBoxFlat] = {}

static func _cap(colour: Color, round_off: float) -> StyleBoxFlat:
	var id := [colour, roundi(round_off)]
	if not _caps.has(id):
		var box := StyleBoxFlat.new()
		box.bg_color = colour
		box.set_corner_radius_all(roundi(round_off))
		box.corner_detail = 3
		_caps[id] = box
	return _caps[id]


## A stroke of the pen that swells and wanders a little, for lines under headings.
static func stroke(on: CanvasItem, from: Vector2, to: Vector2, thick := 3.0, colour := INK) -> void:
	var side := (to - from).normalized().orthogonal()
	var line: PackedVector2Array = []
	var n := maxi(int(from.distance_to(to) / 26.0), 3)
	for i in n + 1:
		var t := i / float(n)
		line.append(from.lerp(to, t) + side * sin(t * 9.0 + from.y) * thick * 0.35)
	for i in n:
		var t := (i + 0.5) / float(n)
		on.draw_line(line[i], line[i + 1], colour, thick * (0.55 + 0.45 * sin(t * PI) + 0.12 * sin(i * 2.1)), true)


## A tick, drawn the way a pen does it.
static func tick(on: CanvasItem, middle: Vector2, big: float, colour := GOLD) -> void:
	var points: PackedVector2Array = [middle + Vector2(-0.42, 0.02) * big, middle + Vector2(-0.12, 0.36) * big, middle + Vector2(0.50, -0.44) * big]
	on.draw_polyline(points, INK, big * 0.44, true)
	on.draw_circle(points[0], big * 0.22, INK, true, -1.0, true)
	on.draw_circle(points[2], big * 0.22, INK, true, -1.0, true)
	on.draw_polyline(points, colour, big * 0.20, true)
