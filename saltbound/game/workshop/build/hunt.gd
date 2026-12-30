extends RefCounted
## Builds the animals with a name, what they leave behind, what draws them out and what is left of them. Called by build_scenes.gd,
## which is "b" here. The animals come from tools/make_hunt.py.

const Lie := preload("res://workshop/build/loose.gd")
const Pieces := preload("res://workshop/build/pieces.gd")
const Bench := preload("res://workshop/build/bench.gd")
const Danger := preload("res://workshop/build/danger.gd")
const People := preload("res://workshop/build/people.gd")
const Shark := preload("res://workshop/build/shark.gd")
const JOBS := "res://scenes/jobs/"
const LOOSE := "res://scenes/loose/"


static func make(b: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute(JOBS)
	DirAccess.make_dir_recursive_absolute(LOOSE)
	for title: String in ["wake_rags", "wake_carpenter", "froth"]: # each has its own, because the scripts turn the dials
		b.special(title, "wake", {})
		b.paint[title].render_priority = 5 # after the water
	b.special("slick", "slick", {})
	b.paint["slick"].render_priority = 4
	b.keep(Shark.wake_mesh(), "res://scenes/bits/beast_wake.res")
	b.keep(sheet(), "res://scenes/bits/slick.res")
	slicks(b)
	boil(b)
	drag_float(b)
	old_rags(b)
	carpenter(b)
	lamplighter(b)
	signs(b)
	baits(b)
	trophies(b)


static func place(_b: SceneTree, world: Node3D) -> void:
	for title: String in ["Tales", "NightThieves"]:
		var n := Node.new()
		n.name = title
		n.set_script(load("res://scripts/%s.gd" % title.to_snake_case()))
		world.add_child(n)


# ---------------------------------------------------------------- the animals

static func old_rags(b: SceneTree) -> void:
	var s := shark(b, "OldRags", "old_rags", "wake_rags", 0.50)
	s.set("kind", &"tiger_shark")
	s.set("called", "Old Rags")
	s.set("grit", 6)
	s.set("rides", 0.44) # her back just under the surface, and the rags and the iron well above it
	s.set("fin_top", 0.86)
	s.set("handle", Vector3(0.16, 0.56, 0.22))
	s.add_child(worn(b, "old_rags", "old_rags_worn", "WornIron"))
	b.pack(s, JOBS + "old_rags.tscn")


static func carpenter(b: SceneTree) -> void:
	var s := shark(b, "Carpenter", "carpenter", "wake_carpenter", 0.46)
	s.set("kind", &"hammerhead")
	s.set("called", "The Carpenter")
	s.set("grit", 5)
	s.set("rides", 0.78) # the notch in his fin is above the water
	s.set("fin_top", 1.36)
	s.set("handle", Vector3(0.0, 0.84, -0.70))
	s.add_child(worn(b, "carpenter", "carpenter_worn", "WornSpines"))
	var tag := worn(b, "carpenter", "carpenter_tag", "WornTag")
	tag.visible = false # until somebody puts it there
	s.add_child(tag)
	b.pack(s, JOBS + "carpenter.tscn")


## Something that is stuck in one of them. It has the same shader, so it bends with the skin round it.
static func worn(b: SceneTree, animal: String, mesh: String, title: String) -> MeshInstance3D:
	if not b.paint.has(animal + "_worn"):
		var m: ShaderMaterial = (b.paint[animal] as ShaderMaterial).duplicate()
		m.set_shader_parameter("picture", b.tex("beast_worn"))
		m.set_shader_parameter("shine", 0.5)
		b.paint[animal + "_worn"] = b.keep(m, "res://materials/%s_worn.tres" % animal)
	var n: MeshInstance3D = b.shown(mesh, animal + "_worn", title)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-1.2, -1.0, -2.6), Vector3(2.4, 2.6, 5.4))
	return n


static func shark(b: SceneTree, title: String, drawn: String, foam: String, thick: float) -> Node3D:
	var d: Dictionary = Danger.numbers(drawn)
	var s: Node3D = Danger.thing(title, title.to_snake_case())
	s.set("mouth", Vector3(d.mouth[0], d.mouth[1], d.mouth[2]))
	s.set("nose_at", d.nose)
	s.set("tail_at", d.long + d.nose)
	s.set("thick", thick)
	s.add_child(Danger.body(b, drawn))
	var wake := MeshInstance3D.new()
	wake.name = "Wake"
	wake.mesh = load("res://scenes/bits/beast_wake.res")
	wake.material_override = b.paint[foam]
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake.position.z = -0.42
	wake.scale = Vector3(1.4, 1.0, 1.4)
	s.add_child(wake)
	return s


## His body is a LiveFish that his script puts in. The spoon hangs in the corner of his mouth.
static func lamplighter(b: SceneTree) -> void:
	var s: Node3D = Danger.thing("Lamplighter", "lamplighter")
	s.set("kind", &"barracuda")
	s.set("called", "The Lamplighter")
	s.set("mouth", Vector3(0, -0.03, -0.86))
	s.set("nose_at", -1.0)
	s.set("tail_at", 1.0)
	s.set("thick", 0.16)
	s.set("grit", 7)
	s.set("rides", 0.45)
	s.set("fin_top", 0.22)
	s.set("handle", Vector3(0, 0, -0.2))
	var body := MeshInstance3D.new() # its dials are what the script turns, and the fish is drawn by itself
	body.name = "Body"
	body.material_override = b.paint["tiger_shark"]
	s.add_child(body)
	var spoon: Node3D = Bench.branch(s, "Spoon", Vector3(0.09, -0.07, -0.80))
	Bench.show(b, spoon, "spoon_bent", "scuffed", "Silver", Vector3(0, -0.29, 0), Vector3(-90, 0, 0), 2.0) # a ladle, by its size. It hangs from its ring
	var shine := glint(b, 0.45)
	shine.position.y = -0.30
	spoon.add_child(shine)
	b.pack(s, JOBS + "lamplighter.tscn")


static func glint(b: SceneTree, wide: float) -> MeshInstance3D:
	var g: MeshInstance3D = load("res://workshop/build/treasure.gd").glint(b, wide)
	g.name = "Glint"
	return g


# ---------------------------------------------------------------- on and in the water

## One metre square, cut up so that it can lie on the waves.
static func sheet() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 8
	for z in N + 1:
		for x in N + 1:
			s.set_normal(Vector3.UP)
			s.set_uv(Vector2(x, z) / N)
			s.add_vertex(Vector3(float(x) / N - 0.5, 0.0, float(z) / N - 0.5))
	for z in N:
		for x in N:
			var a := z * (N + 1) + x
			for k: int in [a, a + 1, a + N + 1, a + N + 1, a + 1, a + N + 2]:
				s.add_index(k)
	return s.commit()


static func slick(b: SceneTree, title: String, wide: float, colour: Color, flat := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = title
	m.mesh = load("res://scenes/bits/slick.res")
	m.material_override = b.paint["slick"]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3(-0.6, -2, -0.6), Vector3(1.2, 4, 1.2))
	m.set_script(load("res://scripts/slick.gd"))
	m.set("wide", wide)
	m.set("colour", colour)
	m.set("flat", flat)
	return m


static func slicks(b: SceneTree) -> void:
	b.pack(slick(b, "Slick", 3.0, Color(0.16, 0.13, 0.10, 0.62)), JOBS + "slick.tscn")
	b.pack(slick(b, "Stain", 0.7, Color(0.12, 0.09, 0.07, 0.80), true), JOBS + "stain.tscn")


static func boil(b: SceneTree) -> void:
	var n: Node3D = Danger.thing("Boil", "boil")
	var up := CPUParticles3D.new()
	up.name = "Bubbles"
	up.emitting = false
	up.amount = 70
	up.lifetime = 1.4
	up.position.y = -3.4
	up.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	up.emission_sphere_radius = 1.0
	up.direction = Vector3.UP
	up.spread = 14.0
	up.gravity = Vector3(0, 1.4, 0)
	up.initial_velocity_min = 1.2
	up.initial_velocity_max = 2.4
	up.scale_amount_min = 0.5
	up.scale_amount_max = 1.8
	up.mesh = load("res://scenes/bits/air_bubble.res")
	n.add_child(up)
	var froth := MeshInstance3D.new()
	froth.name = "Froth"
	froth.mesh = load("res://scenes/bits/beast_wake.res")
	froth.material_override = b.paint["froth"]
	froth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(froth)
	b.pack(n, JOBS + "boil.tscn")


static func drag_float(b: SceneTree) -> void:
	var n: Node3D = Danger.thing("DragFloat", "drag_float")
	n.add_child(People.rope(b, "Line", "rope"))
	var body: Node3D = Bench.branch(n, "Float")
	Bench.show(b, body, "buoy", "buoy", "Ball", Vector3(0, -0.14, 0), Vector3.ZERO, 0.42)
	b.pack(n, JOBS + "drag_float.tscn")


# ---------------------------------------------------------------- what they leave behind

static func left_behind(b: SceneTree, title: String, called: String, options: Dictionary, spot: Vector3) -> Node3D:
	var n: Node3D = Danger.thing("Sign" + title.to_pascal_case(), "hunt_sign")
	n.set("title", called)
	for k: String in options:
		n.set(k, options[k])
	n.add_child(Pieces.use_spot(b, n, spot, Vector3(0, spot.y * 0.5 - 0.15, 0)))
	return n


static func signs(b: SceneTree) -> void:
	var n := left_behind(b, "board", "chewed board", {"draft": 0.0}, Vector3(1.5, 0.6, 1.5))
	Bench.show(b, n, "deck_bitten_1", "wood", "Boards", Vector3.ZERO, Vector3.ZERO, 0.8)
	b.pack(n, JOBS + "sign_board.tscn")
	n = left_behind(b, "buoy", "bitten buoy", {"draft": 0.1}, Vector3(0.8, 1.2, 0.8))
	Bench.show(b, n, "buoy_bitten", "scuffed", "Buoy", Vector3(0, 0.0, 0), Vector3(0, 0, 16))
	b.pack(n, JOBS + "sign_buoy.tscn")
	n = left_behind(b, "turtle", "turtle", {"draft": 0.0, "swims": 0.55}, Vector3(1.4, 1.0, 1.6))
	Bench.show(b, n, "turtle", "scuffed", "Turtle")
	b.pack(n, JOBS + "sign_turtle.tscn")
	n = left_behind(b, "lure", "bitten lure", {"draft": 0.0}, Vector3(0.7, 0.6, 0.7))
	Bench.show(b, n, "lure_bitten", "scuffed", "Lure", Vector3.ZERO, Vector3(0, 0, 64), 1.25)
	b.pack(n, JOBS + "sign_lure.tscn")
	n = left_behind(b, "lamp", "broken lamp", {"draft": 0.05}, Vector3(0.7, 0.8, 0.7))
	Bench.show(b, n, "lantern", "lantern", "Lamp", Vector3.ZERO, Vector3(0, 0, 70), 1.3)
	b.pack(n, JOBS + "sign_lamp.tscn")
	n = left_behind(b, "shoal", "shoal", {"draft": 1.5, "turns": 1.6}, Vector3(1.8, 1.8, 1.8))
	for i in 12:
		var a := i * 2.4
		Bench.show(b, n, "fish_trevally", "fish_trevally", "Fish%d" % i, Vector3(cos(a) * (0.2 + i * 0.045), sin(i * 1.7) * 0.35, sin(a) * (0.2 + i * 0.045)), Vector3(0, -rad_to_deg(a), 0), 0.6)
	b.pack(n, JOBS + "sign_shoal.tscn")
	n = left_behind(b, "dent", "dent in the sand", {"floats": false, "draft": 0.02}, Vector3(1.6, 0.6, 1.6))
	Bench.show(b, n, "hammer_dent", "fabric", "Print")
	b.pack(n, JOBS + "sign_dent.tscn")
	n = left_behind(b, "spines", "ray spines", {"floats": false, "draft": 0.02}, Vector3(1.2, 0.6, 1.2))
	for i in 4:
		Bench.show(b, n, "ray_spine", "scuffed", "Spine%d" % i, Vector3(0.12 * i - 0.2, 0.02, 0.1 * sin(i * 2.0)), Vector3([12.0, 78.0, 30.0, 84.0][i], i * 70.0, [18.0, 0.0, -30.0, 0.0][i]), 1.5)
	b.pack(n, JOBS + "sign_spines.tscn")
	n = left_behind(b, "ray", "ray", {"floats": false, "draft": 0.0}, Vector3(1.0, 0.6, 1.0))
	var ray: MeshInstance3D = Danger.body(b, "stingray")
	ray.position.y = -0.02
	n.add_child(ray)
	b.pack(n, JOBS + "sign_ray.tscn")


# ---------------------------------------------------------------- what draws them out

static func bait(b: SceneTree, title: String, called: String, what: String, size: Vector3, density: float) -> RigidBody3D:
	var c: RigidBody3D = Lie.thing(b, title, "beast_bait", size, density)
	c.set("title", called)
	c.set("what", StringName(what))
	c.set("slows", 0.1)
	c.add_child(b.box_shape("Shape", size, Vector3.ZERO))
	return c


static func baits(b: SceneTree) -> void:
	var c := bait(b, "BaitTub", "tub of old fish", "tub", Vector3(0.44, 0.34, 0.44), 0.5)
	Bench.show(b, c, "tub", "scuffed", "Tub", Vector3(0, -0.17, 0))
	Bench.show(b, c, "tub_rope", "rope", "Rope", Vector3(0, -0.17, 0))
	for i in 3:
		Bench.show(b, c, "fish_trevally", "fish_trevally", "Fish%d" % i, Vector3([0.03, -0.05, 0.02][i], 0.10, [-0.03, 0.02, 0.07][i]), Vector3([62.0, 74.0, 50.0][i], [20.0, 150.0, 260.0][i], 0), 0.55)
	c.add_child(slick(b, "Slick", 5.0, Color(0.42, 0.20, 0.15, 0.50)))
	b.pack(c, LOOSE + "bait_tub.tscn")

	c = bait(b, "BaitTicker", "ticker", "ticker", Vector3(0.34, 0.24, 0.34), 0.35)
	c.set("hangs", 1.2) # no deeper, so that you can reach what comes for it
	Bench.show(b, c, "float_cork", "scuffed", "Float", Vector3.ZERO, Vector3.ZERO, 2.2)
	c.add_child(People.rope(b, "Line", "rope"))
	var hang: Node3D = Bench.branch(c, "Hang", Vector3(0, -0.12, 0))
	Bench.show(b, hang, "ticker_clock", "scuffed", "Clock", Vector3(0, -0.175, 0))
	Bench.show(b, hang, "ticker_lid", "scuffed", "Lid", Vector3(0, -0.16, 0))
	var jar := Bench.show(b, hang, "ticker_jar", "scuffed", "Jar", Vector3(0, -0.16, 0)) as MeshInstance3D
	jar.material_override = b.paint["glass"]
	jar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.pack(c, LOOSE + "bait_ticker.tscn")

	c = bait(b, "BaitPlate", "bright plate", "plate", Vector3(0.34, 0.24, 0.34), 0.35)
	c.set("hangs", 1.0)
	Bench.show(b, c, "float_cork", "scuffed", "Float", Vector3.ZERO, Vector3.ZERO, 2.2)
	c.add_child(People.rope(b, "Line", "rope"))
	hang = Bench.branch(c, "Hang", Vector3(0, -0.12, 0))
	Bench.show(b, hang, "bright_plate", "scuffed", "Plate")
	hang.add_child(glint(b, 0.9))
	b.pack(c, LOOSE + "bait_plate.tscn")


# ---------------------------------------------------------------- what is left of them

static func trophies(b: SceneTree) -> void:
	trophy(b, &"harpoon", Vector3(0.10, 0.10, 0.70), [["old_harpoon", "scuffed", Vector3.ZERO, Vector3.ZERO, 1.0]], {"both": true, "held": Vector3(0.05, -0.24, -0.50), "face": Vector3(0, 90, 12), "close": Vector3(0, -0.06, -0.55), "under": 0.03})
	trophy(b, &"jaw", Vector3(0.18, 0.14, 0.26), [["barracuda_jaw", "scuffed", Vector3.ZERO, Vector3.ZERO, 1.0], ["spoon_bent", "scuffed", Vector3(0.062, -0.10, 0.09), Vector3(80, 20, 0), 0.8]], {"held": Vector3(0.17, -0.19, -0.46), "face": Vector3(0, 150, 0), "close": Vector3(0, -0.05, -0.42), "under": 0.06})
	trophy(b, &"tag", Vector3(0.10, 0.04, 0.10), [["number_tag", "scuffed", Vector3.ZERO, Vector3.ZERO, 1.0]], {"held": Vector3(0.16, -0.16, -0.40), "face": Vector3(60, 0, 0), "close": Vector3(0, -0.03, -0.30), "under": 0.03})


static func trophy(b: SceneTree, what: StringName, size: Vector3, looks: Array, more: Dictionary) -> void:
	var c: RigidBody3D = Lie.thing(b, "Trophy" + String(what).to_pascal_case(), "trophy", size, 0.8) # it floats, so that nobody loses it over the side
	c.set("what", what)
	c.set("swims", true)
	c.set("slows", 0.08)
	for k: String in more:
		c.set(k, more[k])
	var look: Node3D = Bench.branch(c, "Look")
	for l: Array in looks:
		Bench.show(b, look, l[0], l[1], String(l[0]).to_pascal_case(), l[2], l[3], l[4])
	c.add_child(b.box_shape("Shape", size.max(Vector3.ONE * 0.04), Vector3.ZERO))
	var g := glint(b, 0.09)
	g.position.y = size.y * 0.4
	c.add_child(g)
	b.pack(c, LOOSE + "trophy_%s.tscn" % what)
