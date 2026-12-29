class_name Crab
extends Area3D
## One crab. It picks at the sand, freezes when it sees you, and runs sideways for its hole if you come too close.
## It sees badly behind it. Crouch and creep up on it there, or run after it, and grab it. Grab at its front and it pinches. A spear works too.
## Hermit crabs only pull themselves into their shells. Crabs makes all of them, draws them and lets the far ones rest.

enum Doing { HIDDEN, PEEK, OUT, FROZEN, RUN, CLAWS, TAKEN }

const HERMIT := &"hermit"
const PINCH := 3.0 ## health. A big one pinches twice as hard
const BACK_AFTER := Vector2(200.0, 380.0) ## seconds until another one lives where you took this one

var kind := &"ghost" ## ghost, rock or hermit
var home: Crabs
var hole := Vector3.ZERO ## where it hides
var doing := Doing.HIDDEN
var at := Vector3.ZERO ## its feet
var up := Vector3.UP
var yaw := 0.0
var size := 1.0
var big := false ## more meat, stronger claws
var shade := Color.WHITE
var nerve := 5.5 ## metres. Closer than this and it runs

# for the shader
var steps := 0.0
var going := 0.0
var tuck := 1.0
var claws := 0.0
var down := 1.0 # how far it is down its hole, 0 to 1

var _clock := 0.0
var _way := Vector3.ZERO
var _until_step := 0.0
var _stuck := 0.0
var _claws_to := 0.0
var _tuck_to := 0.0
var _down_to := 1.0


func _init() -> void:
	collision_layer = 0
	collision_mask = 0
	monitoring = false


# ---------------------------------------------------------------- for hands and spears

func prompt(_who: Player) -> String:
	return "Grab the big crab" if big else "Grab the crab"


func usable(who: Player) -> bool:
	return kind != HERMIT and doing not in [Doing.HIDDEN, Doing.TAKEN] and down < 0.5 and who.carrying == null


func use(who: Player) -> void:
	if _front(who) > (0.6 if doing == Doing.RUN else 0.35) and not who.outfit.wears(&"mesh_gloves"):
		who.needs.harm(PINCH * (2.0 if big else 1.0), &"cut", &"hands")
		who.controls.rumble(0.7, 0.4, 0.15)
		who.shake(0.25)
		who.say("It pinched you. Creep up from behind", 3.0)
		WorldSounds.play_at(&"crab_claw", at, -10.0)
		claws = 1.0
		_run_from(who.global_position)
		return
	caught_by(who)


## True once, for whoever gets it.
func caught_by(who: Player) -> bool:
	if doing == Doing.TAKEN or kind == HERMIT:
		return false
	if who == null or int(who.pockets.room().get(&"crab_meat", 0)) <= 0:
		if who:
			who.pockets.no_room.emit(&"crab_meat")
		return false
	doing = Doing.TAKEN
	collision_layer = 0
	_clock = randf_range(BACK_AFTER.x, BACK_AFTER.y)
	WorldSounds.play_at(&"crab_claw", at, -14.0, 1.2)
	var from := at
	var whole := size
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		at = from.lerp(who.camera.global_position + Vector3.DOWN * 0.45, k * k) + Vector3.UP * sin(k * PI) * 0.3
		size = whole * lerpf(1.0, 0.2, k)
		going = 1.0
		steps += 0.2, 0.0, 1.0, 0.22)
	t.tween_callback(func() -> void:
		who.sounds.play("pop", -17.0)
		who.controls.rumble(0.15, 0.0, 0.05)
		who.pockets.add(&"crab_meat", 2 if big else 1)
		size = whole
		at = hole
		down = 1.0)
	return true


func touched_by(from: Vector3, to: Vector3, radius: float) -> bool:
	if kind == HERMIT or doing in [Doing.HIDDEN, Doing.TAKEN]:
		return false
	var middle := at + up * 0.06
	return Geometry3D.get_closest_point_to_segment(middle, from, to).distance_to(middle) < radius * 0.6 + 0.10


func hurt(who: Player) -> void:
	caught_by(who)


func startle() -> void:
	if doing in [Doing.OUT, Doing.FROZEN, Doing.PEEK]:
		_run_from(at + _forward())


# ---------------------------------------------------------------- what it does

## Called by Crabs, for the ones that somebody could see.
func live(delta: float, who: Player) -> void:
	_clock -= delta
	var far := INF
	var scary := 0.0
	if who:
		far = who.global_position.distance_to(at)
		var pace := who.velocity.length()
		scary = nerve * (0.42 if who.crouching else 1.0) * (0.75 if pace < 0.3 else (1.25 if pace > 4.4 else 1.0))
		if who.crouching and _front(who) < 0.1: # it has not seen you
			scary = 0.8
	if kind == HERMIT:
		_be_a_hermit(delta, far)
	else:
		_be_a_crab(delta, who, far, scary)
	tuck = move_toward(tuck, _tuck_to, delta * 5.0)
	claws = move_toward(claws, _claws_to, delta * 7.0)
	down = move_toward(down, _down_to, delta * (6.0 if _down_to > 0.5 else 1.1))
	if doing != Doing.TAKEN:
		global_position = at + up * 0.07
		collision_layer = 8 if kind != HERMIT and doing != Doing.HIDDEN else 0


func _be_a_crab(delta: float, who: Player, far: float, scary: float) -> void:
	match doing:
		Doing.TAKEN:
			if _clock <= 0.0:
				_hide()
		Doing.HIDDEN:
			going = 0.0
			_down_to = 1.0
			_tuck_to = 1.0
			if _clock <= 0.0:
				if far > scary * 1.15:
					doing = Doing.PEEK
					_clock = randf_range(1.2, 3.0)
					_face(who.global_position if who else at + Vector3.FORWARD)
				else:
					_clock = randf_range(1.0, 3.0)
		Doing.PEEK:
			_down_to = 0.42
			_tuck_to = 0.3
			if far < scary:
				_hide()
			elif _clock <= 0.0:
				doing = Doing.OUT
				_until_step = randf_range(0.5, 2.0)
		Doing.OUT:
			_down_to = 0.0
			_tuck_to = 0.0
			if far < scary:
				_run_from(who.global_position)
			elif far < scary * 1.7 and who.velocity.length() > 0.4:
				doing = Doing.FROZEN
				_clock = randf_range(1.5, 3.5)
			else:
				_potter(delta)
		Doing.FROZEN: # it hopes that you have not seen it
			going = move_toward(going, 0.0, delta * 8.0)
			_claws_to = 0.12
			_face(who.global_position if who else at + _forward(), delta * 5.0)
			if far < scary:
				_run_from(who.global_position)
			elif _clock <= 0.0:
				if who and who.velocity.length() > 0.4 and far < scary * 1.7:
					_clock = 1.0
				else:
					doing = Doing.OUT
		Doing.CLAWS:
			going = move_toward(going, 0.0, delta * 8.0)
			_claws_to = 1.0
			if who:
				_face(who.global_position, delta * 9.0)
			if _clock <= 0.0:
				_run_from(who.global_position if who else at + _forward())
		Doing.RUN:
			_run(delta, who, far)


## A few slow steps, a few mouthfuls of sand, and never far from its hole.
func _potter(delta: float) -> void:
	_until_step -= delta
	if _until_step > 0.0:
		going = move_toward(going, 0.0, delta * 5.0)
		_claws_to = -1.0
		return
	if _way == Vector3.ZERO:
		var back := (hole - at) * Vector3(1, 0, 1)
		var a := randf() * TAU
		_way = Vector3(cos(a), 0, sin(a))
		if back.length() > 1.5:
			_way = (_way * 0.7 + back.normalized()).normalized()
		_clock = randf_range(0.4, 1.5)
		_turn_side_on(_way, at + _forward())
	_claws_to = 0.0
	if _clock <= 0.0 or not _walk(_way, 0.34, delta, 0.6):
		_way = Vector3.ZERO
		_until_step = randf_range(1.2, 5.0)


func _run_from(from: Vector3) -> void:
	if doing == Doing.TAKEN:
		return
	if doing != Doing.RUN and at.distance_to(from) < 14.0:
		WorldSounds.play_at(&"crab", at, -19.0)
	doing = Doing.RUN
	_claws_to = 0.0
	_down_to = 0.0
	_tuck_to = 0.0
	_clock = 0.0
	_stuck = 0.0
	hole = home.nearest_hole(self, from)


func _run(delta: float, who: Player, far: float) -> void:
	var gap := (hole - at) * Vector3(1, 0, 1)
	if gap.length() < 0.10:
		at = hole
		_hide()
		return
	if _clock <= 0.0: # which way now?
		_clock = randf_range(0.25, 0.5)
		_way = gap.normalized()
		if who:
			var to := (who.global_position - at) * Vector3(1, 0, 1)
			if far < 3.0 and gap.length() > 0.7 and _way.angle_to(to.normalized()) < 0.9: # you are in the way
				if far < 1.3 and randf() < 0.4:
					doing = Doing.CLAWS
					_clock = randf_range(0.7, 1.4)
					WorldSounds.play_at(&"crab_claw", at, -16.0)
					return
				var turn := 1.9 if _way.cross(to).y > 0.0 else -1.9
				_way = to.normalized().rotated(Vector3.UP, turn)
		_turn_side_on(_way, who.global_position if who else at + _forward())
	if _walk(_way, 2.7, delta, 1.5):
		_stuck = 0.0
	else:
		_stuck += delta
		_way = _way.rotated(Vector3.UP, 1.2)
		if _stuck > 1.2: # it digs itself in
			hole = at
			_hide()


func _hide() -> void:
	doing = Doing.HIDDEN
	going = 0.0
	claws = 0.0
	_claws_to = 0.0
	_down_to = 1.0
	_tuck_to = 1.0
	_way = Vector3.ZERO
	at = hole
	_clock = randf_range(5.0, 14.0)


func _be_a_hermit(delta: float, far: float) -> void:
	down = 0.0
	_down_to = 0.0
	if far < 1.9:
		_tuck_to = 1.0
		going = 0.0
		_clock = randf_range(2.5, 6.0)
		return
	if _clock > 0.0:
		going = 0.0
		return
	_tuck_to = 0.0
	_until_step -= delta
	if _until_step <= 0.0:
		_until_step = randf_range(2.0, 9.0)
		if randf() < 0.35:
			_clock = randf_range(1.0, 5.0)
		var back := (hole - at) * Vector3(1, 0, 1)
		var a := randf() * TAU
		_way = Vector3(cos(a), 0, sin(a)) + back * 0.35
		_way.y = 0.0
		_way = _way.normalized()
	if tuck < 0.2 and _way != Vector3.ZERO:
		yaw = rotate_toward(yaw, atan2(-_way.x, -_way.z), delta * 0.9)
		if not _walk(_forward(), 0.055, delta, 0.7):
			_way = -_way


# ---------------------------------------------------------------- getting about

## 1 when somebody is right in front of it, -1 right behind.
func _front(who: Player) -> float:
	return _forward().dot(((who.global_position - at) * Vector3(1, 0, 1)).normalized())


func _forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func _face(point: Vector3, turn := TAU) -> void:
	yaw = rotate_toward(yaw, atan2(at.x - point.x, at.z - point.z), turn)


## Crabs run sideways. Of the two ways to do that, this takes the one that keeps its eyes on something.
func _turn_side_on(way: Vector3, watch: Vector3) -> void:
	var a := atan2(-way.x, -way.z) + PI * 0.5
	var look := (watch - at) * Vector3(1, 0, 1)
	yaw = a if Vector3(-sin(a), 0, -cos(a)).dot(look) >= 0.0 else a + PI


## False if there is no good ground that way.
func _walk(way: Vector3, speed: float, delta: float, big: float) -> bool:
	var to := at + way * speed * delta
	var hit := home.ground(to + way * 0.05, at.y)
	var steep := 0.45 if kind == &"rock" else 0.80
	if hit.is_empty() or (hit.normal as Vector3).y < steep or absf((hit.position as Vector3).y - at.y) > 0.22 or (hit.position as Vector3).y < (0.10 if kind == &"rock" else 0.02):
		going = move_toward(going, 0.0, delta * 8.0)
		return false
	at = Vector3(to.x, lerpf(at.y, (hit.position as Vector3).y, 0.5), to.z)
	up = up.slerp(hit.normal, minf(delta * 9.0, 1.0)).normalized()
	going = move_toward(going, big, delta * 14.0)
	var side := 1.0 if kind == HERMIT else signf(way.dot(Vector3(cos(yaw), 0, -sin(yaw))))
	steps = fposmod(steps + side * minf(speed / 0.075, 9.0) * delta, 1.0)
	return true
