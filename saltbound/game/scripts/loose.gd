class_name Loose
extends Node3D
## Looks after every big thing lying about in the world, and saves them. See carried.gd.
## Make one with  Loose.of(node).drop(&"log", where, speed)

const KEPT_AS := "loose"
const MOST := 60 ## more than this and the oldest one that nobody can see goes


static func of(node: Node) -> Loose:
	return node.get_tree().get_first_node_in_group(&"loose_home") as Loose


func _enter_tree() -> void:
	add_to_group(&"loose_home")
	add_to_group(&"kept")


## A new one, falling from here.
func drop(kind: StringName, at: Transform3D, speed := Vector3.ZERO, holds := {}) -> Carried:
	var thing: Carried = (load("res://scenes/loose/%s.tscn" % kind) as PackedScene).instantiate()
	thing.kind = kind
	add_child(thing)
	thing.unpack(holds)
	thing.let_go(at, speed)
	_thin_out()
	return thing


func all() -> Array[Carried]:
	var out: Array[Carried] = []
	for n in get_tree().get_nodes_in_group(&"loose"):
		if n is Carried and not n.is_queued_for_deletion():
			out.append(n as Carried)
	return out


func _thin_out() -> void:
	var every := all()
	if every.size() <= MOST:
		return
	for thing in every:
		if thing.state == Carried.State.LOOSE and not thing.precious and not _in_sight(thing.global_position):
			thing.queue_free()
			return


func _in_sight(at: Vector3) -> bool:
	return get_tree().get_nodes_in_group(&"players").any(func(p: Player) -> bool: return p.global_position.distance_to(at) < 45.0)


static func _numbers(t: Transform3D) -> Array:
	var turned := t.basis.get_euler()
	return [t.origin.x, t.origin.y, t.origin.z, turned.x, turned.y, turned.z].map(func(n: float) -> float: return snappedf(n, 0.001))


static func _place(from: Array, reach: float) -> Transform3D:
	var n: Array[float] = []
	for i in 6:
		var v: Variant = from[i] if i < from.size() else 0.0
		n.append(clampf(float(v), -reach, reach) if (v is float or v is int) and is_finite(v) else 0.0)
	return Transform3D(Basis.from_euler(Vector3(n[3], n[4], n[5])), Vector3(n[0], n[1], n[2]))


func pack() -> Dictionary:
	var out := []
	for thing in all():
		if thing is WaterFilter: # supply_run.gd saves that one
			continue
		var at := thing.global_transform
		if thing.state == Carried.State.HELD: # it is saved lying at the feet of whoever has it
			at = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), thing.holder.global_position + Vector3.UP * 0.4)
			if thing.holder.ship and not thing.holder.ship is Plot and not thing.holder.ship is AdriftBoat:
				out.append({"kind": String(thing.kind), "aboard": true, "at": _numbers(thing.holder.ship.global_transform.affine_inverse() * at), "holds": thing.pack()})
				continue
		if thing.aboard and not thing.get_parent() is Plot and not thing.aboard is AdriftBoat: # on the floor of a house or in somebody's boat it is saved by where it is in the world
			out.append({"kind": String(thing.kind), "aboard": true, "at": _numbers(thing.transform), "holds": thing.pack()})
			if thing.lashed:
				out[-1].lashed = true
		else:
			out.append({"kind": String(thing.kind), "at": _numbers(at), "holds": thing.pack()})
	return {"things": out}


func unpack(d: Dictionary) -> void:
	for thing in all():
		thing.queue_free()
	var ship := Drift.of(self).ship
	for one: Variant in Saves.list(d, "things").slice(0, MOST * 2):
		if not one is Dictionary:
			continue
		var kind := Saves.word(one, "kind")
		if not kind.is_valid_filename() or not ResourceLoader.exists("res://scenes/loose/%s.tscn" % kind):
			continue
		var at := _place(Saves.list(one, "at"), 900.0)
		if Saves.yes(one, "aboard"):
			var thing := drop(StringName(kind), ship.global_transform * at, Vector3.ZERO, Saves.part(one, "holds"))
			if ship.deck.covers(at.origin, 0.1):
				thing.settle_on(ship)
				if Saves.yes(one, "lashed") and StormDeck.of(self):
					StormDeck.of(self).tie_again(thing)
		else:
			drop(StringName(kind), at, Vector3.ZERO, Saves.part(one, "holds"))
