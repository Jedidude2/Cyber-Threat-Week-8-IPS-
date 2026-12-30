class_name Predator
extends Node3D
## A shark that comes for people. Tiger shark, bull shark and hammerhead each add their own mind to this: see tiger_shark.gd,
## bull_shark.gd and hammerhead.gd. All their numbers are in dangers.gd, and dangers.gd says when one may come.
##
## It swims along its own nose and feels its way with rays, so it goes round the raft, the land, the wreck and the reef and
## never through them. An attack is a strike that speeds up over the last metres, a bite that holds on for a moment, and a way out.

signal arrived(who: Player)
signal warned(who: Player) ## the last sign before it means it
signal bit(who: Player)
signal gave_up ## somebody found the right answer to it
signal gone

enum State { AWAY, CIRCLE, WARN, STRIKE, HOLD, LEAVE, FEED }

const HARD := 1 | 2 | 16 ## the world, ships and the ground

@export var kind := &"tiger_shark"
@export var mouth := Vector3(0, -0.1, -1.4) ## the middle of its bite, from the middle of its body
@export var nose_at := -1.67
@export var tail_at := 1.7
@export var thick := 0.33

var state := State.AWAY
var prey: Player = null
var bold := 0.0 ## 0 is only looking, 1 is coming for you
var hits := 0
var numbers: Dictionary = {}

var _at := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _speed := 0.0
var _turn := 0.0
var _until := 0.0
var _here := 0.0 # seconds in this visit
var _dry := 0.0 # seconds since anybody was in the water
var _way := 1.0
var _going := false # for good
var _fear := Vector3.ZERO
var _bait: Node3D = null
var _dodge := Vector3.ZERO # the way round what is in front of it
var _until_feel := 0.0
var _seabed := -11.0
var _smelled := Vector3.INF
var _until_growl := 0.0
var _feel := PhysicsShapeQueryParameters3D.new()
var _said_hello := false
var _round_it := 0.0 # seconds that it has swum rings round a bait
var _past := 0.0 # seconds that it still goes straight on, to come at it again

var _beat := 0.0
var _gape := 0.0
var _want_gape := 0.0
var _hunch := 0.0
var _want_hunch := 0.0
var _sweep := 0.0
var _want_sweep := 0.0
var _bend := 0.0
var _sting := 0.0
var _shake := 0.0

@onready var _body: MeshInstance3D = $Body
@onready var _skin := _body.material_override as ShaderMaterial


func _enter_tree() -> void:
	add_to_group(&"creatures")
	add_to_group(&"sharks")
	add_to_group(&"hunters")


func _ready() -> void:
	numbers = Dangers.KINDS[kind]
	process_physics_priority = 20
	hide()


func is_away() -> bool:
	return state == State.AWAY


# ---------------------------------------------------------------- what others can do to it

func touched_by(from: Vector3, to: Vector3, radius: float) -> bool:
	if state == State.AWAY:
		return false
	var here := global_transform
	var close := Geometry3D.get_closest_points_between_segments(from, to, here * Vector3(0, 0, nose_at), here * Vector3(0, 0, tail_at * 0.8))
	var along := (here.affine_inverse() * close[1]).z
	return close[0].distance_to(close[1]) < radius + lerpf(thick, 0.10, clampf(absf(along + 0.3) / 1.7, 0.0, 1.0))


## A spear has gone in.
func hurt(who: Player) -> void:
	if state == State.AWAY:
		return
	hits += 1
	_sting = 1.0
	_shake = 1.0
	WorldSounds.play_at(&"stab_hit", global_position, -11.0)
	Wits.cloud(self, global_transform * Vector3(0, 0.1, -0.5), true, 0.9)
	who.struck.emit(self)
	_let_go()
	bold = maxf(bold - 0.45, 0.0)
	gave_up.emit()
	_leave(who.global_position, 9.0 if hits < int(numbers.hits) else 14.0, hits >= int(numbers.hits))


## A push on the nose. It shies away, and it will think about coming back.
func pushed(who: Player) -> void:
	if state in [State.AWAY, State.LEAVE]:
		return
	_sting = 0.25
	_shake = 0.6
	_let_go()
	bold = minf(bold, 0.35)
	gave_up.emit()
	_leave(who.global_position, randf_range(7.0, 11.0), false)


func startle() -> void:
	if state in [State.AWAY, State.LEAVE]:
		return
	_shake = 0.5
	_let_go()
	bold = minf(bold, 0.3)
	_leave(prey.global_position if prey else _at + _ahead(), 6.0, false)


## The raft's shark has seen it off.
func driven_away(by: Node3D) -> void:
	_let_go()
	_shake = 0.8
	gave_up.emit()
	_leave(by.global_position, 10.0, true)


func is_leaving() -> bool:
	return state == State.AWAY or (state == State.LEAVE and _going)


## Blood. strength is 0 to 1. The more there is, the sooner it comes and the bolder it is.
func smell(where: Vector3, strength: float) -> void:
	if state == State.AWAY:
		var all := Dangers.of(self)
		if all:
			all.smelled(self, strength)
		_smelled = where
	elif where.distance_to(_at) < Dangers.SMELLS_FROM * clampf(strength * 2.0, 0.3, 1.0):
		_smelled = where
		bold = minf(bold + 0.25 * strength, 1.0)


## Sends it off for this long.
func leave(seconds: float) -> void:
	_vanish(seconds)


# ---------------------------------------------------------------- coming and going

## Comes up out of the blue, at the edge of what you can see. If it has smelled blood it comes against the current.
func come(who: Player, from := 34.0) -> void:
	prey = who
	var centre := who.global_position
	var drift := Drift.of(self)
	var a := randf() * TAU
	if _smelled.is_finite() and _smelled.distance_to(centre) < 60.0 and drift and drift.flow.length() > 0.01:
		a = drift.flow.angle() + randf_range(-0.5, 0.5)
	var best := -1e6
	for i in 14:
		var b := a + TAU * i / 14.0 * (1.0 if i % 2 == 0 else -1.0)
		var out := Vector3(cos(b), 0.0, sin(b))
		var p := centre + out * from
		var low := _ground_at(p)
		p.y = clampf(centre.y, low + 1.6, -1.4)
		if low > (-1.9 if kind == &"bull_shark" else -2.6) or not _clear(p, p + Vector3.UP * 0.5) or not _nobody_sees(p, 16.0):
			continue
		var score := minf(-low, 7.0) - i * 0.25 + (4.0 if _clear(p, centre + Vector3.UP * 0.6) else 0.0)
		if score > best:
			best = score
			_at = p
	if best < -1e5:
		return # no way in
	state = State.CIRCLE
	show()
	bold = 0.0
	hits = 0
	_here = 0.0
	_dry = 0.0
	_going = false
	_said_hello = false
	_until = 0.0
	_way = [-1.0, 1.0].pick_random()
	_yaw = atan2(_at.x - centre.x, _at.z - centre.z)
	_pitch = 0.0
	_speed = numbers.cruise
	_dodge = Vector3.ZERO
	_place()
	reset_physics_interpolation()
	arrived.emit(who)


func _nobody_sees(p: Vector3, far: float) -> bool:
	for q: Player in get_tree().get_nodes_in_group(&"players"):
		if q.global_position.distance_to(p) < far:
			return false
	return true


func _vanish(seconds: float) -> void:
	_let_go()
	state = State.AWAY
	prey = null
	_bait = null
	_smelled = Vector3.INF
	hide()
	var all := Dangers.of(self)
	if all:
		all.went(self, seconds)
	gone.emit()


func _let_go() -> void:
	var all := Dangers.of(self)
	if all and prey:
		all.let_go(self, prey, false)


# ---------------------------------------------------------------- every physics step

func _physics_process(delta: float) -> void:
	if state == State.AWAY:
		return
	_here += delta
	_until -= delta
	_until_growl -= delta
	_shake = move_toward(_shake, 0.0, delta * 1.6)
	_want_gape = 0.0
	_want_hunch = 0.0
	_want_sweep = 0.0
	_look_about(delta)
	match state:
		State.CIRCLE: circle(delta)
		State.WARN: warn(delta)
		State.STRIKE: strike(delta)
		State.HOLD: _hold(delta)
		State.LEAVE: _swim_off(delta)
		State.FEED: _feed(delta)


## Who is nearest in the water, is there a fish to be had, and is there any reason to stay?
func _look_about(delta: float) -> void:
	if state in [State.HOLD, State.STRIKE] and _bait == null:
		_bait = Bait.nearest(self, 14.0)
		if _bait and state == State.STRIKE:
			_let_go()
			state = State.FEED
		return
	var nearest := 60.0
	var was := prey
	prey = null
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var far := p.global_position.distance_to(_at) + (0.0 if p == was else 5.0)
		if p.mode == Player.Mode.SWIM and p.needs.health > 0.0 and far < nearest and suits(p) and not Dangers.is_town_water(p.global_position):
			nearest = far
			prey = p
	if prey == null:
		_dry += delta
	else:
		_dry = 0.0
		if not _said_hello and nearest < 20.0:
			_said_hello = true
			_until_growl = 12.0
			WorldSounds.play_at(&"growl_low", _at, 0.0)
			Feel.play(prey, &"growl", 0.7)
			var all := Dangers.of(self)
			if all:
				all.tell(prey, kind)
	if state in [State.CIRCLE, State.WARN] and Dangers.is_town_water(_at): # nothing hunts round the pontoons. It turns back where the calm water begins
		var town: Vector2 = Places.ALL[&"town"].at
		_leave(_at.move_toward(Vector3(town.x, _at.y, town.y), 1.0), 9.0, true)
	elif state in [State.CIRCLE, State.WARN]:
		if not is_instance_valid(_bait):
			_bait = Bait.nearest(self, 40.0)
		if _bait:
			_let_go()
			state = State.FEED
		elif _dry > 9.0 or _here > float(numbers.stays):
			_leave(prey.global_position if prey else _at - _ahead(), 9.0, true)


## Is this somebody it would come for? The place where it lives says how deep it goes.
func suits(_who: Player) -> bool:
	return true


## What each kind does while it makes up its mind. This one only goes round.
func circle(delta: float) -> void:
	if prey:
		go_round(prey.global_position + Vector3.UP * 0.6, 10.0, numbers.cruise, delta)


func warn(delta: float) -> void:
	circle(delta)


func go_round(centre: Vector3, ring: float, fast: float, delta: float, high := 0.0) -> void:
	var out := Vector2(_at.x - centre.x, _at.z - centre.z)
	var a := out.angle() + _way * 3.2 / maxf(ring, 2.0)
	var goal := centre + Vector3(cos(a) * ring, high, sin(a) * ring)
	_swim(goal, fast * (1.0 if out.length() < ring + 6.0 else 1.6), delta, 1.25)
	if _dodge != Vector3.ZERO and randf() < delta * 0.4:
		_way = -_way


## Asks whether it may, and goes. False if somebody else is at them, or they need a rest.
func begin_strike(seconds := 3.4) -> bool:
	var all := Dangers.of(self)
	if prey == null or not _clear(_at, _chest(prey)) or (all and not all.claim(self, prey, seconds + 3.0)):
		return false
	state = State.STRIKE
	_until = seconds
	WorldSounds.play_at(&"growl_low", _at, 2.0, 1.15)
	return true


## Straight at them. It is quickest over the last few metres, and its mouth opens then.
func strike(delta: float) -> void:
	if prey == null or _until <= 0.0 or prey.mode != Player.Mode.SWIM:
		_let_go()
		_leave(_at - _ahead(), 5.0, false)
		return
	var chest := _chest(prey)
	var gap := (global_transform * mouth).distance_to(chest)
	var quick := lerpf(float(numbers.cruise) * 1.7, numbers.fast, 1.0 - smoothstep(2.0, 6.0, gap))
	_swim(chest + prey.velocity * 0.12, quick, delta, 3.0)
	_speed = move_toward(_speed, quick, 7.0 * delta)
	_want_gape = 1.0 - smoothstep(2.2, 4.2, gap)
	if gap < 0.95:
		reached(prey)
	elif gap < 3.0 and (chest - _at).dot(_ahead()) < 0.0: # went past
		_let_go()
		_leave(chest, 4.0, false)


## Its mouth is at them.
func reached(who: Player) -> void:
	bite(who, numbers.harm)


func bite(who: Player, harm: float) -> void:
	var at := global_transform * mouth
	_shake = 1.0
	_want_gape = 0.1
	if Dangers.takes_a_fish(who, at): # a fish instead of a leg
		_done_with(who)
		_leave(who.global_position, randf_range(numbers.rest.x, numbers.rest.y) * 0.8, false)
		return
	var wits := Wits.of(who)
	if wits:
		wits.bitten(self, harm, _ahead(), at)
	else:
		who.needs.harm(harm, &"bite")
	bit.emit(who)
	state = State.HOLD
	_until = 0.55


func _done_with(who: Player) -> void:
	bold = 0.25
	var all := Dangers.of(self)
	if all:
		all.let_go(self, who, true)


## Hangs on for a moment with its head right there, shaking.
func _hold(delta: float) -> void:
	if prey == null or _until <= 0.0:
		var from := prey.global_position if prey else _at
		if prey:
			_done_with(prey)
		_leave(from, randf_range(numbers.rest.x, numbers.rest.y), false)
		return
	_want_gape = 0.22 + 0.18 * sin(_here * 34.0)
	var want := _chest(prey) - global_basis * (mouth + Vector3(0, 0, 0.12))
	var step := (want - _at) * (1.0 - exp(-14.0 * delta))
	step *= _room(step)
	if _clear(_at, _at + step): # see _swim()
		_at += step
	_yaw += sin(_here * 21.0) * 1.7 * delta
	_speed = 3.0
	prey.velocity *= exp(-3.0 * delta)
	_place()


func _feed(delta: float) -> void:
	if not is_instance_valid(_bait):
		_bait = null
		state = State.CIRCLE
		return
	var goal := _bait.global_position
	var gap := (global_transform * mouth).distance_to(goal)
	_round_it = _round_it + delta if gap < 2.0 and _facing(goal) < 0.7 else maxf(_round_it - delta * 0.3, 0.0)
	if _round_it > 1.2: # it swims rings round it. On past it, and then straight at it
		_past = 1.3
		_round_it = 0.0
	if _past > 0.0:
		_past -= delta
		_swim(_at + _ahead() * 8.0, 4.4, delta)
		return
	_swim(goal, lerpf(3.0, 5.5, 1.0 - smoothstep(2.0, 7.0, gap)) * _facing(goal), delta, 3.0)
	_want_gape = 1.0 - smoothstep(1.0, 2.6, gap)
	if gap < 0.8:
		Bait.swallow(_bait, self)
		_bait = null
		bold = maxf(bold - 0.6, 0.0)
		_leave(_at + _ahead() * 2.0, 14.0, _here > float(numbers.stays) * 0.4)


func _leave(from: Vector3, seconds: float, for_good: bool) -> void:
	state = State.LEAVE
	_until = seconds
	_fear = from
	_going = for_good


## Off into the blue for a while, where you can only just see it or not at all.
func _swim_off(delta: float) -> void:
	var from := prey.global_position if prey else _fear
	var away := _at - from
	away.y = 0.0
	var far := away.length()
	away = away.normalized() if far > 0.1 else _ahead()
	var out := 60.0 if _going else 24.0
	var side := away.cross(Vector3.UP) * _way * (0.35 if far < out - 6.0 else 1.6)
	var goal := _at + (away * (1.0 if far < out else -0.4) + side).normalized() * 9.0
	goal.y = lerpf(_at.y, _seabed + 2.0, 0.4)
	_swim(goal, 4.6 if far < 14.0 else float(numbers.cruise) * 1.15, delta, 2.0)
	if _going:
		if (_until <= 0.0 and far > 36.0) or _until < -14.0:
			_vanish(randf_range(numbers.away.x, numbers.away.y))
	elif _until <= 0.0:
		state = State.CIRCLE


# ---------------------------------------------------------------- swimming

func _chest(p: Player) -> Vector3:
	return p.camera.global_position - Vector3.UP * 0.35 - p.camera.global_basis.z * -0.1


func _ahead() -> Vector3:
	return Vector3(-sin(_yaw) * cos(_pitch), sin(_pitch), -cos(_yaw) * cos(_pitch))


func _ground_at(p: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, minf(p.y + 1.5, 20.0), p.z), Vector3(p.x, -14.0, p.z), Player.GROUND)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return -11.0 if hit.is_empty() else (hit.position as Vector3).y


## Nothing solid between two places?
func _clear(from: Vector3, to: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, HARD)).is_empty()


## One step towards a place, the way a shark turns: nose first.
func _swim(goal: Vector3, fast: float, delta: float, nimble := 1.0) -> void:
	var want := (goal - _at).normalized()
	_until_feel -= delta
	if _until_feel <= 0.0:
		_until_feel = 0.09
		_seabed = _ground_at(_at + _ahead() * 1.5)
		_dodge = _way_round(want, minf(2.6 + _speed * 0.75, _at.distance_to(goal) + 0.6))
	if _dodge != Vector3.ZERO:
		want = _dodge
		nimble = maxf(nimble, 2.6)
		fast = minf(fast, 3.0)
	var top := _top()
	var low := _seabed + 0.75
	if _at.y > top - 0.5:
		want.y = minf(want.y, (top - _at.y) * 0.8)
	if _at.y < low + 0.6:
		want.y = maxf(want.y, (low - _at.y) * 0.8)
	want = want.normalized()
	var most := 1.05 * nimble
	_turn = move_toward(_turn, clampf(wrapf(atan2(-want.x, -want.z) - _yaw, -PI, PI) * 2.8, -most, most), 5.5 * nimble * delta)
	_yaw = wrapf(_yaw + _turn * delta, -PI, PI)
	_pitch = lerpf(_pitch, clampf(asin(clampf(want.y, -1.0, 1.0)), -0.8, 0.8), 1.0 - exp(-2.4 * nimble * delta))
	_speed = move_toward(_speed, fast, (3.6 if _speed < fast else 4.5) * delta)
	var was := _at
	var step := _ahead() * _speed * delta
	var room := _room(step)
	_at += step * room
	if room < 0.5: # right up against something: slide back and turn
		_speed = minf(_speed, 0.8)
		_until_feel = 0.0
		var back := -_ahead() * 0.9 * delta
		_at += back * _room(back)
	var high := clampf(_at.y, minf(low - 0.4, top), top)
	_at.y = high if high < _at.y else move_toward(_at.y, high, 3.0 * delta) # over a ledge, not in one jump
	if not _clear(was, _at): # a shape that it already touches doesn't stop it, so this has the last word
		_at = was
		_speed = minf(_speed, 0.8)
		_until_feel = 0.0
	_place()


## As high as its middle ever comes.
func _top() -> float:
	return -0.55


## Slower while it still has to turn, or it would swim rings round something small.
func _facing(goal: Vector3) -> float:
	return clampf(1.2 - absf(wrapf(atan2(_at.x - goal.x, _at.z - goal.z) - _yaw, -PI, PI)) * 0.7, 0.25, 1.0)


## The first way that is free, looking from straight on to further and further aside. Zero when the way it wants is free.
func _way_round(want: Vector3, far: float) -> Vector3:
	var front := _at + _ahead() * absf(nose_at) * 0.5
	if _clear(front, front + want * far) and _clear(front, front + _ahead() * minf(far, 2.6)) and _clear(_at + Vector3.UP * 0.4, _at + Vector3.UP * 0.4 + want * far):
		return Vector3.ZERO
	var level := Vector3(want.x, clampf(want.y, -0.4, 0.4), want.z).normalized()
	var side := 1.0 if _dodge != Vector3.ZERO and _dodge.dot(level.cross(Vector3.UP)) > 0.0 else -1.0
	if _dodge == Vector3.ZERO:
		side = [-1.0, 1.0].pick_random()
	for a: float in [0.6, 1.1, 1.6, 2.2, 2.8]:
		for s: float in [side, -side]:
			var way := level.rotated(Vector3.UP, -a * s)
			if _clear(_at, _at + way * (far + 1.0)):
				return way
		var over := level.rotated(level.cross(Vector3.UP).normalized(), minf(a, 1.3))
		if _at.y < -2.2 and _clear(_at, _at + over * (far + 0.6)):
			return over
	return -level


## How much of this step its head and its back can take before they touch something, 0 to 1.
func _room(step: Vector3) -> float:
	if _feel.shape == null:
		_feel.shape = SphereShape3D.new()
		(_feel.shape as SphereShape3D).radius = thick * 0.9
		_feel.collision_mask = HARD
	_feel.motion = step
	var room := 1.0
	for along: float in [nose_at * 0.62, 0.0]:
		_feel.transform = Transform3D(Basis.IDENTITY, _at - _ahead() * along)
		var got := get_world_3d().direct_space_state.cast_motion(_feel)
		if got.size() > 0:
			room = minf(room, got[0])
	return room


func _place() -> void:
	global_transform = Transform3D(Basis.from_euler(Vector3(_pitch, _yaw, clampf(_turn * 0.30, -0.6, 0.6))), _at)


# ---------------------------------------------------------------- how it looks

func _process(delta: float) -> void:
	if not visible:
		return
	var step := minf(delta, 0.1)
	_beat = fmod(_beat + TAU * (0.30 + _speed * 0.20 + _shake * 1.2) * step, TAU * 100.0)
	_gape = lerpf(_gape, _want_gape, 1.0 - exp(-16.0 * step))
	_hunch = lerpf(_hunch, _want_hunch, 1.0 - exp(-4.0 * step))
	_sweep = lerpf(_sweep, _want_sweep, 1.0 - exp(-5.0 * step))
	_bend = lerpf(_bend, clampf(_turn * 0.42, -0.9, 0.9), 1.0 - exp(-5.0 * step))
	_sting = move_toward(_sting, 0.0, step * 2.4)
	_skin.set_shader_parameter(&"swim", _beat)
	_skin.set_shader_parameter(&"effort", clampf(0.55 + _speed * 0.10 + _shake * 0.5, 0.4, 1.5))
	_skin.set_shader_parameter(&"gape", clampf(_gape, 0.0, 1.0))
	_skin.set_shader_parameter(&"hunch", _hunch)
	_skin.set_shader_parameter(&"sweep", _sweep)
	_skin.set_shader_parameter(&"bend", _bend)
	_skin.set_shader_parameter(&"sting", _sting)
