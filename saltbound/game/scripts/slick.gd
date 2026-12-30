class_name Slick
extends MeshInstance3D
## A film on the water or a stain on the boards: oil, blood or fish. It grows while "much" does. shaders/slick.gdshader draws it
## on top of the waves, or flat where "flat" is on. Scenes: scenes/jobs/slick.tscn and stain.tscn.

@export var wide := 2.4 ## metres across when it is all there
@export var colour := Color(0.30, 0.22, 0.12, 0.75)
@export var flat := false ## a stain on something solid

var much := 0.0 ## 0 to 1

var _mine: ShaderMaterial


func _ready() -> void:
	_mine = (material_override as ShaderMaterial).duplicate()
	material_override = _mine
	_mine.set_shader_parameter(&"colour", colour)
	_mine.set_shader_parameter(&"on_water", 0.0 if flat else 1.0)
	_mine.set_shader_parameter(&"seed", randf() * 40.0)
	top_level = not flat # it lies on the water, whatever the thing it comes from does
	visible = false


func paint(c: Color) -> void:
	colour = c
	if _mine:
		_mine.set_shader_parameter(&"colour", c)


func _process(_delta: float) -> void:
	visible = much > 0.02
	if not visible:
		return
	_mine.set_shader_parameter(&"much", much)
	if not flat:
		var from := get_parent() as Node3D
		var at := from.global_position if from else global_position
		global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(wide, 1.0, wide)), Vector3(at.x, 0.0, at.z))
