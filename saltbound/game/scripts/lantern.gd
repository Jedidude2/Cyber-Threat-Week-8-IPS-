class_name Lantern
extends Area3D
## A lantern you can light and put out.

@export var lit := true
@export var brightness := 1.6
@export var light: OmniLight3D
@export var glass: MeshInstance3D

var _now := 0.0
var _t := 0.0


var _click := AudioStreamPlayer3D.new()


func _ready() -> void:
	_now = 1.0 if lit else 0.0
	_click.unit_size = 4.0
	_click.volume_db = -6.0
	add_child(_click)


func use(_who: Player) -> void:
	lit = not lit
	_click.stream = WorldSounds.sound("lantern_on" if lit else "lantern_off")
	_click.play()


func prompt(_who: Player) -> String:
	return "Put out the lantern" if lit else "Light the lantern"


func _process(delta: float) -> void:
	_t += delta
	_now = move_toward(_now, 1.0 if lit else 0.0, delta * 4.0)
	var flicker := 1.0 + 0.05 * sin(_t * 9.0) + 0.035 * sin(_t * 23.0 + 1.0)
	light.light_energy = brightness * _now * flicker
	light.omni_range = lerpf(12.0, 7.5, Weather.daylight) # a little goes a long way in the dark
	light.visible = _now > 0.01
	(glass.material_override as ShaderMaterial).set_shader_parameter(&"burn", _now * flicker)
