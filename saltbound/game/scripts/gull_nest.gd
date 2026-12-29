class_name GullNest
extends Area3D
## A gull's nest with eggs that you can take. The gulls will not like it.

const EGGS := 2
const NEW_EGGS := Vector2(420.0, 700.0) ## seconds until there are eggs again
const TOO_CLOSE := 1.9 ## metres. Stay this near for a moment and they come for you anyway

@export var eggs: Node3D

var _empty_for := 0.0
var _until_look := 1.0
var _patience := 2.5


func prompt(_who: Player) -> String:
	return "Take the eggs"


func usable(who: Player) -> bool:
	return eggs.visible and who.carrying == null


func use(who: Player) -> void:
	if who.pockets.add(&"egg", EGGS) == EGGS:
		return
	eggs.hide()
	_empty_for = randf_range(NEW_EGGS.x, NEW_EGGS.y)
	who.sounds.play("pop", -17.0)
	who.controls.rumble(0.15, 0.0, 0.05)
	var birds := Birds.of(self)
	if birds:
		birds.mob(who, 16.0)


func _process(delta: float) -> void:
	if not eggs.visible:
		_empty_for -= delta
		if _empty_for <= 0.0:
			eggs.show()
	_until_look -= delta
	if _until_look > 0.0:
		return
	_until_look = 0.5
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if eggs.visible and who.global_position.distance_to(global_position) < TOO_CLOSE:
			_patience -= 0.5 if not who.crouching else 0.2
			if _patience <= 0.0:
				_patience = 9.0
				var birds := Birds.of(self)
				if birds:
					birds.mob(who, 5.0)
			return
	_patience = minf(_patience + 0.25, 2.5)
