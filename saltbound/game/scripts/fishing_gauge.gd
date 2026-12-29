class_name FishingGauge
extends Control
## The one thing on the screen while you fish: a ring that fills as you swing the rod back, and a curve with a needle that
## shows how tight the line is while a fish is on. The small fish points the way it swims and fades as it tires. The marks on
## the other side show which way to lean, and light up when you do.

const INK := Color(0.04, 0.05, 0.07)
const PAPER := Color(0.95, 0.93, 0.86)
const GOLD := Color(0.98, 0.72, 0.26)
const RED := Color(0.86, 0.24, 0.16)
const BLUE := Color(0.42, 0.62, 0.68)
const RADIUS := 96.0
const HALF := 0.98 ## radians from the top of the curve to each end
const TOP := 1.12 ## how tight the right end is. The line parts at 1

var _shown := 0.0 # how far it has come up
var _needle := 0.3
var _swims := 0.0
var _leans := 0.0
var _done := 0.0
var _clock := 0.0

@onready var hud: Hud = get_parent()
@onready var player: Player = hud.player
@onready var words: Label = $Words

var _rod: RodTool = null


func _ready() -> void:
	_rod = player.get_node_or_null(^"Camera/Hands/Rod") as RodTool


func _process(delta: float) -> void:
	if _rod == null:
		return
	_clock += delta
	var fighting := _rod.fight != null and _rod.state == RodTool.State.FIGHTING
	_shown = move_toward(_shown, 1.0 if fighting else 0.0, delta * 6.0)
	if fighting:
		var f := _rod.fight
		_needle = lerpf(_needle, f.tight, 1.0 - exp(-18.0 * delta))
		_swims = lerpf(_swims, f.swims, 1.0 - exp(-8.0 * delta))
		_leans = lerpf(_leans, maxf(_rod.lean, 0.0), 1.0 - exp(-10.0 * delta))
		_done = f.spirit
	var beside := _rod.state == RodTool.State.BESIDE
	words.visible = beside and not hud.use_label.visible and not player.controls.in_list
	if beside:
		words.text = "[%s]  Lift it out" % player.controls.button_name(&"interact") if _rod._in_reach(player) else "Go and get it"
	visible = _shown > 0.0 or beside or _rod.state == RodTool.State.SWINGING
	if visible:
		queue_redraw()


func _draw() -> void:
	if _rod.state == RodTool.State.SWINGING:
		_draw_ring()
	if _shown > 0.0:
		_draw_curve()


## The swing. It goes gold for the moment when letting go sends it furthest.
func _draw_ring() -> void:
	var p := clampf(_rod.power, 0.0, 1.0)
	draw_arc(Vector2.ZERO, 27.0, 0.0, TAU, 48, Color(INK, 0.55), 9.0, true)
	draw_arc(Vector2.ZERO, 27.0, -PI * 0.5, -PI * 0.5 + TAU * p, 48, GOLD if _rod.sweet else PAPER, 5.0, true)
	if _rod.sweet:
		draw_arc(Vector2.ZERO, 36.0 + 3.0 * sin(_clock * 30.0), 0.0, TAU, 48, GOLD, 4.0, true)


func _angle(tight: float) -> float:
	return -PI * 0.5 - HALF + 2.0 * HALF * clampf(tight / TOP, 0.0, 1.0)


func _draw_curve() -> void:
	var hot := smoothstep(0.80, 1.0, _needle)
	var shake := Vector2(sin(_clock * 71.0), cos(_clock * 57.0)) * 3.5 * hot * hot
	var fade := Color(1, 1, 1, _shown)
	var c := shake + Vector2(0.0, 14.0 * (1.0 - _shown))
	var from := _angle(0.0)
	var to := _angle(TOP)
	draw_arc(c, RADIUS, from - 0.045, to + 0.045, 40, Color(INK, 0.92) * fade, 24.0, true)
	draw_arc(c, RADIUS, from, _angle(FishFight.SLACK), 10, BLUE * fade, 13.0, true)
	draw_arc(c, RADIUS, _angle(FishFight.SLACK) + 0.02, _angle(0.80), 30, Color(PAPER, 0.92) * fade, 13.0, true)
	draw_arc(c, RADIUS, _angle(0.80) + 0.02, _angle(1.0), 12, GOLD.lerp(RED, 0.45) * fade, 13.0, true)
	draw_arc(c, RADIUS, _angle(1.0) + 0.01, to, 8, RED.lerp(Color(1.0, 0.85, 0.7), hot * (0.5 + 0.5 * sin(_clock * 40.0))) * fade, 13.0, true)
	var a := _angle(_needle)
	var out := Vector2(cos(a), sin(a))
	var side := Vector2(-out.y, out.x)
	var tip := c + out * (RADIUS - 13.0)
	draw_colored_polygon(PackedVector2Array([c + out * (RADIUS + 19.0) + side * 11.0, c + out * (RADIUS + 19.0) - side * 11.0, tip - out * 7.0]), INK * fade)
	draw_colored_polygon(PackedVector2Array([c + out * (RADIUS + 14.0) + side * 6.0, c + out * (RADIUS + 14.0) - side * 6.0, tip]), (RED if _needle > 0.8 else GOLD) * fade)
	_draw_fish(c + Vector2(_swims * 10.0, -RADIUS + 38.0), fade)
	_draw_lean(c + Vector2(0.0, -RADIUS + 38.0), fade)


## Which way it swims, and how much is left in it: it empties from the tail.
func _draw_fish(at: Vector2, fade: Color) -> void:
	var way := 1.0 if _swims >= 0.0 else -1.0
	var narrow := clampf(absf(_swims) * 3.0, 0.35, 1.0) # it turns round
	var beat := sin(_clock * (8.0 + 8.0 * _done)) * 3.0
	var body := func(grow: float) -> PackedVector2Array:
		return PackedVector2Array([at + Vector2((24.0 + grow) * way * narrow, 0.0), at + Vector2(9.0 * way * narrow, -8.5 - grow), at + Vector2(-9.0 * way * narrow, -5.5 - grow * 0.8), at + Vector2(-15.0 * way * narrow, -2.0 - grow * 0.7),
			at + Vector2((-25.0 - grow) * way * narrow, -9.0 - grow + beat), at + Vector2((-21.0 - grow) * way * narrow, beat), at + Vector2((-25.0 - grow) * way * narrow, 9.0 + grow + beat), at + Vector2(-15.0 * way * narrow, 2.0 + grow * 0.7),
			at + Vector2(-9.0 * way * narrow, 5.5 + grow * 0.8), at + Vector2(9.0 * way * narrow, 8.5 + grow)])
	draw_colored_polygon(body.call(4.5), INK * fade)
	draw_colored_polygon(body.call(0.0), Color(0.34, 0.40, 0.42).lerp(PAPER, _done) * fade)
	draw_circle(at + Vector2(14.0 * way * narrow, -2.0), 2.2, INK * fade, true, -1.0, true)


## Two marks on the side you should look to.
func _draw_lean(at: Vector2, fade: Color) -> void:
	if absf(_swims) < 0.18 or _done <= 0.0:
		return
	var way := -signf(_swims)
	for i in 2:
		var x := at.x + way * (44.0 + 15.0 * i + 4.0 * _leans)
		var points := PackedVector2Array([Vector2(x - way * 5.0, at.y - 9.0), Vector2(x + way * 5.0, at.y), Vector2(x - way * 5.0, at.y + 9.0)])
		draw_polyline(points, INK * fade, 9.0, true)
		draw_polyline(points, Color(PAPER, 0.75).lerp(GOLD, _leans) * fade, 4.5, true)
