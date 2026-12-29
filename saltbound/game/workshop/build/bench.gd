extends RefCounted
## Builds the benches: what they are painted with, their scenes, and the icons of everything they use and make.
## Called by build_scenes.gd, which is "b" here.


## name: [shader, what is special about it]. "_held" is added for the ones that can be in your hands.
static func paint(b: SceneTree) -> void:
	var sheet: Texture2D = b.tex("goods")
	b.special("goods", "bench", {"picture": sheet})
	b.special("goods_held", "bench_held", {"picture": sheet})
	b.special("fish_raw", "bench", {"picture": sheet, "bars": 1.0})
	b.special("fish_grilled", "bench", {"picture": sheet, "bars": 1.0, "done": 1.0})
	b.special("fish_smoked", "bench", {"picture": sheet, "done": 1.0, "ready": Color(0.60, 0.25, 0.07), "shine": 0.4})
	b.special("fish_dried", "bench", {"picture": sheet, "done": 1.0, "ready": Color(0.86, 0.68, 0.42)})
	b.special("crab_raw", "bench", {"picture": sheet, "ready": Color(1.0, 0.30, 0.09), "shine": 0.3})
	b.special("crab_grilled", "bench", {"picture": sheet, "ready": Color(1.0, 0.30, 0.09), "shine": 0.3, "done": 1.0})
	b.special("coals", "bench", {"picture": sheet, "cracks": 1.0, "hatching": 0.0, "shine": 0.0, "heat": 0.6})
	b.special("bar", "bench", {"picture": sheet, "tint": Color(0.66, 0.74, 0.84), "shine": 0.5})
	b.special("clay", "surface", {"picture": b.tex("clay")})
	b.special("ash", "surface", {"picture": b.tex("clay"), "tint": Color(0.42, 0.40, 0.40)})
	b.special("grindstone", "surface", {"picture": b.tex("clay"), "tint": Color(0.80, 0.90, 0.98)})
	b.special("oven", "bench", {"picture": sheet, "cracks": 0.55, "hatching": 0.0, "shine": 0.0, "tint": Color(0.7, 0.6, 0.55), "heat": 0.5})
	b.special("fish_dries", "bench", {"picture": sheet, "ready": Color(0.86, 0.68, 0.42)})
	b.special("weed_dries", "bench", {"picture": sheet, "ready": Color(0.52, 0.46, 0.20), "shine": 0.3})
	b.special("scrap_hot", "bench", {"picture": b.tex("iron")})
	b.special("sand_hot", "bench", {"picture": sheet})
	b.special("timber_hot", "bench", {"picture": b.tex("wood"), "ready": Color(0.20, 0.17, 0.16)})
	b.special("tyre_bit", "surface", {"picture": sheet, "tint": Color(0.62, 0.60, 0.62)})
	b.special("wire", "surface", {"picture": b.tex("rope.png"), "tint": Color(1.0, 0.45, 0.35)})
	b.special("bar_held", "bench_held", {"picture": sheet, "tint": Color(0.66, 0.74, 0.84), "shine": 0.5})
	for scan: String in ["hearth", "pot", "vice", "bench_hammer", "bench_saw", "bench_knife", "board", "barrel_open"]:
		b.special(scan, "surface", {"picture": b.tex(scan), "shine": 0.0 if scan in ["hearth", "board"] else 0.2})
	for scan: String in ["bench_hammer", "bench_knife", "pot"]:
		b.special(scan + "_held", "held", {"picture": b.tex(scan), "shine": 0.2})


## What make_icons.gd should draw: the thing, turn, tilt, roll, how thick the pen is, and how much bigger to make it.
## The thing is a list of [model, paint, where, turned in degrees, size], or a scene.
static func icons() -> Dictionary:
	var bowl := [["bowl", "goods"], ["stew_top", "goods"]]
	return {
		"stone": [[["boulder_c", "boulder_c", Vector3(-0.42, 0.0, 0.10), Vector3(0, 30, 0), 0.92], ["boulder_d", "boulder_d", Vector3(0.52, 0.0, 0.22), Vector3(0, 200, 0), 0.80], ["boulder_a", "boulder_a", Vector3(0.12, 0.0, -0.62), Vector3(0, 80, 0), 0.42]], 10.0, 26.0, 0.0, 4.0],
		"twine": [[["icon_twine", "rope"]], 26.0, 22.0, 0.0, 3.0],
		"palm_leaf": [[["icon_leaf", "palm"]], 20.0, 68.0, 30.0, 2.0],
		"sand": [[["heap_of_sand", "goods"], ["boulder_d", "boulder_d", Vector3(0.075, 0.045, 0.085), Vector3(0, 60, 0), 0.045], ["boulder_c", "boulder_c", Vector3(-0.085, 0.030, 0.080), Vector3(0, 10, 0), 0.035]], 0.0, 26.0, 0.0, 4.0],
		"charcoal": [[["icon_charcoal", "goods"]], 24.0, 24.0, 0.0, 4.0],
		"metal": [[["icon_metal", "bar"]], 32.0, 32.0, 0.0, 4.0],
		"rubber": [[["icon_rubber", "goods"]], 24.0, 26.0, 0.0, 4.0],
		"cloth": [[["icon_cloth", "goods"]], 30.0, 24.0, 0.0, 3.0],
		"glass": [[["icon_glass", "goods"]], 16.0, 8.0, 0.0, 4.0],
		"wires": [[["icon_wires", "goods"]], 20.0, 46.0, 0.0, 4.0],
		"coconut": [[["coconut", "goods", Vector3(-0.045, 0.062, -0.030), Vector3(62, 0, -24)], ["coconut_half", "goods", Vector3(0.052, 0.052, 0.062), Vector3(40, 0, -16)]], 0.0, 26.0, 0.0, 4.0],
		"raw_fish": [[["fillet", "fish_raw"]], 28.0, 58.0, 0.0, 3.0, Vector3(1.0, 1.3, 1.25)],
		"grilled_fish": [[["fillet", "fish_grilled"]], 28.0, 58.0, 0.0, 3.0, Vector3(1.0, 1.3, 1.25)],
		"smoked_fish": [[["fillet", "fish_smoked"]], 28.0, 58.0, 34.0, 3.0, Vector3(1.0, 1.3, 1.25)],
		"dried_fish": [[["fillet", "fish_dried"]], 28.0, 58.0, -80.0, 3.0, Vector3(1.0, 1.0, 1.05)],
		"crab_meat": [[["claw", "crab_raw"]], 12.0, 62.0, 14.0, 4.0],
		"grilled_crab": [[["claw", "crab_grilled"]], 12.0, 62.0, 14.0, 4.0],
		"seaweed": [[["weed", "goods"]], 30.0, 6.0, 26.0, 3.0, Vector3(1.5, 1.0, 1.5)],
		"dried_seaweed": [[["weed_dry", "goods", Vector3(-0.03, 0, 0), Vector3(0, 0, -16)], ["weed_dry", "goods", Vector3(0.05, 0.01, 0.02), Vector3(0, 90, 14)]], 30.0, 6.0, 0.0, 3.0],
		"stew": [bowl, 24.0, 38.0, 0.0, 4.0],
		"bandage": [[["icon_bandage", "goods"], ["icon_heart", "scuffed", Vector3(0.0, -0.063, 0.150), Vector3(-78, 0, 0), 0.055]], 34.0, 26.0, 0.0, 4.0],
		"lift_bag": [[["icon_lift_bag", "goods"]], 30.0, 4.0, 0.0, 4.0],
		"workbench": ["res://scenes/pieces/workbench.tscn", 28.0, 20.0, 0.0, 3.0],
		"grill": ["res://scenes/pieces/grill.tscn", 28.0, 24.0, 0.0, 3.0],
		"furnace": ["res://scenes/pieces/furnace.tscn", 22.0, 14.0, 0.0, 3.0],
		"drying_rack": ["res://scenes/pieces/drying_rack.tscn", 24.0, 10.0, 0.0, 3.0],
		"loom": ["res://scenes/pieces/loom.tscn", 26.0, 10.0, 0.0, 3.0],
		"grindstone": ["res://scenes/pieces/grindstone.tscn", 38.0, 14.0, 0.0, 3.0],
		"rain_barrel": ["res://scenes/pieces/rain_barrel.tscn", 20.0, 22.0, 0.0, 3.0],
		"food": [[["icon_food", "fish_grilled"], ["icon_stick", "wood"]], 14.0, 6.0, -38.0, 4.0],
	}


# ---------------------------------------------------------------- scenes

const People := preload("res://workshop/build/people.gd")


static func make(b: SceneTree) -> void:
	bits(b)
	fire(b)
	grill(b)
	drying_rack(b)
	furnace(b)
	workbench(b)
	loom(b)
	grindstone(b)
	rain_barrel(b)


## A thing for a floor piece, with a place for its solid shapes.
static func start(title: String, script: String, kind: StringName) -> Node3D:
	var n := Node3D.new()
	n.name = title
	n.set_script(load("res://scripts/%s.gd" % script))
	n.set("kind", kind)
	var solid := Node3D.new()
	solid.name = "Solid"
	n.add_child(solid)
	return n


static func branch(on: Node, title: String, at := Vector3.ZERO, turned := Vector3.ZERO, big := 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = title
	n.position = at
	n.rotation_degrees = turned
	n.scale = Vector3.ONE * big
	on.add_child(n)
	return n


static func show(b: SceneTree, on: Node, mesh: String, paint_name: String, title: String, at := Vector3.ZERO, turned := Vector3.ZERO, big := 1.0) -> MeshInstance3D:
	var m: MeshInstance3D = b.shown(mesh, paint_name, title)
	m.position = at
	m.rotation_degrees = turned
	m.scale = Vector3.ONE * big
	on.add_child(m)
	return m


static func solid(b: SceneTree, on: Node, title: String, size: Vector3, at: Vector3) -> void:
	on.get_node(^"Solid").add_child(b.box_shape(title, size, at))


## Only these of all that can lie on a bench are there to begin with. Its script shows what is true. This is for the icon.
static func only(on: Node, shown: Array[String]) -> void:
	for n in on.find_children("*", "MeshInstance3D", true, false):
		(n as Node3D).visible = String(on.get_path_to(n)) in shown


## A place on a bench to look at and use. "part" is what its script calls it.
static func spot(b: SceneTree, on: Node, part: StringName, size: Vector3, at: Vector3, turned := 0.0) -> void:
	var a := Area3D.new()
	a.name = "Use" if on.get_node_or_null(^"Use") == null else "Use" + String(part).to_pascal_case()
	a.collision_layer = 8
	a.collision_mask = 0
	a.monitoring = false
	a.set_script(load("res://scripts/bench_spot.gd"))
	a.set("part", part)
	a.set("of", on)
	a.position = at
	a.rotation_degrees.y = turned
	a.add_child(b.box_shape("Shape", size, Vector3.ZERO))
	on.add_child(a)


## The bits that sparks, smoke and steam are made of.
static func bits(b: SceneTree) -> void:
	var spark := BoxMesh.new()
	spark.size = Vector3(0.007, 0.055, 0.007)
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(1.0, 0.72, 0.28)
	spark.material = hot
	b.keep(spark, "res://scenes/bits/spark.res")
	for kind: Array in [["fumes", Color(0.70, 0.68, 0.66), Color(0.36, 0.35, 0.38), 0.55, 0.55], ["steam", Color(1.0, 1.0, 0.98), Color(0.78, 0.83, 0.86), 0.50, 0.22]]:
		var card := QuadMesh.new()
		card.size = Vector2.ONE
		var look := ShaderMaterial.new()
		look.shader = load("res://shaders/vapour.gdshader")
		look.set_shader_parameter("light_side", kind[1])
		look.set_shader_parameter("dark_side", kind[2])
		look.set_shader_parameter("thick", kind[3])
		look.set_shader_parameter("edge", kind[4])
		card.material = look
		b.keep(card, "res://scenes/bits/%s.res" % kind[0])


## Puffs that rise from one place for as long as they are switched on.
static func stream(kind: String, title: String, at: Vector3, amount: int, long: float, size: Vector2, rise: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = title
	p.position = at
	p.mesh = load("res://scenes/bits/%s.res" % kind)
	p.amount = amount
	p.lifetime = long
	p.emitting = false
	p.direction = Vector3.UP
	p.spread = 14.0
	p.initial_velocity_min = rise * 0.7
	p.initial_velocity_max = rise
	p.gravity = Vector3(0.10, 0.25, 0.04)
	p.angle_max = 360.0
	p.scale_amount_min = size.x
	p.scale_amount_max = size.y
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.05
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func fire(b: SceneTree) -> void:
	var root := Node3D.new()
	root.name = "Fire"
	root.set_script(load("res://scripts/fire.gd"))
	var flames := MeshInstance3D.new()
	flames.name = "Flames"
	flames.mesh = b.keep(flame_cards(), "res://scenes/bits/flames.res")
	var paint_of := ShaderMaterial.new()
	paint_of.shader = load("res://shaders/flame.gdshader")
	flames.material_override = b.keep(paint_of, "res://materials/flame.tres")
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flames.custom_aabb = AABB(Vector3(-0.6, -0.1, -0.6), Vector3(1.2, 1.2, 1.2))
	root.add_child(flames)
	var embers := CPUParticles3D.new()
	embers.name = "Embers"
	embers.mesh = load("res://scenes/bits/spark.res")
	embers.amount = 9
	embers.lifetime = 1.5
	embers.emitting = false
	embers.direction = Vector3.UP
	embers.spread = 24.0
	embers.initial_velocity_min = 0.35
	embers.initial_velocity_max = 0.95
	embers.gravity = Vector3(0.12, 0.30, 0.05)
	embers.scale_amount_min = 0.20
	embers.scale_amount_max = 0.42
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	embers.scale_amount_curve = fade
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = 0.16
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(embers)
	root.add_child(stream("fumes", "Smoke", Vector3(0, 0.45, 0), 11, 3.2, Vector2(0.22, 0.50), 0.55))
	var light := OmniLight3D.new()
	light.name = "Light"
	light.position = Vector3(0, 1.05, 0) # well above the flames, or whatever is close to them would be nothing but glare
	light.light_color = Color(1.0, 0.56, 0.22)
	light.omni_range = 5.5
	light.omni_attenuation = 1.3
	light.light_energy = 0.0
	light.visible = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 30.0
	light.distance_fade_length = 10.0
	root.add_child(light)
	b.pack(root, "res://scenes/bits/fire.tscn")


## Seven cards that all stand in one fire. See flame.gdshader for how they hold what they are.
static func flame_cards() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cards := [[0.0, 0.0, 0.34, 0.60], [0.10, 0.06, 0.26, 0.44], [-0.11, 0.05, 0.27, 0.48], [0.05, -0.11, 0.26, 0.42], [-0.06, -0.10, 0.24, 0.38], [0.16, -0.05, 0.20, 0.28], [-0.17, -0.03, 0.20, 0.30]]
	for i in cards.size():
		var c: Array = cards[i]
		for corner: Vector2 in [Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0)]:
			st.set_color(Color((i + 0.5) / cards.size(), c[2], c[3]))
			st.set_uv(corner)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(c[0], 0.0, c[1]))
	return st.commit()


static func a_fire(on: Node, at: Vector3, big := 1.0) -> Node3D:
	var f: Node3D = (load("res://scenes/bits/fire.tscn") as PackedScene).instantiate()
	f.position = at
	f.scale = Vector3.ONE * big
	on.add_child(f)
	return f


static func grill(b: SceneTree) -> void:
	var n := start("Grill", "grill", &"grill")
	var z := -0.28
	show(b, n, "hearth", "hearth", "Stones", Vector3(0, 0, z))
	show(b, n, "hearth", "hearth", "MoreStones", Vector3(0, 0.150, z), Vector3(0, 47, 0), 0.94)
	var ash := MeshInstance3D.new()
	ash.name = "Ash"
	var can := CylinderMesh.new()
	can.top_radius = 0.33
	can.bottom_radius = 0.33
	can.height = 0.19
	can.radial_segments = 14
	can.rings = 1
	ash.mesh = b.keep(can, "res://scenes/bits/ash.res")
	ash.material_override = b.paint["ash"]
	ash.position = Vector3(0, 0.095, z)
	n.add_child(ash)
	show(b, n, "coals", "coals", "Coals", Vector3(0, 0.185, z), Vector3.ZERO, 1.25)
	show(b, n, "grill_iron", "iron", "Grate", Vector3(0, 0, z))
	var logs := branch(n, "Logs", Vector3(0, 0.265, z))
	for i in 6:
		show(b, logs, "split_log", "wood", "Log%d" % (i + 1), Vector3(0.02 * cos(i * 2.2), 0.018 * (i % 3), 0.02 * sin(i * 2.2)), Vector3(0, i * 62.0, 7.0 - i * 2.0))
	a_fire(n, Vector3(0, 0.235, z), 0.52).set("smoke_from", Vector3(0.0, 0.62, -0.72)) # behind the pot, so you can see what you cook
	var food := branch(n, "Food")
	for i in 4:
		var place := branch(food, "Place%d" % (i + 1), Vector3(-0.243 + 0.162 * i, 0.514, -0.135), Vector3(0, 90 + (i % 2) * 8 - 4, 0), 1.2)
		show(b, place, "fillet", "fish_raw", "raw_fish")
		show(b, place, "claw", "crab_raw", "crab_meat", Vector3(-0.01, 0, 0))
	only(food, ["Place1/raw_fish", "Place2/raw_fish", "Place4/crab_meat"])
	var pot := branch(n, "Pot", Vector3(0, 0.512, -0.430))
	show(b, pot, "pot", "pot", "Body")
	show(b, pot, "pot_lid", "pot", "Lid")
	show(b, pot, "pot_soup", "goods", "Soup", Vector3(0, 0.10, 0), Vector3.ZERO, 1.0)
	pot.add_child(stream("steam", "Steam", Vector3(0, 0.24, 0), 7, 1.8, Vector2(0.12, 0.26), 0.45))
	solid(b, n, "Stones", Vector3(0.88, 0.50, 0.86), Vector3(0, 0.25, z))
	spot(b, n, &"grate", Vector3(0.74, 0.16, 0.30), Vector3(0, 0.560, -0.130))
	spot(b, n, &"fire", Vector3(0.98, 0.46, 0.98), Vector3(0, 0.23, z))
	spot(b, n, &"pot", Vector3(0.42, 0.28, 0.27), Vector3(0, 0.62, -0.430))
	b.pack(n, "res://scenes/pieces/grill.tscn")


static func drying_rack(b: SceneTree) -> void:
	var n := start("DryingRack", "drying_rack", &"drying_rack")
	show(b, n, "rack_wood", "wood", "Poles")
	show(b, n, "rack_rope", "rope", "Lashings")
	var pegs := branch(n, "Pegs")
	for i in 6:
		var peg := branch(pegs, "Peg%d" % (i + 1), Vector3(-0.50 + 0.20 * i, 1.432, -0.388))
		var fish := show(b, peg, "fillet", "fish_raw", "Fish")
		fish.transform = Transform3D(Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)) * 1.25, Vector3(0.0, -0.125, 0.012)) # hung by the tail, the pink side to the front
		fish.material_override = b.paint["fish_dries"]
		show(b, peg, "weed", "weed_dries", "Weed", Vector3(0, -0.012, 0.01), Vector3(0, i * 50.0, 0), 0.95)
		show(b, peg, "weed_dry", "goods", "Dry", Vector3(0, -0.012, 0.01), Vector3(0, i * 50.0, 0), 1.0)
	only(pegs, ["Peg1/Fish", "Peg2/Fish", "Peg4/Weed", "Peg5/Fish", "Peg6/Dry"])
	for x: float in [-0.64, 0.64]:
		solid(b, n, "LegLeft" if x < 0 else "LegRight", Vector3(0.09, 1.50, 0.50), Vector3(x, 0.75, -0.45))
	solid(b, n, "Bar", Vector3(1.40, 0.10, 0.10), Vector3(0, 1.45, -0.45))
	solid(b, n, "Low", Vector3(1.30, 0.06, 0.06), Vector3(0, 0.45, -0.665))
	spot(b, n, &"pegs", Vector3(1.26, 0.66, 0.26), Vector3(0, 1.24, -0.375))
	b.pack(n, "res://scenes/pieces/drying_rack.tscn")


const OVEN := Vector3(-0.26, 0.0, -0.27) ## the middle of the clay

static func furnace(b: SceneTree) -> void:
	var n := start("Furnace", "furnace", &"furnace")
	show(b, n, "furnace_clay", "clay", "Clay", OVEN)
	show(b, n, "furnace_iron", "iron", "Iron", OVEN)
	var inside := show(b, n, "furnace_inside", "oven", "Inside", OVEN)
	inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	show(b, n, "coals", "coals", "Coals", OVEN + Vector3(0, 0.055, 0.06), Vector3.ZERO, 1.35)
	a_fire(n, OVEN + Vector3(0, 0.10, 0.16), 0.40).set("smokes", 0.0)
	var glow := OmniLight3D.new()
	glow.name = "Glow"
	glow.position = OVEN + Vector3(0, 0.66, 0.52)
	glow.light_color = Color(1.0, 0.46, 0.14)
	glow.omni_range = 3.6
	glow.omni_attenuation = 1.4
	glow.visible = false
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 25.0
	glow.distance_fade_length = 8.0
	n.add_child(glow)
	n.add_child(stream("fumes", "Chimney", OVEN + Vector3(0, 1.38, 0), 12, 3.6, Vector2(0.24, 0.60), 0.75))
	var load_here := branch(n, "Load", OVEN + Vector3(0, 0.475, 0.12))
	for i in 4:
		var at := Vector3(-0.075 + 0.15 * (i % 2), 0.0, 0.13 - 0.17 * floorf(i / 2.0))
		show(b, load_here, "one_coal", "scrap_hot", "Scrap%d" % (i + 1), at + Vector3(0, 0.004, 0), Vector3(0, i * 70.0, 0), 1.35)
		show(b, load_here, "heap_of_sand", "sand_hot", "Sand%d" % (i + 1), at, Vector3(0, i * 70.0, 0), 0.52)
		show(b, load_here, "split_log", "timber_hot", "Timber%d" % (i + 1), Vector3(-0.045 + 0.09 * (i % 2), 0.033 + 0.062 * floorf(i / 2.0), 0.04), Vector3(0, 90, 0), 0.92)
	var ledge := branch(n, "Ledge", OVEN + Vector3(0, 0.502, 0.515))
	for i in 3:
		show(b, ledge, "bar", "bar", "Metal%d" % (i + 1), Vector3(-0.125 + 0.125 * i, 0, 0), Vector3(0, 90 + i * 5 - 5, 0))
		show(b, ledge, "pane", "goods", "Glass%d" % (i + 1), Vector3(-0.125 + 0.125 * i, 0.008, 0.075), Vector3(-90, 0, 0), 0.62)
	only(load_here, ["Scrap1", "Scrap2"])
	only(ledge, ["Metal1", "Metal3"])
	show(b, n, "tongs", "iron", "Tongs", OVEN + Vector3(-0.405, 0.62, 0.165), Vector3(90, 0, -9))
	var pump := branch(n, "Bellows", Vector3(0.36, 0.42, -0.22), Vector3(0, -69.5, 0))
	show(b, pump, "bellows_low", "wood", "Low")
	show(b, pump, "bellows_iron", "iron", "Nozzle")
	show(b, pump, "bellows_top", "wood", "Top")
	var skin := show(b, pump, "bellows_skin", "goods", "Skin", Vector3(0, -0.060, 0))
	skin.scale = Vector3(1.0, 0.12, 1.0)
	var pipe := MeshInstance3D.new()
	pipe.name = "Pipe"
	var tube := CylinderMesh.new()
	tube.top_radius = 0.017
	tube.bottom_radius = 0.022
	tube.height = 0.24
	tube.radial_segments = 8
	tube.rings = 1
	pipe.mesh = b.keep(tube, "res://scenes/bits/pipe.res")
	pipe.material_override = b.paint["iron"]
	pipe.transform = Transform3D(Basis(Vector3.BACK, PI / 2 - 0.35), Vector3(0.225, 0.355, -0.335))
	n.add_child(pipe)
	solid(b, n, "Oven", Vector3(0.82, 1.05, 0.80), OVEN + Vector3(0, 0.525, 0))
	solid(b, n, "Chimney", Vector3(0.24, 0.34, 0.24), OVEN + Vector3(0, 1.20, 0))
	solid(b, n, "Ledge", Vector3(0.50, 0.48, 0.26), OVEN + Vector3(0, 0.24, 0.50))
	solid(b, n, "Bellows", Vector3(0.30, 0.50, 0.50), Vector3(0.45, 0.25, 0.0))
	spot(b, n, &"mouth", Vector3(0.40, 0.30, 0.10), OVEN + Vector3(0, 0.66, 0.42))
	spot(b, n, &"fire", Vector3(0.34, 0.27, 0.10), OVEN + Vector3(0, 0.17, 0.66))
	spot(b, n, &"ledge", Vector3(0.48, 0.10, 0.24), OVEN + Vector3(0, 0.54, 0.52))
	spot(b, n, &"bellows", Vector3(0.62, 0.40, 0.30), Vector3(0.36, 0.42, -0.22) + Basis(Vector3.UP, deg_to_rad(-69.5)) * Vector3(0.34, 0.04, 0), -69.5)
	b.pack(n, "res://scenes/pieces/furnace.tscn")


static func workbench(b: SceneTree) -> void:
	var n := start("Workbench", "workbench", &"workbench")
	show(b, n, "bench_wood", "wood", "Table")
	show(b, n, "bench_iron", "iron", "Rail")
	show(b, n, "vice", "vice", "Vice", Vector3(0.50, 0.862, -0.235))
	show(b, n, "bench_saw", "bench_saw", "Saw", Vector3(0.16, 1.035, -0.688), Vector3(0, 90, 0))
	show(b, n, "bench_hammer", "bench_hammer", "Hammer", Vector3(0.10, 0.884, -0.165), Vector3(0, -76, 90), 0.9)
	show(b, n, "board", "board", "Board", Vector3(-0.42, 0.862, -0.30), Vector3(0, 12, 0))
	show(b, n, "bench_knife", "bench_knife", "Knife", Vector3(-0.36, 0.905, -0.24), Vector3(0, 60, 90))
	var work := branch(n, "Work", Vector3(0, 0.967, -0.36))
	show(b, work, "bar", "bar", "Bar", Vector3.ZERO, Vector3(0, 0, 0), 1.15)
	var parts := branch(work, "Parts")
	for p: Array in [["Timber", "split_log", "wood", 0.026, 0.8, 80.0], ["Metal", "bar", "bar", 0.0, 1.0, 80.0], ["Scrap", "one_coal", "iron", 0.0, 1.0, 20.0], ["Rubber", "one_coal", "tyre_bit", 0.0, 1.1, 60.0],
			["Rope", "adrift_rope", "rope", 0.0, 0.32, 0.0], ["Twine", "adrift_rope", "rope", 0.0, 0.22, 40.0], ["Cloth", "cloth_roll", "goods", 0.030, 0.5, 78.0], ["Glass", "pane", "goods", 0.006, 0.55, 0.0],
			["Plastic", "bottle", "bottle", 0.030, 0.7, 80.0], ["Wires", "adrift_rope", "wire", 0.0, 0.22, 90.0], ["Stone", "boulder_d", "boulder_d", 0.0, 0.055, 0.0], ["Fish", "fillet", "fish_raw", 0.0, 1.35, 90.0], ["Charcoal", "one_coal", "goods", 0.0, 1.0, 30.0], ["PalmLeaf", "weed_dry", "goods", 0.02, 0.4, 0.0]]:
		var m := show(b, parts, p[1], p[2], p[0], Vector3(0, p[3], 0), Vector3(0, p[5], 0), p[4])
		if p[0] == "Plastic":
			m.rotation_degrees = Vector3(90, 80, 0)
		if p[0] == "Glass":
			m.rotation_degrees = Vector3(-90, 0, 0)
	only(work, [])
	var card := Sprite3D.new()
	card.name = "Card"
	card.position = Vector3(0, 1.2, -0.34)
	card.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	card.shaded = false
	card.texture = load("res://assets/icons/metal.png")
	card.pixel_size = 0.0014
	card.visible = false
	n.add_child(card)
	solid(b, n, "Table", Vector3(1.32, 0.88, 0.62), Vector3(0, 0.44, -0.41))
	solid(b, n, "Back", Vector3(1.30, 0.26, 0.06), Vector3(0, 0.99, -0.72))
	spot(b, n, &"top", Vector3(1.40, 0.42, 0.70), Vector3(0, 0.98, -0.40))
	b.pack(n, "res://scenes/pieces/workbench.tscn")


static func loom(b: SceneTree) -> void:
	var n := start("Loom", "loom", &"loom")
	show(b, n, "loom_wood", "wood", "Frame")
	show(b, n, "loom_rope", "rope", "Lashings")
	show(b, n, "loom_threads", "rope", "Threads")
	show(b, n, "cloth_roll", "goods", "Roll", Vector3(0, 0.345, -0.485), Vector3.ZERO, 0.98)
	show(b, n, "loom_cloth", "goods", "Cloth", Vector3(0, 0.40, -0.446)).scale.y = 0.34
	show(b, n, "loom_beater", "wood", "Beater", Vector3(0, 0.70, -0.452))
	var shuttle := branch(n, "Shuttle", Vector3(-0.30, 0.47, -0.445))
	show(b, shuttle, "shuttle", "wood", "Boat")
	show(b, shuttle, "shuttle_twine", "rope", "Spool")
	show(b, n, "loom_twist", "rope", "Rope", Vector3(-0.42, 1.02, -0.415)).visible = false
	solid(b, n, "Frame", Vector3(1.04, 1.50, 0.18), Vector3(0, 0.75, -0.50))
	spot(b, n, &"loom", Vector3(1.10, 1.10, 0.26), Vector3(0, 0.86, -0.43))
	b.pack(n, "res://scenes/pieces/loom.tscn")


static func grindstone(b: SceneTree) -> void:
	var n := start("Grindstone", "grindstone", &"grindstone")
	show(b, n, "grind_wood", "wood", "Stand")
	var wheel := branch(n, "Wheel", Vector3(0, 0.70, -0.38))
	show(b, wheel, "grind_wheel", "grindstone", "Stone")
	show(b, wheel, "grind_iron", "iron", "Crank")
	solid(b, n, "Stand", Vector3(0.46, 0.96, 0.60), Vector3(0, 0.48, -0.38))
	spot(b, n, &"stone", Vector3(0.60, 0.72, 0.72), Vector3(0, 0.68, -0.36))
	b.pack(n, "res://scenes/pieces/grindstone.tscn")


static func rain_barrel(b: SceneTree) -> void:
	var n := start("RainBarrel", "rain_barrel", &"rain_barrel")
	show(b, n, "barrel_open", "barrel_open", "Barrel", Vector3(0, 0, -0.34))
	var water := show(b, n, "barrel_water", "water", "Water", Vector3(0, 0.6, -0.34), Vector3.ZERO, 0.61)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	solid(b, n, "Barrel", Vector3(0.62, 0.80, 0.62), Vector3(0, 0.40, -0.34))
	spot(b, n, &"barrel", Vector3(0.76, 0.88, 0.76), Vector3(0, 0.44, -0.34))
	b.pack(n, "res://scenes/pieces/rain_barrel.tscn")


# ---------------------------------------------------------------- the people who use them, and the beach

static func on_player(_b: SceneTree, player: Node) -> void:
	for part: String in ["edges", "queasy"]:
		var n := Node.new()
		n.name = part.to_pascal_case()
		n.set_script(load("res://scripts/%s.gd" % part))
		player.add_child(n)


static func in_hands(b: SceneTree, hands: Node3D) -> void:
	hands.add_child(People.node("BenchWork", "bench_work"))
	for side: String in ["Right", "Left"]:
		var all := People.node("BenchWorkInHand", "", Vector3.ZERO)
		hands.get_node(side).add_child(all)
		var tongs := branch(all, "Tongs")
		tongs.add_child(People.held(b, "tongs", "iron", "Iron"))
		var bar: MeshInstance3D = People.held(b, "bar", "bar", "Bar")
		bar.position = Vector3(0, -0.012, -0.505)
		tongs.add_child(bar)
		if side == "Right":
			var hammer := branch(all, "Hammer")
			hammer.add_child(People.held(b, "bench_hammer", "bench_hammer", "Hammer"))
			var knife := branch(all, "Knife")
			knife.add_child(People.held(b, "bench_knife", "bench_knife", "Blade"))


static func on_island(_b: SceneTree, island: Node3D) -> void:
	var land := island.get_node(^"Land")
	if land.get_script() == null:
		land.set_script(load("res://scripts/wet_sand.gd"))
