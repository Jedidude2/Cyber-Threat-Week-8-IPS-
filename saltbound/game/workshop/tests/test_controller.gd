extends "res://workshop/tests/test_kit.gd"
## The same things with a controller, plus the menu.


func run() -> void:
	controls.kind = PlayerInput.Kind.CONTROLLER
	controls.controller = 0
	await sticks()
	await buttons()
	await menu()
	await wrong_controller()


func sticks() -> void:
	await put_on_deck(Vector3(-1.0, 0, 1.6))
	stick(JOY_AXIS_LEFT_Y, -0.1)
	await seconds(0.5)
	check("a resting stick does nothing", player.velocity.length() < 0.01, "%.3f m/s" % player.velocity.length())
	stick(JOY_AXIS_LEFT_Y, -0.5)
	await seconds(0.4)
	var half := Vector2(player.velocity.x, player.velocity.z).length()
	stick(JOY_AXIS_LEFT_Y, -1.0)
	await seconds(0.3)
	var full := Vector2(player.velocity.x, player.velocity.z).length()
	stick(JOY_AXIS_LEFT_Y, 0.0)
	check("a gentle push walks slower than a hard push", half > 0.4 and half < full * 0.75 and absf(full - player.walk_speed) < 0.2, "%.1f then %.1f m/s" % [half, full])
	await put_on_deck(Vector3(-1.0, 0, 1.6))
	var yaw := player.yaw
	stick(JOY_AXIS_RIGHT_X, 1.0)
	await seconds(0.5)
	stick(JOY_AXIS_RIGHT_X, 0.0)
	var turned := rad_to_deg(wrapf(yaw - player.yaw, -PI, PI))
	check("the right stick turns right", turned > 60 and turned < 130, "%.0f degrees in half a second" % turned)
	stick(JOY_AXIS_RIGHT_Y, 1.0)
	await seconds(3.0)
	stick(JOY_AXIS_RIGHT_Y, 0.0)
	check("looking down stops at your feet", player.pitch > -1.55 and player.pitch < -1.4, "%.2f" % player.pitch)
	player.pitch = 0.0


func buttons() -> void:
	await put_on_deck(Vector3(-1.0, 0, 1.4))
	button(JOY_BUTTON_A, true)
	await ticks(3)
	button(JOY_BUTTON_A, false)
	var high := 0.0
	for i in 60:
		await get_tree().physics_frame
		high = maxf(high, on_deck().y)
	check("A jumps", high > 0.8, "%.2f m" % high)
	check("button names follow the controller", controls.using_controller and controls.button_name(&"jump") == "A" and controls.button_name(&"pause") == "Menu", controls.button_name(&"jump"))
	button(JOY_BUTTON_B, true)
	await ticks(3)
	button(JOY_BUTTON_B, false)
	await seconds(0.3)
	var low := player.crouching
	button(JOY_BUTTON_B, true)
	await ticks(3)
	button(JOY_BUTTON_B, false)
	await seconds(0.3)
	check("B crouches, and again stands up", low and not player.crouching)
	# sprint: click the left stick while pushing it
	await put_on_deck(Vector3(-1.2, 0, 1.9))
	stick(JOY_AXIS_LEFT_Y, -1.0)
	await ticks(4)
	button(JOY_BUTTON_LEFT_STICK, true)
	await ticks(3)
	button(JOY_BUTTON_LEFT_STICK, false)
	var fast := 0.0
	for i in 22:
		await get_tree().physics_frame
		fast = maxf(fast, Vector2(player.velocity.x, player.velocity.z).length())
	stick(JOY_AXIS_LEFT_Y, 0.0)
	check("clicking the left stick sprints", fast > player.walk_speed + 0.8, "%.1f m/s" % fast)
	# look at the lantern and use it
	await put_on_deck(Vector3(0.5, 0, 1.3))
	var lantern := ship.get_node("Mast/Lantern") as Lantern
	for i in 40:
		var d := lantern.global_position + Vector3(0, 0.14, 0) - player.camera.global_position
		player.yaw = atan2(-d.x, -d.z) - ship.global_rotation.y
		player.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		await get_tree().physics_frame
	var was := lantern.lit
	check("shows a prompt for the lantern", world.hud.use_label.visible and world.hud.use_label.text.contains("[X]"), world.hud.use_label.text)
	button(JOY_BUTTON_X, true)
	await ticks(3)
	button(JOY_BUTTON_X, false)
	await ticks(3)
	check("X puts the lantern out", lantern.lit != was)


func menu() -> void:
	player.pitch = 0.0
	button(JOY_BUTTON_START, true)
	await get_tree().process_frame
	button(JOY_BUTTON_START, false)
	await get_tree().process_frame
	check("Start opens the menu and stops the game", world.menu.visible and get_tree().paused)
	var focus := get_viewport().gui_get_focus_owner()
	check("something is selected straight away", focus != null and focus.name == "Resume", str(focus))
	var upside: bool = get_node("/root/Settings").get("invert_look")
	world.menu.invert.pressed.emit()
	check("the options change when pressed", get_node("/root/Settings").get("invert_look") != upside and world.menu.invert.text.ends_with("On"), world.menu.invert.text)
	world.menu.invert.pressed.emit()
	var seen := {}
	for i in 9: # go down through the list with the D-pad, and round to the top again
		button(JOY_BUTTON_DPAD_DOWN, true)
		await get_tree().process_frame
		button(JOY_BUTTON_DPAD_DOWN, false)
		await get_tree().process_frame
		var f := get_viewport().gui_get_focus_owner()
		if f:
			seen[f.name] = true
	check("the D-pad reaches every option and wraps round", seen.size() == 9, str(seen.keys()))
	button(JOY_BUTTON_DPAD_UP, true)
	await get_tree().process_frame
	button(JOY_BUTTON_DPAD_UP, false)
	await get_tree().process_frame
	check("up from the top goes to the bottom", get_viewport().gui_get_focus_owner() == world.menu.quit, str(get_viewport().gui_get_focus_owner()))
	button(JOY_BUTTON_START, true)
	await get_tree().process_frame
	button(JOY_BUTTON_START, false)
	await get_tree().process_frame
	check("Start closes it again", not world.menu.visible and not get_tree().paused)
	await seconds(0.5)
	check("no leftover jump or crouch after the menu", player.is_on_floor() and not player.crouching)


func wrong_controller() -> void:
	await put_on_deck(Vector3(-1.0, 0, 1.4))
	var e := InputEventJoypadMotion.new()
	e.device = 3
	e.axis = JOY_AXIS_LEFT_Y
	e.axis_value = -1.0
	Input.parse_input_event(e)
	var b := InputEventJoypadButton.new()
	b.device = 3
	b.button_index = JOY_BUTTON_A
	b.pressed = true
	Input.parse_input_event(b)
	key(KEY_W, true)
	await seconds(0.5)
	let_go()
	check("someone else's controller does not move you", player.velocity.length() < 0.05 and player.is_on_floor(), "%.2f m/s" % player.velocity.length())
