class_name Bunk
extends Thing
## Somewhere to rest. You wake beside it if you pass out, and the shark leaves its floor piece alone.


func prompt(who: Player) -> String:
	return "Rest a while" if who.needs.can_rest() else "You aren't tired yet"


func use(who: Player) -> void:
	if who.needs.can_rest():
		who.needs.until_tired = Needs.AWAKE_FOR
		who.rest(self)


## Where to stand someone who has just got up: on the clear side of the floor piece, facing the sea.
func bedside() -> Transform3D:
	var at := global_transform * Vector3(0.0, 0.05, 0.40)
	return Transform3D(Basis(Vector3.UP, global_rotation.y + PI), at)
