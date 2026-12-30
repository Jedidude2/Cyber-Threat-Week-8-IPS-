class_name Leftover
extends Node
## What a job leaves behind, such as a boat at its berth, goes away once nobody is looking at it or standing on it.
## Call  Leftover.leave(thing, world)  when the job is over.

const CLOSE := 24.0 ## metres. Nothing goes while somebody is this near
const FAR := 120.0 ## and beyond this it goes even if they look

var close := CLOSE
var left := INF ## seconds until it goes whoever looks

var _until := 0.5


## close: how near is too near. at_most: seconds, for something that can't stay whatever happens.
static func leave(thing: Node3D, world: Node, close := CLOSE, at_most := INF) -> void:
	if not is_instance_valid(thing) or thing.is_queued_for_deletion():
		return
	if thing.get_parent() != world:
		thing.reparent(world)
	var it := Leftover.new()
	it.close = close
	it.left = at_most
	thing.add_child(it)


## A new job wants the same spot, so whatever an old one left there goes now.
static func clear(at: Vector2, near: float, node: Node) -> void:
	for old in node.get_tree().get_nodes_in_group(&"leftovers"):
		var thing := old.get_parent() as Node3D
		if thing and Vector2(thing.global_position.x, thing.global_position.z).distance_to(at) < near:
			_take_away(thing)


func _ready() -> void:
	add_to_group(&"leftovers")


func _physics_process(delta: float) -> void:
	_until -= delta
	left -= delta
	if _until > 0.0:
		return
	_until = 0.5
	var thing := get_parent() as Node3D
	if thing is AdriftBoat and (thing as AdriftBoat).gone: # it is on the bottom
		_take_away(thing)
		return
	if left <= 0.0:
		_take_away(thing)
		return
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if who.ship == thing:
			return
		var far := who.global_position.distance_to(thing.global_position)
		if far < close or (far < FAR and who.camera.is_position_in_frustum(thing.global_position)):
			return
	_take_away(thing)


## What somebody has put down on it is not part of it, and floats. The rest is gone at once, for eyes and for hands: what a new job
## puts at the same spot must not be mixed up with it.
static func _take_away(thing: Node3D) -> void:
	for one in thing.get_tree().get_nodes_in_group(&"loose"):
		if one is Carried and thing.is_ancestor_of(one):
			var it := one as Carried
			var at := it.global_transform
			it.leave_ship()
			it.let_go(at, Vector3.ZERO)
	thing.hide()
	if thing is CollisionObject3D:
		(thing as CollisionObject3D).collision_layer = 0
	thing.queue_free()
