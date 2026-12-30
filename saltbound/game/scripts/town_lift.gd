class_name TownLift
extends AnimatableBody3D
## The goods lift that hangs from the first crane of Container Town: from the market to the deck, and on to the bridge once
## Ines Marrow will see you. Its origin is the floor of the cage. It takes whoever stands in it along, exactly.

const TOP_SPEED := 2.6 ## metres a second
const GETS_GOING := 1.6 ## metres a second, gained in each second
const HALF := 1.55 ## metres from the middle to the edge of the cage

@export var stops: PackedFloat32Array = PackedFloat32Array([0.95, 8.7, 24.3])
@export var gates: Array[Node3D] = [] ## which side opens at each stop
@export var cables: Node3D
@export var hangs_from := 38.0 ## how high the end of the crane is

var stop := 0 ## where it is, or where it was last
var going := -1 ## the stop it is on its way to, or -1

var _speed := 0.0
var _wait := 0.0
var _said := 0.0
var _hum: AudioStreamPlayer3D = null


func _ready() -> void:
	sync_to_physics = false
	process_physics_priority = -90 # after the ships, before the people
	position.y = stops[stop]
	_set_gates()
	_draw_cables()


func is_moving() -> bool:
	return going >= 0


func can_go_to(which: int) -> bool:
	if which < 0 or which >= stops.size():
		return false
	var town := Town.of(self)
	return which < 2 or (town != null and town.lets_you_up())


func go_to(which: int) -> void:
	if going >= 0 or which == stop or not can_go_to(which):
		return
	going = which
	_wait = 0.5
	_set_gates()
	WorldSounds.play_at(&"lift_bell", global_position + Vector3.UP * 2.0, -10.0)


func _physics_process(delta: float) -> void:
	if going < 0:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	if _hum == null:
		_hum = WorldSounds.loop(&"crane_motor", self, -18.0, 5.0, 60.0)
	var left := stops[going] - position.y
	if left < 0.0 and _somebody_is_under():
		_speed = 0.0
		return
	var fastest := minf(TOP_SPEED, sqrt(2.0 * GETS_GOING * absf(left)) + 0.06)
	_speed = minf(_speed + GETS_GOING * delta, fastest)
	var step := signf(left) * minf(_speed * delta, absf(left))
	var riders := aboard()
	position.y += step
	for who in riders:
		who.global_position.y += step
	_draw_cables()
	if absf(stops[going] - position.y) < 0.0005:
		position.y = stops[going]
		stop = going
		going = -1
		_speed = 0.0
		_set_gates()
		WorldSounds.play_at(&"crane_stop", global_position, -8.0)
		if _hum:
			_hum.queue_free()
			_hum = null


## Everybody in the cage.
func aboard() -> Array[Player]:
	var out: Array[Player] = []
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		var p := to_local(who.global_position)
		if absf(p.x) < HALF + 0.1 and absf(p.z) < HALF + 0.1 and p.y > -0.3 and p.y < 2.6:
			out.append(who)
	return out


func _somebody_is_under() -> bool:
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		var p := to_local(who.global_position)
		if absf(p.x) < HALF + 0.3 and absf(p.z) < HALF + 0.3 and p.y < -0.3 and p.y > -2.3:
			_said -= get_physics_process_delta_time()
			if _said <= 0.0:
				_said = 3.0
				who.say("The lift is right above you. Step away", 2.5)
			return true
	return false


## Only the side that leads somewhere is open, and only while it stands still.
func _set_gates() -> void:
	for i in gates.size():
		var open := going < 0 and i == stop
		gates[i].position.y = -1.02 if open else 0.0
		for s in gates[i].find_children("*", "CollisionShape3D", true, false):
			(s as CollisionShape3D).set_deferred(&"disabled", open)


func _draw_cables() -> void:
	if cables:
		cables.scale.y = maxf(hangs_from - position.y - cables.position.y, 0.1)
