extends SceneTree
## Starts one test once the game's own shared scripts are loaded. Used by test.sh.


func _initialize() -> void:
	for word in OS.get_cmdline_user_args().slice(0, 1 if "listen" in OS.get_cmdline_user_args() or "playthrough" in OS.get_cmdline_user_args() else 99):
		var file := load("res://workshop/tests/%s.gd" % (word if word in ["demo", "listen", "playthrough", "hitch"] else "test_" + word)) as GDScript
		if file == null or not file.can_instantiate(): # a mistake in the test. Say so now, and not when the time is up
			quit(2)
			return
		var test: Node = file.new()
		test.name = "Test"
		root.add_child.call_deferred(test)
