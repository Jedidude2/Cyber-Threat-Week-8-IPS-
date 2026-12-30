extends Area3D
## Somebody to talk to in the stand-in town. The button says the first thing there is to say, or the one that "says" names.

var who_is_it := &"nan"
var says := "" ## the beginning of what to say, if not just the first thing
var said: Array[String] = []


func _init() -> void:
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, 1.7, 0.5)
	c.shape = box
	c.position.y = 0.85
	add_child(c)


func options(who: Player) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for n in get_tree().get_nodes_in_group(&"talkers"):
		all.append_array(n.call(&"options_for", who_is_it, who))
	return all


func prompt(who: Player) -> String:
	return "Talk to %s (%d)" % [who_is_it, options(who).size()]


func use(who: Player) -> void:
	for one in options(who):
		if says == "" or String(one.say).begins_with(says):
			said.append(one.say)
			(one["do"] as Callable).call()
			return
