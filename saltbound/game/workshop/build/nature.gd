extends RefCounted
## Builds plants, animals, the small islands and the new things adrift. Called by build_scenes.gd, which is "b" here.

const Adrift := preload("res://workshop/build/adrift.gd")

const ROCKS := Vector3(30.0, 0.0, -205.0)
const SANDBAR := Vector3(-130.0, 0.0, 70.0)
const HOME := Vector3(-27.0, 0.0, -50.0) ## the same as ISLAND in build_scenes.gd

## name: [texture, tint, shine]. Solid paint, the same as PAINT in build_scenes.gd.
const SOLID := {
	"stone_a": ["stone_a", Color(1.0, 1.0, 1.0), 0.0],
	"stone_b": ["stone_b", Color(1.0, 1.0, 1.0), 0.0],
	"stone_c": ["stone_c", Color(1.0, 1.0, 1.0), 0.0],
	"bleached": ["branch", Color(1.75, 1.70, 1.60), 0.0],
	"boat_wood": ["wood_grey", Color(1.35, 1.35, 1.30), 0.0],
}

## name: [picture, drawn leaf or a scan, options]. See shaders/foliage.gdshader.
const LEAVES := {
	"flax": ["leaf.png", true, {"fresh": Color(0.36, 0.50, 0.20), "dry": Color(0.68, 0.50, 0.26), "sway": 0.10, "sway_speed": 1.4}],
	"spinifex": ["leaf.png", true, {"fresh": Color(0.50, 0.57, 0.34), "dry": Color(0.84, 0.72, 0.44), "sway": 0.06, "sway_speed": 2.1}],
	"weed_shore": ["leaf.png", true, {"fresh": Color(0.30, 0.23, 0.10), "dry": Color(0.58, 0.44, 0.22), "sway": 0.0}],
	"vine": ["leaf.png", true, {"fresh": Color(0.34, 0.55, 0.17), "dry": Color(0.70, 0.56, 0.22), "sway": 0.02}],
	"petals": ["leaf.png", true, {"fresh": Color(0.76, 0.27, 0.60), "dry": Color(0.99, 0.88, 0.90), "sway": 0.03}],
	"hibiscus": ["leaf.png", true, {"fresh": Color(0.22, 0.44, 0.13), "dry": Color(0.78, 0.60, 0.20), "sway": 0.05, "sway_speed": 1.5}],
	"red_petals": ["leaf.png", true, {"fresh": Color(0.88, 0.13, 0.12), "dry": Color(1.0, 0.82, 0.30), "sway": 0.05, "sway_speed": 1.5}],
	"sea_lettuce": ["leaf.png", true, {"fresh": Color(0.45, 0.64, 0.22), "dry": Color(0.88, 0.78, 0.40), "sway": 0.03, "sway_speed": 1.8}],
	"nest_fern": ["leaf.png", true, {"fresh": Color(0.42, 0.62, 0.17), "dry": Color(0.62, 0.42, 0.18), "sway": 0.05, "sway_speed": 1.2}],
	"taro": ["leaf.png", true, {"fresh": Color(0.25, 0.50, 0.20), "dry": Color(0.80, 0.70, 0.30), "sway": 0.07, "sway_speed": 1.3}],
	"pandanus": ["leaf.png", true, {"fresh": Color(0.33, 0.50, 0.22), "dry": Color(0.68, 0.52, 0.28), "sway": 0.10, "sway_speed": 1.4}],
	"banana": ["leaf.png", true, {"fresh": Color(0.40, 0.62, 0.18), "dry": Color(0.64, 0.44, 0.20), "sway": 0.12, "sway_speed": 1.1}],
	"reeds": ["leaf.png", true, {"fresh": Color(0.42, 0.54, 0.24), "dry": Color(0.74, 0.62, 0.34), "sway": 0.12, "sway_speed": 1.9}],
	"fish_net": ["net_shore.png", false, {"fresh": Color(1.0, 1.0, 1.0), "sway": 0.0, "cut": 0.42}],
}

## What goes together: a list of [model, paint, where, turned in degrees, size]
const PARTS := {
	"stone_a": [["stone_a", "stone_a"]],
	"stone_b": [["stone_b", "stone_b"]],
	"stone_c": [["stone_c", "stone_c"]],
	"stick_a": [["stick_a", "branch"]],
	"stick_b": [["stick_b", "branch"]],
	"flax_full": [["flax_full", "flax"]],
	"flax_cut": [["flax_cut", "flax"]],
	"palm_lean": [["palm_lean", "bark"]],
	"umbrella": [["umbrella_cloth", "fabric"], ["umbrella_pole", "scuffed"]],
	"cooler": [["cooler", "scuffed"]],
	"dinghy": [["dinghy", "boat_wood"]],
	"driftwood_b": [["driftwood_b", "bleached"]],
	"crab_hole": [["crab_hole", "scuffed"]],
	"shell_cone": [["shell_cone", "scuffed"]],
	"shell_spire": [["shell_spire", "scuffed"]],
	"shell_fan": [["shell_fan", "scuffed"]],
	"starfish_shore": [["starfish_shore", "scuffed"]],
	"weed_line": [["weed_line", "weed_shore"]],
	"spinifex": [["spinifex", "spinifex"]],
	"vine": [["vine", "vine"], ["vine_flowers", "petals"]],
	"nest": [["nest", "branch"], ["eggs", "scuffed"]],
	"net_floats": [["net_floats", "scuffed"]],
	"grit_patch": [["grit_patch", "ground"]],
	"hibiscus": [["hibiscus", "hibiscus"], ["hibiscus_flowers", "red_petals"], ["hibiscus_wood", "branch"]],
	"sea_lettuce": [["sea_lettuce", "sea_lettuce"]],
	"nest_fern": [["nest_fern", "nest_fern"]],
	"taro": [["taro", "taro"]],
	"pandanus": [["pandanus_wood", "branch"], ["pandanus_heads", "pandanus"]],
	"banana": [["banana_stem", "scuffed"], ["banana_leaves", "banana"]],
	"reeds": [["reeds", "reeds"]],
	"old_frond": [["old_frond", "nest_fern"]],
}

static func make(b: SceneTree) -> void:
	for folder: String in ["places", "places/parts", "animals"]:
		DirAccess.make_dir_recursive_absolute("res://scenes/" + folder)
	adrift(b)
	birds(b)
	crabs(b)
	lizards(b)
	gull_rocks(b)
	sandbar(b)


## For workshop/make_icons.gd.
static func icons() -> Dictionary:
	return {"egg": [[["eggs", "scuffed"]], 20.0, 30.0, 0.0, 4.0]}


## Things worth more than a plank. How often each one comes is in LUCK in scripts/drift.gd.
static func adrift(b: SceneTree) -> void:
	Adrift.thing(b, &"tyre", "tyre", [["tyre", "tyre", Vector3(0, -0.02, 0), Vector3(83, 0, 4)]], 0.0, 0.36, {&"rubber": Vector2i(1, 2)})
	Adrift.thing(b, &"net_ball", "tangled net", [["net_ball", "scuffed", Vector3(0, -0.03, 0), Vector3.ZERO]], 0.0, 0.42, {&"rope": Vector2i(1, 2), &"twine": Vector2i(2, 3)})
	Adrift.thing(b, &"drum", "steel drum", [["barrel_steel", "barrel_steel", Vector3(0.44, -0.04, 0), Vector3(0, 0, 87)]], 0.0, 0.46, {&"scrap": Vector2i(2, 3)}, Vector2i(0, 1), 0.5)
	Adrift.thing(b, &"coconuts", "coconuts", [["coconut_husk", "husk", Vector3(0, -0.01, 0), Vector3(0, 0, 20)], ["coconut_husk", "husk", Vector3(0.24, -0.02, 0.10), Vector3(20, 70, 0)], ["coconut_husk", "husk", Vector3(-0.10, -0.02, 0.27), Vector3(0, 130, 40)]], 0.0, 0.40, {&"coconut": Vector2i(2, 3)})
	Adrift.thing(b, &"cooler", "cooler box", [["cooler", "scuffed", Vector3(0, -0.13, 0), Vector3(5, 0, 7)]], 0.0, 0.40, {&"plastic": Vector2i(2, 3)}, Vector2i(1, 2), 0.0)
	Adrift.thing(b, &"glass_float", "glass float", [["glass_float", "scuffed", Vector3.ZERO, Vector3.ZERO]], 0.0, 0.30, {&"glass": Vector2i(1, 1), &"rope": Vector2i(0, 1)})


static func place(_b: SceneTree, world: Node3D) -> void:
	for scene: String in ["places/gull_rocks", "places/sandbar", "animals/birds", "animals/crabs", "animals/lizards"]:
		world.add_child((load("res://scenes/%s.tscn" % scene) as PackedScene).instantiate())


## Shrubs, shells, crab holes and weed on the home island. Its middle is at the origin here.
static func on_island(b: SceneTree, island: Node3D) -> void:
	var plan := read("shore_plants")
	var shore := branch(island, "PlantsShore") # land.gd hides whatever is under a floor, in every branch that starts with Plants
	var frogs := Marker3D.new()
	frogs.name = "Frogs"
	frogs.set_script(load("res://scripts/frogs.gd"))
	frogs.position = Vector3(14.0, 0.0, 17.0) # the lagoon
	shore.add_child(frogs)
	var things := island.get_node(^"Things")
	for title: String in plan:
		match title:
			"hermit": # only a place for one to live, see crabs()
				continue
			"pandanus", "banana": # these have a trunk you can bump into
				for p: Array in plan[title]:
					var n := hard(b, title, "can", Vector3(0.16, 1.6, 0) if title == "pandanus" else Vector3(0.22, 1.7, 0), Vector3(0, 0.8, 0))
					n.name = "%s%d" % [title.to_pascal_case(), things.get_child_count() + 1]
					n.transform = b.place(p)
					for m: Node in n.get_children():
						if m is MeshInstance3D:
							(m as MeshInstance3D).visibility_range_end = 150.0
					things.add_child(n)
			_:
				var far: float = {"hibiscus": 120.0, "sea_lettuce": 110.0, "spinifex": 80.0, "taro": 70.0, "reeds": 70.0, "nest_fern": 50.0, "vine": 60.0, "weed_line": 60.0, "old_frond": 50.0}.get(title, 24.0)
				many(b, shore, "home", title, plan[title], far, title in ["hibiscus", "sea_lettuce", "taro", "spinifex", "nest_fern"], 20.0)


# ---------------------------------------------------------------- pieces both places use

## Something you can't walk through. "shape" is one of: box, can, hull, skin. A skin is exact, and fits things with holes in them.
static func hard(b: SceneTree, title: String, shape: String, size := Vector3.ZERO, middle := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title.to_pascal_case()
	var look := parts(b, title)
	for m in look.get_children():
		look.remove_child(m)
		body.add_child(m)
	look.free()
	var c := CollisionShape3D.new()
	c.name = "Shape"
	var mesh: Mesh = b.model((PARTS[title] as Array)[0][0])
	match shape:
		"box":
			var box := BoxShape3D.new()
			box.size = size
			c.shape = box
		"can":
			var can := CylinderShape3D.new()
			can.radius = size.x * 0.5
			can.height = size.y
			c.shape = can
		"hull":
			c.shape = mesh.create_convex_shape(true, true)
		"skin":
			c.shape = b.keep(mesh.create_trimesh_shape(), "res://scenes/places/parts/%s_shape.res" % title)
	c.position = middle
	body.add_child(c)
	return body


## Many copies of one small thing, in patches, so that the ones behind you or far off cost nothing.
static func many(b: SceneTree, home: Node3D, file: String, title: String, spots: Array, seen_from: float, shadow := false, patch := 16.0) -> void:
	var patches := {}
	for p: Array in spots:
		var key := Vector2i(floori(p[0] / patch), floori(p[2] / patch))
		if not patches.has(key):
			patches[key] = []
		patches[key].append(p)
	var number := 0
	for key: Vector2i in patches:
		number += 1
		for part: Array in PARTS[title]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = b.model(part[0])
			mm.instance_count = patches[key].size()
			for i: int in patches[key].size():
				mm.set_instance_transform(i, b.place(patches[key][i]))
			var m := MultiMeshInstance3D.new()
			m.name = "%s%d" % [(part[0] as String).to_pascal_case(), number]
			m.multimesh = b.keep(mm, "res://scenes/places/parts/%s_%s_%d.res" % [file, part[0], number])
			m.material_override = b.paint[part[1]]
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.visibility_range_end = seen_from + patch * 0.7
			home.add_child(m)


## One line of a planting list: where, turned how far, how big, and which way is up. See place() in build_scenes.gd.
static func put(at: Vector3, yaw := 0.0, size := 1.0, up := Vector3.UP, lean := 0.0) -> Array:
	return [at.x, at.y, at.z, yaw, size, up.x, up.y, up.z, lean]


static func mark(home: Node3D, title: String, at: Vector3) -> void:
	var m := Node3D.new()
	m.name = title
	m.position = at
	home.add_child(m)


static func branch(home: Node3D, title: String) -> Node3D:
	var n := Node3D.new()
	n.name = title
	home.add_child(n)
	return n


static func read(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://workshop/%s.json" % file))


# ---------------------------------------------------------------- Gull rocks

static func gull_rocks(b: SceneTree) -> void:
	var plan := read("gull_rocks")
	var place := Node3D.new()
	place.name = "GullRocks"
	place.position = ROCKS
	var rock := StaticBody3D.new() # not on the layer for ground: people can stand under an overhang here. See Player._get_out_of_the_ground
	rock.name = "Rock"
	place.add_child(rock)
	rock.add_child(b.shown("gull_rocks", "sea_rock", "Picture"))
	var c := CollisionShape3D.new()
	c.name = "Shape"
	c.shape = b.keep((b.model("gull_rocks") as Mesh).create_trimesh_shape(), "res://scenes/places/gull_rocks_shape.res")
	rock.add_child(c)

	var surf := MeshInstance3D.new()
	surf.name = "Surf"
	surf.mesh = b.keep(surf_mesh(plan.foam), "res://scenes/places/gull_rocks_surf.res")
	surf.material_override = b.paint["surf"]
	surf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surf.extra_cull_margin = 2.0
	place.add_child(surf)
	on_the_rocks(b, place, plan)
	b.pack(place, "res://scenes/places/gull_rocks.tscn")


## Nests, grit to dig in, tufts of grass, a pile of stones that somebody made, and a net that the sea left there.
static func on_the_rocks(b: SceneTree, place: Node3D, plan: Dictionary) -> void:
	var faces := (b.model("gull_rocks") as Mesh).get_faces()
	var table := Vector2(-16.5, 8.5)
	var things := branch(place, "Things")
	var spots := {"TreasureSpot1": Vector2(-16.0, 7.6), "TreasureSpot2": Vector2(-9.0, -12.7)}
	for title: String in spots:
		var on := on_top(faces, spots[title])
		var bank := StaticBody3D.new()
		bank.name = "Grit" + title.right(1)
		bank.collision_layer = 1 | 16 # it counts as ground, so that a spade can go in
		bank.position = on + Vector3.UP * 0.02
		bank.rotation.y = on.x
		bank.add_child(b.shown("grit_patch", "ground", "Bank"))
		var c := CollisionShape3D.new()
		c.name = "Shape"
		c.shape = (b.model("grit_patch") as Mesh).create_convex_shape(true, true)
		bank.add_child(c)
		things.add_child(bank)
		mark(place, title, on + Vector3.UP * 0.17)
	var nests := []
	var tufts := []
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	for deg: float in [12.0, 47.0, 88.0, 118.0, 225.0, 262.0, 300.0, 335.0]:
		var at := on_top(faces, table + Vector2.RIGHT.rotated(deg_to_rad(deg)) * dice.randf_range(3.3, 4.1))
		var nest := Area3D.new()
		nest.name = "Nest%d" % (things.get_child_count() + 1)
		nest.collision_layer = 8
		nest.collision_mask = 0
		nest.monitoring = false
		nest.set_script(load("res://scripts/gull_nest.gd"))
		nest.position = at + Vector3.DOWN * 0.02
		nest.rotation.y = dice.randf() * TAU
		nest.add_child(b.shown("nest", "branch", "Straw"))
		var eggs: MeshInstance3D = b.shown("eggs", "scuffed", "Eggs")
		nest.add_child(eggs)
		nest.set("eggs", eggs)
		nest.add_child(b.box_shape("Shape", Vector3(0.62, 0.30, 0.62), Vector3(0, 0.12, 0)))
		for m: MeshInstance3D in [nest.get_node(^"Straw"), eggs]:
			m.visibility_range_end = 70.0
		things.add_child(nest)
		var by := on_top(faces, table + Vector2.RIGHT.rotated(deg_to_rad(deg + dice.randf_range(10.0, 20.0))) * dice.randf_range(3.2, 4.4))
		if absf(by.y - at.y) < 0.5:
			tufts.append(put(by + Vector3.DOWN * 0.04, dice.randf() * 360.0, dice.randf_range(0.45, 0.75)))
	for p: Array in (plan.perches as Array).slice(0, 60, 9): # and on the high ledges
		nests.append(put(Vector3(p[0], p[1] - 0.03, p[2]), dice.randf() * 360.0, 1.0))
	var bushes := []
	for at: Vector2 in [table + Vector2(-3.6, -2.2), table + Vector2(3.1, 2.7), table + Vector2(-2.4, 3.5), Vector2(-12.5, 0.6), Vector2(-20.4, -10.6), Vector2(-19.3, -9.9)]:
		var on := on_top(faces, at)
		bushes.append(put(on + Vector3.DOWN * 0.05, at.x * 50.0, dice.randf_range(0.40, 0.62)))
	var plants := branch(place, "PlantsShore")
	many(b, plants, "rocks", "nest", nests, 60.0)
	many(b, plants, "rocks", "spinifex", tufts, 90.0, true)
	many(b, plants, "rocks", "sea_lettuce", bushes, 90.0, true)
	var pile := on_top(faces, table + Vector2(0.9, -3.0))
	var high := 0.0
	for one: Array in [["stone_b", 0.0, 1.35, 0.17], ["stone_a", 70.0, 1.30, 0.13], ["stone_c", 20.0, 1.25, 0.10], ["stone_a", 200.0, 0.95, 0.09], ["stone_c", 110.0, 0.85, 0.07], ["stone_b", 300.0, 0.55, 0.06]]:
		var stone: MeshInstance3D = b.shown(one[0], one[0], "Pile%d" % (things.get_child_count() + 1))
		stone.position = pile + Vector3(dice.randf_range(-0.02, 0.02), high, dice.randf_range(-0.02, 0.02))
		stone.rotation_degrees = Vector3(dice.randf_range(-5, 5), one[1], dice.randf_range(-5, 5))
		stone.scale = Vector3(one[2] * 1.25, one[2] * 0.85, one[2] * 1.25)
		high += one[3]
		things.add_child(stone)
	var net := MeshInstance3D.new()
	net.name = "OldNet"
	net.mesh = b.keep(draped_net(faces, Vector2(8.4, 12.4), 0.35, Vector2(4.6, 3.2)), "res://scenes/places/parts/old_net.res")
	net.material_override = b.paint["fish_net"]
	net.visibility_range_end = 70.0
	things.add_child(net)
	for at: Vector2 in [Vector2(6.6, 11.6), Vector2(9.7, 11.2), Vector2(10.3, 12.9)]:
		var floats: MeshInstance3D = b.shown("net_floats", "scuffed", "Floats%d" % (things.get_child_count() + 1))
		floats.position = on_top(faces, at) + Vector3.UP * 0.03
		floats.rotation.y = at.x * 3.0
		floats.visibility_range_end = 70.0
		things.add_child(floats)
	var breakers := Marker3D.new() # the sound of it, and spray
	breakers.name = "Breakers"
	breakers.set_script(load("res://scripts/breakers.gd"))
	var wet := PackedVector3Array()
	var foam: Dictionary = plan.foam
	for x in range(0, (foam.far as Array).size(), 5):
		for z in range(0, (foam.far[0] as Array).size(), 5):
			if foam.far[x][z] > 0.2 and foam.far[x][z] < 0.55:
				wet.append(Vector3(foam.x + x * float(foam.step), 0.0, foam.z + z * float(foam.step)))
	breakers.set("spots", wet)
	place.add_child(breakers)
	var colony := Marker3D.new() # all the birds at once
	colony.name = "Colony"
	colony.position = Vector3(-5.0, 12.0, -5.0)
	colony.set_script(load("res://scripts/breakers.gd"))
	colony.set("kind", &"colony")
	colony.set("loud", -14.0)
	colony.set("size", 16.0)
	place.add_child(colony)


## The highest point of a mesh above this spot.
static func on_top(faces: PackedVector3Array, at: Vector2) -> Vector3:
	var best := Vector3(at.x, -INF, at.y)
	var from := Vector3(at.x, 60.0, at.y)
	for i in range(0, faces.size(), 3):
		var p := faces[i]
		var q := faces[i + 1]
		var r := faces[i + 2]
		if (p.x < at.x and q.x < at.x and r.x < at.x) or (p.x > at.x and q.x > at.x and r.x > at.x) or (p.z < at.y and q.z < at.y and r.z < at.y) or (p.z > at.y and q.z > at.y and r.z > at.y):
			continue
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, Vector3.DOWN, p, q, r)
		if hit != null and (hit as Vector3).y > best.y:
			best = hit
	return best


## A net thrown over whatever is there.
static func draped_net(faces: PackedVector3Array, middle: Vector2, turn: float, size: Vector2) -> ArrayMesh:
	const STEP := 0.32
	var n := Vector2i(ceili(size.x / STEP), ceili(size.y / STEP))
	var high: Array[PackedFloat32Array] = []
	for i in n.x + 1:
		high.append(PackedFloat32Array())
		for j in n.y + 1:
			var p := middle + (Vector2(i, j) * STEP - size * 0.5).rotated(turn)
			high[i].append(maxf(on_top(faces, p).y, -1.3))
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n.x + 1:
		for j in n.y + 1:
			var most: float = high[i][j] # it hangs from the high points and does not fill the hollows
			for a: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var k := Vector2i(i, j) + a
				if k.x >= 0 and k.y >= 0 and k.x <= n.x and k.y <= n.y:
					most = maxf(most, high[k.x][k.y] - 0.22)
			var p := middle + (Vector2(i, j) * STEP - size * 0.5 + Vector2(sin(j * 1.3), sin(i * 1.1)) * 0.10).rotated(turn)
			s.set_normal(Vector3.UP)
			s.set_uv(Vector2(i, j) * STEP * 1.1)
			s.set_color(Color(1.0, 0.0, 0.0))
			s.add_vertex(Vector3(p.x, most + 0.05, p.y))
	for i in n.x:
		for j in n.y:
			if (i == 0 and j < 3) or (i == n.x - 1 and j > n.y - 3) or (i in [6, 7] and j == 4): # torn
				continue
			var a := i * (n.y + 1) + j
			for k: int in [a, a + n.y + 1, a + n.y + 2, a, a + n.y + 2, a + 1]:
				s.add_index(k)
	return s.commit()


## A sheet of water round the rocks, in small squares. Each point knows how far it is from the rock.
static func surf_mesh(foam: Dictionary) -> ArrayMesh:
	const REACH := 2.6
	var far: Array = foam.far
	var step: float = foam.step
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var known := {}
	var count := 0
	for x in far.size() - 1:
		for z in (far[0] as Array).size() - 1:
			var corners: Array[Vector2i] = [Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x + 1, z + 1), Vector2i(x, z + 1)]
			var nearest := INF
			var furthest := -INF
			for k in corners:
				nearest = minf(nearest, far[k.x][k.y])
				furthest = maxf(furthest, far[k.x][k.y])
			if nearest > REACH or furthest < -0.7:
				continue
			for k in corners:
				if not known.has(k):
					known[k] = count
					count += 1
					s.set_normal(Vector3.UP)
					s.set_uv(Vector2(maxf(far[k.x][k.y], 0.0), 0.0))
					s.add_vertex(Vector3(foam.x + k.x * step, 0.0, foam.z + k.y * step))
			for i: int in [0, 1, 2, 0, 2, 3]:
				s.add_index(known[corners[i]])
	return s.commit()


# ---------------------------------------------------------------- birds

## See tools/make_birds.py for the shapes, shaders/bird.gdshader for the wings and scripts/birds.gd for what they do.
static func birds(b: SceneTree) -> void:
	var plan := read("birds")
	var home := Node3D.new()
	home.name = "Birds"
	home.set_script(load("res://scripts/birds.gd"))
	for kind: String in ["gull", "tern", "wader"]:
		var d: Dictionary = plan[kind]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = threes(d.fly)
		a[Mesh.ARRAY_NORMAL] = threes(d.normal)
		var colours := PackedColorArray()
		for c in threes(d.colour):
			colours.append(Color(c.x, c.y, c.z))
		a[Mesh.ARRAY_COLOR] = colours
		a[Mesh.ARRAY_TEX_UV] = twos(d.uv)
		a[Mesh.ARRAY_TEX_UV2] = twos(d.part)
		a[Mesh.ARRAY_CUSTOM0] = PackedFloat32Array(d.stand)
		a[Mesh.ARRAY_INDEX] = PackedInt32Array(d.index)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.custom_aabb = AABB(Vector3(-0.8, -0.5, -0.5), Vector3(1.6, 1.0, 1.0))
		b.special(kind, "bird", {"wrist": d.wrist, "shoulder": d.shoulder, "neck": d.neck, "lift": d.lift})
		mesh.surface_set_material(0, b.paint[kind])
		home.set(kind, b.keep(mesh, "res://scenes/animals/%s.res" % kind))
	var perches := threes_in(read("gull_rocks").perches)
	var faces := (b.model("gull_rocks") as Mesh).get_faces()
	for i in 14: # the flat top, all round the nests
		perches.append(on_top(faces, Vector2(-16.5, 8.5) + Vector2.from_angle(i * 2.4) * (1.6 + 2.6 * fposmod(i * 0.618, 1.0))))
	home.set("rock_perches", moved(perches, ROCKS))
	home.set("bar_perches", moved(threes_in(read("sandbar_things").perches), SANDBAR))
	home.set("arch_perches", load("res://workshop/build/sites.gd").arch_perches())
	b.pack(home, "res://scenes/animals/birds.tscn")


## See tools/make_crabs.py for the shapes, shaders/crab.gdshader for how they walk and scripts/crab.gd for what they do.
static func crabs(b: SceneTree) -> void:
	var plan := read("crabs")
	var home := Node3D.new()
	home.name = "Crabs"
	home.set_script(load("res://scripts/crabs.gd"))
	for kind: String in ["ghost", "rock", "hermit"]:
		var d: Dictionary = plan[kind]
		var mesh := animal(d)
		b.special(kind + "_crab", "crab", {"strokes": b.tex("sea.png"), "forward": kind == "hermit", "stride": 0.012 if kind == "hermit" else 0.035, "spots": 0.35 if kind == "hermit" else 1.0})
		mesh.surface_set_material(0, b.paint[kind + "_crab"])
		home.set(kind, b.keep(mesh, "res://scenes/animals/%s_crab.res" % kind))
	var bar := read("sandbar_things")
	var shore := read("shore_plants")
	var holes := moved(threes_in(bar.things["crab_hole"]), SANDBAR)
	holes.append_array(moved(threes_in(shore["crab_hole"]), HOME))
	home.set("holes", holes)
	var strolls := moved(threes_in(shore["hermit"]), HOME)
	for i in 4:
		strolls.append(holes[i * 7 + 2] + Vector3(0.6, 0.0, 0.4))
	home.set("strolls", strolls)
	b.pack(home, "res://scenes/animals/crabs.tscn")


static func lizards(b: SceneTree) -> void:
	b.special("lizard", "lizard", {"strokes": b.tex("sea.png")})
	var mesh := animal(read("lizard").lizard)
	mesh.surface_set_material(0, b.paint["lizard"])
	var home := Node3D.new()
	home.name = "Lizards"
	home.set_script(load("res://scripts/lizards.gd"))
	home.set("mesh", b.keep(mesh, "res://scenes/animals/lizard.res"))
	b.pack(home, "res://scenes/animals/lizards.tscn")


## A mesh whose points know which part of the animal they are on. The numbers come from tools/make_crabs.py and make_lizard.py.
static func animal(d: Dictionary) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = threes(d.at)
	a[Mesh.ARRAY_NORMAL] = threes(d.normal)
	var colours := PackedColorArray()
	for c in threes(d.colour):
		colours.append(Color(c.x, c.y, c.z))
	a[Mesh.ARRAY_COLOR] = colours
	a[Mesh.ARRAY_TEX_UV] = twos(d.part)
	a[Mesh.ARRAY_CUSTOM0] = PackedFloat32Array(d.joint)
	a[Mesh.ARRAY_INDEX] = PackedInt32Array(d.index)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.custom_aabb = AABB(Vector3(-0.4, -0.3, -0.4), Vector3(0.8, 0.8, 1.2))
	return mesh


static func threes(flat: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in flat.size() / 3:
		out.append(Vector3(flat[i * 3], flat[i * 3 + 1], flat[i * 3 + 2]))
	return out


static func twos(flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in flat.size() / 2:
		out.append(Vector2(flat[i * 2], flat[i * 2 + 1]))
	return out


static func threes_in(rows: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for r: Array in rows:
		out.append(Vector3(r[0], r[1], r[2]))
	return out


static func moved(points: PackedVector3Array, by: Vector3) -> PackedVector3Array:
	return Transform3D(Basis.IDENTITY, by) * points


# ---------------------------------------------------------------- the sandbar

static func sandbar(b: SceneTree) -> void:
	var plan := read("sandbar_things")
	var place := Node3D.new()
	place.name = "Sandbar"
	place.position = SANDBAR
	var land := StaticBody3D.new()
	land.name = "Land"
	land.collision_layer = 1 | 16 # 16 is "ground". See Player._get_out_of_the_ground
	land.set_script(load("res://scripts/wet_sand.gd")) # you can dig there
	land.add_child(b.shown("sandbar", "bright_sand", "Ground"))
	var c := CollisionShape3D.new()
	c.name = "GroundShape"
	c.shape = b.keep((b.model("sandbar") as Mesh).create_trimesh_shape(), "res://scenes/places/sandbar_shape.res")
	land.add_child(c)
	place.add_child(land)
	var things := branch(place, "Things")
	var small := branch(place, "PlantsShore")
	for title: String in plan.things:
		var spots: Array = plan.things[title]
		match title:
			"palm_lean":
				var palm := lean_palm(b)
				palm.transform = b.place(spots[0])
				things.add_child(palm)
			"umbrella":
				var u := hard(b, title, "can", Vector3(0.09, 1.9, 0), Vector3(0, 0.95, 0))
				u.transform = b.place(spots[0]) * Transform3D(Basis.from_euler(Vector3(0.10, 0.0, 0.21)), Vector3.ZERO)
				things.add_child(u)
			"cooler":
				var box := hard(b, title, "box", Vector3(0.60, 0.35, 0.38), Vector3(0, 0.175, 0))
				box.transform = b.place(spots[0]) * Transform3D(Basis.from_euler(Vector3(0.05, 0.0, 0.09)), Vector3.ZERO)
				things.add_child(box)
			"dinghy":
				var boat := hard(b, title, "skin")
				boat.transform = b.place(spots[0]) * Transform3D(Basis.from_euler(Vector3(-0.40, 0.0, 0.09)), Vector3(0, -0.16, 0))
				things.add_child(boat)
			"driftwood_b", "boulder_c", "boulder_d":
				for p: Array in spots:
					var n: Node3D = hard(b, title, "hull") if title == "driftwood_b" else (load("res://scenes/props/%s.tscn" % title) as PackedScene).instantiate()
					n.name = "%s%d" % [title.to_pascal_case(), things.get_child_count() + 1]
					n.transform = b.place(p)
					things.add_child(n)
			_:
				var far := 26.0
				if title in ["spinifex", "vine", "weed_line", "sea_lettuce"]:
					far = 90.0
				many(b, small, "bar", title, spots, far, title in ["spinifex", "sea_lettuce"])
	for title: String in plan.marks:
		var at: Array = plan.marks[title]
		mark(place, title, Vector3(at[0], at[1], at[2]))
	var lapping := Marker3D.new()
	lapping.name = "Lapping"
	lapping.set_script(load("res://scripts/breakers.gd"))
	lapping.set("kind", &"shore")
	lapping.set("loud", -15.0)
	place.add_child(lapping)
	b.pack(place, "res://scenes/places/sandbar.tscn")


static func lean_palm(b: SceneTree) -> StaticBody3D:
	var palm := StaticBody3D.new()
	palm.name = "LeaningPalm"
	palm.add_child(b.shown("palm_lean", "bark", "Trunk"))
	var p := FileAccess.get_file_as_string("res://assets/models/palm_lean.tip").split_floats(" ")
	var points: Array[Vector3] = []
	for i in p.size() / 3:
		points.append(Vector3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2]))
	var crown: MeshInstance3D = b.shown("crown_a", "palm", "Leaves")
	crown.position = points[-1] - Vector3(0, 0.05, 0)
	crown.rotation_degrees = Vector3(0, 70, -14)
	palm.add_child(crown)
	for i in points.size() - 1:
		var c := CollisionShape3D.new()
		c.name = "TrunkShape%d" % (i + 1)
		var can := CapsuleShape3D.new()
		can.radius = 0.15
		can.height = points[i].distance_to(points[i + 1]) + 0.3
		c.shape = can
		c.transform = Transform3D(Basis(Quaternion(Vector3.UP, (points[i + 1] - points[i]).normalized())), (points[i] + points[i + 1]) * 0.5)
		palm.add_child(c)
	return palm


# ---------------------------------------------------------------- paint

static func paint(b: SceneTree) -> void:
	for title: String in SOLID:
		var s: Array = SOLID[title]
		b.special(title, "surface", {"picture": b.tex(s[0]), "tint": s[1], "shine": s[2]})
	for title: String in LEAVES:
		var l: Array = LEAVES[title]
		b.leaf(title, l[0], l[1], l[2])
	b.special("sea_rock", "rock", {"picture": b.tex("sea_rock"), "strokes": b.tex("sea.png"), "tint": Color(1.25, 1.30, 1.36)})
	b.special("surf", "surf", {"strokes": b.tex("sea.png")})
	(b.paint["surf"] as ShaderMaterial).render_priority = 4 # after the water
	b.keep(b.paint["surf"], "res://materials/surf.tres")
	var sand := (b.paint["ground"] as ShaderMaterial).duplicate() as ShaderMaterial
	sand.set_shader_parameter("sand_tint", Color(1.16, 1.13, 1.06))
	b.paint["bright_sand"] = b.keep(sand, "res://materials/bright_sand.tres")


## The parts of one thing put together, without anything that makes it work.
static func parts(b: SceneTree, title: String) -> Node3D:
	var whole := Node3D.new()
	whole.name = title.to_pascal_case()
	var list: Array = PARTS.get(title, [])
	if list.is_empty() and title.contains("/"): # any model with any paint, for a quick look
		list = [[title.get_slice("/", 0), title.get_slice("/", 1)]]
	for p: Array in list:
		var m: MeshInstance3D = b.shown(p[0], p[1])
		if p.size() > 2:
			m.position = p[2]
		if p.size() > 3:
			m.rotation_degrees = p[3]
		if p.size() > 4:
			m.scale = Vector3.ONE * (p[4] as float)
		whole.add_child(m)
	return whole
