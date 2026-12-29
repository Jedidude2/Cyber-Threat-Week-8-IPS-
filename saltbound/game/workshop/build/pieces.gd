extends RefCounted
## Builds the raft and everything you can add to it. Called by build_scenes.gd, which is "b" here.
##
## A piece is 1.5 metres square with its deck at height 0. Things that stand on one have their back at the -z edge.

const DECK := "res://scripts/%s.gd"


static func make(b: SceneTree) -> void:
	floor_piece(b)
	net(b)
	guard(b)
	still(b)
	locker(b)
	bunk(b)
	raft(b)


static func start(title: String, script := "") -> Node3D:
	var n := Node3D.new()
	n.name = title
	if script != "":
		n.set_script(load(DECK % script))
	return n


static func floor_piece(b: SceneTree) -> void:
	var n := start("Floor", "floor_piece")
	n.add_child(b.shown("deck_a", "wood", "Boards"))
	n.add_child(b.shown("deck_rope", "rope", "Lashings"))
	for z: float in [-0.4, 0.4]:
		var drum: Node3D = b.shown("barrel_blue", "barrel_blue", "DrumFront" if z < 0 else "DrumBack")
		drum.transform = Transform3D(Basis(Vector3.RIGHT, z) * Basis(Vector3.BACK, PI / 2), Vector3(0.0, -0.395, z))
		n.add_child(drum)
	b.pack(n, "res://scenes/pieces/floor.tscn")


static func net(b: SceneTree) -> void:
	var n := start("Net", "catch_net")
	n.set("kind", &"net")
	n.add_child(b.shown("net_wood", "wood", "Frame"))
	n.add_child(b.shown("net_rope", "rope", "Mesh"))
	n.add_child(use_spot(b, n, Vector3(1.36, 0.10, 1.36), Vector3.ZERO))
	b.pack(n, "res://scenes/pieces/net.tscn")


## Hangs on the +z edge of a piece.
static func guard(b: SceneTree) -> void:
	var n := start("Guard")
	for part: Array in [["guard_rope", "rope", "Rope", Vector3(0, 0, 0.75)], ["tyre", "tyre", "Tyre", Vector3(0, -0.40, 0.925)]]:
		var m: Node3D = b.shown(part[0], part[1], part[2])
		m.position = part[3]
		n.add_child(m)
	b.pack(n, "res://scenes/pieces/guard.tscn")


static func still(b: SceneTree) -> void:
	var n := start("Still", "still")
	n.set("kind", &"still")
	for part: Array in [["still_wood", "wood", "Frame"], ["still_rope", "rope", "Lashings"], ["still_basin", "scuffed", "Basin"], ["still_ribs", "scuffed", "Ribs"], ["still_cover", "clear", "Cover"]]:
		n.add_child(b.shown(part[0], part[1], part[2]))
	(n.get_node("Cover") as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bottles := start("Bottles")
	var water := start("Water")
	n.add_child(bottles)
	n.add_child(water)
	for i in 3:
		var at := Vector3(0.24 * (i - 1), 0.15, 0.055)
		for pair: Array in [[bottles, "bottle", "bottle"], [bottles, "bottle_cap", "scuffed"], [water, "bottle_water", "water"]]:
			var m: MeshInstance3D = b.shown(pair[1], pair[2], "%s%d" % [(pair[1] as String).to_pascal_case(), i + 1])
			m.position = at
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(pair[0] as Node3D).add_child(m)
	var solid := start("Solid")
	n.add_child(solid)
	solid.add_child(b.box_shape("Frame", Vector3(0.92, 0.70, 0.86), Vector3(0, 0.35, -0.29)))
	solid.add_child(b.box_shape("Cover", Vector3(0.44, 0.34, 0.44), Vector3(0, 0.87, -0.32)))
	n.add_child(use_spot(b, n, Vector3(1.0, 1.16, 0.96), Vector3(0, 0.58, -0.28)))
	b.pack(n, "res://scenes/pieces/still.tscn")


static func locker(b: SceneTree) -> void:
	var n := start("Locker", "locker")
	n.set("kind", &"locker")
	var m: Node3D = b.shown("crate_wood", "crate_wood", "Box")
	m.position.z = -0.45
	m.rotation_degrees.y = 90.0
	n.add_child(m)
	var solid := start("Solid")
	n.add_child(solid)
	solid.add_child(b.box_shape("Box", Vector3(1.17, 0.46, 0.53), Vector3(0, 0.23, -0.45)))
	n.add_child(use_spot(b, n, Vector3(1.23, 0.52, 0.59), Vector3(0, 0.25, -0.45)))
	b.pack(n, "res://scenes/pieces/locker.tscn")


static func bunk(b: SceneTree) -> void:
	var n := start("Bunk", "bunk")
	n.set("kind", &"bunk")
	n.add_child(b.shown("bunk_wood", "wood", "Frame"))
	n.add_child(b.shown("bunk_cloth", "fabric", "Bedding"))
	var solid := start("Solid")
	n.add_child(solid)
	solid.add_child(b.box_shape("Bed", Vector3(1.42, 0.36, 0.72), Vector3(0, 0.18, -0.365)))
	solid.add_child(b.box_shape("Head", Vector3(0.07, 0.56, 0.72), Vector3(-0.69, 0.28, -0.365)))
	n.add_child(use_spot(b, n, Vector3(1.48, 0.50, 0.78), Vector3(0, 0.25, -0.365)))
	b.pack(n, "res://scenes/pieces/bunk.tscn")


## A box to look at and press the button. It sticks out a little past the solid parts, so you find it first.
static func use_spot(b: SceneTree, of: Node, size: Vector3, at: Vector3) -> Area3D:
	var a := Area3D.new()
	a.name = "Use"
	a.collision_layer = 8
	a.collision_mask = 0
	a.monitoring = false
	a.set_script(load("res://scripts/use_spot.gd"))
	a.add_child(b.box_shape("Shape", size, at))
	a.set("of", of)
	return a


## Where everyone starts: four floor pieces and a mast.
static func raft(b: SceneTree) -> void:
	var ship := AnimatableBody3D.new()
	ship.name = "Raft"
	ship.set_script(load("res://scripts/ship.gd"))
	ship.sync_to_physics = false
	ship.collision_layer = 2
	ship.collision_mask = 0
	var deck := start("Deck", "deck")
	ship.add_child(deck)
	ship.set("deck", deck)
	var piece: PackedScene = load("res://scenes/pieces/floor.tscn")
	for cell: Vector2i in Deck.FIRST:
		var f: Node3D = piece.instantiate()
		f.name = "Floor%d" % (deck.get_child_count() + 1)
		f.position = Deck.centre_of(cell)
		deck.add_child(f)
	var rig := start("Mast")
	rig.add_child(b.shown("mast", "wood", "Pole"))
	rig.add_child(b.shown("mast_rope", "rope", "Ropes"))
	var flag: MeshInstance3D = b.shown("flag", "flag", "Flag")
	flag.position = Vector3(0.03, 3.05, 0)
	flag.rotation_degrees.y = -24
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	rig.add_child(flag)
	var lantern: Node3D = (load("res://scenes/props/lantern.tscn") as PackedScene).instantiate()
	lantern.position = Vector3(0.5, 1.975, 0.05)
	rig.add_child(lantern)
	ship.add_child(rig)
	var pole := CollisionShape3D.new()
	pole.name = "MastShape"
	var can := CylinderShape3D.new()
	can.radius = 0.075
	can.height = 3.0
	pole.shape = can
	pole.position.y = 1.5
	ship.add_child(pole)
	b.ask(&"on_raft", [b, ship])
	b.pack(ship, "res://scenes/raft.tscn")
