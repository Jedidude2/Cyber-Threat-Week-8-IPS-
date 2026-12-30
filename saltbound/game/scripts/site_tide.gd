class_name SiteTide
extends Node3D
## The vanishing sandbar. All of it goes up and down with a slow tide of its own: bare sand for a few hours round eleven in the
## morning and eleven at night, and nothing but pale water and the bones of a ship in between.

const LOW_AT := 11.0 ## the hour when the most of it is dry. Twelve hours later again
const LIFTS := 1.75 ## metres between the highest and the lowest
const BARE := 0.42 ## with this part of the tide out there is sand to stand on
const LEAVES: Array[StringName] = [&"old_coin", &"shark_tooth", &"old_coin", &"medal", &"shark_tooth", &"gold_ring"] ## what an ebb can leave behind
const SPOTS := 6

var out := 0.0 ## 1 with all of it dry, 0 at high water

var _until := 0.0
var _left_for := -1 # the ebb that has left its things already
var _lying: Array[SmallFind] = []

@onready var bar: Node3D = $Bar


## How far the tide is out at this hour, 0 to 1. It stays out for a while and then comes back quickly.
static func out_at(hour: float) -> float:
	var t := cos((hour - LOW_AT) / 12.0 * TAU) * 0.5 + 0.5
	return smoothstep(0.12, 0.78, t)


## Is there sand to stand on at this hour?
static func is_bare(hour: float) -> bool:
	return out_at(hour) > BARE


## Hours until there is.
static func hours_until_bare(hour: float) -> float:
	var h := 0.0
	while h < 12.0 and not is_bare(hour + h):
		h += 0.25
	return h


func _ready() -> void:
	_go()
	var sites := Sites.of(self)
	if sites:
		sites.carried_on.connect(func() -> void:
			if sites.washed_on == _left_for: # somebody has been here since the last ebb
				for f in _lying:
					if is_instance_valid(f):
						f.queue_free())


func _physics_process(delta: float) -> void:
	_until -= delta
	if _until <= 0.0:
		_until = 0.1
		_go()


func _go() -> void:
	out = out_at(Weather.hour)
	position.y = lerpf(-LIFTS, 0.0, out)
	if out > 0.75 and _ebb() != _left_for:
		_wash_up()


## Every ebb has a number of its own, two for each day.
static func _ebb() -> int:
	return floori((Weather.day * 24.0 + Weather.hour - 5.0) / 12.0)


## Each ebb leaves two small things on the sand, until somebody has been there.
func _wash_up() -> void:
	_left_for = _ebb()
	for f in _lying:
		if is_instance_valid(f):
			f.queue_free()
	_lying.clear()
	var sites := Sites.of(self)
	if sites == null or sites.washed_on == _left_for:
		return
	var luck := RandomNumberGenerator.new()
	luck.seed = _left_for * 7919 + 5
	var first := luck.randi() % SPOTS
	for i in 2:
		var spot := bar.find_child("Wash%d" % ((first + i * (1 + luck.randi() % (SPOTS - 1))) % SPOTS + 1), true, false) as Node3D
		var f := (load("res://scenes/treasure/find_%s.tscn" % LEAVES[luck.randi() % LEAVES.size()]) as PackedScene).instantiate() as SmallFind
		spot.add_child(f)
		_lying.append(f)
		f.tree_exiting.connect(func() -> void:
			if f._gone and is_instance_valid(sites):
				sites.washed_on = _left_for)
