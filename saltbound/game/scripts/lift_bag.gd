class_name LiftBag
extends Area3D
## A lift bag that is tied to something heavy. It stands up in the water over it, limp at first and round when it is full.
## Whatever you do to the bag you do to the thing it is tied to. See lift.gd.

var lift: Lift = null
var which := 0 ## the first one tied on, or the second
var air := 0.0 ## 0 is empty and 1 is full

var _seen := 0.0 # how full it looks. That comes a little after
var _clock := 0.0
var _lean := Vector2.ZERO
var _was := Vector3.ZERO

@onready var cloth: Node3D = $Cloth
@onready var ropes: Node3D = $Ropes


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_seen = air
	_clock = randf() * 20.0
	_follow(0.0)


func usable(who: Player) -> bool:
	return who.carrying == null and lift.prompt(who) != ""


func prompt(who: Player) -> String:
	return lift.prompt(who)


func use(who: Player) -> void:
	lift.use(who)


func _process(delta: float) -> void:
	_clock += delta
	_seen = lerpf(_seen, air, 1.0 - exp(-5.0 * delta))
	_follow(delta)


func _follow(delta: float) -> void:
	if not is_instance_valid(lift) or not lift.is_inside_tree():
		return
	var at := lift.thing.get_global_transform_interpolated() * lift.tie
	var speed := (at - _was) / delta if delta > 0.0 else Vector3.ZERO
	_was = at
	# It trails behind as it is towed, sways, and leans out of the way of the other bag.
	_lean = _lean.lerp(Vector2(-speed.x, -speed.z).limit_length(2.5) * 0.10, 1.0 - exp(-3.0 * delta))
	var limp := 1.0 - _seen
	var apart := 0.20 * (1 if which == 0 else -1) if lift.bags.size() > 1 else 0.0
	var up := Vector3(_lean.x + apart + sin(_clock * 0.9) * (0.03 + 0.10 * limp), 1.0, _lean.y + cos(_clock * 0.7) * (0.03 + 0.10 * limp)).normalized()
	var side := up.cross(Vector3.BACK).normalized()
	global_transform = Transform3D(Basis(side, up, side.cross(up)), at)
	var wide := lerpf(0.20, 1.0, sqrt(clampf(_seen, 0.0, 1.0))) * (1.0 + 0.015 * sin(_clock * 2.3))
	cloth.scale = Vector3(wide * (1.0 + 0.10 * limp * sin(_clock * 1.7)), lerpf(0.80, 1.0, _seen), wide)
	ropes.scale = cloth.scale.lerp(Vector3.ONE, 0.12) # they hang from its rim
