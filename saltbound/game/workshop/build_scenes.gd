extends SceneTree
## Puts the meshes, textures and scripts together into scenes you can open in the editor.
## Run:  godot --path game --script res://workshop/build_scenes.gd
## Do not add --headless: with no picture being drawn, the lists of grass and plants come out empty.
##
## Only needed if the art changes. Once you start editing scenes by hand, stop running this: it writes over them.
##
## Every script in workshop/build is a part of this and is found by itself. A part may have any of these:
##   static func paint(b)                 makes paints that other parts may want, before anything else is built
##   static func make(b)                  builds and saves its own scenes
##   static func in_hands(b, hands)       adds a tool to a player's hands: its node, and "<Tool>InHand" under Right or Left
##   static func on_player(b, player)     adds a part to a player
##   static func on_screen(b, hud)        adds something to a player's screen
##   static func on_island(b, island)     adds something to the home island. Its middle is at the origin here
##   static func place(b, world)          puts things into the world

const SUN_TURN := 62.0 ## degrees to the right of where you first look
const SUN_HEIGHT := 23.0
const SKY_SUN := 0.618 ## where the sun sits in the sky picture, as a fraction of its width
const ISLAND := Vector3(-27.0, 0.0, -50.0)
const TOWN := Vector3(262.0, 0.0, -476.0)

const SURFACE := "res://shaders/surface.gdshader"
const LEAF := "res://shaders/foliage.gdshader"

## name: [texture, tint, shine]
const PAINT := {
	"barrel_blue": ["barrel_blue", Color(1.0, 1.0, 1.0), 0.25],
	"barrel_red": ["barrel_red", Color(1.0, 1.0, 1.0), 0.2],
	"barrel_steel": ["barrel_steel", Color(1.0, 1.0, 1.0), 0.2],
	"jerrycan": ["jerrycan", Color(1.0, 1.0, 1.0), 0.2],
	"jerrycan_green": ["jerrycan_green", Color(1.0, 1.0, 1.0), 0.2],
	"tyre": ["tyre", Color(1.9, 1.9, 1.9), 0.0],
	"lifebuoy": ["lifebuoy", Color(1.0, 1.0, 1.0), 0.0],
	"toolbox": ["toolbox", Color(1.0, 1.0, 1.0), 0.25],
	"crate_wood": ["crate_wood", Color(1.0, 1.0, 1.0), 0.0],
	"crate_yellow": ["crate_yellow", Color(1.25, 0.86, 0.26), 0.1],
	"crate_red": ["crate_red", Color(1.0, 1.0, 1.0), 0.1],
	"lantern": ["lantern", Color(1.0, 1.0, 1.0), 0.3],
	"buoy": ["buoy", Color(1.0, 1.0, 1.0), 0.1],
	"bucket": ["bucket", Color(1.0, 1.0, 1.0), 0.2],
	"boulder_a": ["boulder_a", Color(1.0, 1.0, 1.0), 0.0],
	"boulder_b": ["boulder_b", Color(1.0, 1.0, 1.0), 0.0],
	"boulder_c": ["boulder_c", Color(1.0, 1.0, 1.0), 0.0],
	"boulder_d": ["boulder_d", Color(1.0, 1.0, 1.0), 0.0],
	"driftwood": ["driftwood", Color(1.0, 1.0, 1.0), 0.0],
	"branch": ["branch", Color(1.0, 1.0, 1.0), 0.0],
	"wood": ["wood", Color(1.0, 1.0, 1.0), 0.0],
	"rope": ["rope.png", Color(1.0, 1.0, 1.0), 0.0],
	"bark": ["bark", Color(1.0, 1.0, 1.0), 0.0],
	"container_red": ["paint_red", Color(1.0, 1.0, 1.0), 0.15],
	"container_teal": ["paint_teal", Color(1.0, 1.0, 1.0), 0.15],
	"container_yellow": ["paint_yellow", Color(1.0, 1.0, 1.0), 0.15],
	"sapling_bark": ["sapling_bark", Color(1.0, 1.0, 1.0), 0.0],
	"iron": ["iron", Color(0.68, 0.68, 0.70), 0.25],
	"scuffed": ["scuffed", Color(1.0, 1.0, 1.0), 0.15], # these two take their colour from the mesh
	"fabric": ["fabric", Color(1.0, 1.0, 1.0), 0.0],
}

## Painted for things in your hands as well, as "wood_held" and so on. See shaders/held.gdshader.
const HELD: Array[String] = ["wood", "rope", "iron", "scuffed", "fabric"]

## Solid shapes for the things you can bump into: [kind, size, middle]
const SOLID := {
	"barrel_red": ["can", Vector3(0.56, 0.88, 0), Vector3(0, 0.44, 0)],
	"barrel_steel": ["can", Vector3(0.62, 0.93, 0), Vector3(0, 0.465, 0)],
	"jerrycan": ["box", Vector3(0.34, 0.45, 0.17), Vector3(0, 0.225, 0)],
	"jerrycan_green": ["box", Vector3(0.34, 0.48, 0.17), Vector3(0, 0.24, 0)],
	"toolbox": ["box", Vector3(0.40, 0.28, 0.27), Vector3(0, 0.14, 0)],
	"crate_wood": ["box", Vector3(0.53, 0.46, 1.17), Vector3(0, 0.23, 0)],
	"crate_yellow": ["box", Vector3(0.51, 0.25, 0.41), Vector3(0, 0.125, 0)],
	"crate_red": ["box", Vector3(0.30, 0.26, 0.41), Vector3(0, 0.13, 0)],
	"bucket": ["can", Vector3(0.34, 0.36, 0), Vector3(0, 0.18, 0)],
	"boulder_a": ["hull", Vector3.ZERO, Vector3.ZERO],
	"boulder_b": ["hull", Vector3.ZERO, Vector3.ZERO],
	"boulder_c": ["hull", Vector3.ZERO, Vector3.ZERO],
	"boulder_d": ["hull", Vector3.ZERO, Vector3.ZERO],
	"driftwood": ["hull", Vector3.ZERO, Vector3.ZERO],
	"container": ["box", Vector3(6.06, 2.57, 2.44), Vector3(0, 1.285, 0)],
	"tyre": ["box", Vector3(0.58, 0.58, 0.17), Vector3.ZERO],
}

const FIRST: Array[String] = ["pieces", "adrift"] ## parts that others build on
const LAST: Array[String] = ["treasure", "danger", "people", "residents", "shark", "craft", "screen"] ## and parts that look at what the others made, or ask them to add to it

var paint: Dictionary[String, Material] = {}
var parts: Array[GDScript] = []
var sun_dir: Vector3
var sky_turn: float


func _initialize() -> void:
	for d: String in ["materials", "scenes/props", "scenes/plants", "scenes/pieces", "scenes/adrift", "scenes/bits", "scenes/house", "scenes/catch", "scenes/loose", "scenes/treasure"]:
		DirAccess.make_dir_recursive_absolute("res://" + d)
	var a := deg_to_rad(SUN_TURN)
	var h := deg_to_rad(SUN_HEIGHT)
	sun_dir = Vector3(sin(a) * cos(h), sin(h), -cos(a) * cos(h))
	sky_turn = fposmod(SKY_SUN - SUN_TURN / 360.0, 1.0)
	find_parts()
	make_paint()
	ask(&"paint", [self])
	make_props()
	ask(&"make", [self])
	make_island()
	make_world()
	var check: MultiMesh = load("res://scenes/plants/grass_a_1.res")
	print("all scenes built, first grass patch holds ", check.buffer.size() / 12, " of ", check.instance_count)
	quit()


# ---------------------------------------------------------------- the parts

func find_parts() -> void:
	var names: Array[String] = FIRST.duplicate()
	for file in DirAccess.get_files_at("res://workshop/build"):
		var title := file.get_basename()
		if file.ends_with(".gd") and title not in FIRST and title not in LAST:
			names.append(title)
	for title in names + LAST:
		if FileAccess.file_exists("res://workshop/build/%s.gd" % title):
			parts.append(load("res://workshop/build/%s.gd" % title))


## Calls this function in every part that has it.
func ask(what: StringName, with: Array) -> void:
	for part in parts:
		if part.get_script_method_list().any(func(m: Dictionary) -> bool: return m.name == what):
			part.callv(what, with)


# ---------------------------------------------------------------- helpers

func tex(title: String) -> Texture2D:
	var file := title if title.contains(".") else title + ".webp"
	return load("res://assets/textures/" + file)


func model(title: String) -> Mesh:
	return load("res://assets/models/%s.obj" % title)


func keep(r: Resource, path: String) -> Resource:
	if r is ShaderMaterial:
		# Colours left at their default are treated differently by the two renderers, so write every one down.
		var m := r as ShaderMaterial
		for u: Dictionary in m.shader.get_shader_uniform_list():
			if u.type == TYPE_COLOR and m.get_shader_parameter(u.name) == null:
				m.set_shader_parameter(u.name, RenderingServer.shader_get_parameter_default(m.shader.get_rid(), u.name))
	var err := ResourceSaver.save(r, path)
	if err != OK:
		push_error("could not save " + path)
	r.take_over_path(path)
	return r


func pack(root: Node, path: String) -> PackedScene:
	_own(root, root)
	var p := PackedScene.new()
	p.pack(root)
	var err := ResourceSaver.save(p, path)
	if err != OK:
		push_error("could not save " + path)
	root.free()
	return load(path)


func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		if c.scene_file_path == "":
			_own(c, root)


func shown(mesh_name: String, material: String, title := "") -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = title if title != "" else mesh_name.to_pascal_case()
	m.mesh = model(mesh_name)
	m.material_override = paint[material]
	return m


func solid(title: String) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.name = title.to_pascal_case() + "Shape"
	var s: Array = SOLID[title]
	match s[0]:
		"can":
			var can := CylinderShape3D.new()
			can.radius = s[1].x * 0.5
			can.height = s[1].y
			c.shape = can
		"box":
			var b := BoxShape3D.new()
			b.size = s[1]
			c.shape = b
		"hull":
			c.shape = model(title).create_convex_shape(true, true)
	c.position = s[2]
	return c


func paint_for(title: String) -> String:
	if title.begins_with("branch"):
		return "branch"
	if title == "container":
		return "container_red"
	return title


# ---------------------------------------------------------------- materials

func make_paint() -> void:
	for title: String in PAINT:
		var m := ShaderMaterial.new()
		m.shader = load(SURFACE)
		m.set_shader_parameter("picture", tex(PAINT[title][0]))
		m.set_shader_parameter("tint", PAINT[title][1])
		m.set_shader_parameter("shine", PAINT[title][2])
		paint[title] = keep(m, "res://materials/%s.tres" % title)
	for title in HELD:
		var m := paint[title].duplicate() as ShaderMaterial
		m.shader = load("res://shaders/held.gdshader")
		paint[title + "_held"] = keep(m, "res://materials/%s_held.tres" % title)
	special("clear", "clear", {})
	special("bottle", "clear", {"tint": Color(0.86, 0.95, 0.97), "cover": 0.16, "line": 1.0})
	special("water", "surface", {"picture": tex("scuffed"), "tint": Color(0.13, 0.60, 0.72), "hatching": 0.0, "shine": 0.3})
	special("ghost", "ghost", {})
	special("ghost_no", "ghost", {"pen": Color(1.0, 0.34, 0.22)})
	leaf("palm", "leaf.png", true, {"fresh": Color(0.40, 0.56, 0.18), "dry": Color(0.72, 0.55, 0.26), "sway": 0.20})
	leaf("grass", "leaf.png", true, {"fresh": Color(0.45, 0.58, 0.20), "dry": Color(0.80, 0.68, 0.34), "sway": 0.10, "sway_speed": 1.9})
	leaf("fern", "fern", false, {"fresh": Color(1.15, 1.15, 1.0), "sway": 0.05, "sway_from_height": true})
	leaf("broadleaf", "broadleaf", false, {"fresh": Color(1.15, 1.15, 1.0), "sway": 0.05, "sway_from_height": true})
	leaf("sapling_leaves", "sapling_leaves", false, {"fresh": Color(1.15, 1.15, 1.0), "sway": 0.04, "sway_from_height": true})

	var cloth := ShaderMaterial.new()
	cloth.shader = load("res://shaders/cloth.gdshader")
	cloth.set_shader_parameter("picture", tex("cloth"))
	paint["cloth"] = keep(cloth, "res://materials/cloth.tres")
	special("flag", "cloth", {"picture": tex("cloth"), "flies": true})

	var ground := ShaderMaterial.new()
	ground.shader = load("res://shaders/terrain.gdshader")
	ground.set_shader_parameter("sand", tex("sand"))
	ground.set_shader_parameter("soil", tex("soil"))
	ground.set_shader_parameter("strokes", tex("sea.png"))
	paint["ground"] = keep(ground, "res://materials/ground.tres")
	var bed := ground.duplicate() as ShaderMaterial
	bed.set_shader_parameter("soil_amount", 0.0)
	bed.set_shader_parameter("sand_tint", Color(0.55, 0.62, 0.62))
	paint["sea_bed"] = keep(bed, "res://materials/sea_bed.tres")

	var sea := ShaderMaterial.new()
	sea.shader = load("res://shaders/ocean.gdshader")
	sea.set_shader_parameter("strokes", tex("sea.png"))
	sky_pictures(sea)
	sea.render_priority = -50
	paint["sea"] = keep(sea, "res://materials/sea.tres")

	var ink := ShaderMaterial.new()
	ink.shader = load("res://shaders/outline.gdshader")
	ink.render_priority = -100 # before the water, so water covers lines that are below it
	paint["ink"] = keep(ink, "res://materials/ink_outline.tres")

	var ink_leaves := ink.duplicate() as ShaderMaterial
	ink_leaves.shader = load("res://shaders/outline_leaves.gdshader")
	paint["ink_leaves"] = keep(ink_leaves, "res://materials/ink_leaves.tres")

	var glass := ShaderMaterial.new()
	glass.shader = load("res://shaders/glass.gdshader")
	paint["glass"] = keep(glass, "res://materials/lantern_glass.tres")

	for t: String in ["town", "town_lights"]:
		var town := ShaderMaterial.new()
		town.shader = load("res://shaders/town.gdshader")
		town.set_shader_parameter("glow", 2.2 if t == "town_lights" else 0.0)
		paint[t] = keep(town, "res://materials/%s.tres" % t)


## The clouds, for the sky and for the sea that mirrors it. See shaders/sky_paint.gdshaderinc.
func sky_pictures(m: ShaderMaterial) -> void:
	m.set_shader_parameter("picture", tex("sky.jpg"))
	for kind: String in ["evening", "fair", "storm"]:
		m.set_shader_parameter("clouds_" + kind, tex("clouds_" + kind))


func special(title: String, shader: String, options: Dictionary) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	for k: String in options:
		m.set_shader_parameter(k, options[k])
	paint[title] = keep(m, "res://materials/%s.tres" % title)


func leaf(title: String, picture: String, drawn: bool, options: Dictionary) -> void:
	var m := ShaderMaterial.new()
	m.shader = load(LEAF)
	m.set_shader_parameter("picture", tex(picture))
	m.set_shader_parameter("drawn_leaf", drawn)
	for k: String in options:
		m.set_shader_parameter(k, options[k])
	paint[title] = keep(m, "res://materials/%s.tres" % title)


# ---------------------------------------------------------------- things

func make_props() -> void:
	for title: String in SOLID:
		var body := StaticBody3D.new()
		body.name = title.to_pascal_case()
		body.add_child(shown(title, paint_for(title), "Picture"))
		body.add_child(solid(title))
		pack(body, "res://scenes/props/%s.tscn" % title)
	for title: String in ["lifebuoy", "buoy", "branch_a", "branch_b", "rope_coil"]:
		var n := shown(title, "rope" if title == "rope_coil" else paint_for(title))
		pack(n, "res://scenes/props/%s.tscn" % title)
	for k: String in ["a", "b", "c"]:
		var palm := StaticBody3D.new()
		palm.name = "Palm" + k.to_upper()
		palm.add_child(shown("palm_" + k, "bark", "Trunk"))
		var t := FileAccess.get_file_as_string("res://assets/models/palm_%s.tip" % k).split_floats(" ")
		var tip := Vector3(t[0], t[1], t[2])
		var crown := shown("crown_b" if k == "b" else "crown_a", "palm", "Leaves")
		crown.position = tip - Vector3(0, 0.05, 0)
		crown.rotation_degrees.y = {"a": 0.0, "b": 40.0, "c": 200.0}[k]
		crown.scale = Vector3.ONE * {"a": 1.0, "b": 0.95, "c": 0.86}[k]
		palm.add_child(crown)
		# two leaning posts are close enough to the bend of the trunk
		var last := Vector3(0, -0.3, 0)
		var middle := Vector3(tip.x * 0.31, tip.y * 0.5, tip.z * 0.31)
		for pair: Array in [[last, middle], [middle, tip]]:
			var c := CollisionShape3D.new()
			var can := CylinderShape3D.new()
			can.radius = 0.15
			can.height = (pair[0] as Vector3).distance_to(pair[1])
			c.shape = can
			c.name = "TrunkShape%d" % palm.get_child_count()
			var up := ((pair[1] as Vector3) - (pair[0] as Vector3)).normalized()
			c.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), ((pair[0] as Vector3) + (pair[1] as Vector3)) * 0.5)
			palm.add_child(c)
		pack(palm, "res://scenes/props/palm_%s.tscn" % k)
	# the lantern: something you can use
	var l := Area3D.new()
	l.name = "Lantern"
	l.collision_layer = 8
	l.collision_mask = 0
	l.monitoring = false
	l.set_script(load("res://scripts/lantern.gd"))
	var body := shown("lantern", "lantern", "Picture")
	l.add_child(body)
	var glass := shown("lantern_glass", "glass", "Glass")
	glass.material_override = paint["glass"].duplicate()
	glass.position = Vector3(0, 0.0, 0)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.add_child(glass)
	var lamp := OmniLight3D.new()
	lamp.name = "Light"
	lamp.light_color = Color(1.0, 0.70, 0.36)
	lamp.omni_range = 7.5
	lamp.omni_attenuation = 1.3
	lamp.light_energy = 1.6
	lamp.position = Vector3(0, 0.12, 0)
	l.add_child(lamp)
	var c := CollisionShape3D.new()
	c.name = "UseShape"
	var ball := SphereShape3D.new()
	ball.radius = 0.24
	c.shape = ball
	c.position = Vector3(0, 0.14, 0)
	l.add_child(c)
	l.set("light", lamp)
	l.set("glass", glass)
	pack(l, "res://scenes/props/lantern.tscn")


func box_shape(title: String, size: Vector3, at: Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.name = title
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = at
	return c


# ---------------------------------------------------------------- the home island

func make_island() -> void:
	var island := Node3D.new()
	island.name = "HomeIsland"
	var land := StaticBody3D.new()
	land.name = "Land"
	land.collision_layer = 1 | 16 # 16 is "ground". See Player._get_out_of_the_ground
	var ground := shown("island", "ground", "Ground")
	land.add_child(ground)
	var c := CollisionShape3D.new()
	c.name = "GroundShape"
	c.shape = keep(model("island").create_trimesh_shape(), "res://scenes/plants/ground_shape.res")
	land.add_child(c)
	island.add_child(land)

	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://workshop/island_plants.json"))
	var many := {
		"grass_a": ["grass", false], "grass_b": ["grass", false], "palm_young": ["palm", true], "fern_a": ["fern", true], "fern_b": ["fern", true],
		"fern_c": ["fern", true], "broadleaf_a": ["broadleaf", true], "broadleaf_b": ["broadleaf", true],
	}
	var plants := Node3D.new()
	plants.name = "Plants"
	island.add_child(plants)
	var things := Node3D.new()
	things.name = "Things"
	island.add_child(things)
	var rocks := Node3D.new()
	rocks.name = "Rocks"
	island.add_child(rocks)
	var trees := Node3D.new()
	trees.name = "Trees"
	island.add_child(trees)
	for title: String in plan:
		if many.has(title):
			crowd(plants, title, model(title), many[title][0], plan[title], many[title][1])
		elif title == "sapling":
			crowd(plants, "sapling_bark", model("sapling_bark"), "sapling_bark", plan[title], true)
			crowd(plants, "sapling_leaves", model("sapling_leaves"), "sapling_leaves", plan[title], true)
		elif title == "buoy":
			for p: Array in plan[title]:
				var f := Node3D.new()
				f.set_script(load("res://scripts/floater.gd"))
				f.name = "Marker%d" % (things.get_child_count() + 1)
				f.position = Vector3(p[0], 0, p[2])
				f.rotation_degrees.y = p[3]
				f.set("sits_at", -0.35)
				f.set("spin", 0.0)
				f.set("drift", 0.12)
				var b: Node3D = (load("res://scenes/props/buoy.tscn") as PackedScene).instantiate()
				b.scale = Vector3.ONE * p[4]
				f.add_child(b)
				things.add_child(f)
		else:
			var scene: PackedScene = load("res://scenes/props/%s.tscn" % title)
			var home := trees if title.begins_with("palm") else (rocks if title.begins_with("boulder") else things)
			for p: Array in plan[title]:
				var n: Node3D = scene.instantiate()
				n.name = "%s%d" % [title.to_pascal_case(), home.get_child_count() + 1]
				n.transform = place(p)
				home.add_child(n)
	ask(&"on_island", [self, island])
	pack(island, "res://scenes/home_island.tscn")


func place(p: Array) -> Transform3D:
	var up := Vector3(p[5], p[6], p[7]).normalized()
	var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, deg_to_rad(p[3])) * Basis(Vector3.BACK, deg_to_rad(p[8]))
	return Transform3D(b.scaled_local(Vector3.ONE * p[4]), Vector3(p[0], p[1], p[2]))


## Lots of copies of one plant, split into patches so the ones behind you cost nothing.
func crowd(home: Node3D, title: String, mesh: Mesh, material: String, spots: Array, shadow: bool) -> void:
	var patches := {}
	for p: Array in spots:
		var key := Vector2i(floori(p[0] / 18.0), floori(p[2] / 18.0))
		if not patches.has(key):
			patches[key] = []
		patches[key].append(p)
	var number := 0
	for key: Vector2i in patches:
		number += 1
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = patches[key].size()
		for i: int in patches[key].size():
			mm.set_instance_transform(i, place(patches[key][i]))
		var m := MultiMeshInstance3D.new()
		m.name = "%s%d" % [title.to_pascal_case(), number]
		m.multimesh = keep(mm, "res://scenes/plants/%s_%d.res" % [title, number])
		m.material_override = paint[material]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if title.begins_with("grass"):
			m.visibility_range_end = 95.0
		home.add_child(m)


# ---------------------------------------------------------------- everything together

func make_world() -> void:
	var sky_paint := ShaderMaterial.new()
	sky_paint.shader = load("res://shaders/sky.gdshader")
	sky_pictures(sky_paint)
	keep(sky_paint, "res://materials/sky.tres")
	var sky := Sky.new()
	sky.sky_material = sky_paint
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_REALTIME # it is looked at again every few seconds, so it has to be quick

	var above := Environment.new()
	above.background_mode = Environment.BG_SKY
	above.sky = sky
	above.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	above.ambient_light_color = Color(0.62, 0.74, 0.80)
	above.ambient_light_energy = 0.75
	above.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	above.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	above.fog_enabled = true
	above.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	above.fog_density = 0.0009
	above.fog_light_color = Color(0.68, 0.76, 0.74)
	above.fog_aerial_perspective = 0.85
	above.fog_sky_affect = 0.0
	above.glow_enabled = true
	above.glow_intensity = 0.35
	above.glow_bloom = 0.0
	above.glow_hdr_threshold = 1.05
	above.adjustment_enabled = true
	above.adjustment_saturation = 1.08
	above.adjustment_contrast = 1.04
	keep(above, "res://materials/above_water.tres")
	var below := above.duplicate() as Environment
	below.background_mode = Environment.BG_COLOR
	below.background_color = Color(0.03, 0.22, 0.27)
	below.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	below.ambient_light_color = Color(0.35, 0.72, 0.74)
	below.ambient_light_energy = 0.9
	below.fog_density = 0.055
	below.fog_light_color = Color(0.03, 0.22, 0.27)
	below.fog_aerial_perspective = 0.0
	below.fog_sky_affect = 1.0
	keep(below, "res://materials/below_water.tres")

	var w := Node3D.new()
	w.name = "World"
	w.set_script(load("res://scripts/world.gd"))
	var we := WorldEnvironment.new()
	we.name = "Air"
	we.environment = above
	w.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.basis = Basis.looking_at(-sun_dir)
	sun.light_color = Color(1.0, 0.86, 0.66)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_split_1 = 0.07
	sun.directional_shadow_split_2 = 0.2
	sun.directional_shadow_split_3 = 0.5
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	sun.light_angular_distance = 0.0
	w.add_child(sun)

	var bed := MeshInstance3D.new()
	bed.name = "SeaBed"
	var plane := PlaneMesh.new()
	plane.size = Vector2(6000, 6000)
	bed.mesh = plane
	bed.material_override = paint["sea_bed"]
	bed.position.y = -11.03
	w.add_child(bed)
	var bed_body := StaticBody3D.new()
	bed_body.name = "SeaBedFloor"
	bed_body.collision_layer = 1 | 16
	bed_body.position.y = -11.03
	bed_body.add_child(box_shape("Shape", Vector3(1400, 2, 1700), Vector3(130, -1, -240))) # wide enough for the sea in places.gd
	w.add_child(bed_body)

	var island: Node3D = (load("res://scenes/home_island.tscn") as PackedScene).instantiate()
	island.position = ISLAND
	w.add_child(island)
	var town := Node3D.new()
	town.name = "ContainerTown"
	town.position = TOWN
	town.rotation_degrees.y = 24.0
	for t: String in ["town", "town_lights"]:
		var m := shown(t, t)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		town.add_child(m)
	w.add_child(town)

	var ship: Node3D = (load("res://scenes/raft.tscn") as PackedScene).instantiate()
	w.add_child(ship)

	for a: Array in [[Vector3(26.0, 0, -30.0), 0.0, 3.0], [Vector3(60.0, 0, -118.0), 70.0, 2.0]]:
		var f := Node3D.new()
		f.set_script(load("res://scripts/floater.gd"))
		f.name = "Buoy%d" % (1 if a[1] == 0.0 else 2)
		f.position = a[0]
		f.set("sits_at", -0.5)
		var m := shown("buoy", "buoy", "Picture")
		m.rotation_degrees = Vector3(0, a[1], a[2])
		f.add_child(m)
		w.add_child(f)
	var drift := Node3D.new()
	drift.name = "Drift"
	drift.set_script(load("res://scripts/drift.gd"))
	w.add_child(drift)
	drift.set("ship", ship)
	var shark: Node3D = (load("res://scenes/shark.tscn") as PackedScene).instantiate()
	w.add_child(shark)
	shark.set("ship", ship)

	var ocean := MeshInstance3D.new()
	ocean.name = "Ocean"
	ocean.set_script(load("res://scripts/ocean.gd"))
	ocean.material_override = paint["sea"]
	w.add_child(ocean)
	ocean.set("ship", ship)

	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	for title: String in ["InkOutline", "InkLeaves"]:
		var pen := MeshInstance3D.new()
		pen.name = title
		pen.mesh = quad
		pen.material_override = paint["ink" if title == "InkOutline" else "ink_leaves"]
		pen.custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
		pen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.add_child(pen)

	var player: Node3D = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	player.position = Vector3(-0.75, 0.5, 0.75)
	w.add_child(player)

	var ambience := Node.new()
	ambience.name = "Ambience"
	ambience.set_script(load("res://scripts/ambience.gd"))
	w.add_child(ambience)
	ambience.set("player", player)
	ambience.set("ship", ship)
	ambience.set("island", island)

	for title: String in ["WorldSounds", "Saves"]:
		var n := Node.new()
		n.name = title
		n.set_script(load("res://scripts/%s.gd" % title.to_snake_case()))
		w.add_child(n)
	w.get_node("Saves").set("world", w)
	var crew := Node.new()
	crew.name = "Crew"
	crew.set_script(load("res://scripts/crew.gd"))
	w.add_child(crew)
	var loose := Node3D.new()
	loose.name = "Loose"
	loose.set_script(load("res://scripts/loose.gd"))
	w.add_child(loose)

	var layer := CanvasLayer.new()
	layer.name = "Screen"
	w.add_child(layer)
	var hud: Control = (load("res://scenes/hud.tscn") as PackedScene).instantiate()
	hud.set("player", player)
	layer.add_child(hud)
	var menu: Control = (load("res://scenes/pause_menu.tscn") as PackedScene).instantiate()
	layer.add_child(menu)

	w.set("player", player)
	w.set("ship", ship)
	w.set("hud", hud)
	w.set("menu", menu)
	w.set("drift", drift)
	w.set("shark", shark)
	w.set("saves", w.get_node("Saves"))
	w.set("sun", sun)
	w.set("above", above)
	w.set("below", below)
	ask(&"place", [self, w])
	pack(w, "res://scenes/world.tscn")
