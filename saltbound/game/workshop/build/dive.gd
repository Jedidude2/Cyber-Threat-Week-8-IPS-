extends RefCounted
## Builds everything for diving: the ring that shows your air, what the water looks like from inside it, the torch, the
## air pump and its hose, lift bags and the heavy things on the sea bed. Called by build_scenes.gd, which is "b" here.

const Screen := preload("res://workshop/build/screen.gd")
const Lie := preload("res://workshop/build/loose.gd")
const Benches := preload("res://workshop/build/bench.gd")
const People := preload("res://workshop/build/people.gd")
const EVERYWHERE := AABB(Vector3(-5000, -100, -5000), Vector3(10000, 600, 10000))

## The heavy things on the sea bed. "solid" is the middle and the size of what you bump into, and "air" is how many bagfuls it takes.
const HEAVY: Dictionary[StringName, Dictionary] = {
	&"salvage_crate": {"title": "salvage crate", "size": Vector3(0.72, 0.50, 0.94), "density": 1.6, "air": 0.6, "bags": 1, "tie": Vector3(0, 0.25, 0),
		"holds": {&"metal": 2, &"wires": 2, &"glass": 2, &"cloth": 3}, "opening": "break the crate open"},
	&"strongbox": {"title": "strongbox", "size": Vector3(0.60, 0.46, 0.44), "density": 2.6, "air": 0.5, "bags": 1, "tie": Vector3(0, 0.27, 0),
		"holds": {&"old_coin": 9, &"gold_ring": 2, &"medal": 1}, "opening": "force the lock"},
	&"engine_block": {"title": "engine", "size": Vector3(0.42, 0.60, 0.88), "density": 3.0, "air": 1.5, "bags": 2, "tie": Vector3(0, 0.345, 0),
		"holds": {&"metal": 6, &"wires": 3}, "opening": "take the engine apart"},
	&"ships_anchor": {"title": "anchor", "size": Vector3(0.80, 0.20, 1.45), "density": 3.4, "air": 0.95, "bags": 1, "tie": Vector3(0, 0.08, -0.62),
		"holds": {&"metal": 5, &"rope": 3}, "opening": "cut the anchor up"},
}


static func paint(b: SceneTree) -> void:
	b.special("torch_beam", "torch_beam", {})
	b.special("torch_glare", "torch_glare", {})
	b.special("torch_specks", "torch_specks", {})
	b.special("torch_lens", "torch_lens", {})
	b.special("bubble", "bubble", {})
	b.special("air_hose", "surface", {"picture": b.tex("rope.png"), "tint": Color(1.0, 0.62, 0.14)})


## What make_icons.gd should draw. See bench.gd.
static func icons() -> Dictionary:
	return {
		"pump": ["res://scenes/pieces/pump.tscn", 30.0, 18.0, 0.0, 3.0],
		"head_torch": [[["torch_strap", "goods"], ["torch_lamp", "goods"], ["torch_lens", "torch_lens"]], 212.0, 22.0, 0.0, 4.0],
	}


static func make(b: SceneTree) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.06
	quad.material = b.paint["bubble"]
	b.keep(quad, "res://scenes/bits/air_bubble.res")
	lift_bag(b)
	for kind in HEAVY:
		heavy(b, kind)
	pump(b)


static func place(b: SceneTree, world: Node) -> void:
	var salvage := Node.new()
	salvage.name = "Salvage"
	salvage.set_script(load("res://scripts/salvage.gd"))
	world.add_child(salvage)


# ---------------------------------------------------------------- lift bags, and what they lift

static func lift_bag(b: SceneTree) -> void:
	var bag := Area3D.new()
	bag.name = "LiftBag"
	bag.collision_layer = 8
	bag.collision_mask = 0
	bag.monitoring = false
	bag.set_script(load("res://scripts/lift_bag.gd"))
	bag.add_child(b.shown("lift_ropes", "goods", "Ropes"))
	bag.add_child(b.shown("lift_bag", "goods", "Cloth"))
	bag.add_child(b.box_shape("Shape", Vector3(0.62, 0.95, 0.62), Vector3(0, 0.80, 0)))
	b.pack(bag, "res://scenes/bits/lift_bag.tscn")


static func heavy(b: SceneTree, kind: StringName) -> void:
	var d := HEAVY[kind]
	var c: RigidBody3D = Lie.thing(b, String(kind).to_pascal_case(), "heavy", d.size, d.density)
	c.set("title", d.title)
	c.set("opening", d.opening)
	var holds: Dictionary[StringName, int] = {}
	holds.assign(d.holds)
	c.set("holds", holds)
	c.add_child(b.shown(kind, "goods", "Look"))
	c.add_child(b.box_shape("Shape", d.size, Vector3.ZERO))
	c.add_child(lift(b, d.air, d.bags, d.tie))
	b.pack(c, "res://scenes/loose/%s.tscn" % kind)


## What makes a thing heavy: it takes this much air to raise it, in this many bags, tied on here. See lift.gd.
static func lift(b: SceneTree, air: float, bags: int, tie: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "Lift"
	n.set_script(load("res://scripts/lift.gd"))
	n.set("bagfuls", air)
	n.set("room", bags)
	n.set("tie", tie)
	n.add_child(People.rope(b, "Rope", "rope"))
	return n


# ---------------------------------------------------------------- the air pump

const PIVOT := Vector3(0, 0.80, -0.08) ## what its beam turns about


static func pump(b: SceneTree) -> void:
	var n := Benches.start("Pump", "air_pump", &"pump")
	Benches.show(b, n, "pump_wood", "goods", "Wood")
	Benches.show(b, n, "pump_iron", "goods", "Iron")
	Benches.show(b, n, "pump_beam", "goods", "Beam", PIVOT)
	for i in 2:
		var skin := Benches.show(b, n, "pump_skin", "goods", "Skin%d" % (i + 1), Vector3(0, 0.098, PIVOT.z + (-0.26 if i == 0 else 0.26)))
		skin.scale.y = 0.54
	Benches.show(b, n, "pump_needle", "goods", "Needle", Vector3(0.27, 0.755, -0.049))
	Benches.show(b, n, "hose_coil", "goods", "Coil", Vector3(-0.30, 0.66, -0.26))
	Benches.show(b, n, "mouthpiece", "goods", "Mouthpiece", Vector3(-0.375, 0.40, -0.14), Vector3(70, 20, 0))
	n.add_child(People.rope(b, "HoseOnDeck", "air_hose"))
	n.add_child(People.rope(b, "Hose", "air_hose"))
	n.add_child(People.rope(b, "HoseSeen", "air_hose"))
	Benches.solid(b, n, "Base", Vector3(0.80, 0.09, 0.80), Vector3(0, 0.045, -0.08))
	Benches.solid(b, n, "Frame", Vector3(0.34, 0.74, 0.76), Vector3(0, 0.46, -0.08))
	Benches.solid(b, n, "Tank", Vector3(0.24, 0.72, 0.24), Vector3(0.27, 0.45, -0.10))
	Benches.spot(b, n, &"bar", Vector3(0.98, 1.08, 1.20), Vector3(0, 0.56, 0.05)) # all of it. air_pump.gd tells the hose from the bar
	b.pack(n, "res://scenes/pieces/pump.tscn")


# ---------------------------------------------------------------- the head torch

## The light, which goes wherever your eyes go.
static func on_player(b: SceneTree, player: Node) -> void:
	var torch := Node3D.new()
	torch.name = "Torch"
	torch.set_script(load("res://scripts/head_torch.gd"))
	var light := SpotLight3D.new()
	light.name = "Light"
	light.light_color = Color(1.0, 0.86, 0.66)
	light.spot_angle_attenuation = 0.9
	light.spot_attenuation = 0.45
	light.light_volumetric_fog_energy = 0.0
	torch.add_child(light)
	var beam := MeshInstance3D.new()
	beam.name = "Beam"
	beam.mesh = b.keep(cone(9.0, 0.03, 3.1, 20), "res://scenes/bits/torch_beam.res")
	beam.material_override = b.paint["torch_beam"]
	torch.add_child(beam)
	var glare := MeshInstance3D.new()
	glare.name = "Glare"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	glare.mesh = quad
	glare.material_override = b.paint["torch_glare"]
	glare.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	torch.add_child(glare)
	var specks := MeshInstance3D.new()
	specks.name = "Specks"
	specks.mesh = load("res://workshop/build/sky.gd").strips([420], 21)
	specks.material_override = b.paint["torch_specks"]
	specks.custom_aabb = EVERYWHERE # the shader puts them round whoever looks
	torch.add_child(specks)
	for m: MeshInstance3D in [beam, glare, specks]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	player.get_node("Camera").add_child(torch)


## The strap and the lamp, on the head of the body that other people see. Body.dress() shows them.
static func on_body(b: SceneTree, body: Node3D) -> void:
	for build: String in ["A", "B"]:
		var bones := body.get_node(build) as Skeleton3D
		var head := bones.get_bone_global_rest(bones.find_bone("Head"))
		var skin := Skin.new()
		skin.add_named_bind("Head", head.affine_inverse())
		b.keep(skin, "res://scenes/people/torch_%s.res" % build.to_lower())
		for part: Array in [["head_torch", "torch_strap", "goods"], ["head_torch_lamp", "torch_lamp", "goods"], ["head_torch_lens", "torch_lens", "torch_lens"]]:
			var m := MeshInstance3D.new()
			m.name = part[0]
			m.mesh = b.keep(on_a_bone(b.model(part[1]), head.origin), "res://scenes/people/%s_%s.res" % [part[0], build.to_lower()])
			m.material_override = b.paint[part[2]]
			m.skin = skin
			m.skeleton = NodePath("..")
			m.visible = false
			bones.add_child(m)


## The same mesh, carried by one bone. "at" is where that bone is at rest.
static func on_a_bone(mesh: Mesh, at: Vector3) -> ArrayMesh:
	var parts := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
	var weights := PackedFloat32Array()
	for i in points.size():
		points[i] += at
		weights.append_array([1.0, 0.0, 0.0, 0.0])
	var bones := PackedInt32Array()
	bones.resize(points.size() * 4)
	parts[Mesh.ARRAY_VERTEX] = points
	parts[Mesh.ARRAY_BONES] = bones
	parts[Mesh.ARRAY_WEIGHTS] = weights
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return out


## An open cone along -z, this long, from one radius to another. v runs along it.
static func cone(long: float, from: float, to: float, sides: int) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	const FLOORS := 8
	for i in sides + 1:
		var a := TAU * i / sides
		var out := Vector3(cos(a), sin(a), 0.0)
		for k in FLOORS + 1:
			var v := float(k) / FLOORS
			s.set_normal((out + Vector3(0, 0, (to - from) / long)).normalized())
			s.set_uv(Vector2(float(i) / sides, v))
			s.add_vertex(out * lerpf(from, to, v) + Vector3(0, 0, -long * v))
	for i in sides:
		for k in FLOORS:
			var c := i * (FLOORS + 1) + k
			for j: int in [c, c + 1, c + FLOORS + 1, c + FLOORS + 1, c + 1, c + FLOORS + 2]:
				s.add_index(j)
	return s.commit()


# ---------------------------------------------------------------- on the screen


## What a diver sees over the picture.
static func on_screen(b: SceneTree, hud: Control) -> void:
	var dark: ColorRect = Screen.sheet("LastBreath", Color.WHITE)
	dark.set_script(load("res://scripts/last_breath.gd"))
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/last_breath.gdshader")
	dark.material = b.keep(paint, "res://materials/last_breath.tres")
	dark.visible = false
	hud.add_child(dark)
	hud.move_child(dark, hud.get_node("Hurt").get_index())
	var ring := Control.new()
	ring.name = "AirRing"
	ring.set_script(load("res://scripts/air_ring.gd"))
	ring.set_anchors_preset(Control.PRESET_CENTER)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(ring)
	hud.move_child(ring, hud.get_node("Sight").get_index())
