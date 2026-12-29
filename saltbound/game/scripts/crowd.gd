class_name Crowd
extends Node3D
## Draws many copies of a few models, all the copies of one model in one go. This is what keeps a big house cheap.
## put() gives back a number for the copy, to move it or take it away with later.

const ROOM := 24 ## a lot grows by this many copies at a time, because growing means starting its list again

## All the copies of one model in one paint.
class Lot:
	var many := MultiMesh.new()
	var ids := PackedInt32Array() # which copy sits in each place of the list
	var spots: Array[Transform3D] = []
	var tints := PackedColorArray()

var _lots: Dictionary[Array, Lot] = {}
var _where: Dictionary[int, Array] = {} # the number of a copy, to its lot and its place in there
var _next := 0

static var _looks: Dictionary[StringName, Array] = {}


## Adds a copy. The tint darkens or lightens it, so that no two boards are quite alike.
func put(mesh: Mesh, paint: Material, at: Transform3D, tint := Color.WHITE) -> int:
	var lot: Lot = _lots.get([mesh, paint])
	if lot == null:
		lot = Lot.new()
		lot.many.transform_format = MultiMesh.TRANSFORM_3D
		lot.many.use_colors = true
		lot.many.mesh = mesh
		var node := MultiMeshInstance3D.new()
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # it moves with the ship it is on, which is smooth already
		node.multimesh = lot.many
		node.material_override = paint
		add_child(node)
		_lots[[mesh, paint]] = lot
	_next += 1
	var place := lot.ids.size()
	lot.ids.append(_next)
	lot.spots.append(at)
	lot.tints.append(tint)
	_where[_next] = [lot, place]
	if place >= lot.many.instance_count:
		lot.many.instance_count = place + ROOM
		for i in place:
			_show(lot, i)
	lot.many.visible_instance_count = place + 1
	_show(lot, place)
	return _next


func move(id: int, at: Transform3D) -> void:
	var lot: Lot = _where[id][0]
	var place: int = _where[id][1]
	lot.spots[place] = at
	lot.many.set_instance_transform(place, at)


## Takes a copy away. The last one in the list moves into its place.
func take(id: int) -> void:
	var lot: Lot = _where[id][0]
	var place: int = _where[id][1]
	var last := lot.ids.size() - 1
	_where.erase(id)
	if place != last:
		lot.ids[place] = lot.ids[last]
		lot.spots[place] = lot.spots[last]
		lot.tints[place] = lot.tints[last]
		_where[lot.ids[place]][1] = place
		_show(lot, place)
	lot.ids.resize(last)
	lot.spots.resize(last)
	lot.tints.resize(last)
	lot.many.visible_instance_count = last


func clear() -> void:
	for id: int in _where.keys():
		take(id)


## How many copies there are, and how many drawings they take.
func size() -> Vector2i:
	var used := 0
	for lot: Lot in _lots.values():
		used += int(not lot.ids.is_empty())
	return Vector2i(_where.size(), used)


func _show(lot: Lot, place: int) -> void:
	lot.many.set_instance_transform(place, lot.spots[place])
	lot.many.set_instance_color(place, lot.tints[place])


## What a piece looks like, taken from its scene: a list of ways it can look, each a list of [mesh, paint, where].
## A scene whose top nodes are called Look1, Look2 and so on has that many ways to look. Any other has one.
static func looks_of(kind: StringName) -> Array:
	if not _looks.has(kind):
		var real: Node3D = (load("res://scenes/pieces/%s.tscn" % kind) as PackedScene).instantiate()
		var looks := []
		for n in real.get_children():
			if String(n.name).begins_with("Look"):
				looks.append(_parts_of(n, real))
		if looks.is_empty():
			looks.append(_parts_of(real, real))
		real.free()
		_looks[kind] = looks
	return _looks[kind]


static func _parts_of(from: Node, root: Node) -> Array:
	var out := []
	for m: MeshInstance3D in from.find_children("*", "MeshInstance3D", true, false):
		var at := m.transform
		var up := m.get_parent()
		while up != root:
			at = (up as Node3D).transform * at
			up = up.get_parent()
		out.append([m.mesh, m.material_override, at])
	return out
