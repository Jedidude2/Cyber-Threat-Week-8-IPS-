class_name LastBreath
extends ColorRect
## The picture closing in from its edges as one person runs out of air. See shaders/last_breath.gdshader.

var player: Player

var _paint: ShaderMaterial
var _shown := 0.0
var _drawn := 0 # pictures so far


func _ready() -> void:
	player = (get_parent() as Hud).player
	_paint = (material as ShaderMaterial).duplicate() # two people may each have one on the screen
	material = _paint


func _process(delta: float) -> void:
	_shown = lerpf(_shown, player.needs.short, 1.0 - exp(-7.0 * delta))
	_drawn += 1
	visible = _shown > 0.01 or _drawn < 8 # the first pictures are behind a black screen, and the graphics card has to get to know it
	if visible:
		_paint.set_shader_parameter(&"amount", _shown)
		_paint.set_shader_parameter(&"beat", player.needs.beat)
		_paint.set_shader_parameter(&"wide", size.x / maxf(size.y, 1.0))
