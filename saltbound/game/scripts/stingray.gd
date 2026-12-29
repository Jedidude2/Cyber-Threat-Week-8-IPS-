class_name Stingray
extends Node3D
## A blue spotted stingray. It lies under a thin cover of sand with only its eyes out. Stand on it and its tail comes up over its back.
## Shuffle along crouched and it feels you coming, and swims off first. It hides again somewhere else.

signal stung(who: Player)
signal swam_off

enum State { HIDDEN, TAIL, SWIM, SETTLE }

const WIDE := 0.44 ## half as wide as it is
const FEELS := 1.9 ## how near a shuffle or a swimmer has to be before it goes

@export var shallow := 0.0 ## on the sandbar: it lies where the water is this deep, on the way in from where it was put

var state := State.HIDDEN
var kind := &"stingray"

var _at := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _roll := 0.0
var _speed := 0.0
var _turn := 0.0
var _goal := Vector3.ZERO
var _until := 0.0
var _placed := false
var _cover := 1.0
var _tail := 0.0
var _beat := randf() * 6.0
var _effort := 0.0
var _sting := 0.0
var _who: Player = null
var _up := Vector3.UP
var _over := 0.0
var _until_feel := 0.0

@onready var _body: MeshInstance3D = $Body


func _enter_tree() -> void:
	add_to_group(&"creatures")
	add_to_group(&"rays")
	add_to_group(&"reef_dangers")


func touched_by(from: Vector3, to: Vector3, radius: float) -> bool:
	var close := Geometry3D.get_closest_points_between_segments(from, to, global_position, global_position + Vector3.UP * 0.04)
	return close[0].distance_to(close[1]) < radius + 0.30


func hurt(who: Player) -> void:
	_sting = 1.0
	WorldSounds.play_at(&"stab_hit", global_position, -12.0)
	Wits.cloud(self, global_position, true, 0.4)
	who.struck.emit(self)
	_go(who.global_position)


func startle() -> void:
	_go(global_position + global_basis.z * -1.0)


func _ground(p: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p - Vector3.UP * 6.0, 1 | 2 | 16))


func _settle() -> void:
	_placed = true
	if shallow > 0.0:
		global_position = Dangers.up_the_beach(self, global_position, shallow)
	_at = global_position
	_yaw = global_rotation.y
	var hit := _ground(_at)
	if not hit.is_empty():
		_at = hit.position
		_up = hit.normal


## Off across the sand, away from this. It looks for a flat sandy place to hide again.
func _go(from: Vector3) -> void:
	if state == State.SWIM and _until > 6.0:
		return
	state = State.SWIM
	_until = 12.0
	var best := -1e6
	_goal = _at + (_at - from).normalized() * 12.0
	for i in 12:
		var a := randf() * TAU
		var p := _at + Vector3(cos(a), 0, sin(a)) * randf_range(8.0, 17.0)
		var hit := _ground(p + Vector3.UP * 2.0)
		if hit.is_empty() or (hit.normal as Vector3).y < 0.93 or (hit.position as Vector3).y > -0.9 or ((hit.collider as CollisionObject3D).collision_layer & 16) == 0:
			continue
		var score := (hit.position as Vector3).distance_to(from) - absf((hit.position as Vector3).y - _at.y) * 1.5
		if score > best:
			best = score
			_goal = hit.position
	Wits.cloud(self, global_position + Vector3.UP * 0.05, false, 0.4)
	WorldSounds.play_at(&"splash", global_position, -26.0, 0.6)
	swam_off.emit()


func _physics_process(delta: float) -> void:
	if not _placed:
		_settle()
	_until -= delta
	match state:
		State.HIDDEN: _lie_still(delta)
		State.TAIL: _whip(delta)
		State.SWIM: _fly(delta)
		State.SETTLE:
			_effort = move_toward(_effort, 0.35, delta)
			_cover = move_toward(_cover, 1.0, delta * 0.55)
			_speed = 0.0
			_tail = move_toward(_tail, 0.0, delta)
			if _cover >= 1.0:
				state = State.HIDDEN
	if state != State.SWIM:
		var ahead := Vector3(-sin(_yaw), 0, -cos(_yaw)).slide(_up).normalized()
		global_transform = Transform3D(Basis(ahead.cross(_up), _up, -ahead).orthonormalized(), _at + _up * 0.02)
	_beat = fmod(_beat + TAU * (0.35 + _effort * 0.55) * delta, TAU * 100.0)
	_sting = move_toward(_sting, 0.0, delta * 2.4)
	_body.set_instance_shader_parameter(&"motion", Vector4(_beat, _effort, clampf(_turn * 0.5, -1.0, 1.0), _tail))
	_body.set_instance_shader_parameter(&"dials", Vector4(_cover, 0.0, _sting, 0.4 if state == State.SETTLE else 0.0))


func _lie_still(delta: float) -> void:
	_effort = move_toward(_effort, 0.0, delta * 0.6)
	_tail = move_toward(_tail, 0.0, delta)
	for s: Node3D in get_tree().get_nodes_in_group(&"sharks"): # a hammerhead has found it
		if s is Hammerhead and s.visible and s.global_position.distance_to(_at) < 5.5:
			_go(s.global_position)
			return
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var off := p.global_position - _at
		var flat := Vector2(off.x, off.z).length()
		if flat < WIDE and off.y < 0.32 and off.y > -0.4 and p.needs.health > 0.0:
			state = State.TAIL
			_who = p
			_until = 0.28
			return
		if flat < FEELS and off.y < 1.6 and off.y > -1.0 and (p.crouching or (p.mode == Player.Mode.SWIM and off.y < 0.9)) and p.velocity.length() > 0.2:
			_go(p.global_position)
			return


## The tail comes up and over. That is quick, but not too quick to see.
func _whip(delta: float) -> void:
	_tail = move_toward(_tail, 1.0, delta * 5.0)
	_cover = move_toward(_cover, 0.35, delta * 2.0)
	if _until <= 0.0:
		var off := _who.global_position - _at if is_instance_valid(_who) else Vector3.ONE * 9.0
		if Vector2(off.x, off.z).length() < 0.95 and off.y < 0.9:
			stung.emit(_who)
			if _who.outfit.wears(&"boots"):
				var all := Dangers.of(self)
				Feel.play(_who, &"bump")
				if all:
					all.tell(_who, &"stingray_boots", "A stingray, under the sand. Your boots took the sting.")
			else:
				Dangers.sting(_who, kind)
		_go(_who.global_position if is_instance_valid(_who) else _at)


## It flies. The edges of the disc roll from front to back, and it leans into its turns.
func _fly(delta: float) -> void:
	_cover = move_toward(_cover, 0.0, delta * 2.6)
	_tail = move_toward(_tail, 0.0, delta * 1.6)
	var to := _goal - _at
	var far := Vector2(to.x, to.z).length()
	_speed = move_toward(_speed, 2.6 if far > 3.0 else maxf(far * 0.7, 0.5), delta * 3.0)
	_effort = lerpf(_effort, clampf(0.35 + _speed * 0.30, 0.3, 1.15), 1.0 - exp(-4.0 * delta))
	_turn = lerpf(_turn, clampf(wrapf(atan2(-to.x, -to.z) - _yaw, -PI, PI) * 1.8, -1.9, 1.9), 1.0 - exp(-4.0 * delta))
	_yaw = wrapf(_yaw + _turn * delta, -PI, PI)
	_roll = lerpf(_roll, clampf(_turn * 0.34, -0.6, 0.6), 1.0 - exp(-4.0 * delta))
	var ahead := Vector3(-sin(_yaw), 0, -cos(_yaw))
	_until_feel -= delta
	if _until_feel <= 0.0: # rises over what is in its way
		_until_feel = 0.1
		var hit := _ground(_at + ahead * (0.6 + _speed * 0.5))
		var here := _ground(_at)
		_over = -99.0
		if not hit.is_empty():
			_over = (hit.position as Vector3).y
		if not here.is_empty():
			_over = maxf(_over, (here.position as Vector3).y)
	var high := clampf(far * 0.16, 0.05, 0.62)
	var rise := clampf((_over + high - _at.y) * 2.6, -1.2, 2.2)
	var step := ahead * _speed * delta
	var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(_at + Vector3.UP * 0.1, _at + Vector3.UP * 0.1 + ahead * 0.62, 1 | 2 | 16))
	if not wall.is_empty():
		step *= 0.15
		rise = 1.6
	_at += step + Vector3.UP * rise * delta
	_at.y = minf(_at.y, -0.35)
	_pitch = lerpf(_pitch, clampf(rise * 0.35, -0.5, 0.6), 1.0 - exp(-4.0 * delta))
	global_transform = Transform3D(Basis.from_euler(Vector3(_pitch, _yaw, _roll)), _at)
	if far < 0.7 or _until < -10.0:
		var under := _ground(_at)
		if not under.is_empty():
			_at = under.position
			_up = under.normal
		state = State.SETTLE
