class_name Crabs
extends Node3D
## Every crab in the world: ghost crabs in holes on the beaches, dark ones on wet rock, and hermit crabs. See crab.gd.
## They are drawn in three goes, and only the ones near somebody move at all.

const NEAR := 42.0 ## metres. Further off than this they rest and are not drawn

@export var ghost: Mesh
@export var rock: Mesh
@export var hermit: Mesh
@export var holes := PackedVector3Array() ## every hole in the sand, in the world
@export var strolls := PackedVector3Array() ## where a hermit crab lives
@export_range(0.0, 1.0) var lived_in := 0.42 ## how many of the holes have somebody at home

## Where to look for wet rock with room for a crab: a place, how far round it, how many, and how high above the sea.
const ROCKS: Array[Array] = [[&"rocks", 27.0, 11, 0.45, 1.7], [&"home", 33.0, 6, 0.18, 1.0], [&"sandbar", 34.0, 4, 0.22, 0.9]]

var _all: Array[Crab] = []
var _drawn: Dictionary[StringName, MultiMesh] = {}
var _cracks := PackedVector3Array()
var _wait := 4 # until the land is there to be looked at


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for h in holes:
		if dice.randf() < lived_in:
			_add(&"ghost", h, dice)
	for h in strolls:
		_add(&"hermit", h, dice)
	for kind: StringName in [&"ghost", &"rock", &"hermit"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = get(kind)
		mm.instance_count = 24
		mm.visible_instance_count = 0
		_drawn[kind] = mm
		var m := MultiMeshInstance3D.new()
		m.name = String(kind).capitalize()
		m.multimesh = mm
		m.material_override = mm.mesh.surface_get_material(0)
		m.custom_aabb = AABB(Vector3(-600, -12, -600), Vector3(1200, 60, 1200))
		add_child(m)


func _add(kind: StringName, where: Vector3, dice: RandomNumberGenerator) -> void:
	var c := Crab.new()
	c.name = "%s%d" % [String(kind).capitalize(), _all.size() + 1]
	c.kind = kind
	c.home = self
	c.hole = where
	c.at = where
	c.yaw = dice.randf() * TAU
	c.big = kind != &"hermit" and dice.randf() < 0.3
	c.size = dice.randf_range(1.45, 1.65) if c.big else dice.randf_range(0.85, 1.10) * (1.15 if kind == &"hermit" else 1.0)
	c.nerve = dice.randf_range(4.2, 6.4)
	var pale := dice.randf_range(0.86, 1.06)
	c.shade = Color(pale, pale * dice.randf_range(0.93, 1.0), pale * dice.randf_range(0.86, 1.0))
	c._clock = dice.randf_range(0.0, 6.0)
	if kind == &"hermit":
		c.down = 0.0
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.24
	shape.shape = ball
	c.add_child(shape)
	add_child(c)
	c.add_to_group(&"creatures")
	_all.append(c)


## Every crab, for checks.
func all() -> Array[Crab]:
	return _all


## The ground here, close to this height.
func ground(where: Vector3, height: float) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(where.x, height + 0.5, where.z), Vector3(where.x, height - 0.5, where.z), 1))


## Somewhere to hide that is not past whoever is after it.
func nearest_hole(c: Crab, from: Vector3) -> Vector3:
	var best := c.hole
	var least := INF
	for h in (_cracks if c.kind == &"rock" else holes):
		var far := h.distance_to(c.at)
		if far > 9.0:
			continue
		var cost := far - 0.9 * minf(h.distance_to(from), 5.0)
		if cost < least and not _all.any(func(o: Crab) -> bool: return o != c and o.kind == c.kind and o.hole.distance_squared_to(h) < 0.01 and o.doing != Crab.Doing.TAKEN):
			least = cost
			best = h
	return best


func _find_rocks() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 23
	var space := get_world_3d().direct_space_state
	for row in ROCKS:
		var middle: Vector2 = Places.ALL[row[0]].at
		var got := 0
		for i in 900:
			var p := middle + Vector2.from_angle(dice.randf() * TAU) * sqrt(dice.randf()) * float(row[1])
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, 40.0, p.y), Vector3(p.x, -0.5, p.y), 1))
			if hit.is_empty() or (hit.collider as CollisionObject3D).collision_layer & 16:
				continue
			var at: Vector3 = hit.position
			if at.y < row[3] or at.y > row[4] or (hit.normal as Vector3).y < 0.70 or _near_a_crack(at):
				continue
			_cracks.append(at)
			got += 1
			if got % 2 == 0: # room to run to another one
				_add(&"rock", at, dice)
			if got >= int(row[2]) * 2:
				break


func _near_a_crack(at: Vector3) -> bool:
	for c in _cracks:
		if c.distance_squared_to(at) < 1.0:
			return true
	return false


func _physics_process(delta: float) -> void:
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			_find_rocks()
		return
	for c in _all:
		var who := _closest(c.at)
		if who and who.global_position.distance_squared_to(c.at) < NEAR * NEAR:
			c.live(delta, who)
		elif c.collision_layer != 0:
			c.collision_layer = 0


func _process(delta: float) -> void:
	var many: Dictionary[StringName, int] = {&"ghost": 0, &"rock": 0, &"hermit": 0}
	for c in _all:
		if c.down > 0.96 and c.doing != Crab.Doing.TAKEN:
			continue
		if c.doing == Crab.Doing.TAKEN and c._clock < Crab.BACK_AFTER.x - 1.0:
			continue
		var who := _closest(c.at)
		if who == null or who.global_position.distance_squared_to(c.at) > NEAR * NEAR:
			continue
		var n := many[c.kind]
		var mm := _drawn[c.kind]
		if n >= mm.instance_count:
			continue
		many[c.kind] = n + 1
		var side := Vector3(cos(c.yaw), 0, -sin(c.yaw))
		var back := side.cross(c.up).normalized()
		var stance := Basis(c.up.cross(back), c.up, back).scaled(Vector3.ONE * c.size)
		mm.set_instance_transform(n, Transform3D(stance, c.at - c.up * 0.17 * c.size * c.down))
		mm.set_instance_color(n, c.shade)
		mm.set_instance_custom_data(n, Color(c.steps, c.going, c.tuck, c.claws))
	for kind in _drawn:
		_drawn[kind].visible_instance_count = many[kind]


func _closest(to: Vector3) -> Player:
	var best: Player = null
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		if best == null or p.global_position.distance_squared_to(to) < best.global_position.distance_squared_to(to):
			best = p
	return best
