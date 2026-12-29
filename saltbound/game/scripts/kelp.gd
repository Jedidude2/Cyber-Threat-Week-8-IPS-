class_name Kelp
extends Node3D
## One kelp plant that can be cut for its leaves. The roots stay, and it grows back after some minutes.

const GROWS_FOR := 420.0 ## seconds
const GIVES := 3 ## how much seaweed one plant gives

var cut_down := false

var _left := 0.0 # until it has grown back

@onready var _grown: Node3D = $Grown
@onready var _stump: Node3D = $Stump
@onready var _use: CollisionShape3D = $Use/Shape


func _enter_tree() -> void:
	add_to_group(&"kelp")


func _ready() -> void:
	_show()
	set_process(false)


func prompt(_who: Player) -> String:
	return "" if cut_down else "Cut kelp"


func use(who: Player) -> void:
	cut(who)


## Cuts it and puts the leaves in this person's pockets. False if there is nothing left to cut.
func cut(who: Player) -> bool:
	if cut_down:
		return false
	cut_down = true
	_left = GROWS_FOR
	_show()
	set_process(true)
	if who:
		who.sounds.play("cut_plant", -10.0)
		who.controls.rumble(0.2, 0.3, 0.12)
		who.pockets.add_or_drop({&"seaweed": GIVES})
	return true


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		cut_down = false
		_show()
		set_process(false)


func _show() -> void:
	_grown.visible = not cut_down
	_stump.visible = cut_down
	_use.disabled = cut_down
