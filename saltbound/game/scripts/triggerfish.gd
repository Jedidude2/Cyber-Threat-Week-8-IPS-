class_name Triggerfish
extends Node3D
## A titan triggerfish and its nest in the sand. The water above the nest is its own, in a cone that gets wider all the way up.
##
## Swim in and it puts up its back spine and turns on its side, which is the warning. Then it charges and bites, again and again,
## until you are out. Going up keeps you in the cone, so get out sideways. This node is the nest.

signal warned(who: Player)
signal bit(who: Player)
signal calmed

enum State { HOME, WARN, CHARGE, BACK }

var state := State.HOME
var prey: Player = null
var kind := &"triggerfish"

var _at := Vector3(0, 0.7, 0) # from the nest
var _speed := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _roll := 0.0
var _until := 0.0
var _clock := randf() * 30.0
var _beat := 0.0
var _effort := 0.3
var _spine_up := 0.0
var _gape := 0.0
var _sting := 0.0
var _bend := 0.0
var _scared := 0.0
var _until_nibble := 3.0

@onready var _fish: Node3D = $Fish
@onready var _body: MeshInstance3D = $Fish/Body
@onready var _spine: Node3D = $Fish/Spine


func _enter_tree() -> void:
	add_to_group(&"creatures")
	add_to_group(&"reef_dangers")


## Is this place inside the cone? "more" makes it wider, for when it is cross already.
func in_cone(p: Vector3, more := 0.0) -> bool:
	var d := Dangers.KINDS[kind]
	var off := p - global_position
	if off.y < -1.0 or off.y > float(d.high) + more:
		return false
	return Vector2(off.x, off.z).length() < 1.5 + more + maxf(off.y, 0.0) * tan(deg_to_rad(float(d.cone)))


func touched_by(from: Vector3, to: Vector3, radius: float) -> bool:
	var close := Geometry3D.get_closest_points_between_segments(from, to, _fish.global_transform * Vector3(0, 0, -0.24), _fish.global_transform * Vector3(0, 0, 0.2))
	return close[0].distance_to(close[1]) < radius + 0.12


func hurt(who: Player) -> void:
	_sting = 1.0
	WorldSounds.play_at(&"stab_hit", _fish.global_position, -12.0)
	Wits.cloud(self, _fish.global_position, true, 0.4)
	who.struck.emit(self)
	_scared = 20.0
	_give_up()


func startle() -> void:
	_scared = 4.0
	_give_up()


func pushed(_who: Player) -> void:
	startle()


func _give_up() -> void:
	var all := Dangers.of(self)
	if all and prey:
		all.let_go(self, prey, false)
	prey = null
	state = State.HOME
	calmed.emit()


func _chest(p: Player) -> Vector3:
	return p.camera.global_position - Vector3.UP * 0.4


func _physics_process(delta: float) -> void:
	_clock += delta
	_until -= delta
	_scared = maxf(_scared - delta, 0.0)
	var d := Dangers.KINDS[kind]
	var all := Dangers.of(self)
	if prey and (not is_instance_valid(prey) or prey.needs.health <= 0.0 or not in_cone(_chest(prey), 0.8)):
		_give_up()
	var goal := Vector3(0.7 * sin(_clock * 0.5), 0.75 + 0.2 * sin(_clock * 0.8), 0.7 * cos(_clock * 0.37))
	var fast := 0.7
	var face := Vector3.ZERO
	var spine := 0.0
	var side := 0.0
	var open := 0.0
	var tail_up := 0.0
	match state:
		State.HOME:
			if _scared > 0.0:
				goal = Vector3(0, 0.45, 0)
				fast = 3.0
			else:
				_until_nibble -= delta
				if _until_nibble < 0.0: # head down, it blows on its eggs
					tail_up = 0.9
					goal = Vector3(0, 0.55, 0)
					if _until_nibble < -3.0:
						_until_nibble = randf_range(4.0, 9.0)
				for p: Player in get_tree().get_nodes_in_group(&"players"):
					if p.needs.health > 0.0 and p.mode == Player.Mode.SWIM and in_cone(_chest(p)):
						prey = p
						state = State.WARN
						_until = d.warns
						warned.emit(p)
						if all:
							all.tell(p, kind)
						WorldSounds.play_at(&"growl_low", _fish.global_position, -10.0, 2.2)
						break
		State.WARN:
			var to := to_local(_chest(prey))
			goal = to.lerp(Vector3(0, 0.8, 0), 0.5)
			if goal.distance_to(to) < 1.7:
				goal = to + (goal - to).normalized() * 1.7
			fast = 2.2
			face = to - _at
			spine = 1.0
			side = 1.0
			tail_up = 0.35
			if _until <= 0.0 and (all == null or all.claim(self, prey, 5.0)):
				state = State.CHARGE
				_until = 2.6
		State.CHARGE:
			var to := to_local(_chest(prey) - Vector3.UP * 0.25)
			goal = to
			face = to - _at
			fast = d.fast
			spine = 0.4
			var gap := _at.distance_to(to)
			open = 1.0 - smoothstep(0.5, 1.4, gap)
			if gap < 0.55:
				_bite(d)
			elif _until <= 0.0:
				state = State.BACK
				_until = 1.0
		State.BACK:
			var to := to_local(_chest(prey))
			goal = to + (Vector3(0, 0.8, 0) - to).normalized() * 2.2
			fast = 2.8
			face = to - _at if _until < 1.2 else Vector3.ZERO
			spine = 1.0
			side = 0.7
			if _until <= 0.0:
				if all == null or all.claim(self, prey, 5.0):
					state = State.CHARGE
					_until = 2.6
	_move(goal, fast, face, delta)
	_spine_up = move_toward(_spine_up, spine, delta * (6.0 if spine > _spine_up else 2.0))
	_roll = lerpf(_roll, side * 1.05 * (1.0 if sin(_clock * 0.9) > 0.0 else -1.0), 1.0 - exp(-4.0 * delta))
	_gape = lerpf(_gape, open, 1.0 - exp(-14.0 * delta))
	_sting = move_toward(_sting, 0.0, delta * 2.4)
	_fish.transform = Transform3D(Basis.from_euler(Vector3(_pitch - tail_up * 0.8, _yaw, _roll)), _at)
	_spine.rotation.x = lerpf(1.45, 0.0, _spine_up)
	_beat = fmod(_beat + TAU * (0.8 + _effort * 2.6) * delta, TAU * 100.0)
	_body.set_instance_shader_parameter(&"motion", Vector4(_beat, _effort, _bend, 0.0))
	_body.set_instance_shader_parameter(&"dials", Vector4(_gape, 1.0, 0.0, _sting))


func _bite(d: Dictionary) -> void:
	var who := prey
	var way := (global_basis * (_speed.normalized() if _speed.length() > 0.1 else Vector3.FORWARD))
	var at := _fish.global_transform * Vector3(0, 0, -0.32)
	var wits := Wits.of(who)
	if wits:
		wits.bitten(_fish, d.harm, way, at, 0.4)
	else:
		who.needs.harm(d.harm, &"bite")
	bit.emit(who)
	state = State.BACK
	_until = d.gap


func _move(goal: Vector3, fast: float, face: Vector3, delta: float) -> void:
	var want := goal - _at
	var pace := minf(want.length() * 2.6, fast)
	_speed = _speed.lerp(want.normalized() * pace, 1.0 - exp(-(7.0 if fast > 3.0 else 3.5) * delta))
	var step := _speed * delta
	var from := to_global(_at)
	var ahead := global_basis * step
	if ahead.length() > 0.0001:
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + ahead + ahead.normalized() * 0.28, 1 | 2 | 16))
		if not hit.is_empty(): # along it, not through it
			var out: Vector3 = global_basis.inverse() * (hit.normal as Vector3)
			step = step - out * minf(step.dot(out), 0.0) + out * 0.004
			_speed = _speed - out * minf(_speed.dot(out), 0.0)
	_at += step
	_at.y = maxf(_at.y, 0.28)
	var look := face if face != Vector3.ZERO else _speed
	if look.length() > 0.12:
		var to := atan2(-look.x, -look.z)
		var turn := wrapf(to - _yaw, -PI, PI)
		_yaw = wrapf(_yaw + turn * (1.0 - exp(-7.0 * delta)), -PI, PI)
		_bend = lerpf(_bend, clampf(turn * 0.8, -1.0, 1.0), 1.0 - exp(-8.0 * delta))
		_pitch = lerpf(_pitch, clampf(atan2(look.y, Vector2(look.x, look.z).length()), -1.0, 1.0), 1.0 - exp(-6.0 * delta))
	_effort = lerpf(_effort, clampf(0.3 + _speed.length() * 0.32, 0.3, 1.5), 1.0 - exp(-6.0 * delta))
