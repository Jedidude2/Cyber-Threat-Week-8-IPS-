extends SceneTree
## Pictures of the island animals from close by, while they live their lives. The player stands well off, so they are not afraid.
## godot --path . --script res://workshop/nature_near.gd -- <folder> <width> <height> <name:what:metres:height> ...
## What is one of ghost, rock, hermit, big, skink, monitor, nest, wader, gull.

var _folder := ""


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_folder = a[0]
	root.size = Vector2i(int(a[1]), int(a[2]))
	_run.call_deferred(a.slice(3))


func _run(shots: PackedStringArray) -> void:
	var settings := root.get_node("Settings")
	settings.set("graphics", 3)
	settings.call("apply")
	(load("res://scripts/warm_up.gd") as GDScript).get("_kept")["not now"] = null
	_draw(false)
	change_scene_to_file("res://scenes/world.tscn")
	await process_frame
	await process_frame
	var world := current_scene
	var player: Node3D = world.get("player")
	var free := Camera3D.new()
	free.fov = 46.0
	free.near = 0.05
	free.far = 4000.0
	world.add_child(free)
	(world.get("hud") as Control).visible = false
	await create_timer(1.0).timeout
	for s in shots:
		var part := s.split(":")
		var thing: Variant = null
		for i in 30:
			thing = _find(world, part[1], player)
			if thing != null:
				break
			await create_timer(1.0).timeout
		if thing == null:
			print("ERROR nothing like ", part[1])
			continue
		var at := _where(thing)
		player.call("go_home", Transform3D(Basis.IDENTITY, _ground(world, at + Vector3(6.5, 0, 6.5))))
		for i in 40: # until it comes out
			await create_timer(0.5).timeout
			if thing is Object and "down" in thing and float(thing.get("down")) > 0.1:
				continue
			if i > 3:
				break
		at = _where(thing)
		var yaw: float = thing.get("yaw") if "yaw" in thing else 0.6
		var far := float(part[2])
		var way := Vector3(-sin(yaw + 0.7), 0.0, -cos(yaw + 0.7))
		free.global_position = at + way * far + Vector3.UP * (far * 0.55 if part.size() < 4 else float(part[3]))
		free.look_at(at + Vector3.UP * 0.04 * far)
		free.make_current()
		await process_frame
		_draw(true)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [_folder, part[0]])
		print("saved ", part[0], " ", at)
		_draw(false)
	_draw(true)
	quit()


func _find(world: Node, what: String, player: Node3D) -> Variant:
	match what:
		"ghost", "rock", "hermit", "big":
			for c: Node in world.get_node("Crabs").call("all"):
				if (c.get("big") if what == "big" else not c.get("big") and String(c.get("kind")) == what):
					return c
		"skink", "monitor":
			for l: Object in world.get_node("Lizards").call("all"):
				if bool(l.get("big")) == (what == "monitor"):
					return l
		"nest":
			for n in world.get_node("GullRocks/Things").get_children():
				if String(n.name).begins_with("Nest"):
					return n
		"wader", "gull":
			for b: Object in world.get_node("Birds").call("all"):
				if int(b.get("kind")) == (2 if what == "wader" else 0) and int(b.get("doing")) == 4: # standing
					return b
	return null


func _where(thing: Variant) -> Vector3:
	return (thing as Node3D).global_position if thing is Node3D and not "at" in thing else thing.get("at")


func _ground(world: Node3D, p: Vector3) -> Vector3:
	var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 12.0, p + Vector3.DOWN * 3.0, 1))
	return (hit.position if hit else p) + Vector3.UP * 0.1


func _draw(yes: bool) -> void:
	if RenderingServer.get_current_rendering_driver_name() != "vulkan":
		RenderingServer.render_loop_enabled = yes
