extends SceneTree
## What a view costs: how many things are drawn, how many triangles, and how long the scripts take while you stand there.
## Run:  xvfb-run godot --path game --fixed-fps 60 --rendering-method gl_compatibility --rendering-driver opengl3 --script res://workshop/cost.gd [-- name ...]

const VIEWS := { # where you stand, measured from Container Town unless it says so, and which way you look
	"home": [Vector3.INF, 0.0, 0.0],
	"approach": [Vector3(-40, 0.2, 110), 0.0, 0.0],
	"berth": [Vector3(-56, 0.9, 29), 15.0, 3.0],
	"market": [Vector3(-40, 0.9, 23), 95.0, 0.0],
	"market_back": [Vector3(-72, 0.9, 23), -90.0, 0.0],
	"deck": [Vector3(-57, 8.7, 1), 80.0, 2.0],
	"deck_front": [Vector3(-57, 8.7, 1), -90.0, 2.0],
	"stacks": [Vector3(10, 13.9, 9), 100.0, -8.0],
	"bridge": [Vector3(-91, 24.3, 1), -90.0, -10.0],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	(load("res://scripts/warm_up.gd") as GDScript).get("_kept")["not now"] = null
	change_scene_to_file("res://scenes/world.tscn")
	await process_frame
	await process_frame
	var world := current_scene
	var player: Node3D = world.get("player")
	var town := get_first_node_in_group(&"town_place") as Node3D
	var names := OS.get_cmdline_user_args()
	for view: String in VIEWS:
		if not names.is_empty() and not view in names:
			continue
		var v: Array = VIEWS[view]
		if (v[0] as Vector3).is_finite():
			player.call("go_home", town.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(v[1])), v[0]))
			player.set("pitch", deg_to_rad(v[2]))
		for hour: float in [10.0, 21.5]:
			root.get_node("Weather").set("hour", hour)
			RenderingServer.render_loop_enabled = false # needs --fixed-fps 60. Without a graphics card every picture takes a second
			for i in 90:
				await process_frame
			var from := Time.get_ticks_usec()
			for i in 120:
				await process_frame
			var took := (Time.get_ticks_usec() - from) / 120000.0
			RenderingServer.render_loop_enabled = true
			for i in 3:
				await process_frame
			var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			print("cost %-12s hour %4.1f  %4d draw calls  %4d thousand triangles   %.1f ms a step for scripts and physics on this slow machine, %d things" % [view, hour, calls, tris / 1000, took, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	print("video memory %d MB, textures %d MB" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576])
	quit()
