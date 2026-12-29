extends RefCounted
## Builds what spearfishing needs: what each person feels, the spear and its band, the spear gun, the line and the wild fish.
## Called by build_scenes.gd, which is "b" here.

const People := preload("res://workshop/build/people.gd")

const GUN: Array[Array] = [["gun_wood", "wood"], ["gun_iron", "iron"], ["gun_rope", "rope"], ["gun_rubber", "scuffed"]]
const SHAFT_LIES := Vector3(0.0, 0.098, 0.055) ## the shaft's back end, measured from the grip
const LEAN := 72.0 ## see spear_gun_tool.gd


## Paint for a spear that flies through the water. It bends light, like the fish it is after.
static func paint(b: SceneTree) -> void:
	for title: String in ["wood", "iron", "rope", "scuffed"]:
		var m := (b.paint[title] as ShaderMaterial).duplicate() as ShaderMaterial
		m.shader = load("res://shaders/wet.gdshader")
		b.paint[title + "_wet"] = b.keep(m, "res://materials/%s_wet.tres" % title)
	b.special("spear_line", "wet", {"picture": b.tex("scuffed"), "tint": Color(0.93, 0.95, 0.90), "hatching": 0.0})


static func make(b: SceneTree) -> void:
	b.keep(line_bit(), "res://scenes/bits/line_bit.res")
	_bit(b, "scale", _flake(6), Color(0.86, 0.92, 0.95), 1.0)
	_bit(b, "spark", _flake(4), Color(1.0, 0.86, 0.45), 1.0)
	_bit(b, "sand", _ball(), Color(0.62, 0.56, 0.42), 0.55)
	_bit(b, "smoke", _ball(), Color(0.42, 0.03, 0.03), 0.62)
	_bit(b, "bubble", _ball(), Color(0.84, 0.97, 1.0), 0.60)
	# Nobody plays with this one. It is there so that warm_up.gd draws each of these once before the game begins.
	var all := Node3D.new()
	all.name = "SpearBits"
	for kind: String in ["scale", "spark", "sand", "smoke", "bubble"]:
		var p := CPUParticles3D.new()
		p.name = kind.to_pascal_case()
		p.amount = 3
		p.mesh = load("res://scenes/bits/spear_%s.res" % kind)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.emitting = false
		all.add_child(p)
	all.add_child(spear_line(b))
	all.add_child(_pole(b))
	all.add_child(_gun_shaft(b))
	b.pack(all, "res://scenes/catch/spear_bits.tscn")


static func icons() -> Dictionary:
	return {"spear_gun": [[["gun_wood", "wood"], ["gun_iron", "iron"], ["gun_rope", "rope"], ["gun_rubber", "scuffed"],
		["gun_shaft", "iron", SHAFT_LIES], ["gun_band", "scuffed", Vector3(0, 0.095, -0.77), Vector3.ZERO, 0.62], ["gun_wire", "scuffed", Vector3(0, 0.095, -0.15)]], 78.0, 16.0, -32.0, 4.0, Vector3(1.9, 1.7, 0.86)]}


# ---------------------------------------------------------------- in the hands

static func in_hands(b: SceneTree, hands: Node3D) -> void:
	var spear := hands.get_node(^"Right/SpearInHand") as Node3D
	for part: Array in [["spear_loop", "scuffed", "Loop"], ["spear_tie", "rope", "Tie"], ["spear_band", "scuffed", "Band"], ["spear_web", "scuffed", "Web"]]:
		spear.add_child(People.held(b, part[0], part[1], part[2]))
	(spear.get_node(^"Band") as Node3D).hide()
	(spear.get_node(^"Web") as Node3D).hide()
	var tool := hands.get_node(^"Spear")
	tool.add_child(_flying(b, _pole(b), {"fastest": 13.0, "drag": 2.2, "line_long": 3.5, "long": 2.19, "comes_back": true}))

	var gun := Node3D.new()
	gun.name = "SpearGunInHand"
	gun.rotation_degrees.x = -LEAN
	for part in GUN:
		gun.add_child(People.held(b, part[0], part[1]))
	var shaft := People.held(b, "gun_shaft", "iron", "Shaft")
	shaft.position = SHAFT_LIES
	gun.add_child(shaft)
	gun.add_child(People.held(b, "gun_band", "scuffed", "Band"))
	gun.add_child(People.held(b, "gun_wire", "scuffed", "Wire"))
	hands.get_node(^"Right").add_child(gun)
	var work := Node3D.new()
	work.name = "SpearGun"
	work.set_script(load("res://scripts/spear_gun_tool.gd"))
	work.add_child(_flying(b, _gun_shaft(b), {"fastest": 26.0, "drag": 1.6, "line_long": 9.0, "long": 1.16, "comes_back": false}))
	hands.add_child(work)


## A shaft that can leave the hand, with its line. See spear_shaft.gd.
static func _flying(b: SceneTree, look: Node3D, numbers: Dictionary) -> Node3D:
	var s := Node3D.new()
	s.name = "Shaft"
	s.set_script(load("res://scripts/spear_shaft.gd"))
	for k: String in numbers:
		s.set(k, numbers[k])
	s.add_child(look)
	s.add_child(spear_line(b))
	return s


## The whole pole spear, with its point at 0, 0, 0.
static func _pole(b: SceneTree) -> Node3D:
	var n := Node3D.new()
	n.name = "Pole"
	for part: Array in [["spear_wood", "wood"], ["spear_iron", "iron"], ["spear_rope", "rope"], ["spear_loop", "scuffed"], ["spear_tie", "rope"]]:
		var m: MeshInstance3D = b.shown(part[0], part[1] + "_wet")
		m.position.z = 1.46
		m.extra_cull_margin = 2.8
		n.add_child(m)
	return n


static func _gun_shaft(b: SceneTree) -> Node3D:
	var m: MeshInstance3D = b.shown("gun_shaft", "iron_wet", "Steel")
	m.position.z = 1.185
	m.extra_cull_margin = 2.8
	return m


static func spear_line(b: SceneTree) -> MultiMeshInstance3D:
	var line := MultiMeshInstance3D.new()
	line.name = "Line"
	line.set_script(load("res://scripts/spear_line.gd"))
	var many := MultiMesh.new()
	many.mesh = load("res://scenes/bits/line_bit.res")
	line.multimesh = many
	line.material_override = b.paint["spear_line"]
	return line


## One metre of line, standing up, with its middle at the origin.
static func line_bit() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 5
	for i in SIDES + 1:
		var a := TAU * i / SIDES
		var out := Vector3(cos(a), 0, sin(a))
		for y: float in [-0.5, 0.5]:
			s.set_color(Color.WHITE)
			s.set_normal(out)
			s.set_uv(Vector2((y + 0.5) * 0.5, float(i) / SIDES))
			s.add_vertex(out * 0.0032 + Vector3(0, y, 0))
	for i in SIDES:
		for k: int in [0, 1, 2, 2, 1, 3]:
			s.add_index(i * 2 + k)
	return s.commit()


# ---------------------------------------------------------------- bits that fly about

static func _bit(b: SceneTree, title: String, mesh: Mesh, colour: Color, solid: float) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(colour, solid)
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED if solid >= 1.0 else BaseMaterial3D.CULL_BACK
	if solid < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if mesh is PrimitiveMesh:
		(mesh as PrimitiveMesh).material = m
	else:
		(mesh as ArrayMesh).surface_set_material(0, m)
	b.keep(mesh, "res://scenes/bits/spear_%s.res" % title)


static func _flake(sides: int) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_color(Color.WHITE)
	s.set_normal(Vector3.BACK)
	for i in sides:
		for a: float in [-1.0, TAU * i / sides, TAU * (i + 1) / sides]:
			s.add_vertex(Vector3.ZERO if a < 0.0 else Vector3(cos(a), sin(a) * 0.72, 0.0) * 0.5)
	return s.commit()


static func _ball() -> SphereMesh:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 9
	ball.rings = 5
	return ball


# ---------------------------------------------------------------- on people, their screens and in the world

static func on_player(b: SceneTree, player: Node) -> void:
	for part: Array in [["Feel", "feel"], ["Nerves", "nerves"]]:
		var n := Node.new()
		n.name = part[0]
		n.set_script(load("res://scripts/%s.gd" % part[1]))
		player.add_child(n)
	var string := Node3D.new()
	string.name = "FishString"
	string.set_script(load("res://scripts/fish_string.gd"))
	string.add_child(spear_line(b))
	player.add_child(string)


static func on_screen(_b: SceneTree, hud: Control) -> void:
	var edge := ColorRect.new()
	edge.name = "FeelEdge"
	edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint_ := ShaderMaterial.new()
	paint_.shader = load("res://shaders/feel.gdshader")
	edge.material = paint_
	hud.add_child(edge)
	hud.move_child(edge, hud.get_node("Sight").get_index()) # under the words
	var marks := Control.new()
	marks.name = "SpearMarks"
	marks.set_script(load("res://scripts/spear_marks.gd"))
	marks.set_anchors_preset(Control.PRESET_CENTER)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(marks)
	hud.move_child(marks, hud.get_node("Sight").get_index())


static func place(_b: SceneTree, world: Node3D) -> void:
	var hunt := Node3D.new()
	hunt.name = "Hunt"
	hunt.set_script(load("res://scripts/hunt.gd"))
	world.add_child(hunt)
