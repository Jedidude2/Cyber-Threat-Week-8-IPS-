class_name PartSpot
extends UseSpot
## A use spot on something that has more than one: it says which part of the thing you are looking at.

@export var part := &""


func prompt(who: Player) -> String:
	return of.call(&"prompt_for", part, who)


func use(who: Player) -> void:
	of.call(&"use_part", part, who)
