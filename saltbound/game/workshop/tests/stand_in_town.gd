extends StaticBody3D
## A grey pontoon with all the spots and people of the town that the jobs need, for tests that are not about the town itself.
## Talk to somebody with the button, and it says the first thing there is to say about a job.

const AT := Vector3(262, 0, -430)
const TOP := 1.0
const WHERE := {&"Board": Vector3(0, 0, 3), &"DropOff": Vector3(-4, 0, 3), &"nan": Vector3(4, 0, 3), &"tug": Vector3(6, 0, 3), &"pip": Vector3(8, 0, 3), &"marrow": Vector3(-7, 0, 3), &"cutter": Vector3(-9, 0, 3)}


## Puts it there, and takes the real one out first. Tests that are about the town itself should use the real one, and this only for
## its people while there are none: see people_at().
static func stand(world: Node) -> Node3D:
	for n in world.get_tree().get_nodes_in_group(&"town_place"):
		n.free()
	for n in world.get_tree().get_nodes_in_group(&"town_spots"): # the people too, or whoever asks where Nan is hears it from them
		n.remove_from_group(&"town_spots")
	var one: Node3D = load("res://workshop/tests/stand_in_town.gd").new()
	world.add_child(one)
	return one


## Somebody to talk to at each of the marks in the real town, for as long as nobody lives there. There are people now, so this
## gives back nothing: see talk_to() in kit_for_jobs.gd for how to talk to them.
static func people_at(world: Node, jobs: Jobs) -> Dictionary[StringName, Node3D]:
	var out: Dictionary[StringName, Node3D] = {}
	if world.get_tree().get_first_node_in_group(&"residents"):
		return out
	for who: StringName in [&"nan", &"tug", &"pip", &"marrow", &"cutter"]:
		var one: Area3D = load("res://workshop/tests/stand_in_person.gd").new()
		one.set("who_is_it", who)
		world.add_child(one)
		one.global_position = jobs.place_of(who)
		out[who] = one
	return out


func _init() -> void:
	name = "TownPlace"
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"town_place")
	add_to_group(&"town_spots")
	position = AT
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(24, 1, 10)
	c.shape = box
	c.position.y = TOP - 0.5
	add_child(c)
	var m := MeshInstance3D.new()
	var look := BoxMesh.new()
	look.size = box.size
	m.mesh = look
	m.position = c.position
	add_child(m)
	for who: StringName in [&"nan", &"tug", &"pip", &"marrow", &"cutter"]:
		var one: Area3D = load("res://workshop/tests/stand_in_person.gd").new()
		one.set("who_is_it", who)
		one.position = WHERE[who] + Vector3.UP * TOP
		add_child(one)


func spot(called: StringName) -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, 0.0), (WHERE.get(called, Vector3.ZERO) as Vector3) + Vector3.UP * TOP)


func place_of(resident: StringName) -> Vector3:
	return spot(resident if resident != &"board" else &"Board").origin


func is_in_town(at: Vector3) -> bool:
	return at.distance_to(AT) < 60.0
