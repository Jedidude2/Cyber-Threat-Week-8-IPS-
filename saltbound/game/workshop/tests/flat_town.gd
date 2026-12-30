extends StaticBody3D
## A flat grey town with every spot the people need, for tests that run without the real one. The real one is used if it is there.
## It stands where the town stands and is turned the same way, so nothing else has to know.

const TOP := 1.0
const WHERE := {"Nan": Vector3(-6, 0, 6), "Nan_night": Vector3(-11, 0, -6), "Tug": Vector3(9, 0, 5), "Tug_night": Vector3(-9, 0, -6), "Pip": Vector3(3, 0, -4), "Pip_night": Vector3(13, 0, -10),
	"Marrow": Vector3(-14, 0, 0), "Cutter": Vector3(14, 0, -2), "Board": Vector3(0, 0, 9), "Berth": Vector3(0, -1, 24), "OwnBerth": Vector3(18, -1, 20), "DropOff": Vector3(4, 0, 9),
	"TowIn": Vector3(-24, -1, 8), "Watch_1": Vector3(-17, 0, 12), "Watch_2": Vector3(17, 0, 12), "Locker_1": Vector3(-18, 0, -14), "Locker_2": Vector3(0, 0, -14), "Locker_3": Vector3(18, 0, -14),
	"Hide_1": Vector3(-18, 0, -10), "Hide_2": Vector3(6, 0, -14), "Hide_3": Vector3(18, 0, -6)}
const DOES: Array[StringName] = [&"stand", &"work", &"sit", &"sit", &"sweep", &"fish", &"carry", &"lean", &"work", &"sit", &"stand", &"lean", &"work", &"stand", &"sit", &"stand", &"fish", &"stand"]


func _init() -> void:
	name = "TownPlace"
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"town_place")
	transform = Transform3D(Basis(Vector3.UP, deg_to_rad(24.0)), Vector3(262, 0, -476))
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(44, 1, 34)
	c.shape = box
	c.position.y = TOP - 0.5
	add_child(c)
	var m := MeshInstance3D.new()
	var look := BoxMesh.new()
	look.size = box.size
	m.mesh = look
	m.position = c.position
	add_child(m)
	var spots := Node3D.new()
	spots.name = "Spots"
	add_child(spots)
	for called: String in WHERE:
		_mark(spots, called, WHERE[called], 180.0) # looking out over the front, towards the raft
	for i in DOES.size():
		var at := _mark(spots, "Crowd_%02d" % (i + 1), Vector3(-19.0 + (i % 9) * 4.6, 0, -11.5 if i < 9 else 14.5), 180.0 if i < 9 else 0.0)
		at.set_meta(&"does", DOES[i])
		at.set_meta(&"when", "day" if i % 5 == 1 else ("night" if i % 7 == 5 else "always"))


func _mark(under: Node3D, called: String, at: Vector3, turned: float) -> Marker3D:
	var one := Marker3D.new()
	one.name = called
	one.position = at + Vector3.UP * TOP
	one.rotation.y = deg_to_rad(turned)
	under.add_child(one)
	return one


func spot(called: StringName) -> Transform3D:
	var one := get_node_or_null("Spots/" + String(called)) as Marker3D
	return one.global_transform if one else global_transform


func is_in_town(at: Vector3) -> bool:
	var here := to_local(at)
	return absf(here.x) < 22.5 and absf(here.z) < 17.5 and at.y > -0.5
