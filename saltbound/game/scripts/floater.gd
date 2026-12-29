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
var _up := Vector3.UP
var _seed := 0.0
var _base: Basis


func _ready() -> void:
	_home = global_position
	_base = global_basis
	_seed = _home.x * 1.7 + _home.z * 0.9
	_height = Sea.height_at(_home.x, _home.z) + sits_at


func _physics_process(delta: float) -> void:
	var t := Sea.time * 0.3 + _seed
	var x := _home.x + sin(t) * drift
	var z := _home.z + cos(t * 0.83) * drift
	var ease_in := 1.0 - exp(-follow * delta)
	_height = lerpf(_height, Sea.height_at(x, z) + sits_at, ease_in)
	_up = _up.lerp(Sea.normal_at(x, z), ease_in).normalized()
	_yaw += spin * delta
	var level := Quaternion(Vector3.UP, Vector3.UP.slerp(_up, tip))
	global_transform = Transform3D(Basis(level) * Basis(Vector3.UP, _yaw) * _base, Vector3(x, _height, z))
