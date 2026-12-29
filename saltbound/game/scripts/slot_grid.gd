class_name SlotGrid
extends Control
## A grid of slots with things in them: your bag, a locker, your tools, what you wear, a trader's goods. It draws itself and
## knows what is where. Whoever owns it fills "cells" and decides what a press does.
##
##   grid.cells = SlotGrid.cells_of(piles)     goods as they lie in the slots, see piles.gd
##   grid.at = 3   grid.lit = true             the slot you are on, and whether the buttons are on this grid at all
##   grid.cell_at(point)                       the slot under a point of this control, or -1
##   grid.nudge(3)   grid.refuse(3)            makes one hop, or shake its head
##
## A cell is a dictionary, and all of it may be left out:
##   kind: whose picture to show     picture: another picture     n: how many     words: a few small words, such as "3.2 kg"
##   hint: what belongs in an empty one, such as "Head"     mark: a gold tick     faint: can't be used just now
##   shut: there is no slot here now     dot: a gold dot in the corner, for something new

@export var columns := 4
@export var side := 84.0
@export var gap := 8.0

var cells: Array[Dictionary] = []:
	set(some):
		if some.hash() != cells.hash():
			cells = some
			at = clampi(at, 0, maxi(cells.size() - 1, 0))
			queue_redraw()
var at := 0:
	set(to):
		if to != at:
			at = to
			queue_redraw()
var lit := false:
	set(on):
		if on != lit:
			lit = on
			queue_redraw()

var _hops: Dictionary[int, float] = {} # slots that are hopping, and for how much longer
var _shakes: Dictionary[int, float] = {}
var _clock := 0.0


## Goods in slots as cells. Slots that aren't there now, up to "shown", are drawn shut.
static func cells_of(piles: Piles, shown := 0) -> Array[Dictionary]:
	piles.sort_out()
	var out: Array[Dictionary] = []
	for i in maxi(piles.piles.size(), shown):
		var p: Dictionary = piles.piles[i] if i < piles.piles.size() else {}
		if not p.is_empty():
			out.append({"kind": p.kind, "n": p.n, "faint": i >= piles.slots})
		else:
			out.append({} if i < piles.slots else {"shut": true})
	return out


# ---------------------------------------------------------------- where everything is

func rows() -> int:
	return ceili(cells.size() / float(columns))


func rect_of(i: int) -> Rect2:
	return Rect2(Vector2(i % columns, i / columns) * (side + gap), Vector2(side, side))


## How much room it takes.
func takes() -> Vector2:
	return Vector2(columns, rows()) * (side + gap) - Vector2(gap, gap)


func cell_at(point: Vector2) -> int:
	if point.x < 0.0 or point.y < 0.0:
		return -1
	var c := Vector2i(point / (side + gap))
	var i := c.y * columns + c.x
	return i if c.x < columns and i < cells.size() and rect_of(i).grow(gap * 0.5).has_point(point) else -1


## Makes the slots small enough for this many to fit in this room. They are never bigger than "biggest".
func fit(many: int, room: Vector2, biggest := 84.0, fewest := 1) -> void:
	var best := 0.0
	for wide in range(fewest, many + 1):
		var s := minf((room.x + gap) / wide, (room.y + gap) / ceilf(many / float(wide))) - gap
		if minf(s, biggest) > best + 0.01:
			best = minf(s, biggest)
			columns = wide
	side = floorf(best)
	size = room
	queue_redraw()


# ---------------------------------------------------------------- drawing

func nudge(i: int) -> void:
	_hops[i] = 1.0
	set_process(true)


func refuse(i: int) -> void:
	_shakes[i] = 1.0
	set_process(true)


func _process(delta: float) -> void:
	_clock += delta
	for moving: Dictionary[int, float] in [_hops, _shakes]:
		for i: int in moving.keys():
			moving[i] -= delta * 4.5
			if moving[i] <= 0.0:
				moving.erase(i)
	if is_visible_in_tree() and (lit or not _hops.is_empty() or not _shakes.is_empty()):
		queue_redraw()


func _draw() -> void:
	for i in cells.size():
		if not (lit and i == at):
			_draw_cell(i)
	if lit and at < cells.size(): # last, because its frame reaches over the ones beside it
		_draw_cell(at)


func _draw_cell(i: int) -> void:
	var c := cells[i]
	var box := rect_of(i)
	var on := lit and i == at
	if _shakes.has(i):
		box.position.x += sin(_shakes[i] * 21.0) * 5.0 * _shakes[i]
	if c.get("shut", false):
		_draw_shut(box.grow(-side * 0.05))
	else:
		draw_texture_rect(Letters.sheet(&"ui_slot"), box, false, Color(1.5, 1.45, 1.35) if on else Color.WHITE)
	var kind: StringName = c.get("kind", &"")
	if kind != &"" and not c.has("picture") and not Letters.has_picture(kind): # nobody has drawn it yet, so its name has to do
		var lines := Letters.break_up(Catalogue.GOODS.get(kind, String(kind).capitalize()), roundi(side * 0.22), side * 0.86)
		for l in lines.size():
			Letters.write(self, lines[l], Vector2(box.get_center().x, box.get_center().y + side * 0.23 * (l - lines.size() * 0.5)), roundi(side * 0.22), Color(Letters.PAPER, 0.4 if c.get("faint", false) else 1.0), 5, Letters.MIDDLE)
	elif kind != &"" or c.has("picture"):
		var hop := sin(_hops.get(i, 0.0) * PI)
		var spot := box.grow(-side * (0.08 - 0.07 * hop))
		spot.position.y -= hop * side * 0.05
		draw_texture_rect(c.get("picture", Letters.picture(kind)), spot, false, Color(1, 1, 1, 0.4) if c.get("faint", false) else Color.WHITE)
	elif c.has("hint"):
		var small := Letters.fitting(c.hint, roundi(side * 0.24), side * 0.8)
		Letters.write(self, c.hint, box.get_center() - Vector2(0, Letters.high(small) * 0.5), small, Color(Letters.PAPER, 0.45), 0, Letters.MIDDLE)
	var letters := roundi(clampf(side * 0.32, 15.0, 27.0))
	if int(c.get("n", 1)) > 1:
		Letters.write(self, str(c.n), box.end - Vector2(side * 0.09, Letters.high(letters) + side * 0.01), letters, Letters.PAPER, roundi(letters * 0.36), Letters.RIGHT)
	elif c.has("words"):
		var small := Letters.fitting(c.words, roundi(letters * 0.9), side * 0.92)
		Letters.write(self, c.words, Vector2(box.get_center().x, box.end.y - Letters.high(small) - side * 0.01), small, Letters.PAPER, roundi(small * 0.36), Letters.MIDDLE)
	if c.get("mark", false):
		Letters.tick(self, box.position + Vector2(side * 0.20, side * 0.20), side * 0.24)
	elif c.get("dot", false):
		draw_circle(box.position + Vector2(side * 0.17, side * 0.17), side * 0.10, Letters.INK, true, -1.0, true)
		draw_circle(box.position + Vector2(side * 0.17, side * 0.17), side * 0.065, Letters.GOLD, true, -1.0, true)
	if on:
		var out := side * (0.055 + 0.012 * sin(_clock * 5.0))
		draw_texture_rect(Letters.sheet(&"ui_frame"), box.grow(out), false)


## A slot that isn't there now: only stitches where it would be.
func _draw_shut(box: Rect2) -> void:
	var corners: PackedVector2Array = [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	for i in 4:
		draw_dashed_line(corners[i], corners[(i + 1) % 4], Color(Letters.INK, 0.42), maxf(side * 0.028, 1.5), side * 0.11, true, true)
