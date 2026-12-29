class_name FishSchool
extends MultiMeshInstance3D
## Small fish that wander round a pool together and dart away from people.
## Just for looks so far. Catching them, and keeping them, comes in a later stage.

@export var shoals := 3
@export var each := 8
@export var pool := 5.4 ## metres from the middle that is still deep enough
@export var deepest := 1.75
@export var shallowest := 0.40

const KINDS := [ # main colour, second colour, striped or not, size
	[Color(0.98, 0.76, 0.16), Color(0.05, 0.07, 0.10), 1.0, 0.30],
	[Color(0.10, 0.42, 0.86), Color(0.99, 0.80, 0.20), 0.0, 0.36],
	[Color(0.94, 0.38, 0.14), Color(0.96, 0.92, 0.84), 1.0, 0.24],
]

var _at := PackedVector3Array()
var _speed := PackedVector3Array()
var _seat := PackedVector3Array() # each fish's own place in its shoal
var _size := PackedFloat32Array()
var _clock := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var count := shoals * each
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = multimesh.mesh
	many.instance_count = count
	multimesh = many
	custom_aabb = AABB(Vector3(-pool - 2, -4, -pool - 2), Vector3(pool * 2 + 4, 5, pool * 2 + 4))
	for i in count:
		var kind: Array = KINDS[(i / each) % KINDS.size()]
		_seat.append(Vector3(dice.randfn(0, 0.45), dice.randfn(0, 0.20), dice.randfn(0, 0.60)))
		_at.append(_leader(i / each, 0.0) + _seat[i])
		_speed.append(Vector3.FORWARD * 0.3)
		_size.append(kind[3] * dice.randf_range(0.75, 1.2))
		var main := (kind[0] as Color).srgb_to_linear() # colours per fish are used exactly as given, so convert them here
		main.a = kind[2]
		var other := (kind[1] as Color).srgb_to_linear()
		other.a = dice.randf()
		many.set_instance_color(i, main)
		many.set_instance_custom_data(i, other)


## The spot each shoal is following.
func _leader(shoal: int, t: float) -> Vector3:
	var turn := -1.0 if shoal % 2 else 1.0
	var a := t * (0.16 + 0.03 * shoal) * turn + shoal * 2.2
	var r := pool * (0.55 + 0.26 * sin(t * 0.13 + shoal * 1.7))
	return Vector3(cos(a) * r, -1.05 + 0.35 * sin(t * 0.21 + shoal * 2.0), sin(a) * r)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_clock += delta
	var scares: Array[Vector3] = []
	for p: Node3D in get_tree().get_nodes_in_group(&"players"):
		var local := to_local(p.global_position + Vector3.UP * 0.7)
		if local.length() < pool + 5.0:
			scares.append(local)
	for i in _at.size():
		var here := _at[i]
		var shoal := i / each
		var way := (_leader(shoal, _clock) - _leader(shoal, _clock - 0.2)).normalized()
		var seat := Basis.looking_at(way, Vector3.UP) * _seat[i]
		var want := (_leader(shoal, _clock) + seat + Vector3(0, 0.08 * sin(_clock * 0.7 + i), 0) - here).limit_length(1.0) * 1.3
		var hurry := 2.2
		for s in scares:
			var away := here - s
			var gap := away.length()
			if gap < 2.6:
				away.y *= 0.3
				want += away.normalized() * (2.6 - gap) * 3.2
				hurry = 9.0
		_speed[i] = _speed[i].lerp(want, 1.0 - exp(-hurry * delta))
		here += _speed[i] * delta
		# stay in the pool, off the bottom and out of the air
		var flat := Vector2(here.x, here.z)
		if flat.length() > pool:
			flat = flat.normalized() * pool
		here = Vector3(flat.x, clampf(here.y, -lerpf(deepest, 0.95, smoothstep(pool * 0.6, pool, flat.length())), -shallowest), flat.y)
		_at[i] = here
		var nose := _speed[i]
		nose.y *= 0.5
		if nose.length() < 0.05:
			nose = way
		multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(nose, Vector3.UP).scaled(Vector3.ONE * _size[i]), here))
