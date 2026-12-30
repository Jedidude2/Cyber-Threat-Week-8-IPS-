extends RefCounted
## Builds the job board, the landing that parcels go to, the cargo you carry, and the compass. Called by build_scenes.gd, which is "b" here.

const Lie := preload("res://workshop/build/loose.gd")
const Pieces := preload("res://workshop/build/pieces.gd")
const Bag := preload("res://workshop/build/bag.gd")
const Bench := preload("res://workshop/build/bench.gd")

## Every sort of cargo. looks: mesh, paint, where, turned, scale. The middle of the thing is at the origin.
const CARGO: Dictionary[String, Dictionary] = {
	"cups": {"title": "crate of tea cups", "inside": "tea cups", "size": Vector3(0.40, 0.35, 0.86), "density": 0.40, "slows": 0.16, "fragile": true, "rattle": "glass_rattle",
		"looks": [["crate_wood", "crate_wood", Vector3(0, -0.175, 0), Vector3.ZERO, 0.75]]},
	"stew": {"title": "pot of stew", "inside": "stew", "size": Vector3(0.44, 0.34, 0.44), "density": 0.55, "slows": 0.14, "fragile": true, "rattle": "splash_small",
		"looks": [["tub", "scuffed", Vector3(0, -0.17, 0), Vector3.ZERO, 1.0], ["tub_rope", "rope", Vector3(0, -0.17, 0), Vector3.ZERO, 1.0]]},
	"lamps": {"title": "box of lamp glass", "inside": "lamp glass", "size": Vector3(0.42, 0.36, 0.58), "density": 0.35, "slows": 0.12, "fragile": true, "rattle": "glass_rattle",
		"looks": [["crate_red", "crate_red", Vector3(0, -0.18, 0), Vector3.ZERO, 1.38]]},
	"tub": {"title": "tub of live crabs", "inside": "crabs", "size": Vector3(0.62, 0.42, 0.62), "density": 0.70, "slows": 0.54, "heavy": true,
		"looks": [["tub", "scuffed", Vector3(0, -0.21, 0), Vector3.ZERO, 1.40], ["tub_rope", "rope", Vector3(0, -0.21, 0), Vector3.ZERO, 1.40]]},
	"crate": {"title": "big crate", "inside": "something heavy", "size": Vector3(0.52, 0.46, 1.16), "density": 0.70, "slows": 0.56, "heavy": true,
		"looks": [["crate_wood", "crate_wood", Vector3(0, -0.23, 0), Vector3.ZERO, 1.0]]},
	"chest": {"title": "sea chest", "inside": "somebody's whole life", "size": Vector3(0.74, 0.50, 0.50), "density": 0.70, "slows": 0.55, "heavy": true,
		"looks": [["chest_box", "chest", Vector3(0, -0.25, 0), Vector3.ZERO, 1.0], ["chest_lid", "chest", Vector3(0, -0.25, 0), Vector3.ZERO, 1.0]]},
	"drum": {"title": "steel drum", "inside": "scrap", "size": Vector3(0.62, 0.62, 0.92), "density": 0.65, "slows": 0.58, "heavy": true,
		"looks": [["barrel_steel", "barrel_steel", Vector3(0, 0, -0.46), Vector3(90, 0, 0), 1.0]]},
	"sack": {"title": "heavy sack", "inside": "other people's things", "size": Vector3(0.50, 0.44, 0.50), "density": 0.75, "slows": 0.50, "heavy": true,
		"looks": [["sack_cloth", "fabric", Vector3(0, -0.22, 0), Vector3.ZERO, 1.3], ["sack_rope", "rope", Vector3(0, -0.22, 0), Vector3.ZERO, 1.3]]},
	"battery": {"title": "big battery", "inside": "acid and lead", "size": Vector3(0.62, 0.44, 0.60), "density": 0.75, "slows": 0.56, "heavy": true,
		"looks": [["cooler", "scuffed", Vector3(0, -0.22, 0), Vector3.ZERO, 1.2]]},
}


## A bowl of Nan's bait. It doesn't look any better from close up.
static func icons() -> Dictionary:
	return {
		"bait": [[["bowl", "goods"], _lying("bait_fish", Vector3(-0.026, 0.048, 0.004), Vector3(66, 25, 0), 1.7), _lying("bait_fish", Vector3(0.020, 0.052, -0.026), Vector3(74, 150, 20), 1.5),
			_lying("bait_crab", Vector3(0.026, 0.050, 0.026), Vector3(20, -35, 0), 1.6), _lying("bait_fish", Vector3(-0.008, 0.056, 0.036), Vector3(58, 95, -20), 1.4)], 24.0, 30.0, 0.0, 4.0],
	}


## The bait models hang on a hook, a good way under their own middle. This puts one of them down somewhere else.
static func _lying(what: String, at: Vector3, turned: Vector3, big: float) -> Array:
	return [what, "scuffed", at - Basis.from_euler(turned * PI / 180.0) * Vector3(0.013, -0.266, 0.0) * big, turned, big]


static func make(b: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute("res://scenes/jobs")
	b.special("note_paper", "surface", {"picture": b.tex("notes_pinned"), "hatching": 0.12})
	b.special("night_glow", "night_glow", {})
	b.special("job_glass_lit", "glass", {"burn": 1.0})
	b.special("job_glass_dark", "glass", {"burn": 0.0})
	board(b)
	landing(b)
	keeper(b)
	clues(b)
	night_sign(b)
	tied_buoy(b)
	for what in CARGO:
		cargo(b, what)


static func cargo(b: SceneTree, what: String) -> void:
	var d := CARGO[what]
	var c := Lie.thing(b, "Cargo" + what.to_pascal_case(), "cargo", d.size, d.density)
	c.set("kind", StringName("cargo_" + what))
	c.set("title", d.title)
	c.set("inside", d.inside)
	c.set("slows", d.slows)
	c.set("fragile", d.get("fragile", false))
	c.set("heavy", d.get("heavy", false))
	c.set("rattle", StringName(d.get("rattle", "knock")))
	for l: Array in d.looks:
		Bench.show(b, c, l[0], l[1], String(l[0]).to_pascal_case(), l[2], l[3], l[4])
	c.add_child(b.box_shape("Shape", d.size, Vector3.ZERO))
	var reach := Pieces.use_spot(b, c, Vector3.ONE, Vector3.ZERO) # round it, so that you can reach down for it from a raft
	reach.collision_layer = 0
	var round := SphereShape3D.new()
	round.radius = maxf(d.size.x, d.size.z) * 0.5 + 0.55
	(reach.get_node("Shape") as CollisionShape3D).shape = round
	c.add_child(reach)
	b.pack(c, "res://scenes/loose/cargo_%s.tscn" % what)


## A lantern that hangs somewhere for good. Its "Lit" part shows when it burns.
static func lantern(b: SceneTree, on: Node, title: String, at: Vector3, turned := Vector3.ZERO, big := 1.0) -> void:
	var iron := Bench.show(b, on, "lantern", "lantern", title, at, turned, big)
	for lit: bool in [false, true]:
		var glass: MeshInstance3D = b.shown("lantern_glass", "job_glass_lit" if lit else "job_glass_dark", "Lit" if lit else "Dark")
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glass.visible = not lit
		iron.add_child(glass)


## Its face looks along -z and its feet are at 0.
static func board(b: SceneTree) -> void:
	var n := StaticBody3D.new()
	n.name = "JobBoard"
	n.collision_layer = 1
	n.collision_mask = 0
	n.set_script(load("res://scripts/job_board.gd"))
	for i in 7:
		var one := Bench.show(b, n, "sawn_board", "wood", "Plank%d" % i, Vector3(0, 0.86 + i * 0.205, 0), Vector3(90, 0, 0))
		one.scale = Vector3(1.42 + 0.02 * sin(i * 2.6), 1.0, 0.97)
	for side: float in [-1.0, 1.0]:
		var post := Bench.show(b, n, "post_a", "wood", "Post" + ("Left" if side < 0.0 else "Right"), Vector3(side * 0.94, 2.62, 0.07))
		post.scale = Vector3(0.8, 0.6, 0.8)
	for i in 3:
		var tile := Bench.show(b, n, "sawn_board", "wood", "Roof%d" % i, Vector3(0, 2.56 - i * 0.055, -0.02 - i * 0.17), Vector3(-18, 0, 0))
		tile.scale = Vector3(1.66, 0.9, 0.95)
	var sheets: Array[Mesh] = []
	for i in 4:
		sheets.append(_sheet(i))
	n.set("sheets", sheets)
	for i in 3:
		var note := MeshInstance3D.new()
		note.name = "Note%d" % (i + 1)
		note.mesh = sheets[i]
		note.material_override = b.paint["note_paper"]
		note.position = Vector3([0.60, -0.02, -0.62][i], [1.50, 1.44, 1.52][i], -0.045)
		note.rotation_degrees = Vector3(0, 180, [3.0, -2.0, 4.0][i])
		n.add_child(note)
	var lamp := Bench.branch(n, "Lamp", Vector3(0, 2.32, -0.42))
	lantern(b, lamp, "Iron", Vector3(0, -0.26, 0))
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(1.0, 0.72, 0.42)
	light.omni_range = 4.0
	light.light_energy = 1.2
	light.position = Vector3(0, -0.2, -0.25)
	light.visible = false
	lamp.add_child(light)
	n.add_child(b.box_shape("Shape", Vector3(2.1, 2.5, 0.16), Vector3(0, 1.25, 0.03)))
	n.add_child(Pieces.use_spot(b, n, Vector3(2.2, 1.6, 0.34), Vector3(0, 1.5, 0.0)))
	b.pack(n, "res://scenes/jobs/job_board.tscn")


## A note seen from a few steps away: one of the four in notes_pinned.webp, side by side in the picture. Its foot curls up a little.
static func _sheet(which: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const DOWN := 5
	for i in DOWN + 1:
		var t := i / float(DOWN)
		for side in 2:
			st.set_uv(Vector2((which + side) * 0.25, t))
			st.set_normal(Vector3(0, 0, 1))
			st.set_color(Color(1, 1, 1))
			st.add_vertex(Vector3((side - 0.5) * 0.46, 0.30 - 0.60 * t, 0.055 * t * t * t))
	for i in DOWN:
		var a := i * 2
		for k: int in [a, a + 1, a + 2, a + 1, a + 3, a + 2]:
			st.add_index(k)
	st.generate_normals()
	return st.commit()


static func landing(b: SceneTree) -> void:
	var n := StaticBody3D.new()
	n.name = "Landing"
	n.collision_layer = 1
	n.collision_mask = 0
	n.set_script(load("res://scripts/landing.gd"))
	const DECK := 0.62
	for x: float in [-0.75, 0.75]:
		for z: float in [-0.75, 0.75]:
			Bench.show(b, n, "deck_a" if x * z > 0.0 else "deck_b", "wood", "Deck%s%s" % ["L" if x < 0.0 else "R", "F" if z < 0.0 else "B"], Vector3(x, DECK, z))
	for x: float in [-1.42, 1.42]:
		for z: float in [-1.42, 1.42]:
			var tall := 1.5 if z > 0.0 else 0.4
			var post := Bench.show(b, n, "post_a", "wood", "Post%s%s" % ["L" if x < 0.0 else "R", "F" if z < 0.0 else "B"], Vector3(x, DECK + tall, z))
			post.scale = Vector3(1.0, 3.2, 1.0)
			n.add_child(b.box_shape(String(post.name) + "Shape", Vector3(0.2, 13.0, 0.2), Vector3(x, DECK + tall - 6.5, z)))
	Bench.show(b, n, "flag", "flag", "Flag", Vector3(-1.42, DECK + 1.46, 1.42), Vector3(0, 0, 0), 0.9)
	lantern(b, n, "Lantern", Vector3(1.42, DECK + 1.36, 1.42), Vector3.ZERO, 1.3)
	var light := OmniLight3D.new()
	light.name = "Lamp"
	light.light_color = Color(1.0, 0.72, 0.42)
	light.omni_range = 7.0
	light.light_energy = 1.6
	light.position = Vector3(1.3, DECK + 1.6, 1.2)
	light.visible = false
	n.add_child(light)
	n.add_child(b.box_shape("DeckShape", Vector3(3.1, 0.2, 3.1), Vector3(0, DECK - 0.1, 0)))
	b.pack(n, "res://scenes/jobs/landing.tscn")


## Whoever waits for a parcel. See scripts/keeper.gd.
static func keeper(b: SceneTree) -> void:
	var n := Node3D.new()
	n.name = "Keeper"
	n.set_script(load("res://scripts/keeper.gd"))
	var body: Node3D = (load("res://scenes/body.tscn") as PackedScene).instantiate()
	body.name = "Body"
	n.add_child(body)
	b.pack(n, "res://scenes/jobs/keeper.tscn")


static func buoy(b: SceneTree, big := 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "Buoy"
	n.set_script(load("res://scripts/floater.gd"))
	n.set("drift", 0.12)
	n.set("spin", 0.0)
	n.add_child(b.shown("buoy", "buoy", "Look"))
	(n.get_node("Look") as Node3D).scale = Vector3.ONE * big
	return n


## A thing to look at and press the button on, that moves with what it is on.
static func use(b: SceneTree, of: Node, on: Node, size: Vector3, at: Vector3) -> void:
	on.add_child(Pieces.use_spot(b, of, size, at))


static func clues(b: SceneTree) -> void:
	for kind: String in ["sign", "bottle"]:
		var n := Node3D.new()
		n.name = "Clue"
		n.set_script(load("res://scripts/clue.gd"))
		n.set("kind", StringName(kind))
		if kind == "sign":
			var post := Bench.show(b, n, "post_a", "boat_wood", "Post", Vector3(0, 2.1, 0), Vector3(0, 20, 2.0))
			post.scale = Vector3(1.1, 3.2, 1.1)
			var turns := Bench.branch(n, "Turns", Vector3(0, 1.45, 0))
			var board := Bench.show(b, turns, "sawn_board", "wood", "Board", Vector3(0.12, 0.22, 0.13), Vector3(90, 0, -2))
			board.scale = Vector3(0.75, 1.0, 1.25)
			Bench.show(b, turns, "sign_arrow", "scuffed", "Arrow", Vector3(0.14, 0.22, 0.10), Vector3.ZERO, 1.25)
			var old := Bench.show(b, n, "sawn_board", "wood", "Old", Vector3(-0.05, 1.28, 0.12), Vector3(90, 0, 7))
			old.scale = Vector3(0.68, 1.0, 1.1)
			var solid := StaticBody3D.new()
			solid.name = "Solid"
			solid.add_child(b.box_shape("Shape", Vector3(0.24, 13.0, 0.24), Vector3(0, -4.4, 0)))
			n.add_child(solid)
			use(b, n, n, Vector3(1.6, 1.2, 1.2), Vector3(0, 1.5, 0))
		else:
			var floats := Node3D.new()
			floats.name = "Floats"
			floats.set_script(load("res://scripts/floater.gd"))
			floats.set("sits_at", 0.04)
			var glass: Node3D = b.shown("map_bottle", "map_glass", "Glass")
			var roll: Node3D = b.shown("map_roll", "fabric", "Roll")
			var cork: Node3D = b.shown("cork", "scuffed", "Cork")
			var look := Bench.branch(floats, "Look", Vector3(0.1, 0, 0), Vector3(0, 0, 64), 2.0)
			for part: Node3D in [roll, cork, glass]:
				look.add_child(part)
			n.add_child(floats)
			use(b, n, floats, Vector3(1.1, 0.9, 1.1), Vector3(0, 0.1, 0))
		b.pack(n, "res://scenes/jobs/clue_%s.tscn" % kind)
	var g := Node3D.new()
	g.name = "Clue"
	g.set_script(load("res://scripts/guide_gull.gd"))
	g.set("kind", &"gull")
	var on := buoy(b, 0.85)
	g.add_child(on)
	Bench.branch(on, "Perch", Vector3(0.05, 1.56, 0))
	use(b, g, on, Vector3(1.3, 2.0, 1.3), Vector3(0, 0.8, 0))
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
	b.pack(g, "res://scenes/jobs/clue_gull.tscn")


static func night_sign(b: SceneTree) -> void:
	var n := Node3D.new()
	n.name = "NightSign"
	n.set_script(load("res://scripts/night_sign.gd"))
	var on := buoy(b, 0.9)
	lantern(b, on, "Lantern", Vector3(0.05, 1.62, 0), Vector3(0, 0, 8), 1.4)
	n.add_child(on)
	use(b, n, on, Vector3(1.4, 2.2, 1.4), Vector3(0, 0.9, 0))
	var post := Node3D.new()
	post.name = "Post"
	post.visible = false
	Bench.show(b, post, "crate_wood", "crate_wood", "Box", Vector3.ZERO, Vector3(0, 30, 0), 0.8)
	lantern(b, post, "Lantern", Vector3(0, 0.37, 0), Vector3(0, 0, 0), 1.3)
	n.add_child(post)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(0.45, 1.0, 0.82)
	light.omni_range = 16.0
	light.position = Vector3(0, 1.8, 0)
	light.visible = false
	n.add_child(light)
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var disc := PlaneMesh.new()
	disc.size = Vector2(26, 26)
	disc.subdivide_width = 12
	disc.subdivide_depth = 12
	ring.mesh = disc
	ring.material_override = b.paint["night_glow"]
	ring.position = Vector3(-5.0, 0.12, -3.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(ring)
	b.pack(n, "res://scenes/jobs/night_sign.tscn")


static func tied_buoy(b: SceneTree) -> void:
	var n := Node3D.new()
	n.name = "TiedBuoy"
	n.set_script(load("res://scripts/tied_buoy.gd"))
	var on := buoy(b, 0.75)
	n.add_child(on)
	use(b, n, on, Vector3(2.6, 1.2, 1.6), Vector3(0.7, 0.3, 0))
	b.pack(n, "res://scenes/jobs/tied_buoy.tscn")


static func on_screen(_b: SceneTree, hud: Control) -> void:
	var strip := Bag.part("Compass", "compass")
	strip.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(strip)
	hud.move_child(strip, hud.get_node("Sight").get_index()) # under the words, the bag and the book
	var card := Bag.part("PaperCard", "paper_card")
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(card)
	hud.move_child(card, hud.get_node("Sight").get_index())
	var coins := Bag.part("PayDay", "pay_day")
	coins.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(coins) # over the bag, because you are talking to somebody when you are paid


static func place(_b: SceneTree, world: Node3D) -> void:
	var chart := Node.new()
	chart.name = "Chart"
	chart.set_script(load("res://scripts/chart.gd"))
	world.add_child(chart)
	world.add_child((load("res://scenes/jobs/job_board.tscn") as PackedScene).instantiate())
