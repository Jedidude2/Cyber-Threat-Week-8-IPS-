class_name TickBox
extends Control
## The little box beside a goal. It gets a tick when the goal is done.

const INK := Color(0.04, 0.05, 0.07)
const PAPER := Color(0.95, 0.93, 0.86)
const GOLD := Color(0.98, 0.72, 0.26)

var ticked := false:
	set(on):
		if on != ticked:
			ticked = on
			_drawn = 0.0
			set_process(on)
			queue_redraw()

var _drawn := 0.0


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_drawn = minf(_drawn + delta * 5.0, 1.0)
	queue_redraw()
	if _drawn >= 1.0:
		set_process(false)


func _draw() -> void:
	var box := Rect2(4, 10, 28, 28)
	draw_rect(box.grow(4), INK)
	draw_rect(box, GOLD if ticked else PAPER)
	if not ticked:
		draw_rect(box.grow(-4), Color(0.10, 0.20, 0.23))
		return
	# Drawn the way a pen does it: down, then up.
	var a := box.position + Vector2(5, 14)
	var b := box.position + Vector2(12, 22)
	var c := box.position + Vector2(33, -9)
	draw_line(a, a.lerp(b, minf(_drawn * 3.0, 1.0)), INK, 6.0, true)
	if _drawn > 0.33:
		draw_line(b, b.lerp(c, (_drawn - 0.33) / 0.67), INK, 6.0, true)
