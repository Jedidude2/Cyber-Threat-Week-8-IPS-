extends "res://workshop/tests/test_kit.gd"
## What people feel in their hands: patterns that overlap, on the right controller, as strong as they asked for.

var two: Player


func _init() -> void:
	peaceful = true


func run() -> void:
	controls.kind = PlayerInput.Kind.CONTROLLER
	controls.controller = 0
	two = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	two.number = 1
	world.add_child(two)
	two.controls.kind = PlayerInput.Kind.CONTROLLER
	two.controls.controller = 1
	two.go_home(Transform3D(Basis.IDENTITY, ship.to_global(Vector3(0.8, 0.1, 0.8))))
	world.players.append(two)
	for pad in 2:
		button(JOY_BUTTON_RIGHT_SHOULDER, true, pad)
	await ticks(3)
	for pad in 2:
		button(JOY_BUTTON_RIGHT_SHOULDER, false, pad)
	await ticks(3)
	check("each of them has a controller", controls.using_controller and two.controls.using_controller)
	await shapes()
	await together()
	await going_on()
	await how_strong()
	await plain()
	await for_the_eye()


func motors(pad := 0) -> Vector2:
	return Input.get_joy_vibration_strength(pad)


## Watches both controllers for a while. Gives back the most each motor did and how many separate knocks there were.
func watch(long: float) -> Dictionary:
	var most: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
	var knocks := 0
	var up := false
	for i in roundi(long * 60.0):
		await get_tree().process_frame
		for pad in 2:
			most[pad] = most[pad].max(motors(pad))
		var on := motors().y > 0.2
		knocks += int(on and not up)
		up = on
	return {"most": most, "knocks": knocks}


func shapes() -> void:
	print("patterns")
	var broken := ""
	for what in Feel.PATTERNS:
		var last := -1.0
		for p: Vector3 in Feel.PATTERNS[what]:
			if p.x <= last or p.y < 0.0 or p.y > 1.0 or p.z < 0.0 or p.z > 1.0:
				broken += " " + what
			last = p.x
		if Feel.PATTERNS[what][0].x != 0.0 or last > 1.2:
			broken += " " + what
	check("every pattern is written properly", broken == "", broken)
	Feel.play(player, &"heartbeat")
	var saw := await watch(0.6)
	check("a heartbeat is two soft thumps", saw.knocks == 2 and saw.most[0].y > 0.3 and saw.most[0].y < 0.6, "%d thumps, %.2f" % [saw.knocks, saw.most[0].y])
	check("and only one of you feels it", saw.most[1] == Vector2.ZERO)
	check("then the motors stand still", motors() == Vector2.ZERO)
	Feel.play(player, &"spear_hit")
	await ticks(2)
	check("a spear that hits is a hard knock", motors().y > 0.9, str(motors()))
	saw = await watch(0.5)
	check("and a shiver after it", saw.most[0].x > 0.4)
	await seconds(0.4)
	Feel.play(player, &"no_such_thing")
	Feel.hold(player, &"no_such_thing", 1.0)
	Feel.play(null, &"bite")
	check("a name nobody knows does nothing", (await watch(0.2)).most[0] == Vector2.ZERO)


func together() -> void:
	print("at the same time")
	Feel.play(two, &"heartbeat", 0.8)
	Feel.play(player, &"bite")
	Feel.play(player, &"thud")
	Feel.play(player, &"sting")
	var saw := await watch(0.3)
	check("three at once are added up, and never past the top", saw.most[0].x > 0.9 and saw.most[0].y > 0.9 and saw.most[0].x <= 1.0 and saw.most[0].y <= 1.0, str(saw.most[0]))
	check("while the other one feels only their own", saw.most[1].y > 0.2 and saw.most[1].y < 0.5, str(saw.most[1]))
	await watch(1.0)
	Feel.play(player, &"tap")
	saw = await watch(0.2)
	var alone: float = saw.most[0].y
	Feel.hold(player, &"fish_run", 0.6)
	Feel.play(player, &"tap")
	saw = await watch(0.2)
	check("a small one still shows on top of another", saw.most[0].y > alone + 0.1, "%.2f and %.2f" % [alone, saw.most[0].y])
	await watch(0.4)


func going_on() -> void:
	print("ones that go on")
	var low := 0.0
	var high := 0.0
	for i in 60:
		Feel.hold(player, &"band", i / 60.0)
		await get_tree().process_frame
		if i < 20:
			low = maxf(low, motors().x)
		high = maxf(high, motors().x)
	check("a band pulls harder the further it is drawn", low > 0.02 and high > low * 1.8, "%.2f then %.2f" % [low, high])
	Feel.stop(player, &"band")
	await ticks(3)
	check("and stops when it is let go", motors() == Vector2.ZERO, str(motors()))
	for i in 10:
		Feel.hold(player, &"fish_run", 1.0)
		await get_tree().process_frame
	await seconds(0.6)
	check("one that somebody forgot dies away by itself", motors() == Vector2.ZERO)
	var on_beat := 0.0
	var off_beat := 1.0
	for i in 60:
		Feel.hold(player, &"fish_run", 1.0, PI * 0.5 if i % 20 < 10 else -PI * 0.5)
		await get_tree().process_frame
		if i % 20 == 8:
			on_beat = maxf(on_beat, motors().y)
		elif i % 20 == 18:
			off_beat = minf(off_beat, motors().y)
	check("it can keep time with a tail", on_beat > 0.7 and off_beat < 0.45, "%.2f and %.2f" % [on_beat, off_beat])
	Feel.hold(player, &"fish_run", 1.0)
	await ticks(3)
	button(JOY_BUTTON_START, true)
	await ticks(3)
	button(JOY_BUTTON_START, false)
	await ticks(3)
	check("the menu stops the shaking", get_tree().paused and motors() == Vector2.ZERO)
	button(JOY_BUTTON_START, true)
	await ticks(3)
	button(JOY_BUTTON_START, false)
	await seconds(0.3)
	check("and it doesn't start again by itself", not get_tree().paused and motors() == Vector2.ZERO)


func how_strong() -> void:
	print("how strong")
	var settings := get_node("/root/Settings")
	var got: Array[float] = []
	for strength in 3:
		settings.set("rumble", strength)
		Feel.play(player, &"thud")
		got.append((await watch(0.8)).most[0].y)
	check("off is off, soft is soft and full is full", got[0] == 0.0 and got[1] > 0.4 and got[1] < 0.6 and got[2] > 0.95, str(got))
	settings.set("rumble", 0)
	Feel.play(player, &"thud")
	await ticks(3)
	check("with it off you see it instead", (player.hud.get_node("FeelEdge") as Control).visible)
	settings.set("rumble", 2)
	await seconds(1.0)
	button(JOY_BUTTON_START, true)
	await ticks(3)
	button(JOY_BUTTON_START, false)
	await ticks(3)
	for i in 12:
		if get_viewport().gui_get_focus_owner() and get_viewport().gui_get_focus_owner().name == &"Rumble":
			break
		button(JOY_BUTTON_DPAD_DOWN, true)
		await ticks(3)
		button(JOY_BUTTON_DPAD_DOWN, false)
		await ticks(3)
	button(JOY_BUTTON_A, true)
	await ticks(3)
	button(JOY_BUTTON_A, false)
	await ticks(2)
	check("the menu has a line for it", settings.get("rumble") == 0 and world.menu.rumble.text.contains("Off"), world.menu.rumble.text)
	button(JOY_BUTTON_DPAD_RIGHT, true)
	await ticks(3)
	button(JOY_BUTTON_DPAD_RIGHT, false)
	await ticks(1)
	check("and the controller answers with how strong it will be", settings.get("rumble") == 1 and motors().y > 0.3 and motors().y < 0.6, str(motors()))
	settings.set("rumble", 2)
	button(JOY_BUTTON_START, true)
	await ticks(3)
	button(JOY_BUTTON_START, false)
	await seconds(0.3)


func plain() -> void:
	print("a plain buzz")
	controls.rumble(0.4, 0.9, 0.18)
	await ticks(2)
	check("rumble() still works", is_equal_approx(motors().x, 0.4) and is_equal_approx(motors().y, 0.9), str(motors()))
	await seconds(0.3)
	check("for as long as it was told", motors() == Vector2.ZERO)


func for_the_eye() -> void:
	print("with a mouse")
	controls.kind = PlayerInput.Kind.KEYBOARD
	await tap(KEY_C)
	await ticks(3)
	var edge: Control = player.hud.get_node("FeelEdge")
	check("nothing at the edge of the picture while nothing happens", not edge.visible and not controls.using_controller)
	var still := player.hands.position
	Feel.play(player, &"bite")
	await ticks(3)
	check("a bite jumps in from the edge", edge.visible and motors() == Vector2.ZERO)
	check("and shoves your hands", player.hands.position.distance_to(still) > 0.004, "%.1f mm" % (player.hands.position.distance_to(still) * 1000.0))
	await seconds(1.5)
	check("then it is gone", not edge.visible)
