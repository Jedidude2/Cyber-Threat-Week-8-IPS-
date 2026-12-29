class_name Ship
extends AnimatableBody3D
## Something that floats and can be walked on. It rides the waves and carries whoever is aboard.
##
## The deck is at height 0 in this scene. Everything you add as a child moves with it.
## What it is made of is the business of its Deck. This script makes any shape of deck float.

@export var deck: Deck
@export var ride_height := 0.42 ## how high the deck sits above the water
@export var bounce := 4.6 ## how quickly it follows the water. Lower feels heavier
@export var swing := 1.0 ## how much it wanders about its anchor

var _home := Vector2.ZERO
var _home_yaw := 0.0
var _before := Transform3D.IDENTITY
var _height := 0.0
var _height_speed := 0.0
var _tilt := Vector2.ZERO # x leans the right side up, y leans the stern up
var _tilt_speed := Vector2.ZERO
var _load := Vector3.ZERO # weight aboard: x and z are where, y is how much
var _clock := 0.0
var _middle := Vector2.ZERO # the centre of the deck, which is the point that rises, falls and leans


func _ready() -> void:
	sync_to_physics = false
	process_physics_priority = -100 # after the sea, before the people
	deck.start(self)
	_home = Vector2(global_position.x, global_position.z)
	_home_yaw = global_rotation.y
	_height = Sea.height_at(_home.x, _home.y) + ride_height
	_place(0.0)
	_before = global_transform
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_before = global_transform
	_clock += delta
	_place(delta)


## Where a point on the ship ends up after this step. This is what keeps your feet planted.
func carry(point: Vector3) -> Vector3:
	return global_transform * (_before.affine_inverse() * point)


## How far the deck below this point slid sideways in this step. Keeps you over the same spot when you jump, however much it leans.
func slide(point: Vector3) -> Vector3:
	var on_deck := _before.affine_inverse() * point
	on_deck.y = 0.0
	var moved := global_transform * on_deck - _before * on_deck
	return Vector3(moved.x, 0.0, moved.z)


## How fast a point on the ship is moving, in metres a second.
func velocity_at(point: Vector3) -> Vector3:
	return (carry(point) - point) * Engine.physics_ticks_per_second


## Is this point over the deck?
func is_over_deck(point: Vector3) -> bool:
	var p := to_local(point)
	return p.y > -0.35 and p.y < 5.0 and deck.covers(p, 0.35)


## The deck has a new shape, so it floats about a new middle. Carry the movement over so that nothing jumps.
func deck_changed() -> void:
	var step := deck.middle - _middle
	_middle = deck.middle
	_height += _tilt.dot(step)
	_height_speed += _tilt_speed.dot(step)


## People and cargo lean the deck a little. Call this every physics step.
func add_weight(point: Vector3, kilos: float) -> void:
	var p := to_local(point)
	_load += Vector3(p.x - _middle.x, 1.0, p.z - _middle.y) * kilos


## A thump, like someone landing from a jump.
func thump(point: Vector3, speed: float) -> void:
	var p := to_local(point)
	var share := 9.0 / (deck.half.x * deck.half.y * 4.0) # a big deck hardly notices
	_height_speed -= speed * 0.055 * share
	_tilt_speed -= (Vector2(p.x, p.z) - _middle) * speed * 0.006 * share


## The way the ship points as drawn on screen this frame.
func smooth_yaw() -> float:
	return get_global_transform_interpolated().basis.get_euler().y


func _place(delta: float) -> void:
	var t := _clock * swing
	var spot := _home + Vector2(sin(t * 0.23) * 0.32 + sin(t * 0.61) * 0.10, cos(t * 0.19) * 0.36) * swing
	var yaw := _home_yaw + (sin(t * 0.13) * 0.055 + sin(t * 0.071 + 1.3) * 0.035) * swing

	# Read the water at nine places under the hull and find the best flat fit.
	var turn := Basis(Vector3.UP, yaw)
	var mid := Vector3(_middle.x, 0.0, _middle.y)
	var out := deck.half * 0.8
	var mean := 0.0
	var lean := Vector2.ZERO
	for ix: int in [-1, 0, 1]:
		for iz: int in [-1, 0, 1]:
			var p := turn * (mid + Vector3(ix * out.x, 0.0, iz * out.y))
			var h := Sea.height_at(spot.x + p.x, spot.y + p.z)
			mean += h / 9.0
			lean += Vector2(ix * h, iz * h)
	lean /= out * 6.0

	# Weight pushes its own corner down.
	var area := deck.half.x * deck.half.y * 4.0
	var want_height := mean + ride_height - _load.y / (area * 420.0)
	var want_tilt := lean - Vector2(_load.x, _load.z) / (area * 380.0 * maxf(area / 20.0, 1.0))
	_load = Vector3.ZERO

	if delta <= 0.0:
		_height = want_height
		_tilt = want_tilt
	else:
		# A spring that settles without ringing.
		_height_speed += ((want_height - _height) * bounce * bounce - _height_speed * bounce * 2.0 * 0.85) * delta
		_height += _height_speed * delta
		_tilt_speed += ((want_tilt - _tilt) * bounce * bounce - _tilt_speed * bounce * 2.0 * 0.85) * delta
		_tilt += _tilt_speed * delta

	var lean_basis := Basis(Vector3.RIGHT, -atan(_tilt.y)) * Basis(Vector3.BACK, atan(_tilt.x))
	var stance := turn * lean_basis
	var centre := Vector3(spot.x, 0.0, spot.y) + turn * mid
	centre.y = _height
	global_transform = Transform3D(stance, centre - stance * mid)
