extends RefCounted
## Builds Container Town from what tools/make_town.py made: its meshes, what you bump into, the marked spots, the lift, the
## doors and the berths. Called by build_scenes.gd, which is "b" here.

const FROM := "res://workshop/models/town.bin"
const PLAN := "res://workshop/models/town.json"
const HOME := "res://scenes/town/"
const People := preload("res://workshop/build/people.gd")
const Reef := preload("res://workshop/build/reef.gd")
const Traders := preload("res://workshop/build/traders.gd")

## From this many metres off, measured from the middle of the ship, a plain picture of the town stands in for the real one.
const FAR := 210.0
## Every big mesh says that it is this big, so that all of them change over at the same moment.
const WHOLE := AABB(Vector3(-240, -14, -95), Vector3(480, 66, 250))
## Little things and rooms are drawn only while you are this near to their middle, in metres.
const NEAR := {"market_west": 60.0, "market_east": 60.0, "stacks_small": 48.0, "garden_small": 42.0, "yard_small": 48.0, "bridge_small": 48.0, "rooms": 30.0, "office": 27.0, "hold": 42.0, "under": 60.0}
## And the things that come with the jobs you do. Nought is from as far as you like, and the rest are gone at 80.
const GROWN := {"crane_lights": 0.0, "stack_lights_1": 320.0, "stack_lights_2": 320.0, "stack_lights_3": 320.0, "bunting": 130.0, "washing_lines": 110.0, "boat_cafe": 130.0, "wall_chart": 150.0, "night_watch": 160.0}
## The paint of the town for each kind of surface in town.bin.
const PAINTS := {"steel": "town_steel", "wood": "town_wood", "scuffed": "town_scuffed", "fabric": "town_fabric", "signs": "town_signs", "cloth": "town_cloth", "lamp": "town_lamp", "bed": "reef_rock", "rock": "sea_rock", "shade": "scuffed", "chart": "town_chart"}

## The town is on a picture layer of its own, which the real lamps leave alone. See town_lamps.gd.
const OWN_LAYER := 1 << 16
## The real lamps: where, how far they reach, whether they hang under an awning, and whether they burn all day.
const LAMPS := {
	"Fish": [Vector3(-61.3, 3.1, 21.2), 7.0, true, false], "Nan": [Vector3(-48.6, 3.1, 21.6), 7.5, true, false], "Board": [Vector3(-55.4, 3.4, 19.4), 6.5, true, false],
	"Rope": [Vector3(-69.6, 3.1, 22.0), 6.5, true, false], "Fruit": [Vector3(-40.6, 3.1, 23.0), 6.5, true, false], "Tea": [Vector3(-7.4, 3.1, 20.8), 6.5, true, false],
	"Row": [Vector3(-29.0, 3.4, 23.0), 7.5, false, false], "Roof": [Vector3(-20.4, 6.0, 19.6), 6.5, true, false], "Cutter": [Vector3(-6.5, 3.2, -4.2), 7.5, false, true],
	"Door": [Vector3(-12.0, 3.6, 13.0), 7.5, false, true], "Tug": [Vector3(-61.0, 11.1, -4.2), 7.5, true, false], "Street": [Vector3(-5.5, 11.0, 8.4), 9.0, false, false],
	"Pip": [Vector3(6.6, 16.0, 4.6), 6.5, false, false], "Office": [Vector3(-93.0, 26.3, 0.6), 8.0, false, true], "Garden": [Vector3(30.2, 11.0, 8.8), 7.5, false, false],
}

static var plan: Dictionary


static func paint(b: SceneTree) -> void:
	b.call(&"special", "town_steel", "town_steel", {"steel": b.call(&"tex", "wreck_steel")})
	b.call(&"special", "town_wood", "town_stuff", {"picture": b.call(&"tex", "wood")})
	b.call(&"special", "town_scuffed", "town_stuff", {"picture": b.call(&"tex", "scuffed")})
	b.call(&"special", "town_fabric", "town_stuff", {"picture": b.call(&"tex", "fabric"), "thin": 0.62})
	b.call(&"special", "town_signs", "town_signs", {"picture": b.call(&"tex", "town_signs")})
	b.call(&"special", "town_chart", "town_signs", {"picture": b.call(&"tex", "town_chart")})
	b.call(&"special", "town_cloth", "boat_cloth", {"picture": b.call(&"tex", "boat_cloth")})
	b.call(&"special", "town_lamp", "town_lamp", {})


static func make(b: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute(HOME)
	plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	var root := node("TownPlace", Vector3.ZERO, "town_place")
	var areas := {}
	_grows(b, root, areas)
	_meshes(b, root, areas)
	_solids(root, areas)
	_marks(root)
	_reef(b, areas.reef, areas.under)
	_lamps(root)
	_ladders(root)
	_lift(b, root)
	_doors(b, root)
	_berths(b, root)
	b.call(&"pack", root, HOME + "town.tscn")


static func node(title: String, at := Vector3.ZERO, script := "") -> Node3D:
	var n := Node3D.new()
	n.name = title
	n.position = at
	if script != "":
		n.set_script(load("res://scripts/%s.gd" % script))
	return n


static func _v(from: Array) -> Vector3:
	return Vector3(from[0], from[1], from[2])


static func _area(root: Node3D, areas: Dictionary, title: String) -> Node3D:
	if not areas.has(title):
		var n := node(title.to_pascal_case())
		root.add_child(n)
		areas[title] = n
	return areas[title]


static func _meshes(b: SceneTree, root: Node3D, areas: Dictionary) -> void:
	var f := FileAccess.open(FROM, FileAccess.READ)
	assert(f.get_buffer(4).get_string_from_ascii() == "TOWN")
	var length := f.get_32()
	var head: Dictionary = JSON.parse_string(f.get_buffer(length).get_string_from_utf8())
	var start := (8 + length + 3) / 4 * 4
	for d: Dictionary in head.meshes:
		var points := int(d.points)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _read(f, start + int(d.v), points * 12).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = _read(f, start + int(d.n), points * 12).to_vector3_array()
		arrays[Mesh.ARRAY_TEX_UV] = _read(f, start + int(d.uv), points * 8).to_vector2_array()
		var c := _read(f, start + int(d.colour), points * 4)
		var colours := PackedColorArray()
		colours.resize(points)
		for i in points:
			colours[i] = Color8(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3])
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_CUSTOM0] = _read(f, start + int(d.custom), points * 4)
		arrays[Mesh.ARRAY_INDEX] = _read(f, start + int(d.index), int(d.corners) * 4).to_int32_array()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
		var title := "%s_%s" % [d.where, d.paint]
		var m := MeshInstance3D.new()
		m.name = title.to_pascal_case()
		m.mesh = _keep(mesh, HOME + title + ".res")
		m.material_override = (b.get(&"paint") as Dictionary)[PAINTS[d.paint]]
		if String(d.where).begins_with("grow_"):
			m.visibility_range_end = GROWN.get(String(d.where).trim_prefix("grow_"), 80.0)
		elif NEAR.has(d.where):
			m.visibility_range_end = NEAR[d.where]
			m.visibility_range_end_margin = 2.0
		else:
			m.custom_aabb = WHOLE
			if d.where == "far":
				m.visibility_range_begin = FAR - 6.0 # they overlap a little, so that nothing blinks
				m.visibility_range_begin_margin = 4.0
			else:
				m.visibility_range_end = FAR + 6.0
				m.visibility_range_end_margin = 4.0
		# one plain mesh throws the shadows of the whole town. The rest has too much in it to be drawn again for that
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if d.paint == "shade" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.layers = OWN_LAYER
		_area(root, areas, d.where).add_child(m)


## Everything that comes with the jobs you do, each a node named after it with its look and what you bump into. They wait out of
## sight until the town has earned them, see town_place.gd and town_grows.gd.
static func _grows(b: SceneTree, root: Node3D, areas: Dictionary) -> void:
	var all := node("Grows", Vector3.ZERO, "town_grows")
	root.add_child(all)
	for title: String in plan.grow_at:
		var at := _v(plan.grow_at[title])
		var n := node(title.to_pascal_case(), at)
		assert(String(n.name).to_snake_case() == title)
		var look := node("Look")
		n.add_child(look)
		var inside := node("Town", -at) # the shapes are measured from the middle of the town
		look.add_child(inside)
		all.add_child(n)
		areas["grow_" + title] = inside
	var turning := node("Turning", _v(plan.wheel))
	(areas.grow_water_wheel as Node3D).add_child(turning)
	areas["grow_water_wheel_turning"] = turning
	(areas.grow_smokehouse as Node3D).add_child(Traders.smoke(b, "smoke", _v(plan.grow_at.smokehouse) + Vector3(0.3, 3.95, -0.2)))
	var bell := _handle("Bell", "town_bell", Vector3(0.6, 1.1, 0.6), Vector3.ZERO)
	(bell.get_node("Shape") as Node3D).position = Vector3(0.75, 1.75, 0.0)
	all.get_node("BellPost").add_child(bell)


static func _solids(root: Node3D, areas: Dictionary) -> void:
	for where: String in plan.solids:
		var body := StaticBody3D.new()
		body.name = "Solid"
		var n := 0
		for one: Dictionary in plan.solids[where]:
			n += 1
			var box := BoxShape3D.new()
			box.size = _v(one.size)
			var s := CollisionShape3D.new()
			s.name = "Box%d" % n
			s.shape = box
			var way := Basis.IDENTITY
			if one.turn != null:
				var t: Array = one.turn
				way = Basis(Vector3(t[0], t[3], t[6]), Vector3(t[1], t[4], t[7]), Vector3(t[2], t[5], t[8]))
			s.transform = Transform3D(way, _v(one.at))
			body.add_child(s)
		if where.begins_with("grow_"): # not under its look, which moves when it is new
			var thing := (areas[where] as Node3D).get_parent().get_parent() as Node3D
			body.position = -thing.position
			thing.add_child(body)
		else:
			_area(root, areas, where).add_child(body)


## The sea bed round the ship, the heads of rock that stand out of it, and what grows there.
static func _reef(b: SceneTree, home: Node3D, under: Node3D) -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	ground.collision_layer = 17 # rafts run aground on it, and swimmers can't get below it
	ground.collision_mask = 0
	var bed := CollisionShape3D.new()
	bed.name = "Bed"
	bed.shape = _keep((home.get_node("ReefBed") as MeshInstance3D).mesh.create_trimesh_shape(), HOME + "bed.res")
	ground.add_child(bed)
	home.add_child(ground)
	var rocks := StaticBody3D.new()
	rocks.name = "Rocks"
	var n := 0
	for one: Array in plan.rocks:
		n += 1
		var points := PackedVector3Array()
		for p: Array in one:
			points.append(_v(p))
		var hull := ConvexPolygonShape3D.new()
		hull.points = points
		var s := CollisionShape3D.new()
		s.name = "Rock%d" % n
		s.shape = hull
		rocks.add_child(s)
	home.add_child(rocks)
	for title: String in plan.corals:
		Reef.crowd(b, under, title, plan.corals[title], "town", 27.0)


static func _marks(root: Node3D) -> void:
	var spots := node("Spots")
	root.add_child(spots)
	for title: String in plan.spots:
		var q: Dictionary = plan.spots[title]
		var m := Marker3D.new()
		m.name = title
		m.position = _v(q.at)
		m.rotation_degrees.y = q.turn
		for more: String in ["does", "when"]:
			if q.has(more):
				m.set_meta(StringName(more), StringName(str(q[more])))
		spots.add_child(m)
	var names := PackedStringArray()
	var points := PackedVector3Array()
	for title: String in plan.ways:
		names.append(title)
		points.append(_v(plan.ways[title]))
	var links := PackedInt32Array()
	for pair: Array in plan.links:
		links.append_array([names.find(pair[0]), names.find(pair[1])])
	root.set("way_names", names)
	root.set("way_points", points)
	root.set("way_links", links)
	var floors: Array[Rect2] = []
	for r: Array in (plan.floors as Dictionary).values():
		floors.append(Rect2(r[0], r[2], r[1] - r[0], r[3] - r[2]))
	root.set("floors", floors)


static func _lamps(root: Node3D) -> void:
	var some := node("Lamps", Vector3.ZERO, "town_lamps")
	for title: String in LAMPS:
		var d: Array = LAMPS[title]
		var l := OmniLight3D.new()
		l.name = title
		l.position = d[0]
		l.omni_range = d[1]
		l.omni_attenuation = 1.1
		l.light_specular = 0.0
		l.light_cull_mask = 0xFFFFF & ~OWN_LAYER
		l.visible = false
		l.set_meta(&"awning", d[2])
		l.set_meta(&"inside", d[3])
		some.add_child(l)
	root.add_child(some)


static func _ladders(root: Node3D) -> void:
	var some := node("Ladders")
	root.add_child(some)
	for title: String in plan.get("ladders", {}):
		var q: Dictionary = plan.ladders[title]
		var n := node(title, _v(q.at), "town_ladder")
		n.rotation_degrees.y = q.turn
		n.set("high", q.high)
		some.add_child(n)


static func _box(b: SceneTree, size: Vector3, at: Vector3, colour: Color, paint := "scuffed") -> MeshInstance3D:
	var s := SurfaceTool.new()
	var box := BoxMesh.new()
	box.size = size
	s.create_from(box, 0)
	var arrays := s.commit_to_arrays()
	var colours := PackedColorArray()
	colours.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colours.fill(colour.srgb_to_linear())
	arrays[Mesh.ARRAY_COLOR] = colours
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	m.material_override = (b.get(&"paint") as Dictionary)[paint]
	return m


## Something to use, with a box that stands for it.
static func _handle(title: String, script: String, size: Vector3, at: Vector3, solid := false) -> StaticBody3D:
	var a := StaticBody3D.new()
	a.name = title
	a.set_script(load("res://scripts/%s.gd" % script))
	a.collision_layer = 8 | (1 if solid else 0)
	a.collision_mask = 0
	a.position = at
	var s := CollisionShape3D.new()
	s.name = "Shape"
	var box := BoxShape3D.new()
	box.size = size
	s.shape = box
	a.add_child(s)
	return a


static func _lift(b: SceneTree, root: Node3D) -> void:
	const STEEL := Color(0.45, 0.47, 0.48)
	const WARM := Color(0.80, 0.58, 0.16)
	var q: Dictionary = plan.lift
	var cage := AnimatableBody3D.new()
	cage.name = "Lift"
	cage.set_script(load("res://scripts/town_lift.gd"))
	cage.position = Vector3(q.at[0], q.stops[0] + 0.05, q.at[1])
	cage.set("stops", PackedFloat32Array([q.stops[0] + 0.05, q.stops[1], q.stops[2]]))
	cage.collision_layer = 1
	cage.collision_mask = 0
	var wide: float = q.size[0]
	var half := wide * 0.5
	root.add_child(cage)
	cage.add_child(b.call(&"box_shape", "Floor", Vector3(wide, 0.16, wide), Vector3(0, -0.08, 0)))
	var look := _box(b, Vector3(wide, 0.05, wide), Vector3(0, -0.025, 0), Color(0.6, 0.6, 0.58))
	look.name = "FloorLook"
	cage.add_child(look)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var post := _box(b, Vector3(0.08, 2.4, 0.08), Vector3(x * (half - 0.04), 1.2, z * (half - 0.04)), WARM)
			post.name = "Post%d%d" % [int(x + 1), int(z + 1)]
			cage.add_child(post)
			cage.add_child(b.call(&"box_shape", "PostShape%d%d" % [int(x + 1), int(z + 1)], Vector3(0.08, 2.4, 0.08), post.position))
	var top := _box(b, Vector3(wide, 0.08, wide), Vector3(0, 2.44, 0), WARM)
	top.name = "Top"
	cage.add_child(top)
	# the side that never opens
	var side := _box(b, Vector3(0.05, 1.05, wide), Vector3(half - 0.04, 0.525, 0), STEEL)
	side.name = "SideLook"
	cage.add_child(side)
	cage.add_child(b.call(&"box_shape", "SideShape", Vector3(0.08, 1.05, wide), Vector3(half - 0.04, 0.525, 0)))
	var gates: Array[Node3D] = []
	for g: Array in [["GateMarket", Vector3(0, 0, half - 0.04), 0.0], ["GateDeck", Vector3(0, 0, -half + 0.04), 0.0], ["GateBridge", Vector3(-half + 0.04, 0, 0), 90.0]]:
		var gate := AnimatableBody3D.new()
		gate.name = g[0]
		gate.sync_to_physics = false
		gate.collision_layer = 1
		gate.collision_mask = 0
		var holder := node(String(g[0]) + "Part", g[1])
		holder.rotation_degrees.y = g[2]
		cage.add_child(holder)
		holder.add_child(gate)
		var bars := _box(b, Vector3(wide - 0.2, 1.0, 0.04), Vector3(0, 0.52, 0), WARM)
		bars.name = "Look"
		gate.add_child(bars)
		gate.add_child(b.call(&"box_shape", "Shape", Vector3(wide - 0.16, 1.05, 0.08), Vector3(0, 0.525, 0)))
		gates.append(gate)
	cage.set("gates", gates)
	var cables := node("Cables", Vector3(0, 2.5, 0))
	cage.add_child(cables)
	var rope := _box(b, Vector3(0.05, 1.0, 0.05), Vector3(0, 0.5, 0), Color(0.12, 0.12, 0.12))
	rope.name = "Look"
	cables.add_child(rope)
	cage.set("cables", cables)
	cage.set("hangs_from", float(plan.cranes.One.tip[1]))
	# the levers: up is the upper one
	var box := _box(b, Vector3(0.12, 0.62, 0.34), Vector3(half - 0.14, 1.28, 0), Color(0.25, 0.27, 0.28))
	box.name = "LeverBox"
	cage.add_child(box)
	for l: Array in [["LeverUp", 1, 1.44, Color(0.30, 0.62, 0.30)], ["LeverDown", -1, 1.12, Color(0.75, 0.25, 0.18)]]:
		var lever := _handle(l[0], "lift_lever", Vector3(0.24, 0.30, 0.40), Vector3(half - 0.20, l[2], 0))
		lever.set("lift", cage)
		lever.set("way", l[1])
		var knob := _box(b, Vector3(0.10, 0.12, 0.12), Vector3(-0.02, 0, 0), l[3])
		knob.name = "Look"
		lever.add_child(knob)
		cage.add_child(lever)
	# and a bell to call it at every stop
	for c: Array in [["CallMarket", 0, Vector3(half + 0.25, 0, half + 0.15)], ["CallDeck", 1, Vector3(half + 0.25, 0, -half - 0.2)], ["CallBridge", 2, Vector3(-half - 0.4, 0, -half + 0.55)]]:
		var at := Vector3(q.at[0], q.stops[c[1]], q.at[1]) + (c[2] as Vector3)
		var post := _handle(c[0], "lift_lever", Vector3(0.24, 1.3, 0.24), at + Vector3(0, 0.65, 0), true)
		post.set("lift", cage)
		post.set("calls_to", c[1])
		var look_at := _box(b, Vector3(0.10, 1.3, 0.10), Vector3.ZERO, STEEL)
		look_at.name = "Look"
		post.add_child(look_at)
		var button := _box(b, Vector3(0.18, 0.18, 0.18), Vector3(0, 0.58, 0), WARM)
		button.name = "Button"
		post.add_child(button)
		root.add_child(post)


static func _doors(b: SceneTree, root: Node3D) -> void:
	for d: Array in [["HoldDoor", &"hold", plan.hold_door, Vector3(-3.15, 0, 0), "A steel plate. You hear somebody laugh behind it. Come back after dark", Color(0.33, 0.20, 0.15)],
			["BridgeGate", &"bridge", plan.gate, Vector3(1.4, 0, 0), "The harbour boss only sees people the town knows. Do a job or two first", Color(0.80, 0.58, 0.16)]]:
		var q: Dictionary = d[2]
		var size := _v(q.size)
		var door := AnimatableBody3D.new()
		door.name = d[0]
		door.set_script(load("res://scripts/town_door.gd"))
		door.set("kind", d[1])
		door.set("opens_by", d[3])
		door.set("words", d[4])
		door.collision_layer = 1 | 8
		door.collision_mask = 0
		door.position = _v(q.at) + Vector3(0, size.y * 0.5, 0)
		var look := _box(b, size, Vector3.ZERO, d[5])
		look.name = "Look"
		door.add_child(look)
		door.add_child(b.call(&"box_shape", "Shape", size, Vector3.ZERO))
		root.add_child(door)


static func _berths(b: SceneTree, root: Node3D) -> void:
	var m := node("Mooring", Vector3.ZERO, "mooring")
	root.add_child(m)
	var bollards: Array[Vector3] = []
	var n := 0
	for title: String in ["Berth", "OwnBerth"]:
		var e: Dictionary = plan.berths[title]
		for part: float in [0.0, 0.27, 0.73, 1.0]: # none in the middle, where you step ashore
			n += 1
			var x := lerpf(e.edge[0] + 0.1, e.edge[1] - 0.1, part)
			var at := Vector3(x, plan.levels[0], e.z - 1.5)
			var post := _handle("Bollard%d" % n, "mooring_post", Vector3(0.36, 0.56, 0.36), at + Vector3(0, 0.28, 0), true)
			post.set("mooring", m)
			var look := _box(b, Vector3(0.26, 0.56, 0.26), Vector3.ZERO, Color(0.30, 0.24, 0.20))
			look.name = "Look"
			post.add_child(look)
			m.add_child(post)
			bollards.append(at + Vector3(0, 0.36, 0))
	m.set("bollards", bollards)
	var edges: Array[Vector3] = []
	for title: String in ["Berth", "OwnBerth"]:
		var e: Dictionary = plan.berths[title]
		edges.append(Vector3(e.edge[0], e.edge[1], e.z))
	m.set("edges", edges)
	var cleat := _handle("Cleat", "mooring_post", Vector3(0.70, 0.60, 0.60), Vector3.ZERO)
	(cleat.get_node("Shape") as Node3D).position.y = 0.25
	cleat.set("mooring", m)
	var coil: MeshInstance3D = b.call(&"shown", "rope_coil", "rope", "Coil")
	coil.position.y = 0.02
	coil.scale = Vector3.ONE * 0.75
	cleat.add_child(coil)
	m.add_child(cleat)
	for title: String in ["LineOne", "LineTwo"]:
		m.add_child(People.rope(b, title, "rope"))


static func place(_b: SceneTree, world: Node3D) -> void:
	var far := world.get_node_or_null(^"ContainerTown") as Node3D
	var town: Node3D = (load(HOME + "town.tscn") as PackedScene).instantiate()
	town.transform = far.transform
	world.remove_child(far) # the picture of it from afar. The real one is seen from everywhere now
	far.free()
	world.add_child(town)


static func _read(f: FileAccess, at: int, bytes: int) -> PackedByteArray:
	f.seek(at)
	return f.get_buffer(bytes)


static func _keep(r: Resource, path: String) -> Resource:
	if ResourceSaver.save(r, path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("could not save " + path)
	r.take_over_path(path)
	return r
