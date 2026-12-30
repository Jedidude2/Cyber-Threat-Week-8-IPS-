class_name TodoPage
extends Control
## The To do page of the log book: everything there is to do, what is done, and what to do next. goals.gd has the list.

const INK := Color(0.07, 0.08, 0.10)
const FADED := Color(0.07, 0.08, 0.10, 0.50)
const GOLD := Color(0.88, 0.58, 0.12)
const LINE := 24.3 ## how high a line is, unless they wouldn't all fit

var goals: Goals

var _marker: Font = preload("res://assets/fonts/marker.woff2")
var _label: Font = preload("res://assets/fonts/label.woff2")


func _ready() -> void:
	goals.changed.connect(queue_redraw)
	visibility_changed.connect(queue_redraw)


func _draw() -> void:
	var half := size.x * 0.5
	var done := Goals.LIST.filter(func(id: StringName) -> bool: return goals.is_done(id)).size()
	draw_string(_marker, Vector2(26, 44), "To do", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, INK)
	draw_string(_label, Vector2(half - 190, 42), "%d of %d done" % [done, Goals.LIST.size()], HORIZONTAL_ALIGNMENT_RIGHT, 160, 24, FADED)
	var rows := ceili(Goals.LIST.size() * 0.5)
	var line := minf(LINE, (size.y - 72.0) / rows)
	for i in Goals.LIST.size():
		var id := Goals.LIST[i]
		var right := i >= rows
		var at := Vector2(half + 34.0 if right else 30.0, (22.0 if right else 62.0) + line * (i - rows if right else i))
		var is_next := id == goals.which and not goals.ticked
		var ticked := goals.is_done(id)
		var box := Rect2(at + Vector2(0, 4), Vector2(16, 16))
		if is_next:
			draw_rect(Rect2(at + Vector2(-7, 0), Vector2(half - 60.0, line)), Color(GOLD, 0.28))
		draw_rect(box, INK if not ticked else FADED, false, 2.0)
		if ticked:
			draw_polyline(PackedVector2Array([box.position + Vector2(2, 8), box.position + Vector2(7, 14), box.position + Vector2(19, -3)]), GOLD, 4.0, true)
		draw_string(_label, at + Vector2(27, 19), Goals.TITLES[id], HORIZONTAL_ALIGNMENT_LEFT, half - 110.0, 22, FADED if ticked else INK)
