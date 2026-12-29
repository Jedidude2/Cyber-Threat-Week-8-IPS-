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
	b.special("loose_sand", "surface", {"picture": b.tex("sand"), "tint": Color(1.10, 1.06, 0.98), "shine": 0.0})
	b.special("loose_sand_held", "held", {"picture": b.tex("sand"), "tint": Color(1.10, 1.06, 0.98), "shine": 0.0})
	b.special("spade_held", "held", {"picture": b.tex("spade"), "tint": Color(1.0, 0.96, 0.92), "shine": 0.15})
	b.special("hole", "hole", {"sand": b.tex("sand"), "wood": b.tex("wood")})
	b.special("map_paper", "map_paper", {"picture": b.tex("map_paper"), "size": Vector2(0.42, 0.315)})
	b.special("map_glass", "clear", {"tint": Color(0.40, 0.66, 0.48), "cover": 0.34, "line": 1.0, "drops": 0.10})


static func make(b: SceneTree) -> void:
	for id: StringName in ITEMS:
		item(b, id)
	chest(b)
	lands(b)
	hole(b)
	finds(b)
	bottles(b)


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
	c.set("swims", id != &"ship_bell") # that one takes a lift bag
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
	if id == &"ship_bell":
		c.add_child(load("res://workshop/build/dive.gd").lift(b, 0.7, 1, Vector3(0, solid.y * 0.5, 0)))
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


# ---------------------------------------------------------------- the land, for the maps and for digging

const HOME := Vector2(-27.0, -50.0)
const BAR := Vector2(-130.0, 70.0)
const ROCKS := Vector2(30.0, -205.0)

## What you steer by at home, on the sand of the north shore: [what, where, turned, size]
const HOME_MARKS := {
	&"stump": Vector2(13.2, -13.5),
	&"split_rock": Vector2(16.0, -5.0),
	&"palm_lean": Vector2(16.9, -14.6),
}
const DRIFT_OF_SAND := Vector3(-17.8, 8.7, 2.75) ## x, z and how wide, on the flat top of the lowest of the Gull rocks

static var home_land: LandMap = null


static func lands(b: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute("res://scenes/treasure")
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://workshop/island_plants.json"))
	var home := survey(&"home", HOME, [[b.model("island"), Transform3D.IDENTITY, "soil"]], Rect2(-36, -30, 72, 64))
	for title: String in plan:
		for p: Array in plan[title]:
			var at := Vector2(p[0], p[2])
			if p[1] < -0.7 or not home.inside(at):
				continue
			if title in ["palm_a", "palm_b", "palm_c"]:
				home.trees.append(at)
			elif title.begins_with("boulder") or title in ["driftwood", "crate_wood"]:
				home.rocks.append(at)
			elif title == "container":
				home.marks.append({"look": &"container", "at": at, "tall": 2.6, "wide": 4.2})
	for look: StringName in HOME_MARKS:
		home.marks.append({"look": look, "at": HOME_MARKS[look], "tall": {&"stump": 0.9, &"split_rock": 1.4, &"palm_lean": 5.5}[look], "wide": 2.2})
	finish(b, home, "stump", "split_rock", 7)
	home_land = home
	if ResourceLoader.exists("res://scenes/places/sandbar.tscn"):
		var bar := survey(&"sandbar", BAR, [[b.model("sandbar"), Transform3D.IDENTITY, "sand"]], Rect2(-34, -34, 68, 72))
		var scene: Node3D = (load("res://scenes/places/sandbar.tscn") as PackedScene).instantiate()
		for n: Node3D in scene.get_node(^"Things").get_children():
			var at := Vector2(n.position.x, n.position.z)
			match String(n.name):
				"LeaningPalm": bar.marks.append({"look": &"palm_lean", "at": at, "tall": 5.5, "wide": 2.4})
				"Umbrella": bar.marks.append({"look": &"umbrella", "at": at, "tall": 1.9, "wide": 1.8})
				"Dinghy": bar.marks.append({"look": &"dinghy", "at": at, "tall": 1.0, "wide": 2.8})
				_: bar.rocks.append(at)
		scene.free()
		finish(b, bar, "palm_lean", "umbrella", 7)
	if ResourceLoader.exists("res://scenes/places/gull_rocks.tscn"):
		var rocks := survey(&"rocks", ROCKS, [[b.model("gull_rocks"), Transform3D.IDENTITY, "rock"]], Rect2(-34, -27, 66, 52))
		var pile := Vector2(-15.6, 5.5)
		var scene: Node3D = (load("res://scenes/places/gull_rocks.tscn") as PackedScene).instantiate()
		var things := scene.get_node_or_null(^"Things")
		var found := false
		for n: Node in things.get_children() if things else []:
			if n.name.begins_with("Pile") and not found: # the stones that somebody has put on top of each other
				found = true
				pile = Vector2((n as Node3D).position.x, (n as Node3D).position.z)
			if n.name.begins_with("Grit"):
				survey_more(rocks, b.model("grit_patch"), (n as Node3D).transform, "sand")
		scene.free()
		var sand := pocket(b, rocks)
		survey_more(rocks, sand, Transform3D.IDENTITY, "sand")
		rocks.marks.append({"look": &"spire", "at": Vector2(-5.5, -5.5), "tall": 0.0, "wide": 5.0, "far": true})
		rocks.marks.append({"look": &"arch", "at": Vector2(4.7, -4.8), "tall": 0.0, "wide": 3.0, "far": true})
		rocks.marks.append({"look": &"cairn", "at": pile, "tall": 1.1, "wide": 1.4})
		finish(b, rocks, "spire", "cairn", 3)
		gull_top(b, rocks, sand)

## Lays a grid over some meshes and writes down the highest point of them at each spot, and whether it is sand.
static func survey(place: StringName, middle: Vector2, from: Array, box: Rect2) -> LandMap:
	var l := LandMap.new()
	l.place = place
	l.middle = middle
	l.corner = box.position
	l.across = int(box.size.x / l.step) + 1
	l.along = int(box.size.y / l.step) + 1
	l.heights.resize(l.across * l.along)
	l.heights.fill(-11.0)
	l.sand.resize(l.across * l.along)
	l.down = -middle.normalized()
	for f: Array in from:
		survey_more(l, f[0], f[1], f[2])
	return l


static func survey_more(l: LandMap, mesh: Mesh, at: Transform3D, what: String) -> void:
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v := at * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		for t in index.size() / 3:
			var i := index[t * 3]
			var j := index[t * 3 + 1]
			var k := index[t * 3 + 2]
			var p := (Vector2(v[i].x, v[i].z) - l.corner) / l.step
			var q := (Vector2(v[j].x, v[j].z) - l.corner) / l.step
			var r := (Vector2(v[k].x, v[k].z) - l.corner) / l.step
			var whole := (q - p).cross(r - p)
			if absf(whole) < 0.00001:
				continue
			for x in range(maxi(ceili(minf(p.x, minf(q.x, r.x))), 0), mini(floori(maxf(p.x, maxf(q.x, r.x))), l.across - 1) + 1):
				for z in range(maxi(ceili(minf(p.y, minf(q.y, r.y))), 0), mini(floori(maxf(p.y, maxf(q.y, r.y))), l.along - 1) + 1):
					var g := Vector2(x, z)
					var w1 := (g - p).cross(r - p) / whole
					var w2 := (q - p).cross(g - p) / whole
					if w1 < -0.001 or w2 < -0.001 or w1 + w2 > 1.001:
						continue
					var high := v[i].y + (v[j].y - v[i].y) * w1 + (v[k].y - v[i].y) * w2
					var n := z * l.across + x
					if high < l.heights[n]:
						continue
					l.heights[n] = high
					var is_sand := what == "sand"
					if what == "soil":
						is_sand = c.is_empty() or c[i].r + (c[j].r - c[i].r) * w1 + (c[k].r - c[i].r) * w2 < 0.42
					l.sand[n] = 1 if is_sand else 0


## Draws the lines that a map needs, picks the spot for the treasure of this place, and saves it.
static func finish(b: SceneTree, l: LandMap, a: String, z: String, paces: int) -> void:
	l.shore = lines_at(l, 0.02, 3.0)
	l.rises = []
	for high: float in [0.8, 1.6, 2.6, 3.8, 5.2, 8.0, 12.0, 16.0]:
		l.rises.append_array(lines_at(l, high, 4.0))
	l.shoals = []
	for low: float in [-0.5, -1.2]:
		l.shoals.append_array(lines_at(l, low, 6.0))
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(String(l.place))
	var strokes := PackedVector2Array()
	for x in range(2, l.across - 2, 3):
		for y in range(2, l.along - 2, 3):
			var p := l.corner + (Vector2(x, y) + Vector2(dice.randf_range(-1.2, 1.2), dice.randf_range(-1.2, 1.2))) * l.step
			var h := l.height(p)
			var fall := Vector2(l.height(p - Vector2(0.6, 0)) - l.height(p + Vector2(0.6, 0)), l.height(p - Vector2(0, 0.6)) - l.height(p + Vector2(0, 0.6))) / 1.2
			if h > 0.25 and fall.length() > 0.20:
				strokes.append(p)
				strokes.append(p + fall.normalized() * clampf(fall.length() * 1.5, 0.5, 1.6))
	l.strokes = strokes
	var tops := {}
	var right := Vector2(l.down.y, -l.down.x)
	for i in l.heights.size():
		var p := l.corner + Vector2(i % l.across, i / l.across) * l.step
		var u := roundi(p.dot(right) / 0.6)
		tops[u] = maxf(tops.get(u, -11.0), l.heights[i])
	var line := PackedVector2Array()
	var keys := tops.keys()
	keys.sort()
	for u: int in keys:
		line.append(Vector2(u * 0.6, tops[u]))
	l.skyline = line
	var all := l.choices()
	var least := INF
	for d in all:
		var far: float = (l.marks[d.a].at as Vector2).distance_to(l.marks[d.b].at)
		var off := absf(d.paces - paces) + (0.0 if String(l.marks[d.a].look) == a else 8.0) + (0.0 if String(l.marks[d.b].look) == z else 8.0) + absf(far - 11.0) * 0.05
		if off < least:
			least = off
			l.first = d
	if l.first.is_empty():
		push_error("no spot for the treasure of " + l.place)
	b.keep(l, "res://scenes/treasure/land_%s.res" % l.place)
	if not l.first.is_empty():
		var way := "%s to %s, %d paces" % [l.marks[l.first.a].look, l.marks[l.first.b].look, l.first.paces]
		print("map of ", l.place, ": ", way, ", at ", l.spot_of(l.first), " height ", snappedf(l.height(l.spot_of(l.first)), 0.01), ". ", all.size(), " other spots, ", l.shore.size(), " shores")


## Lines along which the land is this high, joined up and smoothed. Short ones are left out.
static func lines_at(l: LandMap, high: float, least: float) -> Array[PackedVector2Array]:
	var next := {} # from one crossing to the next. A crossing is named by the edge of the grid it is on
	var spot := {}
	var W := l.across
	for z in l.along - 1:
		for x in W - 1:
			var i := z * W + x
			var h := [l.heights[i], l.heights[i + 1], l.heights[i + W + 1], l.heights[i + W]] # round the square
			var corners := [Vector2(x, z), Vector2(x + 1, z), Vector2(x + 1, z + 1), Vector2(x, z + 1)]
			var names := [i * 2, (i + 1) * 2 + 1, (i + W) * 2, i * 2 + 1]
			var ins: Array[int] = []
			var outs: Array[int] = []
			for e in 4:
				var p: float = h[e]
				var q: float = h[(e + 1) % 4]
				if (p > high) == (q > high):
					continue
				var k := (high - p) / (q - p)
				spot[names[e]] = l.corner + (corners[e] as Vector2).lerp(corners[(e + 1) % 4], k) * l.step
				if p > high:
					ins.append(names[e])
				else:
					outs.append(names[e])
			for e in ins.size():
				next[ins[e]] = outs[e]
	var out: Array[PackedVector2Array] = []
	while not next.is_empty():
		var start: int = next.keys()[0]
		var ends := next.values()
		for k: int in next: # an open line has to be started at its open end
			if not ends.has(k):
				start = k
				break
		var line := PackedVector2Array([spot[start]])
		var at := start
		while next.has(at):
			var to: int = next[at]
			next.erase(at)
			line.append(spot[to])
			at = to
		var long := 0.0
		for i in line.size() - 1:
			long += line[i].distance_to(line[i + 1])
		if long < least:
			continue
		var shut := line[0].distance_to(line[-1]) < 0.01
		for round_ in 2:
			var soft := line.duplicate()
			for i in line.size():
				var before := line[i - 1] if i > 0 else (line[-2] if shut else line[i])
				var after := line[i + 1] if i < line.size() - 1 else (line[1] if shut else line[i])
				soft[i] = (before + line[i] * 2.0 + after) * 0.25
			line = soft
		out.append(line)
	return out


# ---------------------------------------------------------------- what is on the land

## The marks that maps of home are drawn from. They are not in "Trees", so nobody can fell them.
static func on_island(b: SceneTree, island: Node3D) -> void:
	var home := branch(island, "Landmarks")
	var stump := StaticBody3D.new()
	stump.name = "Stump"
	var at: Vector2 = HOME_MARKS[&"stump"]
	stump.position = Vector3(at.x, home_land.height(at) + 0.06, at.y)
	stump.rotation_degrees.y = 40.0
	var wood: MeshInstance3D = b.shown("old_stump", "old_stump", "Picture")
	wood.scale = Vector3(1.0, 1.7, 1.0)
	stump.add_child(wood)
	var can := CollisionShape3D.new()
	can.name = "Shape"
	can.shape = CylinderShape3D.new()
	(can.shape as CylinderShape3D).radius = 0.36
	(can.shape as CylinderShape3D).height = 0.80
	stump.add_child(can)
	home.add_child(stump)
	var rock := StaticBody3D.new()
	rock.name = "SplitRock"
	at = HOME_MARKS[&"split_rock"]
	rock.position = Vector3(at.x, home_land.height(at) - 0.10, at.y)
	rock.rotation_degrees.y = 25.0
	rock.add_child(b.shown("split_rock", "boulder_d", "Picture"))
	var skin := CollisionShape3D.new()
	skin.name = "Shape"
	skin.shape = b.keep((b.model("split_rock") as Mesh).create_trimesh_shape(), "res://scenes/treasure/split_rock_shape.res")
	rock.add_child(skin)
	home.add_child(rock)
	var palm: Node3D = (load("res://workshop/build/nature.gd") as GDScript).call(&"lean_palm", b)
	at = HOME_MARKS[&"palm_lean"]
	palm.position = Vector3(at.x, home_land.height(at), at.y)
	palm.rotation.y = 0.62 # it leans out over the water
	home.add_child(palm)


## Sand that the wind has carried up onto the flat top of one of the Gull rocks. It follows the rock under it.
static func pocket(b: SceneTree, l: LandMap) -> Mesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 9
	var sides := 30
	var wide := DRIFT_OF_SAND.z
	var points: Array[Vector3] = []
	for r in rings + 1:
		for i in sides:
			var a := TAU * i / sides
			var edge := wide * (1.0 + 0.10 * sin(a * 3.0 + 1.0) + 0.07 * sin(a * 5.0))
			var p := Vector2(DRIFT_OF_SAND.x + cos(a) * edge * r / rings, DRIFT_OF_SAND.y + sin(a) * edge * r / rings * 0.92)
			var k := float(r) / rings
			var bed := 0.0
			for q: Vector2 in [Vector2.ZERO, Vector2(0.45, 0), Vector2(-0.45, 0), Vector2(0, 0.45), Vector2(0, -0.45)]:
				bed = maxf(bed, l.height(p + q))
			points.append(Vector3(p.x, clampf(bed, 6.05, 6.50) + 0.26 * (1.0 - k * k) + 0.03 * sin(p.x * 2.1) * sin(p.y * 1.7) - (0.62 if r == rings else 0.0), p.y))
	for r in rings:
		for i in sides:
			var a := r * sides + i
			var c := r * sides + (i + 1) % sides
			for n: int in [a, a + sides, c + sides, a, c + sides, c]:
				s.set_color(Color(0.0, 0.5, 1.0))
				s.set_uv(Vector2(points[n].x, points[n].z))
				s.set_smooth_group(0)
				s.add_vertex(points[n])
	s.index()
	s.generate_normals()
	return b.keep(s.commit(), "res://scenes/places/parts/rock_sand.res")


static func gull_top(b: SceneTree, _l: LandMap, sand: Mesh) -> void:
	var top := Node3D.new()
	top.name = "GullTop"
	top.position = Vector3(ROCKS.x, 0.0, ROCKS.y)
	var body := StaticBody3D.new()
	body.name = "Sand"
	body.add_to_group(&"sand", true)
	var m := MeshInstance3D.new()
	m.name = "Picture"
	m.mesh = sand
	m.material_override = b.paint["ground"] # like the grit that lies next to it
	body.add_child(m)
	var c := CollisionShape3D.new()
	c.name = "Shape"
	c.shape = b.keep(sand.create_trimesh_shape(), "res://scenes/places/parts/rock_sand_shape.res")
	body.add_child(c)
	top.add_child(body)
	b.pack(top, "res://scenes/places/gull_top.tscn")


# ---------------------------------------------------------------- holes, small finds, bottles

static func hole(b: SceneTree) -> void:
	var n := Node3D.new()
	n.name = "Hole"
	n.set_script(load("res://scripts/hole.gd"))
	var sheet := MeshInstance3D.new()
	sheet.name = "Sheet"
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 24:
		for a: Vector2 in [Vector2.ZERO, Vector2.from_angle(TAU * i / 24.0), Vector2.from_angle(TAU * (i + 1) / 24.0)]:
			s.set_normal(Vector3.UP)
			s.add_vertex(Vector3(a.x, 0.0, a.y) * 0.46)
	sheet.mesh = b.keep(s.commit(), "res://scenes/bits/hole_sheet.res")
	sheet.material_override = b.paint["hole"]
	sheet.position.y = 0.035
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(sheet)
	n.add_child(b.shown("sand_lip", "bright_sand" if b.paint.has("bright_sand") else "ground", "Lip"))
	var heap: MeshInstance3D = b.shown("sand_heap", "bright_sand" if b.paint.has("bright_sand") else "ground", "Heap")
	heap.position = Vector3(0.86, -0.01, -0.12)
	n.add_child(heap)
	b.pack(n, "res://scenes/treasure/hole.tscn")
	var grain := BoxMesh.new()
	grain.size = Vector3(1.0, 0.7, 0.8)
	grain.material = b.paint["loose_sand"]
	b.keep(grain, "res://scenes/bits/sand.res")


const FINDS := {
	&"old_coin": [["coin", "gold", Vector3(0, 0.004, 0), Vector3(16, 0, 9)]],
	&"shark_tooth": [["shark_tooth", "scuffed", Vector3(0, 0.004, 0), Vector3(12, 30, 0)]],
	&"medal": [["medal", "gold", Vector3(0, 0.004, 0), Vector3(14, 0, 6)], ["medal_ribbon", "fabric", Vector3(0, 0.004, 0), Vector3(14, 0, 6)]],
	&"gold_ring": [["gold_ring", "gold", Vector3(0, 0.004, 0), Vector3(20, 0, 0)], ["ring_stone", "scuffed", Vector3(0, 0.004, 0), Vector3(20, 0, 0)]],
}


static func finds(b: SceneTree) -> void:
	for kind: StringName in FINDS:
		var a := Area3D.new()
		a.name = String(kind).to_pascal_case()
		a.collision_layer = 8
		a.collision_mask = 0
		a.monitoring = false
		a.set_script(load("res://scripts/small_find.gd"))
		a.set("kind", kind)
		var look := branch(a, "Look")
		for p: Array in FINDS[kind]:
			var m: MeshInstance3D = b.shown(p[0], p[1])
			m.position = p[2]
			m.rotation_degrees = p[3]
			m.scale = Vector3.ONE * (1.7 if kind == &"old_coin" else 1.35) # a little too big, or nobody would ever see one
			look.add_child(m)
		var g := glint(b, 0.08)
		g.position.y = 0.05
		a.add_child(g)
		var c := CollisionShape3D.new()
		c.name = "Shape"
		c.shape = SphereShape3D.new()
		(c.shape as SphereShape3D).radius = 0.20
		c.position.y = 0.06
		a.add_child(c)
		b.pack(a, "res://scenes/treasure/find_%s.tscn" % kind)


static func bottles(b: SceneTree) -> void:
	var a := Area3D.new()
	a.name = "MapBottle"
	a.collision_layer = 8
	a.collision_mask = 0
	a.monitoring = false
	a.set_script(load("res://scripts/adrift_bottle.gd"))
	a.set("kind", &"map_bottle")
	a.set("title", "bottle. There is something in it")
	a.set("wide", 0.30)
	a.set("sits_at", 0.02)
	a.set("tip", 0.6)
	var look := bottle(b)
	look.rotation_degrees = Vector3(0, 0, 74) # it lies in the water with its neck a little up
	look.position = Vector3(0.13, -0.02, 0)
	look.scale = Vector3.ONE * 1.35
	a.add_child(look)
	var g := glint(b, 0.16)
	g.position = Vector3(-0.10, 0.10, 0)
	a.add_child(g)
	var c := CollisionShape3D.new()
	c.name = "Shape"
	c.shape = SphereShape3D.new()
	(c.shape as SphereShape3D).radius = 0.40
	a.add_child(c)
	b.pack(a, "res://scenes/adrift/map_bottle.tscn")

	var held: RigidBody3D = Lie.thing(b, "MapBottle", "map_bottle", Vector3(0.09, 0.09, 0.30), 0.5)
	held.set("title", "bottle")
	held.set("slows", 0.0)
	var one := bottle(b)
	one.position = Vector3(0, -0.15, 0)
	held.add_child(one)
	held.add_child(b.box_shape("Shape", Vector3(0.09, 0.32, 0.09), Vector3.ZERO))
	b.pack(held, "res://scenes/loose/map_bottle.tscn")


## Stands on its base at the origin.
static func bottle(b: SceneTree) -> Node3D:
	var look := Node3D.new()
	look.name = "Look"
	var roll: MeshInstance3D = b.shown("map_roll", "fabric", "Roll")
	look.add_child(roll)
	look.add_child(b.shown("cork", "scuffed", "Cork"))
	var glass: MeshInstance3D = b.shown("map_bottle", "map_glass", "Glass")
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	look.add_child(glass)
	return look


# ---------------------------------------------------------------- in the hands, and on the screen

static func in_hands(b: SceneTree, hands: Node3D) -> void:
	var People: GDScript = load("res://workshop/build/people.gd")
	var spade := branch(hands.get_node(^"Right"), "SpadeInHand")
	var wood: MeshInstance3D = People.call(&"held", b, "spade", "spade", "Spade")
	wood.position.z = -0.47
	spade.add_child(wood)
	var load_: MeshInstance3D = People.call(&"held", b, "sand_heap", "loose_sand", "Load")
	var shape := (load_.mesh as Mesh).surface_get_arrays(0)
	shape[Mesh.ARRAY_COLOR] = null # its colours tell the ground's own shader where the sand is wet
	var plain := ArrayMesh.new()
	plain.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shape)
	load_.mesh = b.keep(plain, "res://scenes/treasure/spade_load.res")
	load_.position = Vector3(0, 0.012, -0.47 - 0.375)
	load_.scale = Vector3(0.21, 0.30, 0.27)
	load_.hide()
	spade.add_child(load_)
	hands.add_child(People.call(&"node", "Spade", "spade_tool"))
	var map: Node3D = People.call(&"node", "Map", "map_tool")
	branch(hands.get_node(^"Right"), "MapInHand") # the paper follows your eyes, not your hand
	var paper := MeshInstance3D.new()
	paper.name = "Paper"
	var sheet := PlaneMesh.new()
	sheet.orientation = PlaneMesh.FACE_Z
	sheet.size = Vector2(0.42, 0.315)
	sheet.subdivide_width = 47
	sheet.subdivide_depth = 9
	paper.mesh = sheet
	paper.material_override = b.paint["map_paper"]
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paper.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	map.add_child(paper)
	var view := SubViewport.new()
	view.name = "View"
	view.size = Vector2i(1024, 768)
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	map.add_child(view)
	var drawing := Control.new()
	drawing.name = "Sheet"
	drawing.set_script(load("res://scripts/map_sheet.gd"))
	view.add_child(drawing)
	hands.add_child(map)


static func on_screen(_b: SceneTree, hud: Control) -> void:
	var Screen: GDScript = load("res://workshop/build/screen.gd")
	var card := Control.new()
	card.name = "FindCard"
	card.set_script(load("res://scripts/find_card.gd"))
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.set("hud", hud)
	var box := PanelContainer.new()
	box.name = "Box"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.08, 0.16, 0.18, 0.86)
	back.border_color = Color(0.04, 0.05, 0.07)
	back.set_border_width_all(4)
	back.skew = Vector2(0.05, 0.0)
	back.content_margin_left = 44
	back.content_margin_right = 44
	back.content_margin_top = 10
	back.content_margin_bottom = 16
	box.add_theme_stylebox_override("panel", back)
	var lines := VBoxContainer.new()
	lines.name = "Lines"
	lines.add_theme_constant_override("separation", 0)
	var title: Label = Screen.call(&"words", "Name", "", 62)
	title.add_theme_font_override("font", load("res://assets/fonts/marker.woff2"))
	title.add_theme_color_override("font_color", Color(0.98, 0.72, 0.26))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.add_child(title)
	var line: Label = Screen.call(&"words", "Line", "", 30)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.add_child(line)
	var dots := HBoxContainer.new()
	dots.name = "Dots"
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.add_theme_constant_override("separation", 12)
	for i in 8:
		var dot := Panel.new()
		dot.name = "Dot%d" % (i + 1)
		dot.custom_minimum_size = Vector2(16, 16)
		var round_ := StyleBoxFlat.new()
		round_.bg_color = Color.WHITE
		round_.set_corner_radius_all(8)
		dot.add_theme_stylebox_override("panel", round_)
		dots.add_child(dot)
	lines.add_child(dots)
	box.add_child(lines)
	card.add_child(box)
	card.visible = false
	hud.add_child(card)


static func icons() -> Dictionary:
	var out := {
		"spade": [[["spade", "spade"]], 90.0, 62.0, -46.0, 4.0, Vector3(1.7, 1.7, 1.0)],
		"map": [[["map_roll", "fabric"]], 20.0, 8.0, -52.0, 4.0, Vector3(2.0, 1.0, 2.0)],
		"old_coin": [[["coins_few", "gold"]], 20.0, 42.0, 0.0, 4.0, Vector3.ONE * 10.0], # as small as they are the eye would be inside them
		"shark_tooth": [[["shark_tooth", "scuffed"]], 0.0, 80.0, 24.0, 4.0, Vector3.ONE * 10.0],
		"medal": [[["medal", "gold"], ["medal_ribbon", "fabric"]], 0.0, 80.0, 0.0, 4.0],
		"gold_ring": [[["gold_ring", "gold"], ["ring_stone", "scuffed"]], 24.0, 42.0, 0.0, 4.0, Vector3.ONE * 10.0],
	}
	var turned := {
		&"brass_compass": [20.0, 34.0, 0.0], &"pocket_watch": [18.0, 6.0, 0.0], &"bronze_shark": [70.0, 8.0, 0.0], &"silver_goblets": [0.0, 12.0, 0.0],
		&"old_dagger": [90.0, 70.0, -40.0], &"marble_head": [18.0, 4.0, 0.0], &"spider_shell": [60.0, 40.0, 0.0], &"ship_bell": [70.0, 6.0, 0.0],
	}
	for id: StringName in turned:
		var looks: Array = []
		for p: Array in ITEMS[id].parts:
			looks.append(p.slice(1)) # without its name
		out["treasure_" + id] = [looks, turned[id][0], turned[id][1], turned[id][2], 4.0]
	return out


static func place(_b: SceneTree, world: Node3D) -> void:
	var hunt := Node3D.new()
	hunt.name = "TreasureHunt"
	hunt.set_script(load("res://scripts/treasure_hunt.gd"))
	var all: Array[LandMap] = []
	for title: String in ["home", "sandbar", "rocks"]:
		if ResourceLoader.exists("res://scenes/treasure/land_%s.res" % title):
			all.append(load("res://scenes/treasure/land_%s.res" % title))
	hunt.set("lands", all)
	world.add_child(hunt)
	if ResourceLoader.exists("res://scenes/places/gull_top.tscn"):
		world.add_child((load("res://scenes/places/gull_top.tscn") as PackedScene).instantiate())
