class_name SpearShaft
extends Node3D
## A spear that has left the hand, and the line it is on. The pole spear and the spear gun have one each. This node is the point
## of it, and the shaft runs back along +z. It flies with a speed of its own: water slows it down and it sinks on the way.
##
## What it runs into decides what comes next. It lodges in a fish, sticks in sand, rings off rock, or gets to the end of its line.

signal hit_fish(fish: WildFish, where: Dictionary, power: float) ## see WildFish.where_hit()
signal hit_other(creature: Node) ## a shark, an eel or anything else in the group "creatures"
signal missed(what: StringName) ## sand rock wood line spent
signal came_home

enum State { HOME, FLYING, ADRIFT, STUCK, IN_FISH, BACK }

const SINKS := 3.0 ## metres a second faster each second under water
const FALLS := 9.8 ## and in the air
const DRIFTS_DOWN := 1.1 ## metres a second, once it has stopped
const THICK := 0.055 ## how close to a fish the point has to pass

@export var fastest := 13.0 ## metres a second as it leaves, with a full draw
@export var drag := 2.2 ## how quickly water takes that away
@export var line_long := 3.5 ## how far the point gets before the line stops it
@export var long := 2.19 ## from the point to where the line is tied on
@export var comes_back := true ## by itself, on a cord at the wrist. A gun's has to be wound in

var state := State.HOME
var fish: WildFish = null
var hard := 0.0 ## how fast it left, out of 1

var _at := Transform3D.IDENTITY # now, and at the step before
var _was := Transform3D.IDENTITY
var _speed := Vector3.ZERO
var _from := Vector3.ZERO # where the point was when it left
var _air_from := Vector3.ZERO # how far along its way there are bubbles
var _in_fish := Transform3D.IDENTITY
var _stayed := 0.0
var _swung := 0.0 # how far the pull on the line has turned it, out of 1
var _back := 0.0
var _back_from := Transform3D.IDENTITY
var _wet := false
var _hold := Vector3.ZERO # where the line starts, in the hand or at the muzzle
var _loose := 0.0
var _snapped := 0.0 # the line has just gone tight

@onready var player: Player = owner
@onready var line: SpearLine = $Line


func _ready() -> void:
	process_priority = 12 # after the hands and the fish have moved
	process_physics_priority = 6
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	hide()


func is_out() -> bool:
	return state != State.HOME


func tail() -> Vector3:
	return _at * Vector3(0, 0, long)


func point() -> Vector3:
	return _at.origin


## Lets fly. "from" is where the point is and which way the shaft lies, and "at" is what is being aimed at.
func shoot(from: Transform3D, at: Vector3, how_hard: float, hold: Vector3) -> void:
	hard = clampf(how_hard, 0.0, 1.0)
	_at = from.orthonormalized()
	_was = _at
	_from = _at.origin
	_air_from = _at.origin
	_hold = hold
	var way := at - _at.origin
	way = way.normalized() if way.length() > 0.2 and way.dot(-from.basis.z) > 0.0 else -_at.basis.z
	_speed = way * fastest * hard + player.velocity * 0.5
	_wet = _under(_at.origin)
	fish = null
	state = State.FLYING
	_loose = 0.0
	_snapped = 0.0
	_show_it()
	# Something may be closer than the point already is.
	_run_into(player.camera.global_position - player.camera.global_basis.z * 0.25, _at.origin)


## It is in a fish already: a stab with the spear in your hand.
func stab(from: Transform3D, into: WildFish, where: Dictionary, how_hard: float, hold: Vector3) -> void:
	hard = how_hard
	_at = from.orthonormalized()
	_was = _at
	_hold = hold
	state = State.FLYING
	_show_it()
	_at.origin = where.at
	hit_fish.emit(into, where, how_hard)


## The fish says it has it. From here on the shaft goes where the fish goes.
func lodge(into: WildFish) -> void:
	fish = into
	state = State.IN_FISH
	_at.origin = _at.origin - _at.basis.z * 0.10 # well in
	_in_fish = into.place().affine_inverse() * _at
	_swung = 0.0


## The fish has torn off it, or somebody let go.
func shake_off() -> void:
	fish = null
	if state == State.IN_FISH:
		state = State.ADRIFT
		_speed = Vector3.ZERO
		_stayed = 0.0


## Gets it back in the hand at once, whatever it is in.
func call_back() -> void:
	if state == State.HOME or state == State.BACK:
		return
	fish = null
	state = State.BACK
	_back = 0.0
	_back_from = _at


## Pulls it in by this much. True when it is in your hand again.
func wind(metres: float, hold: Vector3) -> bool:
	_hold = hold
	if state not in [State.ADRIFT, State.STUCK]:
		return false
	state = State.ADRIFT
	var to := hold - tail()
	if to.length() < 0.7:
		call_back()
		return true
	_stayed = 0.0
	var way := to.normalized()
	# the end of the shaft comes first
	_at.basis = _at.basis.slerp(Basis.looking_at(-way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT), 0.12).orthonormalized()
	_at.origin += way * metres
	_keep_off_rock(way * metres)
	return false


func put_home() -> void:
	state = State.HOME
	fish = null
	hide()
	line.hide()
	came_home.emit()


## Where the line starts. Whoever holds it says so each step.
func hold_at(where: Vector3) -> void:
	_hold = where


func _show_it() -> void:
	global_transform = _at
	show()
	line.show()


func _under(p: Vector3) -> bool:
	return p.y < Sea.height_at(p.x, p.z)


# ---------------------------------------------------------------- every physics step

func _physics_process(delta: float) -> void:
	_was = _at
	_snapped = move_toward(_snapped, 0.0, delta * 3.0)
	match state:
		State.FLYING: _fly(delta)
		State.ADRIFT: _sink(delta)
		State.STUCK: _stay(delta)
		State.IN_FISH:
			if is_instance_valid(fish):
				_swung = move_toward(_swung, 1.0, delta * 2.2)
				_at = _in_the_fish(fish.place())
			else:
				shake_off()
		State.BACK:
			_back = minf(_back + delta / 0.32, 1.0)
			if _back >= 1.0:
				put_home()


## The fish turns, and the line pulls on the other end of the shaft, so it swings round in the wound until it points at you.
func _in_the_fish(where: Transform3D) -> Transform3D:
	var t := (where * _in_fish).orthonormalized()
	var z := t.basis.z.lerp(t.origin.direction_to(_hold), 0.85 * smoothstep(0.0, 1.0, _swung))
	if z.length() < 0.1:
		return t
	z = z.normalized()
	return Transform3D(Basis.looking_at(-z, Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT), t.origin)


func _fly(delta: float) -> void:
	var wet := _under(_at.origin)
	if wet != _wet:
		_wet = wet
		if wet: # it goes in
			_speed *= 0.86
			Bits.splash(self, _at.origin, 0.5)
			WorldSounds.play_at(&"splash_small", _at.origin, -13.0, 1.2)
	if wet:
		_speed *= exp(-drag * delta)
	_speed.y -= (SINKS if wet else FALLS) * delta
	var from := _at.origin
	var to := from + _speed * delta
	if _run_into(from, to):
		return
	_at.origin = to
	if wet and to.distance_to(_air_from) > 1.5:
		SpearBits.bubbles(self, _air_from, to, 5 if comes_back else 11)
		_air_from = to
	if _speed.length() > 1.0:
		var way := _speed.normalized()
		_at.basis = _at.basis.slerp(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT), 1.0 - exp(-14.0 * delta)).orthonormalized()
	if to.distance_to(_from) >= line_long: # the line goes tight
		_at.origin = _from + (to - _from).limit_length(line_long)
		_snapped = 1.0
		_stop(&"line")
	elif _speed.length() < 1.6:
		_stop(&"spent")


## Looks along one step for a fish, another creature, or something solid, whichever comes first. True if that was the end of it.
func _run_into(from: Vector3, to: Vector3) -> bool:
	if from.is_equal_approx(to):
		return false
	var least := from.distance_to(to)
	var solid := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1 | 2 | 16, [player.get_rid()]))
	if not solid.is_empty():
		least = from.distance_to(solid.position)
	var found: WildFish = null
	var where := {}
	for f: WildFish in get_tree().get_nodes_in_group(&"hunted"):
		var one := f.where_hit(from, to, THICK)
		if not one.is_empty() and one.far <= least:
			least = one.far
			found = f
			where = one
	var power := _speed.length() / fastest
	for n in get_tree().get_nodes_in_group(&"creatures"):
		if not n is WildFish and n.call(&"touched_by", from, from + (to - from).normalized() * least, 0.10):
			_at.origin = to
			_stop(&"creature")
			hit_other.emit(n)
			return true
	if found:
		_at.origin = where.at
		hit_fish.emit(found, where, power)
		if state == State.FLYING: # it glanced off
			_speed = Vector3.ZERO
			_stop(&"creature")
		return true
	if not solid.is_empty():
		_land(solid)
		return true
	return false


func _land(hit: Dictionary) -> void:
	var where: Vector3 = hit.position
	var way := _speed.normalized()
	var body := hit.collider as CollisionObject3D
	var sand := body != null and body.collision_layer & Player.GROUND != 0
	_at.origin = where + way * (0.16 if sand else -0.02)
	if hit.collider is Ship or (body and body.collision_layer & 2):
		_stop(&"wood")
	elif sand:
		state = State.STUCK
		_stayed = 0.0
		SpearBits.sand(self, where)
		WorldSounds.play_at(&"dig", where, -18.0, 1.5)
		missed.emit(&"sand")
	else:
		SpearBits.sparks(self, where, hit.normal)
		WorldSounds.play_at(&"spear_hit_rock", where, -7.0)
		_at.basis = _at.basis * Basis.from_euler(Vector3(randf_range(-0.2, 0.2), randf_range(-0.25, 0.25), 0.0))
		_at.origin += (hit.normal as Vector3) * 0.25
		_stop(&"rock")


func _stop(why: StringName) -> void:
	state = State.ADRIFT
	_speed = Vector3.ZERO
	_stayed = 0.0
	if why != &"creature":
		missed.emit(why)


## Hangs in the water with its line slack, and sinks point first.
func _sink(delta: float) -> void:
	_stayed += delta
	if comes_back:
		if _stayed > (0.10 if _snapped > 0.0 else 0.16):
			call_back()
		return
	var step := Vector3.DOWN * (DRIFTS_DOWN * minf(_stayed * 1.5, 1.0) if _under(_at.origin) else 6.0) * delta
	var from := _at.origin
	_at.basis = _at.basis.slerp(_at.basis.rotated(_at.basis.x, -0.6), 0.25 * delta).orthonormalized()
	var out := tail().distance_to(_hold) + step.length()
	if out > line_long + 0.5: # it hangs from the line
		step += (_hold - tail()).normalized() * (out - line_long - 0.5)
	var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.1, from + step + Vector3.DOWN * 0.03, 1 | 2 | 16, [player.get_rid()])
	if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		_at.origin += step


func _stay(delta: float) -> void:
	_stayed += delta
	if comes_back and _stayed > 0.28:
		SpearBits.sand(self, _at.origin, 0.6)
		Feel.play(player, &"line_slip", 0.5)
		call_back()


func _keep_off_rock(step: Vector3) -> void:
	var tip := _at.origin
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(tip - step, tip, 1 | 2 | 16, [player.get_rid()]))
	if not hit.is_empty():
		_at.origin = (hit.position as Vector3) + (hit.normal as Vector3) * 0.03


# ---------------------------------------------------------------- every picture

func _process(delta: float) -> void:
	if state == State.HOME:
		return
	if state == State.IN_FISH and is_instance_valid(fish):
		global_transform = _in_the_fish(fish.seen())
	elif state == State.BACK:
		var home := _hold
		var k := smoothstep(0.0, 1.0, _back)
		var way := Basis.looking_at(-player.camera.global_basis.z)
		global_transform = Transform3D(_back_from.basis.slerp(way.orthonormalized(), k), _back_from.origin.lerp(home - way.z * long * 0.55, k))
	else:
		global_transform = _was.interpolate_with(_at, Engine.get_physics_interpolation_fraction())
	var end := global_transform * Vector3(0, 0, long)
	var far := _hold.distance_to(end)
	var tight := state == State.IN_FISH and fish != null and fish.is_pulling()
	var want := 0.0 if tight or state == State.BACK else (0.10 if state == State.FLYING else 0.16)
	_loose = lerpf(_loose, want, 1.0 - exp(-8.0 * delta))
	line.draw(_hold, end, _loose * minf(far, 4.0) * 0.5, _loose, player.camera.global_position)
