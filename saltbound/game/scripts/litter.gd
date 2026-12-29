class_name Litter
extends Node3D
## Little things thrown about that lie on the ground for a moment: chips from the axe, strips of palm leaf, sand and dust.
## There is one of these in the world, in Trees. Everything is drawn in three goes and moved by hand here, because bursts of
## particles can't lie on a beach.

const MOST := {&"chip": 150, &"leaf": 170, &"sand": 110}
const SAND := Color(0.93, 0.80, 0.58)
const SOIL := Color(0.50, 0.44, 0.30)
const LIES := {&"chip": 7.0, &"leaf": 9.0, &"sand": 0.0} ## seconds on the ground


class Bit:
	var at := Vector3.ZERO
	var speed := Vector3.ZERO
	var turn := Basis.IDENTITY
	var axis := Vector3.UP
	var spin := 0.0
	var size := 1.0
	var age := 0.0
	var life := 1.0
	var ground := -1000.0
	var slope := Vector3.UP
	var lying := false
	var lain := 0.0
	var luck := 0.0
	var colour := Color.WHITE


var _bits := {&"chip": [] as Array[Bit], &"leaf": [] as Array[Bit], &"sand": [] as Array[Bit]}
var _show := {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	for kind: StringName in MOST:
		var m := get_node(String(kind).to_pascal_case()) as MultiMeshInstance3D
		var many := MultiMesh.new() # its own, so that a new game starts with none
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = m.multimesh.use_colors
		many.mesh = m.multimesh.mesh
		many.instance_count = MOST[kind]
		many.visible_instance_count = 0
		m.multimesh = many
		m.custom_aabb = AABB(Vector3(-900, -30, -900), Vector3(1800, 90, 1800))
		_show[kind] = many
	set_process(false)


func _new(kind: StringName) -> Bit:
	var list: Array[Bit] = _bits[kind]
	if list.size() >= int(MOST[kind]):
		list.pop_front()
	var b := Bit.new()
	b.turn = Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU)
	b.axis = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
	b.luck = randf() * TAU
	list.append(b)
	set_process(true)
	return b


## The ground under a point: how high, and which way it faces.
func ground_under(at: Vector3) -> Array:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 14.0, Player.GROUND | 2)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return [hit.position, hit.normal] if not hit.is_empty() else [Vector3(at.x, -20.0, at.z), Vector3.UP]


## Chips flying out of a cut, mostly along "out".
func chips(at: Vector3, out: Vector3, amount: int, hard := 1.0) -> void:
	var g := ground_under(at)
	for i in amount:
		var b := _new(&"chip")
		b.at = at + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.03
		var side := out.cross(Vector3.UP).normalized() * randf_range(-1.0, 1.0)
		b.speed = (out * randf_range(0.7, 2.6) + side * randf_range(0.3, 1.8) + Vector3.UP * randf_range(0.6, 2.7)) * hard
		b.spin = randf_range(8.0, 26.0)
		b.size = randf_range(0.022, 0.062) * lerpf(0.9, 1.25, randf() * hard)
		b.life = 30.0
		b.ground = (g[0] as Vector3).y
		b.slope = g[1]
		_level(b, g[0])


## Strips of leaf that flutter down from here.
func leaves(at: Vector3, amount: int, wide := 1.2, speed := Vector3.ZERO) -> void:
	var g := ground_under(at)
	for i in amount:
		var b := _new(&"leaf")
		b.at = at + Vector3(randf_range(-1, 1) * wide, randf_range(-0.5, 0.4) * minf(wide, 1.0), randf_range(-1, 1) * wide)
		b.speed = speed * randf_range(0.4, 1.0) + Vector3(randf_range(-0.7, 0.7), randf_range(-0.4, 0.8), randf_range(-0.7, 0.7))
		b.spin = randf_range(1.5, 5.0)
		b.size = randf_range(0.14, 0.42)
		b.life = 40.0
		b.ground = (g[0] as Vector3).y
		b.slope = g[1]
		_level(b, g[0])


## A cloud of sand or dust, the colour of what is underneath unless you say.
func sand(at: Vector3, amount: int, hard := 1.0, out := Vector3.ZERO, colour := Color(0, 0, 0, 0)) -> void:
	if colour.a <= 0.0:
		colour = SOIL if at.y > 1.75 else SAND
	for i in amount:
		var b := _new(&"sand")
		var a := randf() * TAU
		b.at = at + Vector3(cos(a), 0.0, sin(a)) * randf() * 0.22
		b.speed = (Vector3(cos(a), 0.0, sin(a)) * randf_range(0.3, 1.3) + Vector3.UP * randf_range(0.4, 1.7) + out) * hard
		b.spin = randf_range(0.5, 1.6)
		b.size = randf_range(0.16, 0.42) * hard
		b.life = randf_range(0.6, 1.25)
		b.colour = colour.lightened(randf() * 0.12)
		b.ground = at.y - 0.05


## The ground slopes, so what lands further on lies higher or lower.
func _level(b: Bit, from: Vector3) -> void:
	b.ground = from.y + (b.slope.x * from.x + b.slope.z * from.z) / maxf(b.slope.y, 0.3) # how high the slope would be at 0, 0


func _height(b: Bit) -> float:
	return b.ground - (b.slope.x * b.at.x + b.slope.z * b.at.z) / maxf(b.slope.y, 0.3)


func _process(delta: float) -> void:
	var busy := false
	delta = minf(delta, 0.1)
	for kind: StringName in _bits:
		var list: Array[Bit] = _bits[kind]
		var many: MultiMesh = _show[kind]
		var keep := 0
		for i in list.size():
			var b := list[i]
			b.age += delta
			if not b.lying:
				if kind == &"leaf": # it slides one way and then the other on its way down
					var t := b.age * 2.6 + b.luck
					b.speed = b.speed.lerp(Vector3(sin(t) * 0.75, -0.75 - 0.5 * absf(cos(t)), cos(t * 0.8) * 0.6), 1.0 - exp(-2.2 * delta))
					b.turn = b.turn.rotated(b.axis, b.spin * delta * cos(t))
				else:
					if kind == &"sand": # dust hangs in the air
						b.speed *= exp(-3.2 * delta)
					else:
						b.speed.y -= 9.8 * delta
					b.turn = b.turn.rotated(b.axis, b.spin * delta)
				b.at += b.speed * delta
				if kind != &"sand":
					var floor_here := _height(b) + 0.012
					if b.at.y < floor_here:
						b.at.y = floor_here
						if kind == &"chip" and b.speed.y < -1.6:
							b.speed = Vector3(b.speed.x * 0.45, -b.speed.y * 0.24, b.speed.z * 0.45)
							b.spin *= 0.4
						else:
							b.lying = true
							var flat := Vector3(b.turn.x.x, 0.0, b.turn.x.z)
							flat = flat.normalized() if flat.length() > 0.05 else Vector3.RIGHT
							flat = (flat - b.slope * flat.dot(b.slope)).normalized()
							b.turn = Basis(flat, b.slope, flat.cross(b.slope))
			else:
				b.lain += delta
			var gone := b.age > b.life or b.lain > float(LIES[kind]) + b.luck * 0.5
			var size := b.size
			if kind == &"sand":
				var k := b.age / b.life
				size *= 0.45 + 1.25 * sqrt(k)
				b.colour.a = clampf(k * 14.0, 0.0, 1.0) * (1.0 - smoothstep(0.25, 1.0, k))
			elif b.lain > float(LIES[kind]):
				size *= clampf(1.0 - (b.lain - float(LIES[kind])) / maxf(b.luck * 0.5, 0.01), 0.0, 1.0)
			if gone:
				continue
			if kind == &"sand":
				many.set_instance_color(keep, b.colour)
			many.set_instance_transform(keep, Transform3D(b.turn.scaled_local(Vector3.ONE * maxf(size, 0.0001)), b.at))
			list[keep] = b
			keep += 1
		list.resize(keep)
		many.visible_instance_count = keep
		busy = busy or keep > 0
	set_process(busy)
