class_name SiteLadder
extends Ladder
## A ladder bolted to one of the places at sea. It is as tall as it needs to be, and it can stand on something that leans.

const OUT := 0.78 ## metres in front of the rungs that you can still hold on

@export var tall := 5.0 ## metres from its foot to the floor above


func _ready() -> void:
	add_to_group(&"ladders")


func climb_height(feet: Vector3) -> float:
	var at := to_local(feet)
	if absf(at.x) > HALF_WIDE or at.z < -0.08 or at.z > OUT or at.y < -0.7 or at.y > tall - 0.02:
		return -1.0
	return maxf(at.y, 0.0)


## Flat, because a ladder that leans still wants you to walk straight at it.
func ahead() -> Vector3:
	return -Vector3(global_basis.z.x, 0.0, global_basis.z.z).normalized()


## The light leans, so going straight up would take you off the side of its ladder. This keeps you in the middle.
func _physics_process(delta: float) -> void:
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		if p.mode == Player.Mode.WALK and not p.is_on_floor() and climb_height(p.global_position) > 0.0:
			p.global_position -= Vector3(global_basis.x.x, 0.0, global_basis.x.z) * to_local(p.global_position).x * minf(1.0, delta * 5.0)
