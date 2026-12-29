extends RefCounted
## Builds a player: a body, eyes, hands, and what the hands can hold. Called by build_scenes.gd, which is "b" here.

static func make(b: SceneTree) -> void:
	var p := CharacterBody3D.new()
	p.name = "Player"
	p.set_script(load("res://scripts/player.gd"))
	p.collision_layer = 4
	p.collision_mask = 3
	var c := CollisionShape3D.new()
	c.name = "Shape"
	var body := CapsuleShape3D.new()
	body.radius = 0.3
	body.height = 1.75
	c.shape = body
	c.position.y = 0.875
	p.add_child(c)
	for pair: Array in [["Controls", "player_input"], ["Sounds", "player_sounds"], ["Pockets", "pockets"], ["Needs", "needs"], ["Builder", "builder"], ["Goals", "goals"]]:
		var n := Node.new()
		n.name = pair[0]
		n.set_script(load("res://scripts/%s.gd" % pair[1]))
		p.add_child(n)
	var cam := Camera3D.new()
	cam.name = "Camera"
	cam.fov = 68.0
	cam.near = 0.05
	cam.far = 4000.0
	cam.position.y = 1.62
	cam.current = true
	var ray := RayCast3D.new()
	ray.name = "UseRay"
	ray.target_position = Vector3(0, 0, -2.6)
	ray.collision_mask = 1 | 2 | 8
	ray.collide_with_areas = true
	cam.add_child(ray)
	cam.add_child(hands(b))
	p.add_child(cam)
	p.add_to_group(&"players", true)
	b.pack(p, "res://scenes/player.tscn")


static func node(title: String, script := "", at := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = title
	n.position = at
	if script != "":
		n.set_script(load("res://scripts/%s.gd" % script))
	return n


## Something in your hands. It never throws a shadow, because it is drawn closer than it really is.
static func held(b: SceneTree, mesh: String, paint: String, title := "") -> MeshInstance3D:
	var m: MeshInstance3D = b.shown(mesh, paint + "_held", title)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


static func hands(b: SceneTree) -> Node3D:
	var h := node("Hands", "hands")
	var right := node("Right")
	right.add_child(held(b, "glove_right", "scuffed", "Glove"))
	right.add_child(held(b, "sleeve_right", "fabric", "Sleeve"))
	# name, parts, where the glove closes on it, and how far it is rolled. The hammer is turned over so its face comes down first.
	for tool: Array in [["HookInHand", ["hook_iron", "hook_rope"], Vector3(0, 0, -0.085), 0.0], ["SpearInHand", ["spear_wood", "spear_iron", "spear_rope"], Vector3(0, 0, -0.10), 0.0],
			["HammerInHand", ["hammer_wood", "hammer_iron"], Vector3(0, 0, -0.03), 180.0]]:
		var t := node(tool[0], "", tool[2])
		t.rotation_degrees.z = tool[3]
		for part: String in tool[1]:
			t.add_child(held(b, part, part.get_slice("_", 1)))
		right.add_child(t)
	h.add_child(right)
	var left := node("Left")
	left.add_child(held(b, "glove_left", "scuffed", "Glove"))
	left.add_child(held(b, "sleeve_left", "fabric", "Sleeve"))
	var coil := held(b, "rope_coil", "rope", "Coil")
	coil.position = Vector3(0.0, -0.105, 0.0) # looped over the hand and hanging down
	coil.rotation_degrees = Vector3(0, 0, -90)
	coil.scale = Vector3.ONE * 0.62
	left.add_child(coil)
	h.add_child(left)
	var hook := node("Hook", "hook_tool")
	var head := node("Head")
	for part: String in ["iron", "rope"]:
		head.add_child(b.shown("hook_" + part, part))
	hook.add_child(head)
	var line := MultiMeshInstance3D.new()
	line.name = "Line"
	line.set_script(load("res://scripts/rope_line.gd"))
	var many := MultiMesh.new()
	many.mesh = b.keep(rope_bit(), "res://scenes/bits/rope_bit.res")
	line.multimesh = many
	line.material_override = b.paint["rope"]
	hook.add_child(line)
	h.add_child(hook)
	h.add_child(node("Spear", "spear_tool"))
	return h


## One metre of rope, standing up, with its middle at the origin. RopeLine stretches lots of these from hand to hook.
static func rope_bit() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 6
	for i in SIDES + 1:
		var a := TAU * i / SIDES
		var out := Vector3(cos(a), 0, sin(a))
		for y: float in [-0.5, 0.5]:
			s.set_color(Color.WHITE)
			s.set_normal(out)
			s.set_uv(Vector2((y + 0.5) * 6.0, float(i) / SIDES))
			s.add_vertex(out * 0.0125 + Vector3(0, y, 0))
	for i in SIDES:
		for k: int in [0, 1, 2, 2, 1, 3]:
			s.add_index(i * 2 + k)
	return s.commit()
