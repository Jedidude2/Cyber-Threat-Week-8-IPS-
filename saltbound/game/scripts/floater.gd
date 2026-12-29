class_name Floater
extends Node3D
## Bobs on the waves. For barrels, crates, buoys and anything else adrift.

@export var sits_at := 0.0 ## height of its middle above the water
@export var follow := 5.0 ## how quickly it follows the water
@export var tip := 0.8 ## how much it leans with the waves
@export var drift := 0.25 ## how far it wanders, in metres
@export var spin := 0.05 ## how fast it turns, in radians a second

var _home: Vector3
var _yaw := 0.0
var _height := 0.0
var _want_height := 0.0
var _up := Vector3.UP
var _want_up := Vector3.UP
var _tick := 0
var _seed := 0.0
var _base: Basis


func _ready() -> void:
	_home = global_position
	_base = global_basis
	_seed = _home.x * 1.7 + _home.z * 0.9
	_tick = randi() % 48 # so that they don't all ask in the same step
	_height = Sea.height_at(_home.x, _home.z) + sits_at
	_want_height = _height


func _physics_process(delta: float) -> void:
	var t := Sea.time * 0.3 + _seed
	var x := _home.x + sin(t) * drift
	var z := _home.z + cos(t * 0.83) * drift
	var ease_in := 1.0 - exp(-follow * delta)
	_tick += 1
	if _tick % 4 == 0: # asking for the height of the sea is dear, and nobody can see the steps
		_want_height = Sea.height_at(x, z) + sits_at
	if _tick % 12 == 1:
		_want_up = Sea.normal_at(x, z)
	_height = lerpf(_height, _want_height, ease_in)
	_up = _up.lerp(_want_up, ease_in).normalized()
	_yaw += spin * delta
	var level := Quaternion(Vector3.UP, Vector3.UP.slerp(_up, tip))
	global_transform = Transform3D(Basis(level) * Basis(Vector3.UP, _yaw) * _base, Vector3(x, _height, z))
