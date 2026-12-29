class_name Skipper
extends Node3D
## Somebody who lives on a boat: stands, walks a few steps, works, leans on the rail, waves, looks at you and talks.
##
## Made of stiff parts that turn about their joints, see workshop/build/traders.gd. Everything here is measured from the boat,
## so they go wherever it goes. trader.gd tells them what to do:
##   go_to(spot, facing, how)   wave(seconds)   talk(seconds)   watch(point)

const STEP := 1.15 ## metres a second
const NECK := 1.05 ## how far the head turns before the feet have to follow, in radians

@export var hip_height := 0.8

var how := &"stand" ## what they do where they stand: stand, lean or work
var waving := 0.0
var talking := 0.0
var walking := false

var _spot := Vector3.ZERO
var _facing := 0.0
var _then := &"stand"
var _watch := Vector3.INF # in the world
var _turn := 0.0 # of the whole body
var _look := Vector2.ZERO # head: sideways, up
var _clock := 0.0
var _blink := 2.0
var _lean := 0.0
var _busy := 0.0
var _up := 0.0 # how far up the waving arm is
var _stride := 0.0
var _swing := 0.0

@onready var _body: Node3D = $Body
@onready var _head: Node3D = $Body/Head
@onready var _eyes: Node3D = $Body/Head/Eyes
@onready var _mouth: Node3D = $Body/Head/Mouth
@onready var _arm_l: Node3D = $Body/ArmL
@onready var _arm_r: Node3D = $Body/ArmR
@onready var _fore_l: Node3D = $Body/ArmL/ForeL
@onready var _fore_r: Node3D = $Body/ArmR/ForeR
@onready var _leg_l: Node3D = $LegL
@onready var _leg_r: Node3D = $LegR


func _ready() -> void:
	_spot = position
	_clock = randf() * 20.0


func go_to(spot: Vector3, facing: float, doing := &"stand") -> void:
	if spot != _spot or doing != _then:
		_facing = facing
	_spot = spot
	_then = doing


## Straight there, for when nobody is looking.
func be_at(spot: Vector3, facing: float, doing := &"stand") -> void:
	go_to(spot, facing, doing)
	position = spot
	_facing = facing
	_turn = facing
	how = doing


func wave(seconds := 3.0) -> void:
	waving = maxf(waving, seconds)


func talk(seconds: float) -> void:
	talking = seconds


## Something to look at, or Vector3.INF for nothing special.
func watch(point: Vector3) -> void:
	_watch = point


func eyes_at() -> Vector3:
	return _eyes.global_position


func _process(delta: float) -> void:
	_clock += delta
	waving = maxf(waving - delta, 0.0)
	talking = maxf(talking - delta, 0.0)
	_walk(delta)
	_look_about(delta)
	_pose(delta)


func _walk(delta: float) -> void:
	var way := _spot - position
	way.y = 0.0
	walking = way.length() > 0.04
	if walking:
		how = &"stand"
		_turn = rotate_toward(_turn, atan2(-way.x, -way.z), delta * 6.0)
		position += way.limit_length(STEP * delta)
		_stride += delta * 5.4
	else:
		how = _then


func _look_about(delta: float) -> void:
	var aim := Vector2.ZERO
	if _watch != Vector3.INF:
		var boat := (get_parent() as Node3D).global_transform.affine_inverse()
		var to := boat * _watch - (position + Vector3(0, hip_height * 1.9, 0))
		var yaw := atan2(-to.x, -to.z)
		var off := angle_difference(_turn, yaw)
		if not walking and absf(off) > (0.75 if how == &"stand" else NECK):
			_facing = yaw
		aim = Vector2(clampf(off, -NECK, NECK), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.5, 0.45))
	else:
		aim = Vector2(sin(_clock * 0.37) * 0.4 + sin(_clock * 0.9) * 0.1, sin(_clock * 0.53) * 0.06)
	if how == &"work" and _watch == Vector3.INF:
		aim = Vector2(sin(_clock * 0.7) * 0.12, -0.42)
	if not walking:
		_turn = rotate_toward(_turn, _facing, delta * 2.6)
	_look = _look.lerp(aim, minf(delta * 5.0, 1.0))
	rotation.y = _turn


func _pose(delta: float) -> void:
	_swing = lerpf(_swing, 1.0 if walking else 0.0, minf(delta * 8.0, 1.0))
	_lean = lerpf(_lean, 1.0 if how == &"lean" and waving <= 0.0 else 0.0, minf(delta * 4.0, 1.0))
	_busy = lerpf(_busy, 1.0 if how == &"work" and waving <= 0.0 else 0.0, minf(delta * 4.0, 1.0))
	_up = lerpf(_up, 1.0 if waving > 0.0 else 0.0, minf(delta * 7.0, 1.0))
	var step := sin(_stride) * _swing
	var breath := sin(_clock * 1.7) * 0.5 + 0.5
	var shift := sin(_clock * 0.41) * (1.0 - _swing)
	_leg_l.rotation = Vector3(step * 0.55, 0.0, -0.045 - shift * 0.015)
	_leg_r.rotation = Vector3(-step * 0.55, 0.0, 0.045 - shift * 0.015)
	_body.position.y = hip_height + absf(cos(_stride)) * 0.022 * _swing - _lean * 0.02
	_body.rotation = Vector3(-0.33 * _lean - 0.16 * _busy - 0.04 * _swing, -step * 0.07, shift * 0.025)
	_body.scale = Vector3(1.0, 1.0 + breath * 0.007, 1.0 + breath * 0.012)
	_head.rotation = Vector3(_look.y + 0.28 * _lean + (sin(_clock * 9.0) * 0.03 if talking > 0.0 else 0.0), _look.x, -shift * 0.03 + _look.x * -0.05)

	# The left arm hangs, helps with the work, rests on the rail, or adds something to what they say.
	var hands := sin(_clock * 3.1)
	var says := (0.5 + 0.5 * sin(_clock * 2.3)) if talking > 0.0 else 0.0
	_arm_l.rotation = Vector3(-step * 0.5 + 0.95 * _lean + (0.62 + hands * 0.10) * _busy + 0.35 * says, 0.0, -0.10 - 0.16 * _lean)
	_fore_l.rotation = Vector3(0.16 + 0.75 * _lean + (1.05 - hands * 0.16) * _busy + 1.0 * says, 0.0, 0.0)
	var free := Vector3(step * 0.5 + 0.95 * _lean + (0.70 - hands * 0.14) * _busy, 0.0, 0.10 + 0.16 * _lean)
	_arm_r.rotation = free.lerp(Vector3(0.12, 0.0, 2.25), _up)
	_fore_r.rotation = Vector3(0.16 + 0.75 * _lean + (1.0 + hands * 0.2) * _busy, 0.0, 0.0).lerp(Vector3(0.1, 0.0, 0.42 + sin(_clock * 8.5) * 0.48), _up)

	_blink -= delta
	if _blink < 0.0:
		_blink = randf_range(1.8, 5.5)
	_eyes.scale.y = 0.12 if _blink < 0.11 else 1.0
	_mouth.scale.y = lerpf(_mouth.scale.y, 0.55 + absf(sin(_clock * 13.0) + 0.5 * sin(_clock * 21.0)) * 1.1 if talking > 0.0 else 0.30, minf(delta * 22.0, 1.0))
