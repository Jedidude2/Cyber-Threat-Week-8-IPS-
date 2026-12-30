class_name NightSign
extends Node3D
## A buoy, or a post on the docks, where something only shows itself after dark. By day there is something to look at. By night the
## water round it glows.

var twist: Twist = null
var glows := 0.0 ## how much it should

var _now := 0.0
var _clock := 0.0

@onready var light: OmniLight3D = $Light
@onready var ring: MeshInstance3D = $Ring


func _ready() -> void:
	ring.material_override = ring.material_override.duplicate()
	_process(0.0)


## It stands on the ground and not in the water.
func on_land() -> void:
	($Buoy as Node3D).hide()
	($Post as Node3D).show()
	ring.hide()


func _process(delta: float) -> void:
	_clock += delta
	_now = move_toward(_now, glows, delta * 0.35)
	if light.visible != (_now > 0.01):
		light.visible = _now > 0.01
		JobBoard.light_up($Buoy/Lantern, light.visible)
		JobBoard.light_up($Post/Lantern, light.visible)
	light.light_energy = _now * (1.5 + 0.25 * sin(_clock * 1.7))
	ring.visible = _now > 0.01 and ($Buoy as Node3D).visible
	(ring.material_override as ShaderMaterial).set_shader_parameter(&"amount", _now)


func prompt(_who: Player) -> String:
	return "Have a look at it" if glows <= 0.0 else ""


func use(who: Player) -> void:
	if glows <= 0.0 and twist:
		twist.call(&"looked", who)
