class_name Ripples
extends MeshInstance3D
## Rings that run out over the water from a float or a fish. They lie on the waves, see shaders/ripple.gdshader.
## Add one to anything and call start() whenever something moves there. It hides itself when the rings have gone.

var _age := 1.0
var _long := 1.0
var _strong := 1.0
var _rings := 1


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()


## A new set of rings here, "wide" metres across when they are gone.
func start(where: Vector3, wide := 1.4, strong := 1.0, rings := 2, seconds := 1.5) -> void:
	global_transform = Transform3D(Basis.from_scale(Vector3(wide * 0.5, 1.0, wide * 0.5)), Vector3(where.x, 0.0, where.z))
	_age = 0.0
	_long = seconds
	_strong = strong
	_rings = rings
	show()


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta / _long
	if _age >= 1.35:
		hide()
		return
	set_instance_shader_parameter(&"ring", Vector4(_age, _strong, _rings - 1.0, 0.0))
