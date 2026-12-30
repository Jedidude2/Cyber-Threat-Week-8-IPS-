class_name TownLadder
extends Ladder
## A ladder in Container Town. It is climbed like the ones at home, but it can be any height, and its foot is at its origin.

@export var high := 2.6


func _ready() -> void:
	add_to_group(&"ladders")


func climb_height(feet: Vector3) -> float:
	var at := to_local(feet)
	if absf(at.x) > HALF_WIDE or at.z < -0.1 or at.z > REACH or at.y < -0.3 or at.y > high - 0.02:
		return -1.0
	return maxf(at.y, 0.0)
