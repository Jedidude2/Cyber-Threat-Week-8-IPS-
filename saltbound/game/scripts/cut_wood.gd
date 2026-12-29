class_name CutWood
extends RefCounted
## The cuts in one trunk, for shaders/trunk.gdshader to draw. Each cut is a wedge: everything that lies past two planes at
## once is gone. A flat end is a wedge with both planes the same. All of it is measured in the trunk's own space.

const MOST := 16 ## as many as the shader has room for

var _a: Array[Vector4] = []
var _b: Array[Vector4] = []
var _mid: Array[Vector4] = []
var _up: Array[Vector4] = []
var _paints: Array[ShaderMaterial] = []


## A paint of its own for something that shows these cuts.
func paint_for(m: MeshInstance3D) -> ShaderMaterial:
	var own := (m.material_override as ShaderMaterial).duplicate() as ShaderMaterial
	m.material_override = own
	_paints.append(own)
	_send(own)
	return own


func size() -> int:
	return _a.size()


## A wedge. mid: the middle of the trunk there. up: the way the trunk runs. out: the way the blade came from. thick: the
## trunk's radius. deep: how far in the wedge goes, measured from the bark. above and below: how steep its two sides are, 1 is
## halfway between flat and upright, and more is flatter.
func wedge(mid: Vector3, up: Vector3, out: Vector3, thick: float, deep: float, above: float, below: float) -> void:
	out = (out - up * out.dot(up)).normalized()
	var starts := thick - deep
	var na := out - up * above
	var nb := out + up * below
	var la := na.length()
	var lb := nb.length()
	na /= la
	nb /= lb
	_put(Vector4(na.x, na.y, na.z, starts / la + mid.dot(na)), Vector4(nb.x, nb.y, nb.z, starts / lb + mid.dot(nb)), mid, up, thick)


## A crack along the whole length of a log, narrow, the way an axe splits it. along: the way the log lies. out: the side it was hit on.
## aside: how far from the middle, towards along.cross(out). thin: a saw makes a much narrower one than an axe.
func split(along: Vector3, out: Vector3, thick: float, deep: float, aside := 0.0, thin := 5.5) -> void:
	var side := along.cross(out).normalized()
	var starts := thick - deep
	var na := out - side * thin
	var nb := out + side * thin
	var long := na.length()
	na /= long
	nb /= long
	_put(Vector4(na.x, na.y, na.z, (starts - aside * thin) / long), Vector4(nb.x, nb.y, nb.z, (starts + aside * thin) / long), Vector3.ZERO, along, thick)


## Whole again. The paints stay.
func clear() -> void:
	for list: Array in [_a, _b, _mid, _up]:
		list.clear()
	for paint in _paints:
		_send(paint)


## Nothing is left past this plane, on the side it faces.
func end(at: Vector3, facing: Vector3, up: Vector3, thick: float) -> void:
	var plane := Vector4(facing.x, facing.y, facing.z, at.dot(facing))
	_put(plane, plane, at, up, thick)


func _put(a: Vector4, b: Vector4, mid: Vector3, up: Vector3, thick: float) -> void:
	if _a.size() >= MOST: # the oldest one is well inside the others by now
		for list: Array in [_a, _b, _mid, _up]:
			list.pop_front()
	_a.append(a)
	_b.append(b)
	_mid.append(Vector4(mid.x, mid.y, mid.z, thick))
	_up.append(Vector4(up.x, up.y, up.z, 0.0))
	for paint in _paints:
		_send(paint)


## The same cuts for another piece of the same trunk.
func copy() -> CutWood:
	var other := CutWood.new()
	other._a = _a.duplicate()
	other._b = _b.duplicate()
	other._mid = _mid.duplicate()
	other._up = _up.duplicate()
	return other


func _send(paint: ShaderMaterial) -> void:
	paint.set_shader_parameter(&"cut_a", _full(_a))
	paint.set_shader_parameter(&"cut_b", _full(_b))
	paint.set_shader_parameter(&"cut_mid", _full(_mid))
	paint.set_shader_parameter(&"cut_up", _full(_up))
	paint.set_shader_parameter(&"many", _a.size())


static func _full(list: Array[Vector4]) -> PackedVector4Array:
	var out := PackedVector4Array(list)
	out.resize(MOST)
	return out
