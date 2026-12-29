class_name SpearBits
extends RefCounted
## What flies about when a spear is used: scales, sparks, sand, blood that hangs in the water and drifts off, and air.

static var _kept: Dictionary[StringName, Mesh] = {} # or the graphics card would forget them each time the last one fades


## Silver flakes that tumble down through the water. "way" is where the spear was going.
static func scales(near: Node, where: Vector3, way: Vector3, size := 1.0) -> void:
	var p := _some(&"scale", int(8 + 14 * size), 2.4)
	p.direction = -way
	p.spread = 70.0
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 1.5
	p.damping_min = 2.4
	p.damping_max = 3.6
	p.gravity = Vector3(0, -0.22, 0)
	p.scale_amount_min = 0.010 + 0.006 * size
	p.scale_amount_max = 0.018 + 0.016 * size
	_go(p, near, where)


## Off rock. Under water they are gone in a moment.
static func sparks(near: Node, where: Vector3, out: Vector3) -> void:
	var p := _some(&"spark", 12, 0.28)
	p.direction = out
	p.spread = 62.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 4.5
	p.damping_min = 6.0
	p.damping_max = 9.0
	p.gravity = Vector3(0, -1.5, 0)
	p.scale_amount_min = 0.012
	p.scale_amount_max = 0.030
	_go(p, near, where)
	sand(near, where, 0.4)


## A puff off the bottom.
static func sand(near: Node, where: Vector3, size := 1.0) -> void:
	var p := _some(&"sand", int(5 + 7 * size), 1.5)
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.75
	p.damping_min = 0.8
	p.damping_max = 1.2
	p.gravity = Vector3(0, -0.10, 0)
	p.scale_amount_min = 0.03
	p.scale_amount_max = 0.05 + 0.06 * size
	_swell(p)
	_go(p, near, where)


## Blood hangs where it was spilt, spreads out, and goes off with the current.
static func blood(near: Node, where: Vector3, size := 1.0) -> void:
	var p := _some(&"smoke", int(5 + 7 * size), 5.5)
	p.explosiveness = 0.75
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.03
	p.initial_velocity_max = 0.22
	p.damping_min = 0.10
	p.damping_max = 0.18
	var drift := Drift.of(near)
	p.gravity = Vector3(drift.flow.x, 0.05, drift.flow.y) * 0.035 if drift else Vector3(0, 0.01, 0)
	p.scale_amount_min = 0.10 + 0.05 * size
	p.scale_amount_max = 0.18 + 0.20 * size
	p.emission_sphere_radius = 0.05 + 0.06 * size
	_swell(p)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.85))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	fade.add_point(0.45, Color(1, 1, 1, 0.55))
	p.color_ramp = fade
	_go(p, near, where)


## Air that rises: all along the way a shot went, or out of somebody's mouth.
static func bubbles(near: Node, from: Vector3, to: Vector3, amount: int, size := 1.0) -> void:
	var p := _some(&"bubble", amount, 1.5)
	p.explosiveness = 0.9
	var middle := from.lerp(to, 0.5)
	var points := PackedVector3Array()
	for i in p.amount:
		points.append(from.lerp(to, randf()) - middle + Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 0.025)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	p.emission_points = points
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 0.08
	p.initial_velocity_max = 0.35
	p.gravity = Vector3(0, 0.5, 0)
	p.scale_amount_min = 0.007 * size
	p.scale_amount_max = 0.026 * size
	_go(p, near, middle)


static func _some(kind: StringName, amount: int, long: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = maxi(amount, 3)
	p.lifetime = long
	p.angle_max = 360.0
	p.angular_velocity_min = -200.0
	p.angular_velocity_max = 200.0
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.7, 0.8))
	shrink.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = shrink
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.05
	if not _kept.has(kind):
		_kept[kind] = load("res://scenes/bits/spear_%s.res" % kind)
	p.mesh = _kept[kind]
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.finished.connect(p.queue_free)
	return p


static func _swell(p: CPUParticles3D) -> void:
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(0.35, 0.8))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow


static func _go(p: CPUParticles3D, near: Node, where: Vector3) -> void:
	p.position = where # before it is added, or the first ones come out in the middle of the world
	p.emitting = true
	near.get_tree().current_scene.add_child(p)
