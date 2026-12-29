extends RefCounted
## Everything under water: the paint for it, the Reef garden, coral in the lagoon and round the island, and the open sea bed.
## Called by build_scenes.gd, which is "b" here. Where each piece goes is worked out by tools/plant_reef.py.
##
## For other parts: Reef.crowd(b, home, "name", rows) plants many pieces, Reef.one(b, "sea_fan", Color("cc6cf4")) gives you a single one,
## and Reef.wet(b, material) gives any paint that includes caustics.gdshaderinc the light that plays under water.

const Reef := preload("res://workshop/build/reef.gd")
const FOLDER := "res://scenes/reef"
const PATCH := 7.2 ## metres. Pieces are drawn in squares this big
const NEAR := 9.5 ## nearer than this you see the real thing, further off the plain one
const SMALL := 6.5 ## the same, for pieces no bigger than a hand or two
const FAR := 46.0 ## and past this nothing, because the water hides it
const LITTLE: Array[String] = ["bush_coral", "urchin", "rubble", "brown_weed", "carnation_coral", "sun_coral", "sea_grass", "sea_grass_long", "anemone", "tube_sponge"]
const SHADOWS: Array[String] = ["table_coral", "barrel_sponge", "brain_coral", "sea_stone_a", "sea_stone_b", "sea_stone_c"]


## The paints. b.paint["reef"] is for coral and shells, "weed" for kelp and grass, "sea_fan", "reef_rock" and "sea_floor".
static func paint(b: SceneTree) -> void:
	if (b.get(&"paint") as Dictionary).has("reef"):
		return
	var net: Texture2D = b.tex("net")
	b.special("reef", "reef", {"picture": b.tex("reef"), "light_net": net, "sway": 0.55, "flutter": 0.045, "pale": 0.22})
	b.special("weed", "weed", {"picture": b.tex("reef"), "light_net": net, "sway": 1.7, "flutter": 0.07, "see_through": 0.65, "pale": 0.25, "bright": 1.35})
	b.special("sea_fan", "sea_fan", {"picture": b.tex("sea_fan"), "light_net": net, "sway": 0.7, "flutter": 0.02, "see_through": 0.45})
	b.special("reef_rock", "reef_rock", {"rock": b.tex("reef_rock"), "sand": b.tex("sand"), "strokes": b.tex("sea.png"), "light_net": net})
	b.special("sea_floor", "sea_floor", {"sand": b.tex("sand"), "strokes": b.tex("sea.png"), "light_net": net})
	for title: String in ["ground", "sea_bed", "bright_sand"]: # islands go on under water
		wet(b, b.paint[title])
		b.keep(b.paint[title], (b.paint[title] as Resource).resource_path)


## Which paint a piece wants.
static func paint_for(title: String) -> String:
	if title.begins_with("kelp") or title.begins_with("sea_grass") or title.begins_with("brown_weed"):
		return "weed"
	if title.begins_with("sea_fan"):
		return "sea_fan"
	if title.begins_with("sea_stone") or title.begins_with("eel_hole") or title.begins_with("fish_nest"):
		return "reef_rock"
	return "reef"


static func wet(b: SceneTree, m: ShaderMaterial) -> void:
	m.set_shader_parameter("light_net", b.tex("net"))


static func make(b: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	kelp_plant(b)
	garden(b)
	bed(b)


static func place(b: SceneTree, world: Node3D) -> void:
	(world.get_node("SeaBed") as MeshInstance3D).material_override = b.paint["sea_floor"]
	var g: Node3D = (load(FOLDER + "/reef_garden.tscn") as PackedScene).instantiate()
	var at: Vector2 = Places.ALL[&"reef"].at
	g.position = Vector3(at.x, 0.0, at.y)
	world.add_child(g)
	var floor_ := Node3D.new()
	floor_.name = "SeaFloor"
	floor_.set_script(load("res://scripts/sea_floor.gd"))
	var patches: Array[PackedScene] = []
	for file in ResourceLoader.list_directory(FOLDER + "/bed"):
		if file.ends_with(".tscn"):
			patches.append(load(FOLDER + "/bed/" + file))
	floor_.set("patches", patches)
	world.add_child(floor_)


## Coral, grass and weed in the lagoon, in the way into it and in the shallows all round.
static func on_island(b: SceneTree, island: Node3D) -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://workshop/reef_home.json"))
	var sea := Node3D.new()
	sea.name = "UnderWater"
	island.add_child(sea)
	for title: String in plan.pieces:
		crowd(b, sea, title, plan.pieces[title], "home")
	kelp_stand(b, sea, plan.marks.kelp)


static func kelp_stand(b: SceneTree, home: Node3D, rows: Array) -> void:
	var forest := Node3D.new()
	forest.name = "Kelp"
	home.add_child(forest)
	for p: Array in rows:
		var k: Node3D = (load(FOLDER + "/kelp_plant.tscn") as PackedScene).instantiate()
		k.name = "Kelp%d" % (forest.get_child_count() + 1)
		k.position = Vector3(p[0], p[1], p[2])
		k.rotation_degrees.y = p[3]
		k.scale = Vector3.ONE * float(p[4])
		forest.add_child(k)


# ---------------------------------------------------------------- the Reef garden

static func garden(b: SceneTree) -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://workshop/reef_garden.json"))
	var g := Node3D.new()
	g.name = "ReefGarden"
	var rock := StaticBody3D.new()
	rock.name = "Rock" # only "world", so that you can swim under it. See Player._get_out_of_the_ground
	g.add_child(rock)
	for i in range(1, 10):
		var m: MeshInstance3D = b.shown("reef_garden_%d" % i, "reef_rock", "Rock%d" % i)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rock.add_child(m)
		var c := CollisionShape3D.new()
		c.name = "Shape%d" % i
		c.shape = b.keep(m.mesh.create_trimesh_shape(), FOLDER + "/rock_%d.res" % i)
		rock.add_child(c)
	var shade: MeshInstance3D = b.shown("reef_garden_shade", "reef_rock", "Shade") # the real one has too many corners to draw them all again for the shadow
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	rock.add_child(shade)
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	ground.collision_layer = 16
	ground.collision_mask = 0
	var sheet := CollisionShape3D.new()
	sheet.name = "Shape"
	sheet.shape = b.keep(b.model("reef_garden_ground").create_trimesh_shape(), FOLDER + "/ground.res")
	ground.add_child(sheet)
	g.add_child(ground)
	var plants := Node3D.new()
	plants.name = "Plants"
	g.add_child(plants)
	for title: String in plan.pieces:
		crowd(b, plants, title, plan.pieces[title], "garden")
	for title: String in plan.marks:
		if title == "kelp":
			kelp_stand(b, g, plan.marks.kelp)
			continue
		var p: Array = plan.marks[title]
		var spot := Node3D.new()
		spot.name = title
		spot.position = Vector3(p[0], p[1], p[2])
		spot.rotation_degrees = Vector3(p[4], p[3], 0.0)
		g.add_child(spot)
		if title.begins_with("EelHole"):
			var hole := one(b, "eel_hole")
			hole.name = "Hole"
			spot.add_child(hole)
		if title.begins_with("NestSpot"):
			var nest := one(b, "fish_nest")
			nest.name = "Nest"
			spot.add_child(nest)
	b.pack(g, FOLDER + "/reef_garden.tscn")


## Patches for the open sea bed. scripts/sea_floor.gd lays them out.
static func bed(b: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER + "/bed")
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://workshop/reef_bed.json"))
	for title: String in plan:
		var g := Node3D.new()
		g.name = title.to_pascal_case()
		for piece: String in plan[title]:
			crowd(b, g, piece, plan[title][piece], title, 20.0)
		b.pack(g, "%s/bed/%s.tscn" % [FOLDER, title])


## A kelp plant that can be cut.
static func kelp_plant(b: SceneTree) -> void:
	var k := Node3D.new()
	k.name = "KelpPlant"
	k.set_script(load("res://scripts/kelp.gd"))
	var grown := Node3D.new()
	grown.name = "Grown"
	k.add_child(grown)
	for far: bool in [false, true]:
		var m: MeshInstance3D = b.shown("kelp_far" if far else "kelp", "weed", "Far" if far else "Near")
		m.custom_aabb = AABB(Vector3(-1.6, -0.2, -1.6), Vector3(3.2, 10.0, 3.2))
		between(m, far)
		grown.add_child(m)
	var stump: MeshInstance3D = b.shown("kelp_cut", "weed", "Stump")
	stump.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stump.visibility_range_end = FAR
	stump.hide()
	k.add_child(stump)
	var use := Area3D.new()
	use.name = "Use"
	use.collision_layer = 8
	use.collision_mask = 0
	use.monitoring = false
	use.set_script(load("res://scripts/use_spot.gd"))
	use.add_child(b.box_shape("Shape", Vector3(1.1, 8.6, 1.1), Vector3(0, 4.3, 0)))
	use.set("of", k)
	k.add_child(use)
	b.pack(k, FOLDER + "/kelp_plant.tscn")


# ---------------------------------------------------------------- planting

## Sets how far off a mesh is drawn: the real one up close, the plain one further off.
static func between(m: GeometryInstance3D, far: bool, near := NEAR) -> void:
	if far:
		m.visibility_range_begin = near
		m.visibility_range_begin_margin = 0.6
		m.visibility_range_end = FAR
	else:
		m.visibility_range_end = near
		m.visibility_range_end_margin = 0.6
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Many copies of one piece, in patches. rows: [x, y, z, then which way up as a quaternion x, y, z, w, size, and a tint r, g, b as on a screen]
static func crowd(b: SceneTree, home: Node3D, title: String, rows: Array, book: String, patch := PATCH) -> void:
	var patches := {}
	for r: Array in rows:
		var key := Vector2i(floori(r[0] / patch + (0.5 if patch > PATCH else 0.0)), floori(r[2] / patch + (0.5 if patch > PATCH else 0.0)))
		if not patches.has(key):
			patches[key] = []
		patches[key].append(r)
	var number := 0
	var plain := ResourceLoader.exists("res://assets/models/%s_far.obj" % title)
	for key: Vector2i in patches:
		number += 1
		var middle := Vector3.ZERO
		for r: Array in patches[key]:
			middle += Vector3(r[0], r[1], r[2]) / float(patches[key].size())
		var room: AABB
		for far: bool in ([false, true] if plain else [false]):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true # the browser version loses the tint without this
			mm.use_custom_data = true
			mm.mesh = b.model(title + "_far" if far else title)
			mm.instance_count = patches[key].size()
			if not far:
				room = AABB(middle, Vector3.ZERO)
			for i: int in patches[key].size():
				var r: Array = patches[key][i]
				var t := Transform3D(Basis(Quaternion(r[3], r[4], r[5], r[6])).scaled(Vector3.ONE * float(r[7])), Vector3(r[0], r[1], r[2]) - middle)
				mm.set_instance_transform(i, t)
				mm.set_instance_color(i, Color.WHITE)
				mm.set_instance_custom_data(i, Color(r[8], r[9], r[10], 1.0))
				if not far:
					room = room.merge(Transform3D(t.basis, t.origin + middle) * mm.mesh.get_aabb())
			var m := MultiMeshInstance3D.new()
			m.name = "%s%d%s" % [title.to_pascal_case(), number, "Far" if far else ""]
			m.position = middle
			m.multimesh = b.keep(mm, "%s/%s_%s_%d%s.res" % [FOLDER, book, title, number, "_far" if far else ""])
			m.material_override = b.paint[paint_for(title)]
			m.custom_aabb = AABB(room.position - middle, room.size).grow(0.35 if not title.begins_with("kelp") else 1.0) # the same for both, so that one goes just as the other comes
			between(m, far, SMALL if title in LITTLE else NEAR)
			if not plain:
				m.visibility_range_end = 22.0
			if title in SHADOWS and not far:
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			home.add_child(m)


## A single piece. The tint is a colour as it looks on a screen.
static func one(b: SceneTree, title: String, tint := Color.WHITE) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = b.model(title)
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_color(0, Color.WHITE)
	mm.set_instance_custom_data(0, Color(tint, 1.0))
	var m := MultiMeshInstance3D.new()
	m.name = title.to_pascal_case()
	m.multimesh = mm
	m.material_override = b.paint[paint_for(title)]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = FAR
	return m
