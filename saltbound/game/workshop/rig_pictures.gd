extends SceneTree
## Takes pictures of the raft's own gear, from places measured on the raft itself.
## Run:  godot --path game --script res://workshop/rig_pictures.gd -- <folder> <width> <height> <shot> [shot ...]
## A shot is  name:x,y,z:x,y,z[:seconds]  the eye and what it looks at, on the raft, or  name:eyes[:seconds]  for the player's own.
## These change something for the shots after them:
##   on:sail,0,0,2   stands something on a piece, turned that way     cells:4,3   a bigger raft      up:1  sets every sail
##   boom:90  turns every boom        free:1  the anchor is up        go:x,z  speed in metres a second      turn:20  the tiller
##   me:x,z:yaw,pitch  puts the player there       tool:paddle       hold:use_tool  keeps a button down     press:interact
##   at:x,z   puts the raft there       hour:12   wind:5,2           load:x,z,kilos  something heavy
##   shark:x,y,z:90   the raft's shark is there, turned that way        body:on   shows how others see the player

var _load := Vector3.ZERO
var _go := Vector2.ZERO


func _initialize() -> void:
	_run.call_deferred()


func _physics_process(_delta: float) -> bool:
	var world: Variant = current_scene # by no name of its own, or it would be read before the sea is there
	if world and world.get("ship"):
		if _load != Vector3.ZERO:
			world.ship.add_weight(world.ship.to_global(Vector3(_load.x, 0, _load.y)), _load.z)
		if _go != Vector2.ZERO:
			world.ship.velocity = _go
	return false


func _pair(s: String) -> Vector2:
	var p := s.split_floats(",")
	return Vector2(p[0], p[1])


func _three(s: String) -> Vector3:
	var p := s.split_floats(",")
	return Vector3(p[0], p[1], p[2])


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(int(a[1]), int(a[2]))
	(load("res://scripts/warm_up.gd") as GDScript).get("_kept")["not now"] = null
	change_scene_to_file("res://scenes/world.tscn")
	await process_frame
	await process_frame
	var world: Variant = current_scene
	var ship: Variant = world.ship
	var me: Variant = world.player
	world.shark.process_mode = Node.PROCESS_MODE_DISABLED
	var free := Camera3D.new()
	free.fov = 60.0
	free.near = 0.05
	free.far = 4000.0
	free.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(free)
	RenderingServer.render_loop_enabled = false
	for i in range(3, a.size()):
		var s := a[i].split(":")
		match s[0]:
			"on":
				var p := s[1].split(",")
				ship.deck.add_thing(StringName(p[0]), Vector2i(int(p[1]), int(p[2])), int(p[3]))
				continue
			"cells":
				var c := _pair(s[1])
				for x in int(c.x):
					for y in int(c.y):
						var cell := Vector2i(x - int(c.x) / 2, y - int(c.y) / 2)
						if not ship.deck.floors.has(cell):
							ship.deck.add_floor(&"floor", cell)
				continue
			"up", "boom":
				for t in ship.deck.things():
					if t.kind == &"sail":
						t.set("up" if s[0] == "up" else "angle", float(s[1]) if s[0] == "up" else deg_to_rad(float(s[1])))
				continue
			"turn":
				for t in ship.deck.things():
					if t.kind == &"tiller":
						t.set("_want", float(s[1]))
						t.set("blade", float(s[1]) * 0.6)
				continue
			"free":
				ship.get_node("Anchor").state = 2
				ship.set_free()
				continue
			"go":
				_go = _pair(s[1])
				continue
			"at":
				var p := _pair(s[1])
				ship.put_at(p, float(s[2]) if s.size() > 2 else 0.0)
				me.go_home(world.home_spot())
				continue
			"load":
				_load = _three(s[1])
				continue
			"hour", "rain", "wind":
				root.get_node("Weather").call("pose", s[0], s[1])
				continue
			"body": # shows how others see the player
				world.call("_give_a_body", me)
				continue
			"shark": # shows it there, measured on the raft, turned that way
				world.shark.show()
				world.shark.global_transform = ship.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(float(s[2]))), _three(s[1]))
				continue
			"tool":
				me.hands.give(StringName(s[1]))
				continue
			"me":
				var p := _pair(s[1])
				var y := _pair(s[2])
				me.go_home(Transform3D(Basis(Vector3.UP, ship.global_rotation.y + deg_to_rad(y.x)), ship.to_global(Vector3(p.x, 0.05, p.y))))
				for k in 20:
					await physics_frame
				me.yaw = deg_to_rad(y.x)
				me.pitch = deg_to_rad(y.y)
				continue
			"look":
				var y := _pair(s[1])
				me.yaw = deg_to_rad(y.x)
				me.pitch = deg_to_rad(y.y)
				continue
			"winch": # goes and stands at it, looking at it
				var w: Node3D = ship.get_node("Anchor").winch
				var inside: Vector3 = w.transform * Vector3(-0.42, 0, 0.75)
				me.go_home(Transform3D(Basis(Vector3.UP, ship.global_rotation.y), ship.to_global(inside + Vector3.UP * 0.05)))
				for k in 20:
					await physics_frame
				var d: Vector3 = w.global_transform * Vector3(0, 0.3, -0.1) - me.camera.global_position
				me.yaw = atan2(-d.x, -d.z) - ship.global_rotation.y
				me.pitch = atan2(d.y, Vector2(d.x, d.z).length())
				continue
			"breeze": # a wind that stays as it is
				root.get_node("Weather").process_mode = Node.PROCESS_MODE_DISABLED
				root.get_node("Weather").set("wind", _pair(s[1]))
				continue
			"let":
				for m: MouseButton in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
					var e := InputEventMouseButton.new()
					e.button_index = m
					Input.parse_input_event(e)
				var k := InputEventKey.new()
				k.physical_keycode = KEY_E
				k.keycode = KEY_E
				Input.parse_input_event(k)
				continue
			"hold", "press":
				var buttons := {"use_tool": MOUSE_BUTTON_LEFT, "aim": MOUSE_BUTTON_RIGHT}
				if buttons.has(s[1]):
					var e := InputEventMouseButton.new()
					e.button_index = buttons[s[1]]
					e.pressed = true
					Input.parse_input_event(e)
				else:
					var k := InputEventKey.new()
					k.physical_keycode = OS.find_keycode_from_string(s[2]) if s.size() > 2 else KEY_E
					k.keycode = k.physical_keycode
					k.pressed = true
					Input.parse_input_event(k)
					if s[0] == "press":
						for n in 4:
							await physics_frame
						var up := k.duplicate() as InputEventKey
						up.pressed = false
						Input.parse_input_event(up)
				continue
		var eyes := s[1] == "eyes"
		var wait := float(s[2]) if eyes and s.size() > 2 else (float(s[3]) if s.size() > 3 else 1.0)
		for n in roundi(wait * 60.0):
			await physics_frame
		world.hud.visible = eyes
		if eyes:
			me.camera.make_current()
		else:
			var there: Transform3D = ship.global_transform
			free.look_at_from_position(there * _three(s[1]), there * _three(s[2]))
			free.make_current()
			free.cull_mask = 0xFFFFF & ~(0b11 << 10) # without what is meant for one person's eyes
		RenderingServer.render_loop_enabled = true
		for n in 3:
			await process_frame
			if not eyes:
				free.look_at_from_position(ship.global_transform * _three(s[1]), ship.global_transform * _three(s[2]))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [a[0], s[0]])
		print("saved ", s[0])
		RenderingServer.render_loop_enabled = false
	quit()
