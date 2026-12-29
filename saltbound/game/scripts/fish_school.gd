class_name FishSchool
extends Node3D
## Shoals of small fish that wander round a pool or a reef together and scatter when someone comes near.
## Each shoal is drawn in one go, so a hundred fish cost little. For a fish you can touch, use LiveFish.

@export var kinds: Array[StringName] = [&"butterflyfish", &"clownfish", &"butterflyfish"] ## one shoal of each
@export var each := 8 ## fish in a shoal
@export var pool := 5.4 ## metres from the middle that is still deep enough
@export var deepest := 1.75
@export var shallowest := 0.40
@export var edge_depth := 0.95 ## how deep it is at the rim of the pool
@export var scares_at := 2.6 ## metres from a person before they scatter

const NIMBLE := 5.0 ## radians a second

var _many: Array[MultiMesh] = []
var _at := PackedVector3Array()
var _yaw := PackedFloat32Array()
var _turn := PackedFloat32Array()
var _speed := PackedFloat32Array()
var _rise := PackedFloat32Array()
var _seat := PackedVector3Array() # each fish's own place in its shoal
var _size := PackedFloat32Array()
var _beat := PackedFloat32Array()
var _long: Array[float] = [] # metres, for each shoal
var _clock := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for shoal in kinds.size():
		var drawn := (load("res://scenes/catch/fish_%s.tscn" % kinds[shoal]) as PackedScene).instantiate()
		var one: MeshInstance3D = drawn.get_node("Body")
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = one.mesh
		many.instance_count = each
		var shown := MultiMeshInstance3D.new()
		shown.multimesh = many
		shown.material_override = one.material_override
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shown.custom_aabb = AABB(Vector3(-pool - 1, -deepest - 1, -pool - 1), Vector3(pool * 2 + 2, deepest + 2, pool * 2 + 2))
		add_child(shown)
		_many.append(many)
		var metres: float = (one.material_override as ShaderMaterial).get_shader_parameter(&"metres")
		_long.append(metres)
		drawn.free()
		for i in each:
			_seat.append(Vector3(dice.randfn(0, 2.0), dice.randfn(0, 0.8), dice.randfn(0, 2.6)) * metres)
			_at.append(_leader(shoal, 0.0) + _seat[-1])
			_yaw.append(dice.randf() * TAU)
			_turn.append(0.0)
			_speed.append(0.2)
			_rise.append(0.0)
			_size.append(dice.randf_range(0.82, 1.18))
			_beat.append(dice.randf() * TAU)


## The spot each shoal is following.
func _leader(shoal: int, t: float) -> Vector3:
	var way := -1.0 if shoal % 2 else 1.0
	var a := t * (0.13 + 0.03 * (shoal % 3)) * way + shoal * 2.2
	var r := pool * (0.55 + 0.26 * sin(t * 0.13 + shoal * 1.7))
	return Vector3(cos(a) * r, -lerpf(shallowest, deepest, 0.5 + 0.35 * sin(t * 0.21 + shoal * 2.0)), sin(a) * r)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_clock += delta
	var scares := PackedVector3Array()
	var watched := false
	for p: Node3D in get_tree().get_nodes_in_group(&"players"):
		var near := to_local(p.global_position + Vector3.UP * 0.7)
		if near.length() < pool + 45.0:
			watched = true
		if near.length() < pool + 5.0:
			scares.append(near)
	if not watched: # nobody can see fish this small from further off
		return
	for shoal in kinds.size():
		var lead := _leader(shoal, _clock)
		var way := lead - _leader(shoal, _clock - 0.2)
		var heading := Basis(Vector3.UP, atan2(-way.x, -way.z))
		var many := _many[shoal]
		var metres := _long[shoal]
		for i in each:
			var n := shoal * each + i
			var here := _at[n]
			var want := lead + heading * _seat[n] - here
			want.y += metres * 0.5 * sin(_clock * 0.7 + n)
			var fast := clampf(want.length() * 1.1, metres * 0.3, metres * 4.0)
			var nimble := NIMBLE
			for s in scares:
				var away := here - s
				var gap := away.length()
				if gap < scares_at:
					away.y *= 0.3
					want = away.normalized() * 3.0 + Vector3(sin(n * 2.4), 0.0, cos(n * 2.4)) * 1.6 # each its own way
					fast = lerpf(metres * 4.0, metres * 11.0, 1.0 - gap / scares_at)
					nimble = NIMBLE * 2.2
			var flat := Vector2(here.x, here.z)
			var out := flat.length()
			if out > pool * 0.92 and want.x * here.x + want.z * here.z > 0.0: # along the edge, not into it
				var along := Vector3(-here.z, 0.0, here.x) / out
				want = (along * signf(along.dot(want) + 0.001) - Vector3(here.x, 0.0, here.z) / out * 0.4) * want.length()
			var miss := wrapf(atan2(-want.x, -want.z) - _yaw[n], -PI, PI)
			_turn[n] = move_toward(_turn[n], clampf(miss * 4.0, -nimble, nimble), nimble * 6.0 * delta)
			_yaw[n] = wrapf(_yaw[n] + _turn[n] * delta, -PI, PI)
			fast *= lerpf(0.25, 1.0, smoothstep(1.8, 0.4, absf(miss)))
			_speed[n] = lerpf(_speed[n], fast, 1.0 - exp(-(9.0 if nimble > NIMBLE else 2.6) * delta))
			_rise[n] = lerpf(_rise[n], clampf(want.y, -0.5, 0.5) * 0.8, 1.0 - exp(-3.0 * delta))
			here += Vector3(-sin(_yaw[n]) * _speed[n], _rise[n], -cos(_yaw[n]) * _speed[n]) * delta
			# stay in the pool, off the bottom and out of the air
			flat = Vector2(here.x, here.z).limit_length(pool)
			var bottom := -lerpf(deepest, edge_depth, smoothstep(pool * 0.6, pool, flat.length()))
			here = Vector3(flat.x, clampf(here.y, minf(bottom, -shallowest), -shallowest), flat.y)
			_at[n] = here
			var lengths := _speed[n] / metres
			_beat[n] = fmod(_beat[n] + TAU * (0.9 + 1.3 * lengths) * delta, TAU * 16.0)
			var b := Basis.from_euler(Vector3(clampf(_rise[n] / maxf(_speed[n], 0.15), -0.4, 0.4), _yaw[n], clampf(-_turn[n] * 0.06, -0.3, 0.3)))
			many.set_instance_transform(i, Transform3D(b.scaled_local(Vector3.ONE * _size[n]), here))
			many.set_instance_custom_data(i, Color(_beat[n], clampf(0.30 + 0.30 * lengths, 0.0, 1.3), clampf(_turn[n] * 0.35, -1.2, 1.2), 1.0))
