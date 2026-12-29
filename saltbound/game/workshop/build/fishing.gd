extends RefCounted
## Builds everything for fishing: the rod, the fish you carry, the tub, the live well, shoals, and what a person sees of it on
## their screen. Called by build_scenes.gd, which is "b" here. The models come from tools/make_fishing.py.

const People := preload("res://workshop/build/people.gd")
const LooseThings := preload("res://workshop/build/loose.gd")
const Pieces := preload("res://workshop/build/pieces.gd")
const Screen := preload("res://workshop/build/screen.gd")
const Craft := preload("res://workshop/build/craft.gd")

const ROD: Array[Array] = [["rod_blank", "scuffed", "Blank"], ["rod_rope", "rope", "Rope"], ["rod_iron", "iron", "Iron"]] ## model, paint, name
const REEL := Vector3(0.0, 0.066, -0.155) ## the middle of the reel, as in tools/make_fishing.py


static func paint(b: SceneTree) -> void:
	for title: String in ["scuffed", "rope", "iron"]:
		for held: bool in [false, true]:
			var m := (b.paint[title] as ShaderMaterial).duplicate() as ShaderMaterial
			m.shader = load("res://shaders/%s.gdshader" % ("rod_held" if held else "rod"))
			var name_now := "rod_%s%s" % [title, "_held" if held else ""]
			b.paint[name_now] = b.keep(m, "res://materials/%s.tres" % name_now)
	b.special("fishing_line", "line", {})
	b.special("ripple", "ripple", {})
	b.special("shoal", "shoal", {})
	b.special("still_water", "still_water", {"strokes": b.tex("sea.png")})
	b.special("silver", "surface", {"picture": b.tex("scuffed"), "tint": Color(0.86, 0.92, 0.94), "shine": 0.6})


static func make(b: SceneTree) -> void:
	b.keep(ribbon(), "res://scenes/bits/line.res")
	b.keep(disc(1.0, 7, 28, false), "res://scenes/bits/ripple.res")
	b.keep(disc(9.0, 10, 40, true), "res://scenes/bits/shoal.res")
	b.keep(disc(0.176, 3, 22, true), "res://scenes/bits/tub_water.res")
	b.keep(sheet(Vector2(1.36, 0.92)), "res://scenes/bits/well_water.res")
	b.keep(sprat(), "res://scenes/bits/sprat.res")
	big_fish(b)
	tub(b)
	live_well(b)


# ---------------------------------------------------------------- the rod

static func in_hands(b: SceneTree, hands: Node3D) -> void:
	var rod := People.node("RodInHand")
	rod.rotation.z = PI # the reel hangs below, where your other hand can turn it
	for part in ROD:
		rod.add_child(People.held(b, part[0], "rod_" + part[1], part[2]))
	var crank := People.node("Crank", "", REEL + Vector3(0.042, 0.0, 0.0)) # on the end of the axle, clear of the spool
	for part: Array in [["rod_crank", "iron", "Arm"], ["rod_knob", "scuffed", "Knob"]]:
		var turns := People.held(b, part[0], part[1], part[2])
		turns.scale.x = -1.0 # so that it is on the left
		crank.add_child(turns)
	rod.add_child(crank)
	hands.get_node("Right").add_child(rod)

	var tool := People.node("Rod", "rod_tool")
	var line := flat(b, "Line", "line", "fishing_line")
	line.set_script(load("res://scripts/fishing_line.gd"))
	tool.add_child(line)
	for title: String in ["Rings", "MoreRings"]:
		var rings := flat(b, title, "ripple", "ripple")
		rings.set_script(load("res://scripts/ripples.gd"))
		tool.add_child(rings)
	var bob := People.node("Float")
	for part: Array in [["float_cork", "scuffed", "Cork"], ["float_hook", "iron", "Hook"], ["float_line", "scuffed", "Snood"], ["bait_fish", "scuffed", "BaitFish"], ["bait_crab", "scuffed", "BaitCrab"]]:
		bob.add_child(b.shown(part[0], part[1], part[2]))
	tool.add_child(bob)
	var spot: Area3D = Pieces.use_spot(b, tool, Vector3(1.3, 1.0, 1.6), Vector3.ZERO)
	spot.name = "Spot"
	tool.add_child(spot)
	hands.add_child(tool)


static func flat(b: SceneTree, title: String, mesh: String, paint_name: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = title
	m.mesh = load("res://scenes/bits/%s.res" % mesh)
	m.material_override = b.paint[paint_name]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## A ribbon for the line. Its shader puts it where it belongs, so only u and v matter.
static func ribbon() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	const BITS := 28
	for i in BITS + 1:
		for v: float in [0.0, 1.0]:
			s.set_normal(Vector3.BACK)
			s.set_uv(Vector2(float(i) / BITS, v))
			s.add_vertex(Vector3(float(i) / BITS - 0.5, v * 0.01, 0.0))
	for i in BITS:
		for k: int in [0, 1, 2, 2, 1, 3]:
			s.add_index(i * 2 + k)
	return s.commit()


## A flat round sheet that can follow the waves. UV is where a spot is: in metres, or from -1 to 1. UV2.x runs from the middle to the rim.
static func disc(radius: float, rings: int, sides: int, metres: bool) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings + 1:
		for i in sides + 1:
			var out := Vector2.from_angle(TAU * i / sides) * r / rings
			s.set_normal(Vector3.UP)
			s.set_uv(out * (radius if metres else 1.0))
			s.set_uv2(Vector2(float(r) / rings, 0.0))
			s.add_vertex(Vector3(out.x, 0.0, out.y) * radius)
	for r in rings:
		for i in sides:
			var a := r * (sides + 1) + i
			for k: int in [a, a + 1, a + sides + 1, a + sides + 1, a + 1, a + sides + 2]:
				s.add_index(k)
	return s.commit()


static func sheet(size: Vector2) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 8
	for y in N + 1:
		for x in N + 1:
			var p := Vector2(float(x) / N - 0.5, float(y) / N - 0.5)
			s.set_normal(Vector3.UP)
			s.set_uv(p * size)
			s.set_uv2(Vector2(maxf(absf(p.x), absf(p.y)) * 2.0, 0.0))
			s.add_vertex(Vector3(p.x * size.x, 0.0, p.y * size.y))
	for y in N:
		for x in N:
			var a := y * (N + 1) + x
			for k: int in [a, a + 1, a + N + 1, a + N + 1, a + 1, a + N + 2]:
				s.add_index(k)
	return s.commit()


## One of the little fish that leap over a shoal. Its nose is at -z.
static func sprat() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stations := [[-0.12, 0.0, 0.0], [-0.06, 0.016, 0.030], [0.02, 0.018, 0.034], [0.09, 0.006, 0.012], [0.15, 0.002, 0.042]]
	for st: Array in stations:
		for i in 7:
			var a := TAU * i / 6.0
			s.set_color(Color(0.35, 0.50, 0.58) if sin(a) > 0.45 else Color.WHITE)
			s.set_normal(Vector3(cos(a), sin(a) * 0.5, 0.0).normalized())
			s.set_uv(Vector2(i / 6.0, st[0]))
			s.add_vertex(Vector3(cos(a) * st[1], sin(a) * st[2], st[0]))
	for k in stations.size() - 1:
		for i in 6:
			var a := k * 7 + i
			for j: int in [a, a + 7, a + 1, a + 1, a + 7, a + 8]:
				s.add_index(j)
	return s.commit()


# ---------------------------------------------------------------- keeping fish alive

static func big_fish(b: SceneTree) -> void:
	var f: RigidBody3D = LooseThings.thing(b, "BigFish", "big_fish", Vector3(0.3, 0.15, 0.9), 0.96)
	f.add_child(b.box_shape("Shape", Vector3(0.3, 0.15, 0.8), Vector3.ZERO))
	b.pack(f, "res://scenes/loose/big_fish.tscn")


static func tub(b: SceneTree) -> void:
	var t: RigidBody3D = LooseThings.thing(b, "FishBucket", "fish_bucket", Vector3(0.40, 0.30, 0.40), 0.45)
	t.set("title", "bucket")
	t.set("slows", 0.12)
	for part: Array in [["tub", "scuffed", "Tub"], ["tub_rope", "rope", "Loops"]]:
		var m: Node3D = b.shown(part[0], part[1], part[2])
		m.position.y = -0.15
		t.add_child(m)
	var water := flat(b, "Water", "tub_water", "still_water")
	water.position.y = 0.085
	t.add_child(water)
	var can := CollisionShape3D.new()
	can.name = "Shape"
	var round := CylinderShape3D.new()
	round.radius = 0.185
	round.height = 0.30
	can.shape = round
	t.add_child(can)
	b.pack(t, "res://scenes/loose/fish_bucket.tscn")


static func live_well(b: SceneTree) -> void:
	var n: Node3D = Pieces.start("LiveWell", "live_well")
	n.set("kind", &"live_well")
	for part: Array in [["well_wood", "wood", "Box"], ["well_liner", "scuffed", "Liner"], ["well_rope", "rope", "Rope"], ["well_pipe", "scuffed", "Pipe"]]:
		n.add_child(b.shown(part[0], part[1], part[2]))
	var water := flat(b, "Water", "well_water", "still_water")
	water.position = Vector3(0.0, 0.455, -0.245)
	n.add_child(water)
	var solid: Node3D = Pieces.start("Solid")
	n.add_child(solid)
	solid.add_child(b.box_shape("Box", Vector3(1.46, 0.55, 1.0), Vector3(0, 0.275, -0.245)))
	n.add_child(Pieces.use_spot(b, n, Vector3(1.52, 0.62, 1.06), Vector3(0, 0.31, -0.245)))
	b.pack(n, "res://scenes/pieces/live_well.tscn")


# ---------------------------------------------------------------- shoals

static func place(b: SceneTree, world: Node3D) -> void:
	var s: Node3D = People.node("Shoals", "shoals")
	s.add_child(flat(b, "Foam", "shoal", "shoal"))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = load("res://scenes/bits/sprat.res")
	many.instance_count = 14
	many.custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 10, 400))
	var jumpers := MultiMeshInstance3D.new()
	jumpers.name = "Jumpers"
	jumpers.multimesh = many
	jumpers.material_override = b.paint["silver"]
	jumpers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_child(jumpers)
	world.add_child(s)


# ---------------------------------------------------------------- the screen

static func on_screen(b: SceneTree, hud: Control) -> void:
	hud.add_child(gauge())
	hud.add_child(card())
	hud.add_child(book(b))


static func gauge() -> Control:
	var g := Control.new()
	g.name = "FishingGauge"
	g.set_script(load("res://scripts/fishing_gauge.gd"))
	g.set_anchors_preset(Control.PRESET_CENTER)
	var words: Label = Screen.words("Words", "", 34)
	words.position = Vector2(-500, 46)
	words.size = Vector2(1000, 50)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g.add_child(words)
	Craft.hush(g)
	return g


static func card() -> Control:
	var c := Control.new()
	c.name = "CatchCard"
	c.set_script(load("res://scripts/catch_card.gd"))
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	var home := Control.new()
	home.name = "Card"
	home.set_anchors_preset(Control.PRESET_CENTER_TOP)
	home.set_script(load("res://scripts/drawn.gd"))
	home.set("by", c)
	home.set("how", &"draw_card")
	c.add_child(home)
	var picture: TextureRect = Screen.picture("Picture", null, 150)
	picture.position = Vector2(-228, 234)
	picture.size = Vector2(206, 150)
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	home.add_child(picture)
	for one: Array in [["Title", 236, 33], ["Weight", 282, 44], ["News", 346, 30]]:
		var l: Label = Screen.words(one[0], "", one[2])
		l.position = Vector2(2, one[1])
		l.size = Vector2(246, 50)
		l.clip_text = one[0] != "Title"
		l.add_theme_color_override("font_color", Color(0.04, 0.05, 0.07) if one[0] != "News" else Color(0.78, 0.40, 0.05))
		l.add_theme_constant_override("outline_size", 0)
		home.add_child(l)
	(home.get_node("Title") as Label).autowrap_mode = TextServer.AUTOWRAP_WORD
	Craft.hush(c)
	return c


static func book(_b: SceneTree) -> Control:
	var c := Control.new()
	c.name = "LogBook"
	c.set_script(load("res://scripts/log_book.gd"))
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	var home := Control.new()
	home.name = "Book"
	home.set_anchors_preset(Control.PRESET_CENTER)
	home.set_script(load("res://scripts/drawn.gd"))
	home.set("by", c)
	home.set("how", &"draw_book")
	c.add_child(home)
	var pages := Control.new()
	pages.name = "Pages"
	home.add_child(pages)
	Craft.hush(c)
	return c


# ---------------------------------------------------------------- icons

static func icons() -> Dictionary:
	return {
		"rod": [[["icon_rod", "scuffed"]], 0.0, 0.0, 0.0, 4.0],
		"fish_bucket": [[["tub", "scuffed"], ["tub_rope", "rope"]], 28.0, 24.0, 0.0, 4.0],
		"live_well": [[["well_wood", "wood"], ["well_liner", "scuffed"], ["well_rope", "rope"], ["well_pipe", "scuffed"]], 28.0, 34.0, 0.0, 4.0],
	}
