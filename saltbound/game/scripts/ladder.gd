class_name Ladder
extends Node3D
## A ladder leaning on the edge of a floor above. Walk into it and keep walking, and you go up. Step back and you go down.

const HALF_WIDE := 0.42
const REACH := 0.62 ## how far in front of it you can still hold on
const PACE := 2.1 ## metres a second


func start(_frame: Frame, _part: Frame.Part) -> void:
	add_to_group(&"ladders")


func stop() -> void:
	pass


## How far up it someone with their feet here is, or -1 if they can't hold on to it from there.
func climb_height(feet: Vector3) -> float:
	var at := to_local(feet)
	var out := at.z + Deck.CELL * 0.5 # from the ladder to you
	if absf(at.x) > HALF_WIDE or out < 0.0 or out > REACH or at.y < -0.3 or at.y > Deck.STOREY - 0.02:
		return -1.0
	return maxf(at.y, 0.0)


## The way you face when you climb it.
func ahead() -> Vector3:
	return -global_basis.z


## The nearest ladder someone at this spot can hold on to, or null.
static func at(who: Player) -> Ladder:
	for l: Ladder in who.get_tree().get_nodes_in_group(&"ladders"):
		if l.climb_height(who.global_position) >= 0.0:
			return l
	return null
