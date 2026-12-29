extends SceneTree
## Looks for glowing specks. One pixel that is "not a number" is smeared into a big white ball by the glow,
## so sweep the camera round the horizon at many moments and count the frames with pure white in them.
## Needs a picture, so no --headless:  ./test.sh horizon


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(480, 270)
	change_scene_to_file("res://scenes/world.tscn")
	await process_frame
	await process_frame
	var warm := load("res://scripts/warm_up.gd") as GDScript
	while warm.get("at_work"): # it draws one of everything first, behind a black screen
		await process_frame
	var world := current_scene
	(world.get("hud") as Control).hide()
	var frames := 140
	for word in OS.get_cmdline_user_args(): # to track down a culprit: hide a node by name, or give a number of frames
		if word.is_valid_int():
			frames = int(word)
		else:
			(world.get_node(word) as Node3D).hide()
	var eye := Camera3D.new()
	eye.fov = 68.0
	eye.near = 0.05
	eye.far = 4000.0
	world.add_child(eye)
	eye.make_current()
	var bad: Array[String] = []
	for i in frames:
		var height := 1.2 + 1.4 * absf(sin(i * 0.37))
		eye.global_position = Vector3(-1.5 + 0.03 * i, height, 1.7 - 0.02 * i)
		var turn := i * TAU / 70.0 if i < 70 else (i - 70) * -0.016 # once right round, then slowly past the far ship and the sun
		eye.rotation = Vector3(-0.03 + 0.05 * sin(i * 0.9), turn, 0.0)
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		var bytes := picture.get_data()
		var white := 0
		for k in range(0, bytes.size(), 9): # every third pixel is plenty: the balls are dozens of pixels wide
			if bytes[k] > 251 and bytes[k + 1] > 251 and bytes[k + 2] > 251:
				white += 1
		if white > 6:
			bad.append("%d (%d)" % [i, white])
			if OS.has_environment("SPECKS"): # a folder to keep the pictures in
				picture.save_png("%s/speck_%d.png" % [OS.get_environment("SPECKS"), i])
	print("  %s  no glowing specks on the horizon   (%d of %d frames had one %s)" % ["ok  " if bad.is_empty() else "FAIL", bad.size(), frames, bad.slice(0, 12)])
	print("horizon: %d passed, %d failed" % [1 if bad.is_empty() else 0, 0 if bad.is_empty() else 1])
	quit(0 if bad.is_empty() else 1)
