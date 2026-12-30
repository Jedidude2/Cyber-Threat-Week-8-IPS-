extends RefCounted
## Builds what a storm needs: the rope that ties things down, a mast to hold on to, and the node that throws everything about. And the
## supply run: the big water filter, the boat of the voice on the radio, and what is seen of it all in the town afterwards.
## Called by build_scenes.gd, which is "b" here.

const Pieces := preload("res://workshop/build/pieces.gd")
const Lie := preload("res://workshop/build/loose.gd")
const Bench := preload("res://workshop/build/bench.gd")
const Trophy := preload("res://workshop/build/trophy.gd")
const Bag := preload("res://workshop/build/bag.gd")
const MARKET := Vector3(-52.35, 0.9, 16.95) ## between the job board and Nan's stall, in the town's own frame
const OVER_THE_BERTH := Vector3(-27.0, 0.9, 25.45)


static func make(b: SceneTree) -> void:
	var rope := MultiMeshInstance3D.new()
	rope.name = "Lashing"
	rope.set_script(load("res://scripts/lash.gd"))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = load("res://scenes/bits/rope_bit.res")
	many.instance_count = 1
	rope.multimesh = many
	rope.material_override = b.paint["rope"]
	b.pack(rope, "res://scenes/jobs/lashing.tscn")
	filter(b)
	radio_boat(b)
	town_water(b)


# ---------------------------------------------------------------- the supply run

static func filter(b: SceneTree) -> void:
	var size := Vector3(0.60, 0.79, 1.04)
	var c := Lie.thing(b, "CargoFilter", "water_filter", size, 0.42)
	c.set("kind", &"cargo_filter")
	c.set("title", "filter")
	c.set("inside", "sand, charcoal and the town's hopes")
	c.set("slows", 0.52)
	c.set("heavy", true)
	c.set("rattle", &"knock")
	c.add_child(b.shown("filter_big", "scuffed", "Body"))
	for i in 2:
		var strap: MeshInstance3D = b.shown("filter_strap", "scuffed", "Strap%d" % (i + 1))
		strap.position = Vector3(0, 0.005, [-0.075, 0.135][i])
		strap.visible = false
		c.add_child(strap)
	c.add_child(b.box_shape("Shape", size, Vector3.ZERO))
	var reach := Pieces.use_spot(b, c, Vector3.ONE, Vector3.ZERO) # round it, so that you can reach down for it from a raft. See cargo.gd
	reach.collision_layer = 0
	var round := SphereShape3D.new()
	round.radius = 1.05
	(reach.get_node("Shape") as CollisionShape3D).shape = round
	c.add_child(reach)
	b.pack(c, "res://scenes/loose/cargo_filter.tscn")


static func radio_boat(b: SceneTree) -> void:
	var n := Node3D.new()
	n.name = "RadioBoat"
	n.set_script(load("res://scripts/radio_boat.gd"))
	var hull: MeshInstance3D = b.shown("dinghy", "boat_wood", "Hull")
	hull.transform = Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3(1.15, 1.05, 1.15)), Vector3(0, -0.20, 0))
	n.add_child(hull)
	var motor: MeshInstance3D = b.shown("outboard", "iron", "Motor")
	motor.position = Vector3(0, 0.42, 1.82)
	n.add_child(motor)
	var lamp := Node3D.new()
	lamp.name = "Lamp"
	lamp.position = Vector3(0.0, 1.95, -1.25)
	n.add_child(lamp)
	var pole: MeshInstance3D = b.shown("post_a", "wood", "Pole")
	pole.scale = Vector3(0.45, 0.62, 0.45)
	pole.position = Vector3(0, 0.12, 0)
	lamp.add_child(pole)
	var iron: MeshInstance3D = b.shown("lantern", "lantern", "Iron")
	iron.position = Vector3(0, -0.06, 0.18)
	lamp.add_child(iron)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(1.0, 0.45, 0.26)
	light.omni_range = 11.0
	light.light_energy = 1.5
	light.position = Vector3(0, 0.12, 0.34)
	lamp.add_child(light)
	b.pack(n, "res://scenes/jobs/radio_boat.tscn")


static func _still(n: Node3D, title: String, size: Vector3, at: Vector3, b: SceneTree) -> void:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(b.box_shape("Box", size, at))
	n.add_child(body)


static func _box(b: SceneTree, n: Node3D, title: String, paint: String, size: Vector3, at: Vector3, turned := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = title
	var shape := BoxMesh.new()
	shape.size = size
	m.mesh = shape
	m.material_override = b.paint[paint]
	m.position = at
	m.rotation_degrees = turned
	n.add_child(m)
	return m


static func _rod(b: SceneTree, n: Node3D, title: String, paint: String, radius: float, long: float, at: Vector3, turned := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = title
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = long
	shape.radial_segments = 10
	shape.rings = 1
	m.mesh = shape
	m.material_override = b.paint[paint]
	m.position = at
	m.rotation_degrees = turned
	n.add_child(m)
	return m


static func _words(n: Node3D, title: String, text: String, size: int, metres: float, at: Vector3, colour: Color, turned := 0.0) -> Label3D:
	var l := Trophy.words(title, size, metres, at)
	l.text = text
	l.modulate = colour
	l.rotation_degrees.y = turned
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.add_child(l)
	return l


## Everything here is measured from the middle of the town. The market's own side is +z.
static func town_water(b: SceneTree) -> void:
	var n := Node3D.new()
	n.name = "TownWater"
	n.set_script(load("res://scripts/town_water.gd"))
	# the filter at work
	var good := Node3D.new()
	good.name = "Good"
	good.position = MARKET
	n.add_child(good)
	for x: float in [-0.62, 0.02]:
		_box(b, good, "Block%d" % roundi(x * 100.0), "wood", Vector3(0.24, 0.34, 0.72), Vector3(x, 0.17, 0))
	var body: MeshInstance3D = b.shown("filter_big", "scuffed", "Body")
	body.position = Vector3(-0.30, 0.745, 0)
	body.rotation_degrees.y = 90.0
	good.add_child(body)
	_rod(b, good, "Riser", "iron", 0.045, 1.5, Vector3(-0.50, 1.85, -0.0))
	_rod(b, good, "Along", "iron", 0.038, 0.62, Vector3(0.52, 0.745, 0.0), Vector3(0, 0, 90))
	_rod(b, good, "Down", "iron", 0.034, 0.16, Vector3(0.82, 0.690, 0.0))
	_rod(b, good, "Water", "water", 0.017, 0.40, Vector3(0.82, 0.42, 0.0))
	var tub: MeshInstance3D = b.shown("tub", "scuffed", "Tub")
	tub.position = Vector3(0.82, 0.0, 0.02)
	good.add_child(tub)
	_rod(b, good, "Full", "water", 0.175, 0.02, Vector3(0.82, 0.255, 0.02))
	var tap := Marker3D.new()
	tap.name = "Tap"
	tap.position = Vector3(0.82, 0.6, 0.0)
	good.add_child(tap)
	_box(b, good, "Sheet", "wood", Vector3(1.86, 0.56, 0.03), Vector3(0.52, 1.62, -0.13))
	_words(good, "Words", "CLEAN WATER", 72, 0.135, Vector3(0.52, 1.62, -0.11), Color(0.95, 0.93, 0.86)).font_size = 60
	_still(good, "Solid", Vector3(1.75, 1.15, 0.85), Vector3(0.10, 0.57, 0.0), b)
	# and what is there if it never came
	var bad := Node3D.new()
	bad.name = "Bad"
	bad.position = MARKET
	n.add_child(bad)
	for x: float in [-0.62, 0.02]:
		_box(b, bad, "Block%d" % roundi(x * 100.0), "wood", Vector3(0.24, 0.34, 0.72), Vector3(x, 0.17, 0), Vector3(0, 6.0 if x > 0.0 else -11.0, 0))
	_rod(b, bad, "Riser", "iron", 0.045, 1.0, Vector3(-0.50, 2.05, 0.0))
	_rod(b, bad, "Rag", "fabric", 0.066, 0.12, Vector3(-0.50, 1.58, 0.0))
	var bucket: MeshInstance3D = b.shown("bucket", "bucket", "Bucket")
	bucket.position = Vector3(0.72, 0.36, 0.10)
	bucket.rotation_degrees = Vector3(180, 25, 0)
	bad.add_child(bucket)
	_box(b, bad, "Sheet", "crate_wood", Vector3(1.10, 0.62, 0.03), Vector3(0.40, 1.42, -0.05), Vector3(0, 0, 4))
	_words(bad, "Words", "NO WATER\n$2 a cup at Nan's\nask the raft why", 64, 0.150, Vector3(0.40, 1.42, -0.03), Color(0.50, 0.08, 0.04))
	_still(bad, "Solid", Vector3(1.0, 0.36, 0.75), Vector3(-0.30, 0.18, 0.0), b)
	# the board over your own berth, to be read from the water and from the market
	var berth := Node3D.new()
	berth.name = "Berth"
	berth.position = OVER_THE_BERTH
	n.add_child(berth)
	for side: float in [-1.0, 1.0]:
		_box(b, berth, "Post" + ("L" if side < 0.0 else "R"), "wood", Vector3(0.13, 2.75, 0.13), Vector3(side * 1.72, 1.375, 0))
	for i in 3:
		_box(b, berth, "Plank%d" % i, "container_teal", Vector3(3.72, 0.215, 0.05), Vector3(0.02 * (i - 1), 2.12 + i * 0.222, 0.0), Vector3(0, 0, [0.5, -0.4, 0.3][i]))
	var lamp: MeshInstance3D = b.shown("lantern", "lantern", "Lantern")
	lamp.position = Vector3(1.72, 2.76, 0)
	berth.add_child(lamp)
	_words(berth, "Front", "", 128, 0.42, Vector3(0, 2.34, 0.032), Color(0.97, 0.94, 0.84))
	_words(berth, "Back", "", 128, 0.42, Vector3(0, 2.34, -0.032), Color(0.97, 0.94, 0.84), 180.0)
	_still(berth, "Left", Vector3(0.16, 2.75, 0.16), Vector3(-1.72, 1.375, 0), b)
	_still(berth, "Right", Vector3(0.16, 2.75, 0.16), Vector3(1.72, 1.375, 0), b)
	b.pack(n, "res://scenes/jobs/town_water.tscn")


# ---------------------------------------------------------------- where it goes

static func on_raft(b: SceneTree, raft: Node3D) -> void:
	var hold := Area3D.new()
	hold.name = "MastHold"
	hold.set_script(load("res://scripts/mast_hold.gd"))
	hold.collision_layer = 0
	hold.collision_mask = 0
	hold.monitoring = false
	hold.position.y = 1.25
	hold.add_child(b.box_shape("Shape", Vector3(0.30, 1.7, 0.30), Vector3.ZERO))
	raft.add_child(hold)
	var boards := MeshInstance3D.new()
	boards.name = "DeckWater"
	boards.set_script(load("res://scripts/deck_water.gd"))
	boards.material_override = b.paint["deck_water"]
	raft.add_child(boards)
	boards.set("ship", raft)


static func on_screen(_b: SceneTree, hud: Control) -> void:
	var radio := Bag.part("Radio", "radio")
	radio.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(radio)
	hud.move_child(radio, hud.get_node("Sight").get_index()) # under the words, the bag and the book
	var wet := Bag.part("WetView", "wet_view")
	wet.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(wet)
	hud.move_child(wet, radio.get_index())


static func place(_b: SceneTree, world: Node3D) -> void:
	var deck := Node3D.new()
	deck.name = "StormDeck"
	deck.set_script(load("res://scripts/storm_deck.gd"))
	world.add_child(deck)
	var run := Node3D.new()
	run.name = "SupplyRun"
	run.set_script(load("res://scripts/supply_run.gd"))
	run.add_child((load("res://scenes/jobs/town_water.tscn") as PackedScene).instantiate())
	world.add_child(run)
