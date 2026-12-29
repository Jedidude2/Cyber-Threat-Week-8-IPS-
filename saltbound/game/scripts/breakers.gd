class_name Breakers
extends Marker3D
## The sound of the sea on a shore, and spray where waves hit the rocks.

@export var kind := &"waves_rocks" ## the loop. See WorldSounds
@export var loud := -9.0
@export var size := 14.0 ## how big it sounds
@export var reach := 110.0 ## metres you can hear it
@export var spots := PackedVector3Array() ## where waves may break, measured from here. Leave it empty for a quiet beach

var _until := 2.0


func _ready() -> void:
	WorldSounds.loop(kind, self, loud, size, reach)
	set_process(not spots.is_empty())


func _process(delta: float) -> void:
	_until -= delta
	if _until > 0.0:
		return
	_until = randf_range(0.5, 1.7)
	var who := _nearest()
	if who == null or who.global_position.distance_to(global_position) > 75.0:
		return
	var at := global_transform * spots[randi() % spots.size()]
	if at.distance_to(who.global_position) > 45.0:
		return
	at.y = Sea.height_at(at.x, at.z)
	if at.y < 0.08: # only where a wave has come up
		return
	Bits.splash(self, at, clampf(at.y * 2.4, 0.7, 1.9))
	if at.y > 0.25:
		WorldSounds.play_at(&"splash_big", at, -19.0, 0.75)


func _nearest() -> Node3D:
	var best: Node3D = null
	for p: Node3D in get_tree().get_nodes_in_group(&"players"):
		if best == null or p.global_position.distance_squared_to(global_position) < best.global_position.distance_squared_to(global_position):
			best = p
	return best
