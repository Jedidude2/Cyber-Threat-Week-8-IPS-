class_name DockCat
extends Node3D
## The cat that lives on the dock. It trots by, sits down where you don't want it to, knocks something over and is gone. From far
## off in the dark it sounds just like somebody who is trying to be quiet.

signal done

const TROTS := 1.7
const BOLTS := 5.5

var way: Array[Vector3] = []
var sits_at := 1 ## the point where it sits down for a while
var people: Array[Player] = []

var _next := 0
var _sit := 0.0
var _yaw := 0.0
var _clock := 0.0
var _fast := TROTS
var _scared := false
var _low := 0.0

@onready var _body := $Body as Node3D
@onready var _tail := get_node_or_null(^"Body/Tail") as Node3D
@onready var _legs: Array[Node] = _body.find_children("Leg*", "Node3D", false, false)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func go(points: Array[Vector3], sit := 1) -> void:
	way = points
	sits_at = sit
	_next = 1
	global_position = way[0]
	WorldSounds.play_at(&"cat", global_position, -14.0)


func _process(delta: float) -> void:
	_clock += delta
	var moving := false
	for who in people:
		if is_instance_valid(who) and not _scared and who.global_position.distance_to(global_position) < 2.2 and Vector2(who.velocity.x, who.velocity.z).length() > 1.2:
			_scared = true
			_sit = 0.0
			_fast = BOLTS
			WorldSounds.play_at(&"cat", global_position, -5.0, 1.25)
	if _sit > 0.0:
		_sit -= delta
		if _sit <= 0.0 and not _scared: # and down goes a tin
			WorldSounds.play_at(&"knock", global_position, -5.0, 1.5)
			WorldSounds.play_at(&"cat", global_position, -12.0)
	elif _next < way.size():
		moving = true
		var to := way[_next] - global_position
		var step := _fast * delta
		_yaw = lerp_angle(_yaw, atan2(-to.x, -to.z), 1.0 - exp(-9.0 * delta))
		if to.length() <= step:
			global_position = way[_next]
			if _next == sits_at and not _scared:
				_sit = 5.0
			_next += 1
		else:
			global_position += to.normalized() * step
	else:
		done.emit()
		queue_free()
		return
	_low = lerpf(_low, 0.0 if moving else 1.0, 1.0 - exp(-6.0 * delta))
	rotation = Vector3(0.0, _yaw, 0.0)
	_body.position.y = 0.012 * absf(sin(_clock * 11.0)) if moving else 0.0
	_body.rotation.x = 0.30 * _low
	for i in _legs.size():
		(_legs[i] as Node3D).rotation.x = 0.55 * sin(_clock * (11.0 if _fast < 3.0 else 20.0) + PI * (i % 2) + (PI if i > 1 else 0.0)) * (1.0 - _low) if moving else 0.0
	if _tail:
		_tail.rotation = Vector3(0.35 + 0.15 * sin(_clock * 1.7), 0.35 * sin(_clock * 2.3), 0.0)
