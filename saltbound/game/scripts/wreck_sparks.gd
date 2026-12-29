class_name WreckSparks
extends RefCounted
## Sparks from a broken cable: a few bright bits, a flash, and bubbles if it is under water.

static var _mesh: Mesh = null


static func burst(near: Node3D, where: Vector3) -> void:
	var under := where.y < -0.1
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.explosiveness = 0.9
	p.amount = 12
	p.lifetime = 0.5
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.6 if under else 3.4
	p.damping_min = 3.0 if under else 0.0
	p.damping_max = 5.0 if under else 0.0
	p.gravity = Vector3(0, -0.8 if under else -7.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.mesh = _kept()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.finished.connect(p.queue_free)
	p.position = where
	var home := near.get_tree().current_scene
	home.add_child(p)
	var flash := OmniLight3D.new()
	flash.light_color = Color(0.75, 0.88, 1.0)
	flash.light_energy = 3.5
	flash.omni_range = 5.5
	flash.position = where
	home.add_child(flash)
	var t := flash.create_tween()
	t.tween_property(flash, ^"light_energy", 0.4, 0.05)
	t.tween_property(flash, ^"light_energy", 2.6, 0.03)
	t.tween_property(flash, ^"light_energy", 0.0, 0.14)
	t.tween_callback(flash.queue_free)
	if under:
		Bits.splash(near, where, 0.12)


static func _kept() -> Mesh:
	if _mesh == null:
		var m := SphereMesh.new()
		m.radius = 0.012
		m.height = 0.024
		m.radial_segments = 4
		m.rings = 2
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = Color(1.0, 0.95, 0.70)
		m.material = paint
		_mesh = m
	return _mesh
