class_name Wreck
extends Node3D
## The freighter Cormorant, and what can be done aboard her.
##
## A fat yellow cable runs from the generator in the shed on her stern deck to the door of the bridge, and it is broken in three
## places. Lamps light up along it as far as the power gets, so they always lead to the next thing that is wrong. Mend all three
## and the door opens. Then the ship shifts: wreckage drops across the way from the engine room into the hold, and the hatch
## over the hold slides away and leaves a quicker way up. No room ever has only one way out.
##
## workshop/build/wreck.gd puts it together. Where everything is comes from tools/wreck_rooms.py and tools/wreck_gear.py.

signal mended(which: int)
signal opened_up

enum Break { PLUG, SWITCH, FUSE }

const KEPT_AS := "wreck"
const RUNS_AT := 12.0 ## metres of cable a second
const FULL := 1.03 ## a little past the end of the cable, so that the last lamp is lit for sure
const NEAR := 60.0 ## anyone this close feels her move

@export var cable := 98.0 ## how long it is, in metres
@export var ends := PackedFloat32Array() ## where each stretch stops, 0 to 1 along the cable
@export var lamps := PackedVector4Array() ## each lamp: where it is on the stern, and how far along the cable
@export var paints: Array[ShaderMaterial] = [] ## everything that shows the light of the lamps
@export var fallen := Transform3D.IDENTITY ## where the torn piece of deck ends up
@export var fuse_at := Transform3D.IDENTITY ## where the spare fuse lies

var running := false
var fixed: Array[bool] = [false, false, false]
var door_open := false
var shifted := false
var taken: Array[String] = [] ## lockers and boxes that have been emptied, and the torch and the plans
var power := 0.0 ## how far the light has come along the cable

var _sent := -1.0
var _shift_clock := -1.0
var _until_look := 1.0
var _until_greet := 0.5
var _been_in: Array[Player] = []

@onready var stern: Node3D = $Stern
@onready var bow: Node3D = $Bow
@onready var _fall: Node3D = $Stern/Fall
@onready var _hatch: Node3D = $Stern/Hatch
@onready var _door: Node3D = $Stern/DoorPart
@onready var _plug: WreckPlug = get_node_or_null(^"Plug")


static func of(node: Node) -> Wreck:
	return node.get_tree().get_first_node_in_group(&"wreck") as Wreck


func _enter_tree() -> void:
	add_to_group(&"wreck")
	add_to_group(&"kept")


func _ready() -> void:
	_set_paint(&"opened", 0.0)
	_show_power(true)
	_lie_down(false)
	_plug.stern = stern


# ---------------------------------------------------------------- power

## How far the power can get as things are now.
func reach() -> float:
	if not running:
		return 0.0
	for i in 3:
		if not fixed[i]:
			return ends[i]
	return FULL


## Where the lamps stop: the first break that is left, or 3 when there is none.
func next_break() -> int:
	return fixed.find(false) if fixed.has(false) else 3


func has_power(which: int) -> bool:
	return running and which <= next_break()


func start_engine() -> void:
	running = true
	keep()


func mend(which: Break) -> void:
	if fixed[which]:
		return
	fixed[which] = true
	mended.emit(which)
	keep()


func _process(delta: float) -> void:
	var goal := reach()
	if power != goal:
		var before := power
		power = move_toward(power, goal, delta * RUNS_AT / cable * (4.0 if goal < power else 1.0))
		if power > before:
			for l in lamps:
				if l.w > before and l.w <= power:
					WorldSounds.play_at(&"switch", stern.global_transform * Vector3(l.x, l.y, l.z), -17.0, 1.35)
		_show_power()
	if running and power >= FULL and not door_open:
		_open_door()
	if _shift_clock >= 0.0:
		_shift(delta)
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 3.0
		_look_for_the_fuse()
	_until_greet -= delta
	if _until_greet <= 0.0:
		_until_greet = 0.5
		for p: Player in get_tree().get_nodes_in_group(&"players"):
			if not _been_in.has(p) and below_deck(p.camera.global_position):
				_been_in.append(p)
				Goals.tell(p, &"wreck")


## Whether that spot is in one of the rooms under her deck.
func below_deck(at: Vector3) -> bool:
	var p := stern.global_transform.affine_inverse() * at
	return absf(p.x) < 5.3 and p.y > 1.0 and p.y < 9.8 and p.z < -5.6 and p.z > -37.0


## There is always a fuse to be found, whatever anybody did with the last one.
func _look_for_the_fuse() -> void:
	if fixed[Break.FUSE]:
		return
	var loose := Loose.of(self)
	if loose == null:
		return
	for thing in loose.all():
		if thing is WreckFuse:
			var at := thing.global_position
			var near := get_tree().get_nodes_in_group(&"players").any(func(p: Player) -> bool: return p.global_position.distance_to(at) < 30.0)
			if near or (at.distance_to(global_position) < NEAR and at.y > -11.3):
				return
			thing.queue_free() # nobody will find it there. There is another one in the box
	var one := loose.drop(&"wreck_fuse", stern.global_transform * fuse_at) as Find
	one.lie_here(stern.global_transform * fuse_at)


func _show_power(all := false) -> void:
	if all or absf(power - _sent) > 0.0004:
		_sent = power
		_set_paint(&"power", power)


func _set_paint(dial: StringName, to: float) -> void:
	for m in paints:
		m.set_shader_parameter(dial, to)


# ---------------------------------------------------------------- the end of it

func _open_door() -> void:
	door_open = true
	opened_up.emit()
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		Goals.tell(p, &"power")
	WorldSounds.play_at(&"power_on", _door.global_position, -6.0)
	WorldSounds.play_at(&"metal_door", _door.global_position, 0.0, 0.75)
	var t := create_tween()
	t.tween_interval(0.35)
	t.tween_property(_door, ^"rotation_degrees:y", 102.0, 2.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	keep()
	if not shifted:
		shifted = true
		_shift_clock = 0.0


## She groans, and everything moves at once. The torn deck waits until nobody is under it.
func _shift(delta: float) -> void:
	var was := _shift_clock
	_shift_clock += delta
	if was < 1.0 and _shift_clock >= 1.0:
		_everyone_feels(0.55, &"growl")
		WorldSounds.play_at(&"metal_groan", stern.global_transform * Vector3(0, 6, -21), 2.0, 0.8)
	if was < 2.4 and _shift_clock >= 2.4:
		if _somebody_under():
			_shift_clock = was # hold it there
			return
		_everyone_feels(0.9, &"thud")
		WorldSounds.play_at(&"metal_groan", stern.global_transform * Vector3(0, 8, -27), 4.0, 0.65)
		var t := create_tween()
		t.tween_property(_fall, ^"transform", fallen, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(_landed)
		_slide_hatch(true)


func _landed() -> void:
	_everyone_feels(1.0, &"thud")
	WorldSounds.play_at(&"metal_door", _fall.global_position, 4.0, 0.6)
	_solid(_fall, true)
	for i in 5:
		Bits.splinters(self, _fall.global_position + Vector3(randf_range(-1, 1), randf_range(-1, 0.5), randf_range(-1, 1)), 0.8)


func _slide_hatch(moving: bool) -> void:
	_solid(stern.get_node(^"HatchSolid"), false)
	var aside := Transform3D(Basis(Vector3.BACK, deg_to_rad(4.0)), Vector3(-3.2, 0.25, 0.8)) # both turn about her keel
	var over := Transform3D(Basis(Vector3.BACK, deg_to_rad(74.0)), Vector3(-0.3, 0.7, 1.8)) # down her side, onto the sand
	if not moving:
		_hatch.transform = over
		_set_paint(&"opened", 1.0)
		return
	var t := create_tween()
	t.tween_property(_hatch, ^"transform", aside, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(_hatch, ^"transform", over, 2.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	create_tween().tween_method(func(v: float) -> void: _set_paint(&"opened", v), 0.0, 1.0, 1.8)


func _lie_down(down: bool) -> void:
	if down:
		_fall.transform = fallen
		_slide_hatch(false)
	_solid(_fall, down)


static func _solid(n: Node, on: bool) -> void:
	for s in n.find_children("*", "CollisionShape3D", true, false):
		(s as CollisionShape3D).set_deferred(&"disabled", not on)


func _somebody_under() -> bool:
	var home := stern.global_transform * fallen
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var at := home.affine_inverse() * (p.global_position + Vector3.UP * 0.7)
		if absf(at.x) < 2.2 and absf(at.y) < 2.4 and absf(at.z) < 1.5:
			return true
	return false


func _everyone_feels(how: float, pattern: StringName) -> void:
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var far := p.global_position.distance_to(global_position)
		if far < NEAR:
			p.shake(how * (1.0 - far / NEAR * 0.6))
			Feel.play(p, pattern, how)


# ---------------------------------------------------------------- saving

## Something changed that must not be lost.
func keep() -> void:
	var world := get_tree().current_scene as World
	if world and world.saves:
		world.saves.soon()


func pack() -> Dictionary:
	return {"running": running, "fixed": fixed.duplicate(), "open": door_open, "taken": taken.duplicate()}


func unpack(d: Dictionary) -> void:
	running = Saves.yes(d, "running")
	var list := Saves.list(d, "fixed")
	for i in 3:
		fixed[i] = i < list.size() and list[i] is bool and list[i]
	taken.clear()
	for t: Variant in Saves.list(d, "taken"):
		if t is String and not taken.has(t):
			taken.append(t)
	power = reach()
	door_open = running and power >= FULL
	shifted = door_open
	_shift_clock = -1.0
	_door.rotation_degrees.y = 102.0 if door_open else 0.0
	if shifted:
		_lie_down(true)
	if fixed[Break.PLUG] and is_instance_valid(_plug):
		_plug.queue_free()
	_show_power(true)
	get_tree().call_group(&"wreck_things", &"catch_up")
