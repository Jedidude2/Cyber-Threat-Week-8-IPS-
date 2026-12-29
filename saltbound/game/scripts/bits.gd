class_name Bits
extends RefCounted
## Little bursts: water thrown up, and splinters when wood gives way.


static var _kept: Dictionary[StringName, Mesh] = {} # or the graphics card would forget them each time the last one fades


static func splash(near: Node, where: Vector3, size: float) -> void:
	Plankton.stir(where, 0.5 + size, 1.0)
	_burst(near, where, &"drops", int(6 + 14 * size), 1.4 + 2.4 * size, 0.035 + 0.05 * size, 0.55 + 0.25 * size)


static func splinters(near: Node, where: Vector3, size := 1.0) -> void:
	_burst(near, where, &"chips", int(14 * size), 2.6 + size, 0.085, 0.9)


## A puff of dust, from a hammer blow or something set down hard.
static func dust(near: Node, where: Vector3, size := 1.0) -> void:
	_burst(near, where, &"dust", int(4 + 8 * size), 0.7 + 0.5 * size, 0.10 + 0.10 * size, 0.7, -0.4)


static func _burst(near: Node, where: Vector3, kind: StringName, amount: int, speed: float, size: float, long: float, fall := -8.5) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.explosiveness = 1.0
	p.amount = maxi(amount, 3)
	p.lifetime = long
	p.direction = Vector3.UP
	p.spread = 48.0
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, fall, 0)
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.angle_max = 360.0
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.6, 0.9))
	shrink.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = shrink
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12
	if not _kept.has(kind):
		_kept[kind] = load("res://scenes/bits/%s.res" % kind)
	p.mesh = _kept[kind]
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.finished.connect(p.queue_free)
	p.position = where # before it is added, or the first drops come out in the middle of the world
	near.get_tree().current_scene.add_child(p)
