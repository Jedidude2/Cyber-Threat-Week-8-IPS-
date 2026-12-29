extends "res://workshop/look.gd"
## Takes pictures of what a player sees of their own arms, on plain ground, which is much quicker than the whole world.
## Run:  godot --path game --script res://workshop/look_hands.gd -- <folder> <width> <height> <shot> [shot ...]
## A shot is  name:tool[:what=value ...]  and these can be the what:
##   any variable of the tool's script (state=1:power=1, _clock=0.1), swing=0.5 for the hammer, pitch=-20 to look down
##   the tool can also be hammer, swim (stroke=0.3:effort=1), climb, bandage (busy=1.2),
##   load (carry=loose/log, any scene of a thing you carry) or helm (on=pieces/tiller:from=0,0,1.5 is where you stand)
##   the rod with a fish on: rod:state=5:tight=0.9:swims=1:lean=1
## It also says where your elbows are: below -1 is under the bottom edge of the picture.
##   hands=mesh_gloves  body=wetsuit  body=none  and the other slots, which stay on for the next shot
##   who=1 for the second player     round=90,5,0.8 looks at the right hand from outside (turn, tilt, metres)     left=... at the left one
##   wait=0.3 seconds before the picture     lamp=1 a lantern beside you     shade=1 puts the sun away

const SLOTS: Array[String] = ["head", "face", "body", "legs", "feet", "hands", "back"]

var player: Node3D


func _run() -> void:
	var words := OS.get_cmdline_user_args()
	root.size = Vector2i(int(words[1]), int(words[2]))
	set_the_stage()
	var floor_body := StaticBody3D.new()
	var flat := CollisionShape3D.new()
	flat.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(flat)
	stage.add_child(floor_body)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.70, 0.36)
	lamp.omni_range = 7.5
	lamp.omni_attenuation = 1.3
	lamp.light_energy = 1.6
	lamp.position = Vector3(0.7, 1.5, -0.7)
	stage.add_child(lamp)
	var who := -1
	for i in range(3, words.size()):
		var s := words[i].split(":")
		var options := {}
		for o in s.slice(2):
			options[o.get_slice("=", 0)] = o.get_slice("=", 1)
		if who != int(options.get("who", "0")):
			who = int(options.get("who", "0"))
			if player:
				player.free()
			player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
			player.set("number", who)
			stage.add_child(player)
			await process_frame
			player.set_physics_process(false)
			(player.get("hands") as Node).set_physics_process(false)
			(player.get("controls") as Node).set("asleep", false)
		lamp.visible = options.has("lamp")
		RenderingServer.global_shader_parameter_set(&"sun_direction", sun_dir if not options.has("shade") else Vector3(0.3, 0.2, 0.9).normalized())
		var hands: Node3D = player.get("hands")
		var outfit: Node = player.get("outfit")
		for slot in SLOTS:
			if options.has(slot):
				var worn: Dictionary = outfit.get("worn")
				worn.erase(StringName(slot))
				if options[slot] != "none":
					worn[StringName(slot)] = StringName(options[slot])
				outfit.emit_signal("changed")
		player.set("pitch", deg_to_rad(float(options.get("pitch", "-6"))))
		var tool: Node = hands.get_node_or_null(s[1].to_pascal_case())
		hands.set("holding", StringName(s[1]) if tool else &"hook")
		player.set("mode", {"swim": 1, "climb": 2}.get(s[1], 0))
		(player.get("builder") as Node).set("active", s[1] == "hammer")
		(player.get("builder") as Node).set_physics_process(false)
		(player.get("builder") as Node).set_process(false)
		hands.set("_shown", StringName(s[1]))
		hands.call("_show", StringName(s[1]))
		hands.set("_up", 1.0)
		var aid: Node = player.get("first_aid")
		aid.set_physics_process(false)
		aid.set("busy", float(options.get("busy", "1.1" if s[1] == "bandage" else "0")))
		if s[1] == "rod" and options.get("state", "0") in ["5", "6", "7"]:
			var fight: RefCounted = load("res://scripts/fish_fight.gd").new(StringName(options.get("fight", "mahi_mahi")), 9.0)
			for o: String in ["tight", "swims", "force"]:
				if options.has(o):
					fight.set(o, float(options[o]))
			tool.set("fight", fight)
		if tool:
			for o: String in options:
				if o == "fight":
					continue
				if tool.get(o) != null:
					tool.set(o, str_to_var(options[o]))
			tool.set_physics_process(false)
		for o: String in ["stroke", "effort", "flat"]:
			if options.has(o):
				player.set(o, float(options[o]))
		var thing: Node3D = null
		if options.has("carry") and not String(options.carry).contains("/"):
			options.carry = "loose/" + String(options.carry)
		if options.has("carry") or options.has("on"): # something big in your arms, or something that you hold on to
			thing = (load("res://scenes/%s.tscn" % String(options.get("carry", options.get("on")))) as PackedScene).instantiate()
			if options.has("fish"): # load:carry=loose/big_fish:fish=mahi_mahi
				thing.set("fish", {"kind": StringName(options.fish), "kilos": 9.0, "by": 0})
				thing.call("_show_it")
			stage.add_child(thing)
		if options.has("carry"):
			player.call("take_up", thing)
			hands.set("_shown", &"load")
			hands.call("_show", &"load")
		elif thing:
			thing.set_physics_process(false)
			var at := (options.get("from", "0,0,1") as String).split_floats(",")
			thing.position = -Vector3(at[0], at[1], at[2])
			player.set("holding_on", thing)
			hands.set("_shown", &"helm")
			hands.call("_show", &"helm")
		RenderingServer.render_loop_enabled = false # nobody is looking yet, so don't draw it
		for f in int(float(options.get("wait", "0.7")) * 60.0):
			if options.has("swing"):
				hands.set("_swing", float(options.swing))
			await process_frame
		RenderingServer.render_loop_enabled = true
		if options.has("swing"):
			hands.set("_swing", float(options.swing))
		var cam: Camera3D = player.get("camera")
		if options.has("round") or options.has("left"):
			var v := (options.get("round", options.get("left")) as String).split_floats(",")
			eye.cull_mask = 0xFFFFF
			eye.make_current()
			look_at_it((hands.get("right" if options.has("round") else "left") as Node3D).global_position + Vector3(0, 0, 0.05), v[0], v[1], v[2])
		else:
			cam.make_current()
		await take(words[0].path_join(s[0]))
		var says := ""
		for side: String in ["right_arm", "left_arm"]:
			var arm: Node3D = hands.get(side)
			if not arm.is_visible_in_tree():
				continue
			var bones: Skeleton3D = arm.get("bones")
			for joint: String in ["Forearm", "UpperArm"]:
				var spot := cam.global_transform.affine_inverse() * (bones.global_transform * bones.get_bone_global_pose(bones.find_bone(joint)).origin)
				says += "  behind" if spot.z > -0.01 else "  %.2f" % (spot.y / -spot.z / tan(deg_to_rad(cam.fov * 0.5)))
		print("%-10s%s" % [s[0], says])
		if options.has("on"):
			player.set("holding_on", null)
			thing.free()
		elif thing:
			player.call("put_down")
			thing.free()
	quit()
