extends RefCounted
## What makes the raft go: the anchor on its winch, the paddle, the sail, the tiller, and the white water along the hull.
## The models come from tools/make_rig.py. Called by build_scenes.gd, which is "b" here.

const Pieces := preload("res://workshop/build/pieces.gd")
const People := preload("res://workshop/build/people.gd")


static func paint(b: SceneTree) -> void:
	b.special("sail", "sail", {"picture": b.tex("sail")})
	b.special("canvas", "surface", {"picture": b.tex("sail")})
	b.special("swirl", "swirl", {})
	b.special("hull_foam", "hull_foam", {})


## See make_icons.gd.
static func icons() -> Dictionary:
	var boom := Vector3(0, 2.05, 0)
	var yard := Vector3(0, 3.83, 0)
	var helm := Vector3(0, 0, -0.885)
	return {
		"paddle": [[["paddle_wood", "wood"], ["paddle_rope", "rope"]], 90.0, 66.0, -42.0, 4.0, Vector3(2.0, 2.0, 0.85)],
		"sail": [[["sail_step", "wood"], ["sail_mast", "wood"], ["sail_boom", "wood", boom], ["sail_boom_rope", "rope", boom], ["sail_yard", "wood", yard], ["sail_cloth", "sail", boom]], 14.0, 6.0, 0.0, 4.0],
		"tiller": [[["tiller_wood", "wood"], ["tiller_rope", "rope"], ["helm_wood", "wood", helm], ["helm_rope", "rope", helm], ["helm_iron", "iron", helm]], 62.0, 12.0, 0.0, 4.0],
	}


static func parts(b: SceneTree, onto: Node3D, list: Array) -> void:
	for p: Array in list:
		onto.add_child(b.shown(p[0], p[1]))


static func node(title: String, at := Vector3.ZERO, script := "") -> Node3D:
	var n := Node3D.new()
	n.name = title
	n.position = at
	if script != "":
		n.set_script(load("res://scripts/%s.gd" % script))
	return n


static func rope_line(b: SceneTree, title: String) -> MultiMeshInstance3D:
	var line := MultiMeshInstance3D.new()
	line.name = title
	line.set_script(load("res://scripts/rope_line.gd"))
	var many := MultiMesh.new()
	many.mesh = b.keep(People.rope_bit(), "res://scenes/bits/rope_bit.res")
	line.multimesh = many
	line.material_override = b.paint["rope"]
	return line


## Called while the raft is being built.
static func on_raft(b: SceneTree, raft: Node3D) -> void:
	var anchor := node("Anchor", Vector3.ZERO, "anchor")
	raft.add_child(anchor)
	anchor.set("ship", raft)
	var winch := node("Winch")
	parts(b, winch, [["winch_wood", "wood"], ["winch_rope", "rope"], ["winch_iron", "iron"]])
	var drum := node("Drum", Vector3(0, 0.29, -0.085))
	parts(b, drum, [["drum_wood", "wood"], ["drum_rope", "rope"]])
	winch.add_child(drum)
	winch.add_child(Pieces.use_spot(b, anchor, Vector3(0.95, 0.95, 0.55), Vector3(0.05, 0.25, -0.17)))
	anchor.add_child(winch)
	var iron := node("Iron")
	parts(b, iron, [["anchor_iron", "iron"], ["anchor_wood", "wood"], ["anchor_rope", "rope"]])
	anchor.add_child(iron)
	anchor.add_child(rope_line(b, "Line"))
	var way := node("UnderWay", Vector3.ZERO, "under_way")
	raft.add_child(way)
	way.set("ship", raft)
	var foam := MultiMeshInstance3D.new()
	foam.name = "Foam"
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = strip()
	foam.multimesh = many
	foam.material_override = b.paint["hull_foam"]
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	way.add_child(foam)


## A strip of water along one side of a floor piece: 1.5 m long, and 0.8 m out from the side along -z.
static func strip() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		for j in 3:
			s.set_uv(Vector2(i / 6.0, j / 2.0))
			s.set_normal(Vector3.UP)
			s.add_vertex(Vector3((i / 6.0 - 0.5) * 1.5, 0, 0.06 - 0.8 * j / 2.0))
	for i in 6:
		for j in 2:
			var a := i * 3 + j
			for k: int in [a, a + 1, a + 3, a + 3, a + 1, a + 4]:
				s.add_index(k)
	return s.commit()


static func make(b: SceneTree) -> void:
	sail(b)
	tiller(b)


## The mast stands in the middle of the piece. The boom turns round it, and the yard slides up it.
static func sail(b: SceneTree) -> void:
	var n := node("Sail", Vector3.ZERO, "sail")
	n.set("kind", &"sail")
	parts(b, n, [["sail_step", "wood"], ["sail_mast", "wood"], ["sail_lines", "rope"]])
	var boom := node("Boom", Vector3(0, 2.05, 0))
	parts(b, boom, [["sail_boom", "wood"], ["sail_boom_rope", "rope"]])
	var furled := node("Furled")
	parts(b, furled, [["sail_furled", "canvas"], ["sail_ties", "rope"]])
	boom.add_child(furled)
	var yard := node("Yard", Vector3(0, 1.78, 0))
	parts(b, yard, [["sail_yard", "wood"], ["sail_yard_rope", "rope"]])
	boom.add_child(yard)
	var cloth: MeshInstance3D = b.shown("sail_cloth", "sail", "Cloth")
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	cloth.custom_aabb = AABB(Vector3(-0.5, -0.5, -1.5), Vector3(3.0, 3.5, 3.0))
	boom.add_child(cloth)
	var tail := node("Tail", Vector3(1.86, 0, 0))
	parts(b, tail, [["sail_tail", "rope"]])
	boom.add_child(tail)
	var hold: Area3D = Pieces.use_spot(b, n, Vector3(0.55, 1.05, 0.55), Vector3(1.86, -0.45, 0))
	hold.set_script(load("res://scripts/part_spot.gd"))
	hold.set("of", n)
	hold.set("part", &"boom")
	hold.name = "BoomSpot"
	boom.add_child(hold)
	n.add_child(boom)
	var solid := node("Solid")
	n.add_child(solid)
	for part: Array in [["Foot", 0.17, 0.66, 0.33], ["Mast", 0.075, 4.4, 2.2]]:
		var c := CollisionShape3D.new()
		c.name = part[0]
		var can := CylinderShape3D.new()
		can.radius = part[1]
		can.height = part[2]
		c.shape = can
		c.position.y = part[3]
		solid.add_child(c)
	var mast: Area3D = Pieces.use_spot(b, n, Vector3(0.42, 1.7, 0.42), Vector3(0, 0.95, 0))
	mast.set_script(load("res://scripts/part_spot.gd"))
	mast.set("of", n)
	mast.set("part", &"mast")
	mast.name = "MastSpot"
	n.add_child(mast)
	b.pack(n, "res://scenes/pieces/sail.tscn")


## It stands at the edge of a piece, with the rudder over the side.
static func tiller(b: SceneTree) -> void:
	var n := node("Tiller", Vector3.ZERO, "tiller")
	n.set("kind", &"tiller")
	parts(b, n, [["tiller_wood", "wood"], ["tiller_rope", "rope"]])
	var helm := node("Helm", Vector3(0, 0, -0.885))
	parts(b, helm, [["helm_wood", "wood"], ["helm_rope", "rope"], ["helm_iron", "iron"]])
	n.add_child(helm)
	var solid := node("Solid")
	n.add_child(solid)
	solid.add_child(b.box_shape("Frame", Vector3(0.66, 0.80, 0.30), Vector3(0, 0.40, -0.62)))
	n.add_child(Pieces.use_spot(b, n, Vector3(0.9, 0.75, 1.25), Vector3(0, 0.80, -0.25)))
	b.pack(n, "res://scenes/pieces/tiller.tscn")


## The paddle has two sets of paint: one for when it is just in your hands, and one that the sea can cover.
static func in_hands(b: SceneTree, hands: Node3D) -> void:
	var right := hands.get_node("Right")
	var t := node("PaddleInHand")
	var idle := node("Idle")
	var real := node("Real")
	for part: String in ["paddle_wood", "paddle_rope"]:
		idle.add_child(People.held(b, part, part.get_slice("_", 1)))
		var m: MeshInstance3D = b.shown(part, part.get_slice("_", 1))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		real.add_child(m)
	real.hide()
	t.add_child(idle)
	t.add_child(real)
	right.add_child(t)
	var tool := node("Paddle", Vector3.ZERO, "paddle_tool")
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.7, 1.7)
	quad.subdivide_width = 5
	quad.subdivide_depth = 5
	for i in 4:
		var s := MeshInstance3D.new()
		s.name = "Swirl%d" % (i + 1)
		s.mesh = quad
		s.material_override = b.paint["swirl"]
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.hide()
		tool.add_child(s)
	hands.add_child(tool)
