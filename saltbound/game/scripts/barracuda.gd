class_name Barracuda
extends Node3D
## A great barracuda with something on its mind. When the light is low and you carry something that glints, or a hurt fish on a
## string, one hangs in the water beside you and grins. It follows you, closer each time. Then it turns its nose at you, and
## that is the moment to act, because it strikes like an arrow. Hit it, drop the fish or get out.
## What you see is a LiveFish that is told how fast it goes. Its numbers are in dangers.gd.

signal bit(who: Player)

enum State { AWAY, HANG, AIM, STRIKE, LEAVE }

const GLINTS: Array[StringName] = [&"scrap", &"glass", &"metal", &"wires"]
const HARD := 1 | 2 | 16 ## what it can't swim through: land, the raft and the sea bed
const AIMS := 0.75 ## seconds with its nose at you before it comes

var kind := &"barracuda"
var state := State.AWAY
var fish: LiveFish = null
var prey: Player = null

var _at := Vector3.ZERO
var _now := Transform3D.IDENTITY # this step and the one before
var _then := Transform3D.IDENTITY
var _yaw := 0.0
var _pitch := 0.0
var _speed := 0.0
var _turn := 0.0
var _until := 0.0 # it strikes
var _for := 0.0 # how much longer it does what it does
var _here := 0.0
var _way := 1.0 # which way round you it drifts
var _blocked := 0.0


func _enter_tree() -> void:
	add_to_group(&"hunters")


func is_away() -> bool:
	return state == State.AWAY


## Does this person carry something that shines? Treasure and metal do, and so does a wet fish on a string.
static func glints(who: Player) -> bool:
	if not who.pockets.fish.is_empty():
		return true
	if who.carrying and is_instance_valid(who.carrying):
		return true
	for g in GLINTS:
		if who.pockets.goods.get(g, 0) > 0:
			return true
	return false


func come(who: Player, from := 15.0) -> void:
	var eyes := who.camera.global_position
	var a := randf() * TAU
	for i in 12:
		_at = eyes + Vector3(cos(a + i * 0.52) * from, 0.3, sin(a + i * 0.52) * from)
		_at.y = clampf(_at.y, -9.6, -0.6)
		if _free(eyes, _at):
			break
		if i == 11:
			return # no way in
	prey = who
	state = State.HANG
	fish = LiveFish.make(kind, 14.0)
	fish.wild = true # it can be hit
	fish.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(fish)
	_yaw = atan2(_at.x - eyes.x, _at.z - eyes.z)
	_speed = 0.0
	_turn = 0.0
	_pitch = 0.0
	var d := Dangers.KINDS[kind]
	_until = randf_range(d.waits.x, d.waits.y)
	_here = 0.0
	_blocked = 0.0
	_way = [-1.0, 1.0].pick_random()
	_place()
	_then = _now


func _process(_delta: float) -> void:
	if fish and is_instance_valid(fish):
		fish.global_transform = _then.interpolate_with(_now, Engine.get_physics_interpolation_fraction())


func _physics_process(delta: float) -> void:
	if state == State.AWAY:
		return
	if not is_instance_valid(fish):
		_gone()
		return
	_here += delta
	_until -= delta
	_for -= delta
	var d := Dangers.KINDS[kind]
	if state != State.LEAVE and (not is_instance_valid(prey) or prey.mode != Player.Mode.SWIM or prey.needs.health <= 0.0 or _here > float(d.stays)
			or float(fish.get(&"_sting")) > 0.2): # out of the water, or somebody has hit it
		_leave()
	match state:
		State.HANG: _hang(delta, d)
		State.AIM: _aim(delta, d)
		State.STRIKE: _strike(delta, d)
		State.LEAVE: _swim_off(delta)
	if state != State.AWAY:
		_place()


func _chest() -> Vector3:
	return prey.camera.global_position - Vector3.UP * 0.35


## Beside you, side on, grinning. It keeps up, and comes a little closer all the time.
func _hang(delta: float, d: Dictionary) -> void:
	var chest := _chest()
	var off := _at - chest
	var side := Vector3(off.x, 0.0, off.z).normalized()
	if side == Vector3.ZERO:
		side = Vector3.RIGHT
	var ring := lerpf(6.0, 3.4, clampf(_here / 12.0, 0.0, 1.0))
	var spot := chest + side * ring + Vector3.UP * 0.15 # when that has moved far enough it glides after it, and hangs again
	var far := _at.distance_to(spot)
	fish.gape = 0.22 + 0.12 * sin(_here * 1.3) # the grin
	if far > 1.6 or (_speed > 0.4 and far > 0.5):
		_swim(spot, clampf(far * 1.1, 0.6, float(d.cruise)), 2.4, delta)
	else: # hangs dead still, side on, with an eye on you
		_steer(atan2(off.x, off.z) + 1.1 * _way, 0.0, 1.0, delta)
		_speed = move_toward(_speed, 0.0, 3.0 * delta)
		_at += _ahead() * _speed * delta
	var all := Dangers.of(self)
	if off.length() < 9.0 and all:
		all.tell(prey, kind)
	if _until > 0.0 or off.length() > 8.5:
		return
	if not glints(prey):
		_leave()
	elif _free(_at, chest) and (all == null or all.claim(self, prey, 5.0)):
		state = State.AIM
		_for = AIMS
		WorldSounds.play_at(&"growl_low", _at, -4.0, 1.7)


## Nose straight at you, jaws opening. That is the warning.
func _aim(delta: float, _d: Dictionary) -> void:
	var to := _chest() - _at
	_speed = move_toward(_speed, 0.0, 6.0 * delta)
	_steer(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()), 5.0, delta)
	fish.gape = move_toward(fish.gape, 0.55, delta)
	if _for <= 0.0:
		state = State.STRIKE
		_for = 0.35 + to.length() / 6.0


func _strike(delta: float, d: Dictionary) -> void:
	var chest := _chest()
	var to := chest - _at
	_steer(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()), 3.0, delta)
	_speed = move_toward(_speed, float(d.fast), 34.0 * delta)
	var step := _ahead() * _speed * delta
	if not _free(_at, _at + step + _ahead() * 0.8):
		_done()
		return
	_at += step
	fish.gape = 1.0
	var nose := _at + _ahead() * fish.metres * 0.5
	if nose.distance_to(chest) < 0.55 or (nose - chest).dot(_ahead()) > 0.0:
		if nose.distance_to(chest) < 1.1 and not Dangers.takes_a_fish(prey, nose):
			var wits := Wits.of(prey)
			if wits:
				wits.bitten(fish, d.harm, _ahead(), nose, 0.6)
			else:
				prey.needs.harm(d.harm, &"bite")
			bit.emit(prey)
		_done()
	elif _for <= 0.0:
		_done()


## It has had its bite, or missed. Either way it is gone in a flash.
func _done() -> void:
	var all := Dangers.of(self)
	if all:
		all.let_go(self, prey)
	fish.gape = 0.1
	_leave()


func _leave() -> void:
	state = State.LEAVE
	_for = 4.0
	var all := Dangers.of(self)
	if all and is_instance_valid(prey):
		all.let_go(self, prey, false)


func _swim_off(delta: float) -> void:
	fish.gape = move_toward(fish.gape, 0.05, delta * 4.0)
	var away := _ahead()
	if is_instance_valid(prey):
		var off := _at - prey.camera.global_position
		if off.length() > 1.5 and off.dot(away) < 0.0:
			away = off
	away.y = clampf(away.y, -0.3, 0.1)
	_swim(_at + away.normalized() * 8.0, 6.5, 3.0, delta)
	if _for <= 0.0:
		_gone()


func _gone() -> void:
	var d := Dangers.KINDS[kind]
	var all := Dangers.of(self)
	if all:
		all.went(self, randf_range(d.away.x, d.away.y))
	if is_instance_valid(fish):
		fish.queue_free()
	fish = null
	prey = null
	state = State.AWAY


# ---------------------------------------------------------------- swimming

func _ahead() -> Vector3:
	return -Basis.from_euler(Vector3(_pitch, _yaw, 0.0)).z


func _free(from: Vector3, to: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, HARD)).is_empty()


func _steer(want: float, rise: float, nimble: float, delta: float) -> void:
	_turn = move_toward(_turn, clampf(wrapf(want - _yaw, -PI, PI) * 4.0, -nimble, nimble), nimble * 6.0 * delta)
	_yaw = wrapf(_yaw + _turn * delta, -PI, PI)
	_pitch = lerpf(_pitch, clampf(rise, -0.8, 0.8), 1.0 - exp(-(2.0 + nimble) * delta))


## Towards a place, round whatever is in the way.
func _swim(goal: Vector3, fast: float, nimble: float, delta: float) -> void:
	var to := goal - _at
	var want := atan2(-to.x, -to.z)
	_blocked = maxf(_blocked - delta, 0.0)
	if not _free(_at, _at + _ahead() * (0.9 + _speed * 0.5)):
		_blocked = 0.5
	if _blocked > 0.0: # rock or raft ahead, so it bears off
		want = _yaw + 1.6 * _way
		fast *= 0.4
	_steer(want, atan2(to.y, maxf(Vector2(to.x, to.z).length(), 0.5)), nimble, delta)
	_speed = move_toward(_speed, fast * clampf(1.3 - absf(wrapf(want - _yaw, -PI, PI)) * 0.6, 0.15, 1.0), (5.0 if fast > _speed else 7.0) * delta)
	var step := _ahead() * _speed * delta
	if _free(_at, _at + step + _ahead() * 0.6):
		_at += step
	else:
		_speed = 0.0


func _place() -> void:
	_at.y = minf(_at.y, Sea.height_at(_at.x, _at.z) - 0.35)
	_then = _now
	_now = Transform3D(Basis.from_euler(Vector3(_pitch, _yaw, -_turn * 0.12)), _at)
	fish.global_transform = _now
	fish.driven(_speed, _turn, 1.0 if state == State.STRIKE else 0.0)
