extends RefCounted
## Builds the boats you meet on a job, and what goes with them: the supply barge, the fishing boat that wants towing, a skiff, the
## raiders' launch, what people in trouble float on, the line, the pump and the flares. Called by build_scenes.gd, which is "b" here.
##
## The shapes come from tools/make_job_boats.py. The water is at height 0 on a boat and its bow points to -z.

const Traders := preload("res://workshop/build/traders.gd")
const Pieces := preload("res://workshop/build/pieces.gd")
const HOME := "res://scenes/jobs/"

const WEARS := {
	"scuffed": "scuffed", "paint": "boat_planks", "wood": "wood", "iron": "iron", "rope": "rope", "fabric": "fabric", "steel": "boat_steel",
	"red": "container_red", "teal": "container_teal", "yellow": "container_yellow", "water": "bilge", "lid": "sea_lid",
}


static func paint(b: SceneTree) -> void:
	b.special("sea_lid", "sea_lid", {})
	var lid := b.paint["sea_lid"] as ShaderMaterial
	lid.render_priority = -60 # just before the sea
	b.keep(lid, "res://materials/sea_lid.tres")
	b.special("bilge", "surface", {"picture": b.tex("scuffed"), "tint": Color(0.16, 0.40, 0.44), "hatching": 0.0, "shine": 0.3})


static func make(b: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute(HOME)
	supply_barge(b)
	workboat(b)
	b.pack(tow_end(b), HOME + "line_end.tscn")
	b.pack(tow_line(b), HOME + "tow_line.tscn")
	floats(b)
	castaway(b)
	flare(b)
	launch(b)
	skiff(b)
	lost_board(b)


# ---------------------------------------------------------------- what they have in common

static func boat(b: SceneTree, title: String, parts: Array, script := "adrift_boat") -> AnimatableBody3D:
	var n := AnimatableBody3D.new()
	n.name = title.to_pascal_case()
	n.set_script(load("res://scripts/%s.gd" % script))
	n.collision_layer = 2
	n.collision_mask = 1
	var deck := Node3D.new()
	deck.name = "Deck"
	deck.set_script(load("res://scripts/boat_deck.gd"))
	n.add_child(deck)
	n.set("deck", deck)
	n.set("title", title.replace("_", " "))
	for part: String in parts:
		n.add_child(b.shown("%s_%s" % [title, part], WEARS[part], part.to_pascal_case()))
	return n


static func lid(b: SceneTree, n: Node, mesh: String) -> void:
	var m: MeshInstance3D = b.shown(mesh, "sea_lid", "Lid")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(m)


## A solid box turned about more than one axis, in degrees.
static func slab(b: SceneTree, n: Node, title: String, size: Vector3, at: Vector3, turned: Vector3) -> void:
	var c: CollisionShape3D = b.box_shape(title, size, at)
	c.rotation = Vector3(deg_to_rad(turned.x), deg_to_rad(turned.y), deg_to_rad(turned.z))
	n.add_child(c)


static func rope(title: String) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = load("res://scenes/bits/rope_bit.res")
	many.instance_count = 1
	var line := MultiMeshInstance3D.new()
	line.name = title
	line.set_script(load("res://scripts/rope_line.gd"))
	line.multimesh = many
	line.top_level = true
	return line


## A place to look at and press the button, with a name of its own. See bench_spot.gd.
static func spot(b: SceneTree, of: Node, part: StringName, size: Vector3, at: Vector3) -> Area3D:
	var a: Area3D = Pieces.use_spot(b, of, size, at)
	a.set_script(load("res://scripts/bench_spot.gd"))
	a.set("of", of)
	a.set("part", part)
	a.name = String(part).to_pascal_case()
	return a


## The same for something that isn't a bench. See part_spot.gd.
static func part_spot(b: SceneTree, of: Node, part: StringName, size: Vector3, at: Vector3) -> Area3D:
	var a := spot(b, of, part, size, at)
	a.set_script(load("res://scripts/part_spot.gd"))
	a.set("of", of)
	a.set("part", part)
	a.name = String(part).to_pascal_case() + "Spot"
	return a


# ---------------------------------------------------------------- the supply barge

## 22 metres of rust with a hold you can climb down into. The right side is the low one, and you can walk up the ramp at the stern.
## In the hold, on the deck and in the wheelhouse are markers for whoever puts something there: Hold_1 to Hold_3, Deck_1, Wheel.
static func supply_barge(b: SceneTree) -> void:
	const DECK := 1.35
	const RIM := 2.235
	const FLOOR := 0.05
	var n := boat(b, "supply", ["steel", "red", "iron", "scuffed", "wood", "teal", "yellow"])
	n.name = "Barge"
	n.set("title", "supply barge")
	for one: Array in [["long", 22.4], ["wide", 7.4], ["deck_height", DECK], ["rim", DECK], ["kilos", 42000.0], ["tight", true], ["rest_lean", Vector2(-0.092, -0.022)],
			["bounce", 1.5], ["swing", 2.5], ["steady", 3.0], ["bow", Vector3(0, DECK + 0.3, -10.9)]]:
		n.set(one[0], one[1])
	Traders.block(n, "HullFront", [Vector3(3.70, DECK, -11.4), Vector3(3.70, 0.5, -10.75), Vector3(3.70, -0.9, -9.0), Vector3(3.70, DECK, -3.30), Vector3(3.70, -0.9, -3.30)])
	Traders.block(n, "HullBack", [Vector3(3.70, DECK, 11.0), Vector3(3.70, 0.0, 11.0), Vector3(3.70, -0.9, 9.6), Vector3(3.70, DECK, 4.70), Vector3(3.70, -0.9, 4.70)])
	for s: float in [-1.0, 1.0]:
		var which := "Left" if s < 0 else "Right"
		Traders.box(b, n, "Hull" + which, Vector3(1.42, DECK + 0.9, 8.0), Vector3(s * 2.99, (DECK - 0.9) / 2.0, 0.7))
		Traders.box(b, n, "Rim" + which, Vector3(0.20, RIM - FLOOR, 8.0), Vector3(s * 2.25, (RIM + FLOOR) / 2.0, 0.7))
	Traders.box(b, n, "RimFront", Vector3(4.7, RIM - FLOOR, 0.20), Vector3(0, (RIM + FLOOR) / 2.0, -3.25))
	Traders.box(b, n, "RimBack", Vector3(4.7, RIM - FLOOR, 0.20), Vector3(0, (RIM + FLOOR) / 2.0, 4.65))
	Traders.box(b, n, "Floor", Vector3(4.6, 0.95, 8.0), Vector3(0, FLOOR - 0.475, 0.7))
	Traders.box(b, n, "Covers", Vector3(4.78, 0.14, 5.92), Vector3(0, RIM + 0.07, -0.33))
	slab(b, n, "Thrown", Vector3(4.70, 0.10, 1.86), Vector3(-0.35, RIM + 0.545, 1.95), Vector3(24, 0, 3))
	for one: Array in [["Case1", Vector3(1.15, 0.95, 1.10), Vector3(-1.45, 0.52, -2.40), 4.0], ["Case2", Vector3(0.95, 0.62, 0.90), Vector3(-1.42, 1.31, -2.44), -9.0], ["Case3", Vector3(0.95, 0.70, 0.95), Vector3(-0.20, 0.40, -2.48), -3.0],
			["Case4", Vector3(0.98, 0.92, 1.10), Vector3(1.55, 0.51, 3.72), 2.0], ["Case5", Vector3(0.95, 0.72, 1.30), Vector3(-1.55, 0.41, 0.60), 7.0], ["Drums", Vector3(0.85, 0.90, 1.95), Vector3(1.56, 0.50, -0.55), 0.0],
			["Sacks", Vector3(1.0, 0.42, 0.95), Vector3(-1.30, 0.26, 2.25), 0.0], ["Teal", Vector3(2.44, 2.58, 6.12), Vector3(-2.42, DECK + 1.29, 7.92), 0.0], ["Yellow", Vector3(6.12, 2.58, 2.44), Vector3(-1.02, DECK + 1.31, -5.18), 7.0],
			["DeckCase1", Vector3(0.72, 0.52, 0.95), Vector3(2.75, DECK + 0.26, 8.3), -12.0], ["DeckCase2", Vector3(0.62, 0.44, 0.62), Vector3(2.95, DECK + 0.22, 7.0), 21.0]]:
		Traders.box(b, n, one[0], one[1], one[2], one[3])
	for z: float in [10.2, 4.9, -5.2, -10.2]:
		for s: float in [-1.0, 1.0]:
			Traders.box(b, n, "Post%d%s" % [roundi(z), "L" if s < 0 else "R"], Vector3(0.18, 0.34, 0.52), Vector3(s * 3.38, DECK + 0.17, z))
	# the wheelhouse, with a doorway at the back
	const TALL := 2.42
	Traders.box(b, n, "HouseLeft", Vector3(0.12, TALL, 2.8), Vector3(-1.30, DECK + TALL / 2.0, -9.15))
	Traders.box(b, n, "HouseRight", Vector3(0.12, TALL, 2.8), Vector3(1.70, DECK + TALL / 2.0, -9.15))
	Traders.box(b, n, "HouseFront", Vector3(3.0, TALL, 0.12), Vector3(0.2, DECK + TALL / 2.0, -10.55))
	Traders.box(b, n, "HouseBack1", Vector3(1.10, TALL, 0.12), Vector3(-0.75, DECK + TALL / 2.0, -7.75))
	Traders.box(b, n, "HouseBack2", Vector3(1.00, TALL, 0.12), Vector3(1.20, DECK + TALL / 2.0, -7.75))
	Traders.box(b, n, "HouseOver", Vector3(0.90, 0.38, 0.12), Vector3(0.25, DECK + TALL - 0.19, -7.75))
	Traders.box(b, n, "HouseRoof", Vector3(3.42, 0.12, 3.26), Vector3(0.2, DECK + TALL + 0.05, -9.15))
	Traders.box(b, n, "HouseBench", Vector3(2.5, 0.96, 0.55), Vector3(0.2, DECK + 0.48, -10.2))
	Traders.box(b, n, "HouseDoor", Vector3(0.86, 1.92, 0.05), Vector3(0.90, DECK + 1.0, -7.32), 118.0)
	slab(b, n, "Ramp", Vector3(3.12, 0.16, 3.42), Vector3(1.16, 0.30, 12.36), Vector3(35.6, 0, 0))
	var ladder := Node3D.new()
	ladder.name = "Ladder"
	ladder.set_script(load("res://scripts/boat_ladder.gd"))
	ladder.set("high", RIM - FLOOR)
	ladder.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, FLOOR, 4.50))
	n.add_child(ladder)
	var over := Node3D.new()
	over.name = "HoldLid"
	over.set_script(load("res://scripts/sea_lid.gd"))
	over.set("from", Vector3(-2.2, FLOOR, -3.2))
	over.set("to", Vector3(2.2, RIM - 0.05, 4.6))
	var flat := PlaneMesh.new()
	flat.size = Vector2(1, 1)
	over.set("mesh", b.keep(flat, "res://scenes/bits/sea_lid.res"))
	over.set("paint", b.paint["sea_lid"])
	n.add_child(over)
	for one: Array in [["Hold_1", Vector3(0.45, FLOOR, 1.7), 0.0], ["Hold_2", Vector3(0.2, FLOOR, -1.2), 0.0], ["Hold_3", Vector3(-0.2, FLOOR, 3.4), 0.0], ["Deck_1", Vector3(1.3, DECK, 7.2), 0.0], ["Deck_2", Vector3(3.0, DECK, 0.5), 90.0],
			["Wheel", Vector3(0.2, DECK, -9.3), 0.0], ["Bench", Vector3(0.6, DECK + 0.98, -10.2), 0.0]]:
		var m := Marker3D.new()
		m.name = one[0]
		m.position = one[1]
		m.rotation_degrees.y = one[2]
		n.add_child(m)
	b.pack(n, HOME + "barge.tscn")


# ---------------------------------------------------------------- the boat that wants towing

static func workboat(b: SceneTree) -> void:
	var n := boat(b, "workboat", ["scuffed", "paint", "wood", "iron"])
	n.set("title", "fishing boat")
	for one: Array in [["long", 6.6], ["wide", 2.45], ["deck_height", 0.16], ["rim", 0.80], ["kilos", 720.0], ["carries", 1150.0], ["sinks_by", 0.52], ["rest_lean", Vector2(0.035, 0.0)],
			["bounce", 3.6], ["swing", 3.0], ["bow", Vector3(0, 1.28, -2.36)], ["floor_low", 0.02], ["floor_high", 0.66], ["drags", 1.0]]:
		n.set(one[0], one[1])
	Traders.block(n, "Hull", [Vector3(0.94, 0.16, 3.36), Vector3(1.16, 0.16, 0.92), Vector3(1.02, 0.16, -0.66), Vector3(0.55, 0.16, -2.1), Vector3(0.03, 0.16, -3.2), Vector3(0.75, -0.85, 3.3), Vector3(0.85, -0.85, 0.9), Vector3(0.55, -0.85, -0.9), Vector3(0.03, -0.6, -2.9)]) # a bit deeper than it looks, or people swim under it by mistake
	Traders.block(n, "Bow", [Vector3(1.10, 0.76, -0.52), Vector3(0.74, 0.97, -1.98), Vector3(0.40, 1.12, -2.9), Vector3(0.03, 1.24, -3.68), Vector3(1.0, 0.0, -0.52), Vector3(0.5, 0.0, -2.0), Vector3(0.02, 0.0, -3.2)])
	for s: float in [-1.0, 1.0]:
		var which := "Left" if s < 0 else "Right"
		Traders.side(n, which + "Back", Vector3(s * 1.00, 0.0, 3.40), Vector3(s * 1.21, 0.0, 0.92), 0.86, 0.12)
		Traders.side(n, which + "Front", Vector3(s * 1.21, 0.0, 0.92), Vector3(s * 1.12, 0.0, -0.55), 0.88, 0.12)
	Traders.side(n, "Stern", Vector3(-1.0, 0.0, 3.38), Vector3(1.0, 0.0, 3.38), 0.88, 0.12)
	Traders.box(b, n, "Cabin", Vector3(1.66, 1.76, 1.50), Vector3(0, 1.05, -1.25))
	Traders.box(b, n, "Boxes", Vector3(0.52, 0.56, 0.74), Vector3(0.71, 0.44, 0.34))
	Traders.box(b, n, "Nets", Vector3(1.10, 0.34, 0.95), Vector3(-0.25, 0.30, 2.50))
	Traders.box(b, n, "Post", Vector3(0.14, 0.52, 0.14), Vector3(0, 1.22, -2.32))
	Traders.box(b, n, "Motor", Vector3(0.34, 0.60, 0.40), Vector3(0.42, 1.05, 3.55))
	lid(b, n, "workboat_lid_lid")
	var inside: MeshInstance3D = b.shown("workboat_in_water", "bilge", "Inside")
	inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inside.visible = false
	n.add_child(inside)
	n.set("inside", inside)
	var pump := pump_for(b, n)
	pump.position = Vector3(-0.78, 0.16, 0.55)
	pump.rotation_degrees.y = 180.0
	n.add_child(pump)
	var name_ := Label3D.new() # painted over the windows, where you can read it from the raft
	name_.name = "NameBoard"
	name_.font = load("res://assets/fonts/marker.woff2")
	name_.text = "Marjorie"
	name_.font_size = 64
	name_.pixel_size = 0.0034
	name_.outline_size = 0
	name_.modulate = Color(0.16, 0.24, 0.36)
	name_.double_sided = false
	name_.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	name_.position = Vector3(0, 1.745, -1.996)
	name_.rotation_degrees.y = 180.0
	n.add_child(name_)
	b.pack(n, HOME + "workboat.tscn")


static func pump_for(b: SceneTree, n: Node) -> Node3D:
	var pump := Node3D.new()
	pump.name = "Pump"
	pump.set_script(load("res://scripts/boat_pump.gd"))
	pump.set("boat", n)
	var bar := Node3D.new()
	bar.name = "Bar"
	bar.position.y = 0.96
	bar.add_child(b.shown("boat_pump_bar_scuffed", "scuffed", "Rod"))
	pump.add_child(bar)
	var gush := CPUParticles3D.new()
	gush.name = "Gush"
	gush.position = Vector3(0.28, 0.42, 0)
	gush.amount = 14
	gush.lifetime = 0.5
	gush.direction = Vector3(1, 0.1, 0)
	gush.spread = 9.0
	gush.initial_velocity_min = 1.1
	gush.initial_velocity_max = 1.7
	gush.gravity = Vector3(0, -8.5, 0)
	gush.scale_amount_min = 0.03
	gush.scale_amount_max = 0.06
	gush.mesh = load("res://scenes/bits/drops.res")
	gush.emitting = false
	gush.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pump.add_child(gush)
	pump.add_child(spot(b, pump, &"bar", Vector3(0.50, 1.10, 0.42), Vector3(0, 0.66, 0)))
	return pump


# ---------------------------------------------------------------- the line

static func tow_end(b: SceneTree) -> RigidBody3D:
	var c := RigidBody3D.new()
	c.name = "LineEnd"
	c.set_script(load("res://scripts/line_end.gd"))
	c.set("kind", &"line_end")
	c.set("title", "end of the line")
	c.set("size", Vector3(0.42, 0.16, 0.50))
	c.set("density", 0.5)
	c.set("slows", 0.12)
	c.set("swims", true)
	c.add_child(b.shown("line_end_rope", "rope", "Rope"))
	c.add_child(b.box_shape("Shape", Vector3(0.40, 0.14, 0.48), Vector3.ZERO))
	return c


static func tow_line(b: SceneTree) -> Node3D:
	var n := Node3D.new()
	n.name = "TowLine"
	n.set_script(load("res://scripts/tow_line.gd"))
	var coil := Node3D.new() # it hangs on the bow while nobody has it
	coil.name = "Coil"
	coil.add_child(b.shown("line_end_rope", "rope", "Rope"))
	n.add_child(coil)
	n.add_child(part_spot(b, n, &"coil", Vector3(1.9, 1.7, 1.9), Vector3(0, -0.25, -0.35)))
	var fast := Node3D.new()
	fast.name = "Fast"
	fast.visible = false
	fast.add_child(b.shown("line_fast_rope", "rope", "Turns"))
	n.add_child(fast)
	n.add_child(part_spot(b, n, &"fast", Vector3(0.62, 0.55, 0.62), Vector3.ZERO))
	n.add_child(rope("Rope"))
	return n


# ---------------------------------------------------------------- somebody adrift, and what on

static func floats(b: SceneTree) -> void:
	# a dinghy that lost its oars
	var d := boat(b, "dinghy", [])
	d.name = "FloatDinghy"
	var hull: MeshInstance3D = b.shown("dinghy", "boat_wood", "Hull")
	hull.transform = Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * 1.05), Vector3(0, -0.06, 0))
	d.add_child(hull)
	Traders.box(b, d, "Floor", Vector3(1.15, 0.7, 2.7), Vector3(0, -0.30, 0.05))
	for s: float in [-1.0, 1.0]:
		Traders.box(b, d, "Side" + ("Left" if s < 0 else "Right"), Vector3(0.10, 0.95, 2.7), Vector3(s * 0.62, 0.0, 0.05))
	var flat := MeshInstance3D.new()
	flat.name = "Lid"
	var cover := PlaneMesh.new()
	cover.size = Vector2(1.05, 2.5)
	flat.mesh = cover
	flat.material_override = b.paint["sea_lid"]
	flat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flat.position = Vector3(0, 0.40, 0.05)
	d.add_child(flat)
	finish_float(b, d, {"long": 3.2, "wide": 1.35, "deck_height": 0.05, "rim": 0.45, "kilos": 95.0}, Vector3(0, 0.03, 0.35), 0.0)
	# a door on two drums
	var r := boat(b, "drum_raft", ["rope", "wood"])
	r.name = "FloatDoor"
	for z: float in [-0.62, 0.62]:
		var drum: MeshInstance3D = b.shown("barrel_blue", "barrel_blue", "Drum%d" % (1 if z < 0 else 2))
		drum.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.12, z))
		r.add_child(drum)
	var door: MeshInstance3D = b.shown("door", "boat_planks", "Door")
	door.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.44, 0)) * Transform3D(Basis.IDENTITY, -door.get_aabb().get_center())
	r.add_child(door)
	Traders.box(b, r, "Top", Vector3(0.92, 0.42, 2.0), Vector3(0, 0.24, 0))
	finish_float(b, r, {"long": 2.05, "wide": 1.0, "deck_height": 0.45, "rim": 0.45, "kilos": 80.0}, Vector3(0.18, 0.03, 0.12), -90.0)
	# a skiff the wrong way up
	var u := boat(b, "upturned", ["scuffed", "paint", "wood"])
	u.name = "FloatUpturned"
	Traders.block(u, "Hull", [Vector3(0.62, 0.05, 1.95), Vector3(0.72, 0.05, 0.2), Vector3(0.45, 0.05, -1.4), Vector3(0.03, -0.1, -2.1), Vector3(0.45, 0.34, 1.9), Vector3(0.42, 0.42, 0.2), Vector3(0.2, 0.38, -1.0)])
	finish_float(b, u, {"long": 4.0, "wide": 1.45, "deck_height": 0.42, "rim": 0.42, "kilos": 130.0}, Vector3(0, -0.04, 1.78), 180.0)


## seat: where the feet of whoever sits on it would be, and which way they face, in degrees.
static func finish_float(b: SceneTree, n: Node3D, sizes: Dictionary, seat: Vector3, faces: float) -> void:
	for one: String in sizes:
		n.set(one, sizes[one])
	n.set("tight", true)
	n.set("swing", 3.0)
	n.set("bounce", 4.2)
	var m := Marker3D.new()
	m.name = "Seat"
	m.position = seat
	m.rotation_degrees.y = faces
	n.add_child(m)
	b.pack(n, HOME + String(n.name).to_snake_case() + ".tscn")


static func castaway(b: SceneTree) -> void:
	var n := Node3D.new()
	n.name = "Castaway"
	n.set_script(load("res://scripts/castaway.gd"))
	var body: Node3D = (load("res://scenes/body.tscn") as PackedScene).instantiate()
	body.name = "Body"
	n.add_child(body)
	var box := Node3D.new() # what they sit on aboard your raft
	box.name = "Box"
	box.add_child(b.shown("seat_box_wood", "wood", "Look"))
	n.add_child(box)
	var spot_: Area3D = Pieces.use_spot(b, n, Vector3(0.95, 1.5, 1.0), Vector3(0, 0.85, -0.12))
	spot_.name = "Spot"
	n.add_child(spot_)
	b.pack(n, HOME + "castaway.tscn")


static func flare(b: SceneTree) -> void:
	var n := Node3D.new()
	n.name = "Flare"
	n.set_script(load("res://scripts/flare.gd"))
	var ball := Node3D.new()
	ball.name = "Ball"
	var core := SphereMesh.new()
	core.radius = 0.16
	core.height = 0.32
	core.radial_segments = 8
	core.rings = 4
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.disable_fog = true
	white.albedo_color = Color(1.0, 0.86, 0.78)
	core.material = white
	var heart := MeshInstance3D.new()
	heart.name = "Heart"
	heart.mesh = core
	heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.add_child(heart)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.16, 0.30, 0.55, 1.0]) # solid in the middle, or a bright sky swallows it
	fade.colors = PackedColorArray([Color(1.0, 0.75, 0.62, 1.0), Color(1.0, 0.24, 0.14, 1.0), Color(0.96, 0.08, 0.06, 0.94), Color(0.92, 0.05, 0.05, 0.34), Color(0.9, 0.04, 0.05, 0.0)])
	var round_ := GradientTexture2D.new()
	round_.gradient = fade
	round_.fill = GradientTexture2D.FILL_RADIAL
	round_.fill_from = Vector2(0.5, 0.5)
	round_.fill_to = Vector2(0.5, 0.0)
	round_.width = 64
	round_.height = 64
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	red.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	red.billboard_keep_scale = true
	red.disable_fog = true
	red.albedo_texture = round_
	var sheet := QuadMesh.new()
	sheet.size = Vector2(3.4, 3.4)
	sheet.material = red
	var glow := MeshInstance3D.new()
	glow.name = "Glow"
	glow.mesh = sheet
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.add_child(glow)
	n.add_child(ball)
	var lamp := OmniLight3D.new()
	lamp.name = "Lamp"
	lamp.light_color = Color(1.0, 0.22, 0.14)
	lamp.omni_range = 80.0
	lamp.light_energy = 0.0
	lamp.shadow_enabled = false
	n.add_child(lamp)
	var smoke := CPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.amount = 26
	smoke.lifetime = 3.4
	smoke.local_coords = false
	smoke.direction = Vector3.DOWN
	smoke.spread = 25.0
	smoke.initial_velocity_min = 0.3
	smoke.initial_velocity_max = 1.2
	smoke.gravity = Vector3(0.6, 0.15, 0.2)
	smoke.scale_amount_min = 0.8
	smoke.scale_amount_max = 1.6
	smoke.color = Color(0.80, 0.30, 0.28)
	smoke.mesh = load("res://scenes/bits/smoke.res") if ResourceLoader.exists("res://scenes/bits/smoke.res") else load("res://scenes/bits/puff.res")
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(smoke)
	b.pack(n, HOME + "flare.tscn")


# ---------------------------------------------------------------- the raiders

static func launch(b: SceneTree) -> void:
	var n := boat(b, "launch", ["scuffed", "paint", "wood", "iron"], "rival_boat")
	n.set("title", "raiders")
	for one: Array in [["long", 5.4], ["wide", 1.95], ["deck_height", 0.12], ["rim", 0.64], ["kilos", 620.0], ["tight", true], ["bounce", 4.0], ["steady", 2.0], ["bow", Vector3(0, 0.95, -2.7)]]:
		n.set(one[0], one[1])
	Traders.block(n, "Hull", [Vector3(0.90, 0.12, 2.75), Vector3(0.92, 0.12, 0.8), Vector3(0.70, 0.12, -1.0), Vector3(0.03, 0.12, -2.7), Vector3(0.65, -0.7, 2.6), Vector3(0.65, -0.7, 0.4), Vector3(0.03, -0.5, -2.2)])
	for s: float in [-1.0, 1.0]:
		var which := "Left" if s < 0 else "Right"
		Traders.side(n, which + "Back", Vector3(s * 0.90, 0.0, 2.75), Vector3(s * 0.97, 0.0, 0.7), 0.68, 0.10)
		Traders.side(n, which + "Middle", Vector3(s * 0.97, 0.0, 0.7), Vector3(s * 0.74, 0.0, -1.1), 0.76, 0.10)
		Traders.side(n, which + "Front", Vector3(s * 0.74, 0.0, -1.1), Vector3(s * 0.10, 0.0, -2.9), 0.92, 0.10)
	Traders.side(n, "Stern", Vector3(-0.90, 0.0, 2.72), Vector3(0.90, 0.0, 2.72), 0.70, 0.12)
	lid(b, n, "launch_lid_lid")
	for one: Array in [["Front", Vector3(0.05, 0.10, -0.62)], ["Driver", Vector3(-0.05, 0.06, 1.14)]]:
		var body: Node3D = (load("res://scenes/body.tscn") as PackedScene).instantiate()
		body.name = one[0]
		body.position = one[1]
		n.add_child(body)
	n.add_child(wake(b, 1.95, 5.4))
	b.pack(n, HOME + "launch.tscn")


static func wake(_b: SceneTree, wide: float, long: float) -> MeshInstance3D:
	var foam := ShaderMaterial.new()
	foam.shader = load("res://shaders/wake.gdshader")
	foam.render_priority = 5 # after the water
	foam.set_shader_parameter("amount", 0.0)
	var m := MeshInstance3D.new()
	m.name = "Wake"
	m.mesh = load("res://scenes/bits/boat_wake.res")
	m.material_override = foam
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.scale = Vector3(wide / 3.5, 1.0, long / 10.3)
	return m


# ---------------------------------------------------------------- somebody who was here first

static func skiff(b: SceneTree) -> void:
	var n := boat(b, "skiff", ["scuffed", "paint", "wood"], "skiff")
	for one: Array in [["long", 4.1], ["wide", 1.55], ["deck_height", 0.08], ["rim", 0.48], ["kilos", 190.0], ["tight", true], ["bounce", 4.2], ["swing", 1.6], ["bow", Vector3(0, 0.72, -2.1)]]:
		n.set(one[0], one[1])
	Traders.block(n, "Hull", [Vector3(0.60, 0.08, 2.0), Vector3(0.70, 0.08, 0.3), Vector3(0.45, 0.08, -1.1), Vector3(0.03, 0.08, -1.9), Vector3(0.45, -0.7, 1.9), Vector3(0.5, -0.7, 0.2), Vector3(0.03, -0.5, -1.6)])
	for s: float in [-1.0, 1.0]:
		var which := "Left" if s < 0 else "Right"
		Traders.side(n, which + "Back", Vector3(s * 0.62, 0.0, 2.05), Vector3(s * 0.76, 0.0, 0.4), 0.50, 0.08)
		Traders.side(n, which + "Front", Vector3(s * 0.76, 0.0, 0.4), Vector3(s * 0.10, 0.0, -2.1), 0.64, 0.08)
	Traders.side(n, "Stern", Vector3(-0.62, 0.0, 2.05), Vector3(0.62, 0.0, 2.05), 0.50, 0.08)
	lid(b, n, "skiff_lid_lid")
	var body: Node3D = (load("res://scenes/body.tscn") as PackedScene).instantiate()
	body.name = "Them"
	body.position = Vector3(0, 0.0, 0.0)
	n.add_child(body)
	var spot_: Area3D = Pieces.use_spot(b, n, Vector3(0.9, 1.4, 0.9), Vector3(0, 0.75, 0))
	spot_.name = "Spot"
	n.add_child(spot_)
	var board: MeshInstance3D = b.shown("sketch_board_scuffed", "scuffed", "Board")
	board.visible = false
	n.add_child(board)
	b.pack(n, HOME + "skiff.tscn")


static func lost_board(b: SceneTree) -> void:
	var n := Node3D.new()
	n.name = "LostBoard"
	n.set_script(load("res://scripts/lost_board.gd"))
	n.add_child(b.shown("lost_board_scuffed", "scuffed", "Look"))
	n.add_child(Pieces.use_spot(b, n, Vector3(0.7, 0.8, 1.9), Vector3(0, 0.05, 0)))
	b.pack(n, HOME + "lost_board.tscn")
