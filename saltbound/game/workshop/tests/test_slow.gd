extends "res://workshop/tests/test_kit.gd"
## The game on a computer that only manages two pictures a second. Nothing may fly apart.

var _worst := 0.0


func _init() -> void:
	peaceful = true


## Runs after everything else has moved, so the eyes and the feet are from the same moment.
func _process(_delta: float) -> void:
	process_priority = 1000
	if is_instance_valid(player):
		var out := absf(player.camera.global_position.y - player.get_global_transform_interpolated().origin.y - player.eyes)
		_worst = maxf(_worst, out if is_finite(out) else INF)


func run() -> void:
	await put_on_deck(Vector3(-0.8, 0, 0.9))
	_worst = 0.0
	var landings := [0]
	player.landed.connect(func(_speed: float) -> void: landings[0] += 1)
	for i in 5:
		key(KEY_SPACE, true)
		await get_tree().process_frame
		key(KEY_SPACE, false)
		for k in 14:
			await get_tree().process_frame
	check("your view stays on your shoulders when you land", landings[0] >= 4 and _worst < 0.3, "%d landings, at most %.2f m out" % [landings[0], _worst])
	check("still aboard after jumping about", player.ship == ship and absf(on_deck().y) < 0.05, "%.3f m" % on_deck().y)
	key(KEY_W, true)
	for i in 60:
		await get_tree().process_frame
	key(KEY_W, false)
	check("walks off the raft and floats", player.mode == Player.Mode.SWIM and player.global_position.is_finite() and player.camera.global_position.distance_to(player.global_position) < 3.0,
		"%.1f m from the raft" % player.global_position.distance_to(ship.global_position))
	var parts := world.find_children("*", "Node3D", true, false)
	var lost := parts.filter(func(n: Node3D) -> bool: return not n.global_position.is_finite() or n.global_position.length() > 5000.0)
	check("nothing else flew away", lost.is_empty(), "%d things checked %s" % [parts.size(), lost])
