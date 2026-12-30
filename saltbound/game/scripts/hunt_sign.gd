class_name HuntSign
extends Node3D
## Something a named animal has left behind: a chewed board, a bitten buoy, a dent in the sand. Look closer and it tells you a
## bit about the animal. job_hunt.gd puts them round the place where it lives.

const ROUND := 1.9 ## metres, half of the circle that something alive goes round in

@export var title := "board" ## what it is called when you look at it
@export var floats := true
@export var draft := 0.05 ## metres that it sits in the water
@export var swims := 0.0 ## metres a second, for one that is alive
@export var turns := 0.10 ## how fast it swings about

var job: Job = null
var number := 0
var read := false

var _at := Vector3.ZERO
var _clock := 0.0
var _yaw := 0.0
var _shy := 0.0


func _ready() -> void:
	add_to_group(&"hunt_signs")
	_at = global_position
	_yaw = rotation.y
	_clock = randf() * 20.0


## Puts it here. On the bottom if it doesn't float.
func put(at: Vector3) -> void:
	_at = at
	if not floats:
		var all := Dangers.of(self)
		_at.y = (all.ground_at(at) if all else -11.0) + draft
	global_position = _at
	reset_physics_interpolation()


func prompt(_who: Player) -> String:
	return "Look closer at the %s" % title


func use(who: Player) -> void:
	if job:
		job.call(&"look_at_sign", self, who)


func _physics_process(delta: float) -> void:
	if not floats:
		return
	_clock += delta
	if swims > 0.0: # round and round its place, and deeper and faster when somebody comes rushing up
		_shy = maxf(_shy - delta * 0.4, 0.0)
		for p: Player in get_tree().get_nodes_in_group(&"players"):
			if p.global_position.distance_to(global_position) < 2.2 and p.velocity.length() > 3.4:
				_shy = 1.0
		_yaw = wrapf(_yaw + delta * swims * (1.0 + 1.6 * _shy) / ROUND, -PI, PI)
		var here := _at + Vector3(cos(_yaw), 0.0, -sin(_yaw)) * ROUND
		var deep := 0.35 + 0.25 * sin(_clock * 0.23) + 0.9 * _shy
		global_transform = Transform3D(Basis.from_euler(Vector3(0.06 * sin(_clock * 0.9), _yaw, 0.12)), Vector3(here.x, Sea.height_at(here.x, here.z) - deep, here.z))
		return
	_yaw += turns * 0.3 * sin(_clock * 0.21) * delta
	var up := Sea.normal_at(_at.x, _at.z)
	var facing := Basis(Vector3.UP, _yaw)
	var x := facing.x.slide(up).normalized()
	global_transform = Transform3D(Basis(x, up, x.cross(up)), Vector3(_at.x, Sea.height_at(_at.x, _at.z) - draft, _at.z))
