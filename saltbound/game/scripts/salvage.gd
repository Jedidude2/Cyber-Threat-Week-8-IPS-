class_name Salvage
extends Node
## Puts heavy things worth raising on the sea bed, each of them once, and a new crate now and then. See heavy.gd and lift.gd.

const KEPT_AS := "salvage"
## Where each one lies: what it is, where on the map, and how it is turned in degrees. Two crates lie under the two buoys.
## A fourth number is how high it is let go, where the bed is higher than the open sea floor.
const LYING: Dictionary[StringName, Array] = {
	&"buoy": [&"salvage_crate", Vector2(28.0, -32.5), 25.0],
	&"far_buoy": [&"salvage_crate", Vector2(57.5, -116.0), 140.0],
	&"wreck": [&"engine_block", Vector2(110.0, -62.0), 62.0],
	&"hold": [&"salvage_crate", Vector2(118.0, -112.0), 200.0],
	&"reef": [&"strongbox", Vector2(102.0, 52.0), 75.0],
	&"rocks": [&"ships_anchor", Vector2(62.0, -182.0), 310.0],
	&"town": [&"strongbox", Vector2(253.8, -418.7), 94.0, -4.0], # in the container that lies off the berths of the town
	&"town_too": [&"salvage_crate", Vector2(229.0, -397.8), 40.0, -4.3],
}
const AGAIN: Array[StringName] = [&"buoy", &"far_buoy", &"hold"] ## where the sea leaves another crate
const NEXT := 900.0 ## seconds of play until it does
const UNSEEN := 45.0 ## and never within this many metres of anybody

var put: Array[StringName] = [] ## the ones that have been put there

var _until := NEXT


func _enter_tree() -> void:
	add_to_group(&"kept")


func _ready() -> void:
	_start.call_deferred() # once whatever was saved is back


func _start() -> void:
	for id in LYING:
		if not put.has(id):
			put.append(id)
			lay(id)


## Lets one down onto the bottom.
func lay(id: StringName) -> Heavy:
	var d := LYING[id]
	var at: Vector2 = d[1]
	return Loose.of(self).drop(d[0], Transform3D(Basis(Vector3.UP, deg_to_rad(d[2])), Vector3(at.x, d[3] if d.size() > 3 else SeaFloor.DOWN + 1.2, at.y))) as Heavy


func _process(delta: float) -> void:
	_until -= delta
	if _until > 0.0:
		return
	_until = 20.0
	var things := Loose.of(self).all()
	for id: StringName in AGAIN:
		var at := Vector3(LYING[id][1].x, SeaFloor.DOWN, LYING[id][1].y)
		if things.any(func(c: Carried) -> bool: return c is Heavy and c.global_position.distance_to(at) < 25.0):
			continue
		if get_tree().get_nodes_in_group(&"players").any(func(p: Player) -> bool: return p.global_position.distance_to(at) < UNSEEN):
			continue
		lay(id)
		_until = NEXT
		return


func pack() -> Dictionary:
	return {"put": put.map(func(id: StringName) -> String: return String(id)), "until": snappedf(_until, 1.0)}


func unpack(d: Dictionary) -> void:
	put.clear()
	for id: Variant in Saves.list(d, "put"):
		if id is String and LYING.has(StringName(id)):
			put.append(StringName(id))
	_until = Saves.number(d, "until", NEXT, 0.0, NEXT)
