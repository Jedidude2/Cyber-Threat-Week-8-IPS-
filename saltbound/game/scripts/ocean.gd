class_name Ocean
extends MeshInstance3D
## The sheet of water you can see. It follows the camera, with small squares up close and big ones far away.
## With two players there are two of these, and each person sees only their own.

const NEAR_CELL := 0.5 ## size of the smallest squares, in metres
const NEAR_CELLS := 64 ## how many of them across
const RINGS := 8 ## each ring doubles the size
const SNAP := 8.0 ## it moves in jumps this big, so the water itself never appears to slide

@export var ship: Ship

var who: Player = null ## whose picture this is for. Nobody with one player, and then it follows whatever is looking

var _paint: ShaderMaterial


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 100 # after the cameras have moved
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mesh == null:
		mesh = _build()
	custom_aabb = AABB(Vector3(-5000, -20, -5000), Vector3(10000, 40, 10000))
	_paint = material_override as ShaderMaterial
	if ship:
		_paint.set_shader_parameter(&"ship_cells", ship.deck.map)


## Another sheet of the same water. It still has to go into the world.
func twin() -> Ocean:
	var other := Ocean.new()
	other.name = "Ocean2"
	other.ship = ship
	other.mesh = mesh
	other.material_override = material_override
	return other


## From now on only this person sees it. With nobody, everyone does. A twin that belongs to nobody goes away.
func belong_to(person: Player) -> void:
	who = person
	layers = who.own_layer if who else 1
	if who == null and name == &"Ocean2":
		queue_free()


func _process(_delta: float) -> void:
	var camera := who.camera if who else get_viewport().get_camera_3d()
	if camera:
		var p := camera.global_position
		global_position = Vector3(snappedf(p.x, SNAP), 0.0, snappedf(p.z, SNAP))
	if ship and _paint:
		_paint.set_shader_parameter(&"ship_inverse", Projection(ship.get_global_transform_interpolated().affine_inverse()))


func _build() -> ArrayMesh:
	var verts := PackedVector3Array()
	var index := PackedInt32Array()
	_ring(verts, index, NEAR_CELL, NEAR_CELLS, 0)
	var cell := NEAR_CELL
	for i in RINGS:
		cell *= 2.0
		_ring(verts, index, cell, NEAR_CELLS, NEAR_CELLS / 2)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


## One square ring of cells, with a hole in the middle for the finer ring inside it.
func _ring(verts: PackedVector3Array, index: PackedInt32Array, cell: float, cells: int, hole: int) -> void:
	var first := verts.size()
	var side := cells + 1
	var half := cells * 0.5
	for z in side:
		for x in side:
			verts.append(Vector3((x - half) * cell, 0.0, (z - half) * cell))
	var from := (cells - hole) / 2
	var to := from + hole
	for z in cells:
		for x in cells:
			if hole > 0 and x >= from and x < to and z >= from and z < to:
				continue
			var a := first + z * side + x
			var b := a + 1
			var c := a + side
			var d := c + 1
			# Squares that touch the finer ring need an extra point half way along that edge, or gaps show.
			var in_x := x >= from and x < to
			var in_z := z >= from and z < to
			if hole > 0 and in_x and z == from - 1:
				var m := _add(verts, (verts[c] + verts[d]) * 0.5)
				index.append_array([a, b, m, a, m, c, b, d, m])
			elif hole > 0 and in_x and z == to:
				var m := _add(verts, (verts[a] + verts[b]) * 0.5)
				index.append_array([a, m, c, m, d, c, m, b, d])
			elif hole > 0 and in_z and x == from - 1:
				var m := _add(verts, (verts[b] + verts[d]) * 0.5)
				index.append_array([a, b, m, a, m, c, m, d, c])
			elif hole > 0 and in_z and x == to:
				var m := _add(verts, (verts[a] + verts[c]) * 0.5)
				index.append_array([a, b, m, m, b, d, m, d, c])
			else:
				index.append_array([a, b, c, b, d, c])


func _add(verts: PackedVector3Array, p: Vector3) -> int:
	verts.append(p)
	return verts.size() - 1
