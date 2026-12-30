class_name Landing
extends StaticBody3D
## A little stand on stilts beside one of the places at sea. Parcels go here, and whoever they are for comes out to get them.
## Its deck is at DECK metres, low enough to step up to from a raft.

const DECK := 0.62
const HALF := 1.5 ## metres from the middle to the edge
const CLEAR := 13.0 ## how far it stands from the edge of the place it belongs to

var open := true ## what is put down here is taken in. Not at the wrong hour, for example

@onready var lamp: OmniLight3D = $Lamp


## Deep water beside this place, on the side that faces the town, or a bit round from there. x and z.
static func out_from(place: StringName, turn := 0.0) -> Vector2:
	var it: Dictionary = Places.ALL.get(place, Places.ALL[&"rocks"])
	var to_town: Vector2 = Places.ALL[&"town"].at - it.at
	if to_town.length() < 1.0:
		to_town = -it.at
	return it.at + to_town.normalized().rotated(turn) * (float(it.wide) + CLEAR)


## Where to put one there. Its steps look out to sea.
static func beside(place: StringName, turn := 0.0) -> Transform3D:
	var here := out_from(place, turn)
	var out := (here - (Places.ALL.get(place, Places.ALL[&"rocks"]).at as Vector2)).normalized()
	return Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.y)), Vector3(here.x, 0.0, here.y))


func lies_here(thing: Carried) -> bool:
	if not is_instance_valid(thing) or thing.state != Carried.State.LOOSE:
		return false
	var p := to_local(thing.global_position)
	return absf(p.x) < HALF + 0.2 and absf(p.z) < HALF + 0.2 and p.y > DECK - 0.15 and p.y < DECK + 1.4 and thing.linear_velocity.length() < 0.25


func _process(_delta: float) -> void:
	if lamp.visible != Weather.is_night():
		lamp.visible = Weather.is_night()
		JobBoard.light_up($Lantern, lamp.visible)
