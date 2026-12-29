class_name SmallFind
extends Area3D
## A coin, a tooth, a ring or a medal lying in the sand. It glints now and then. Press the button and it is in your pocket.

@export var kind := &"old_coin" ## its name in Catalogue.GOODS

var _gone := false


func prompt(_who: Player) -> String:
	return "Pick up the " + Catalogue.GOODS[kind].to_lower()


func usable(_who: Player) -> bool:
	return not _gone


func use(who: Player) -> void:
	if _gone:
		return
	if who.pockets.add(kind, 1) > 0:
		return # no room, and the screen says so
	_gone = true
	collision_layer = 0
	who.sounds.play("coins", -15.0, 0.06)
	who.sounds.play("pop", -19.0, 0.0, 1.25)
	who.controls.rumble(0.1, 0.0, 0.06)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var from := global_position
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		global_position = from.lerp(who.camera.global_position + Vector3.DOWN * 0.35, k * k) + Vector3.UP * sin(k * PI) * 0.25, 0.0, 1.0, 0.24)
	t.tween_callback(queue_free)


## It jumps out of the last spadeful and lands on the heap.
func pop_up() -> void:
	var look := $Look as Node3D
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		look.position.y = sin(k * PI) * 0.45
		look.rotation = Vector3(k * TAU * 1.5, k * 5.0, 0.0), 0.0, 1.0, 0.55)
	t.tween_callback(func() -> void: look.transform = Transform3D(Basis.from_euler(Vector3(0.3, 0.6, 0.1)), Vector3.ZERO))
