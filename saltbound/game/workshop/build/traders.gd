extends RefCounted
## Builds the three boats that come by to trade, the people aboard, the talking card and the trade list. Called by build_scenes.gd, which is "b" here.
##
## The shapes come from tools/make_boats.py and tools/make_skippers.py. The water is at height 0 on a boat and its bow points to -z.

const Pieces := preload("res://workshop/build/pieces.gd")

## Which paint each part of a boat wears.
const WEARS := {
	"scuffed": "scuffed", "paint": "boat_planks", "wood": "wood", "iron": "iron", "rope": "rope", "signs": "boat_signs", "fabric": "fabric",
	"cloth": "boat_cloth", "steel": "boat_steel", "yellow": "container_yellow",
}
## Where the joints of each person are, as tools/make_skippers.py prints them: sideways, up, forward.
const JOINTS := {
	"nola": {"hip": Vector2(0.090, 0.78), "neck": 0.470, "eyes": Vector2(0.130, -0.094), "mouth": Vector2(0.060, -0.104), "shoulder": Vector2(0.178, 0.362), "elbow": -0.235},
	"jasper": {"hip": Vector2(0.076, 0.975), "neck": 0.530, "eyes": Vector2(0.139, -0.096), "mouth": Vector2(0.066, -0.108), "shoulder": Vector2(0.166, 0.424), "elbow": -0.275},
	"boof": {"hip": Vector2(0.108, 0.87), "neck": 0.580, "eyes": Vector2(0.130, -0.097), "mouth": Vector2(0.052, -0.120), "shoulder": Vector2(0.238, 0.462), "elbow": -0.240},
}


static func paint(b: SceneTree) -> void:
	b.special("boat_planks", "surface", {"picture": b.tex("boat_planks")})
	b.special("boat_signs", "surface", {"picture": b.tex("boat_signs"), "hatching": 0.25})
	b.special("boat_steel", "surface", {"picture": b.tex("hull"), "tint": Color(1.0, 0.92, 0.86)})
	b.special("boat_cloth", "boat_cloth", {"picture": b.tex("boat_cloth")})
	b.special("smoke", "smoke", {})
	b.special("smoke_dark", "smoke", {"tone": Color(0.42, 0.42, 0.44), "rate": 0.8, "rise": 1.5, "size": 0.20})


static func make(b: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute("res://scenes/traders")
	b.keep(puffs(), "res://scenes/bits/puffs.res")
	b.keep(wake_mesh(), "res://scenes/bits/boat_wake.res")
	trawler(b)
	catamaran(b)
	barge(b)
	b.pack(trade_page(), "res://scenes/trade_page.tscn")


## Two grids, the card, and a layer on top for the prices.
static func trade_page() -> Control:
	var page := Control.new()
	page.name = "TradePage"
	page.set_script(load("res://scripts/trade_page.gd"))
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: Array in [["Mine", "slot_grid"], ["Theirs", "slot_grid"], ["Card", "bag_card"], ["Tags", ""]]:
		var one := Control.new()
		one.name = part[0]
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if part[1] != "":
			one.set_script(load("res://scripts/%s.gd" % part[1]))
		page.add_child(one)
	return page


static func place(b: SceneTree, world: Node3D) -> void:
	var visits := Node3D.new()
	visits.name = "Traders"
	visits.set_script(load("res://scripts/visits.gd"))
	world.add_child(visits)
	for title: String in ["trawler", "catamaran", "barge"]:
		visits.add_child((load("res://scenes/traders/%s.tscn" % title) as PackedScene).instantiate())


# ---------------------------------------------------------------- a boat

## The hull with everything that is painted on it. "parts" are the paints it was made in.
static func boat(b: SceneTree, title: String, parts: Array, long: float, wide: float, deck: float) -> AnimatableBody3D:
	var n := AnimatableBody3D.new()
	n.name = title.to_pascal_case()
	n.set_script(load("res://scripts/visitor.gd"))
	n.collision_layer = 2
	n.collision_mask = 0
	n.set("long", long)
	n.set("wide", wide)
	n.set("deck_height", deck)
	var none := Node3D.new() # it has no pieces to build on, but everything that asks a ship about its deck gets an answer
	none.name = "Deck"
	none.set_script(load("res://scripts/deck.gd"))
	n.add_child(none)
	n.set("deck", none)
	for part: String in parts:
		n.add_child(b.shown("%s_%s" % [title, part], WEARS[part], part.to_pascal_case()))
	var lamps := lamp_mesh(b, title + "_lamps")
	n.add_child(lamps)
	n.set("boat_lamps", lamps)
	var foam := ShaderMaterial.new()
	foam.shader = load("res://shaders/wake.gdshader")
	foam.render_priority = 5 # after the water
	var wake := MeshInstance3D.new()
	wake.name = "Wake"
	wake.mesh = load("res://scenes/bits/boat_wake.res")
	wake.material_override = foam
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake.scale = Vector3(wide / 3.5, 1.0, long / 10.3)
	n.add_child(wake)
	n.set("boat_wake", wake)
	return n


static func lamp_mesh(b: SceneTree, mesh: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = "Lamps"
	m.mesh = b.model(mesh)
	var glow := ShaderMaterial.new()
	glow.shader = load("res://shaders/boat_lamp.gdshader")
	glow.set_shader_parameter("burn", 0.0)
	m.material_override = glow
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


static func smoke(b: SceneTree, title: String, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = "Smoke"
	m.mesh = load("res://scenes/bits/puffs.res")
	m.material_override = (b.paint[title] as ShaderMaterial).duplicate()
	m.position = at
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3(-7, -0.5, -7), Vector3(14, 6, 14)) # the puffs go much further than the mesh knows
	return m


## A solid wall or beam between two points on the deck.
static func side(n: Node, title: String, from: Vector3, to: Vector3, high: float, thick := 0.14) -> void:
	var c := CollisionShape3D.new()
	c.name = title
	var box := BoxShape3D.new()
	box.size = Vector3(thick, high, from.distance_to(to))
	c.shape = box
	c.transform = Transform3D(Basis(Vector3.UP, atan2(to.x - from.x, to.z - from.z)), (from + to) / 2.0 + Vector3(0, high / 2.0, 0))
	n.add_child(c)


## A solid shape with corners. Every point is there twice, once on each side of the boat.
static func block(n: Node, title: String, points: Array) -> void:
	var all := PackedVector3Array()
	for p: Vector3 in points:
		all.append(p)
		all.append(Vector3(-p.x, p.y, p.z))
	var c := CollisionShape3D.new()
	c.name = title
	var hull := ConvexPolygonShape3D.new()
	hull.points = all
	c.shape = hull
	n.add_child(c)


static func box(b: SceneTree, n: Node, title: String, size: Vector3, at: Vector3, turned := 0.0) -> void:
	var c: CollisionShape3D = b.box_shape(title, size, at)
	c.rotation.y = deg_to_rad(turned)
	n.add_child(c)


static func light(title: String, at: Vector3, colour := Color(1.0, 0.76, 0.42), reach := 7.0, bright := 1.5) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = title
	l.position = at
	l.light_color = colour
	l.light_energy = bright
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.shadow_enabled = false
	l.visible = false
	return l


## Everything to do with trade: who is aboard, where they stand, what there is to look at, and the lamps.
## "stands" has four places with the way to face there: beside the stall, at the left rail, where they work, at the right rail.
static func trade(b: SceneTree, n: Node, kind: StringName, stands: Array, stall_size: Vector3, stall_at: Vector3) -> Node3D:
	var t := Node3D.new()
	t.name = "Trade"
	t.set_script(load("res://scripts/trader.gd"))
	t.set("kind", kind)
	t.set("boat", n)
	n.add_child(t)
	var who := person(b, kind)
	who.position = stands[0][0]
	t.add_child(who)
	t.set("skipper", who)
	var places := PackedVector3Array()
	var ways := PackedFloat32Array()
	for p: Array in stands:
		places.append(p[0])
		ways.append(deg_to_rad(p[1]))
	t.set("stands", places)
	t.set("facings", ways)
	var spot := Pieces.use_spot(b, t, stall_size, stall_at)
	spot.name = "Stall"
	t.add_child(spot)
	var near := Pieces.use_spot(b, t, Vector3(0.75, 1.9, 0.75), Vector3(0, 0.95, 0))
	near.name = "Person"
	who.add_child(near)
	return t


# ---------------------------------------------------------------- the three of them

static func trawler(b: SceneTree) -> void:
	var n := boat(b, "trawler", ["scuffed", "paint", "wood", "iron", "rope", "signs", "fabric"], 10.5, 3.5, 0.80)
	block(n, "Hull", [Vector3(1.62, 0.80, -2.45), Vector3(1.72, 0.80, 1.4), Vector3(1.46, 0.80, 5.0), Vector3(1.4, 0.0, -2.45), Vector3(1.6, 0.0, 1.4), Vector3(1.38, 0.0, 4.95), Vector3(0.1, -0.9, -2.45), Vector3(0.1, -0.9, 4.6)])
	block(n, "Bow", [Vector3(1.40, 1.54, -2.45), Vector3(0.98, 1.70, -3.9), Vector3(0.45, 1.88, -4.8), Vector3(0.02, 1.98, -5.45), Vector3(1.2, 0.0, -2.45), Vector3(0.5, 0.0, -4.4), Vector3(0.02, 0.0, -5.0), Vector3(0.02, -0.8, -2.45), Vector3(0.02, -0.7, -4.3)])
	for s: float in [-1.0, 1.0]:
		var which := "Left" if s < 0 else "Right"
		side(n, which + "RailBack", Vector3(s * 1.42, 0.8, 4.95), Vector3(s * 1.70, 0.8, 2.58), 0.80)
		side(n, which + "RailMiddle", Vector3(s * 1.75, 0.8, 1.62), Vector3(s * 1.72, 0.8, -0.5), 0.80)
		side(n, which + "RailFront", Vector3(s * 1.72, 0.8, -0.5), Vector3(s * 1.44, 0.8, -2.45), 0.92)
		side(n, which + "Post", Vector3(s * 1.22, 0.8, 4.46), Vector3(s * 1.22, 0.8, 4.34), 2.15, 0.12)
	side(n, "Stern", Vector3(-1.45, 0.8, 4.98), Vector3(1.45, 0.8, 4.98), 0.80)
	box(b, n, "House", Vector3(1.94, 2.10, 2.02), Vector3(0, 1.85, -1.36))
	box(b, n, "Winch", Vector3(1.50, 0.76, 0.52), Vector3(0, 1.18, 0.78))
	box(b, n, "Drum", Vector3(2.0, 1.12, 0.96), Vector3(0, 1.36, 4.42))
	box(b, n, "Mast", Vector3(0.17, 3.0, 0.17), Vector3(0, 2.3, 0))
	box(b, n, "Table", Vector3(1.82, 0.62, 0.62), Vector3(0.28, 1.11, 3.42))
	box(b, n, "Cooler", Vector3(0.40, 0.42, 0.64), Vector3(1.12, 1.01, 2.86))
	var t := trade(b, n, &"nola", [[Vector3(-0.62, 0.80, 2.72), 0.0], [Vector3(-1.28, 0.80, 1.42), 90.0], [Vector3(0.45, 0.80, 1.52), 0.0], [Vector3(1.28, 0.80, 1.42), -90.0]], Vector3(1.9, 0.95, 0.75), Vector3(0.28, 1.28, 3.42))
	n.add_child(smoke(b, "smoke", Vector3(-0.60, 3.62, -0.85)))
	n.set("boat_smoke", n.get_node("Smoke"))
	n.set("engine_at", Vector3(0, 0.6, -1.0))
	t.add_child(light("Lamp", Vector3(0.0, 2.62, 4.05), Color(1.0, 0.76, 0.42), 7.5, 1.7))
	t.add_child(light("Lamp2", Vector3(0.3, 2.45, 0.25), Color(1.0, 0.72, 0.38), 5.0, 1.0))
	b.pack(n, "res://scenes/traders/trawler.tscn")


static func catamaran(b: SceneTree) -> void:
	var n := boat(b, "catamaran", ["scuffed", "wood", "rope", "iron", "signs", "fabric", "cloth"], 9.3, 4.7, 0.72)
	box(b, n, "Deck1", Vector3(3.9, 0.12, 5.7), Vector3(0, 0.66, 0.33))
	for s: float in [-1.0, 1.0]:
		var which := "Left" if s < 0 else "Right"
		var x := s * 1.90
		var hull := CollisionShape3D.new() # a long canoe, with a low step at the back
		hull.name = which + "Hull"
		var shape := ConvexPolygonShape3D.new()
		shape.points = PackedVector3Array([Vector3(x - 0.38, 0.60, 3.15), Vector3(x + 0.38, 0.60, 3.15), Vector3(x - 0.40, 0.61, -0.4), Vector3(x + 0.40, 0.61, -0.4), Vector3(x - 0.32, 0.66, -3.0), Vector3(x + 0.32, 0.66, -3.0),
			Vector3(x, 0.92, -4.85), Vector3(x, -0.46, 3.0), Vector3(x, -0.46, -1.8), Vector3(x, -0.2, -4.5)])
		hull.shape = shape
		n.add_child(hull)
		box(b, n, which + "Step", Vector3(0.68, 0.34, 1.35), Vector3(x, 0.17, 3.80))
		box(b, n, which + "Tread", Vector3(0.50, 0.16, 0.26), Vector3(s * 1.86, 0.46, 3.24))
		side(n, which + "Grab", Vector3(s * 2.18, 0.35, 4.15), Vector3(s * 2.18, 0.35, 3.15), 1.0, 0.06)
	box(b, n, "Net", Vector3(3.2, 0.06, 1.75), Vector3(0, 0.60, -3.32))
	box(b, n, "Hut", Vector3(2.04, 1.92, 1.68), Vector3(0, 1.68, 1.98))
	box(b, n, "Mast", Vector3(0.17, 3.0, 0.17), Vector3(0, 2.2, -0.35))
	box(b, n, "Table", Vector3(0.78, 0.80, 1.06), Vector3(1.38, 1.10, -0.01))
	box(b, n, "Rack", Vector3(0.12, 1.45, 1.45), Vector3(-1.62, 1.45, 0.31))
	var t := trade(b, n, &"jasper", [[Vector3(0.45, 0.72, -1.10), 0.0], [Vector3(-1.70, 0.72, -1.35), 90.0], [Vector3(0.66, 0.72, -0.12), -90.0], [Vector3(1.70, 0.72, -1.35), -90.0]], Vector3(0.95, 0.75, 1.2), Vector3(1.38, 1.55, -0.01))
	n.set("engine_loud", -26.0) # hardly any engine at all. He sails
	n.set("engine_at", Vector3(0, 0.4, 3.4))
	n.set("boat_sail", n.get_node("Cloth"))
	t.add_child(light("Lamp", Vector3(0.0, 2.28, 0.05), Color(1.0, 0.72, 0.38), 6.5, 1.5))
	t.add_child(light("Lamp2", Vector3(0.0, 2.2, -2.3), Color(1.0, 0.78, 0.46), 5.0, 1.0))
	b.pack(n, "res://scenes/traders/catamaran.tscn")


static func barge(b: SceneTree) -> void:
	var n := boat(b, "barge", ["scuffed", "steel", "yellow", "iron", "wood", "rope", "signs", "fabric"], 11.2, 4.4, 0.55)
	block(n, "Hull", [Vector3(2.12, 0.55, 5.46), Vector3(2.12, 0.55, -5.66), Vector3(2.12, 0.0, 5.45), Vector3(2.12, 0.0, -5.1), Vector3(2.12, -0.5, 5.05), Vector3(2.12, -0.5, -4.3)])
	box(b, n, "Caravan", Vector3(1.88, 2.14, 2.62), Vector3(0.95, 1.62, 2.85))
	box(b, n, "Doorstep", Vector3(0.44, 0.12, 0.50), Vector3(-0.20, 0.61, 3.50))
	box(b, n, "Counter", Vector3(2.06, 0.98, 0.74), Vector3(-0.60, 1.04, -0.42))
	box(b, n, "EngineShape", Vector3(1.10, 1.02, 1.35), Vector3(-0.95, 1.06, 4.62))
	box(b, n, "Crane", Vector3(0.40, 2.9, 0.40), Vector3(-0.05, 2.0, -3.05))
	box(b, n, "Tyres", Vector3(0.80, 0.86, 0.80), Vector3(1.42, 0.98, -4.62))
	box(b, n, "Washer", Vector3(0.62, 0.86, 0.60), Vector3(1.38, 0.98, -3.62), -12.0)
	box(b, n, "Sheets", Vector3(0.45, 1.10, 1.05), Vector3(1.62, 1.10, -2.80), 6.0)
	box(b, n, "Bath", Vector3(1.42, 0.60, 0.74), Vector3(1.02, 0.85, -1.92), -16.0)
	box(b, n, "Pipes", Vector3(0.75, 0.46, 2.6), Vector3(-1.58, 0.78, -4.1), -13.0)
	box(b, n, "Television", Vector3(0.64, 0.48, 0.42), Vector3(-1.35, 1.20, -3.95), 24.0)
	var t := trade(b, n, &"boof", [[Vector3(-0.55, 0.55, 0.36), 0.0], [Vector3(-1.62, 0.55, 0.62), 90.0], [Vector3(-1.05, 0.55, 3.50), 180.0], [Vector3(1.55, 0.55, 0.55), -90.0]], Vector3(2.1, 0.9, 0.9), Vector3(-0.60, 1.62, -0.42))
	var engine := Node3D.new() # it shakes
	engine.name = "Engine"
	engine.position = Vector3(-1.0, 0.69, 4.62)
	engine.add_child(b.shown("barge_engine_scuffed", "scuffed", "Block"))
	engine.add_child(b.shown("barge_engine_iron", "iron", "Pipes"))
	n.add_child(engine)
	n.set("boat_engine", engine)
	n.set("engine_at", engine.position + Vector3(0, 0.5, 0))
	n.set("engine_loud", -7.0) # you hear him long before you see him
	n.set("engine_pitch", 0.82)
	n.add_child(smoke(b, "smoke_dark", engine.position + Vector3(0.36, 2.26, 0.14)))
	n.set("boat_smoke", n.get_node("Smoke"))
	t.set("radio_at", Vector3(-1.30, 1.75, -0.46))
	t.add_child(light("Lamp", Vector3(-0.42, 2.50, -0.5), Color(1.0, 0.76, 0.42), 7.0, 1.6))
	t.add_child(light("Lamp2", Vector3(-1.0, 2.4, 2.4), Color(1.0, 0.62, 0.40), 5.5, 1.0))
	b.pack(n, "res://scenes/traders/barge.tscn")


# ---------------------------------------------------------------- the people

static func person(b: SceneTree, title: String) -> Node3D:
	var j: Dictionary = JOINTS[title]
	var who := Node3D.new()
	who.name = "Skipper"
	who.set_script(load("res://scripts/skipper.gd"))
	var add := func(part: String, under: Node3D, at: Vector3) -> Node3D:
		var m: MeshInstance3D = b.shown("%s_%s" % [title, part], "scuffed", part.to_pascal_case())
		m.position = at
		under.add_child(m)
		return m
	var hip: Vector2 = j.hip
	add.call("leg_l", who, Vector3(-hip.x, hip.y, 0))
	add.call("leg_r", who, Vector3(hip.x, hip.y, 0))
	var body: Node3D = add.call("body", who, Vector3(0, hip.y, 0))
	var head: Node3D = add.call("head", body, Vector3(0, j.neck, 0))
	add.call("eyes", head, Vector3(0, j.eyes.x, j.eyes.y))
	add.call("mouth", head, Vector3(0, j.mouth.x, j.mouth.y))
	for s: Array in [["l", -1.0], ["r", 1.0]]:
		var arm: Node3D = add.call("arm_" + s[0], body, Vector3(s[1] * j.shoulder.x, j.shoulder.y, 0))
		add.call("fore_" + s[0], arm, Vector3(0, j.elbow, 0))
	who.set("hip_height", hip.y)
	return who


# ---------------------------------------------------------------- shapes made here

## Seven round balls in one mesh, one for each puff. shaders/smoke.gdshader lets them rise.
static func puffs() -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 10
	ball.rings = 5
	var from := ball.get_mesh_arrays()
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	const COUNT := 7
	var points: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
	var ways: PackedVector3Array = from[Mesh.ARRAY_NORMAL]
	var order: PackedInt32Array = from[Mesh.ARRAY_INDEX]
	for i in COUNT:
		for k in points.size():
			s.set_color(Color(float(i) / COUNT, fposmod(i * 0.618, 1.0), 0.0))
			s.set_normal(ways[k])
			s.add_vertex(points[k])
		for k in order:
			s.add_index(k + i * points.size())
	return s.commit()


## White water: a stroke along each side that opens out behind the boat, and a churning patch where the engine pushes.
## Made for a hull 10.3 long and 3.5 wide, and laid on the waves by shaders/wake.gdshader.
static func wake_mesh() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	const STEPS := 30
	for one: float in [-1.0, 1.0]:
		for i in STEPS + 1:
			var t := float(i) / STEPS
			var back := -5.3 + 22.0 * t
			var middle := 1.92 * sqrt(clampf((back + 5.3) / 4.2, 0.0, 1.0)) + 0.30 * maxf(back - 4.0, 0.0)
			var wide := 0.10 + 0.55 * t
			for v: float in [0.0, 1.0]:
				s.set_normal(Vector3.UP)
				s.set_uv(Vector2(t * 0.96, v))
				s.set_uv2(Vector2.ZERO)
				s.add_vertex(Vector3(one * (middle + (v - 0.35) * wide), 0.0, back))
		for i in STEPS:
			for k: int in [0, 1, 2, 2, 1, 3]:
				s.add_index(count + i * 2 + k)
		count += (STEPS + 1) * 2
	const RINGS := 7
	const ROUND := 18
	for i in RINGS + 1:
		var r := float(i) / RINGS
		for k in ROUND:
			var a := TAU * k / ROUND
			var at := Vector3(sin(a) * 1.5 * r, 0.0, 8.0 + cos(a) * 4.4 * r)
			s.set_normal(Vector3.UP)
			s.set_uv(Vector2(at.x, at.z) * 0.8)
			s.set_uv2(Vector2(1.0, r))
			s.add_vertex(at)
	for i in RINGS:
		for k in ROUND:
			var a := count + i * ROUND + k
			var c := count + i * ROUND + (k + 1) % ROUND
			for n: int in [a, c, a + ROUND, a + ROUND, c, c + ROUND]:
				s.add_index(n)
	return s.commit()
