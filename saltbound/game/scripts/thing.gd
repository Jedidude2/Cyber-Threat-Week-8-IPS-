class_name Thing
extends Node3D
## Something that stands on a floor piece. Stills, lockers and bunks are all Things.
## Its back is against one edge of the piece. "turn" says which: 0 bow, 1 right, 2 stern, 3 left.
##
## What its recipe says under "goes" decides how much room it takes: "on" is the whole piece, "small" is one corner of it
## (and small things can stand on a table), and "flat" lies underneath everything else.

@export var kind := &""
@export var top := 0.0 ## how high its top is, if small things may stand on it. A table is the best example

var piece: FloorPiece
var turn := 0
var corner := 0 ## which corner of the piece a small thing stands in: 0 front left, 1 front right, 2 back right, 3 back left
var high := 0.0 ## how high above the deck it stands
var solids: Array[CollisionShape3D] = [] ## its solid shapes, which live directly under the ship


func _init() -> void:
	add_to_group(&"things")


## The nearest one of this kind that somebody can reach from where they stand, or null. "still", "workbench" and so on.
static func beside(who: Player, what: StringName, reach := 3.0) -> Thing:
	var best: Thing = null
	for t: Node in who.get_tree().get_nodes_in_group(&"things"):
		if t is Thing and t.kind == what and t.is_inside_tree() and not t.is_queued_for_deletion():
			var far: float = (t as Thing).global_position.distance_to(who.global_position)
			if far < reach:
				reach = far
				best = t as Thing
	return best


## Where something that goes on a piece has its middle, measured from the deck.
static func stands_at(goes: StringName, cell: Vector2i, at_corner := 0) -> Vector3:
	var middle := Deck.centre_of(cell)
	if goes != &"small":
		return middle
	return middle + Vector3(-1 if at_corner in [0, 3] else 1, 0, -1 if at_corner in [0, 1] else 1) * Deck.CELL / 4.0


## What to show someone who looks at it. Nothing means it can't be used.
func prompt(_who: Player) -> String:
	return ""


func use(_who: Player) -> void:
	pass


## What someone gets back when they take it apart, on top of what it cost.
func contents() -> Dictionary:
	return {}


func pack() -> Dictionary:
	return {}


func unpack(_d: Dictionary) -> void:
	pass
