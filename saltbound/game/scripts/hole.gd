class_name Hole
extends Node3D
## A hole somebody dug. It gets deeper with each spadeful, with the sand in a heap beside it, and in time the wind fills it in.
## The land itself is not changed: the hole is a drawing on a flat sheet, but one that is as deep as it looks. See shaders/hole.gdshader.

const DEPTHS: Array[float] = [0.0, 0.16, 0.36, 0.60] ## metres, after each spadeful
const WIDTHS: Array[float] = [0.0, 0.60, 0.82, 1.0] ## out of its full width

var stage := 0
var closing := false
var age := 0.0

var _deep := 0.0
var _wide := 0.0
var _heap := 0.0
var _lid := false
var _shut := 0.0
var _paint: ShaderMaterial

@onready var _sheet := $Sheet as MeshInstance3D
@onready var _lip := $Lip as Node3D
@onready var _pile := $Heap as Node3D


func _ready() -> void:
	_paint = _sheet.material_override.duplicate()
	_sheet.material_override = _paint
	_show()


## "away" points at whoever is digging. The heap goes to their right, out of their way.
func open(at: Vector3, normal: Vector3, away: Vector3, at_stage := 0, old := 0.0) -> void:
	var up := Vector3.UP.slerp(normal, 0.92).normalized()
	var side := Vector3(away.x, 0.0, away.z)
	side = Vector3.RIGHT if side.length() < 0.05 else side.normalized()
	var z := (side - up * side.dot(up)).normalized()
	global_transform = Transform3D(Basis(up.cross(z).normalized(), up, z), at)
	stage = at_stage
	age = old
	_deep = DEPTHS[stage]
	_wide = WIDTHS[stage]
	_heap = float(stage) / 3.0
	reset_physics_interpolation()
	_show()


func deeper() -> void:
	stage = mini(stage + 1, DEPTHS.size() - 1)
	age = 0.0


func show_lid() -> void:
	_lid = true
	_paint.set_shader_parameter(&"lid", 1.0)


func take_lid() -> void:
	_lid = false
	_paint.set_shader_parameter(&"lid", 0.0)


## Where the last spadeful lies, in the world.
func heap_top() -> Vector3:
	return to_global(_pile.position + Vector3(-0.16, 0.20 * maxf(_heap, 0.6), 0.16))


func fill_in() -> void:
	closing = true


func _process(delta: float) -> void:
	age += delta
	if age > TreasureHunt.FILLS_IN and not closing:
		closing = true
	if closing:
		_shut += delta / 9.0
		if _shut >= 1.0:
			queue_free()
			return
		_show()
		return
	var k := 1.0 - exp(-7.0 * delta)
	if absf(_deep - DEPTHS[stage]) > 0.001 or absf(_wide - WIDTHS[stage]) > 0.002:
		_deep = lerpf(_deep, DEPTHS[stage], k)
		_wide = lerpf(_wide, WIDTHS[stage], k)
		_heap = lerpf(_heap, stage / 3.0, k)
		_show()


func _show() -> void:
	var left := 1.0 - _shut
	_paint.set_shader_parameter(&"deep", maxf(_deep * left, 0.01))
	_paint.set_shader_parameter(&"wide", maxf(0.445 * _wide * minf(left * 1.6, 1.0), 0.01))
	var ring := maxf(_wide * minf(left * 1.6, 1.0), 0.02)
	_lip.scale = Vector3(ring, maxf((0.45 + 0.55 * _wide) * left, 0.02), ring)
	_sheet.visible = left > 0.05
	var big := maxf(pow(maxf(_heap, 0.0), 0.6) * 0.92, 0.02)
	_pile.scale = Vector3(big, maxf(big * left, 0.02), big)


func pack() -> Dictionary:
	var p := global_position
	var n := global_basis.y
	return {"x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "z": snappedf(p.z, 0.01), "nx": snappedf(n.x, 0.001), "ny": snappedf(n.y, 0.001), "nz": snappedf(n.z, 0.001),
		"turn": snappedf(rotation.y, 0.01), "stage": stage, "age": snappedf(age, 1.0), "lid": _lid}
