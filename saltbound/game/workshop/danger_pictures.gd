extends "res://workshop/look.gd"
## Pictures of the animals that bite and sting, for checking them.
## Run:  godot --path game --script res://workshop/danger_pictures.gd -- <folder> <width> <height> <shot> [shot ...]
## A shot is  name:animal:turn,tilt,distance[:option=value ...] . Turn 90 looks at its left side, 0 looks at its tail and 180 at its face.
## Options: aim=x moves the camera along the body, lift=y up. Any other name is a dial of its paint, and bend, swim and so on work.
## motion, dials, head and facing take their numbers in hundredths, like  dials=20_100_0_0 .
## The word  plain  as the first shot stands them in front of a plain colour, and  sea  puts them under water.

const Danger := preload("res://workshop/build/danger.gd")


func _run() -> void:
	var words := OS.get_cmdline_user_args()
	root.size = Vector2i(int(words[1]), int(words[2]))
	set_the_stage()
	find_parts()
	for part in parts:
		if part.resource_path.ends_with("danger.gd") or part.resource_path.ends_with("fish.gd"):
			part.callv(&"paint" if part.resource_path.ends_with("danger.gd") else &"make", [self])
	var first := 3
	var depth := 0.0
	if words[3] in ["plain", "sea"]:
		first = 4
		stage.get_child(2).visible = false # the ground
		var air: Environment = (stage.get_child(0) as WorldEnvironment).environment
		if words[3] == "sea":
			depth = -6.0
			air = (load("res://materials/under_water.tres") as Environment).duplicate()
			(stage.get_child(0) as WorldEnvironment).environment = air
		else:
			air.background_mode = Environment.BG_COLOR
			air.background_color = Color(0.62, 0.72, 0.74)
			air.fog_enabled = false
	for i in range(first, words.size()):
		var s := words[i].split(":")
		var v := s[2].split_floats(",")
		var home := Node3D.new()
		stage.add_child(home)
		var m := Danger.body(self, s[1])
		home.add_child(m)
		home.position.y = depth
		var lift := 0.0
		var aim := 0.0
		for o in s.slice(3):
			var title := o.get_slice("=", 0)
			var amount := float(o.get_slice("=", 1))
			match title:
				"lift": lift = amount
				"aim": aim = amount
				"roll": home.rotation.z = deg_to_rad(amount)
				"motion", "dials", "head", "facing": # one.two.three for more than one number, in hundredths
					var n := o.get_slice("=", 1).split_floats("_")
					m.set_instance_shader_parameter(title, Vector3(n[0], n[1], n[2]) / 100.0 if n.size() == 3 else Vector4(n[0], n[1], n[2], n[3]) / 100.0)
				_: (m.material_override as ShaderMaterial).set_shader_parameter(title, amount)
		look_at_it(Vector3(0, depth + lift, aim), v[0], v[1], v[2])
		await take(words[0].path_join(s[0]))
		for o in s.slice(3):
			var title := o.get_slice("=", 0)
			if title not in ["lift", "aim", "roll", "motion", "dials", "head", "facing"]:
				(m.material_override as ShaderMaterial).set_shader_parameter(title, null)
		home.free()
	quit()
