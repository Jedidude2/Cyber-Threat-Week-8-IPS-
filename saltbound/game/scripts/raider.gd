class_name Raider
extends Node3D
## One of the raiders off the boat. He walks to a locker, takes some of what is in it and walks back. A spear or somebody who
## walks up and faces him sends him running, and then he drops what he has. See raid.gd.

enum Doing { COMING, TAKING, GOING, GONE }

const WALK := 1.5
const RUN := 4.3
const CLOSE := 3.8 ## metres: from here you can stare him down
const NERVE := 1.5 ## seconds he takes it for
const TAKES := 3.0 ## seconds with his hands in your locker

var raid: Raid
var locker: Locker
var way: Array[Vector3] = [] ## from the boat to the locker
var on_sand: Array[bool] = [] ## is that point on the ground? The rest are on the floor of the house
var doing := Doing.COMING
var bag: Dictionary[StringName, int] = {}
var scared := false
var body: Node3D

var _at := 0 # the last point he passed
var _looked_at := -1 # the point he has looked ahead to
var _fear := 0.0
var _left := TAKES
var _until_step := 0.0


func _ready() -> void:
	add_to_group(&"creatures")
	body = (load(Raid.BODY) as PackedScene).instantiate() as Node3D
	add_child(body)
	global_position = way[0]
	_face(way[1] - way[0], 1.0)


func _process(delta: float) -> void:
	if doing == Doing.GONE:
		return
	_mind_people(delta)
	var speed := 0.0
	match doing:
		Doing.COMING:
			speed = WALK
			if _walk(1, speed * delta):
				doing = Doing.TAKING
				WorldSounds.play_at(&"chest", global_position + Vector3.UP * 0.6, -12.0)
		Doing.TAKING:
			_left -= delta
			if is_instance_valid(locker):
				_face(locker.global_position - global_position, 1.0 - exp(-8.0 * delta))
			if _left <= 0.0:
				if is_instance_valid(locker):
					bag = raid.take_from(locker)
				doing = Doing.GOING
		Doing.GOING:
			speed = RUN if scared else WALK
			if _walk(-1, speed * delta):
				doing = Doing.GONE
				visible = false
	body.set(&"act", &"walk" if speed > 0.0 else &"lean")
	body.set(&"speed", speed)
	_until_step -= speed * delta
	if speed > 0.0 and _until_step < 0.0:
		_until_step = 0.75
		WorldSounds.play_at(&"step_sand" if on_sand[_at] else &"step_wood", global_position, -20.0, 0.9)


## Goes along the points, there or back. True at the end.
func _walk(step: int, far: float) -> bool:
	while far > 0.0:
		var next := _at + step
		if next < 0 or next >= way.size():
			return true
		if _looked_at != next:
			_looked_at = next
			if _is_shut(way[next]) and step > 0: # somebody has shut the door in the meantime
				doing = Doing.GOING
				return false
		var to := way[next] - global_position
		to.y = 0.0
		var length := to.length()
		if length <= far:
			global_position = way[next]
			_at = next
			far -= length
			continue
		var from := way[_at]
		var whole := Vector2(way[next].x - from.x, way[next].z - from.z).length()
		var p := global_position + to / length * far
		p.y = lerpf(way[next].y, from.y, clampf((length - far) / maxf(whole, 0.01), 0.0, 1.0))
		if on_sand[_at] and on_sand[next]:
			p.y = maxf(raid.land.ground_at(p), -0.9)
		global_position = p
		_face(to, 0.18)
		far = 0.0
	return false


## Is there a wall or a shut door between him and this point? On the way out he opens the door.
func _is_shut(to: Vector3) -> bool:
	if on_sand[_at] and on_sand[_looked_at]:
		return false
	var up := Vector3.UP * 1.05
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + up, to + up, 2))
	if hit.is_empty():
		return false
	if doing == Doing.GOING and is_instance_valid(locker) and locker.piece:
		for part: Frame.Part in locker.piece.deck.frame.parts.values():
			if part.node is Door and not (part.node as Door).open and (part.node as Door).global_position.distance_to(global_position) < 2.2:
				(part.node as Door).swing(true, false)
	return true


func _face(to: Vector3, part: float) -> void:
	if Vector2(to.x, to.z).length() > 0.01:
		global_rotation.y = lerp_angle(global_rotation.y, atan2(-to.x, -to.z), part)


## Does anybody stand up to him?
func _mind_people(delta: float) -> void:
	if scared:
		return
	var faced := false
	for who in raid.world.players:
		if not is_instance_valid(who):
			continue
		var to := global_position + Vector3.UP * 1.2 - who.camera.global_position
		if to.length() < CLOSE and (-who.camera.global_basis.z).dot(to.normalized()) > 0.80:
			faced = true
			if body.has_method(&"look_at_spot"):
				body.call(&"look_at_spot", who.camera.global_position)
			if _fear + delta >= NERVE:
				run_off()
				return
	_fear = _fear + delta if faced else maxf(_fear - delta * 0.5, 0.0)


## He drops what he has and makes for the boat.
func run_off() -> void:
	if scared or doing == Doing.GONE:
		return
	scared = true
	doing = Doing.GOING
	WorldSounds.play_at(&"gasp", global_position + Vector3.UP * 1.5, -8.0, 0.8)
	if not bag.is_empty():
		raid.drop(bag, global_position)
		bag = {}
	raid.somebody_ran()


func touched_by(from: Vector3, to: Vector3, radius: float) -> bool:
	if doing == Doing.GONE:
		return false
	var near := Geometry3D.get_closest_points_between_segments(from, to, global_position + Vector3.UP * 0.3, global_position + Vector3.UP * 1.6)
	return near[0].distance_to(near[1]) < radius + 0.32


func hurt(_who: Player) -> void:
	WorldSounds.play_at(&"hurt", global_position + Vector3.UP * 1.4, -8.0, 0.85)
	run_off()


func startle(_who: Player = null, _at := Vector3.ZERO) -> void:
	_fear += 0.5
