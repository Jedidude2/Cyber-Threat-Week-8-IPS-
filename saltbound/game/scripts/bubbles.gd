class_name Bubbles
extends RefCounted
## Air let go under water. It wobbles up and is gone at the surface.  Bubbles.let_out(near, where, how_much)  0.1 is a trickle.

static var _mesh: Mesh = null


static func let_out(near: Node, where: Vector3, how_much: float) -> void:
	var deep := Sea.height_at(where.x, where.z) - where.y
	if deep < 0.12:
		return
	if _mesh == null:
		_mesh = load("res://scenes/bits/air_bubble.res")
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.explosiveness = 0.55
	p.amount = int(3 + 15 * clampf(how_much, 0.0, 1.5))
	p.lifetime = clampf(deep / 1.1, 0.5, 4.5)
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 0.45
	p.initial_velocity_max = 1.15
	p.gravity = Vector3(0, 0.35, 0)
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.7 + 0.5 * how_much
	var swell := Curve.new()
	swell.add_point(Vector2(0.0, 0.5))
	swell.add_point(Vector2(0.15, 0.8))
	swell.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = swell
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.04 + 0.05 * how_much
	p.mesh = _mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.finished.connect(p.queue_free)
	p.position = where
	near.get_tree().current_scene.add_child(p)
