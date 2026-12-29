extends RefCounted
## Builds a player: a body, eyes, hands, and what the hands can hold. Called by build_scenes.gd, which is "b" here.

const GEAR: Array[String] = ["wetsuit", "shark_suit", "life_jacket", "tyre_", "mesh_gloves", "flippers", "dive_mask", "welding_helmet", "backpack"] ## clothes with a colour of their own

const SUITS: Array[String] = ["mesh_gloves", "wetsuit", "shark_suit", "tyre_vest"] ## what an arm can wear that is on the picture of diving things and armour

## Every kind of clothing: its parts on a body, or on an arm of your own. Then how it is turned for its icon: turn, tilt, roll.
## The front of a body faces -z, so turn 180 looks it in the eye.
const WORN := {
	"palm_hat": [["palm_hat"], 205.0, 24.0, 0.0], "cap": [["cap"], 222.0, 16.0, 0.0], "welding_helmet": [["welding_helmet"], 208.0, 6.0, 0.0],
	"dive_mask": [["dive_mask", "dive_mask_glass", "dive_mask_strap"], 210.0, 12.0, 0.0],
	"work_shirt": [["work_shirt", "work_shirt_R", "work_shirt_L"], 180.0, 4.0, 0.0], "wetsuit": [["wetsuit", "wetsuit_R", "wetsuit_L", "wetsuit_leg_R", "wetsuit_leg_L"], 180.0, 2.0, 0.0],
	"life_jacket": [["life_jacket"], 196.0, 4.0, 0.0], "tyre_vest": [["tyre_vest"], 200.0, 4.0, 0.0],
	"shark_suit": [["shark_suit", "shark_suit_R", "shark_suit_L", "shark_suit_leg_R", "shark_suit_leg_L"], 180.0, 2.0, 0.0],
	"shorts": [["shorts_R", "shorts_L", "legs_top"], 188.0, 4.0, 0.0], "work_trousers": [["work_trousers_R", "work_trousers_L", "legs_top"], 186.0, 3.0, 0.0],
	"tyre_guards": [["tyre_guards_R", "tyre_guards_L"], 196.0, 6.0, 0.0], "boots": [["boots_R", "boots_L"], 232.0, 20.0, 0.0],
	"flippers": [["flippers_R", "flippers_L", "flippers_blade_R", "flippers_blade_L"], 226.0, 48.0, 0.0],
	"work_gloves": [["arm/work_gloves"], 62.0, 14.0, -78.0], "mesh_gloves": [["arm/mesh_gloves"], 62.0, 14.0, -78.0], "backpack": [["backpack"], 24.0, 14.0, 0.0],
}

static var _made := {} # meshes saved in this run

## The paint for skin and clothes. scripts/looks.gd gives each person their own colours.
static func paint(b: SceneTree) -> void:
	for title: String in ["arm_skin", "arm_gear", "arm_suit"]:
		b.special(title, "people", {"picture": b.tex(title), "shine": 0.0 if title == "arm_skin" else 0.12})
		b.special(title + "_held", "people_held", {"picture": b.tex(title), "shine": 0.0 if title == "arm_skin" else 0.12})
	for pair: Array in [["body_skin_a", "body_skin_a"], ["body_skin_b", "body_skin_b"], ["body_wear", "body_wear"], ["body_gear", "body_gear"], ["body_legs", "body_wear"], ["body_hair", "body_wear"]]:
		b.special(pair[0], "people", {"picture": b.tex(pair[1]), "picture_size": 1.6})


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
	body(b, p)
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
	for m: GeometryInstance3D in h.find_children("*", "GeometryInstance3D", true, false):
		m.lod_bias = 100.0 # Never with fewer triangles. Godot goes by the far corner of a thing's box, so fingers right in front of you turned into claws
	return h


## An arm with everything it can wear, from workshop/models/arm.glb. Its script picks what to show.
static func arm(b: SceneTree, title: String) -> Node3D:
	var a := node(title, "arm")
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://workshop/models/grips.json"))
	var fore: Array = book["rest_frame"]["up_fore"]
	var upper: Array = book["rest_frame"]["up_upper"]
	# The arm can stretch. A bone can only do that along one of its own three axes, so these get one along the arm, and none hangs on another:
	# the hand would go out of shape with the arm it hangs on.
	var fore_way := Basis.looking_at(-Vector3(fore[0], fore[1], fore[2]).normalized())
	var upper_way := Basis.looking_at(-Vector3(upper[0], upper[1], upper[2]).normalized())
	var loose := {"UpperArm": upper_way, "Forearm": fore_way, "Twist": fore_way, "Wrist": Basis.IDENTITY, "Hand": Basis.IDENTITY}
	var bones := skeleton(b, "res://workshop/models/arm.glb", "arm", func(part: String) -> Material: return b.paint["arm_skin_held" if part.begins_with("Skin") else ("arm_suit_held" if part in SUITS else "arm_gear_held")], loose)
	for m: MeshInstance3D in bones.get_children():
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4)) # it is right in front of you, so it is always drawn
	a.add_child(bones)
	grips_for(a)
	return a


## What tools/make_people.py worked out about holding things, for an arm or a body.
static func grips_for(what: Node) -> void:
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
	what.set("grips", grips)
	what.set("fingers", fingers)
	if what.get("to_arm") != null:
		var t: Array = book["rest_frame"]["turn"]
		what.set("to_arm", Basis(Vector3(t[0], t[3], t[6]), Vector3(t[1], t[4], t[7]), Vector3(t[2], t[5], t[8])))
		return
	var fore: Array = book["rest_frame"]["up_fore"]
	var upper: Array = book["rest_frame"]["up_upper"]
	what.set("fore", Vector3(fore[0], fore[1], fore[2]))
	what.set("upper", Vector3(upper[0], upper[1], upper[2]))


## A whole person, for everybody else to see. It holds copies of whatever a player can have in their hands.
static func body(b: SceneTree, p: Node) -> void:
	var whole := node("Body", "body")
	for build: String in ["a", "b"]:
		var bones := skeleton(b, "res://workshop/models/body_%s.glb" % build, "body_" + build, func(part: String) -> Material:
			if part.begins_with("Skin"):
				return b.paint["body_skin_" + build]
			if part in ["Hair", "HairLow", "Tail", "Beard"]:
				return b.paint["body_hair"]
			for kind: String in GEAR:
				if part.begins_with(kind):
					return b.paint["body_gear"]
			return b.paint["body_legs" if part.begins_with("shorts") or part.begins_with("work_trousers") or part == "legs_top" else "body_wear"])
		bones.name = build.to_upper()
		for m: MeshInstance3D in bones.get_children():
			m.lod_bias = 3.0 # hands and faces stay whole at two metres
		whole.add_child(bones)
	var held_things := node("Held")
	for side: String in ["Right", "Left"]:
		var hand := node(side)
		for n: Node in p.get_node("Camera/Hands/" + side).get_children():
			if String(n.name).ends_with("InHand"):
				var copy := n.duplicate(Node.DUPLICATE_USE_INSTANTIATION) as Node3D
				out_in_the_world(b, copy)
				copy.visible = false
				hand.add_child(copy)
		held_things.add_child(hand)
	whole.add_child(held_things)
	grips_for(whole)
	var eyes: Array[Vector3] = []
	for build: String in ["a", "b"]:
		var e: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://workshop/models/body_%s.json" % build)) as Dictionary)["eyes"]
		eyes.append(Vector3(e[0], e[1], e[2]))
	whole.set("eyes_at", eyes)
	wear_scenes(b, whole, p.get_node("Camera/Hands/RightArm"))
	b.ask(&"on_body", [b, whole])
	b.pack(whole, "res://scenes/body.tscn")


## Pictures of clothes for the bag: [thing, turn, tilt, roll, pen], see make_icons.gd.
static func icons() -> Dictionary:
	var out := {}
	for kind: String in WORN:
		out[kind] = ["res://scenes/people/wear_%s.tscn" % kind, WORN[kind][1], WORN[kind][2], WORN[kind][3], 4.0]
	return out


## Every piece of clothing by itself, lying in no one's shape but its own: for icons, and to lie about in the world.
static func wear_scenes(b: SceneTree, whole: Node3D, first_arm: Node3D) -> void:
	for kind: String in WORN:
		var n := node(kind.to_pascal_case())
		for part: String in WORN[kind][0]:
			var from := (first_arm.get_node("Bones") if part.begins_with("arm/") else whole.get_node("A")).get_node(part.trim_prefix("arm/")) as MeshInstance3D
			var m := MeshInstance3D.new()
			m.name = part.trim_prefix("arm/")
			m.mesh = from.mesh
			var paint := from.material_override as ShaderMaterial
			if part.begins_with("arm/"):
				paint = b.paint[paint.resource_path.get_file().trim_suffix("_held.tres")]
			if not b.paint.has("shop_" + paint.resource_path.get_file()): # in the first player's colours
				var copy := paint.duplicate() as ShaderMaterial
				var title := paint.resource_path.get_file()
				copy.set_shader_parameter("cloth", Color(0.62, 0.56, 0.42) if title.contains("legs") else Color(0.36, 0.54, 0.72))
				copy.set_shader_parameter("leather", Color(0.70, 0.47, 0.28))
				b.paint["shop_" + title] = b.keep(copy, "res://materials/shop_" + title)
			m.material_override = b.paint["shop_" + paint.resource_path.get_file()]
			n.add_child(m)
		b.pack(n, "res://scenes/people/wear_%s.tscn" % kind)


## Takes the paint for things in your hands off, and puts the paint for the world on. A copy has no script and does nothing.
static func out_in_the_world(b: SceneTree, n: Node) -> void:
	n.set_script(null)
	if n is GeometryInstance3D:
		var m := n as GeometryInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		m.custom_aabb = AABB()
		m.lod_bias = 1.0
		var paint := m.material_override as ShaderMaterial
		if paint and paint.resource_path.ends_with("_held.tres"):
			var title := paint.resource_path.get_file().trim_suffix("_held.tres")
			if b.paint.has(title):
				m.material_override = b.paint[title]
			else:
				var file := paint.shader.resource_path.replace("people_held", "people").replace("held", "surface")
				var copy := paint.duplicate() as ShaderMaterial
				if ResourceLoader.exists(file):
					copy.shader = load(file)
				b.paint[title] = b.keep(copy, "res://materials/%s.tres" % title)
				m.material_override = b.paint[title]
	for c in n.get_children():
		out_in_the_world(b, c)


## The bones and skins out of a .glb, with the meshes saved by themselves so that every copy shares them.
static func skeleton(b: SceneTree, file: String, title: String, paint_for: Callable, loose := {}) -> Skeleton3D:
	var whole := (load(file) as PackedScene).instantiate()
	var from := whole.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var out := Skeleton3D.new()
	out.name = "Bones"
	for i in from.get_bone_count():
		out.add_bone(from.get_bone_name(i))
	for i in from.get_bone_count():
		var rest := from.get_bone_rest(i)
		if loose.has(from.get_bone_name(i)):
			rest = from.get_bone_global_rest(i) * Transform3D(loose[from.get_bone_name(i)] as Basis)
		else:
			out.set_bone_parent(i, from.get_bone_parent(i))
		out.set_bone_rest(i, rest)
		out.set_bone_pose(i, rest)
	var skin: Skin = null
	for m: MeshInstance3D in from.find_children("*", "MeshInstance3D", true, false):
		if skin == null:
			var at := "res://scenes/people/%s_bones.res" % title
			if ResourceLoader.exists(at) and _made.has(at):
				skin = load(at)
			else:
				skin = m.skin.duplicate()
				for i in skin.get_bind_count():
					if loose.has(String(skin.get_bind_name(i))):
						skin.set_bind_pose(i, Transform3D(loose[String(skin.get_bind_name(i))] as Basis).affine_inverse() * skin.get_bind_pose(i))
				b.keep(skin, at)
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
