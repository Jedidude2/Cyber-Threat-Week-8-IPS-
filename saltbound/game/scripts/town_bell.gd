class_name TownBell
extends StaticBody3D
## The bell by the visitors' berth. Anybody may ring it, and it swings.

var _swing := 0.0
var _time := 0.0

@onready var look: Node3D = get_parent().get_node(^"Look")


func usable(_who: Player) -> bool:
	return _swing < 0.3


func prompt(_who: Player) -> String:
	return "Ring the bell"


func use(who: Player) -> void:
	_swing = 1.0
	_time = 0.0
	Feel.play(who, &"clunk", 0.5)
	WorldSounds.play_at(&"ship_bell", global_position + Vector3(0.75, 1.9, 0.0), -4.0, 1.12)


func _process(delta: float) -> void:
	if _swing <= 0.0:
		return
	_time += delta
	_swing = maxf(_swing - delta * 0.5, 0.0)
	look.rotation.z = sin(_time * 9.0) * 0.018 * _swing
