extends RefCounted
## Builds the rain, the curtain under a squall and the plankton. Called by build_scenes.gd, which is "b" here.


static func paint(b: SceneTree) -> void:
	b.special("rain", "rain", {})
	b.special("motes", "motes", {})
	b.special("squall", "squall", {"strokes": b.tex("sea.png")})
	b.special("spindrift", "spindrift", {"strokes": b.tex("sea.png")})
	b.special("deck_water", "deck_water", {"strokes": b.tex("sea.png")})


static func place(b: SceneTree, world: Node3D) -> void:
	var home := Node3D.new()
	home.name = "Rain"
	home.set_script(load("res://scripts/rain.gd"))
	world.add_child(home)
	home.set("island", world.get_node("Ambience").get("island"))
	home.set("streaks", _add(home, "Streaks", b.keep(strips([760, 760, 300], 3), "res://scenes/bits/rain.res"), b.paint["rain"]))
	home.set("motes", _add(home, "Motes", b.keep(strips([360], 8), "res://scenes/bits/motes.res"), b.paint["motes"]))
	home.set("spray", _add(home, "Spindrift", b.keep(strips([420], 5), "res://scenes/bits/spindrift.res"), b.paint["spindrift"]))
	home.set("curtain", _add(home, "Curtain", b.keep(tube(40, 5), "res://scenes/bits/curtain.res"), b.paint["squall"]))
	(home.get_node("Curtain") as MeshInstance3D).sorting_offset = -400.0 # behind everything else you can see through
	(world.get("ship") as Node).add_to_group(&"ships", true)
	var plankton := Node3D.new()
	plankton.name = "Plankton"
	plankton.set_script(load("res://scripts/plankton.gd"))
	world.add_child(plankton)


static func _add(home: Node3D, title: String, mesh: Mesh, paint: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = title
	m.mesh = mesh
	m.material_override = paint
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3(-5000, -100, -5000), Vector3(10000, 600, 10000)) # the shader puts it round whoever looks
	home.add_child(m)
	return m


## Loose strips for shaders/rain.gdshader, so many of each kind.
static func strips(kinds: Array, seed_with: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_with
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colours := PackedColorArray()
	var index := PackedInt32Array()
	for kind in kinds.size():
		for i: int in kinds[kind]:
			var at := Vector3(rng.randf(), rng.randf(), rng.randf())
			var colour := Color((i + rng.randf()) / kinds[kind], kind * 0.5, rng.randf(), 1.0)
			var first := verts.size()
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
				verts.append(at)
				uvs.append(corner)
				colours.append(colour)
			index.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])
	return _mesh(verts, uvs, index, colours)


## An upright tube with no ends, 1 across the half and 1 high.
static func tube(sides: int, floors: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	var normals := PackedVector3Array()
	for y in floors + 1:
		for i in sides + 1:
			var a := TAU * i / sides
			verts.append(Vector3(cos(a), float(y) / floors, sin(a)))
			normals.append(Vector3(cos(a), 0.0, sin(a)))
			uvs.append(Vector2(float(i) / sides, float(y) / floors))
	for y in floors:
		for i in sides:
			var a := y * (sides + 1) + i
			var c := a + sides + 1
			index.append_array([a, a + 1, c, a + 1, c + 1, c])
	return _mesh(verts, uvs, index, PackedColorArray(), normals)


static func _mesh(verts: PackedVector3Array, uvs: PackedVector2Array, index: PackedInt32Array, colours := PackedColorArray(), normals := PackedVector3Array()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	if not colours.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colours
	if not normals.is_empty():
		arrays[Mesh.ARRAY_NORMAL] = normals
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m
