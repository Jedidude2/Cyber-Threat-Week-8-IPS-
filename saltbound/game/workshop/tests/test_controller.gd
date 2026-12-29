extends "res://workshop/tests/test_kit.gd"
## The same things with a controller, plus the menu.


func _init() -> void:
	peaceful = true
	has_a_pad = false


func run() -> void:
	controls.kind = PlayerInput.Kind.CONTROLLER
	controls.controller = 0
	await sticks()
	await buttons()
	await menu()
	await wrong_controller()


func sticks() -> void:
	await put_on_deck(Vector3(-0.8, 0, 1.0))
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
	await put_on_deck(Vector3(-0.8, 0, 1.0))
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
	await put_on_deck(Vector3(-0.8, 0, 1.0))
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
	await put_on_deck(Vector3(-0.9, 0, 1.2))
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
	await put_on_deck(Vector3(0.5, 0, 1.2))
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
	var settings := get_node("/root/Settings")
	for pad: int in [0, 4]: # a computer can number its controllers any way it likes
		var who := " (controller number %d)" % pad
		controls.controller = pad # someone else's Start would ask to join
		await press(JOY_BUTTON_START, pad)
		check("Start opens the menu and stops the game" + who, world.menu.visible and get_tree().paused)
		check("something is selected straight away" + who, picked() == "Resume", picked())
		var seen := {}
		var lines := lines_in_menu()
		for i in lines: # go down through the list with the D-pad, and round to the top again
			await press(JOY_BUTTON_DPAD_DOWN, pad)
			seen[picked()] = true
		check("the D-pad reaches every option and wraps round" + who, lines >= 10 and seen.size() == lines and picked() == "Resume", str(seen.keys()))
		await press(JOY_BUTTON_DPAD_UP, pad)
		check("up from the top goes to the bottom" + who, picked() == "Quit", picked())
		await go_to("Invert", pad)
		var was: bool = settings.get("invert_look")
		await press(JOY_BUTTON_A, pad)
		check("A presses the selected option" + who, settings.get("invert_look") != was and world.menu.visible, world.menu.invert.text)
		await press(JOY_BUTTON_A, pad)
		check("A again puts it back" + who, settings.get("invert_look") == was, world.menu.invert.text)
		await press(JOY_BUTTON_B, pad)
		check("B goes back to the game" + who, not world.menu.visible and not get_tree().paused)
		await seconds(0.4)
		check("closing with B does not make you crouch" + who, not player.crouching)
		await press(JOY_BUTTON_START, pad)
		await go_to("Resume", pad)
		await press(JOY_BUTTON_A, pad)
		check("A on Resume goes back to the game" + who, not world.menu.visible and not get_tree().paused)
		var high := 0.0
		for i in 30:
			await get_tree().physics_frame
			high = maxf(high, on_deck().y)
		check("closing with A does not make you jump" + who, high < 0.1, "%.2f m" % high)
	controls.controller = 0
	await menu_with_the_stick(settings)
	await press(JOY_BUTTON_START)
	await press(JOY_BUTTON_START)
	check("Start closes it again", not world.menu.visible and not get_tree().paused)
	await seconds(0.5)
	check("no leftover jump or crouch after the menu", player.is_on_floor() and not player.crouching)


## A real stick sends a burst of small steps, several of them between two pictures.
func menu_with_the_stick(settings: Node) -> void:
	await press(JOY_BUTTON_START)
	await go_to("Resume")
	for v: float in [0.3, 0.55, 0.7, 0.9, 1.0]:
		stick(JOY_AXIS_LEFT_Y, v)
	await frames(8)
	stick(JOY_AXIS_LEFT_Y, 0.0)
	await frames(3)
	check("one push of the stick moves one line", picked() == "Second", picked())
	stick(JOY_AXIS_LEFT_Y, 1.0)
	var steps := 0
	var last := picked()
	for i in 72:
		await get_tree().process_frame
		if picked() != last:
			steps += 1
			last = picked()
	stick(JOY_AXIS_LEFT_Y, 0.0)
	await frames(3)
	check("holding the stick keeps moving", steps >= 4 and steps <= 12, "%d lines in 1.2 seconds" % steps)
	await go_to("Volume")
	settings.set("volume", 0.5)
	world.menu.volume.value = 0.5
	await press(JOY_BUTTON_DPAD_RIGHT)
	var one: float = settings.get("volume")
	check("right on the D-pad turns the sound up one notch", is_equal_approx(one, 0.55), "%.2f" % one)
	stick(JOY_AXIS_LEFT_X, -1.0)
	await frames(72)
	stick(JOY_AXIS_LEFT_X, 0.0)
	await frames(3)
	check("holding left turns it down a long way", settings.get("volume") < 0.3, "%.2f" % settings.get("volume"))
	check("sliding does not change the line", picked() == "Volume", picked())
	get_viewport().gui_release_focus() # what a mouse click on nothing does
	await frames(2)
	await press(JOY_BUTTON_DPAD_DOWN)
	check("the selection comes back after a mouse click on nothing", picked() != "nothing", picked())
	await press(JOY_BUTTON_B)
	# opening the menu while walking must not run off down the list
	stick(JOY_AXIS_LEFT_Y, 1.0)
	await frames(4)
	await press(JOY_BUTTON_START)
	await frames(60)
	check("a stick that was already held does nothing until it is let go", picked() == "Resume", picked())
	stick(JOY_AXIS_LEFT_Y, 0.0)
	await frames(2)
	await press(JOY_BUTTON_START)


func lines_in_menu() -> int:
	var n := 0
	for c: Control in world.menu.find_children("*", "Control", true, false):
		n += 1 if c.is_visible_in_tree() and (c is Button or c is Slider) else 0
	return n


func picked() -> String:
	var f := get_viewport().gui_get_focus_owner()
	return str(f.name) if f else "nothing"


func go_to(line: String, pad := 0) -> void:
	for i in 16:
		if picked() == line:
			return
		await press(JOY_BUTTON_DPAD_DOWN, pad)


## Press and let go, the way a thumb does: down for a few pictures, then up.
func press(b: JoyButton, pad := 0) -> void:
	button(b, true, pad)
	await frames(3)
	button(b, false, pad)
	await frames(3)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func wrong_controller() -> void:
	await put_on_deck(Vector3(-0.8, 0, 1.0))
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
