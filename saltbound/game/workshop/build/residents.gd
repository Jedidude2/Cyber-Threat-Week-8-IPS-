extends RefCounted
## Makes the people of Container Town out of workshop/models/folk.bin, which comes from tools/make_folk.py, and puts them into the
## world. Where they stand is decided by the town's spots, see scripts/residents.gd.

const FIVE: Array[StringName] = [&"nan", &"tug", &"pip", &"marrow", &"cutter"]
const TRADERS: Array[StringName] = [&"nan", &"tug", &"cutter"]
## What the five are doing at work, in the evening, and with their hands while they talk.
const MOVES := {
	&"nan": [&"stir", &"stir", &"talk_left"], &"tug": [&"hammer", &"hips", &"talk_left"], &"pip": [&"draw", &"draw", &"draw"], &"marrow": [&"behind", &"behind", &"talk"], &"cutter": [&"rub", &"rub", &"talk_more"],
}


static func paint(b: SceneTree) -> void:
	for pair: Array in [["a", Vector3(0.2863, 0.3539, 0.2109), Vector2(0.3201, 0.3546)], ["b", Vector3(0.2876, 0.3529, 0.2031), Vector2(0.3195, 0.3445)]]:
		b.special("folk_" + pair[0], "folk", {"skin_picture": b.tex("body_skin_" + pair[0]), "wear_picture": b.tex("body_wear"), "gear_picture": b.tex("body_gear"), "picture_size": 1.6, "eyes_at": pair[1], "mouth_at": pair[2]})


static func make(b: SceneTree) -> void:
	(load("res://workshop/build/folk_moves.gd") as GDScript).call(&"write_down", b)
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://workshop/models/folk.json"))
	var data := FileAccess.get_file_as_bytes("res://workshop/models/folk.bin").decompress(int(book.size), FileAccess.COMPRESSION_DEFLATE)
	for who: String in book.people:
		b.pack(figure(b, book, data, who), "res://scenes/people/folk_%s.tscn" % who)


## Somebody's bones and the one mesh that hangs on them.
static func figure(b: SceneTree, book: Dictionary, data: PackedByteArray, who: String) -> Node3D:
	var one: Dictionary = book.people[who]
	var part := func(what: String) -> PackedByteArray: return data.slice(int(one[what][0]), int(one[what][0]) + int(one[what][1]))
	var joints: Array[Vector3] = []
	for j: Array in one.joints:
		joints.append(Vector3(j[0], j[1], j[2]))
	var bones := Skeleton3D.new()
	bones.name = "Bones"
	var skin := Skin.new()
	for i in joints.size():
		bones.add_bone(book.names[i])
	for i in joints.size():
		var up := int(book.up[i])
		if up >= 0:
			bones.set_bone_parent(i, up)
		var rest := Transform3D(Basis.IDENTITY, joints[i] - (joints[up] if up >= 0 else Vector3.ZERO))
		bones.set_bone_rest(i, rest)
		bones.set_bone_pose(i, rest)
		skin.add_bind(i, Transform3D(Basis.IDENTITY, -joints[i]))
	var whole: Skeleton3D = ((load("res://scenes/body.tscn") as PackedScene).instantiate()).get_node(String(one.body).to_upper())
	bones.motion_scale = joints[0].y / whole.get_bone_global_rest(whole.find_bone("Hips")).origin.y # how far they sit down or bob goes with their legs
	whole.owner = null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = (part.call("p") as PackedByteArray).to_vector3_array()
	a[Mesh.ARRAY_NORMAL] = (part.call("n") as PackedByteArray).to_vector3_array()
	a[Mesh.ARRAY_TEX_UV] = (part.call("uv") as PackedByteArray).to_vector2_array()
	a[Mesh.ARRAY_TEX_UV2] = (part.call("uv2") as PackedByteArray).to_vector2_array()
	a[Mesh.ARRAY_COLOR] = (part.call("c") as PackedByteArray).to_color_array()
	a[Mesh.ARRAY_BONES] = (part.call("b") as PackedByteArray).to_int32_array()
	a[Mesh.ARRAY_WEIGHTS] = (part.call("w") as PackedByteArray).to_float32_array()
	a[Mesh.ARRAY_INDEX] = (part.call("t") as PackedByteArray).to_int32_array()
	var corners := int(one.own)
	var things: MeshInstance3D = null # what stands in front of them, or what they sit on
	if corners < int(one.corners):
		var rest := a.duplicate()
		for i in Mesh.ARRAY_INDEX:
			if rest[i] != null:
				rest[i] = rest[i].slice(corners * (4 if i in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS] else 1))
				a[i] = a[i].slice(0, corners * (4 if i in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS] else 1))
		var turns: PackedInt32Array = (rest[Mesh.ARRAY_INDEX] as PackedInt32Array).slice(int(one.own_t) * 3)
		for i in turns.size():
			turns[i] -= corners
		rest[Mesh.ARRAY_INDEX] = turns
		rest[Mesh.ARRAY_BONES] = null
		rest[Mesh.ARRAY_WEIGHTS] = null
		a[Mesh.ARRAY_INDEX] = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).slice(0, int(one.own_t) * 3)
		things = MeshInstance3D.new()
		things.name = "Things"
		things.mesh = b.keep(_with_lods(rest, who + "_things"), "res://scenes/people/folk_%s_things.res" % who)
		things.material_override = b.paint["folk_" + String(one.body)]
		things.visibility_range_end = 170.0
	var m := MeshInstance3D.new()
	m.name = "Skin"
	m.mesh = b.keep(_with_lods(a, who), "res://scenes/people/folk_%s.res" % who)
	m.skin = skin
	m.skeleton = NodePath("..")
	m.material_override = b.paint["folk_" + String(one.body)]
	m.lod_bias = 2.0
	var box := (m.mesh as Mesh).get_aabb().grow(0.35)
	if who in ["coop", "ida"]: # a rod is longer when it is held out
		box = box.merge(AABB(Vector3(-0.6, 0.4, -2.6), Vector3(1.4, 2.2, 1.0)))
	m.custom_aabb = box
	m.visibility_range_end = 170.0
	bones.add_child(m)
	if who in ["bram", "cutter"]:
		var light := OmniLight3D.new()
		light.name = "Light"
		light.light_color = Color(1.0, 0.66, 0.30)
		light.light_energy = 1.7 if who == "bram" else 1.1 # his cloth is close by, and burns out in more
		light.omni_range = 8.5 if who == "bram" else 5.5
		light.omni_attenuation = 1.1
		light.shadow_enabled = false
		if who == "bram": # the light of his lamp goes where his hand goes
			var hand := BoneAttachment3D.new()
			hand.name = "Lamp"
			hand.bone_name = "HandL"
			hand.add_child(light)
			bones.add_child(hand)
		else: # his stands on a crate
			light.position = Vector3(0.50, 1.05, -0.45)
			bones.add_child(light)
	var moves := AnimationPlayer.new()
	moves.name = "Moves"
	moves.root_node = NodePath("..")
	moves.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	moves.add_animation_library(&"", load("res://scenes/people/folk_moves_%s.res" % one.body))
	var figure_now := Node3D.new()
	figure_now.name = "Figure"
	figure_now.set_script(load("res://scripts/folk.gd"))
	figure_now.add_child(bones)
	figure_now.add_child(moves)
	if things:
		figure_now.add_child(things)
	figure_now.set("tall", float(one.tall))
	figure_now.set("eyes", Vector3(one.eyes[0], one.eyes[1], one.eyes[2]))
	figure_now.set("guest", one.get("guest", false))
	figure_now.set("fixed", one.fixed)
	return figure_now


## The same shape with fewer triangles as well, for further off.
static func _with_lods(arrays: Array, title: String) -> ArrayMesh:
	var rough := ImporterMesh.new()
	rough.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	rough.generate_lods(60.0, -1.0, [])
	var mesh := rough.get_mesh()
	mesh.resource_name = title
	return mesh


static func place(b: SceneTree, world: Node3D) -> void:
	var folk := Node3D.new()
	folk.name = "Residents"
	folk.set_script(load("res://scripts/residents.gd"))
	var law := Node3D.new()
	law.name = "Law"
	law.set_script(load("res://scripts/town_law.gd"))
	folk.add_child(law)
	var who: Dictionary = (load("res://scripts/residents.gd") as GDScript).get_script_constant_map()["WHO"]
	for id in FIVE:
		var p := somebody(b, id, who[id].name)
		p.get("figure").set("moves_for", {&"day": MOVES[id][0], &"night": MOVES[id][1], &"talk": MOVES[id][2], &"leaves_things": id == &"tug"})
		folk.add_child(p)
	var crowd: Dictionary = (load("res://scripts/folk_lines.gd") as GDScript).get_script_constant_map()["CROWD"]
	for id: StringName in crowd:
		var one: Dictionary = crowd[id]
		var p := somebody(b, id, one.name)
		p.set("can_do", Array(one.does, TYPE_STRING_NAME, &"", null))
		p.set("at", PackedStringArray(one.get("at", ["", ""])))
		p.set("sits_with", one.get("with", &""))
		p.set("is_watch", one.get("watch", false))
		p.set("words", PackedStringArray(one.says))
		p.set("asleep_there", one.get("asleep", false))
		p.get("figure").set("moves_for", one.moves)
		folk.add_child(p)
	var trophy: GDScript = load("res://workshop/build/trophy.gd")
	for i in 5: # their names, over the heads of whoever is near, and the mark of whoever waits to hear about a job
		var words: Label3D = trophy.call(&"words", "Nan Odell" if i < 4 else "!", 64, 0.075 if i < 4 else 0.42, Vector3.ZERO)
		words.name = "Name%d" % (i + 1) if i < 4 else "Mark"
		words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		words.modulate = Color(0.96, 0.92, 0.80) if i < 4 else Color(0.98, 0.76, 0.20)
		words.outline_modulate = Color(0.06, 0.06, 0.08)
		words.outline_size = 18 if i < 4 else 22
		words.visible = false
		folk.add_child(words)
	for i in 3:
		var id := &"guest_a" if i != 1 else &"guest_b"
		var p := somebody(b, id, "somebody new")
		p.name = "Guest%d" % (i + 1)
		p.set("who_is", StringName("guest_%d" % (i + 1)))
		p.set("is_guest", true)
		p.set("words", PackedStringArray(["You pulled me out. I'm not going to go on about it. Thank you. Thank you.", "They gave me a hammock and a job. I count the buckets.", "Everybody here waves. I'd forgotten waving.", "Not today. They're cross with you, and I only just got here."]))
		folk.add_child(p)
	world.add_child(folk)


static func somebody(b: SceneTree, id: StringName, title: String) -> Node3D:
	var p := AnimatableBody3D.new()
	p.name = String(id).to_pascal_case()
	p.set_script(load("res://scripts/resident.gd"))
	p.set("who_is", id)
	p.set("title", title)
	var figure_now: Node3D = (load("res://scenes/people/folk_%s.tscn" % id) as PackedScene).instantiate()
	var c := CollisionShape3D.new()
	c.name = "Shape"
	var can := CapsuleShape3D.new()
	can.radius = 0.27
	can.height = maxf(figure_now.get("tall"), 1.0)
	c.shape = can
	c.position.y = can.height * 0.5
	p.add_child(c)
	p.add_child(figure_now)
	p.set("figure", figure_now)
	if TRADERS.has(id):
		var stall := Node3D.new()
		stall.name = "Stall"
		stall.set_script(load("res://scripts/stall.gd"))
		stall.set("kind", id)
		stall.set("them", p)
		p.add_child(stall)
		p.set("stall", stall)
	return p
