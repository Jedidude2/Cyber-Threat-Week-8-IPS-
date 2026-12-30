class_name DockWalker
extends Node3D
## Somebody who walks about on the pontoons of the town at night: the harbour watch with a lamp, or somebody who has had one too
## many. They go along points, over boards or over the deck of a raft, and you hear every step. thief.gd builds on this.

signal there ## at the end of the way

@export var stride := 1.25 ## metres a second
@export var sways := 0.0 ## metres to either side of a straight line
@export var look := {"body": &"a", "skin": Color(0.78, 0.55, 0.42), "hair": Color(0.16, 0.12, 0.10), "shirt": Color(0.20, 0.24, 0.30), "leather": Color(0.24, 0.20, 0.18), "trousers": Color(0.18, 0.18, 0.20)}
@export var worn := {&"body": &"work_shirt", &"legs": &"work_trousers", &"feet": &"boots"}
@export var lamp_at := Vector3(0.30, 0.78, -0.24) ## where the hand with the lamp is

var way: Array[Vector3] = []
var on: Node3D = null ## what the points are measured from, if it moves. Null for the world
var fast := 0.0
var act := &"stand" ## what they do while they stand
var goes := &"walk" ## and how they walk
var body: Node3D

var _next := 0
var _yaw := 0.0
var _until_step := 0.0
var _clock := 0.0
var _at := Vector3.ZERO # measured from the same thing as the points
var _looks_to := Vector3.INF

@onready var lamp := get_node_or_null(^"Lamp") as Node3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	body = (load(Raid.BODY) as PackedScene).instantiate() as Node3D
	add_child(body)
	body.call(&"wear", look)
	body.call(&"dress", worn)
	_clock = randf() * 9.0


## Puts them here at once.
func stand_at(at: Vector3, towards := Vector3.INF) -> void:
	way.clear()
	_next = 0
	_at = at
	if towards.is_finite():
		_yaw = _way_to(towards - at)
	_place()


## Along these points, at this speed. What has been set in "on" counts for all of them.
func walk(points: Array[Vector3], speed := 0.0) -> void:
	way = points.duplicate()
	fast = speed if speed > 0.0 else stride
	_next = 0
	while way.size() > 1 and _next == 0 and (way[1] - way[0]).dot(way[0] - _at) < 0.0 and _at.distance_to(way[1]) < way[0].distance_to(way[1]) + 0.5: # don't go back for the first one
		way.pop_front()
	_looks_to = Vector3.INF


## From now on the points are measured from this. Null is the world.
func set_on(what: Node3D) -> void:
	if what == on:
		return
	var here := global_transform
	on = what
	if is_instance_valid(on):
		here = on.global_transform.affine_inverse() * here
	_at = here.origin
	_yaw = atan2(here.basis.z.x, here.basis.z.z)
	way.clear()
	_next = 0
	_looks_to = Vector3.INF


func is_walking() -> bool:
	return _next < way.size()


func stop() -> void:
	way.clear()
	_next = 0


func turn_to(at: Vector3) -> void:
	_looks_to = at


func _way_to(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


func _process(delta: float) -> void:
	_clock += delta
	var moving := false
	if is_walking():
		moving = true
		_go(fast * delta)
		_until_step -= fast * delta
		if _until_step <= 0.0:
			_until_step = 0.62 if fast < 2.5 else 0.95
			_step()
	elif _looks_to.is_finite():
		_yaw = lerp_angle(_yaw, _way_to(_looks_to - _at), 1.0 - exp(-7.0 * delta))
	body.set(&"act", goes if moving else act)
	body.set(&"speed", fast if moving else 0.0)
	_place()


func _step() -> void:
	WorldSounds.play_at(&"step_wood", global_position, -19.0 if fast < 2.5 else -10.0, randf_range(0.86, 1.0))


func _go(far: float) -> void:
	while far > 0.0 and is_walking():
		var to := way[_next] - _at
		var gap := to.length()
		if gap > 0.02:
			_yaw = lerp_angle(_yaw, _way_to(to), 1.0 - exp(-far * 6.0))
		if gap <= far:
			_at = way[_next]
			_next += 1
			far -= maxf(gap, 0.001)
			if not is_walking():
				there.emit()
				return
		else:
			_at += to / gap * far
			return


func _place() -> void:
	var at := _at
	if sways > 0.0:
		at += Vector3(cos(_yaw), 0.0, -sin(_yaw)) * sin(_clock * 1.6) * sways * (1.0 if is_walking() else 0.3)
	var here := Transform3D(Basis.from_euler(Vector3(0.0, _yaw, 0.10 * sin(_clock * 1.6 + 0.8) if sways > 0.0 else 0.0)), at)
	global_transform = on.global_transform * here if is_instance_valid(on) else here
	if lamp:
		lamp.position = lamp_at + Vector3(0.0, 0.0, 0.03 * sin(_clock * 5.0) if is_walking() else 0.0)


## The points somebody can walk along in the town, or straight there if there is no town.
static func way_in_town(near: Node, from: Vector3, to: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var place := near.get_tree().get_first_node_in_group(&"town_place")
	if place and place.has_method(&"path"):
		for p: Vector3 in place.call(&"path", from, to):
			out.append(p)
	else:
		out.append(to)
	return out
