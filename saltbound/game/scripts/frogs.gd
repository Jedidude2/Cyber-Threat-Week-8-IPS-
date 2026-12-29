class_name Frogs
extends Marker3D
## Frogs that nobody ever sees. They call by the lagoon at dusk, at night and in the rain, and stop when you come close.

@export var wide := 9.0 ## metres round here

var _until := 5.0


func _process(delta: float) -> void:
	_until -= delta
	if _until > 0.0:
		return
	_until = randf_range(1.2, 7.0)
	if not (Weather.is_night() or Weather.rain > 0.3 or Weather.hour > 18.2 or Weather.hour < 5.5):
		return
	var a := randf() * TAU
	var at := global_position + Vector3(cos(a) * wide, 0.2, sin(a) * wide)
	for p: Node3D in get_tree().get_nodes_in_group(&"players"):
		if p.global_position.distance_to(at) < 5.0:
			return
	WorldSounds.play_at(&"frog", at, -14.0, randf_range(0.85, 1.15))
