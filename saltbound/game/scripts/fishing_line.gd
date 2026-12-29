class_name FishingLine
extends MeshInstance3D
## A fishing line, from the tip of a rod to whatever is on the end of it. shaders/line.gdshader draws it: always turned to
## whoever is looking, and never too thin to see.

const REACH := 90.0 ## metres. It is only looked at when some of this is in view

var _paint: ShaderMaterial


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint = material_override.duplicate() # each line goes somewhere else
	material_override = _paint
	custom_aabb = AABB(Vector3.ONE * -REACH * 0.5, Vector3.ONE * REACH)


## "sag" is how far the middle hangs down, and less than nothing bows it up. It can't hang lower than "lie", where the water is.
## "shiver" is how much a tight line trembles.
func stretch(from: Vector3, to: Vector3, sag: float, lie := -100.0, shiver := 0.0) -> void:
	global_transform = Transform3D(Basis.IDENTITY, (from + to) * 0.5)
	_paint.set_shader_parameter(&"from", from)
	_paint.set_shader_parameter(&"to", to)
	_paint.set_shader_parameter(&"sag", sag)
	_paint.set_shader_parameter(&"lie", lie)
	_paint.set_shader_parameter(&"shiver", shiver)
