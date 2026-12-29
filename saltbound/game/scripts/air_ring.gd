class_name AirRing
extends Control
## How much air one person has left, as a thin ring round the middle of their own screen. It is there only while they
## are under water and for a moment after, and it beats with their heart when there is not much left.

const INK := Color(0.04, 0.05, 0.07)
const PAPER := Color(0.80, 0.96, 0.98)
const GOLD := Color(0.98, 0.72, 0.26)
const RED := Color(0.93, 0.27, 0.18)
const RADIUS := 46.0
const STAYS := 1.1 ## seconds it stays once your lungs are full again

var player: Player

var _seen := 0.0
var _stay := 0.0
var _shown := 100.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	player = (get_parent() as Hud).player


func _process(delta: float) -> void:
	var needs := player.needs
	if needs.under or needs.air < 99.0:
		_stay = STAYS
	_stay -= delta
	_seen = move_toward(_seen, 1.0 if _stay > 0.0 else 0.0, delta * 3.0)
	_shown = lerpf(_shown, needs.air, 1.0 - exp(-10.0 * delta))
	visible = _seen > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	var needs := player.needs
	var left := clampf(_shown / 100.0, 0.0, 1.0)
	var few := clampf(needs.air_left() / Needs.POUNDING, 0.0, 1.0) # 1 with time to spare, 0 with none
	var colour := PAPER.lerp(GOLD, 1.0 - smoothstep(0.25, 0.50, left)).lerp(RED, 1.0 - smoothstep(0.25, 0.9, few))
	colour = colour.lerp(Color.WHITE, needs.beat * 0.5)
	var r := RADIUS * (1.0 + 0.07 * needs.beat)
	var from := -PI / 2.0
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 72, Color(INK, 0.40 * _seen), 7.0, true)
	if left > 0.004:
		draw_arc(Vector2.ZERO, r, from, from + TAU * left, maxi(int(72 * left), 6), Color(INK, 0.9 * _seen), 8.0, true)
		draw_arc(Vector2.ZERO, r, from + 0.02, from + TAU * left - 0.02, maxi(int(72 * left), 6), Color(colour, _seen), 4.0, true)
	if needs.fed > 0.0: # a second, dotted ring outside it: you are on a hose, and this is how full the tank is
		for i in ceili(12.0 * needs.tank):
			var a := from + TAU * (i + 0.5) / 12.0
			draw_circle(Vector2.from_angle(a) * (r + 13.0), 4.0, Color(INK, 0.8 * _seen), true, -1.0, true)
			draw_circle(Vector2.from_angle(a) * (r + 13.0), 2.4, Color(PAPER, _seen), true, -1.0, true)
