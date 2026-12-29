extends RefCounted
## Builds the pieces of a house: floors on posts, walls, doors, roofs, stairs, and where they are all kept.
## Called by build_scenes.gd, which is "b" here. The meshes come from tools/make_home.py.
##
## A piece that can look several ways has nodes called Look1, Look2 and so on. See scripts/crowd.gd, which draws them.
## A wall stands on the edge of a floor piece, along x, with its outside at -z.

const Pieces := preload("res://workshop/build/pieces.gd")
const WALL := [[Vector3(1.38, 2.35, 0.11), Vector3(0, 1.25, 0)]]
const LOW := [[Vector3(1.38, 0.98, 0.11), Vector3(0, 0.55, 0)]]
const GATE := [[Vector3(0.22, 2.35, 0.11), Vector3(-0.58, 1.25, 0)], [Vector3(0.22, 2.35, 0.11), Vector3(0.58, 1.25, 0)]]


static func paint(b: SceneTree) -> void:
	b.special("thatch", "surface", {"picture": b.tex("thatch"), "tint": Color(1.52, 1.22, 0.70), "shine": 0.0})
	b.special("tin", "surface", {"picture": b.tex("tin"), "tint": Color(1.12, 1.12, 1.10), "shine": 0.2})
	b.special("dust", "surface", {"picture": b.tex("scuffed"), "tint": Color(0.86, 0.76, 0.58), "shine": 0.0})
	b.special("pane", "clear", {"tint": Color(0.78, 0.92, 0.95), "cover": 0.20, "line": 0.6})


static func make(b: SceneTree) -> void:
	part(b, "wall", [[["wall_a", "wood"]], [["wall_b", "wood"]], [["wall_c", "wood"]]], WALL)
	part(b, "half_wall", [[["half_wall", "wood"]]], LOW)
	part(b, "window", [[["window_a", "wood"]], [["window_b", "wood"]]], WALL)
	part(b, "doorway", [[["doorway", "wood"]]], GATE)
	part(b, "door", [[["door", "wood"], ["door_iron", "iron"]]], [])
	part(b, "fence", [[["fence", "wood"]]], LOW)
	part(b, "wall_tin", [[["wall_tin_a", "tin"], ["wall_tin_wood", "wood"]], [["wall_tin_b", "tin"], ["wall_tin_wood", "wood"]], [["wall_tin_c", "tin"], ["wall_tin_wood", "wood"]]], WALL)
	part(b, "half_wall_tin", [[["half_wall_tin", "tin"], ["half_wall_tin_wood", "wood"]]], LOW)
	part(b, "window_tin", [[["window_tin", "tin"], ["window_tin_wood", "wood"], ["window_glass", "pane"]]], WALL)
	part(b, "doorway_tin", [[["doorway_tin", "tin"], ["doorway_tin_wood", "wood"]]], GATE)
	part(b, "door_tin", [[["door_tin", "tin"], ["door_tin_wood", "wood"]]], [])
	part(b, "pillar", [[["pillar_wood", "wood"], ["pillar_rope", "rope"]]], [[Vector3(0.17, 2.35, 0.17), Vector3(0, 1.25, 0)]])
	part(b, "stairs", [[["stairs", "wood"]]], [[Vector3(1.2, 0.5, 1.4), Vector3(0, 0.3, 0)], [Vector3(1.2, 1.7, 1.4), Vector3(0, 0.9, -1.5)]])
	part(b, "steps", [[["steps", "wood"]]], [])
	part(b, "ladder", [[["ladder_wood", "wood"], ["ladder_rope", "rope"]]], [[Vector3(0.5, 2.3, 0.12), Vector3(0, 1.2, -0.62)]])
	part(b, "post", [[["post_a", "wood"]], [["post_b", "wood"]]], [])
	part(b, "joint", [[["joint_tall", "wood"]]], [])
	part(b, "joint_low", [[["joint_low", "wood"]]], [])
	floors(b)
	roofs(b)
	raiders_boat(b)
	var puff := SphereMesh.new() # a bit of dust
	puff.radius = 0.5
	puff.height = 1.0
	puff.radial_segments = 7
	puff.rings = 4
	puff.material = b.paint["dust"]
	b.keep(puff, "res://scenes/bits/dust.res")


static func shapes(b: SceneTree, n: Node3D, boxes: Array) -> void:
	var solid := Node3D.new()
	solid.name = "Solid"
	n.add_child(solid)
	for i in boxes.size():
		solid.add_child(b.box_shape("Box%d" % (i + 1), boxes[i][0], boxes[i][1]))


## looks: for every way it can look, a list of [mesh, paint].
static func part(b: SceneTree, title: String, looks: Array, boxes: Array) -> void:
	var n := Node3D.new()
	n.name = title.to_pascal_case()
	for i in looks.size():
		var look := Node3D.new()
		look.name = "Look%d" % (i + 1)
		look.visible = i == 0
		n.add_child(look)
		for one: Array in looks[i]:
			look.add_child(b.shown(one[0], one[1]))
	if not boxes.is_empty():
		shapes(b, n, boxes)
	b.pack(n, "res://scenes/pieces/%s.tscn" % title)


static func floors(b: SceneTree) -> void:
	var n := Pieces.start("Foundation", "floor_piece")
	n.add_child(b.shown("deck_a", "wood", "Boards"))
	n.add_child(b.shown("foundation_frame", "wood", "Frame"))
	var posts := Node3D.new()
	posts.name = "Posts"
	n.add_child(posts)
	for x: float in [-0.75, 0.75]:
		for z: float in [-0.75, 0.75]:
			var m: Node3D = b.shown("post_a" if x == z else "post_b", "wood", "Post%d" % (posts.get_child_count() + 1))
			m.position = Vector3(x, 0, z)
			posts.add_child(m)
	b.pack(n, "res://scenes/pieces/foundation.tscn")
	n = Pieces.start("Upper", "floor_piece")
	n.set("kind", &"upper")
	n.add_child(b.shown("upper_a", "wood", "Boards"))
	b.pack(n, "res://scenes/pieces/upper.tscn")


## One piece of roof by itself comes to a point in the middle. The game works out all other shapes, see roof_shape.gd.
static func roofs(b: SceneTree) -> void:
	var alone := [PackedInt32Array([0, 0, 0, 0, 1, 0, 0, 0, 0]), 15, PackedInt32Array([-1, -1, 1, -1, 1, 1, -1, 1]), 0]
	var many := Node3D.new() # the same paints on many copies at once have to be got ready too, see warm_up.gd
	many.name = "Crowds"
	for look: String in ["roof_palm", "roof_tin"]:
		var made := RoofShape.piece(StringName(look), alone)
		var n := Node3D.new()
		n.name = look.to_pascal_case()
		for one: Array in [["Cover", made[0], "thatch" if look == "roof_palm" else "tin"], ["Poles", made[1], "wood"]]:
			var m := MeshInstance3D.new()
			m.name = one[0]
			m.mesh = one[1]
			m.material_override = b.paint[one[2]]
			n.add_child(m)
		b.pack(n, "res://scenes/pieces/%s.tscn" % look)
	for one: Array in [["wall_a", "wood"], ["pillar_rope", "rope"], ["wall_tin_a", "tin"], ["window_glass", "pane"], ["door_iron", "iron"]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = b.model(one[0])
		mm.instance_count = 1
		var m := MultiMeshInstance3D.new()
		m.name = (one[0] as String).to_pascal_case()
		m.multimesh = mm
		m.material_override = b.paint[one[1]]
		many.add_child(m)
	b.pack(many, "res://scenes/house/crowds.tscn")


## Where everybody's buildings are kept.
## What the raiders come in: an old dinghy with a motor on the back.
static func raiders_boat(b: SceneTree) -> void:
	var n := Node3D.new()
	n.name = "RaidersBoat"
	var hull: MeshInstance3D = b.shown("dinghy", "boat_wood")
	hull.transform = Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3(1.15, 1.05, 1.15)), Vector3(0, -0.20, 0))
	n.add_child(hull)
	var motor: MeshInstance3D = b.shown("outboard", "iron")
	motor.position = Vector3(0, 0.42, 1.82)
	n.add_child(motor)
	b.pack(n, "res://scenes/house/raiders_boat.tscn")


static func place(_b: SceneTree, world: Node3D) -> void:
	var land := Node3D.new()
	land.name = "Buildings"
	land.set_script(load("res://scripts/land.gd"))
	world.add_child(land)
	var raid := Node3D.new()
	raid.name = "Raid"
	raid.set_script(load("res://scripts/raid.gd"))
	world.add_child(raid)


static func on_player(_b: SceneTree, player: Node3D) -> void:
	var s := Node.new()
	s.name = "Sleeper"
	s.set_script(load("res://scripts/sleeper.gd"))
	player.add_child(s)


static func icons() -> Dictionary:
	var ends := func(kind: String) -> Array: return [[kind, "wood", Vector3(-0.75, 0, 0)], [kind, "wood", Vector3(0.75, 0, 0)]]
	var tall: Array = ends.call("joint_tall")
	var low: Array = ends.call("joint_low")
	return {
		"foundation": [[["deck_a", "wood"], ["foundation_frame", "wood"], ["icon_post", "wood", Vector3(-0.75, 0, -0.75)], ["icon_post", "wood", Vector3(0.75, 0, -0.75)], ["icon_post", "wood", Vector3(-0.75, 0, 0.75)], ["icon_post", "wood", Vector3(0.75, 0, 0.75)]], 32.0, 20.0, 0.0, 4.0],
		"steps": [[["icon_steps", "wood"]], 214.0, 20.0, 0.0, 4.0],
		"upper": [[["upper_a", "wood"]], 32.0, 30.0, 0.0, 4.0],
		"stairs": [[["stairs", "wood"]], 40.0, 16.0, 0.0, 4.0],
		"ladder": [[["ladder_wood", "wood"], ["ladder_rope", "rope"]], 26.0, 8.0, 14.0, 4.0, Vector3(1.5, 1.0, 1.5)],
		"wall": [[["wall_a", "wood"]] + tall, 206.0, 10.0, 0.0, 4.0],
		"half_wall": [[["half_wall", "wood"]] + low, 206.0, 14.0, 0.0, 4.0],
		"window": [[["window_a", "wood"]] + tall, 206.0, 8.0, 0.0, 4.0],
		"doorway": [[["doorway", "wood"], ["door", "wood", Vector3(-0.45, 0, 0), Vector3(0, 24, 0)], ["door_iron", "iron", Vector3(-0.45, 0, 0), Vector3(0, 24, 0)]] + tall, 206.0, 8.0, 0.0, 4.0],
		"fence": [[["fence", "wood"]] + low, 206.0, 12.0, 0.0, 4.0],
		"pillar": [[["pillar_wood", "wood"], ["pillar_rope", "rope"]], 30.0, 8.0, 0.0, 4.0, Vector3(1.5, 1.0, 1.5)],
		"wall_tin": [[["wall_tin_b", "tin"], ["wall_tin_wood", "wood"]] + tall, 206.0, 10.0, 0.0, 4.0],
		"half_wall_tin": [[["half_wall_tin", "tin"], ["half_wall_tin_wood", "wood"]] + low, 206.0, 14.0, 0.0, 4.0],
		"window_tin": [[["window_tin", "tin"], ["window_tin_wood", "wood"], ["window_glass", "pane"]] + tall, 206.0, 8.0, 0.0, 4.0],
		"doorway_tin": [[["doorway_tin", "tin"], ["doorway_tin_wood", "wood"], ["door_tin", "tin", Vector3(-0.45, 0, 0), Vector3(0, 24, 0)], ["door_tin_wood", "wood", Vector3(-0.45, 0, 0), Vector3(0, 24, 0)]] + tall, 206.0, 8.0, 0.0, 4.0],
		"roof_palm": ["res://scenes/pieces/roof_palm.tscn", 32.0, 22.0, 0.0, 4.0],
		"roof_tin": ["res://scenes/pieces/roof_tin.tscn", 32.0, 22.0, 0.0, 4.0],
	}
