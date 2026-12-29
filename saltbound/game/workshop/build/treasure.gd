extends RefCounted
## Builds the treasure, chests, maps, the spade, and the marks people steer by. Called by build_scenes.gd, which is "b" here.
## The shapes come from tools/prep_treasure.py and tools/make_trophies.py, and the pictures on them from tools/ink_treasure.py.

const Lie := preload("res://workshop/build/loose.gd")

## name: [picture, tint, gleam]. See shaders/treasure.gdshader
const METAL := {
	"compass": ["compass", Color(1.05, 0.92, 0.72), 0.55],
	"watch": ["watch", Color(1.0, 0.84, 0.56), 0.60],
	"bronze_shark": ["bronze_shark", Color(0.74, 0.62, 0.46), 0.55],
	"goblet": ["goblet", Color(1.0, 0.74, 0.30), 0.75],
	"dagger": ["dagger", Color(0.92, 0.90, 0.88), 0.45],
	"bell": ["bell", Color(1.10, 1.02, 0.90), 0.60],
	"chest": ["chest", Color(0.78, 0.66, 0.56), 0.12],
	"gold": ["scuffed", Color(1.0, 0.72, 0.22), 0.80],
	"silver": ["scuffed", Color(0.80, 0.82, 0.86), 0.75],
	"spade": ["spade", Color(1.0, 0.96, 0.92), 0.15],
}

## Everything about one treasure: its meshes [name, model, paint, where, turned], script, how heavy, how it sits in your hand
const ITEMS := {
	&"brass_compass": {"parts": [["Case", "compass", "compass"], ["Needle", "compass_needle", "compass"]], "density": 4.0, "both": false,
		"held": Vector3(0.15, -0.155, -0.40), "face": Vector3(38, -10, 0), "close": Vector3(0.0, -0.055, -0.27), "under": 0.055},
	&"pocket_watch": {"parts": [["Case", "watch", "watch"], ["Hour", "watch_hour", "iron"], ["Minute", "watch_minute", "iron"]], "lay": Vector3(-90, 0, 0), "density": 4.0, "both": false,
		"held": Vector3(0.15, -0.150, -0.38), "face": Vector3(66, -8, 0), "close": Vector3(0.0, -0.030, -0.22), "under": 0.045},
	&"bronze_shark": {"parts": [["Statue", "bronze_shark", "bronze_shark"]], "density": 4.4, "both": true,
		"held": Vector3(0.05, -0.235, -0.52), "face": Vector3(8, 62, 0), "close": Vector3(0.0, -0.045, -0.46), "under": 0.115},
	&"silver_goblets": {"parts": [["Left", "goblet", "goblet", Vector3(-0.068, 0, 0), Vector3.ZERO], ["Right", "goblet", "goblet", Vector3(0.068, 0, 0.012), Vector3(0, 132, 0)]], "density": 3.0, "both": true,
		"held": Vector3(0.0, -0.215, -0.47), "face": Vector3(10, 0, 0), "close": Vector3(0.0, -0.030, -0.40), "under": 0.075},
	&"old_dagger": {"script": "old_dagger", "parts": [["Blade", "dagger", "dagger"], ["Scabbard", "scabbard", "dagger", Vector3(0.062, 0, -0.095), Vector3.ZERO]], "density": 4.0, "both": false,
		"held": Vector3(0.19, -0.155, -0.50), "face": Vector3(52, 14, -10), "close": Vector3(0.0, -0.045, -0.40), "under": 0.0},
	&"marble_head": {"parts": [["Head", "marble_head", "marble_head"]], "density": 2.6, "both": true, "slows": 0.45,
		"held": Vector3(0.0, -0.335, -0.56), "face": Vector3(6, 0, 0), "close": Vector3(0.0, -0.02, -0.62), "under": 0.16},
	&"spider_shell": {"parts": [["Shell", "spider_shell", "spider_shell"]], "density": 1.7, "both": false,
		"held": Vector3(0.14, -0.185, -0.46), "face": Vector3(26, 58, 8), "close": Vector3(0.0, -0.035, -0.36), "under": 0.055},
	&"ship_bell": {"script": "ship_bell", "parts": [["Bell", "bell", "bell"]], "density": 5.4, "both": true, "slows": 0.6, "body": Vector3(0.29, 0.29, 0.29),
		"held": Vector3(0.0, -0.36, -0.58), "face": Vector3(4, 90, 0), "close": Vector3(0.0, -0.05, -0.66), "under": 0.10},
}


static func paint(b: SceneTree) -> void:
	for title: String in METAL:
		var m: Array = METAL[title]
		b.special(title, "treasure", {"picture": b.tex(m[0]), "tint": m[1], "gleam": m[2]})
	for title: String in ["marble_head", "spider_shell", "old_stump"]:
		b.special(title, "surface", {"picture": b.tex(title), "tint": Color(1.12, 1.10, 1.06) if title == "marble_head" else Color.WHITE, "shine": 0.25 if title != "old_stump" else 0.0})
	b.special("glint", "glint", {})
	b.special("map_glass", "clear", {"tint": Color(0.40, 0.66, 0.48), "cover": 0.34, "line": 1.0, "drops": 0.10})


static func make(b: SceneTree) -> void:
	for id: StringName in ITEMS:
		item(b, id)
	chest(b)


static func branch(home: Node3D, title: String, at := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = title
	n.position = at
	home.add_child(n)
	return n


## The box that everything in here fits in, measured from "root".
static func room_of(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var at := m.transform
		var up := m.get_parent()
		while up != root:
			at = (up as Node3D).transform * at
			up = up.get_parent()
		var one := at * m.mesh.get_aabb()
		box = one if first else box.merge(one)
		first = false
	return box


static func glint(b: SceneTree, size := 0.10) -> MeshInstance3D:
	var g := MeshInstance3D.new()
	g.name = "Glint"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	g.mesh = quad
	g.material_override = b.paint["glint"]
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.custom_aabb = AABB(Vector3.ONE * -1.5, Vector3.ONE * 3.0)
	g.scale = Vector3.ONE * size / 0.10
	return g


# ---------------------------------------------------------------- the eight treasures

static func item(b: SceneTree, id: StringName) -> void:
	var d: Dictionary = ITEMS[id]
	var c: RigidBody3D = Lie.thing(b, String(id).to_pascal_case(), d.get("script", "treasure_item"), Vector3.ONE, d.density)
	c.set("kind", StringName("treasure_" + id))
	c.set("what", id)
	c.set("swims", true)
	c.set("slows", d.get("slows", 0.08 if not d.both else 0.2))
	for key: String in ["both", "held", "face", "close", "under"]:
		c.set(key, d[key])
	var look := branch(c, "Look")
	for p: Array in d.parts:
		var m: MeshInstance3D = b.shown(p[1], p[2], p[0])
		if p.size() > 3:
			m.position = p[3]
			m.rotation_degrees = p[4]
		look.add_child(m)
	if id == &"ship_bell":
		var clapper := branch(look, "Clapper", Vector3(0, 0.288, 0))
		clapper.add_child(b.shown("bell_clapper", "iron", "Tongue"))
		var rope: MeshInstance3D = b.shown("bell_rope", "rope", "Rope")
		rope.hide()
		clapper.add_child(rope)
	look.rotation_degrees = d.get("lay", Vector3.ZERO)
	# its middle goes to the origin, and one box is solid enough for all of it
	var whole := branch(c, "Whole")
	c.remove_child(look)
	whole.add_child(look)
	var room := room_of(whole)
	whole.remove_child(look)
	c.remove_child(whole)
	whole.free()
	c.add_child(look)
	look.position = -room.get_center()
	var solid := room.size.max(Vector3.ONE * 0.035)
	c.set("size", d.get("body", solid))
	c.add_child(b.box_shape("Shape", solid, Vector3.ZERO))
	c.add_child(glint(b, 0.07 if solid.length() < 0.25 else 0.11))
	(c.get_node("Glint") as Node3D).position.y = solid.y * 0.32
	b.pack(c, "res://scenes/loose/treasure_%s.tscn" % id)


# ---------------------------------------------------------------- the chest

static func chest(b: SceneTree) -> void:
	const TALL := 0.385
	var c: RigidBody3D = Lie.thing(b, "Chest", "chest", Vector3(0.60, TALL, 0.33), 1.35)
	c.set("title", "chest")
	c.set("slows", 0.35)
	var box: MeshInstance3D = b.shown("chest_box", "chest", "Box")
	box.position.y = -TALL * 0.5
	c.add_child(box)
	var lid := branch(c, "Lid", Vector3(0, 0.2607 - TALL * 0.5, -0.1594))
	lid.add_child(b.shown("chest_lid", "chest", "Top"))
	var coins: MeshInstance3D = b.shown("coin_heap", "gold", "Coins")
	coins.position.y = 0.175 - TALL * 0.5
	c.add_child(coins)
	branch(c, "Bed", Vector3(0, 0.27 - TALL * 0.5, 0))
	c.add_child(b.box_shape("Shape", Vector3(0.60, TALL, 0.33), Vector3.ZERO))
	b.pack(c, "res://scenes/loose/chest.tscn")
