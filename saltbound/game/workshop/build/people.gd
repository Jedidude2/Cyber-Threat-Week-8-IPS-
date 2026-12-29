extends RefCounted
## Builds a player: a body, eyes, hands, and what the hands can hold. Called by build_scenes.gd, which is "b" here.

static var _made := {} # meshes saved in this run

## The paint for skin and clothes. scripts/looks.gd gives each person their own colours.
static func paint(b: SceneTree) -> void:
	for title: String in ["arm_skin", "arm_gear"]:
		b.special(title, "people", {"picture": b.tex(title), "shine": 0.0 if title == "arm_skin" else 0.12})
		b.special(title + "_held", "people_held", {"picture": b.tex(title), "shine": 0.0 if title == "arm_skin" else 0.12})


static func make(b: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute("res://scenes/people")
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
	for pair: Array in [["Controls", "player_input"], ["Sounds", "player_sounds"], ["Pockets", "pockets"], ["Needs", "needs"], ["Builder", "builder"], ["Goals", "goals"], ["Outfit", "outfit"]]:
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
	b.ask(&"on_player", [b, p])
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
	# name, parts, where the hand closes on it, and how far it is rolled. The hammer is turned over so its face comes down first.
	for tool: Array in [["HookInHand", ["hook_iron", "hook_rope"], Vector3(0, 0, -0.085), 0.0], ["SpearInHand", ["spear_wood", "spear_iron", "spear_rope"], Vector3(0, 0, -0.10), 0.0],
			["HammerInHand", ["hammer_wood", "hammer_iron"], Vector3(0, 0, -0.03), 180.0]]:
		var t := node(tool[0], "", tool[2])
		t.rotation_degrees.z = tool[3]
		for part: String in tool[1]:
			t.add_child(held(b, part, part.get_slice("_", 1)))
		right.add_child(t)
	h.add_child(right)
	var left := node("Left")
	var coil := node("HookInHand", "", Vector3(0.0, -0.105, 0.0)) # the spare rope, looped over the hand and hanging down
	coil.rotation_degrees = Vector3(0, 0, -90)
	coil.scale = Vector3.ONE * 0.62 # its strands are as thick as a "thick" grip
	coil.add_child(held(b, "rope_coil", "rope", "Coil"))
	left.add_child(coil)
	h.add_child(left)
	h.add_child(arm(b, "RightArm"))
	var other := arm(b, "LeftArm")
	other.scale.x = -1.0
	h.add_child(other)
	var hook := node("Hook", "hook_tool")
	var head := node("Head")
	for part: String in ["iron", "rope"]:
		head.add_child(b.shown("hook_" + part, part))
	hook.add_child(head)
	b.keep(rope_bit(), "res://scenes/bits/rope_bit.res")
	hook.add_child(rope(b, "Line", "rope"))
	hook.add_child(rope(b, "Slack", "rope_held"))
	hook.add_child(rope(b, "Tail", "rope_held"))
	h.add_child(hook)
	h.add_child(node("Spear", "spear_tool"))
	b.ask(&"in_hands", [b, h])
	return h


## An arm with everything it can wear, from workshop/models/arm.glb. Its script picks what to show.
static func arm(b: SceneTree, title: String) -> Node3D:
	var a := node(title, "arm")
	var bones := skeleton(b, "res://workshop/models/arm.glb", "arm", func(part: String) -> Material: return b.paint["arm_skin_held" if part.begins_with("Skin") else "arm_gear_held"])
	for m: MeshInstance3D in bones.get_children():
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4)) # it is right in front of you, so it is always drawn
	a.add_child(bones)
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://workshop/models/grips.json"))
	var grips := {}
	var fingers: PackedStringArray = (book["rest"]["turns"] as Dictionary).keys()
	for grip: String in book:
		if grip == "rest_frame":
			continue
		var s: Array = book[grip]["seat"]
		var turns: Array[Quaternion] = []
		for f in fingers:
			var q: Array = book[grip]["turns"][f]
			turns.append(Quaternion(q[0], q[1], q[2], q[3]).normalized())
		grips[grip] = [Transform3D(Basis(Quaternion(s[0], s[1], s[2], s[3]).normalized()), Vector3(s[4], s[5], s[6])), turns]
	a.set("grips", grips)
	a.set("fingers", fingers)
	var fore: Array = book["rest_frame"]["up_fore"]
	var upper: Array = book["rest_frame"]["up_upper"]
	a.set("fore", Vector3(fore[0], fore[1], fore[2]))
	a.set("upper", Vector3(upper[0], upper[1], upper[2]))
	return a


## The bones and skins out of a .glb, with the meshes saved by themselves so that every copy shares them.
static func skeleton(b: SceneTree, file: String, title: String, paint_for: Callable) -> Skeleton3D:
	var whole := (load(file) as PackedScene).instantiate()
	var from := whole.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var out := Skeleton3D.new()
	out.name = "Bones"
	for i in from.get_bone_count():
		out.add_bone(from.get_bone_name(i))
	for i in from.get_bone_count():
		out.set_bone_parent(i, from.get_bone_parent(i))
		out.set_bone_rest(i, from.get_bone_rest(i))
		out.set_bone_pose(i, from.get_bone_rest(i))
	var skin: Skin = null
	for m: MeshInstance3D in from.find_children("*", "MeshInstance3D", true, false):
		if skin == null:
			var at := "res://scenes/people/%s_bones.res" % title
			skin = load(at) if ResourceLoader.exists(at) and _made.has(at) else b.keep(m.skin.duplicate(), at)
			_made[at] = true
		var path := "res://scenes/people/%s_%s.res" % [title, String(m.name).to_snake_case()]
		var n := MeshInstance3D.new()
		n.name = m.name
		n.mesh = load(path) if _made.has(path) else b.keep(m.mesh.duplicate(), path)
		_made[path] = true
		n.skin = skin
		n.skeleton = NodePath("..")
		n.material_override = paint_for.call(String(m.name))
		out.add_child(n)
	whole.free()
	return out


## A rope that hangs between two points. See RopeLine.
static func rope(b: SceneTree, title: String, paint: String) -> MultiMeshInstance3D:
	var line := MultiMeshInstance3D.new()
	line.name = title
	line.set_script(load("res://scripts/rope_line.gd"))
	var many := MultiMesh.new()
	many.mesh = load("res://scenes/bits/rope_bit.res")
	line.multimesh = many
	line.material_override = b.paint[paint]
	return line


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
