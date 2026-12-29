class_name PlayerInput
extends Node
## One person's controls.
##
## Every player gets their own copy, so two controllers (or a controller and a keyboard) never get mixed up.
## The buttons themselves are set in Project > Project Settings > Input Map.

signal device_changed

enum Kind {
	ANYTHING, ## listens to every controller and the keyboard. Right for one player
	KEYBOARD, ## keyboard and mouse only
	CONTROLLER, ## one controller only, the one numbered below
}

const ACTIONS: Array[StringName] = [&"sprint", &"jump", &"crouch", &"interact", &"torch"]
const MOVE_DEADZONE := 0.18
const LOOK_DEADZONE := 0.12

@export var kind := Kind.ANYTHING
@export var controller := 0
@export var mouse_turn := 0.0022 ## radians for each dot the mouse moves
@export var stick_turn := Vector2(3.3, 2.2) ## radians a second at full tilt, sideways and up or down

## True when the last thing touched was a controller. Used to pick which button names to show.
var using_controller := false
## While this is true, nothing anyone presses has any effect.
var asleep := false

var _pressed_at: Dictionary[StringName, float] = {}
var _mouse := Vector2.ZERO
var _full_tilt_for := 0.0
var _leftover: Dictionary[Vector2i, bool] = {} ## buttons still down from a menu: controller number, button number


func _unhandled_input(event: InputEvent) -> void:
	if asleep or not _is_mine(event):
		return
	_notice_device(event)
	if event is InputEventJoypadButton and not event.is_pressed():
		_leftover.erase(Vector2i(event.device, (event as InputEventJoypadButton).button_index))
	if event is InputEventMouseMotion:
		# Some browsers never let a page take the mouse. There, hold the left button and drag to look.
		var dragging := OS.has_feature("web") and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or dragging:
			_mouse += (event as InputEventMouseMotion).screen_relative
		return
	for action in ACTIONS:
		if event.is_action_pressed(action):
			_pressed_at[action] = _now()


## Which way the person wants to go. x is right, y is forward, and the length is how hard, from 0 to 1.
func move() -> Vector2:
	var v := Vector2.ZERO
	if asleep:
		return v
	if kind != Kind.CONTROLLER:
		v.x = float(_key_down(&"move_right")) - float(_key_down(&"move_left"))
		v.y = float(_key_down(&"move_forward")) - float(_key_down(&"move_back"))
	for id in _controllers():
		var s := Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), -Input.get_joy_axis(id, JOY_AXIS_LEFT_Y))
		if s.length() > MOVE_DEADZONE:
			v += s.normalized() * clampf((s.length() - MOVE_DEADZONE) / (0.92 - MOVE_DEADZONE), 0.0, 1.0)
	return v.limit_length(1.0)


## How far to turn since the last time this was asked, in radians.
func take_look(delta: float) -> Vector2:
	if asleep:
		return Vector2.ZERO
	var turn := _mouse * mouse_turn * Settings.mouse_speed
	_mouse = Vector2.ZERO
	var tilted := false
	for id in _controllers():
		var s := Vector2(Input.get_joy_axis(id, JOY_AXIS_RIGHT_X), Input.get_joy_axis(id, JOY_AXIS_RIGHT_Y))
		var hard := clampf((s.length() - LOOK_DEADZONE) / (0.95 - LOOK_DEADZONE), 0.0, 1.0)
		if hard <= 0.0:
			continue
		tilted = tilted or hard > 0.97
		# gentle near the middle for aiming, and a little faster if held right over
		var boost := 1.0 + 0.45 * smoothstep(0.25, 0.75, _full_tilt_for)
		turn += s.normalized() * pow(hard, 1.8) * stick_turn * boost * Settings.stick_speed * delta
	_full_tilt_for = _full_tilt_for + delta if tilted else 0.0
	if Settings.invert_look:
		turn.y = -turn.y
	return turn


## Is this button being held down?
func held(action: StringName) -> bool:
	if asleep:
		return false
	if kind != Kind.CONTROLLER and _key_down(action):
		return true
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton:
			for id in _controllers():
				var button := (e as InputEventJoypadButton).button_index
				if Input.is_joy_button_pressed(id, button) and not _leftover.has(Vector2i(id, button)):
					return true
	return false


## True once for each press. A press waits a moment to be used, so pressing jump just before landing still counts.
func take(action: StringName, within := 0.15) -> bool:
	if not _pressed_at.has(action) or _now() - _pressed_at[action] > within:
		return false
	_pressed_at.erase(action)
	return true


func forget_everything() -> void:
	_pressed_at.clear()
	_mouse = Vector2.ZERO


## Call this when a menu closes, so that the button that closed it does nothing in the game until it is let go.
func start_fresh() -> void:
	forget_everything()
	_leftover.clear()
	for id in _controllers():
		for button in JOY_BUTTON_SDL_MAX:
			if Input.is_joy_button_pressed(id, button):
				_leftover[Vector2i(id, button)] = true


## The name of the button to show for an action, for whatever is being used right now.
func button_name(action: StringName) -> String:
	for e in InputMap.action_get_events(action):
		if using_controller and e is InputEventJoypadButton:
			return pad_name((e as InputEventJoypadButton).button_index, _controllers()[0] if not _controllers().is_empty() else 0)
		if not using_controller and e is InputEventKey:
			var k := (e as InputEventKey).physical_keycode
			if DisplayServer.get_name() != "headless" and not OS.has_feature("web"): # neither knows the keyboard layout
				k = DisplayServer.keyboard_get_label_from_physical(k)
			return OS.get_keycode_string(k)
	return "?"


## What is printed on this button of this controller.
static func pad_name(button: JoyButton, id: int) -> String:
	var title := Input.get_joy_name(id).to_lower()
	var sony := title.contains("ps4") or title.contains("ps5") or title.contains("dualsense") or title.contains("dualshock") or title.contains("playstation")
	var nintendo := title.contains("switch") or title.contains("nintendo") or title.contains("joy-con")
	match button:
		JOY_BUTTON_A: return "Cross" if sony else ("B" if nintendo else "A")
		JOY_BUTTON_B: return "Circle" if sony else ("A" if nintendo else "B")
		JOY_BUTTON_X: return "Square" if sony else ("Y" if nintendo else "X")
		JOY_BUTTON_Y: return "Triangle" if sony else ("X" if nintendo else "Y")
		JOY_BUTTON_LEFT_STICK: return "Left stick"
		JOY_BUTTON_DPAD_RIGHT: return "D-pad right"
		JOY_BUTTON_START: return "Options" if sony else ("+" if nintendo else "Menu")
	return "Button %d" % button


func _key_down(action: StringName) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey and Input.is_physical_key_pressed((e as InputEventKey).physical_keycode):
			return true
	return false


func _controllers() -> Array[int]:
	match kind:
		Kind.KEYBOARD: return []
		Kind.CONTROLLER: return [controller]
	return Input.get_connected_joypads()


func _is_mine(event: InputEvent) -> bool:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return kind == Kind.ANYTHING or (kind == Kind.CONTROLLER and event.device == controller)
	return kind != Kind.CONTROLLER


func _notice_device(event: InputEvent) -> void:
	var pad := using_controller
	if event is InputEventJoypadButton:
		pad = true
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > 0.35:
			pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).screen_relative.length() > 4.0:
		pad = false
	if pad != using_controller:
		using_controller = pad
		device_changed.emit()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
