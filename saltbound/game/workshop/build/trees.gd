extends RefCounted
## Builds the palms you can fell, the axe, logs and what comes off them, the saw bench, and the stones, sticks and flax
## that lie about. Called by build_scenes.gd, which is "b" here. See scripts/trees.gd.

const FRESH := Color(0.98, 0.80, 0.50) ## wood that has just been cut
const Nature := preload("res://workshop/build/nature.gd")
const LooseParts := preload("res://workshop/build/loose.gd")

## kind: [path in palm_paths.json, crown, its turn, its size, how many logs]
const PALMS := {
	"palm_a": ["a", "crown_a", Vector3(0, 0, 0), 1.0, 3],
	"palm_b": ["b", "crown_b", Vector3(0, 40, 0), 0.95, 3],
	"palm_c": ["c", "crown_a", Vector3(0, 200, 0), 0.86, 2],
	"palm_lean": ["lean", "crown_a", Vector3(0, 70, -14), 1.0, 4],
}

## What lies about on the home island: [what, how many, lowest and highest ground, how far from the next one]
const HOME := [["stone", 14, Vector2(0.30, 1.9), 3.4], ["stick", 8, Vector2(0.7, 2.6), 4.0], ["flax", 9, Vector2(1.55, 4.0), 3.6]]
const LOOKS := {"stone": ["stone_b", "stone_c", "stone_a"], "stick": ["stick_a", "stick_b"], "flax": ["flax_full"]}


static func paint(b: SceneTree) -> void:
	var trunk := {"strokes": b.tex("sea.png"), "fresh": FRESH}
	b.special("trunk", "trunk", trunk.merged({"picture": b.tex("bark")}))
	b.special("log_wood", "trunk", trunk.merged({"picture": b.tex("bark"), "thick": FelledLog.THICK, "grain": Vector3(0, 0, 1)}))
	b.special("torn_wood", "trunk", trunk.merged({"picture": b.tex("bark")}))
	b.special("crown", "crown", {"picture": b.tex("leaf.png"), "fresh": Color(0.40, 0.56, 0.18), "dry": Color(0.72, 0.55, 0.26), "sway": 0.20})
	b.special("chip", "surface", {"picture": b.tex("scuffed"), "tint": Color(1.0, 0.80, 0.50), "hatching": 0.2})
	b.special("puff", "puff", {})
	b.special("husk", "surface", {"picture": b.tex("scuffed")})
	b.special("fresh_board", "surface", {"picture": b.tex("wood"), "tint": Color(1.75, 1.50, 1.15)})
	var axe := {
		"wood": {"picture": b.tex("wood"), "tint": Color(1.25, 1.12, 0.98)},
		"iron": {"picture": b.tex("iron"), "tint": Color(0.62, 0.62, 0.65), "shine": 0.25},
		"edge": {"picture": b.tex("iron"), "tint": Color(1.35, 1.35, 1.40), "shine": 0.5},
		"rope": {"picture": b.tex("rope.png")},
	}
	for part: String in axe:
		b.special("axe_%s_held" % part, "axe_held", axe[part])
		b.special("axe_" + part, "surface", axe[part]) # for the axe in somebody else's hands. See people.gd


static func make(b: SceneTree) -> void:
	for kind: String in PALMS:
		b.pack(palm(b, kind), "res://scenes/props/%s.tscn" % kind)
	forage(b)
	_lean_palm_goes_in(b)
	_stones_on_the_rocks(b)
	loose(b)
	saw_bench(b)
	home(b)


static func on_player(_b: SceneTree, player: Node) -> void:
	var f := Node.new()
	f.name = "Flinch"
	f.set_script(load("res://scripts/flinch.gd"))
	player.add_child(f)


static func in_hands(b: SceneTree, hands: Node3D) -> void:
	var t := Node3D.new()
	t.name = "AxeInHand"
	t.position.z = 0.30 # how far up the handle the right hand is while you stand there. See axe_tool.gd
	for part: String in ["wood", "iron", "edge", "rope"]:
		var m: MeshInstance3D = b.shown("axe_" + part, "axe_%s_held" % part, part.to_pascal_case())
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.add_child(m)
	hands.get_node("Right").add_child(t)
	var tool := Node3D.new()
	tool.name = "Axe"
	tool.set_script(load("res://scripts/axe_tool.gd"))
	var mark := MeshInstance3D.new()
	mark.name = "Mark"
	var ring := TorusMesh.new()
	ring.inner_radius = 0.97
	ring.outer_radius = 1.07
	ring.rings = 28
	ring.ring_segments = 5
	mark.mesh = ring
	mark.material_override = b.paint["ghost"]
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.visible = false
	tool.add_child(mark)
	hands.add_child(tool)


static func place(_b: SceneTree, world: Node3D) -> void:
	world.add_child((load("res://scenes/trees.tscn") as PackedScene).instantiate())


# ---------------------------------------------------------------- palms

static func palm(b: SceneTree, kind: String) -> StaticBody3D:
	var plan: Array = PALMS[kind]
	var rows: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://workshop/palm_paths.json")) as Dictionary)[plan[0]]
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for r: Array in rows:
		points.append(Vector3(r[0], r[1], r[2]))
		radii.append(r[3])
	var line := TrunkLine.new(points, radii)
	var p := StaticBody3D.new()
	p.name = kind.to_pascal_case()
	p.set_script(load("res://scripts/palm.gd"))
	p.set("middle", points)
	p.set("radii", radii)
	p.set("logs", plan[4])
	var top := Node3D.new()
	top.name = "Top"
	p.add_child(top)
	top.add_child(b.shown(kind, "trunk", "Trunk"))
	var crown: MeshInstance3D = b.shown(plan[1], "crown", "Leaves")
	var tip := FileAccess.get_file_as_string("res://assets/models/%s.tip" % kind).split_floats(" ")
	crown.position = Vector3(tip[-3], tip[-2] - 0.05, tip[-1])
	crown.rotation_degrees = plan[2]
	crown.scale = Vector3.ONE * (plan[3] as float)
	crown.extra_cull_margin = 2.0
	top.add_child(crown)
	var stump: MeshInstance3D = b.shown(kind, "trunk", "Stump")
	stump.visible = false
	p.add_child(stump)
	var torn: MeshInstance3D = b.shown("splinters", "torn_wood", "Torn")
	torn.visible = false
	p.add_child(torn)
	var shoot: MeshInstance3D = b.shown("palm_young", "palm", "Shoot")
	shoot.visible = false
	p.add_child(shoot)
	const PARTS := 4
	for i in PARTS: # posts along the trunk, a little shorter than it is
		var from := line.at(line.length * i / PARTS) if i > 0 else Vector3(points[0].x, -0.3, points[0].z)
		var to := line.at(line.length * (i + 1) / PARTS)
		var c := CollisionShape3D.new()
		c.name = "TrunkShape%d" % (i + 1)
		var can := CylinderShape3D.new()
		can.radius = line.thick(line.length * (i + 0.5) / PARTS)
		can.height = from.distance_to(to) + 0.06
		c.shape = can
		c.transform = Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5)
		p.add_child(c)
	var short := CollisionShape3D.new()
	short.name = "Short"
	var can := CylinderShape3D.new()
	can.radius = 0.15
	can.height = 0.8
	short.shape = can
	short.disabled = true
	p.add_child(short)
	return p


## The one palm on the sandbar was built before this. Put one there that can be felled.
static func _lean_palm_goes_in(b: SceneTree) -> void:
	const BAR := "res://scenes/places/sandbar.tscn"
	if not ResourceLoader.exists(BAR):
		return
	var bar := (load(BAR) as PackedScene).instantiate()
	var old := bar.get_node_or_null(^"Things/LeaningPalm") as Node3D
	if old == null:
		bar.free()
		return
	var trees := Node3D.new()
	trees.name = "Trees"
	bar.add_child(trees)
	var new := (load("res://scenes/props/palm_lean.tscn") as PackedScene).instantiate() as Node3D
	new.name = "LeaningPalm"
	new.transform = old.transform
	old.free()
	trees.add_child(new)
	var spots := Node3D.new()
	spots.name = "Forage"
	bar.add_child(spots)
	scatter(b, spots, b.model("sandbar"), [["stone", 3, Vector2(0.25, 2.5), 5.0], ["stick", 3, Vector2(0.5, 2.5), 5.0]], Vector2.ZERO, 26.0, [[new.position, 1.2]], 5)
	bar.scene_file_path = ""
	b.pack(bar, BAR)


static func _stones_on_the_rocks(b: SceneTree) -> void:
	const ROCKS := "res://scenes/places/gull_rocks.tscn"
	if not ResourceLoader.exists(ROCKS):
		return
	var rocks := (load(ROCKS) as PackedScene).instantiate()
	var spots := Node3D.new()
	spots.name = "Forage"
	rocks.add_child(spots)
	scatter(b, spots, b.model("gull_rocks"), [["stone", 4, Vector2(0.5, 3.5), 3.0]], Vector2.ZERO, 15.0, [], 9)
	rocks.scene_file_path = ""
	b.pack(rocks, ROCKS)


# ---------------------------------------------------------------- loose things

static func loose(b: SceneTree) -> void:
	var log: RigidBody3D = LooseParts.thing(b, "Log", "felled_log", Vector3(0.24, 0.24, FelledLog.LONG), 0.62)
	log.set("title", "log")
	log.set("slows", 0.45)
	log.add_child(b.shown("log", "log_wood", "Picture"))
	log.add_child(_can(FelledLog.THICK, FelledLog.LONG - 0.10))
	log.add_child((load("res://workshop/build/people.gd") as GDScript).call(&"rope", b, "Rope", "rope"))
	log.angular_damp = 0.5
	b.pack(log, "res://scenes/loose/log.tscn")

	_handful(b, "Split", "split log", &"timber", "log_half", "log_wood", Vector3(0.22, 0.13, 1.42), 0.62, Transform3D(Basis.IDENTITY, Vector3(0, 0.06, 0)), &"log_pick", false)
	_handful(b, "PalmLeaf", "palm leaf", &"palm_leaf", "frond", "palm", Vector3(0.62, 0.07, 2.2), 0.3, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, -0.04, 0)), &"pick_plant", true)
	_handful(b, "Coconut", "coconut", &"coconut", "coconut_husk", "husk", Vector3(0.2, 0.2, 0.22), 0.72, Transform3D.IDENTITY, &"stow", false, 0.098)


static func _handful(b: SceneTree, title: String, says: String, goods: StringName, mesh: String, paint_name: String, size: Vector3, density: float, look: Transform3D, pop: StringName, rots: bool, ball := 0.0) -> void:
	var c: RigidBody3D = LooseParts.thing(b, title, "handful", size, density)
	c.set("title", says)
	c.set("goods", goods)
	c.set("pop", pop)
	c.set("rots", rots)
	c.angular_damp = 1.4
	c.linear_damp = 0.1
	var m: MeshInstance3D = b.shown(mesh, paint_name, "Picture")
	m.transform = look
	c.add_child(m)
	if ball > 0.0:
		var s := CollisionShape3D.new()
		s.name = "Shape"
		var round_one := SphereShape3D.new()
		round_one.radius = ball
		s.shape = round_one
		c.add_child(s)
	else:
		c.add_child(b.box_shape("Shape", size, Vector3.ZERO))
	b.pack(c, "res://scenes/loose/%s.tscn" % title.to_snake_case())


static func _can(radius: float, long: float) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.name = "Shape"
	var can := CylinderShape3D.new()
	can.radius = radius
	can.height = long
	c.shape = can
	c.rotation_degrees.x = 90.0
	return c


# ---------------------------------------------------------------- the saw bench

static func saw_bench(b: SceneTree) -> void:
	var n := Node3D.new()
	n.name = "SawBench"
	n.set_script(load("res://scripts/saw_bench.gd"))
	n.set("kind", &"saw_bench")
	for part: Array in [["saw_bench_wood", "wood", "Frame"], ["saw_bench_iron", "iron", "Dogs"], ["saw_bench_rope", "rope", "Lashings"]]:
		n.add_child(b.shown(part[0], part[1], part[2]))
	var log: MeshInstance3D = b.shown("log", "log_wood", "Log")
	log.rotation_degrees.y = 90.0
	log.visible = false
	n.add_child(log)
	var shelf := Node3D.new()
	shelf.name = "Shelf"
	n.add_child(shelf)
	for i in SawBench.BOARDS:
		var board: MeshInstance3D = b.shown("sawn_board", "fresh_board", "Board%d" % (i + 1))
		board.position = SawBench.SPOTS[i]
		board.visible = false
		shelf.add_child(board)
	var saw: RigidBody3D = LooseParts.thing(b, "Saw", "long_saw", Vector3(0.1, 0.4, 1.6), 0.5)
	saw.set("title", "saw")
	saw.freeze = true
	for part: String in ["wood", "iron", "rope"]:
		saw.add_child(b.shown("saw_" + part, part, part.to_pascal_case()))
	saw.add_child(b.box_shape("Shape", Vector3(1.6, 0.3, 0.04), Vector3(0, 0.2, 0)))
	saw.position = SawBench.HANGS
	n.add_child(saw)
	var solid := Node3D.new()
	solid.name = "Solid"
	n.add_child(solid)
	solid.add_child(b.box_shape("Frame", Vector3(1.36, 0.72, 0.52), Vector3(0, 0.36, SawBench.BACK)))
	n.add_child((load("res://workshop/build/pieces.gd") as GDScript).call(&"use_spot", b, n, Vector3(1.46, 1.15, 0.66), Vector3(0, 0.58, SawBench.BACK)))
	b.pack(n, "res://scenes/pieces/saw_bench.tscn")


## Icons. See workshop/make_icons.gd.
static func icons() -> Dictionary:
	return {
		"axe": [[["axe_wood", "wood"], ["axe_iron", "iron"], ["axe_edge", "scuffed"], ["axe_rope", "rope"]], 90.0, 6.0, -42.0, 4.0, Vector3(1.6, 1.25, 1.0)],
		"saw_bench": [[["saw_bench_wood", "wood"], ["saw_bench_rope", "rope"], ["log", "log_wood", Vector3(0, 0.68, -0.42), Vector3(0, 90, 0)], ["saw_wood", "wood", Vector3(0, 0.80, -0.42)], ["saw_iron", "iron", Vector3(0, 0.80, -0.42)]], 28.0, 16.0, 0.0, 4.0],
	}


# ---------------------------------------------------------------- stones, sticks and flax

static func forage(b: SceneTree) -> void:
	for kind: String in LOOKS:
		for look: String in LOOKS[kind]:
			var a := Area3D.new()
			a.name = look.to_pascal_case()
			a.collision_layer = 8
			a.collision_mask = 0
			a.monitoring = false
			a.set_script(load("res://scripts/forage.gd"))
			a.set("kind", StringName(kind))
			var whole := Nature.parts(b, look)
			whole.name = "Whole"
			whole.scale = Vector3.ONE * ({"stone_a": 1.5, "stone_b": 1.15, "stone_c": 0.95, "flax_full": 0.62}.get(look, 1.0) as float)
			a.add_child(whole)
			if kind == "flax":
				var cut := Nature.parts(b, "flax_cut")
				cut.name = "Cut"
				cut.scale = Vector3.ONE * 0.62
				cut.visible = false
				a.add_child(cut)
				a.add_child(b.box_shape("Shape", Vector3(0.75, 0.95, 0.75), Vector3(0, 0.47, 0)))
			else: # a good deal bigger than it is, so you don't have to hunt for it
				a.add_child(b.box_shape("Shape", Vector3(0.62, 0.30, 0.50) if kind == "stick" else Vector3(0.42, 0.36, 0.42), Vector3(0, 0.12, 0)))
			b.pack(a, "res://scenes/props/%s_find.tscn" % look)


static func on_island(b: SceneTree, island: Node3D) -> void:
	var spots := Node3D.new()
	spots.name = "Forage"
	island.add_child(spots)
	var clear := []
	for home_of: String in ["Trees", "Rocks", "Things"]:
		for n: Node3D in island.get_node(home_of).get_children():
			clear.append([n.position, 1.1 if home_of == "Trees" else 1.7 * n.scale.x])
	scatter(b, spots, b.model("island"), HOME, Vector2(0, 0), 30.0, clear, 21)


## Puts things down on the ground, the same way every time. clear: a list of [place, how far to keep away from it].
static func scatter(b: SceneTree, home_node: Node3D, land: Mesh, plan: Array, middle: Vector2, reach: float, clear: Array, seed_number: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_number
	var ground := land.generate_triangle_mesh()
	for want: Array in plan:
		var done: Array[Vector3] = []
		var looks: Array = LOOKS[want[0]]
		for go in 4000:
			if done.size() >= int(want[1]):
				break
			var spread := 1.0 - 0.4 * float(go) / 4000.0 # a little closer together if they won't fit
			var a := rng.randf() * TAU
			var far := reach * sqrt(rng.randf())
			var hit := ground.intersect_ray(Vector3(middle.x + cos(a) * far, 40.0, middle.y + sin(a) * far), Vector3.DOWN)
			if hit.is_empty():
				continue
			var at: Vector3 = hit.position
			var up: Vector3 = (hit.normal as Vector3) * signf((hit.normal as Vector3).y)
			var height: Vector2 = want[2]
			if at.y < height.x or at.y > height.y or up.y < 0.86:
				continue
			if clear.any(func(c: Array) -> bool: return Vector2((c[0] as Vector3).x - at.x, (c[0] as Vector3).z - at.z).length() < float(c[1])):
				continue
			if done.any(func(p: Vector3) -> bool: return p.distance_to(at) < float(want[3]) * spread):
				continue
			done.append(at)
			clear.append([at, 1.0])
			var n := (load("res://scenes/props/%s_find.tscn" % looks[done.size() % looks.size()]) as PackedScene).instantiate() as Node3D
			n.name = "%s%d" % [(want[0] as String).to_pascal_case(), done.size()]
			var turn := Basis(Quaternion(Vector3.UP, up if want[0] != "flax" else Vector3.UP)) * Basis(Vector3.UP, rng.randf() * TAU)
			n.transform = Transform3D(turn, at - up * (0.012 if want[0] != "flax" else 0.0))
			home_node.add_child(n)
		if done.size() < int(want[1]):
			push_warning("room for only %d of %d %s" % [done.size(), want[1], want[0]])
		home_node.set_meta(want[0], done.size())


# ---------------------------------------------------------------- the node that looks after them

static func home(b: SceneTree) -> void:
	var t := Node3D.new()
	t.name = "Trees"
	t.set_script(load("res://scripts/trees.gd"))
	var litter := Node3D.new()
	litter.name = "Litter"
	litter.set_script(load("res://scripts/litter.gd"))
	t.add_child(litter)
	for pair: Array in [["Chip", b.model("chip"), "chip"], ["Leaf", b.model("leaf_bit"), "palm"], ["Sand", b.keep(_puff(), "res://scenes/bits/puff.res"), "puff"]]:
		var m := MultiMeshInstance3D.new()
		m.name = pair[0]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = pair[0] == "Sand"
		many.mesh = pair[1]
		m.multimesh = many
		m.material_override = b.paint[pair[2]]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		litter.add_child(m)
	b.pack(t, "res://scenes/trees.tscn")


## A lump of sand in the air, one metre wide. It is made smaller where it is used.
static func _puff() -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radial_segments = 12
	ball.rings = 7
	ball.radius = 0.5
	ball.height = 0.9
	var a := ball.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i] *= 1.0 + 0.16 * sin(v[i].x * 9.0 + v[i].z * 7.0) + 0.10 * cos(v[i].y * 11.0)
	a[Mesh.ARRAY_VERTEX] = v
	var white := PackedColorArray()
	white.resize(v.size())
	white.fill(Color.WHITE)
	a[Mesh.ARRAY_COLOR] = white
	a[Mesh.ARRAY_TANGENT] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
