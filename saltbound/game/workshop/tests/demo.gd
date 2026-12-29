extends "res://workshop/tests/test_kit.gd"
## A short tour, played by itself, for recording. See record.sh.

const ISLE := Vector3(-27, 0, -50)


func run() -> void:
	seed(4)
	world.hud.set("_hint_time", 100.0) # no list of controls in the picture
	await put_on_deck(Vector3(-1.45, 0, 1.75), 0.0)
	player.pitch = 0.0
	look(-0.35, -0.10, 1.6)
	await seconds(1.4)
	key(KEY_W, true)                      # a few steps across the deck
	await seconds(0.75)
	key(KEY_W, false)
	look(-0.85, 0.30, 0.9)                # up at the lantern
	await seconds(1.5)
	look(0.55, -0.12, 1.0)                # round to the island
	await seconds(1.0)
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	await seconds(0.25)
	key(KEY_SPACE, true)                  # and off the front
	await ticks(4)
	key(KEY_SPACE, false)
	await seconds(2.6)
	let_go()
	# later: under the water in the lagoon
	player.go_home(Transform3D(Basis(Vector3.UP, 0.85), ISLE + Vector3(16.5, -2.0, 19.5)))
	key(KEY_C, true)
	look(0.55, 0.05, 2.6)
	key(KEY_W, true)
	await seconds(1.4)
	key(KEY_C, false)
	await seconds(1.6)
	key(KEY_SPACE, true)                  # up for air
	await seconds(1.7)
	let_go()
	# later: along the beach
	player.go_home(Transform3D(Basis(Vector3.UP, 0.3), ISLE + Vector3(3.0, 2.05, 9.0)))
	await seconds(0.1)
	look(-0.9, -0.02, 3.4)
	key(KEY_W, true)
	await seconds(1.9)
	key(KEY_SHIFT, true)
	await seconds(1.6)
	key(KEY_SPACE, true)
	await ticks(4)
	key(KEY_SPACE, false)
	await seconds(1.4)
	let_go()
	await seconds(0.4)


func look(turn: float, tilt: float, over: float) -> void:
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(player, "yaw", turn, over)
	t.tween_property(player, "pitch", tilt, over)
