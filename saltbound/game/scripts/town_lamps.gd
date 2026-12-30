class_name TownLamps
extends Node3D
## The few real lamps in Container Town. They light people and what people carry, because the town has its own lamplight painted on
## already. By day the ones under an awning give a little cool light from the side of the sea, so that faces don't go dark.

const WARM := Color(1.0, 0.68, 0.36)
const COOL := Color(0.80, 0.92, 1.0)
const SEEN := 42.0 ## metres. Further off than this nobody can tell

@export var by_night := 3.0
@export var by_day := 1.1

var _until := 0.0


func _process(delta: float) -> void:
	_until -= delta
	if _until > 0.0:
		return
	_until = 0.4
	var dark := 1.0 - smoothstep(0.25, 0.65, Weather.daylight)
	for l: OmniLight3D in get_children():
		var inside: bool = l.get_meta(&"inside", false)
		var d := 1.0 if inside else dark
		l.light_color = COOL.lerp(WARM, d)
		l.light_energy = lerpf(by_day if l.get_meta(&"awning", false) else 0.0, by_night, d)
		l.visible = l.light_energy > 0.02 and get_tree().get_nodes_in_group(&"players").any(func(p: Player) -> bool:
				return p.global_position.distance_to(l.global_position) < SEEN)
