extends "res://workshop/tests/test_kit.gd"
## A short tour, played by itself, for recording. See record.sh.

const ISLE := Vector3(-27, 0, -50)
const UPSTREAM := 1.92 ## facing the way things come from


func run() -> void:
	seed(4)
	world.hud.set("_hint_time", 100.0) # no list of controls in the picture
	await a_raft_worth_showing()
	await the_hook()
	await off_the_front()
	await under_water()
	await along_the_beach()


## What a raft looks like after an hour or so.
func a_raft_worth_showing() -> void:
	await raft([Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1)])
	for y: int in [-1, 0]:
		ship.deck.add_floor(&"net", Vector2i(-2, y))
	ship.deck.add_thing(&"bunk", Vector2i(1, -1), 1)
	ship.deck.add_thing(&"still", Vector2i(1, 0), 3)
	ship.deck.add_thing(&"locker", Vector2i(0, -1), 0)
	give({&"timber": 7, &"plastic": 5, &"rope": 3})


## Three things come past in a row, and one throw gets the lot.
func the_hook() -> void:
	await put_on_deck(Vector3(-0.9, 0, 2.3), UPSTREAM - 1.1)
	clear_the_sea()
	var out := -Vector3(world.drift.flow.x, 0, world.drift.flow.y).normalized() # they drift straight at you, so they stay in line
	for i in 3:
		var f := world.drift.make([&"crate", &"plank", &"can"][i])
		f.global_position = player.global_position + out * (15.0 - i * 2.4)
		f.settle()
	player.pitch = -0.1
	look(UPSTREAM, -0.12, 1.5)
	await seconds(1.6)
	var far := world.drift.all[0]
	var spot := far.global_position + Vector3(world.drift.flow.x, 0, world.drift.flow.y) * 1.2
	var d := spot - player.camera.global_position
	look(atan2(-d.x, -d.z) - ship.global_rotation.y, atan2(d.y, Vector2(d.x, d.z).length()), 0.5)
	await seconds(0.2)
	mouse(MOUSE_BUTTON_LEFT, true)
	await seconds(0.58)
	mouse(MOUSE_BUTTON_LEFT, false)
	await seconds(1.4)
	mouse(MOUSE_BUTTON_LEFT, true) # and pull until it is back in your hands
	for i in 60 * 6:
		await get_tree().physics_frame
		if i > 20 and player.hands.hook.state == HookTool.State.IN_HAND:
			break
	mouse(MOUSE_BUTTON_LEFT, false)
	await seconds(0.8)
	print("  one throw makes it %s" % Catalogue.in_words(player.pockets.goods))


func off_the_front() -> void:
	look(-0.5, -0.32, 1.3) # over the raft
	await seconds(2.2)
	look(0.0, 0.02, 0.8) # and past the mast to the island
	await seconds(0.7)
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	await seconds(0.72)
	key(KEY_SPACE, true)
	await ticks(4)
	key(KEY_SPACE, false)
	await seconds(2.6)
	let_go()


func under_water() -> void:
	player.go_home(Transform3D(Basis(Vector3.UP, 0.85), ISLE + Vector3(16.5, -2.0, 19.5)))
	key(KEY_C, true)
	look(0.55, 0.05, 2.6)
	key(KEY_W, true)
	await seconds(1.4)
	key(KEY_C, false)
	await seconds(1.6)
	key(KEY_SPACE, true) # up for air
	await seconds(1.7)
	let_go()


func along_the_beach() -> void:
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
	t.tween_property(player, "yaw", player.yaw + wrapf(turn - player.yaw, -PI, PI), over)
	t.tween_property(player, "pitch", tilt, over)
