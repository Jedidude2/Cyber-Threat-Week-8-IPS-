class_name Lizards
extends Node3D
## Skinks that sun themselves on warm rocks and are gone in a flash, and one big lazy monitor that stands its ground a little longer.

enum Doing { GONE, BASK, RUN, COME_BACK }

const NEAR := 38.0 ## metres. Further off than this they rest and are not drawn
const SKINKS := 11

@export var mesh: Mesh


class Lizard:
	var big := false
	var doing := Doing.BASK
	var spot := Vector3.ZERO # where it likes to lie
	var at := Vector3.ZERO
	var up := Vector3.UP
	var yaw := 0.0
	var way := 0.0
	var long := 0.24 # metres
	var shade := Color.WHITE
	var nerve := 3.4
	var step := 0.0
	var going := 0.0
	var head := 0.4
	var head_to := 0.4
	var tongue := 0.0
	var shown := 1.0
	var clock := 0.0
	var left := 0.0 # metres still to run
	var hissed := 0.0


var _all: Array[Lizard] = []
var _drawn: MultiMesh
var _rocks := PackedVector3Array()
var _wait := 6


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_drawn = MultiMesh.new()
	_drawn.transform_format = MultiMesh.TRANSFORM_3D
	_drawn.use_colors = true
	_drawn.use_custom_data = true
	_drawn.mesh = mesh
	_drawn.instance_count = SKINKS + 1
	_drawn.visible_instance_count = 0
	var m := MultiMeshInstance3D.new()
	m.name = "Drawn"
	m.multimesh = _drawn
	m.material_override = mesh.surface_get_material(0)
	m.custom_aabb = AABB(Vector3(-600, -12, -600), Vector3(1200, 60, 1200))
	add_child(m)


## Every one, for checks.
func all() -> Array[Lizard]:
	return _all


## Finds rocks that catch the sun, once the land is there.
func _settle() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 91
	var middle: Vector2 = Places.ALL[&"home"].at
	for i in 1500:
		if _all.size() >= SKINKS:
			break
		var p := middle + Vector2.from_angle(dice.randf() * TAU) * sqrt(dice.randf()) * 27.0
		var hit := _hit(Vector3(p.x, 12.0, p.y), Vector3(p.x, 0.3, p.y))
		if hit.is_empty() or (hit.normal as Vector3).y < 0.78 or (hit.collider as CollisionObject3D).collision_layer & 16 or (hit.position as Vector3).y > 4.2:
			continue
		if _all.any(func(l: Lizard) -> bool: return l.spot.distance_to(hit.position) < 2.0):
			continue
		var l := Lizard.new()
		l.spot = hit.position
		l.long = dice.randf_range(0.20, 0.32)
		l.nerve = dice.randf_range(2.6, 4.2)
		var k := dice.randf_range(0.8, 1.1)
		l.shade = Color(k, k * dice.randf_range(0.85, 1.0), k * dice.randf_range(0.7, 1.0), 0.0)
		_lie_down(l, dice.randf() * TAU)
		_all.append(l)
	for i in 400:
		var p := middle + Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(11.0, 20.0)
		var hit := _hit(Vector3(p.x, 12.0, p.y), Vector3(p.x, 0.3, p.y))
		if not hit.is_empty() and (hit.normal as Vector3).y > 0.93 and (hit.position as Vector3).y > 1.3 and (hit.collider as CollisionObject3D).collision_layer & 16:
			var l := Lizard.new()
			l.big = true
			l.spot = hit.position
			l.long = 1.55
			l.nerve = 3.6
			l.shade = Color(0.92, 0.90, 0.78, 1.0)
			_lie_down(l, dice.randf() * TAU)
			_all.append(l)
			break


func _lie_down(l: Lizard, yaw: float) -> void:
	l.doing = Doing.BASK
	l.at = l.spot
	l.yaw = yaw
	l.way = yaw
	l.clock = randf_range(1.0, 6.0)


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


func _physics_process(delta: float) -> void:
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			_settle()
		return
	for l in _all:
		var who := _closest(l.at)
		if who and who.global_position.distance_squared_to(l.at) < NEAR * NEAR:
			_live(l, who, delta)


func _live(l: Lizard, who: Player, delta: float) -> void:
	var far := who.global_position.distance_to(l.at)
	var scary := l.nerve * (0.5 if who.crouching else 1.0) * (1.3 if who.velocity.length() > 4.4 else 1.0)
	l.clock -= delta
	l.tongue = move_toward(l.tongue, 0.0, delta * 5.0)
	l.head = move_toward(l.head, l.head_to, delta * 7.0)
	match l.doing:
		Doing.GONE:
			l.shown = move_toward(l.shown, 0.0, delta * 7.0)
			if l.clock <= 0.0 and who.global_position.distance_to(l.spot) > scary * 2.0:
				l.doing = Doing.COME_BACK
		Doing.BASK:
			l.shown = move_toward(l.shown, 1.0, delta * 4.0)
			l.going = move_toward(l.going, 0.0, delta * 6.0)
			if l.clock <= 0.0: # a look round
				l.clock = randf_range(1.5, 6.0)
				l.head_to = randf_range(0.0, 1.0)
				if l.big:
					l.tongue = 1.0
			if l.big and far < scary * 2.0:
				l.head_to = 1.0
				if l.hissed <= 0.0:
					l.hissed = 12.0
					l.tongue = 1.0
					WorldSounds.play_at(&"lizard", l.at, -9.0, 0.7)
			l.hissed -= delta
			if far < scary:
				l.doing = Doing.RUN
				l.left = randf_range(9.0, 14.0) if l.big else randf_range(1.6, 3.6)
				l.way = atan2(who.global_position.x - l.at.x, who.global_position.z - l.at.z) + randf_range(-0.7, 0.7)
				if not l.big:
					WorldSounds.play_at(&"lizard", l.at, -22.0, 1.4)
		Doing.RUN:
			l.head_to = 0.3
			var speed := 2.6 if l.big else 3.4
			if not _go(l, speed, delta):
				l.way += 0.9
			l.left -= speed * delta
			if l.left <= 0.0:
				if l.big: # it has found somewhere else to lie
					l.spot = l.at
					_lie_down(l, l.yaw)
				else:
					l.doing = Doing.GONE
					l.clock = randf_range(12.0, 35.0)
		Doing.COME_BACK:
			l.shown = move_toward(l.shown, 1.0, delta * 4.0)
			var gap := l.spot - l.at
			l.way = atan2(-gap.x, -gap.z)
			if far < scary:
				l.doing = Doing.GONE
				l.clock = randf_range(8.0, 20.0)
			elif Vector2(gap.x, gap.z).length() < 0.12:
				_lie_down(l, l.yaw)
			elif not _go(l, 0.8, delta): # something is in the way, so it comes out of a crack right there
				l.shown = 0.0
				_lie_down(l, l.yaw)


func _go(l: Lizard, speed: float, delta: float) -> bool:
	l.yaw = rotate_toward(l.yaw, l.way, delta * (3.0 if l.big else 12.0))
	var ahead := Vector3(-sin(l.yaw), 0, -cos(l.yaw))
	if l.big and not _hit(l.at + Vector3.UP * 0.3, l.at + Vector3.UP * 0.3 + ahead * 0.9).is_empty(): # a trunk
		return false
	var to := l.at + ahead * speed * delta
	var hit := _hit(Vector3(to.x, l.at.y + 0.55, to.z), Vector3(to.x, l.at.y - 1.3, to.z))
	if hit.is_empty() or (hit.position as Vector3).y < 0.18:
		return false
	l.at = Vector3(to.x, lerpf(l.at.y, (hit.position as Vector3).y, 0.6), to.z)
	l.up = l.up.slerp(hit.normal, minf(delta * 10.0, 1.0)).normalized()
	l.going = move_toward(l.going, 1.0, delta * 8.0)
	l.step = fposmod(l.step + minf(speed / (l.long * 0.55), 9.0) * delta, 1.0)
	return true


func _process(_delta: float) -> void:
	var n := 0
	for l in _all:
		var who := _closest(l.at)
		if l.shown < 0.05 or who == null or who.global_position.distance_squared_to(l.at) > NEAR * NEAR:
			continue
		var side := Vector3(cos(l.yaw), 0, -sin(l.yaw))
		var back := side.cross(l.up).normalized()
		_drawn.set_instance_transform(n, Transform3D(Basis(l.up.cross(back), l.up, back).scaled(Vector3.ONE * l.long * l.shown), l.at))
		_drawn.set_instance_color(n, l.shade)
		_drawn.set_instance_custom_data(n, Color(l.step, l.going, l.head, l.tongue))
		n += 1
	_drawn.visible_instance_count = n


func _closest(to: Vector3) -> Player:
	var best: Player = null
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		if best == null or p.global_position.distance_squared_to(to) < best.global_position.distance_squared_to(to):
			best = p
	return best
