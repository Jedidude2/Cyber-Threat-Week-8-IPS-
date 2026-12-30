extends Area3D
## One end of a wire in wires.gd.

@export var which := 0
@export var on_right := false

@onready var box: Wires = get_parent()


func usable(who: Player) -> bool:
	return box.usable_end(which, on_right, who)


func prompt(who: Player) -> String:
	return box.prompt_end(which, on_right, who)


func use(who: Player) -> void:
	box.use_end(which, on_right, who)
