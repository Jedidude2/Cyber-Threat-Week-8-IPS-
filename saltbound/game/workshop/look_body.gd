extends "res://workshop/look_hands.gd"
## Takes pictures of whole people on plain ground.
## Run:  godot --path game --script res://workshop/look_body.gd -- <folder> <width> <height> <shot> [shot ...]
## A shot is  name:who:turn,tilt,distance[:what=value ...]
## who is "crowd" (one of everything they can do), "gear" (one of everything they can wear), or a tool from look_hands.gd, for a player seen from outside.
## what: run=3.5 metres a second   yaw=40  pitch=-20 where they look   mode=1 swims   the rest is the same as in look_hands.gd
##   aim=1.5 looks at their head   t=0.4 how long it goes on   head=cap body=none legs=work_trousers feet=boots   build=b

const ACTS: Array[Array] = [["stand", {}], ["walk", {"speed": 1.4}], ["walk", {"speed": 3.6}], ["carry", {}], ["lean", {}], ["wave", {}], ["offer", {}], ["sit", {}]]
const WORN: Array[Dictionary] = [
	{&"body": &"work_shirt", &"legs": &"shorts", &"hands": &"work_gloves"},
	{&"legs": &"work_trousers", &"feet": &"boots", &"head": &"cap"},
	{&"body": &"work_shirt", &"legs": &"work_trousers", &"feet": &"boots", &"head": &"palm_hat"},
	{&"legs": &"shorts"},
]

const GEAR: Array[Dictionary] = [
	{&"body": &"wetsuit", &"feet": &"flippers", &"face": &"dive_mask"}, {&"body": &"shark_suit", &"hands": &"mesh_gloves", &"feet": &"flippers"},
	{&"body": &"life_jacket", &"legs": &"shorts", &"head": &"cap"}, {&"body": &"tyre_vest", &"legs": &"tyre_guards", &"head": &"welding_helmet"},
	{&"body": &"work_shirt", &"legs": &"work_trousers", &"back": &"backpack", &"hands": &"work_gloves"}, {&"body": &"wetsuit", &"back": &"backpack", &"face": &"dive_mask", &"hands": &"mesh_gloves"},
	{&"body": &"tyre_vest", &"legs": &"work_trousers", &"feet": &"boots"}, {&"legs": &"shorts", &"head": &"palm_hat", &"face": &"dive_mask"},
]


func _run() -> void:
	var words := OS.get_cmdline_user_args()
	root.size = Vector2i(int(words[1]), int(words[2]))
	set_the_stage()
	eye.cull_mask = 0xFFFFF & ~(0b11 << 10) # everything but what only the players themselves see
	var floor_body := StaticBody3D.new()
	var flat := CollisionShape3D.new()
	flat.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(flat)
	stage.add_child(floor_body)
	var looks: Array = load("res://scripts/looks.gd").PLAYERS
	for i in range(3, words.size()):
		var s := words[i].split(":")
		var v := s[2].split_floats(",")
		var options := {}
		for o in s.slice(3):
			options[o.get_slice("=", 0)] = o.get_slice("=", 1)
		var stay: Array[Node] = []
		if s[1] in ["crowd", "gear"]:
			for k in ACTS.size():
				var one: Node3D = (load("res://scenes/body.tscn") as PackedScene).instantiate()
				stage.add_child(one)
				stay.append(one)
				one.position = Vector3((k - 3.5) * 0.85, 0, 0)
				one.rotation.y = PI
				one.call("wear", looks[k % 2])
				var worn: Dictionary = WORN[k % 4] if s[1] == "crowd" else GEAR[k]
				one.call("dress", worn)
				if s[1] == "gear":
					continue
				one.set("act", StringName(ACTS[k][0]))
				for o: String in ACTS[k][1]:
					one.set(o, ACTS[k][1][o])
				if k == 0:
					one.call("hold", &"spear")
		else:
			player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
			player.set("number", int(options.get("who", "0")))
			stage.add_child(player)
			var one: Node3D = (load("res://scenes/body.tscn") as PackedScene).instantiate()
			one.set("player", player)
			player.add_child(one)
			stay.append(player)
			await process_frame
			var hands: Node3D = player.get("hands")
			for n: Node in [player, hands, player.get("builder")]:
				n.set_physics_process(false)
			var outfit: Node = player.get("outfit")
			for slot in SLOTS:
				if options.has(slot):
					var worn: Dictionary = outfit.get("worn")
					worn.erase(StringName(slot))
					if options[slot] != "none":
						worn[StringName(slot)] = StringName(options[slot])
			outfit.emit_signal("changed")
			player.set("yaw", PI + deg_to_rad(float(options.get("yaw", "0"))))
			one.set("_yaw", PI)
			player.set("pitch", deg_to_rad(float(options.get("pitch", "0"))))
			player.set("velocity", Vector3(0, 0, float(options.get("run", "0"))))
			player.set("mode", {"swim": 1, "climb": 2}.get(s[1], int(options.get("mode", "0"))))
			for o: String in ["stroke", "effort", "flat"]:
				if options.has(o):
					player.set(o, float(options[o]))
			if options.has("low"):
				player.set("crouching", true)
			var tool: Node = hands.get_node_or_null(s[1].to_pascal_case())
			hands.set("holding", StringName(s[1]) if tool else &"hook")
			(player.get("builder") as Node).set("active", s[1] == "hammer")
			(player.get("builder") as Node).set_process(false)
			hands.set("_shown", StringName(s[1]))
			hands.call("_show", StringName(s[1]))
			if tool:
				for o: String in options:
					if tool.get(o) != null:
						tool.set(o, str_to_var(options[o]))
				tool.set_physics_process(false)
		eye.make_current()
		look_at_it(Vector3(0, float(options.get("aim", "0.9")), 0), v[0], v[1], v[2])
		RenderingServer.render_loop_enabled = false
		for f in int(float(options.get("t", "0.8")) * 60.0):
			await process_frame
		RenderingServer.render_loop_enabled = true
		await take(words[0].path_join(s[0]))
		for n in stay:
			n.free()
	quit()
