class_name SandBurst
extends RefCounted
## Sand off a spade.

static var _grain: Mesh = null


## "from" is where the blade is, and "eyes" the way you face. It goes up, back and past your right ear.
static func over_shoulder(near: Node, from: Vector3, eyes: Basis) -> void:
	var back := (eyes.z * 0.85 + Vector3.UP * 0.75 + eyes.x * 0.35).normalized()
	_throw(near, from, back, 26, 4.6, 16.0, 0.75)


static func puff(near: Node, from: Vector3) -> void:
	_throw(near, from, Vector3.UP, 14, 2.2, 50.0, 0.6)


static func _throw(near: Node, from: Vector3, way: Vector3, amount: int, speed: float, spread: float, long: float) -> void:
	if _grain == null:
		_grain = load("res://scenes/bits/sand.res")
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.explosiveness = 0.92
	p.amount = amount
	p.lifetime = long
	p.direction = way
	p.spread = spread
	p.initial_velocity_min = speed * 0.55
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.0, 0)
	p.angle_max = 360.0
	p.angular_velocity_min = -300.0
	p.angular_velocity_max = 300.0
	p.scale_amount_min = 0.018
	p.scale_amount_max = 0.055
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.09
	p.mesh = _grain
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.finished.connect(p.queue_free)
	p.position = from
	near.get_tree().current_scene.add_child(p)
