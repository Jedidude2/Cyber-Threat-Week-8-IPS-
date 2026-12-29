extends RefCounted
## Builds the shipwreck from what tools/make_wreck.py made: its meshes, what you bump into, and everything you can touch.

const FROM := "res://workshop/models/wreck.bin"
const PLAN := "res://workshop/models/wreck.json"
const HOME := "res://scenes/wreck/"
const Lie := preload("res://workshop/build/loose.gd")
const CENTRE := Vector3(150.0, 0.0, -78.0)

## Rooms, and how far off you can be before they stop being drawn, in metres. Nobody sees the inside from out there.
const ROOMS := {"engine": 45.0, "crew": 45.0, "lobby": 45.0, "bridge": 60.0, "hold": 70.0, "bow_in": 70.0, "stern_in": 60.0}
## The same for small things outside.
const OUTSIDE := {"stern_lamps": 95.0, "sea_things": 100.0, "sea_steel": 100.0}
## Pictures the furniture wears. Anything else wears the paint of the same name that the rest of the game has.
const THINGS: Array[String] = ["bed", "desk", "radio", "generator", "switchboard", "shelves", "tools", "stove", "stool", "compressor", "suitcase", "extinguisher", "army_crate"]
const SHARED: Array[String] = ["barrel_steel", "barrel_red", "crate_wood", "paint_teal", "paint_red", "paint_yellow", "boulder_a", "boulder_b", "boulder_c", "tyre"]

## What there is to find. The number of each kind.
const LOOT := {
	"LootLocker5": {&"rope": 2, &"wires": 1}, "LootLocker6": {&"cloth": 2, &"glass": 1}, "LootDesk": {&"glass": 1, &"bandage": 2},
	"LootLocker1": {&"cloth": 2, &"bandage": 1}, "LootLocker2": {&"cloth": 3, &"rope": 1}, "LootLocker3": {&"wires": 2, &"glass": 1}, "LootLocker4": {&"cloth": 2, &"plastic": 2},
	"LootBench": {&"plastic": 3, &"glass": 2}, "LootTools": {&"scrap": 4, &"wires": 2}, "LootLocker8": {&"rubber": 2, &"flippers": 1},
	"LootCrate1": {&"timber": 4, &"scrap": 3}, "LootCrate2": {&"scrap": 4, &"cloth": 2}, "LootCrate3": {&"rope": 3, &"timber": 4}, "LootCrate4": {&"metal": 2, &"scrap": 3},
	"LootLocker7": {&"lift_bag": 2, &"wetsuit": 1},
}

static var plan: Dictionary


static func make(b: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute(HOME)
	DirAccess.make_dir_recursive_absolute("res://scenes/loose")
	plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	_paint(b)
	var root := Node3D.new()
	root.name = "Wreck"
	root.set_script(load("res://scripts/wreck.gd"))
	var halves := {"": root}
	for half: String in ["stern", "bow"]:
		var n := Node3D.new()
		n.name = half.capitalize()
		n.transform = place_of(half)
		root.add_child(n)
		halves[half] = n
	_moving(halves)
	_meshes(b, halves)
	_gear(b, halves)
	_light(b, halves.stern)
	_marks(halves)
	b.call(&"pack", root, HOME + "wreck.tscn")


# ---------------------------------------------------------------- what moves, and what you can use

static func _at(from: Array) -> Vector3:
	return Vector3(from[0], from[1], from[2])


## An empty for every part that turns, standing at its hinge.
static func _moving(halves: Dictionary) -> void:
	for title: String in plan.hinges:
		var h: Dictionary = plan.hinges[title]
		var n := Node3D.new()
		n.name = title + "Part"
		n.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(h.turn)), _at(h.at))
		(halves[half_of("move_" + title)] as Node3D).add_child(n)
	for title: String in ["Fall", "Hatch"]:
		var n := Node3D.new()
		n.name = title
		(halves.stern as Node3D).add_child(n)
	(halves.stern as Node3D).get_node("Fall").set("transform", _leaning("FallBefore"))


static func _leaning(spot: String) -> Transform3D:
	var t: Array = plan.spots[spot].turn
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(t[0]), deg_to_rad(t[1]), deg_to_rad(t[2]))), _at(plan.spots[spot].at))


## Something to use, with the box that stands for it.
static func _thing(halves: Dictionary, spot: String, kind: StringName) -> Area3D:
	var q: Dictionary = plan.spots[spot]
	var a := Area3D.new()
	a.name = spot
	a.set_script(load("res://scripts/wreck_thing.gd"))
	a.set("kind", kind)
	a.collision_layer = 8
	a.collision_mask = 0
	a.monitoring = false
	a.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(q.get("turn", 0.0)) if spot.begins_with("Loot") else 0.0)), _at(q.mid))
	var s := CollisionShape3D.new()
	s.name = "UseShape"
	var box := BoxShape3D.new()
	box.size = _at(q.size)
	s.shape = box
	a.add_child(s)
	var home: Node3D = halves[q.get("half", "stern")]
	a.set("part", home.get_node_or_null(spot + "Part"))
	home.add_child(a)
	return a


static func _gear(b: SceneTree, halves: Dictionary) -> void:
	var root: Node3D = halves[""]
	var stern: Node3D = halves.stern
	for spot: String in LOOT:
		var a := _thing(halves, spot, &"locker")
		a.set("goods", LOOT[spot])
		a.set("swing", Vector3(0, 108, 0) if spot.begins_with("LootLocker") else Vector3(104, 0, 0))
	var engine := _thing(halves, "Generator", &"engine")
	engine.set("part", stern.get_node("CordPart"))
	engine.set("body", stern.get_node("GeneratorPart"))
	var plug := _thing(halves, "Junction", &"socket")
	plug.set("which", 0)
	plug.set("wants", &"wreck_plug")
	plug.set("part", stern.get_node("PlugInPart"))
	var lever := _thing(halves, "Breaker", &"switch")
	lever.set("which", 1)
	lever.set("swing", Vector3(0, 0, 100))
	(stern.get_node("BreakerPart") as Node3D).rotation_degrees.z = -50.0
	var fuse := _thing(halves, "FuseBox", &"socket")
	fuse.set("which", 2)
	fuse.set("wants", &"wreck_fuse")
	fuse.set("part", stern.get_node("FuseInPart"))
	_thing(halves, "Chart", &"plans").set("part", stern.get_node("PlansPart"))
	_thing(halves, "Torch", &"torch").set("part", stern.get_node("TorchPart"))
	_thing(halves, "Radio", &"radio")
	plan.spots["Lock"]["mid"] = [plan.spots.Door.at[0] + 0.72, plan.spots.Door.at[1] + 1.1, plan.spots.Door.at[2] + 0.06]
	plan.spots["Lock"]["size"] = [1.9, 2.0, 0.30]
	_thing(halves, "Lock", &"door").set("part", stern.get_node("DoorPart"))

	# the door is solid, and so is the piece of deck once it has come down
	for one: Array in [["DoorPart", Vector3(plan.spots.Door.wide, plan.spots.Door.high, 0.10), Vector3(plan.spots.Door.wide * 0.5, plan.spots.Door.high * 0.5, 0.0)], ["Fall", Vector3(2.7, 2.9, 0.30), Vector3.ZERO]]:
		var body := AnimatableBody3D.new()
		body.name = "Solid"
		body.sync_to_physics = false
		body.add_child(b.call(&"box_shape", "Box", one[1], one[2]))
		stern.get_node(one[0] as String).add_child(body)

	var ends := PackedFloat32Array()
	for s: Dictionary in plan.cable.stretches:
		ends.append(s.end)
	root.set("ends", ends)
	root.set("cable", float(plan.cable.length))
	var lamps := PackedVector4Array()
	for l: Dictionary in plan.lamps:
		lamps.append(Vector4(l.at[0], l.at[1], l.at[2], l.along))
	root.set("lamps", lamps)
	root.set("fallen", _leaning("FallAfter"))
	var paints: Array[ShaderMaterial] = []
	var every: Dictionary = b.get(&"paint")
	for title: String in every:
		if title.begins_with("wreck"):
			paints.append(every[title])
	root.set("paints", paints)
	var lie: Dictionary = plan.spots.Fuse
	root.set("fuse_at", Transform3D(Basis(Vector3.UP, deg_to_rad(lie.turn)), _at(lie.at)))

	_loose(b, "WreckFuse", "loose_fuse", Vector3(0.09, 0.09, 0.34), "fuse")
	var end := _loose(b, "WreckPlug", "loose_plug", Vector3(0.16, 0.16, 0.30), "plug")
	var p := (end.instantiate() as Node3D)
	p.name = "Plug"
	p.transform = stern.transform * Transform3D(Basis(Vector3.UP, deg_to_rad(-70.0)), _at(plan.spots.PlugRest.at) + Vector3(0, 0.06, 0))
	p.set("hook", _at(plan.spots.PlugHook.at) + Vector3(-0.04, 0, 0))
	p.set("freeze", true)
	root.add_child(p)


static func _loose(b: SceneTree, title: String, mesh: String, size: Vector3, called: String) -> PackedScene:
	var c: RigidBody3D = Lie.thing(b, title, title.to_snake_case(), size, 1.5)
	c.set("title", called)
	c.set("slows", 0.08)
	c.set("swims", true)
	var m := MeshInstance3D.new()
	m.name = "Look"
	m.mesh = load(HOME + mesh + "_steel.res")
	m.material_override = (b.get(&"paint") as Dictionary)["wreck_inside"]
	c.add_child(m)
	if title == "WreckPlug":
		var lead := MeshInstance3D.new()
		lead.name = "Lead"
		lead.material_override = m.material_override
		c.add_child(lead)
	c.add_child(b.call(&"box_shape", "Shape", size, Vector3.ZERO))
	return b.call(&"pack", c, "res://scenes/loose/%s.tscn" % title.to_snake_case())


## A glow round every lamp, and daylight falling through the holes over the hold.
static func _light(b: SceneTree, stern: Node3D) -> void:
	var paint: Dictionary = b.get(&"paint")
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	many.mesh = quad
	many.instance_count = plan.lamps.size()
	for i: int in plan.lamps.size():
		var l: Dictionary = plan.lamps[i]
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, _at(l.at)))
		many.set_instance_custom_data(i, Color(l.along, 0, 0))
	var glow := MultiMeshInstance3D.new()
	glow.name = "Glow"
	glow.multimesh = _keep(many, HOME + "glow.res")
	glow.material_override = paint["wreck_halo"]
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stern.add_child(glow)

	var down := (stern.transform.basis.inverse() * Vector3(0.10, -1.0, 0.05).normalized()) * 7.0
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	# x from and to, f from and to, how strong, and whether it waits for the hatch to open
	for h: Array in [[-2.22, -1.67, 30.5, 31.3, 0.7, 0.0], [0.48, 0.88, 30.27, 30.9, 0.7, 0.0], [1.58, 2.03, 31.07, 31.57, 0.65, 0.0], [-2.62, -2.27, 32.7, 33.4, 0.7, 0.0],
			[-0.82, -0.17, 32.2, 32.75, 0.65, 0.0], [-3.2, 3.2, 29.62, 29.95, 0.35, 0.0], [-3.2, 3.2, 25.3, 29.5, 0.45, 1.0]]:
		_beam(s, [Vector3(h[0], 8.3, -h[2]), Vector3(h[1], 8.3, -h[2]), Vector3(h[1], 8.3, -h[3]), Vector3(h[0], 8.3, -h[3])], down, h[4], h[5])
	# and one through the hole in the side of the mess, which shows the way out
	_beam(s, [Vector3(-5.35, 9.3, -14.05), Vector3(-5.35, 9.3, -15.75), Vector3(-5.25, 7.7, -15.75), Vector3(-5.25, 7.7, -14.05)], Vector3(3.9, -0.7, 0.9), 0.75, 0.0)
	var lights := Node3D.new()
	lights.name = "Lights"
	lights.set_script(load("res://scripts/wreck_lights.gd"))
	for i in 4:
		var l := OmniLight3D.new()
		l.name = "Light%d" % (i + 1)
		l.light_color = Color(1.0, 0.72, 0.36)
		l.light_energy = 0.0
		l.light_specular = 0.0 # that is how the ship's own paint knows to leave these out
		l.omni_range = 7.0
		l.omni_attenuation = 1.2
		l.visible = false
		lights.add_child(l)
	stern.add_child(lights)
	var beams := MeshInstance3D.new()
	beams.name = "Beams"
	beams.mesh = _keep(s.commit(), HOME + "beams.res")
	beams.material_override = paint["wreck_beam"]
	beams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beams.visibility_range_end = 60.0
	stern.add_child(beams)


## Light that comes in through an opening with four corners, and gets wider and weaker on its way.
static func _beam(s: SurfaceTool, c: Array[Vector3], way: Vector3, strong: float, waits: float) -> void:
	var mid := (c[0] + c[2]) * 0.5
	s.set_color(Color(strong, waits, 0.0))
	for i in 4:
		var p := c[i]
		var q := c[(i + 1) % 4]
		var p2 := mid + (p - mid) * 1.35 + way
		var q2 := mid + (q - mid) * 1.35 + way
		s.set_normal((q - p).cross(p2 - p).normalized())
		var wide := p.distance_to(q)
		for v: Array in [[p, Vector2(i, 0)], [q, Vector2(i + wide, 0)], [q2, Vector2(i + wide, 1)], [p, Vector2(i, 0)], [q2, Vector2(i + wide, 1)], [p2, Vector2(i, 1)]]:
			s.set_uv(v[1])
			s.add_vertex(v[0])


## Empties that other builders look for: TreasureSpot1 to 4, BellSpot, FishSpot1 to 5 and DangerSpot1 to 3.
static func _marks(halves: Dictionary) -> void:
	for spot: String in plan.spots:
		var group := ""
		for start: String in ["TreasureSpot", "BellSpot", "FishSpot", "DangerSpot"]:
			if spot.begins_with(start) and spot != "TreasureSpotCabin":
				group = start
		if group == "":
			continue
		var q: Dictionary = plan.spots[spot]
		var m := Marker3D.new()
		m.name = spot
		m.position = _at(q.at)
		m.set_meta(&"wide", float(q.get("wide", 0.5)))
		m.add_to_group(StringName(group.to_snake_case() + "s"), true)
		if q.get("world", false):
			m.position -= CENTRE
			(halves[""] as Node3D).add_child(m)
		else:
			(halves[q.get("half", "stern")] as Node3D).add_child(m)


static func place(_b: SceneTree, world: Node3D) -> void:
	var w: Node3D = (load(HOME + "wreck.tscn") as PackedScene).instantiate()
	w.position = CENTRE
	world.add_child(w)


static func place_of(half: String) -> Transform3D:
	var t: Array = plan.place[half].turn
	var m: Array = plan.place[half].move
	return Transform3D(Basis(Vector3(t[0], t[3], t[6]), Vector3(t[1], t[4], t[7]), Vector3(t[2], t[5], t[8])), Vector3(m[0], m[1], m[2]) - CENTRE)


## Which half a mesh hangs on. The bank and what lies on it belong to neither.
static func half_of(where: String) -> String:
	return "bow" if where.begins_with("bow") or where == "move_LootCrate4" else ("" if where.begins_with("sea") else "stern")


static func _indoors(where: String) -> bool:
	return ROOMS.has(where) or where.begins_with("move_") or where.begins_with("loose_")


static func _paint(b: SceneTree) -> void:
	var tex := func(title: String) -> Texture2D: return b.call(&"tex", title)
	var common := {"strokes": tex.call("sea.png"), "growth": tex.call("wreck_growth")}
	var steel := {"steel": tex.call("wreck_steel")}
	b.call(&"special", "wreck", "wreck", common.merged(steel))
	b.call(&"special", "wreck_inside", "wreck_inside", common.merged(steel))
	b.call(&"special", "wreck_name", "wreck_name", common.merged({"letters": tex.call("wreck_name")}))
	b.call(&"special", "wreck_pane", "wreck_pane", common)
	b.call(&"special", "wreck_glass", "wreck_glass", common.merged(steel))
	b.call(&"special", "wreck_daylight", "wreck_daylight", common.merged(steel))
	b.call(&"special", "wreck_weed", "wreck_weed", common)
	b.call(&"special", "wreck_lamp", "wreck_lamp", {})
	b.call(&"special", "wreck_halo", "wreck_halo", {})
	b.call(&"special", "wreck_beam", "wreck_beam", {"strokes": tex.call("sea.png")})
	for title: String in THINGS + SHARED:
		var picture: Texture2D = tex.call("wreck_" + title if title in THINGS else title)
		b.call(&"special", "wreck_%s_in" % title, "wreck_thing_inside", common.merged({"picture": picture}))
		if title in SHARED:
			b.call(&"special", "wreck_%s_out" % title, "wreck_thing", common.merged({"picture": picture}))


static func _paint_for(where: String, paint: String) -> String:
	match paint:
		"bank": return "sea_bed"
		"name", "glass", "daylight", "weed", "lamp": return "wreck_" + paint
		"glass_dark": return "wreck_pane"
	if paint.begins_with("thing_"):
		return "wreck_%s_%s" % [paint.trim_prefix("thing_"), "in" if _indoors(where) else "out"]
	return "wreck_inside" if _indoors(where) else "wreck"


static func _meshes(b: SceneTree, halves: Dictionary) -> void:
	var f := FileAccess.open(FROM, FileAccess.READ)
	assert(f.get_buffer(4).get_string_from_ascii() == "WREK")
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
		if (d.where as String).begins_with("sea"):
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for i in v.size():
				v[i] -= CENTRE
			arrays[Mesh.ARRAY_VERTEX] = v
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var title := "%s_%s" % [d.where, (d.paint as String).replace(":", "_")]
		var m := MeshInstance3D.new()
		m.name = title.to_pascal_case()
		m.mesh = _keep(mesh, HOME + title + ".res")
		m.material_override = (b.get(&"paint") as Dictionary)[_paint_for(d.where, d.paint)]
		m.visibility_range_end = 50.0 if (d.where as String).begins_with("move_") else float(ROOMS.get(d.where, OUTSIDE.get(d.where, 90.0 if d.paint == "weed" else 0.0)))
		if _indoors(d.where) or d.paint in ["glass", "glass_dark", "name", "bank", "lamp", "daylight", "weed"]:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var home: Node3D = halves[half_of(d.where)]
		if (d.where as String).begins_with("move_"):
			home = home.get_node((d.where as String).trim_prefix("move_") + "Part")
			m.transform = home.transform.affine_inverse()
		elif d.where == "loose_fall":
			home = home.get_node(^"Fall")
		elif d.where == "hatch":
			home = home.get_node(^"Hatch")
		elif (d.where as String).begins_with("loose_"):
			m.free() # it has a scene of its own
			continue
		home.add_child(m)
	for where: String in head.solids:
		var body := StaticBody3D.new()
		body.name = where.to_pascal_case() + "Solid"
		var d: Dictionary = head.solids[where]
		var n := 0
		for one: Dictionary in d.boxes:
			n += 1
			var box := BoxShape3D.new()
			box.size = Vector3(one.size[0], one.size[1], one.size[2])
			var s := CollisionShape3D.new()
			s.name = "Box%d" % n
			s.shape = box
			var t: Array = one.turn
			s.transform = Transform3D(Basis(Vector3(t[0], t[3], t[6]), Vector3(t[1], t[4], t[7]), Vector3(t[2], t[5], t[8])), Vector3(one.at[0], one.at[1], one.at[2]))
			body.add_child(s)
		if int(d.points) > 0:
			var faces := _read(f, start + int(d.tris), int(d.points) * 12).to_vector3_array()
			if where.begins_with("sea"):
				for i in faces.size():
					faces[i] -= CENTRE
			var sheet := ConcavePolygonShape3D.new()
			sheet.backface_collision = true
			sheet.set_faces(faces)
			var s := CollisionShape3D.new()
			s.name = "Sheet"
			s.shape = _keep(sheet, HOME + where + "_solid.res")
			body.add_child(s)
		(halves[half_of(where)] as Node3D).add_child(body)


static func _read(f: FileAccess, at: int, bytes: int) -> PackedByteArray:
	f.seek(at)
	return f.get_buffer(bytes)


static func _keep(r: Resource, path: String) -> Resource:
	if ResourceSaver.save(r, path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("could not save " + path)
	r.take_over_path(path)
	return r
