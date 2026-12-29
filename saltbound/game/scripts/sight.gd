class_name Sight
extends Control
## The dot you aim with, and a ring round it that fills as you wind up a throw.

const INK := Color(0.04, 0.05, 0.07)
const PAPER := Color(0.97, 0.95, 0.88)
const GOLD := Color(0.98, 0.72, 0.26)

var power := 0.0:
	set(p):
		if p != power:
			power = p
			queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 5.5, INK, true, -1.0, true)
	draw_circle(Vector2.ZERO, 3.5, PAPER, true, -1.0, true)
	if power > 0.0:
		draw_arc(Vector2.ZERO, 27.0, 0.0, TAU, 48, Color(INK, 0.55), 9.0, true)
		draw_arc(Vector2.ZERO, 27.0, -PI / 2.0, -PI / 2.0 + TAU * power, 48, GOLD if power >= 1.0 else PAPER, 5.0, true)
