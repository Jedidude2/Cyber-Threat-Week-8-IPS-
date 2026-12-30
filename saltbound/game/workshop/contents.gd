extends SceneTree
## Opens every scene named in the file LIST and writes to OUT what each part of it ends up with.
## tools/same_in_the_build.py runs this on the loose game and on the exported one, and compares the two.

const NOT_THESE: Array[StringName] = [&"script", &"scene_file_path", &"owner", &"multiplayer", &"name", &"unique_name_in_owner"]

var _frames := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3: # the parts that always run are not there before that
		return false
	var out := FileAccess.open(OS.get_environment("OUT"), FileAccess.WRITE)
	for title in FileAccess.get_file_as_string(OS.get_environment("LIST")).split("\n", false):
		var scene := load("res://" + title) as PackedScene
		if not scene:
			out.store_line(title + "|.|.|could not be loaded")
			continue
		var top := scene.instantiate()
		_walk(title, top, ".", out)
		top.free()
	out.close()
	return true


func _walk(title: String, node: Node, path: String, out: FileAccess) -> void:
	for p in node.get_property_list():
		if (p.usage as int) & PROPERTY_USAGE_STORAGE and StringName(p.name) not in NOT_THESE:
			out.store_line("%s|%s|%s|%s" % [title, path, p.name, _words(node.get(p.name))])
	for child in node.get_children(true):
		_walk(title, child, path + "/" + str(child.name), out)


## A value in a few words. Lists come with how long they are, because an empty one is what to look out for.
func _words(v: Variant) -> String:
	if v == null:
		return "nothing"
	if v is Object:
		return (v as Object).get_class()
	if v is float:
		return "%.4f" % v
	if v is Dictionary:
		var pairs := ""
		for key: Variant in v:
			pairs += _words(key) + _words(v[key])
		return "Dictionary of %d, %d" % [(v as Dictionary).size(), pairs.hash()]
	if v is Array or typeof(v) >= TYPE_PACKED_BYTE_ARRAY:
		var all := ""
		for x: Variant in v:
			all += _words(x)
		return "%s of %d, %d" % [type_string(typeof(v)), v.size(), all.hash()]
	return "%s %s" % [type_string(typeof(v)), str(v).left(80).replace("\n", " ")]
