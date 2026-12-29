extends Control
## A bit of screen that somebody else draws. "by" is a parent with a function of the name "how" that takes this control.

@export var by: Node
@export var how := &""


func _draw() -> void:
	by.call(how, self)
