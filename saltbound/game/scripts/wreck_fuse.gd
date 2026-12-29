class_name WreckFuse
extends Find
## A fuse as big as a bottle, for the empty holder in the hold of the wreck.


func pose() -> Array[Transform3D]:
	return [Hands.at(Vector3(0.20, -0.20, -0.46), Vector3(62, 18, 0)), Hands.AWAY]


func grips() -> Array[StringName]:
	return [&"thick", &"none"]


func held_at() -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(1.08, 0.31, 0.0)), Vector3(0.20, -0.20, -0.46))


func used(who: Player) -> void:
	who.put_down()


func words(who: Player) -> String:
	return "[%s]  let go" % who.controls.button_name(&"aim")
