class_name SignBoard
extends Thing
## A painted sign. Use it and there is something else on it: a fish, an arrow, the sun or an anchor.

const LOOKS: Array[StringName] = [&"Fish", &"Arrow", &"Sun", &"Anchor"]

var look := 0


func _ready() -> void:
	_show()


func prompt(_who: Player) -> String:
	return "Paint something else on it"


func use(_who: Player) -> void:
	look = (look + 1) % LOOKS.size()
	_show()
	WorldSounds.play_at(&"thatch", global_position + Vector3.UP * 1.1, -14.0, 1.25)


func pack() -> Dictionary:
	return {"look": look}


func unpack(d: Dictionary) -> void:
	look = int(Saves.number(d, "look", 0, 0, LOOKS.size() - 1))
	_show()


func _show() -> void:
	for i in LOOKS.size():
		(get_node(NodePath(LOOKS[i])) as Node3D).visible = i == look
