extends SceneTree
## Starts one test once the game's own shared scripts are loaded. Used by test.sh.


func _initialize() -> void:
	for word in OS.get_cmdline_user_args():
		var test: Node = (load("res://workshop/tests/%s.gd" % (word if word == "demo" else "test_" + word)) as GDScript).new()
		test.name = "Test"
		root.add_child.call_deferred(test)
