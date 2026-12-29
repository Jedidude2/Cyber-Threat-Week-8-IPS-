extends RefCounted
## Builds the fish: a scene for every file in workshop/fish, which the scripts in tools write. Called by build_scenes.gd,
## which is "b" here. A new fish needs no change to this file.

const FOLDER := "res://workshop/fish/"


static func make(b: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute("res://scenes/catch")
	var in_hand := Node3D.new() # nobody plays with this one. It is there so that warm_up.gd can draw each fish the way it looks in your hands
	in_hand.name = "FishInHand"
	for file in DirAccess.get_files_at(FOLDER):
		if file.get_extension() == "json":
			in_hand.add_child(one(b, file.get_basename()))
	b.pack(in_hand, "res://scenes/catch/fish_in_hand.tscn")
	var drop := SphereMesh.new() # blood in the water
	drop.radius = 0.5
	drop.height = 1.0
	drop.radial_segments = 7
	drop.rings = 4
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = Color(0.55, 0.05, 0.05)
	drop.material = red
	b.keep(drop, "res://scenes/bits/blood.res")


## The shoals in the lagoon at home.
static func on_island(_b: SceneTree, island: Node3D) -> void:
	var fish := Node3D.new()
	fish.name = "LagoonFish"
	fish.position = Vector3(14.0, 0.0, 17.0) # the middle of the lagoon, see tools/island.py
	fish.set_script(load("res://scripts/fish_school.gd"))
	fish.set("kinds", [&"butterflyfish", &"clownfish", &"butterflyfish"] as Array[StringName])
	island.add_child(fish)


## Paint and a scene for one kind. Gives back the same fish painted for the hands.
static func one(b: SceneTree, kind: String) -> MeshInstance3D:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + kind + ".json"))
	var options := {
		"picture": b.tex("fish_" + kind), "metres": d.long, "sway": Vector4(d.sway[0], d.sway[1], d.sway[2], d.sway[3]),
		"flutter": d.flutter, "paddle": d.row, "shine": d.shine, "silver": d.silver, "wing": Vector2(d.wing[0], d.wing[1]),
	}
	if d.has("hinge"):
		options["hinge"] = Vector3(d.hinge[0], d.hinge[1], d.hinge[2])
		options["opens"] = Vector2(deg_to_rad(d.opens), deg_to_rad(d.lifts))
	if d.has("shoulder"):
		options["shoulder"] = Vector3(d.shoulder[0], d.shoulder[1], d.shoulder[2])
	b.special("fish_%s_held" % kind, "fish_held", options)
	b.special("fish_" + kind, "fish", options.merged({"light_net": b.tex("net")}))
	var box := AABB(Vector3(d.box[0], d.box[1], d.box[2]), Vector3(d.box[3], d.box[4], d.box[5])).grow(d.long * 0.12) # it bends and flaps
	var root := Node3D.new()
	root.name = "Fish" + kind.to_pascal_case()
	var body: MeshInstance3D = b.shown("fish_" + kind, "fish_" + kind, "Body")
	body.custom_aabb = box
	root.add_child(body)
	b.pack(root, "res://scenes/catch/fish_%s.tscn" % kind)
	var held: MeshInstance3D = b.shown("fish_" + kind, "fish_%s_held" % kind, kind.to_pascal_case())
	held.custom_aabb = box
	held.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return held
