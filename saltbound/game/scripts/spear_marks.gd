class_name SpearMarks
extends Control
## The rings round the dot while you hunt: how far the band is drawn, and how close a fish is to tearing itself loose.

const INK := Color(0.04, 0.05, 0.07)
const PAPER := Color(0.97, 0.95, 0.88)
const GOLD := Color(0.98, 0.72, 0.26)
const RED := Color(0.95, 0.24, 0.16)

var player: Player

var _drawn := 0.0
var _strain := 0.0
var _half := false # a gun has a notch half way


func _ready() -> void:
	player = (get_parent() as Hud).player


func _process(_delta: float) -> void:
	var tool := player.hands.tool_named(player.hands.holding) as HuntTool
	var drawn := tool.power if tool and tool.power < 1.0 or tool is SpearTool else 0.0
	var strain := tool.strain if tool else 0.0
	if absf(drawn - _drawn) > 0.001 or absf(strain - _strain) > 0.001:
		_drawn = drawn
		_strain = strain
		_half = tool is SpearGunTool
		queue_redraw()


func _draw() -> void:
	if _drawn > 0.0:
		_ring(_drawn, GOLD if _drawn >= 1.0 else PAPER)
		if _half:
			draw_line(Vector2(0, 21), Vector2(0, 33), INK, 4.0, true)
			draw_line(Vector2(0, 23), Vector2(0, 31), GOLD if _drawn >= 0.5 else PAPER, 2.0, true)
	elif _strain > 0.02:
		_ring(_strain, PAPER.lerp(RED, smoothstep(0.35, 0.8, _strain)))


func _ring(part: float, colour: Color) -> void:
	draw_arc(Vector2.ZERO, 27.0, 0.0, TAU, 48, Color(INK, 0.55), 9.0, true)
	draw_arc(Vector2.ZERO, 27.0, -PI / 2.0, -PI / 2.0 + TAU * part, 48, colour, 5.0, true)
