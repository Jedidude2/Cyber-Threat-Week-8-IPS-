extends RefCounted
## Builds the five new places at sea, the bell buoys that lead to the town, two more wrecks and what the jobs out there need,
## from what tools/make_sites.py made. Called by build_scenes.gd, which is "b" here.

const FROM := "res://workshop/models/sites.bin"
const HOME := "res://scenes/sites/"
const Lie := preload("res://workshop/build/loose.gd")
const Sail := preload("res://workshop/build/sail.gd")
const Nature := preload("res://workshop/build/nature.gd")
const Pieces := preload("res://workshop/build/pieces.gd")
const Wreck := preload("res://workshop/build/wreck.gd")

## How far off each part of a place can be seen, in metres. The rest is the shape you know it by from afar, and always there.
const SEEN := {"near": 130.0, "house": 55.0, "cabin": 60.0, "shed": 45.0, "inside": 55.0, "glass": 120.0, "ground": 190.0, "wheel": 60.0, "handle": 60.0, "door": 90.0, "look": 90.0, "paper": 40.0, "bell": 220.0, "clapper": 90.0, "lamp": 300.0, "frame": 160.0}
const ROOMS: Array[String] = ["house", "cabin", "shed", "inside"]
const UNLIT: Array[String] = ["glass", "signs", "ground", "lens", "lamp"] ## these throw no shadow

## Which way each place is turned, in degrees, and what its Spots become.
const TURNED := {&"light": -33.0, &"plane": -57.0, &"pump": -15.0, &"arch": 26.0, &"vanishing": 5.0}
## The five bells, from open water to the berths of the town.
const BELLS: Array[Vector2] = [Vector2(84, -196), Vector2(128, -252), Vector2(186, -306), Vector2(212, -358), Vector2(246, -404)]
const SKIFF := Vector3(88, 0, -262)
const LOST_BOX := Vector3(-20, 0, -345)

## What there is to find: the spot, what the prompt calls it, what is in it, and what it looks like.
const LOOT := {
	"light": {"Tin": [&"find", "keeper's tin", {&"glass": 2, &"wires": 2}, "tin", 30], "Chest": [&"locker", "keeper's box", {&"cloth": 3, &"rope": 2, &"bandage": 2}, "kit_box"]},
	"plane": {"Locker": [&"locker", "box of supplies", {&"wires": 3, &"metal": 1, &"bandage": 2}, "kit_box"]},
	"pump": {"Locker": [&"locker", "tool box", {&"scrap": 4, &"rubber": 2, &"wires": 1}, "kit_box"]},
	"arch": {"Chest": [&"locker", "smugglers' box", {&"rope": 3, &"glass": 3, &"cloth": 2}, "kit_box"]},
	"sandbar": {"Chest": [&"locker", "captain's chest", {&"cloth": 2, &"rope": 2, &"gold_ring": 1}, "sea_chest", 45]},
	"skiff": {"Locker": [&"locker", "box from the launch", {&"rope": 2, &"scrap": 3, &"plastic": 2}, "kit_box"]},
	"container": {"Locker": [&"locker", "box that fell out", {&"timber": 2, &"cloth": 3, &"plastic": 2}, "kit_box"]},
}
const KEEPER: PackedStringArray = [
	"The keeper's book: \"Water is over the third step now. I have moved the bread upstairs.\"",
	"The keeper's book: \"The mast went over in the night. Nobody will hear me on the set until it stands up straight.\"",
	"The keeper's book: \"I wound the lamp for a boat with no lights. I never found out who it was. They rang their bell all the way to the town.\"",
	"The keeper's book: \"I keep my tin up under the ridge at home, in the last of the air. The sea can have the rest.\"",
]

static var head: Dictionary
static var data: PackedByteArray
static var start := 0
static var made: Dictionary = {} # "light/out_wall" -> its mesh


static func paint(b: SceneTree) -> void:
	var common := {"strokes": b.tex("sea.png"), "growth": b.tex("wreck_growth")}
	var iron := {"steel": b.tex("wreck_steel"), "runs": 0.55}
	var stone := {"steel": b.tex("site_stone"), "shine": 0.0, "under_dark": Color(0.30, 0.28, 0.25), "under_mid": Color(0.50, 0.47, 0.41), "under_light": Color(0.69, 0.66, 0.58), "runs": 0.30}
	var alloy := {"steel": b.tex("wreck_steel"), "shine": 0.25, "under_dark": Color(0.30, 0.34, 0.35), "under_mid": Color(0.52, 0.57, 0.57), "under_light": Color(0.74, 0.78, 0.76), "runs": 0.15}
	for one: Array in [["steel", iron], ["wall", stone], ["alloy", alloy]]:
		b.special("site_" + one[0], "site", common.merged(one[1]))
		b.special("site_%s_in" % one[0], "site_inside", common.merged(one[1]))
	for one: Array in [["wood", "wood_grey"], ["cloth", "fabric"]]:
		b.special("site_" + one[0], "wreck_thing", common.merged({"picture": b.tex(one[1])}))
		b.special("site_%s_in" % one[0], "wreck_thing_inside", common.merged({"picture": b.tex(one[1])}))
	b.special("site_grate", "site_grate", common)
	b.special("site_signs", "wreck_name", common.merged({"letters": b.tex("site_signs")}))
	b.special("site_glass", "wreck_glass", common.merged({"steel": b.tex("wreck_steel")}))
	b.special("site_rock", "rock", {"picture": b.tex("sea_rock"), "strokes": b.tex("sea.png"), "tint": Color(1.25, 1.30, 1.36)})
	b.special("site_red_rock", "rock", {"picture": b.tex("sea_rock"), "strokes": b.tex("sea.png"), "tint": Color(1.75, 1.15, 0.80)})
	var sand: ShaderMaterial = (b.paint["ground"] as ShaderMaterial).duplicate()
	sand.set_shader_parameter("soil_amount", 0.0)
	b.paint["site_beach"] = b.keep(sand, "res://materials/site_beach.tres")
	b.special("site_lens", "site_lamp", {"lamp_colour": Color(1.0, 0.90, 0.66), "rings": 9.7})
	b.special("site_lens_glow", "site_glow", {"lamp_colour": Color(1.0, 0.84, 0.52), "size": 2.4, "grows": 0.035})
	b.special("site_beam", "site_beam", {})
	b.special("site_lamp_off", "site_lamp", {"lamp_colour": Color(1.0, 0.74, 0.36)})
	b.special("site_lamp_on", "site_lamp", {"lamp_colour": Color(1.0, 0.74, 0.36), "lit": 1.0})
	b.special("site_red_lamp", "site_lamp", {"lamp_colour": Color(1.0, 0.22, 0.13)})
	b.special("site_glow", "site_glow", {"lamp_colour": Color(1.0, 0.74, 0.36)})
	b.special("sketch_paper", "sketch_paper", {"strokes": b.tex("sea.png")})
	b.special("sketch_page", "sketch_page", {"strokes": b.tex("sea.png")})
	b.special("site_red_glow", "site_glow", {"lamp_colour": Color(1.0, 0.18, 0.10), "size": 0.7, "grows": 0.018})


static func more_paint(b: SceneTree) -> void:
	b.special("oil_film", "oil_film", {"strokes": b.tex("sea.png")})
	(b.paint["oil_film"] as ShaderMaterial).render_priority = 3 # after the water and before the foam
	b.keep(b.paint["oil_film"], "res://materials/oil_film.tres")
	b.special("site_window_light", "wreck_beam", {"strokes": b.tex("sea.png")})


static func make(b: SceneTree) -> void:
	more_paint(b)
	DirAccess.make_dir_recursive_absolute(HOME)
	DirAccess.make_dir_recursive_absolute("res://scenes/jobs")
	_read_all()
	var s := head
	for title: String in s:
		var n := 0
		for d: Dictionary in s[title].meshes:
			made["%s/%d" % [title, n]] = _keep(_mesh(d), "%s%s_%s_%s.res" % [HOME, title, d.where, d.paint])
			n += 1
	_light(b)
	_plane(b)
	_pump(b)
	_arch(b)
	_vanishing(b)
	_bell(b)
	var launch := _whole(b, "skiff")
	limit(launch, 90.0)
	b.pack(launch, HOME + "skiff.tscn")
	_container(b)
	_things(b)


static func place(b: SceneTree, world: Node3D) -> void:
	var all := Node3D.new()
	all.name = "Sites"
	all.set_script(load("res://scripts/sites.gd"))
	for id: StringName in TURNED:
		var n: Node3D = (load("%s%s.tscn" % [HOME, id]) as PackedScene).instantiate()
		var at: Vector2 = Places.ALL[id].at
		n.position = Vector3(at.x, 0.0, at.y)
		n.rotation_degrees.y = TURNED[id]
		all.add_child(n)
	for one: Array in [["skiff", SKIFF, 20.0], ["container", LOST_BOX, 0.0]]:
		var n: Node3D = (load("%s%s.tscn" % [HOME, one[0]]) as PackedScene).instantiate()
		n.position = one[1]
		n.rotation_degrees.y = one[2]
		all.add_child(n)
	for i in BELLS.size():
		var n: Node3D = (load(HOME + "bell_buoy.tscn") as PackedScene).instantiate()
		n.name = "Bell_%d" % (i + 1)
		n.position = Vector3(BELLS[i].x, 0.0, BELLS[i].y)
		n.set("number", i + 1)
		n.set("spin", 0.012 if i % 2 == 0 else -0.010)
		for side in 2:
			(n.get_node("Number%d" % (side + 1)) as MeshInstance3D).mesh = load("%snumber_%d.res" % [HOME, i + 1])
		all.add_child(n)
	world.add_child(all)
	var kept := Node.new()
	kept.name = "Sketches"
	kept.set_script(load("res://scripts/sketches.gd"))
	world.add_child(kept)


# ---------------------------------------------------------------- reading what the tool made

static func _read_all() -> void:
	data = FileAccess.get_file_as_bytes(FROM)
	assert(data.slice(0, 4).get_string_from_ascii() == "SITE")
	var length := data.decode_u32(4)
	head = JSON.parse_string(data.slice(8, 8 + length).get_string_from_utf8())
	start = (8 + length + 3) / 4 * 4
	made.clear()


static func _part(at: float, bytes: int) -> PackedByteArray:
	return data.slice(start + int(at), start + int(at) + bytes)


static func _mesh(d: Dictionary) -> ArrayMesh:
	var points := int(d.points)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _part(d.v, points * 12).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL] = _part(d.n, points * 12).to_vector3_array()
	arrays[Mesh.ARRAY_TEX_UV] = _part(d.uv, points * 8).to_vector2_array()
	var c := _part(d.colour, points * 4)
	var colours := PackedColorArray()
	colours.resize(points)
	for i in points:
		colours[i] = Color8(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3])
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_CUSTOM0] = _part(d.custom, points * 4)
	arrays[Mesh.ARRAY_INDEX] = _part(d.index, int(d.corners) * 4).to_int32_array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	if int(d.corners) < 1500:
		return mesh
	var made := ImporterMesh.from_mesh(mesh) # simpler shapes for far off, that the engine picks by itself
	made.generate_lods(60.0, 25.0, [])
	return made.get_mesh()


static func _keep(r: Resource, path: String) -> Resource:
	if ResourceSaver.save(r, path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("could not save " + path)
	r.take_over_path(path)
	return r


static func paint_for(where: String, title: String) -> String:
	match title:
		"rock": return "site_rock"
		"rock_red": return "site_red_rock"
		"sand": return "sea_bed"
		"beach": return "site_beach"
		"grate", "signs", "glass", "lens": return "site_" + title
		"lamp": return "site_lamp_off"
		"paper": return "sketch_paper"
	if where == "look":
		return "wood" if title == "wood" else "scuffed"
	return "site_%s%s" % [title, "_in" if where in ROOMS else ""]


## Adds every mesh of this thing to a node, and what you bump into as a body.
static func looks(b: SceneTree, home: Node3D, title: String, solid := true) -> void:
	var it: Dictionary = head[title]
	var n := 0
	for d: Dictionary in it.meshes:
		var m := MeshInstance3D.new()
		m.name = ("%s_%s" % [d.where, d.paint]).to_pascal_case()
		m.mesh = made["%s/%d" % [title, n]]
		m.material_override = b.paint[paint_for(d.where, d.paint)]
		m.visibility_range_end = SEEN.get(d.where, 0.0)
		if d.where in ROOMS or d.paint in UNLIT or d.where in UNLIT:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		home.add_child(m)
		n += 1
	if solid:
		for where: String in it.solids:
			home.add_child(body(title, where))


static func body(title: String, where: String) -> StaticBody3D:
	var out := StaticBody3D.new()
	out.name = where.to_pascal_case()
	out.collision_layer = 1 | 16 if where == "ground" else 1
	out.collision_mask = 0
	shapes(out, title, where)
	out.set_meta(&"site", StringName(title)) # what your steps sound like on it, see scripts/footing.gd
	return out


static func shapes(out: Node3D, title: String, where: String) -> void:
	var d: Dictionary = head[title].solids[where]
	var n := 0
	for one: Dictionary in d.boxes:
		n += 1
		var box := BoxShape3D.new()
		box.size = Vector3(one.size[0], one.size[1], one.size[2])
		var s := CollisionShape3D.new()
		s.name = "%sBox%d" % [where.to_pascal_case(), n]
		s.shape = box
		var t: Array = one.turn
		s.transform = Transform3D(Basis(Vector3(t[0], t[3], t[6]), Vector3(t[1], t[4], t[7]), Vector3(t[2], t[5], t[8])), Vector3(one.at[0], one.at[1], one.at[2]))
		out.add_child(s)
	if int(d.points) > 0:
		var sheet := ConcavePolygonShape3D.new()
		sheet.backface_collision = true
		sheet.set_faces(_part(d.tris, int(d.points) * 12).to_vector3_array())
		var s := CollisionShape3D.new()
		s.name = where.to_pascal_case() + "Sheet"
		s.shape = _keep(sheet, "%s%s_%s_solid.res" % [HOME, title, where])
		out.add_child(s)


## Where a marked spot is, with z out from the wall.
static func spot(title: String, called: String) -> Transform3D:
	var q: Dictionary = head[title].spots[called]
	var z := Vector3(q.out[0], q.out[1], q.out[2]).normalized()
	var y := Vector3(q.up[0], q.up[1], q.up[2])
	y = (y - z * y.dot(z)).normalized() if absf(y.dot(z)) < 0.99 else Vector3.RIGHT
	return Transform3D(Basis(y.cross(z), y, z), Vector3(q.at[0], q.at[1], q.at[2]))


## The meshes, the solid parts, the marks, the ladders and the finds of a place.
static func _whole(b: SceneTree, title: String) -> Node3D:
	var root := Node3D.new()
	root.name = title.to_pascal_case()
	looks(b, root, title)
	_fill(b, root, root, title)
	return root


static func _fill(b: SceneTree, root: Node3D, home: Node3D, title: String) -> void:
	var marks := Node3D.new()
	marks.name = "Marks"
	home.add_child(marks)
	for called: String in head[title].spots:
		var q: Dictionary = head[title].spots[called]
		if q.has("list") or q.has("corners") or q.has("far"):
			continue
		var m := Marker3D.new()
		m.name = called
		m.transform = spot(title, called)
		marks.add_child(m)
		if called.begins_with("Ladder"):
			var l := Node3D.new()
			l.set_script(load("res://scripts/site_ladder.gd"))
			l.name = called + "Rungs"
			l.transform = m.transform
			l.set("tall", float(q.tall))
			home.add_child(l)
	for called: String in LOOT.get(title, {}):
		var it: Array = LOOT[title][called]
		var a := thing(b, home, called + "Box", it[0], spot(title, called).translated_local(Vector3(0, 0.16, 0)), Vector3(0.62, 0.42, 0.42))
		a.set("what", it[1])
		if it.size() > 4:
			a.set("money", it[4])
		var goods := {}
		for k: StringName in it[2]:
			if it[2][k] > 0:
				goods[k] = it[2][k]
		a.set("goods", goods)
		var look := Node3D.new()
		look.name = "Look"
		look.position.y = -0.16
		looks(b, look, it[3], false)
		a.add_child(look)
		if it[0] == &"locker":
			var stop := StaticBody3D.new()
			stop.name = "Stop"
			stop.add_child(b.box_shape("Box", Vector3(0.52, 0.30, 0.30), Vector3(0, -0.01, 0)))
			a.add_child(stop)
	root.set_meta(&"site", title)


## Nothing of it is drawn from further off than this, because nobody could make it out.
static func limit(what: Node, metres: float) -> void:
	if what is GeometryInstance3D:
		var g := what as GeometryInstance3D
		if g.visibility_range_end <= 0.0 or g.visibility_range_end > metres:
			g.visibility_range_end = metres
	for n in what.get_children():
		limit(n, metres)


## Something to use, see scripts/site_thing.gd.
static func thing(_b: SceneTree, home: Node3D, title: String, kind: StringName, at: Transform3D, size: Vector3) -> Area3D:
	var a := Area3D.new()
	a.name = title
	a.set_script(load("res://scripts/site_thing.gd"))
	a.set("kind", kind)
	a.collision_layer = 8
	a.collision_mask = 0
	a.monitoring = false
	a.transform = at
	var s := CollisionShape3D.new()
	s.name = "UseShape"
	var box := BoxShape3D.new()
	box.size = size
	s.shape = box
	a.add_child(s)
	home.add_child(a)
	return a


static func rope(b: SceneTree, home: Node3D, title: String) -> Node3D:
	var r := Sail.rope_line(b, title)
	home.add_child(r)
	return r


static func quad(b: SceneTree, title: String, paint_name: String, at: Vector3, size := 2.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = title
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	m.mesh = q
	m.material_override = b.paint[paint_name]
	m.position = at
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 30.0
	return m


static func light(title: String, at: Vector3, reach: float, energy: float, colour := Color(1.0, 0.78, 0.46)) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = title
	l.position = at
	l.light_color = colour
	l.light_energy = energy
	l.omni_range = reach
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	l.distance_fade_length = 15.0
	return l


## Something that shines after dark, see scripts/site_lamp.gd.
static func lamp(title: String, at: Vector3, shines: Array[Node3D], blink := 0.0) -> Node3D:
	var n := Node3D.new()
	n.name = title
	n.set_script(load("res://scripts/site_lamp.gd"))
	n.position = at
	n.set("blink", blink)
	n.visible = false
	for one in shines:
		n.add_child(one)
	return n


## White water round whatever of it stands in the sea.
static func _surf(b: SceneTree, root: Node3D, title: String) -> void:
	var m := MeshInstance3D.new()
	m.name = "Foam"
	m.mesh = _keep(Nature.surf_mesh(head[title].spots.Foam), HOME + title + "_foam.res")
	m.material_override = b.paint["surf"]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 170.0
	m.extra_cull_margin = 4.0
	root.add_child(m)


# ---------------------------------------------------------------- the places

static func _light(b: SceneTree) -> void:
	var root := Node3D.new()
	root.name = "Light"
	root.set_script(load("res://scripts/site_light.gd"))
	looks(b, root, "light")
	var tower := Node3D.new()
	tower.name = "Tower"
	root.add_child(tower)
	_fill(b, root, tower, "light")
	var lens := Node3D.new()
	lens.name = "Lens"
	lens.transform = spot("light", "Lens")
	looks(b, lens, "lens", false)
	tower.add_child(lens)
	var beam := MeshInstance3D.new()
	beam.name = "Beam"
	beam.mesh = _keep(_beam(), HOME + "beam.res")
	beam.material_override = b.paint["site_beam"]
	beam.position.y = 0.77
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens.add_child(beam)
	var middle := spot("light", "Lens").translated_local(Vector3(0, 0.77, 0)).origin
	tower.add_child(quad(b, "LensGlow", "site_lens_glow", middle))
	tower.add_child(light("LampLight", middle + Vector3(0, -0.3, 0), 9.0, 2.2))
	var foot := Node3D.new()
	foot.name = "MastFoot"
	foot.transform = spot("light", "Mast")
	tower.add_child(foot)
	var mast := Node3D.new()
	mast.name = "Mast"
	looks(b, mast, "mast", false)
	for i in 3:
		var tie := Marker3D.new()
		tie.name = "Tie%d" % (i + 1)
		tie.position = spot("mast", tie.name).origin
		mast.add_child(tie)
	var red := quad(b, "RedGlow", "site_red_glow", spot("mast", "Lamp").origin)
	red.visible = false
	mast.add_child(red)
	foot.add_child(mast)
	for i in 3:
		limit(rope(b, tower, "Stay%dRope" % (i + 1)), 160.0)
	var crank := thing(b, tower, "CrankUse", &"crank", spot("light", "Crank"), Vector3(0.5, 0.6, 0.5))
	var arm := Node3D.new()
	arm.name = "Arm"
	looks(b, arm, "wheel_red", false)
	crank.add_child(arm)
	crank.set("part", arm)
	var book := thing(b, tower, "BookUse", &"book", spot("light", "Logbook").translated_local(Vector3(0, 0.12, 0)), Vector3(0.5, 0.35, 0.4))
	book.set("what", "keeper's book")
	book.set("says", KEEPER)
	var cover: MeshInstance3D = b.shown("crate_wood", "crate_wood", "Stand")
	cover.scale = Vector3.ONE * 0.55
	cover.position = Vector3(0, -0.12, 0)
	book.add_child(cover)
	# the winch that holds the mast up, on the corner of the pier
	var winch := Node3D.new()
	winch.name = "WinchUse"
	winch.transform = spot("light", "Stay1").translated_local(Vector3(0, 0.36, 0))
	var grey: Array[Color] = [Color(0.16, 0.34, 0.36)]
	var post := MeshInstance3D.new()
	post.name = "Post"
	post.mesh = _keep(_brick(Vector3(0.24, 0.80, 0.24), grey), HOME + "winch_post.res")
	post.material_override = b.paint["scuffed"]
	post.position.y = -0.12
	winch.add_child(post)
	var wheel := Node3D.new()
	wheel.name = "WinchWheel"
	wheel.position.z = -0.17
	wheel.rotation_degrees.y = 180.0
	looks(b, wheel, "wheel_yellow", false)
	winch.add_child(wheel)
	limit(winch, 90.0)
	tower.add_child(winch)
	tower.add_child(lamp("Warning", spot("light", "Lens").translated_local(Vector3(0, 5.4, 0)).origin, [quad(b, "Glow", "site_red_glow", Vector3.ZERO)], 5.0))
	_surf(b, root, "light")
	var paints: Array[ShaderMaterial] = [b.paint["site_lens"], b.paint["site_lens_glow"], b.paint["site_beam"]]
	root.set("paints", paints)
	b.pack(root, HOME + "light.tscn")


## Two long cones of light, one each way. They are thin sheets that cross, so they look the same from every side.
static func _beam() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	const LONG := 230.0
	const SIDES := 10
	for way: float in [-1.0, 1.0]:
		for i in SIDES:
			var a := TAU * i / SIDES
			var c := TAU * (i + 1) / SIDES
			var p := [Vector3(way * 0.5, sin(a) * 0.24, cos(a) * 0.24), Vector3(way * 0.5, sin(c) * 0.24, cos(c) * 0.24),
				Vector3(way * LONG, sin(c) * 9.0, cos(c) * 13.0), Vector3(way * LONG, sin(a) * 9.0, cos(a) * 13.0)]
			for k: int in [0, 1, 2, 0, 2, 3]:
				var q := a if k in [0, 3] else c
				s.set_normal(Vector3(0.0, sin(q), cos(q)))
				s.set_uv(Vector2(float(i) / SIDES, 0.0 if k < 2 else 1.0))
				s.add_vertex(p[k])
	return s.commit()


static func _plane(b: SceneTree) -> void:
	var root := _whole(b, "plane")
	_surf(b, root, "plane")
	var film := MeshInstance3D.new()
	film.name = "Oil"
	film.mesh = _keep(_disc(9.5, 6, 22), HOME + "oil_film.res")
	film.material_override = b.paint["oil_film"]
	film.position = spot("plane", "Water").origin * Vector3(1, 0, 1)
	film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film.visibility_range_end = 170.0
	film.extra_cull_margin = 4.0
	root.add_child(film)
	# light that falls through the windows into the cabin, the way it does in the freighter
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cabin := spot("plane", "Cabin").origin
	for corners: Array in head.plane.spots.Beams.corners:
		var q: Array[Vector3] = []
		for c: Array in corners:
			q.append(Vector3(c[0], c[1], c[2]))
		var mid := (q[0] + q[2]) * 0.5
		var into := (q[1] - q[0]).cross(q[3] - q[0]).normalized()
		Wreck._beam(st, q, into * signf(into.dot(cabin - mid)) * 1.45 + Vector3.DOWN * 0.95, 1.0, 0.0)
	var beams := MeshInstance3D.new()
	beams.name = "Beams"
	beams.mesh = _keep(st.commit(), HOME + "plane_beams.res")
	beams.material_override = b.paint["site_window_light"]
	beams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beams.visibility_range_end = 60.0
	root.add_child(beams)
	b.pack(root, HOME + "plane.tscn")


## A flat round piece for something that lies on the water. UV.x is 0 in the middle and 1 at the edge.
static func _disc(wide: float, rows: int, sides: int) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rows + 1:
		for i in sides:
			var a := TAU * i / sides
			s.set_normal(Vector3.UP)
			s.set_uv(Vector2(float(r) / rows, float(i) / sides))
			s.add_vertex(Vector3(cos(a), 0.0, sin(a)) * wide * r / rows)
	for r in rows:
		for i in sides:
			var k := (i + 1) % sides
			for c: int in [r * sides + i, (r + 1) * sides + i, (r + 1) * sides + k, r * sides + i, (r + 1) * sides + k, r * sides + k]:
				s.add_index(c)
	return s.commit()


static func _pump(b: SceneTree) -> void:
	var root := _whole(b, "pump")
	var at := spot("pump", "Pump")
	var pump := thing(b, root, "PumpUse", &"pump", at, Vector3(0.86, 1.6, 1.7))
	pump.position.y -= 0.35
	var arm := Node3D.new()
	arm.name = "Arm"
	arm.position.y = 0.35
	arm.rotation_degrees.x = -24.0
	looks(b, arm, "handle", false)
	pump.add_child(arm)
	pump.set("part", arm)
	var colours := ["wheel_red", "wheel_blue", "wheel_yellow"]
	for i in 3:
		var w := Node3D.new()
		w.name = "Wheel%d" % (i + 1)
		w.transform = spot("pump", "Valve%d" % (i + 1))
		looks(b, w, colours[i], false)
		root.add_child(w)
		# white bands round the pipe before each valve say which one comes first, see job_repair.gd
		var bands := Node3D.new()
		bands.name = "Bands%d" % (i + 1)
		bands.transform = spot("pump", "Band%d" % (i + 1))
		for k in 3:
			var ring := MeshInstance3D.new()
			ring.name = "Band%d" % (k + 1)
			var can := CylinderMesh.new()
			can.top_radius = 0.098
			can.bottom_radius = 0.098
			can.height = 0.045
			can.radial_segments = 14
			can.rings = 0
			ring.mesh = can
			ring.material_override = b.paint["scuffed"]
			ring.rotation_degrees.x = 90.0
			ring.position.z = 0.02 - 0.085 * k
			ring.visible = k < [2, 3, 1][i]
			ring.visibility_range_end = 45.0
			bands.add_child(ring)
		root.add_child(bands)
	var tip := Vector3(7.4, 9.55, -3.2)
	root.add_child(lamp("CraneLamp", tip, [quad(b, "Glow", "site_glow", Vector3.ZERO, 1.6)]))
	var over := spot("pump", "PumpWork").origin + Vector3(0, 2.7, 0)
	root.add_child(lamp("DeckLamp", over, [light("Shine", Vector3.ZERO, 7.5, 1.3)]))
	_surf(b, root, "pump")
	b.pack(root, HOME + "pump.tscn")


static func _arch(b: SceneTree) -> void:
	var root := _whole(b, "arch")
	_surf(b, root, "arch")
	b.pack(root, HOME + "arch.tscn")


## Sand, and the ribs on it, that go up and down together.
static func _vanishing(b: SceneTree) -> void:
	var root := Node3D.new()
	root.name = "Vanishing"
	var bar := AnimatableBody3D.new()
	bar.name = "Bar"
	bar.sync_to_physics = false
	bar.collision_layer = 1 | 16
	bar.collision_mask = 0
	bar.set_script(null)
	shapes(bar, "sandbar", "ground")
	shapes(bar, "ribs", "solid")
	looks(b, bar, "sandbar", false)
	var wood := Node3D.new()
	wood.name = "Ribs"
	looks(b, wood, "ribs", false)
	bar.add_child(wood)
	_fill(b, root, bar, "sandbar")
	_fill(b, root, wood, "ribs")
	var rag: MeshInstance3D = b.shown("flag", "flag", "RagCloth")
	rag.transform = spot("ribs", "Rag").scaled_local(Vector3(0.9, 0.7, 0.9))
	rag.visibility_range_end = 150.0
	wood.add_child(rag)
	# what the last tide has left, most of it in one line
	var lies := {}
	for row: Array in head.sandbar.spots.Shells.list:
		var title := "weed_line"
		for one: Array in [["shell_cone", 0.34], ["shell_spire", 0.48], ["shell_fan", 0.64], ["starfish_shore", 0.76], ["driftwood_b", 0.82]]:
			if row[5] > one[1]:
				title = one[0]
		if title == "driftwood_b" and row[5] < 0.97:
			title = "weed_line"
		if not lies.has(title):
			lies[title] = []
		lies[title].append(Nature.put(Vector3(row[0], row[1], row[2]), row[3], row[4] * {"driftwood_b": 0.9, "weed_line": 0.78}.get(title, 1.25)))
	for title: String in lies:
		Nature.many(b, bar, "vanishing", title, lies[title], 70.0 if title in ["weed_line", "driftwood_b"] else 28.0)
	var tide := Node3D.new()
	tide.name = "Tide"
	tide.set_script(load("res://scripts/site_tide.gd"))
	tide.add_child(bar)
	root.add_child(tide)
	b.pack(root, HOME + "vanishing.tscn")


## Where a bird can stand on the arch, in the world. For nature.gd.
static func arch_perches() -> PackedVector3Array:
	if head.is_empty():
		_read_all()
	var at: Vector2 = Places.ALL[&"arch"].at
	var turned := Transform3D(Basis(Vector3.UP, deg_to_rad(TURNED[&"arch"])), Vector3(at.x, 0.0, at.y))
	var out := PackedVector3Array()
	for p: Array in head.arch.spots.Perches.list:
		out.append(turned * Vector3(p[0], p[1], p[2]))
	return out


static func _container(b: SceneTree) -> void:
	var root := _whole(b, "container")
	var door := AnimatableBody3D.new()
	door.name = "Door"
	door.sync_to_physics = false
	door.transform = spot("container", "Hinge")
	looks(b, door, "container_door", false)
	shapes(door, "container_door", "solid")
	var hinge := Node3D.new() # the tilt of the whole box stays in here, so that the door turns round its own hinge
	hinge.name = "HingePost"
	hinge.transform = door.transform
	door.transform = Transform3D.IDENTITY
	door.rotation_degrees.y = 118.0
	hinge.add_child(door)
	root.add_child(hinge)
	limit(root, 90.0)
	b.pack(root, HOME + "container.tscn")


# ---------------------------------------------------------------- what the jobs need

const Dive := preload("res://workshop/build/dive.gd")


static func _things(b: SceneTree) -> void:
	# the box out of the plane, and the crate that floats
	for one: Array in [["SalvageBox", "flight_box", "flight box", Vector3(0.35, 0.25, 0.47), 0.93, 0.10, false], ["FloatCrate", "float_crate", "crate with the red cross", Vector3(0.54, 0.40, 0.70), 0.42, 0.22, true]]:
		var c := Lie.thing(b, one[0], "lost_good", one[3], one[4])
		c.set("title", one[2])
		c.set("slows", one[5])
		c.set("swims", true)
		c.set("fragile", one[6])
		c.set("rattle", &"glass_rattle")
		looks(b, c, one[1], false)
		c.add_child(b.box_shape("Shape", one[3], Vector3.ZERO))
		var reach := Pieces.use_spot(b, c, Vector3.ONE, Vector3.ZERO) # round it, so that you can reach it while you swim. See cargo.gd
		reach.collision_layer = 0
		var round := SphereShape3D.new()
		round.radius = 0.75
		(reach.get_node("Shape") as CollisionShape3D).shape = round
		c.add_child(reach)
		b.pack(c, "res://scenes/loose/%s.tscn" % (one[0] as String).to_snake_case())
	var m := Lie.thing(b, "LostMotor", "salvage_motor", Vector3(0.40, 1.15, 0.62), 2.4)
	m.set("title", "outboard motor")
	var look: MeshInstance3D = b.shown("outboard", "scuffed", "Look")
	m.add_child(look)
	m.add_child(b.box_shape("Shape", Vector3(0.40, 1.10, 0.62), Vector3.ZERO))
	m.add_child(Dive.lift(b, 1.6, 2, Vector3(0, 0.55, 0)))
	b.pack(m, "res://scenes/loose/lost_motor.tscn")
	# the straps round the box
	var straps := Node3D.new()
	straps.name = "SalvageStraps"
	for i in 3:
		var s := MeshInstance3D.new()
		s.name = "Strap%d" % (i + 1)
		s.mesh = _keep(_hoop(Vector3(0.40, 0.30, 0.055), Color(0.95, 0.62, 0.12)), HOME + "strap.res")
		s.material_override = b.paint["fabric"]
		s.position = Vector3(0, 0, [-0.15, 0.15, 0.0][i])
		if i == 2:
			s.rotation_degrees.y = 90.0
			s.scale.x = 1.32
		straps.add_child(s)
	b.pack(straps, "res://scenes/jobs/salvage_straps.tscn")
	# the float over a wreck
	var f := Node3D.new()
	f.name = "SalvageFlag"
	f.set_script(load("res://scripts/floater.gd"))
	f.set("tip", 1.2)
	looks(b, f, "marker", false)
	var flag: MeshInstance3D = b.shown("flag", "flag", "Flag")
	flag.position = spot("marker", "Flag").origin
	f.add_child(flag)
	f.add_child(quad(b, "Glow", "site_glow", Vector3(0, 2.68, 0)))
	var net := Node3D.new()
	net.name = "Net"
	for i in 2:
		var bag: MeshInstance3D = b.shown("lift_bag", "goods", "Bag%d" % (i + 1))
		bag.position = Vector3([-0.28, 0.28][i], -0.15, 0.0)
		bag.scale = Vector3.ONE * 0.55
		net.add_child(bag)
	f.add_child(net)
	b.pack(f, "res://scenes/jobs/salvage_flag.tscn")
	_bolting(b)
	_wires(b)
	_block(b)


## The part, its two bolts and the spanner, see scripts/bolting.gd. It faces +z.
static func _bolting(b: SceneTree) -> void:
	var a := Area3D.new()
	a.name = "Bolting"
	a.set_script(load("res://scripts/bolting.gd"))
	a.collision_layer = 8
	a.collision_mask = 0
	a.monitoring = false
	a.add_child(b.box_shape("UseShape", Vector3(0.72, 0.46, 0.34), Vector3(0, 0, 0.05)))
	var part := Node3D.new()
	part.name = "Part"
	looks(b, part, "bracket", false)
	for i in 2:
		var one := Node3D.new()
		one.name = "Bolt%d" % (i + 1)
		one.position = Vector3([-0.17, 0.17][i], 0, 0.085)
		looks(b, one, "bolt", false)
		part.add_child(one)
	a.add_child(part)
	var sp := Node3D.new()
	sp.name = "Spanner"
	looks(b, sp, "spanner", false)
	a.add_child(sp)
	b.pack(a, "res://scenes/jobs/bolting.tscn")
	# and the gull that takes one of the bolts, see scripts/bolt_thief.gd
	var g := Node3D.new()
	g.name = "BoltThief"
	g.set_script(load("res://scripts/bolt_thief.gd"))
	var bird := MultiMeshInstance3D.new()
	bird.name = "Bird"
	var one := MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.use_colors = true
	one.use_custom_data = true
	one.mesh = load("res://scenes/animals/gull.res")
	one.instance_count = 1
	one.set_instance_color(0, Color.WHITE)
	bird.multimesh = one
	bird.custom_aabb = AABB(Vector3(-2000, -50, -2000), Vector3(4000, 200, 4000))
	g.add_child(bird)
	var shiny := Node3D.new()
	shiny.name = "Bolt"
	looks(b, shiny, "bolt", false)
	for m in shiny.get_children():
		(m as MeshInstance3D).scale = Vector3.ONE * 1.7
	g.add_child(shiny)
	b.pack(g, "res://scenes/jobs/bolt_thief.tscn")


## The drawing block, see scripts/sketch_block.gd. Its sheet faces +z.
static func _block(b: SceneTree) -> void:
	var c := Lie.thing(b, "SketchBlock", "sketch_block", Vector3(0.38, 0.29, 0.05), 0.5)
	c.set("title", "drawing block")
	c.set("slows", 0.04)
	c.set("swims", true)
	looks(b, c, "sketch_block", false)
	c.add_child(b.box_shape("Shape", Vector3(0.38, 0.29, 0.05), Vector3.ZERO))
	b.pack(c, "res://scenes/loose/sketch_block.tscn")


const WIRES: Array[Color] = [Color(0.80, 0.14, 0.10), Color(0.12, 0.30, 0.72), Color(0.95, 0.76, 0.12)]


## The box with the wires, see scripts/wires.gd. It faces +z.
static func _wires(b: SceneTree) -> void:
	var n := Node3D.new()
	n.name = "Wires"
	n.set_script(load("res://scripts/wires.gd"))
	var back := MeshInstance3D.new()
	back.name = "Back"
	var grey: Array[Color] = [Color(0.45, 0.52, 0.50)]
	back.mesh = _keep(_brick(Vector3(0.52, 0.40, 0.05), grey), HOME + "wire_box.res")
	back.material_override = b.paint["scuffed"]
	back.position.z = -0.03
	n.add_child(back)
	for i in 3:
		var colours: Array[Color] = [WIRES[i]]
		if i == 1:
			colours = [WIRES[i], Color(0.95, 0.95, 0.9), WIRES[i], Color(0.95, 0.95, 0.9), WIRES[i]]
		elif i == 2:
			colours = [WIRES[i], WIRES[i], Color(0.08, 0.08, 0.09), WIRES[i], WIRES[i]]
		var mesh := _keep(_brick(Vector3(0.12, 0.030, 0.030), colours), "%swire_%d.res" % [HOME, i + 1])
		for side in 2:
			var e := Area3D.new()
			e.name = "%s%d" % ["L" if side == 0 else "R", i + 1]
			e.set_script(load("res://scripts/wire_end.gd"))
			e.set("which", i)
			e.set("on_right", side == 1)
			e.collision_layer = 8
			e.collision_mask = 0
			e.monitoring = false
			e.position = Vector3([-0.17, 0.17][side], 0.09 - 0.09 * i, 0.03)
			var m := MeshInstance3D.new()
			m.name = "Look"
			m.mesh = mesh
			m.material_override = b.paint["scuffed"]
			e.add_child(m)
			e.add_child(b.box_shape("Shape", Vector3(0.16, 0.085, 0.10), Vector3.ZERO))
			n.add_child(e)
		var j := MeshInstance3D.new()
		j.name = "J%d" % (i + 1)
		j.mesh = _keep(_brick(Vector3(1.0, 0.026, 0.026), colours), "%swire_long_%d.res" % [HOME, i + 1])
		j.material_override = b.paint["scuffed"]
		j.position.z = 0.03
		j.visible = false
		n.add_child(j)
	b.pack(n, "res://scenes/jobs/wires.tscn")


## A block that is painted in stripes along x.
static func _brick(size: Vector3, colours: Array[Color]) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	for k in colours.size():
		var x0 := -h.x + size.x * k / colours.size()
		var x1 := -h.x + size.x * (k + 1) / colours.size()
		s.set_color(colours[k])
		for f: Array in [[Vector3.BACK, Vector3.UP], [Vector3.FORWARD, Vector3.UP], [Vector3.UP, Vector3.FORWARD], [Vector3.DOWN, Vector3.BACK]]:
			var out: Vector3 = f[0]
			var up: Vector3 = f[1]
			var side := up.cross(out)
			s.set_normal(out)
			for q: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				s.set_uv(Vector2(q.x * 0.2 + 0.5, q.y * 0.2 + 0.5))
				s.add_vertex(out * h * out.abs() + up * h * up.abs() * q.y + Vector3((x0 + x1) * 0.5 + q.x * side.x * (x1 - x0) * 0.5, 0, 0))
	for sx: float in [-1.0, 1.0]:
		s.set_color(colours[0 if sx < 0.0 else colours.size() - 1])
		s.set_normal(Vector3(sx, 0, 0))
		for q: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			s.set_uv(Vector2(q.x * 0.2 + 0.5, q.y * 0.2 + 0.5))
			s.add_vertex(Vector3(sx * h.x, q.y * h.y, -q.x * sx * h.z))
	s.index()
	return s.commit()


static func on_screen(_b: SceneTree, hud: Control) -> void:
	var g := Control.new()
	g.name = "WorkGauge"
	g.set_script(load("res://scripts/work_gauge.gd"))
	g.set_anchors_preset(Control.PRESET_CENTER)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.visible = false
	hud.add_child(g)
	var f := Control.new()
	f.name = "SketchFrame"
	f.set_script(load("res://scripts/sketch_frame.gd"))
	f.set_anchors_preset(Control.PRESET_CENTER)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.visible = false
	hud.add_child(f)


## A flat band that goes round something, as wide as size.z.
static func _hoop(size: Vector3, colour: Color) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]
	s.set_color(colour)
	for i in 4:
		var p := Vector2(c[i].x * size.x, c[i].y * size.y)
		var q := Vector2(c[(i + 1) % 4].x * size.x, c[(i + 1) % 4].y * size.y)
		var out := Vector3(q.y - p.y, p.x - q.x, 0).normalized()
		s.set_normal(out)
		var z := size.z * 0.5
		for v: Array in [[Vector3(p.x, p.y, z), Vector2(0, 0)], [Vector3(p.x, p.y, -z), Vector2(0.1, 0)], [Vector3(q.x, q.y, z), Vector2(0, 0.4)], [Vector3(q.x, q.y, z), Vector2(0, 0.4)], [Vector3(p.x, p.y, -z), Vector2(0.1, 0)], [Vector3(q.x, q.y, -z), Vector2(0.1, 0.4)]]:
			s.set_uv(v[1])
			s.add_vertex(v[0])
	s.index()
	return s.commit()


# ---------------------------------------------------------------- the bells

const NUMBERS := {1: Rect2(0.0, 0.0, 0.125, 0.5), 2: Rect2(0.125, 0.0, 0.125, 0.5), 3: Rect2(0.25, 0.0, 0.125, 0.5), 4: Rect2(0.375, 0.0, 0.125, 0.5), 5: Rect2(0.5, 0.0, 0.125, 0.5)}


static func _bell(b: SceneTree) -> void:
	for i: int in NUMBERS:
		_keep(_board(NUMBERS[i], Vector2(0.62, 0.74)), "%snumber_%d.res" % [HOME, i])
	var root := Node3D.new()
	root.name = "BellBuoy"
	root.set_script(load("res://scripts/bell_buoy.gd"))
	root.set("tip", 1.5)
	root.set("drift", 1.2)
	root.set("follow", 3.0)
	looks(b, root, "buoy", false)
	(root.get_node("LampLamp") as Node3D).name = "Lamp"
	var solid := AnimatableBody3D.new()
	solid.name = "Solid"
	solid.sync_to_physics = false
	solid.collision_layer = 2 # for people. A raft pushes it aside, see bell_buoy.gd
	solid.collision_mask = 0
	shapes(solid, "buoy", "solid")
	root.add_child(solid)
	for side in 2:
		var m := MeshInstance3D.new()
		m.name = "Number%d" % (side + 1)
		m.mesh = load("%snumber_1.res" % HOME)
		m.material_override = b.paint["site_signs"]
		m.transform = spot("buoy", "Board%d" % (side + 1))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 150.0
		root.add_child(m)
	var bell := Node3D.new()
	bell.name = "Bell"
	bell.position = spot("buoy", "Bell").origin
	looks(b, bell, "buoy_bell", false)
	var clapper := Node3D.new()
	clapper.name = "Clapper"
	looks(b, clapper, "clapper", false)
	bell.add_child(clapper)
	root.add_child(bell)
	limit(root, 320.0)
	var glow := quad(b, "Glow", "site_glow", spot("buoy", "Lamp").origin)
	glow.visible = false
	root.add_child(glow)
	for called: String in ["Work", "Perch", "Hole"]:
		var m := Marker3D.new()
		m.name = called
		m.transform = spot("buoy", called)
		root.add_child(m)
	root.set("paint_on", b.paint["site_lamp_on"])
	root.set("paint_off", b.paint["site_lamp_off"])
	b.pack(root, HOME + "bell_buoy.tscn")


## A flat piece out of the sheet with the letters on it. It faces +z.
static func _board(from: Rect2, size: Vector2) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_color(Color(0.16, 0.18, 0.20))
	s.set_normal(Vector3.BACK)
	for p: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
		s.set_uv(from.position + from.size * p)
		s.add_vertex(Vector3((p.x - 0.5) * size.x, (0.5 - p.y) * size.y, 0.004))
	s.index()
	return s.commit()
