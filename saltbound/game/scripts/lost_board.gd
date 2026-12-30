class_name LostBoard
extends Node3D
## A fin that goes round and round a small boat. It belongs to a surfboard that floats the wrong way up. Get hold of it, and somebody
## can breathe again.

signal caught(who: Player)

const ROUND := 7.5 ## metres from the boat
const PACE := 0.75 ## metres a second

var about: Node3D

var _turn := 0.0


func _ready() -> void:
	add_to_group(&"lost_boards")
	_turn = randf() * TAU


func prompt(_who: Player) -> String:
	return "Grab the fin"


func use(who: Player) -> void:
	Bits.splash(self, global_position, 0.4)
	WorldSounds.play_at(&"splash_small", global_position, -8.0)
	Feel.play(who, &"clunk", 0.7)
	who.pockets.add(&"plastic", 2)
	caught.emit(who)
	queue_free()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(about):
		return
	_turn += PACE / ROUND * delta
	var at := about.global_position + Vector3(cos(_turn), 0, sin(_turn)) * ROUND
	at.y = Sea.height_at(at.x, at.z) + 0.02 * sin(_turn * 40.0)
	global_transform = Transform3D(Basis(Vector3.UP, -_turn), at)
