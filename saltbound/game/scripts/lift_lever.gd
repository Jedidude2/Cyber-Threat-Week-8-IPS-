class_name LiftLever
extends StaticBody3D
## A lever in the goods lift of Container Town, or a bell on a post that calls it.

const NAMES: Array[String] = ["the market", "the deck", "the bridge"]

@export var lift: TownLift
@export var way := 0 ## 1 goes up and -1 goes down. 0 calls the lift to the stop below
@export var calls_to := 0


func _goes_to() -> int:
	return calls_to if way == 0 else lift.stop + way


func usable(_who: Player) -> bool:
	return not lift.is_moving() and (lift.stop != calls_to if way == 0 else _goes_to() >= 0 and _goes_to() < lift.stops.size())


func prompt(_who: Player) -> String:
	if way == 0:
		return "Call the lift"
	var to := _goes_to()
	if not lift.can_go_to(to):
		return "Up to the bridge. Not for strangers"
	return "%s to %s" % ["Up" if way > 0 else "Down", NAMES[to]]


func use(who: Player) -> void:
	if not lift.can_go_to(_goes_to()):
		who.say("The harbour boss only sees people the town knows. Do a job or two first", 4.0)
		WorldSounds.play_at(&"cant", global_position, -10.0)
		return
	WorldSounds.play_at(&"switch", global_position, -8.0)
	Feel.play(who, &"clunk", 0.6)
	lift.go_to(_goes_to())
