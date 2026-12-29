class_name AdriftBottle
extends Flotsam
## A corked bottle on its way past, with something rolled up inside. It doesn't go in your pockets: you end up with it in your hand.


func fits(_room: Room) -> bool:
	return true


func refuse(_who: Player) -> void:
	pass


## It comes to your hand. If your hands are full it lies at your feet until they aren't.
func give_to(who: Player, order: int) -> void:
	state = State.TAKEN
	collision_layer = 0
	if get_parent() != drift:
		reparent(drift)
	var from := global_position
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var t := create_tween()
	t.tween_interval(order * 0.11)
	t.tween_method(func(k: float) -> void:
		global_position = from.lerp(who.camera.global_position + who.camera.global_basis * Vector3(0.15, -0.25, -0.45), k * k) + Vector3.UP * sin(k * PI) * 0.35, 0.0, 1.0, 0.24)
	t.tween_callback(func() -> void:
		who.sounds.play("pop", -17.0)
		who.controls.rumble(0.15, 0.0, 0.05)
		var at := who.global_transform.translated_local(Vector3(0, 0.9, 0)) if who.ship == null else Transform3D(who.global_basis, who.global_position + Vector3.UP * 0.5)
		var bottle := Loose.of(who).drop(&"map_bottle", at)
		who.take_up(bottle)
		who.grabbed.emit(self)
		queue_free())
