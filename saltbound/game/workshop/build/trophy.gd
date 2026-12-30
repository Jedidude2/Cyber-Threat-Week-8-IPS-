extends RefCounted
## Builds what you show your finds in: the fish tank, the trophy cabinet, and the pond in the lagoon. Called by build_scenes.gd, which is "b" here.
## The shapes come from tools/make_home_trophies.py.

const Pieces := preload("res://workshop/build/pieces.gd")

const DEEP := 0.80 ## of a tank, from back to front
const MID := -0.33 ## and its middle
const STAND := 0.46
const TOP := 1.36
const MARKER := "res://assets/fonts/marker.woff2"
const PEN := Color(0.13, 0.07, 0.05)

## What grows in a tank: [model, paint, where, turned, size]. The sand is about 0.60 high.
const INSIDES := [
	[["brain_coral", "reef", Vector3(-0.42, 0.575, -0.44), 30.0, 0.30], ["sea_grass", "weed", Vector3(0.10, 0.575, -0.56), 0.0, 0.62], ["sea_grass", "weed", Vector3(0.30, 0.575, -0.60), 80.0, 0.74],
		["anemone", "reef", Vector3(0.50, 0.590, -0.38), 10.0, 0.27], ["stone_b", "stone_b", Vector3(-0.12, 0.60, -0.18), 40.0, 0.7], ["shell_fan", "scuffed", Vector3(0.24, 0.615, -0.12), 160.0, 0.9]],
	[["tube_sponge", "reef", Vector3(0.38, 0.575, -0.50), 200.0, 0.42], ["sea_stone_b", "stone_b", Vector3(-0.36, 0.57, -0.48), 70.0, 0.24], ["sea_grass", "weed", Vector3(-0.56, 0.575, -0.56), 130.0, 0.80],
		["leather_coral", "reef", Vector3(-0.30, 0.71, -0.44), 0.0, 0.30], ["starfish", "reef", Vector3(0.06, 0.625, -0.20), 20.0, 0.42], ["stone_a", "stone_a", Vector3(0.58, 0.60, -0.20), 110.0, 0.9]],
	[["table_coral", "reef", Vector3(-0.34, 0.575, -0.46), 60.0, 0.24], ["bush_coral", "reef", Vector3(0.22, 0.575, -0.54), 0.0, 0.52], ["carnation_coral", "reef", Vector3(0.52, 0.575, -0.44), 40.0, 0.44],
		["sea_grass", "weed", Vector3(-0.06, 0.575, -0.60), 20.0, 0.66], ["shell_spire", "scuffed", Vector3(-0.10, 0.615, -0.14), 50.0, 0.9], ["stone_b", "stone_c", Vector3(0.40, 0.60, -0.16), 0.0, 0.6]],
]


static func paint(b: SceneTree) -> void:
	b.special("pane", "pane", {})
	(b.paint["pane"] as ShaderMaterial).render_priority = 3
	b.keep(b.paint["pane"], "res://materials/pane.tres")
	b.special("tank_water", "tank_water", {"strokes": b.tex("sea.png"), "middle_z": MID})
	(b.paint["tank_water"] as ShaderMaterial).render_priority = 2
	b.keep(b.paint["tank_water"], "res://materials/tank_water.tres")
	b.special("tank_sand", "surface", {"picture": b.tex("sand"), "tint": Color(1.10, 1.06, 0.98), "shine": 0.0})
	b.special("lamp_strip", "surface", {"picture": b.tex("scuffed"), "tint": Color(0.62, 0.66, 0.62), "shine": 0.0, "hatching": 0.0})
	b.special("lamp_on", "surface", {"picture": b.tex("scuffed"), "tint": Color(2.4, 2.1, 1.5), "shine": 0.0, "hatching": 0.0})
	b.leaf("pond_netting", "net_shore.png", false, {"fresh": Color(0.80, 0.86, 0.78), "sway": 0.0, "cut": 0.42})
	b.special("not_yet", "ghost", {"pen": Color(0.62, 0.54, 0.40), "nearer": 1.0})
	b.special("card", "card", {"icon": Catalogue.icon(&"raw_fish")})
	b.special("tank_wood", "surface", {"picture": b.tex("wood"), "tint": Color(0.80, 0.66, 0.54), "shine": 0.1})
	b.special("cabinet_wood", "surface", {"picture": b.tex("wood"), "tint": Color(0.86, 0.56, 0.38), "shine": 0.18})
	b.special("tank_iron", "surface", {"picture": b.tex("iron"), "tint": Color(0.50, 0.53, 0.55), "shine": 0.25})


static func make(b: SceneTree) -> void:
	tank(b)
	cabinet(b)


static func branch(home: Node3D, title: String, at := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = title
	n.position = at
	home.add_child(n)
	return n


## A flat sheet from corner to corner, with UV in metres.
static func sheet(across: Vector3, up: Vector3) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := across.cross(up).normalized()
	for p: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
		s.set_normal(n)
		s.set_uv(Vector2(p.x * across.length(), (1.0 - p.y) * up.length()))
		s.add_vertex(across * p.x + up * p.y)
	return s.commit()


static func see_through(b: SceneTree, title: String, mesh: Mesh, paint_name: String, at := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = title
	m.mesh = mesh
	m.material_override = b.paint[paint_name]
	m.position = at
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


static func words(title: String, size: int, metres: float, at: Vector3) -> Label3D:
	var l := Label3D.new()
	l.name = title
	l.font = load(MARKER)
	l.font_size = size
	l.pixel_size = metres / size
	l.modulate = PEN
	l.outline_size = 0
	l.position = at
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return l


# ---------------------------------------------------------------- the tank

## One upright side of the water, or the sheet on top of it, in strips so that it can tip. UV2 is explained in tank_water.gdshader.
static func water_side(s: SurfaceTool, from: Vector3, across: Vector3, low: float, high: float, strips: int) -> void:
	var n := across.cross(Vector3.UP).normalized()
	for i in strips:
		for p: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
			s.set_normal(n)
			s.set_uv(Vector2(0.0, (1.0 - p.y) * (high - low)))
			s.set_uv2(Vector2(0.0, p.y))
			s.add_vertex(Vector3(from.x, lerpf(low, high, p.y), from.z) + across * (i + p.x) / strips)


static func tank(b: SceneTree) -> void:
	const HALF := 0.75
	const LEVEL := 1.29
	const SAND := 0.52
	var n := Pieces.start("Tank", "tank")
	n.set("kind", &"tank")
	n.add_child(b.shown("tank_stand", "tank_wood", "Stand"))
	n.add_child(b.shown("tank_frame", "tank_iron", "Frame"))
	n.add_child(b.shown("tank_back", "scuffed", "Back"))
	n.add_child(b.shown("tank_sand", "tank_sand", "Sand"))
	n.add_child(b.shown("tank_lamp", "lamp_strip", "Lamp"))
	var inside := branch(n, "Inside")
	for i in INSIDES.size():
		var garden := branch(inside, "Garden%d" % (i + 1))
		for p: Array in INSIDES[i]:
			var m: MeshInstance3D = b.shown(p[0], p[1])
			m.position = p[2]
			m.rotation_degrees.y = p[3]
			m.scale = Vector3.ONE * p[4]
			garden.add_child(m)
		garden.visible = i == 0
	var front := MID + DEEP * 0.5 - 0.020
	var back := MID - DEEP * 0.5 + 0.018
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	water_side(s, Vector3(-HALF, 0, front), Vector3(HALF * 2.0, 0, 0), SAND, LEVEL, 6)
	for i in 6:
		for j in 2:
			for p: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				s.set_normal(Vector3.UP)
				s.set_uv(Vector2.ZERO)
				s.set_uv2(Vector2(1.0, 1.0))
				s.add_vertex(Vector3(-HALF + HALF * 2.0 * (i + p.x) / 6.0, LEVEL, lerpf(back, front, (j + p.y) / 2.0)))
	n.add_child(see_through(b, "Water", b.keep(s.commit(), "res://scenes/bits/tank_water.res"), "tank_water"))
	n.add_child(see_through(b, "Glass", b.keep(sheet(Vector3(HALF * 2.0, 0, 0), Vector3(0, TOP - STAND, 0)), "res://scenes/bits/tank_glass.res"), "pane", Vector3(-HALF, STAND, MID + DEEP * 0.5 - 0.006)))
	var end_water := SurfaceTool.new()
	end_water.begin(Mesh.PRIMITIVE_TRIANGLES)
	water_side(end_water, Vector3(HALF - 0.022, 0, DEEP * 0.5 - 0.020), Vector3(0, 0, -DEEP + 0.038), SAND, LEVEL, 2)
	var end_mesh: Mesh = b.keep(end_water.commit(), "res://scenes/bits/tank_end_water.res")
	var end_glass: Mesh = b.keep(sheet(Vector3(0, 0, -DEEP), Vector3(0, TOP - STAND, 0)), "res://scenes/bits/tank_end_glass.res")
	for title: String in ["Right", "Left"]:
		var end := branch(n, title, Vector3(0, 0, MID))
		if title == "Left":
			end.rotation.y = PI
		end.add_child(b.shown("tank_end", "tank_iron", "Frame"))
		end.add_child(b.shown("tank_end_wood", "tank_wood", "Boards"))
		end.add_child(see_through(b, "Water", end_mesh, "tank_water"))
		end.add_child(see_through(b, "Glass", end_glass, "pane", Vector3(HALF - 0.008, STAND, DEEP * 0.5)))
		var side: MeshInstance3D = b.shown("tank_side_" + title.to_lower(), "tank_sand", "Sand")
		side.transform = end.transform.affine_inverse()
		end.add_child(side)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.position = Vector3(0, 1.22, MID + 0.10)
	light.omni_range = 2.7
	light.omni_attenuation = 1.2
	light.light_color = Color(0.74, 0.96, 0.92)
	light.light_energy = 0.0
	n.add_child(light)
	var air := bubbles(b, "Bubbles", 9, 2.6, Color(0.92, 1.0, 1.0))
	air.position = Vector3(-0.56, 0.62, -0.22)
	n.add_child(air)
	var food := bubbles(b, "Food", 16, 2.4, Color(0.95, 0.52, 0.18))
	food.one_shot = true
	food.explosiveness = 0.8
	food.direction = Vector3.DOWN
	food.gravity = Vector3(0, -0.10, 0)
	food.scale_amount_min = 0.006
	food.scale_amount_max = 0.012
	food.emission_sphere_radius = 0.10
	food.local_coords = false
	n.add_child(food)
	var solid := Pieces.start("Solid")
	n.add_child(solid)
	solid.add_child(b.box_shape("Box", Vector3(1.5, 1.42, DEEP), Vector3(0, 0.71, MID)))
	n.add_child(Pieces.use_spot(b, n, Vector3(1.5, 1.42, DEEP + 0.06), Vector3(0, 0.71, MID)))
	b.pack(n, "res://scenes/pieces/tank.tscn")


static func bubbles(_b: SceneTree, title: String, amount: int, long: float, colour: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = title
	p.amount = amount
	p.lifetime = long
	p.emitting = false
	p.mesh = load("res://scenes/bits/drops.res")
	p.color = colour
	p.direction = Vector3.UP
	p.spread = 6.0
	p.initial_velocity_min = 0.16
	p.initial_velocity_max = 0.25
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.005
	p.scale_amount_max = 0.014
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.018
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


# ---------------------------------------------------------------- the cabinet

static func cabinet(b: SceneTree) -> void:
	const WIDE := 0.67
	const FRONT := -0.275
	var n := Pieces.start("Cabinet", "cabinet")
	n.set("kind", &"cabinet")
	n.add_child(b.shown("cabinet_wood", "cabinet_wood", "Wood"))
	n.add_child(b.shown("cabinet_iron", "iron", "Iron"))
	n.add_child(b.shown("cabinet_lamp", "lamp_on", "Lamp"))
	branch(n, "Shelves")
	var glass: Mesh = b.keep(sheet(Vector3(WIDE - 0.108, 0, 0), Vector3(0, 1.38, 0)), "res://scenes/bits/cabinet_glass.res")
	for title: String in ["LeftDoor", "RightDoor"]:
		var left := title == "LeftDoor"
		var door := branch(n, title, Vector3(-WIDE if left else WIDE, 0, FRONT + 0.002))
		var leaf := branch(door, "Leaf")
		if not left:
			leaf.rotation.y = PI
		leaf.add_child(b.shown("cabinet_door", "cabinet_wood", "Wood"))
		leaf.add_child(see_through(b, "Glass", glass, "pane", Vector3(0.052, 0.40, 0.0)))
		var knob: MeshInstance3D = b.shown("cabinet_knob", "gold", "Knob")
		if not left:
			knob.scale.z = -1.0
		leaf.add_child(knob)
	var harbour := branch(n, "Harbour", Vector3(0, 1.900, FRONT + 0.020))
	harbour.add_child(b.shown("medal", "gold", "Disc"))
	harbour.add_child(b.shown("medal_ribbon", "fabric", "Ribbon"))
	harbour.scale = Vector3.ONE * 2.0
	harbour.rotation_degrees = Vector3(90, 0, 0)
	harbour.visible = false
	var coins := branch(n, "Coins", Vector3(0.06, 1.257, -0.47))
	coins.add_child(b.shown("bowl", "cabinet_wood", "Bowl"))
	var heap: MeshInstance3D = b.shown("coin_heap", "gold", "Heap")
	heap.position.y = 0.020
	heap.scale = Vector3(0.19, 0.42, 0.30)
	coins.add_child(heap)
	var teeth := branch(n, "Teeth")
	var medals := branch(n, "Medals")
	var rings := branch(n, "Rings")
	for i in 5:
		var tooth: MeshInstance3D = b.shown("shark_tooth", "scuffed", "Tooth%d" % (i + 1))
		tooth.position = Vector3(0.19 + 0.055 * (i % 3), 1.262, -0.42 - 0.075 * (i / 3))
		tooth.rotation_degrees = Vector3(0, -20 + i * 23, 0)
		teeth.add_child(tooth)
		var medal := branch(medals, "Medal%d" % (i + 1), Vector3(0.36 + 0.058 * i, 1.330, -0.675))
		medal.add_child(b.shown("medal", "gold", "Disc"))
		medal.add_child(b.shown("medal_ribbon", "fabric", "Ribbon"))
		medal.rotation_degrees = Vector3(82, 0, 0)
		var ring := branch(rings, "Ring%d" % (i + 1), Vector3(0.40 + 0.045 * i, 1.268, -0.43 - 0.03 * (i % 2)))
		ring.add_child(b.shown("gold_ring", "gold", "Band"))
		ring.add_child(b.shown("ring_stone", "scuffed", "Stone"))
		ring.rotation_degrees.y = i * 40.0
	var top := branch(n, "Top") # what is left of the animals with a name, see trophy.gd
	var iron := branch(top, "Harpoon", Vector3(-0.02, 2.075, -0.60))
	iron.add_child(b.shown("old_harpoon", "scuffed", "Iron"))
	iron.rotation_degrees = Vector3(0, 82, 8)
	var jaw := branch(top, "Jaw", Vector3(0.36, 2.085, -0.42))
	jaw.add_child(b.shown("barracuda_jaw", "scuffed", "Bone"))
	jaw.rotation_degrees = Vector3(4, 24, 0)
	var spoon: MeshInstance3D = b.shown("spoon_bent", "scuffed", "Spoon")
	spoon.position = Vector3(0.062, -0.05, 0.10)
	spoon.rotation_degrees = Vector3(20, 20, 0)
	jaw.add_child(spoon)
	var tag := branch(top, "Tag", Vector3(-0.40, 2.055, -0.40))
	tag.add_child(b.shown("number_tag", "scuffed", "Disc"))
	tag.rotation_degrees = Vector3(68, 12, 0)
	for one: Node3D in top.get_children():
		one.visible = false
	var cards := branch(n, "Cards")
	var paper := PlaneMesh.new()
	paper.orientation = PlaneMesh.FACE_Z
	paper.size = Vector2(0.185, 0.165)
	var i := 0
	for kind: StringName in Species.ALL:
		var row := i / 6
		var at := Vector3((i % 6 - 2.5) * 0.202, 1.795 - row * 0.185, -0.480 + row * 0.046 + 0.010)
		var card := branch(cards, String(kind).to_pascal_case(), at)
		card.rotation_degrees.x = -14.0
		var face := MeshInstance3D.new()
		face.name = "Card"
		face.mesh = paper
		face.material_override = b.keep(card_paint(b, StringName("fish_" + kind), Color(0.90, 0.82, 0.64)), "res://materials/card_%s.tres" % kind)
		card.add_child(face)
		card.add_child(words("Weight", 48, 0.040, Vector3(0, -0.053, 0.002)))
		i += 1
	var plate: MeshInstance3D = b.shown("cabinet_plate", "gold", "Plate")
	plate.position = Vector3(0, 1.895, FRONT + 0.026)
	plate.visible = false
	var title := words("Words", 64, 0.052, Vector3(0, -0.002, 0.007))
	title.text = "ALL EIGHT"
	plate.add_child(title)
	n.add_child(plate)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.position = Vector3(0, 1.36, -0.30)
	light.omni_range = 1.7
	light.omni_attenuation = 1.1
	light.light_color = Color(1.0, 0.84, 0.58)
	light.light_energy = 0.4
	n.add_child(light)
	var solid := Pieces.start("Solid")
	n.add_child(solid)
	solid.add_child(b.box_shape("Box", Vector3(1.36, 2.0, 0.47), Vector3(0, 1.0, -0.505)))
	n.add_child(Pieces.use_spot(b, n, Vector3(1.38, 2.3, 0.50), Vector3(0, 1.15, -0.500))) # up to what stands on top
	b.pack(n, "res://scenes/pieces/cabinet.tscn")


static func card_paint(b: SceneTree, icon: StringName, paper: Color) -> ShaderMaterial:
	var m := (b.paint["card"] as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("icon", Catalogue.icon(icon))
	m.set_shader_parameter("paper", paper)
	return m


# ---------------------------------------------------------------- the pond

static func on_island(b: SceneTree, island: Node3D) -> void:
	var land := load("res://scenes/treasure/land_home.res") as LandMap
	var p := Node3D.new()
	p.name = "Pond"
	p.set_script(load("res://scripts/pond.gd"))
	p.set("land", land)
	var mark := branch(p, "Mark")
	mark.add_child(b.shown("pond_mark", "branch", "Stakes"))
	mark.add_child(b.shown("pond_mark_rope", "rope", "Rope"))
	var gate := branch(p, "Gate")
	gate.add_child(b.shown("pond_fence", "branch", "Fence"))
	gate.add_child(b.shown("pond_rope", "rope", "Rope"))
	gate.add_child(b.shown("pond_net", "pond_netting", "Net"))
	var door := branch(gate, "Door")
	door.add_child(b.shown("pond_gate", "branch", "Frame"))
	door.add_child(b.shown("pond_gate_net", "pond_netting", "Net"))
	var foot := Vector2(10.6, 26.55)
	var board := branch(p, "Board", Vector3(foot.x, land.height(foot), foot.y))
	board.add_child(b.shown("pond_board", "tank_wood", "Boards"))
	var plates := branch(board, "Plates")
	var paper := PlaneMesh.new()
	paper.orientation = PlaneMesh.FACE_Z
	paper.size = Vector2(0.355, 0.330)
	for i in 12:
		var plate := branch(plates, "Plate%d" % (i + 1), Vector3((i % 6 - 2.5) * 0.392, 1.170 - (i / 6) * 0.385, 0.048))
		plate.rotation_degrees.z = [1.5, -1.0, 0.6, -1.8, 1.1, -0.4, -1.2, 0.9, -0.7, 1.6, -1.4, 0.3][i]
		var face := MeshInstance3D.new()
		face.name = "Card"
		face.mesh = paper
		face.material_override = b.paint["card"]
		face.position.z = 0.012 # just clear of the board that stands out most
		plate.add_child(b.shown("pond_plate", "cabinet_wood", "Wood"))
		plate.add_child(face)
		plate.add_child(words("Weight", 64, 0.078, Vector3(0, -0.108, 0.015)))
	var solid := StaticBody3D.new()
	solid.name = "Solid"
	p.add_child(solid)
	var one := Vector2(21.75, 25.18)
	var other := Vector2(15.35, 28.88)
	var way := (other - one).normalized()
	var turn := atan2(-way.y, way.x)
	for part: Array in [["Near", 0.0, 2.66, 0.55], ["Door", 2.66, 4.58, 0.50], ["Far", 4.58, 7.39, 0.55]]:
		var middle: Vector2 = one + way * (part[1] + part[2]) * 0.5
		var c: CollisionShape3D = b.box_shape(part[0], Vector3(part[2] - part[1], 2.2, 0.10), Vector3(middle.x, part[3] - 1.1, middle.y))
		c.rotation.y = turn
		solid.add_child(c)
	solid.add_child(b.box_shape("Board", Vector3(2.5, 1.6, 0.12), board.position + Vector3(0, 0.75, -0.01)))
	spot(b, p, "MarkUse", Vector3(6.6, 1.3, 0.5), Vector3(18.55, 0.75, 27.03), turn)
	spot(b, p, "DoorUse", Vector3(2.0, 2.4, 0.45), Vector3(18.6, 0.2, 27.0), turn)
	spot(b, p, "GateUse", Vector3(0.5, 1.4, 0.5), Vector3(14.57, land.height(Vector2(14.57, 29.33)) + 0.65, 29.33), 0.0)
	spot(b, p, "BoardUse", Vector3(2.6, 1.7, 0.3), board.position + Vector3(0, 0.80, 0.05), 0.0)
	island.add_child(p)


static func spot(b: SceneTree, home: Node3D, title: String, size: Vector3, at: Vector3, turn: float) -> void:
	var a := Area3D.new()
	a.name = title
	a.collision_layer = 8
	a.collision_mask = 0
	a.monitoring = false
	a.set_script(load("res://scripts/pond_spot.gd"))
	a.add_child(b.box_shape("Shape", size, Vector3.ZERO))
	a.position = at
	a.rotation.y = turn
	home.add_child(a)


static func icons() -> Dictionary:
	return {
		"tank": ["res://scenes/pieces/tank.tscn", 26.0, 16.0, 0.0, 4.0],
		"cabinet": ["res://scenes/pieces/cabinet.tscn", 24.0, 10.0, 0.0, 4.0],
	}
