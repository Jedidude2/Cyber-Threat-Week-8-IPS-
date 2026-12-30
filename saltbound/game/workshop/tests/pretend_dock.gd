extends Node3D
## A flat dock for the tests of the stakeout, with the same marks as the real one, a long way from anything else. Its boards are
## 0.9 m over the water. It answers the same questions as the town does.

const AT := Vector3(262, 0, -430)
const M := 0.9
const SPOTS := {
	"Board": Vector3(-30, M, 2), "DropOff": Vector3(-28, M, 3), "Nan": Vector3(-26, M, 2), "Nan_night": Vector3(-26, M, 2), "Tug": Vector3(-24, M, 2), "Tug_night": Vector3(-24, M, 2),
	"Locker_1": Vector3(3.4, M, 1.1), "Locker_2": Vector3(5.4, M, 1.1), "Locker_3": Vector3(7.4, M, 1.1),
	"Hide_1": Vector3(12.3, M, 2.7), "Hide_2": Vector3(-5.3, M, 7.6), "Hide_3": Vector3(-7.2, M, 14.3),
	"Thief_1": Vector3(13.6, M, 3.6), "Thief_2": Vector3(10.0, M, 4.2), "Thief_3": Vector3(5.4, M, 2.0), "Thief_4": Vector3(-1.5, M, 3.0), "Thief_5": Vector3(-6.2, M, 10.0), "Thief_6": Vector3(-5.4, M, 27.0),
}


func _ready() -> void:
	add_to_group(&"town_place")
	add_to_group(&"town_spots")
	position = AT
	for one: Array in [[Vector3(-8, 0.4, 4), Vector3(48, 1.0, 9)], [Vector3(-6, 0.4, 18), Vector3(4, 1.0, 20)]]:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = one[1]
		shape.shape = box
		body.add_child(shape)
		body.position = one[0]
		add_child(body)


func spot(title: String) -> Transform3D:
	var turned := Basis(Vector3.UP, PI) if title.begins_with("Locker") else Basis.IDENTITY
	return global_transform * Transform3D(turned, SPOTS.get(title, Vector3(-20, M, 3)))


func has_spot(title: String) -> bool:
	return SPOTS.has(title)


func is_in_town(at: Vector3) -> bool:
	var p := to_local(at)
	return absf(p.x) < 34.0 and p.z > -2.0 and p.z < 30.0


func how_far(at: Vector3) -> float:
	return 0.0 if is_in_town(at) else to_local(at).length()


## Round the corner by the jetty if that is where they are going.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out: PackedVector3Array = []
	var corner := to_global(Vector3(-6.0, M, 7.0))
	if (to_local(from).z > 9.0) != (to_local(to).z > 9.0):
		out.append(corner)
	out.append(to)
	return out


func place_of(resident: StringName) -> Vector3:
	return spot(String(resident).capitalize() + "_night").origin
