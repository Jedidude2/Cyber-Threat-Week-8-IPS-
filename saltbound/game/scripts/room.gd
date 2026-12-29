class_name Room
extends RefCounted
## A copy of the room somebody has, in their pockets and in the lockers they can reach, for asking whether things would
## fit before they are handed over. What you put in takes up its room, so a whole haul can be asked one after the other.

var boxes: Array[Piles] = []


## Puts as many as fit in the copy, and says how many that was.
func put(kind: StringName, amount: int) -> int:
	var left := amount
	for b in boxes:
		left -= b.put(kind, left)
	return amount - left


func take(kind: StringName, amount: int) -> int:
	var left := amount
	for b in boxes:
		left -= b.take(kind, left)
	return amount - left


## Puts all of this in the copy, and gives back what doesn't fit.
func put_all(some: Dictionary) -> Dictionary:
	var over := {}
	for kind: StringName in Catalogue.GOODS:
		var n := int(some.get(kind, 0))
		var left := n - put(kind, n)
		if left > 0:
			over[kind] = left
	return over
