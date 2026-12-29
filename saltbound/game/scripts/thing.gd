class_name Thing
extends Node3D
## Something that stands on a floor piece. Stills, lockers and bunks are all Things.
## Its back is against one edge of the piece. "turn" says which: 0 bow, 1 right, 2 stern, 3 left.

@export var kind := &""

var piece: FloorPiece
var turn := 0
var solids: Array[CollisionShape3D] = [] ## its solid shapes, which live directly under the ship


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
