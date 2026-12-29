class_name RopeLine
extends MultiMeshInstance3D
## A rope between two points, hanging as much as you ask it to. Made of short straight bits that overlap.

const BITS := 18


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = multimesh.mesh
	many.instance_count = BITS
	multimesh = many
	custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))


func draw(from: Vector3, to: Vector3, sag: float) -> void:
	global_transform = Transform3D(Basis.IDENTITY, from)
	var end := to - from
	var last := Vector3.ZERO
	for i in BITS:
		var t := (i + 1.0) / BITS
		var p := end * t + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		var along := p - last
		var long := maxf(along.length(), 0.001)
		var up := along / long
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized()
		multimesh.set_instance_transform(i, Transform3D(Basis(side, up * (long * 1.04), side.cross(up)), (last + p) * 0.5))
		last = p
