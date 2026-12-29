extends "res://workshop/look.gd"
## Takes pictures of what a player sees of their own arms, on plain ground, which is much quicker than the whole world.
## Run:  godot --path game --script res://workshop/look_hands.gd -- <folder> <width> <height> <shot> [shot ...]
## A shot is  name:tool[:what=value ...]  and these can be the what:
##   any variable of the tool's script (state=1:power=1, _clock=0.1), swing=0.5 for the hammer, pitch=-20 to look down
##   the tool can also be hammer, swim (stroke=0.3:effort=1) or climb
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
		if tool:
			for o: String in options:
				if tool.get(o) != null:
					tool.set(o, str_to_var(options[o]))
			tool.set_physics_process(false)
		for o: String in ["stroke", "effort", "flat"]:
			if options.has(o):
				player.set(o, float(options[o]))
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
	quit()
