extends RefCounted
## Builds the animals that bite, sting and scare. tools/make_dangers.py draws them and writes a file of numbers for each one in
## workshop/danger. Called by build_scenes.gd, which is "b" here.

const FOLDER := "res://workshop/danger/"


## One paint for each animal, named after it. The shark's own scene and all the pictures use them too.
static func paint(b: SceneTree) -> void:
	for file in DirAccess.get_files_at(FOLDER):
		if file.get_extension() == "json":
			paint_one(b, file.get_basename())


static func paint_one(b: SceneTree, title: String) -> void:
	var d := numbers(title)
	var options := {"picture": b.tex(title), "metres": d.long, "shine": d.shine}
	var shader: String = d.get("shader", "shark")
	match shader:
		"ray": options.merge({"sand": b.tex("sand"), "strokes": b.tex("sea.png"), "snout": d.nose})
		"eel": options["nose"] = d.nose
		_: options.merge({"flutter": d.flutter, "sway": Vector4(d.sway[0], d.sway[1], d.sway[2], d.sway[3])})
	if shader == "shark":
		options["nose"] = d.nose
	if shader == "fish":
		options["paddle"] = d.row
		options["silver"] = d.silver
	if d.has("hinge"):
		options["hinge"] = Vector3(d.hinge[0], d.hinge[1], d.hinge[2])
		options["opens"] = Vector2(deg_to_rad(d.opens), deg_to_rad(d.lifts))
	if d.has("tooth"):
		options["tooth"] = d.tooth
	if d.has("shoulder") and shader in ["shark", "fish"]:
		options["shoulder"] = Vector3(d.shoulder[0], d.shoulder[1], d.shoulder[2])
	b.special(title, shader, options)


static func numbers(title: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FOLDER + title + ".json"))


## The body of one animal in its own paint.
static func body(b: SceneTree, title: String) -> MeshInstance3D:
	var d := numbers(title)
	var m: MeshInstance3D = b.shown(title, title, "Body")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3(d.box[0], d.box[1], d.box[2]), Vector3(d.box[3], d.box[4], d.box[5])).grow(d.long * 0.2) # it bends
	return m


# ---------------------------------------------------------------- the scenes

const SCENES := "res://scenes/danger/"
const HUNTERS := {"tiger_shark": 0.36, "bull_shark": 0.28, "hammerhead": 0.33} ## and how thick each is, for swimming round things

static func make(b: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute(SCENES)
	for title: String in HUNTERS:
		var d := numbers(title)
		var s := thing(title.to_pascal_case(), title)
		s.set("kind", StringName(title))
		s.set("mouth", Vector3(d.mouth[0], d.mouth[1], d.mouth[2]))
		s.set("nose_at", d.nose)
		s.set("tail_at", d.long + d.nose)
		s.set("thick", HUNTERS[title])
		s.add_child(body(b, title))
		b.pack(s, SCENES + title + ".tscn")
	for title: String in ["stonefish", "stingray", "moray"]:
		var s := thing(title.to_pascal_case(), title)
		var m := body(b, title)
		if title == "moray":
			m.custom_aabb = AABB(Vector3(-1.4, -1.4, -1.5), Vector3(2.8, 2.8, 2.0)) # it can be anywhere in front of its hole
		if title == "stingray":
			m.custom_aabb = AABB(Vector3(-0.6, -0.4, -0.6), Vector3(1.2, 1.4, 2.1))
		s.add_child(m)
		b.pack(s, SCENES + title + ".tscn")
	var nest := thing("Triggerfish", "triggerfish")
	var fish := Node3D.new()
	fish.name = "Fish"
	nest.add_child(fish)
	fish.add_child(body(b, "triggerfish"))
	var spine: MeshInstance3D = b.shown("trigger_spine", "trigger_spine", "Spine")
	spine.position = Vector3(0, 0.1205, -0.118)
	spine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fish.add_child(spine)
	b.pack(nest, SCENES + "triggerfish.tscn")


static func thing(title: String, script: String) -> Node3D:
	var n := Node3D.new()
	n.name = title
	n.set_script(load("res://scripts/%s.gd" % script))
	return n


static func on_player(_b: SceneTree, player: Node) -> void:
	var wits := Node.new()
	wits.name = "Wits"
	wits.set_script(load("res://scripts/wits.gd"))
	player.add_child(wits)


## The hunters wait out of sight until dangers.gd calls them. The rest live where the reef has marks for them, and round the sandbar.
static func place(_b: SceneTree, world: Node) -> void:
	var all := Node3D.new()
	all.name = "Dangers"
	all.set_script(load("res://scripts/dangers.gd"))
	world.add_child(all)
	for title: String in HUNTERS:
		all.add_child((load(SCENES + title + ".tscn") as PackedScene).instantiate())
	var barracuda := thing("Barracuda", "barracuda")
	all.add_child(barracuda)
	var garden := world.find_child("ReefGarden", true, false)
	var marks := {"EelHole": "moray", "StoneSpot": "stonefish", "NestSpot": "triggerfish", "RaySpot": "stingray"}
	if garden:
		for n in garden.get_children():
			for title: String in marks:
				if String(n.name).begins_with(title):
					put(all, marks[title], where(n as Node3D, world), String(n.name))
	for spot: Array in [["stingray", -118.0, 86.0, 40.0, 1.0], ["stingray", -144.0, 58.0, 200.0, 1.9], ["stingray", -127.0, 50.0, 120.0, 2.6], ["stonefish", -137.0, 83.0, 15.0, 0.8]]:
		put(all, spot[0], Transform3D(Basis(Vector3.UP, deg_to_rad(spot[3])), Vector3(spot[1], -2.0, spot[2])), "Sandbar%d" % all.get_child_count()).set("shallow", spot[4])


static func put(all: Node, title: String, at: Transform3D, called: String) -> Node3D:
	var n: Node3D = (load(SCENES + title + ".tscn") as PackedScene).instantiate()
	n.name = title.to_pascal_case() + called
	if title in ["triggerfish", "stonefish"]: # upright
		at.basis = Basis(Vector3.UP, at.basis.get_euler().y)
	n.transform = at
	all.add_child(n)
	return n


static func where(n: Node3D, top: Node) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p is Node3D and p != top:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t
