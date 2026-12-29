class_name Shoals
extends Node3D
## Now and then the water boils somewhere off the raft, and birds dive over it. It lasts a few minutes and drifts along. Fish bite
## fast there, and rare ones are likelier.
##
##   Shoals.of(node).near(x, z)      0 to 1: how much of a shoal there is at this spot. bites.gd asks this

const EVERY := Vector2(90.0, 200.0) ## seconds from the end of one to the start of the next, least and most
const FIRST := Vector2(50.0, 110.0)
const LASTS := Vector2(150.0, 270.0)
const OFF := Vector2(60.0, 140.0) ## metres from the raft
const WIDE := 9.0 ## metres from its middle to its edge
const PACE := 0.45 ## metres a second

var where := Vector3.ZERO
var left := 0.0 ## seconds of this one
var amount := 0.0 ## 0 to 1. It gathers and it breaks up slowly

var _until := 0.0
var _way := Vector2.RIGHT
var _until_splash := 0.0
var _until_birds := 0.0

@onready var foam: MeshInstance3D = $Foam
@onready var jumpers: MultiMeshInstance3D = $Jumpers

var _leaps: Array[Dictionary] = []


static func of(node: Node) -> Shoals:
	return node.get_tree().get_first_node_in_group(&"shoals") as Shoals


func _enter_tree() -> void:
	add_to_group(&"shoals")


func _ready() -> void:
	_until = randf_range(FIRST.x, FIRST.y)
	foam.material_override = foam.material_override.duplicate()
	foam.hide()
	jumpers.hide()
	jumpers.multimesh = jumpers.multimesh.duplicate()
	for i in jumpers.multimesh.instance_count:
		_leaps.append({"t": 1.0 + randf() * 2.0, "from": Vector3.ZERO, "way": 0.0, "high": 0.4})


func near(x: float, z: float) -> float:
	if amount <= 0.0:
		return 0.0
	return amount * (1.0 - smoothstep(WIDE * 0.9, WIDE * 1.7, Vector2(x - where.x, z - where.z).length()))


## Starts one now. With no place given it looks for one by itself.
func gather(at := Vector3.INF, seconds := 0.0) -> bool:
	if not at.is_finite():
		at = _somewhere()
		if not at.is_finite():
			return false
	where = Vector3(at.x, 0.0, at.z)
	left = seconds if seconds > 0.0 else randf_range(LASTS.x, LASTS.y)
	_way = Vector2.from_angle(randf() * TAU)
	_until_birds = 0.0
	return true


## Open water, well off the raft, deep enough and clear of land.
func _somewhere() -> Vector3:
	var drift := Drift.of(self)
	var from := drift.ship.global_position if drift else Vector3.ZERO
	for i in 24:
		var off := Vector2.from_angle(randf() * TAU) * randf_range(OFF.x, OFF.y)
		var p := Vector3(from.x + off.x, 0.0, from.z + off.y)
		if not Places.close_to_any(p.x, p.z, 14.0) and _deep(p):
			return p
	return Vector3.INF


func _deep(p: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p - Vector3.UP * 3.5, 1)).is_empty()


func _physics_process(delta: float) -> void:
	if left <= 0.0 and amount <= 0.0:
		_until -= delta
		if _until <= 0.0:
			_until = 15.0 if not gather() else 0.0
		return
	left -= delta
	amount = move_toward(amount, 1.0 if left > 0.0 else 0.0, delta / 7.0)
	if amount <= 0.0:
		_until = randf_range(EVERY.x, EVERY.y)
		foam.hide()
		jumpers.hide()
		return
	var to := where + Vector3(_way.x, 0.0, _way.y) * PACE * delta
	if Places.close_to_any(to.x, to.z, 6.0): # it turns at the edge of the shallows
		_way = _way.rotated(1.7)
	else:
		where = to
	_until_splash -= delta
	if _until_splash <= 0.0:
		_until_splash = randf_range(0.10, 0.45) / maxf(amount, 0.2)
		_boil()
	_until_birds -= delta
	if _until_birds <= 0.0 and left > 8.0:
		_until_birds = 18.0
		var birds := Birds.of(self)
		if birds:
			birds.circle_over(where, 26.0)


func _boil() -> void:
	var a := randf() * TAU
	var r := WIDE * sqrt(randf()) * 0.85
	var p := Vector3(where.x + cos(a) * r, 0.0, where.z + sin(a) * r)
	var close := INF
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		close = minf(close, who.global_position.distance_to(p))
	if close > 170.0:
		return
	p.y = Sea.height_at(p.x, p.z)
	Bits.splash(self, p, randf_range(0.4, 1.0))
	if close < 60.0 and randf() < 0.4:
		WorldSounds.play_at(&"fish_splash", p, -10.0, randf_range(1.2, 1.7))


## Little silver fish that leap out of the way of the big ones.
func _process(delta: float) -> void:
	var on := amount > 0.02
	foam.visible = on
	jumpers.visible = on
	if not on:
		return
	foam.global_position = Vector3(where.x, 0.0, where.z)
	(foam.material_override as ShaderMaterial).set_shader_parameter(&"amount", amount)
	var many := jumpers.multimesh
	for i in _leaps.size():
		var l := _leaps[i]
		l.t += delta / 0.62
		if l.t >= 1.0 and l.t < 2.0:
			l.t = 2.0 + randf() * 1.6 / maxf(amount, 0.2)
		if l.t >= 2.0:
			l.t -= delta / 0.62 # it waits below
			l.t -= delta
			if l.t < 2.0:
				var a := randf() * TAU
				var r := WIDE * sqrt(randf()) * 0.8
				l.from = Vector3(where.x + cos(a) * r, 0.0, where.z + sin(a) * r)
				l.from.y = Sea.height_at(l.from.x, l.from.z)
				l.way = randf() * TAU
				l.high = randf_range(0.25, 0.75)
				l.t = 0.0
		var t: float = l.t
		if t >= 1.0:
			many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(where.x, -5.0, where.z)))
			continue
		var ahead := Vector3(sin(l.way), 0.0, cos(l.way))
		var p: Vector3 = l.from + ahead * t * 1.1 + Vector3.UP * (4.0 * l.high * t * (1.0 - t) - 0.08)
		var tilt := atan2(4.0 * l.high * (1.0 - 2.0 * t), 1.1)
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, l.way + PI) * Basis(Vector3.RIGHT, tilt), p))
