class_name LongSaw
extends Carried
## The saw of a saw bench. Taking hold of it puts both your hands on it and you in front of the bench. Click for one stroke,
## or hold the button to keep going. Walk off, or press the other button, and you let go.

const EACH_WAY := 0.34 ## seconds for one pull or push
const FAR := 0.17 ## metres the saw goes to each side
const STAND := Vector3(0.0, 0.0, 0.22) ## where you stand, on the same floor piece
const HANDLES: Array[Vector3] = [Vector3(0.24, 0.180, 0.115), Vector3(-0.24, 0.180, 0.115)]

var bench: SawBench = null

var _way := 1.0 # which side it goes to next
var _k := 1.0 # 0 to 1, how far through this pull or push
var _more := 0
var _leaving := 0.0


func _ready() -> void:
	super()
	remove_from_group(&"loose") # it belongs to the bench and is never by itself
	state = State.HELD
	freeze = true
	collision_layer = 0
	collision_mask = 0
	slows = 0.9
	process_priority = 9 # after the camera, and before the hands


func usable(_who: Player) -> bool:
	return false


func pack() -> Dictionary:
	return {}


func grips() -> Array[StringName]:
	return [&"hold", &"hold"]


func pose() -> Array[Transform3D]:
	if holder == null:
		return [Hands.AWAY, Hands.AWAY]
	var eyes := holder.camera.global_transform.affine_inverse() * get_global_transform_interpolated().orthonormalized()
	return [eyes * Transform3D(Basis.IDENTITY, HANDLES[0]), eyes * Transform3D(Basis.IDENTITY, HANDLES[1])]


func words(who: Player) -> String:
	return "[%s]  saw      [%s]  let go" % [who.controls.button_name(&"use_tool"), who.controls.button_name(&"aim")]


## The button, once: there and back.
func used(_who: Player) -> void:
	_more = maxi(_more, 1 if _k < 1.0 else 2)


func taken(who: Player) -> void:
	holder = who
	_more = 0
	_k = 1.0
	_way = 1.0
	_leaving = 0.0


## Letting go of it leaves it in the cut.
func let_go(_at: Transform3D, _speed: Vector3) -> void:
	holder = null
	if is_instance_valid(bench):
		bench.let_go_of_saw()


## Your hands go exactly where the handles go. hands.gd by itself would follow them a little late.
func _process(_delta: float) -> void:
	if holder and is_instance_valid(holder) and holder.hands.shows(&"load"):
		var sway := holder.hands.transform.affine_inverse()
		var hold := pose()
		holder.hands.right.transform = sway * hold[0]
		holder.hands.left.transform = sway * hold[1]


func _physics_process(delta: float) -> void:
	if holder == null:
		return
	if not is_instance_valid(holder) or holder.carrying != self:
		holder = null
		bench.let_go_of_saw()
		return
	# you stand in front of it, whatever the sea does
	var spot := bench.to_global(STAND)
	var off := spot - holder.global_position
	off.y = 0.0
	_leaving = _leaving + delta if holder.controls.move().length() > 0.6 else 0.0
	if _leaving > 0.25 or off.length() > 2.6 or not bench.has_log or bench.is_queued_for_deletion():
		holder.put_down()
		return
	holder.velocity.x = off.x * 7.0
	holder.velocity.z = off.z * 7.0
	if off.length() > 0.03:
		holder.move_and_collide(off * minf(delta * 7.0, 1.0))
	if _k >= 1.0 and (_more > 0 or holder.controls.held(&"use_tool")):
		_k = 0.0
		_way = -_way
		_more = maxi(_more - 1, 0)
		WorldSounds.play_at(&"saw", global_position, -9.0, 1.05 if _way > 0.0 else 0.97)
	if _k < 1.0:
		_k = minf(_k + delta / EACH_WAY, 1.0)
		Feel.hold(holder, &"saw", 0.75, _k * PI)
		if _k >= 1.0:
			bench.sawn(holder)
			if holder == null:
				return
	var blade := bench.blade()
	position = blade + Vector3((-cos(_k * PI) * _way) * FAR, 0.0, 0.0)
