class_name BagCard
extends Control
## A card of worn paper that tells you about one thing in plain words, with what you can do about it at the bottom.
## Fill "about", and it lays itself out for its size: words under the picture, or beside it if it is long and low.
##
##   card.about = {"kind": &"coconut", "title": "Coconut", "note": "3 in your bag", "says": "Sweet water and white flesh.",
##       "facts": [[&"food", "+8"]], "acts": [[&"main", "Space", "Eat it"]]}
##   card.act_at(point)     the act under a point of this control, such as &"main", or nothing

const PAD := 28.0

var about := {}: ## kind or picture, title, note, warn (a note in red), says, facts, bars, cost, acts. Any of it may be left out
	set(to):
		if to.hash() != about.hash():
			about = to
			queue_redraw()
var hot := &"": ## the act that the pointer is on
	set(to):
		if to != hot:
			hot = to
			queue_redraw()

var _acts: Dictionary[StringName, Rect2] = {}


func act_at(point: Vector2) -> StringName:
	for act in _acts:
		if _acts[act].has_point(point):
			return act
	return &""


func _draw() -> void:
	draw_style_box(paper(), Rect2(Vector2.ZERO, size))
	_acts.clear()
	if about.is_empty():
		return
	if about.keys() == ["bars"]:
		_bars(Rect2(PAD, PAD - 4.0, size.x - PAD * 2.0, size.y - PAD * 2.0 + 8.0))
	elif size.x > size.y * 1.9:
		_draw_low()
	else:
		_draw_tall()


func _draw_tall() -> void:
	var wide := size.x - PAD * 2.0
	var pic := minf(104.0, size.y * 0.25)
	var left := PAD
	if about.has("kind") or about.has("picture"):
		_picture(Rect2(PAD - 6.0, PAD - 8.0, pic, pic))
		left = PAD + pic + 8.0
	var y := _heading(Vector2(left, PAD - 2.0), size.x - PAD - left, pic - 10.0)
	y = maxf(y, PAD + (pic if left > PAD else 50.0)) + 2.0
	Letters.stroke(self, Vector2(PAD, y), Vector2(size.x - PAD, y), 3.0, Color(Letters.INK, 0.8))
	y += 10.0
	var acts: Array = about.get("acts", [])
	var tall := _act_high()
	var top := size.y - PAD + 6.0 - acts.size() * tall
	var below: float = (44.0 if about.has("facts") and not about.facts.is_empty() else 0.0) + (about.bars.size() * 30.0 if about.has("bars") else 0.0)
	var says: String = about.get("says", "")
	y = Letters.write_all(self, says, Vector2(PAD, y), Letters.size_for(says, _small(), Vector2(wide, top - below - y)), wide)
	_facts(Vector2(PAD, y + 6.0))
	for i in acts.size():
		_act(acts[i], Rect2(PAD - 8.0, top + i * tall, wide + 16.0, tall))
	if about.has("bars"): # they stand on the bottom, so they are always in the same place
		var needs := minf(about.bars.size() * 33.0, size.y - PAD + 2.0 - tall - y)
		_bars(Rect2(PAD, size.y - PAD + 2.0 - tall - needs, wide, needs))


func _draw_low() -> void:
	var acts: Array = about.get("acts", [])
	var tall := _act_high()
	var wide := 0.0
	for a: Array in acts:
		wide = maxf(wide, Letters.wide(a[1], _key_size()) + Letters.wide(a[2], _small()) + 58.0)
	wide = minf(wide, size.x * 0.44)
	var pic := minf(size.y - PAD * 2.0 + 8.0, 118.0)
	_picture(Rect2(PAD - 4.0, PAD - 6.0, pic, pic))
	var left := PAD + pic + 12.0
	var right := size.x - PAD - wide - (24.0 if wide > 0.0 else 0.0)
	var y := _heading(Vector2(left, PAD - 6.0), right - left, 0.0)
	var says: String = about.get("says", "")
	var below: float = 44.0 if about.has("facts") and not about.facts.is_empty() else 0.0
	y = Letters.write_all(self, says, Vector2(left, y + 4.0), Letters.size_for(says, _small(), Vector2(right - left, size.y - PAD * 0.6 - below - y)), right - left)
	_facts(Vector2(left, y + 4.0))
	var top := (size.y - acts.size() * tall) * 0.5
	for i in acts.size():
		_act(acts[i], Rect2(size.x - PAD - wide - 4.0, top + i * tall, wide + 12.0, tall))


func _small() -> int:
	return about.get("small", 27)


func _act_high() -> float:
	return minf(44.0, (size.y - 30.0) / 3.0)


func _key_size() -> int:
	return roundi((_act_high() - 12.0) * 0.66)


func _picture(box: Rect2) -> void:
	var picture: Texture2D = about.get("picture", Letters.picture(about.get("kind", &"")) if about.has("kind") else null)
	if picture:
		draw_texture_rect(picture, box, false)


## The name and the small line under it. "tall" is the picture beside it, to stand in the middle of.
func _heading(at: Vector2, wide: float, tall: float) -> float:
	var title: String = about.get("title", "")
	var big := 38
	var lines: PackedStringArray = [title]
	if Letters.wide(title, big, true) > wide:
		lines = Letters.break_up(title, roundi(big * 1.02), wide)
		if lines.size() > 2 or tall <= 0.0:
			lines = [title]
		for line in lines:
			big = mini(big, Letters.fitting(line, big, wide, true))
	var note: String = about.get("warn", about.get("note", ""))
	var small := Letters.fitting(note, 25, wide)
	var needs := lines.size() * Letters.high(big, true) * 0.86 + (Letters.high(small) if note != "" else 0.0)
	at.y += maxf(tall - needs, 0.0) * 0.5
	for line in lines:
		Letters.write(self, line, at, big, Letters.INK, 0, Letters.LEFT, true)
		at.y += Letters.high(big, true) * 0.86
	if note != "":
		Letters.write(self, note, at, small, Letters.RUST if about.has("warn") else Letters.FADED, 0)
		at.y += Letters.high(small)
	return at.y


## Little pictures with a few words each, side by side.
func _facts(at: Vector2) -> float:
	var facts: Array = about.get("facts", [])
	if facts.is_empty():
		return at.y
	var x := at.x
	for f: Array in facts:
		if f[0] != &"":
			draw_texture_rect(Letters.picture(f[0]), Rect2(x, at.y, 40, 40), false)
			x += 44.0
		x += Letters.write(self, f[1], Vector2(x, at.y + 3.0), 28, f[2] if f.size() > 2 else Letters.INK, 0) + 20.0
	return at.y + 44.0


## [words, how much now, how much it would be, where nothing at all would be], all from 0 to 1. What would change is hatched,
## in green if it gets better and in rust if it gets worse.
func _bars(box: Rect2) -> void:
	var some: Array = about.bars
	var tall := box.size.y / some.size()
	var small := roundi(minf(24.0, tall * 0.82))
	var words := 0.0
	for b: Array in some:
		words = maxf(words, Letters.wide(b[0], small))
	for i in some.size():
		var b: Array = some[i]
		var y := box.position.y + i * tall
		Letters.write(self, b[0], Vector2(box.position.x, y + (tall - Letters.high(small)) * 0.5), small, Letters.INK, 0)
		var bar := Rect2(box.position.x + words + 14.0, y + tall * 0.5 - 8.0, box.size.x - words - 14.0, 16.0)
		draw_rect(bar.grow(3.0), Letters.INK)
		draw_rect(bar, Color(0.70, 0.62, 0.46))
		var low := minf(b[1], b[2])
		var high := maxf(b[1], b[2])
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * low, bar.size.y)), Color(0.16, 0.30, 0.32))
		if high > low + 0.005:
			var part := Rect2(bar.position + Vector2(bar.size.x * low, 0), Vector2(bar.size.x * (high - low), bar.size.y))
			draw_rect(part, Color(0.20, 0.62, 0.42) if b[2] > b[1] else Color(0.80, 0.27, 0.13))
			var x := part.position.x + 3.0
			while x < part.end.x: # pen strokes
				draw_line(Vector2(minf(x + 6.0, part.end.x), part.position.y), Vector2(x, part.end.y), Color(Letters.INK, 0.55), 1.6, true)
				x += 7.0
		if b[3] > 0.0:
			draw_line(bar.position + Vector2(bar.size.x * b[3], -4.0), bar.position + Vector2(bar.size.x * b[3], bar.size.y + 4.0), Letters.INK, 3.0)


func _act(act: Array, box: Rect2) -> void:
	_acts[act[0]] = box
	if act[0] == hot:
		draw_rect(box, Color(Letters.GOLD, 0.45))
	var tall := box.size.y - 12.0
	var long := Letters.key(self, act[1], box.position + Vector2(8, 5), tall, act[0] == hot)
	var size_now := Letters.fitting(act[2], _small(), box.size.x - long - 26.0)
	Letters.write(self, act[2], Vector2(box.position.x + long + 20.0, box.position.y + (box.size.y - Letters.high(size_now)) * 0.5 - 1.0), size_now, Letters.INK, 0)


static var _paper: StyleBoxTexture

static func paper() -> StyleBoxTexture:
	if _paper == null:
		_paper = patch(&"ui_paper", 48)
	return _paper


## A picture whose corners stay as they are and whose middle repeats.
static func patch(title: StringName, margin: float) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = Letters.sheet(title)
	box.set_texture_margin_all(margin)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT # whole ones only, or the stitches would not meet
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return box
