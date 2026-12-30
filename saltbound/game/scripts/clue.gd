class_name Clue
extends Node3D
## What is there instead of what you were told, and tells you better. The twist "wrong" puts one of these out: a sign on a post, a
## bottle in the water, or a gull on a buoy, see guide_gull.gd. Look at it and press the button.

@export var kind := &"sign"

var twist: Twist = null
var to := Vector3.ZERO

var _read := false


func point_to(where: Vector3) -> void:
	to = where
	var arrow := get_node_or_null(^"Turns") as Node3D
	if arrow: # its arrow points to its own right
		arrow.global_rotation = Vector3(0, atan2(-(to.z - global_position.z), to.x - global_position.x), 0)


func mark(told: Vector3) -> Vector3:
	return told


func words() -> String:
	return "Only an old sign. Have a look at it" if kind == &"sign" else "Only a bottle, going up and down. Have a look at it"


func spent() -> void:
	_read = true


func prompt(_who: Player) -> String:
	if _read:
		return "Read it again"
	return "Read the sign" if kind == &"sign" else "Pull the cork out"


func use(who: Player) -> void:
	_read = true
	var place := String(twist.call(&"really"))
	var note := twist.job.offer
	var said := String(Places.ALL.get(StringName(str(note.get("told", ""))), {"name": "The old place"}).name)
	if kind == &"sign":
		PaperCard.show_to(who, {"strike": said, "title": "It moved", "says": "You want %s. Go where the arrow goes. Sorry about the note, we ran out of paint." % place, "hand": &"tug"})
		who.sounds.play("chop_board", -20.0)
	else:
		PaperCard.show_to(who, {"title": "To whoever reads this", "says": "If somebody sent you here, they held the chart upside down again. I do it myself. It's at %s. There was a drink in this bottle. It was lovely." % place, "hand": &"pip"})
		who.sounds.play("pop", -14.0)
	twist.call(&"_learn", who)
