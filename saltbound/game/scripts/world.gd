class_name World
extends Node3D
## Puts everything together and looks after starting, pausing and getting lost.

const EDGE := 150.0 ## metres from the ship before the current turns you round
const HOME := Vector3(-1.45, 0.0, 1.75) ## where you start, measured from the middle of the deck

@export var player: Player
@export var ship: Ship
@export var hud: Hud
@export var menu: PauseMenu
@export var sun: DirectionalLight3D
@export var above: Environment
@export var below: Environment

var _was_captured := false
var _free_for := 0.0
var _clicks := 0


func _ready() -> void:
	RenderingServer.global_shader_parameter_set(&"sun_direction", sun.global_basis.z)
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		# The browser version adds light and haze up differently. See shaders/colour.gdshaderinc.
		sun.light_energy = pow(sun.light_energy, 1.0 / 2.2)
		above.fog_aerial_perspective = 0.0
		above.fog_light_color = Color(0.39, 0.46, 0.44)
	else:
		$InkLeaves.hide()
	player.go_home(home_spot()) # the raft is riding the waves by now, so stand on it where it really is
	menu.opened.connect(hud.hide)
	menu.closed.connect(hud.show)
	menu.closed.connect(_catch_mouse)
	menu.closed.connect(player.controls.start_fresh)
	menu.opened.connect(func() -> void: _was_captured = false) # or a browser would open it again as soon as it closed
	menu.go_home_pressed.connect(func() -> void:
		player.go_home(home_spot())
		menu.close())
	if OS.has_feature("web"):
		# Ctrl and W together closes a browser tab, so in a browser only C crouches.
		for e in InputMap.action_get_events(&"crouch"):
			if e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_CTRL:
				InputMap.action_erase_event(&"crouch", e)
		_wait_for_play()
	else:
		_catch_mouse() # in a browser this has to wait for a click


## The web page shows its title until someone presses Play. Moving a stick or a mouse before then should do nothing.
func _wait_for_play() -> void:
	var page: Variant = JavaScriptBridge.get_interface("document")
	if page == null:
		return
	player.controls.asleep = true
	while page.body.className != "playing":
		await get_tree().process_frame
	player.controls.asleep = false
	player.controls.start_fresh()


func home_spot() -> Transform3D:
	var yaw := ship.global_rotation.y
	return Transform3D(Basis(Vector3.UP, yaw), ship.to_global(HOME + Vector3.UP * 0.05))


func _process(delta: float) -> void:
	player.camera.environment = below if player.eyes_under else null
	# A browser lets go of the mouse when Escape is pressed. Treat that as asking for the menu.
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if OS.has_feature("web") and not menu.visible:
		if _was_captured and not captured:
			menu.open()
		_free_for = 0.0 if captured or player.controls.using_controller else _free_for + delta
		if _free_for > 1.5:
			hud.say("Click to look around" if _clicks < 3 else "Hold the left mouse button to look around", 1.0)
	_was_captured = captured


func _physics_process(delta: float) -> void:
	var out := Vector2(player.global_position.x - ship.global_position.x, player.global_position.z - ship.global_position.z)
	if out.length() > EDGE and player.mode == Player.Mode.SWIM:
		var back := -out.normalized() * minf((out.length() - EDGE) * 0.35, 6.0)
		player.global_position += Vector3(back.x, 0.0, back.y) * delta
		hud.say("The current is pulling you back")
	if player.global_position.y < -60.0 or not player.global_position.is_finite():
		player.go_home(home_spot())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		menu.open(event.device if event is InputEventJoypadButton else -1)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_clicks += 1
		_catch_mouse()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not menu.visible and DisplayServer.get_name() != "headless":
		if not OS.has_feature("editor") and not OS.has_feature("testing"):
			menu.open()


func _catch_mouse() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
