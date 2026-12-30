class_name WorkGauge
extends Control
## What you see while you have a spanner in your hands: a curve with a needle that shows how hard you pull, and the gold part where
## it bites. While the part is out of line it is two rings instead, one that stays and one that moves with your eyes.

const INK := Color(0.04, 0.05, 0.07)
const PAPER := Color(0.95, 0.93, 0.86)
const GOLD := Color(0.98, 0.72, 0.26)
const RED := Color(0.86, 0.24, 0.16)
const RADIUS := 82.0
const HALF := 1.05

var _shown := 0.0
var _now := {}
var _clock := 0.0

@onready var hud: Hud = get_parent()
@onready var player: Player = hud.player


func _process(delta: float) -> void:
	_clock += delta
	var on := player.holding_on
	var g := {}
	if is_instance_valid(on) and on.has_method(&"gauge"):
		g = on.call(&"gauge", player)
	_shown = move_toward(_shown, 0.0 if g.is_empty() else 1.0, delta * 6.0)
	if not g.is_empty():
		_now = g
	visible = _shown > 0.0 and not _now.is_empty()
	if visible:
		queue_redraw()


func _angle(t: float) -> float:
	return -PI * 0.5 - HALF + 2.0 * HALF * clampf(t, 0.0, 1.0)


func _draw() -> void:
	var fade := Color(1, 1, 1, _shown)
	if _now.in_line:
		var hot: bool = _now.sweet
		draw_arc(Vector2.ZERO, RADIUS, _angle(0.0) - 0.05, _angle(1.0) + 0.05, 40, Color(INK, 0.92) * fade, 22.0, true)
		draw_arc(Vector2.ZERO, RADIUS, _angle(0.0), _angle(_now.from) - 0.02, 24, Color(PAPER, 0.92) * fade, 12.0, true)
		draw_arc(Vector2.ZERO, RADIUS, _angle(_now.from), _angle(_now.to), 14, (GOLD.lerp(Color.WHITE, 0.4 + 0.4 * sin(_clock * 28.0)) if hot else GOLD) * fade, 13.0, true)
		draw_arc(Vector2.ZERO, RADIUS, _angle(_now.to) + 0.02, _angle(1.0), 8, RED * fade, 12.0, true)
		var a := _angle(_now.pull)
		var out := Vector2(cos(a), sin(a))
		var side := Vector2(-out.y, out.x)
		draw_colored_polygon(PackedVector2Array([out * (RADIUS + 19.0) + side * 11.0, out * (RADIUS + 19.0) - side * 11.0, out * (RADIUS - 20.0)]), INK * fade)
		draw_colored_polygon(PackedVector2Array([out * (RADIUS + 14.0) + side * 6.0, out * (RADIUS + 14.0) - side * 6.0, out * (RADIUS - 13.0)]), (GOLD if hot else PAPER) * fade)
	else:
		var off: Vector2 = _now.off
		var at := Vector2(off.x, -off.y) * 74.0
		var close := off.length() < 0.2
		draw_arc(Vector2.ZERO, 17.0, 0.0, TAU, 32, INK * fade, 9.0, true)
		draw_arc(Vector2.ZERO, 17.0, 0.0, TAU, 32, (GOLD if close else PAPER) * fade, 4.5, true)
		draw_line(Vector2.ZERO, at, Color(INK, 0.5) * fade, 3.0, true)
		draw_arc(at, 9.0, 0.0, TAU, 24, INK * fade, 9.0, true)
		draw_arc(at, 9.0, 0.0, TAU, 24, (GOLD if close else RED) * fade, 5.0, true)
	var done: PackedFloat32Array = _now.done
	for n in done.size(): # how far each bolt is in
		for i in Bolting.PULLS:
			var p := Vector2((n - 0.5) * 92.0 + (i - 1.5) * 17.0, 44.0)
			draw_circle(p, 7.5, INK * fade, true, -1.0, true)
			draw_circle(p, 5.0, (GOLD if done[n] * Bolting.PULLS > i + 0.5 else Color(PAPER, 0.35)) * fade, true, -1.0, true)
