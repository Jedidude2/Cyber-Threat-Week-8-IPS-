class_name Wires
extends Node3D
## A box with three torn wires. Pick one up on the left and join it to the one on the right that looks the same. Each has its own
## colour and its own stripes. The wrong two give you a spark.

signal finished(who: Player)

const CALLED: Array[String] = ["red", "blue, striped", "yellow, ringed"]

var asks := Callable()
var is_open := true
var joined: Array[bool] = [false, false, false]
var picked := {} ## who has which wire in their fingers

@onready var left: Array[Node] = [$L1, $L2, $L3]
@onready var right: Array[Node] = [$R1, $R2, $R3]
@onready var done: Array[Node] = [$J1, $J2, $J3]


static func make(home: Node, where: Transform3D, luck_seed: int) -> Wires:
	var w := (load("res://scenes/jobs/wires.tscn") as PackedScene).instantiate() as Wires
	home.add_child(w)
	w.global_transform = where
	w.shuffle(luck_seed)
	return w


## Puts the ends on the right in another order.
func shuffle(luck_seed: int) -> void:
	var orders := [[1, 2, 0], [2, 0, 1], [0, 2, 1], [2, 1, 0], [1, 0, 2]]
	var order: Array = orders[absi(luck_seed) % orders.size()]
	for i in 3:
		(right[i] as Node3D).position.y = 0.09 - 0.09 * order[i]
	for i in 3:
		_stretch(i)


## The wire from its left end to its right end, once they are joined.
func _stretch(i: int) -> void:
	var a := (left[i] as Node3D).position + Vector3(0.055, 0, 0)
	var b := (right[i] as Node3D).position - Vector3(0.055, 0, 0)
	var j := done[i] as Node3D
	j.position = (a + b) * 0.5
	j.rotation.z = atan2(b.y - a.y, b.x - a.x)
	j.scale.x = a.distance_to(b)
	j.visible = joined[i]


func is_done() -> bool:
	return joined[0] and joined[1] and joined[2]


func usable_end(which: int, on_right: bool, who: Player) -> bool:
	return is_open and not joined[which] and who.carrying == null and (not on_right or picked.has(who))


func prompt_end(which: int, on_right: bool, who: Player) -> String:
	var why := str(asks.call(who)) if asks.is_valid() else ""
	if why != "":
		return why
	return ("Join it to this one: %s" if on_right else "Pick up the wire: %s") % CALLED[which]


func use_end(which: int, on_right: bool, who: Player) -> void:
	if asks.is_valid() and str(asks.call(who)) != "":
		who.sounds.play("cant", -16.0)
		return
	if not on_right:
		picked[who] = which
		who.sounds.play("tick", -12.0)
		Feel.play(who, &"tap", 0.8)
		return
	var had: int = picked[who]
	picked.erase(who)
	var at := (right[which] as Node3D).global_position
	if had != which:
		WorldSounds.play_at(&"spark", at, -4.0)
		Feel.play(who, &"sting", 0.7)
		who.shake(0.25)
		who.say("Not that one", 1.6)
		return
	joined[which] = true
	_stretch(which)
	WorldSounds.play_at(&"switch", at, -8.0, 1.3)
	Feel.play(who, &"latch", 0.8)
	if is_done():
		who.sounds.play("done", -12.0)
		finished.emit(who)


func pack() -> Dictionary:
	return {"joined": joined.duplicate()}


func unpack(d: Dictionary) -> void:
	var list := Saves.list(d, "joined")
	for i in 3:
		joined[i] = i < list.size() and list[i] is bool and list[i]
		_stretch(i)
