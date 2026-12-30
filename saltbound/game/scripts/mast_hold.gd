class_name MastHold
extends Area3D
## The mast in the middle of the raft, to hold on to when the sea gets up. Whoever holds it is not thrown about.
## In fair weather nobody needs it, so then it is out of the way.

const HIGH := 1.32 ## metres above the deck where your hands go


func _physics_process(_delta: float) -> void:
	collision_layer = 8 if Weather.storm > 0.0 or Weather.storm_in < 45.0 or Sea.swell > 0.35 else 0


func prompt(_who: Player) -> String:
	return "Hold on to the mast"


func use(who: Player) -> void:
	who.take_hold(self)
	if who.holding_on == self:
		who.sounds.play("tug", -20.0, 0.06, 0.8)


func let_go(_who: Player) -> void:
	pass


## A step in any direction lets go of it.
func walk(who: Player, push: Vector2) -> Vector2:
	if push.length() > 0.55 or who.controls.take(&"interact") or Vector2(who.global_position.x - global_position.x, who.global_position.z - global_position.z).length() > 1.9:
		who.let_go()
		return push
	return Vector2.ZERO


func words(who: Player) -> String:
	return "You hold on tight      [%s]  let go" % who.controls.button_name(&"interact")


func pose(who: Player) -> Array[Transform3D]:
	var eyes := who.camera.global_transform.affine_inverse()
	var mast := (get_parent() as Node3D).get_global_transform_interpolated()
	var side := mast.basis.inverse() * (who.camera.global_position - mast.origin)
	side = Vector3(side.x, 0.0, side.z).normalized() * 0.10
	var out: Array[Transform3D] = []
	for k in 2:
		out.append(eyes * mast * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), side + Vector3.UP * (HIGH + 0.20 * k)))
	return out


func grips() -> Array[StringName]:
	return [&"fist", &"fist"]
