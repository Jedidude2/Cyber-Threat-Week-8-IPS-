class_name BoatLadder
extends Ladder
## A ladder that is part of a boat, such as the one in a hold. Walk into it and keep walking to go up, step back to go down.
## Its foot is at 0, 0, 0 and you stand on its +z side.

@export var high := 2.0
@export var reach := 0.62


func _ready() -> void:
	add_to_group(&"ladders")


func climb_height(feet: Vector3) -> float:
	var at := to_local(feet)
	if absf(at.x) > HALF_WIDE or at.z < -0.15 or at.z > reach or at.y < -0.3 or at.y > high - 0.02:
		return -1.0
	return maxf(at.y, 0.0)
