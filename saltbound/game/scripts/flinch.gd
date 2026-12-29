class_name Flinch
extends Node
## What your view does when your body does something: the pull of an axe in wood, bending down to pick something up, being
## knocked flat. Get it with  Flinch.of(who)  and it is safe to ask even if there isn't one.
##
## It moves the camera after the player has placed it and before the hands follow it, so none of it is ever added twice.

const FLAT_FOR := 0.75 ## seconds on your back
const DOWN_IN := 0.24
const UP_IN := 0.85

var _turn := Vector3.ZERO ## how far your head has been thrown, in radians, on a spring
var _speed := Vector3.ZERO
var _lunge := 0.0 ## metres forward, on a spring as well
var _lunge_speed := 0.0
var _bent := 1.0 ## 0 to 1, how far through bending down. 1 is upright again
var _bend_time := 0.5
var _bend_to := Vector3.ZERO
var _flat := -1.0 ## seconds since you were knocked over
var _side := 1.0
var _asleep := false

@onready var player: Player = get_parent()


static func of(who: Player) -> Flinch:
	return who.get_node_or_null(^"Flinch") as Flinch


func _ready() -> void:
	process_priority = 5


## Throws your head: x up, y to the left, z over to the left, in radians a second.
func kick(turn: Vector3, forward := 0.0) -> void:
	_speed += turn
	_lunge_speed += forward


## Bends down towards something and comes up again.
func bend(towards: Vector3, seconds := 0.5) -> void:
	_bent = 0.0
	_bend_time = seconds
	_bend_to = towards


func is_flat() -> bool:
	return _flat >= 0.0 and _flat < DOWN_IN + FLAT_FOR


## Knocks you off your feet, away from whatever hit you.
func knock(push: Vector3) -> void:
	if _flat >= 0.0:
		return
	_flat = 0.0
	_side = 1.0 if push.dot(player.camera.global_basis.x) > 0.0 else -1.0
	player.velocity += Vector3(push.x, 1.5, push.z)
	player.hands.drop_everything()
	player.put_down()
	_asleep = not player.controls.asleep
	player.controls.asleep = true
	player.shake(1.0)
	player.controls.rumble(1.0, 1.0, 0.5)


func _process(delta: float) -> void:
	var left := minf(delta, 0.25)
	while left > 0.0: # a spring worked out in big steps flies apart
		var d := minf(left, 1.0 / 120.0)
		_speed += (-_turn * 260.0 - _speed * 22.0) * d
		_turn += _speed * d
		_lunge_speed += (-_lunge * 190.0 - _lunge_speed * 20.0) * d
		_lunge += _lunge_speed * d
		left -= d
	var cam := player.camera
	var at := cam.global_transform
	at.basis = at.basis * Basis.from_euler(_turn)
	at.origin -= at.basis.z * _lunge
	if _bent < 1.0:
		_bent = minf(_bent + delta / _bend_time, 1.0)
		var k := sin(_bent * PI)
		k = k * k * (3.0 - 2.0 * k)
		var low := clampf((at.origin.y - _bend_to.y - 0.55) * 0.42, 0.0, 0.62)
		at.origin += Vector3.DOWN * low * k + (Vector3(_bend_to.x - at.origin.x, 0.0, _bend_to.z - at.origin.z)).limit_length(1.0) * 0.16 * k
		at.basis = at.basis * Basis.from_euler(Vector3(-0.12 * k, 0.0, 0.035 * k))
	if _flat >= 0.0:
		_flat += delta
		var k := smoothstep(0.0, DOWN_IN, _flat) * (1.0 - smoothstep(DOWN_IN + FLAT_FOR, DOWN_IN + FLAT_FOR + UP_IN, _flat))
		var feet := player.global_position.y
		at.origin.y = lerpf(at.origin.y, minf(feet + 0.34, at.origin.y), k)
		at.basis = at.basis * Basis.from_euler(Vector3(0.45 * k, 0.0, -1.15 * _side * k))
		if _asleep and _flat > DOWN_IN + FLAT_FOR + UP_IN * 0.45:
			_asleep = false
			if player.needs.health > 0.0: # or they have passed out, and wake up by themselves
				player.controls.asleep = false
		if _flat > DOWN_IN + FLAT_FOR + UP_IN:
			_flat = -1.0
	cam.global_transform = at.orthonormalized()
