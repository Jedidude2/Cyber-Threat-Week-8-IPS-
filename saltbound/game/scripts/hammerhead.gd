class_name Hammerhead
extends Predator
## The great hammerhead. By day it sweeps its head over the sand like a metal detector, looking for the heartbeat of a buried ray.
## It swings well clear of people, unless they smell of fish or have hurt it. Then it is fast, and it can turn on the spot.

const KEEPS_OFF := 9.0

var angry := 0.0 ## seconds left of being cross with somebody

var _hunt := Vector3.INF
var _until_hunt := 0.0


func hurt(who: Player) -> void:
	super(who)
	if state != State.AWAY and hits < int(numbers.hits):
		angry = 45.0
		_until = 4.0 # round and straight back


## Fish on your string, or in your pockets, or blood on the spear.
func _wants(who: Player) -> bool:
	return angry > 0.0 or not who.pockets.fish.is_empty() or who.pockets.goods.get(&"raw_fish", 0) >= 2


func _physics_process(delta: float) -> void:
	angry = maxf(angry - delta, 0.0)
	super(delta)


func circle(delta: float) -> void:
	if prey == null:
		_hunt_rays(delta)
		return
	var all := Dangers.of(self)
	var far := _at.distance_to(prey.global_position)
	if not _wants(prey):
		bold = 0.0
		if far < KEEPS_OFF: # shy
			_swim(_at + (_at - prey.global_position).normalized() * 8.0, 4.2, delta, 2.6)
		else:
			_hunt_rays(delta)
		return
	bold = minf(bold + delta / (6.0 if angry > 0.0 else 15.0) * (all.nerve(prey) if all else 1.0), 1.0)
	_want_hunch = smoothstep(0.55, 0.9, bold)
	go_round(prey.global_position + Vector3.UP * 0.4, lerpf(12.0, 6.0, bold), float(numbers.cruise) * 1.4, delta)
	_want_sweep = sin(_here * 2.2) * 0.25
	if bold >= 1.0 and far < 11.0 and (all == null or all.rested(prey)):
		warned.emit(prey)
		if not begin_strike(4.2):
			bold = 0.7


## Low over the bottom from place to place, head swinging. A ray it finds has to run for it.
func _hunt_rays(delta: float) -> void:
	_until_hunt -= delta
	if not _hunt.is_finite() or _until_hunt <= 0.0 or Vector2(_hunt.x - _at.x, _hunt.z - _at.z).length() < 2.5:
		_until_hunt = 9.0
		var middle := prey.global_position if prey else _at
		var a := randf() * TAU
		_hunt = middle + Vector3(cos(a), 0, sin(a)) * randf_range(13.0, 22.0)
		_hunt.y = _ground_at(_hunt) + 1.15
		for r: Node3D in get_tree().get_nodes_in_group(&"rays"):
			if r.global_position.distance_to(_at) < 26.0:
				_hunt = r.global_position + Vector3.UP * 0.9
	_want_sweep = sin(_here * 2.6) * 0.42
	_swim(_hunt, numbers.cruise, delta, 1.3)


func reached(who: Player) -> void:
	angry = 0.0
	super(who)
