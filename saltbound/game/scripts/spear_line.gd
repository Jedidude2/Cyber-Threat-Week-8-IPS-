class_name SpearLine
extends MultiMeshInstance3D
## The thin line on a spear, from a hand to the end of the shaft. Made of short straight bits like RopeLine, but it is only a few
## millimetres thick, so far off it is drawn a little thicker than it is, or you couldn't see where your spear has gone.

const BITS := 24
const THICK := 0.0032 ## metres, half way through
const LEAST := 0.0011 ## and never less than this for each metre that it is away from whoever holds it


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = multimesh.mesh
	many.instance_count = BITS
	multimesh = many
	custom_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
	hide()


## sag: how far the middle hangs. curl: how loosely it lies in the water, in metres.
func draw(from: Vector3, to: Vector3, sag: float, curl: float, eye: Vector3) -> void:
	global_transform = Transform3D(Basis.IDENTITY, from)
	var end := to - from
	var side := end.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.001 else Vector3.RIGHT
	var clock := Time.get_ticks_msec() / 1000.0
	var last := Vector3.ZERO
	for i in BITS:
		var t := (i + 1.0) / BITS
		var bow := 4.0 * t * (1.0 - t)
		var p := end * t + Vector3.DOWN * sag * bow
		if curl > 0.0:
			p += (side * sin(t * 11.0 + clock * 0.9) + Vector3.UP * sin(t * 8.0 + clock * 0.7 + 1.0) * 0.6) * curl * bow
		var along := p - last
		var long := maxf(along.length(), 0.001)
		var up := along / long
		var x := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized()
		var middle := (last + p) * 0.5
		var wide := maxf(THICK, (from + middle).distance_to(eye) * LEAST) / THICK
		multimesh.set_instance_transform(i, Transform3D(Basis(x * wide, up * (long * 1.05), x.cross(up) * wide), middle))
		last = p
