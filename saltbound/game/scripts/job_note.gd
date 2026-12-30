class_name JobNote
extends RefCounted
## Draws a note about a job, on a board, a desk or a page of the log book: who wants it, what, where on a tiny chart, the pay in big
## figures and a hint of trouble. Each person writes on a paper of their own, in a hand of their own.

## sheet: which quarter of notes.webp they write on. tint: what that is multiplied with. font: their hand. big: how large they write.
## gap: how close their lines are. top: where they begin, as a part of the width.
const HANDS: Dictionary[StringName, Dictionary] = {
	&"nan": {"name": "Nan Odell", "sheet": 0, "tint": Color(1, 1, 1), "ink": Color(0.24, 0.10, 0.34), "font": "hand_nan", "big": 1.02, "gap": 0.80, "top": 0.105},
	&"tug": {"name": "Tug", "sheet": 1, "tint": Color(1, 1, 1), "ink": Color(0.07, 0.07, 0.08), "font": "marker", "big": 0.80, "gap": 0.80, "top": 0.085},
	&"pip": {"name": "Pip", "sheet": 2, "tint": Color(1, 1, 1), "ink": Color(0.03, 0.20, 0.48), "font": "hand_pip", "big": 1.08, "gap": 0.80, "top": 0.085},
	&"marrow": {"name": "Ines Marrow", "sheet": 3, "tint": Color(1, 1, 1), "ink": Color(0.05, 0.05, 0.09), "font": "hand_marrow", "big": 0.70, "gap": 0.72, "top": 0.185},
	&"cutter": {"name": "C.", "sheet": 1, "tint": Color(0.80, 0.74, 0.72), "ink": Color(0.28, 0.03, 0.02), "font": "hand_cutter", "big": 1.32, "gap": 0.74, "top": 0.085},
	&"plain": {"name": "", "sheet": 3, "tint": Color(1.0, 0.96, 0.86), "ink": Color(0.09, 0.08, 0.08), "font": "hand_nan", "big": 1.0, "gap": 0.82, "top": 0.185},
}
const RED := Color(0.62, 0.10, 0.07)
const HIGHEST := 512.0 ## dots a quarter of the picture is wide and high

static var _fonts: Dictionary[String, Font] = {}
static var _laid: Dictionary[String, Dictionary] = {} # how the words of a note were broken up last time


static func name_of(resident: StringName) -> String:
	return HANDS[resident].name if HANDS.has(resident) else "whoever asked"


## A place by its name, the way you say it in the middle of a line.
static func the(place: StringName) -> String:
	var called := String(Places.ALL.get(place, {"name": "a place at sea"}).name)
	return called.left(1).to_lower() + called.substr(1) if called.begins_with("The ") else called


## Where the note says it is. That may not be where it really is.
static func shown_at(note: Dictionary) -> Vector3:
	return Jobs.where({"where": note.told}) if note.has("told") else Jobs.where(note)


## The hand somebody writes in.
static func pen(who: StringName) -> Font:
	var called := String(HANDS.get(who, HANDS[&"nan"]).font)
	if not _fonts.has(called):
		_fonts[called] = load("res://assets/fonts/%s.woff2" % called)
	return _fonts[called]


static func board(on: CanvasItem, r: Rect2) -> void:
	on.draw_rect(r.grow(6.0), Letters.INK)
	var planks := 6
	for i in planks:
		var one := Rect2(r.position + Vector2(0, r.size.y / planks * i), Vector2(r.size.x, r.size.y / planks - 3.0))
		on.draw_texture_rect_region(Letters.sheet(&"wood"), one, Rect2(0, 90 * i, 512, 86), Color(0.62, 0.52, 0.44) if i % 2 == 0 else Color(0.57, 0.47, 0.40))


## Somebody's paper in any shape. Its top and its foot keep their looks, and only the middle is stretched, or left out.
static func paper(on: CanvasItem, r: Rect2, who: StringName, dim := 1.0) -> void:
	var hand: Dictionary = HANDS.get(who, HANDS[&"nan"])
	var from := Vector2(int(hand.sheet) % 2, int(hand.sheet) / 2) * HIGHEST
	var s := r.size.x / HIGHEST
	var top := minf(0.40 * HIGHEST * s, r.size.y * 0.55)
	var foot := minf(0.32 * HIGHEST * s, r.size.y - top)
	var middle := maxf(r.size.y - top - foot, 0.0)
	var sheet := Letters.sheet(&"notes")
	var tint := Color(hand.tint * dim, 1.0)
	on.draw_texture_rect_region(sheet, Rect2(r.position, Vector2(r.size.x, top)), Rect2(from, Vector2(HIGHEST, top / s)), tint)
	if middle > 0.5:
		on.draw_texture_rect_region(sheet, Rect2(r.position + Vector2(0, top), Vector2(r.size.x, middle)), Rect2(from + Vector2(0, top / s), Vector2(HIGHEST, HIGHEST - (top + foot) / s)), tint)
	on.draw_texture_rect_region(sheet, Rect2(r.position + Vector2(0, top + middle), Vector2(r.size.x, foot)), Rect2(from + Vector2(0, HIGHEST - foot / s), Vector2(HIGHEST, foot / s)), tint)


## lift: 0 hangs flat on the board, 1 is the one you are on.
static func draw(on: CanvasItem, r: Rect2, note: Dictionary, lift := 0.0) -> void:
	var from := StringName(str(note.get("from", "nan")))
	if not HANDS.has(from):
		from = &"nan"
	var luck := int(note.get("seed", 0))
	var tilt := (float(posmod(luck, 13)) - 6.0) * 0.004 * (1.0 - minf(lift, 1.0))
	var big := 1.0 + 0.025 * lift
	var half := r.size * 0.5
	var place := Transform2D(tilt, r.get_center()) * Transform2D(0.0, Vector2(big, big), 0.0, Vector2.ZERO)
	on.draw_set_transform_matrix(place)
	for i in 3: # soft enough for a shadow
		on.draw_rect(Rect2(-half + Vector2(3, 5) * (1.0 + lift * 1.6) + Vector2(i, i) * 2.0, r.size - Vector2(i, i) * 2.0), Color(0, 0, 0, 0.14))
	if lift > 0.0:
		on.draw_rect(Rect2(-half, r.size).grow(1.0), Color(Letters.GOLD, minf(lift, 1.0)), false, 7.0)
	paper(on, Rect2(-half, r.size), from, lerpf(0.93, 1.0, minf(lift, 1.0)))
	_fill(on, half, note, from, luck)
	on.draw_circle(Vector2(2, -half.y + 17.0), 10.0, Color(0, 0, 0, 0.35), true, -1.0, true) # the pin
	on.draw_circle(Vector2(0, -half.y + 14.0), 9.0, Letters.INK, true, -1.0, true)
	on.draw_circle(Vector2(-1, -half.y + 12.0), 7.0, RED, true, -1.0, true)
	on.draw_circle(Vector2(-3, -half.y + 9.0), 2.2, Color(1, 0.8, 0.7), true, -1.0, true)
	on.draw_set_transform_matrix(Transform2D.IDENTITY)


## Writes one line in somebody's hand. "at" is the top of it.
static func write(on: CanvasItem, who: StringName, text: String, at: Vector2, size: int, ink: Color, line_up := Letters.LEFT, bold := false) -> float:
	var f := pen(who)
	var long := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var base := Vector2(at.x - long * [0.0, 0.5, 1.0][line_up], at.y + f.get_ascent(size))
	if bold and f != Letters.font(true):
		on.draw_string_outline(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(size / 16, 2), ink)
	on.draw_string(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
	return long


static func break_up(who: StringName, text: String, size: int, room: float) -> PackedStringArray:
	var f := pen(who)
	var out: PackedStringArray = []
	var line := ""
	for word in text.split(" ", false):
		var longer := word if line == "" else line + " " + word
		if line != "" and f.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room:
			out.append(line)
			line = word
		else:
			line = longer
	if line != "":
		out.append(line)
	return out


static func step_of(who: StringName, size: int) -> float:
	return pen(who).get_height(size) * float(HANDS[who].gap)


## The words of a note, broken up and as large as there is room for.
static func _lay_out(note: Dictionary, who: StringName, room: Vector2, most: float) -> Dictionary:
	var id := "%s %s %d %d" % [note.get("id", 0), str(note.get("title", "")), roundi(room.x), roundi(room.y)]
	if _laid.has(id) and _laid[id].says == note.get("says", ""):
		return _laid[id]
	var hand: Dictionary = HANDS[who]
	var f := pen(who)
	var title := str(note.get("title", ""))
	var head := roundi(most * 1.55 * float(hand.big))
	while head > 14 and f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, head).x > room.x:
		head -= 1
	var says := str(note.get("says", ""))
	var hint := str(note.get("hint", ""))
	var size := roundi(most * float(hand.big))
	var lines: PackedStringArray
	var more: PackedStringArray
	while true:
		lines = break_up(who, says, size, room.x)
		more = break_up(who, "PS  " + hint, size, room.x) if hint != "" else PackedStringArray()
		if step_of(who, head) + 6.0 + (lines.size() + more.size() + 1.1) * step_of(who, size) <= room.y or size <= 13:
			break
		size -= 1
	if _laid.size() > 24:
		_laid.clear()
	_laid[id] = {"says": says, "head": head, "size": size, "lines": lines, "more": more}
	return _laid[id]


static func _fill(on: CanvasItem, half: Vector2, note: Dictionary, who: StringName, luck: int) -> void:
	var hand: Dictionary = HANDS[who]
	var ink: Color = hand.ink
	var wide := half.x * 2.0
	var pad := clampf(wide * 0.075, 20.0, 34.0)
	var left := -half.x + pad
	var tall := half.y > half.x * 0.9
	var flat := half.y < half.x * 0.5 # three above each other on half a screen: the words need all the room there is
	var top := -half.y + maxf(wide * float(hand.top) * (1.0 if tall else 0.62), 30.0)
	var full := wide - pad * 2.0
	var chart: Rect2
	var room: Vector2
	if tall:
		room = Vector2(full, half.y - pad - full * 0.52 - top)
	elif flat: # the pay goes under the chart
		chart = Rect2(half.x - pad - full * 0.24, -half.y + 28.0, full * 0.24, half.y * 2.0 - 42.0 - pad * 0.6 - 48.0)
		room = Vector2(full * 0.73, half.y - pad * 0.5 - top)
	else:
		var high := half.y * 2.0 - 46.0 - pad * 0.7
		chart = Rect2(half.x - pad - minf(high * 0.78, full * 0.24), -half.y + 32.0, minf(high * 0.78, full * 0.24), high)
		room = Vector2(full * 0.55, half.y - pad * 0.6 - top)
	var laid := _lay_out(note, who, room, 31.0 if tall else (24.0 if flat else 27.0))
	var size: int = laid.size
	var step := step_of(who, size)
	var y := top
	if tall: # few words leave more room for the chart
		var ends: float = top + step_of(who, laid.head) + 6.0 + (laid.lines.size() + laid.more.size() + 1.3) * step + 10.0
		var high: float = clampf(half.y - pad - ends, full * 0.50, full * 0.57 * 1.36)
		chart = Rect2(left, half.y - pad - high, full * 0.57, high)
	write(on, who, str(note.get("title", "")), Vector2(left, y), laid.head, ink, Letters.LEFT, true)
	y += step_of(who, laid.head) + 6.0
	for line: String in laid.lines:
		write(on, who, line, Vector2(left, y), size, ink)
		y += step
	for line: String in laid.more:
		write(on, who, line, Vector2(left, y), size, Color(ink, 0.80))
		y += step
	write(on, who, String(hand.name), Vector2(left + room.x, y + step * 0.05), roundi(size * 1.12), ink, Letters.RIGHT, true)
	ChartInk.tiny(on, chart, shown_at(note), ink, luck)
	var pay := "$%d" % int(note.get("pays", 0))
	var beside := Rect2(chart.end.x + 10.0, chart.position.y, half.x - pad - chart.end.x - 10.0, chart.size.y) if tall else Rect2(left + room.x + 8.0, chart.position.y, chart.position.x - left - room.x - 20.0, chart.size.y)
	if flat:
		beside = Rect2(chart.position.x, chart.end.y, chart.size.x, 48.0)
	var figures := Letters.fitting(pay, 46 if flat else 84, beside.size.x - 6.0, true)
	var under := beside.end.y - Letters.high(figures, true) * 0.96
	Letters.write(on, pay, Vector2(beside.get_center().x, under), figures, RED, 0, Letters.MIDDLE, true)
	var long := Letters.wide(pay, figures, true)
	for i in 2: # so that you can't miss it
		Letters.stroke(on, Vector2(beside.get_center().x - long * (0.5 - 0.05 * i), beside.end.y - 4.0 + i * 7.0), Vector2(beside.get_center().x + long * (0.52 - 0.12 * i), beside.end.y - 8.0 + i * 7.0), 3.4, RED)
	var doodle := minf(beside.size.x * 0.40, (beside.size.y - Letters.high(figures, true)) * 0.42)
	if doodle > 14.0:
		ChartInk.picture(on, StringName("job_" + str(note.get("kind", ""))), Vector2(beside.get_center().x, beside.position.y + doodle * 1.05), doodle, Color(ink, 0.85), maxf(doodle * 0.055, 2.0))
