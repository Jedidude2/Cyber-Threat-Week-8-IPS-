class_name UseSpot
extends Area3D
## Somewhere to look at and press the button. Passes it on to whatever it is part of.

@export var of: Node


func prompt(who: Player) -> String:
	return of.call(&"prompt", who)


func use(who: Player) -> void:
	of.call(&"use", who)
