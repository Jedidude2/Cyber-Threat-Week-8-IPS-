class_name PlayerInput
extends Node
## One person's controls.
##
## Every player gets their own copy, so two controllers (or a controller and a keyboard) never get mixed up.
## The buttons themselves are set in Project > Project Settings > Input Map.

signal device_changed
signal interrupted ## a menu or a list came up, so anything half done with a held button is off

enum Kind {
	ANYTHING, ## the keyboard, and every controller in "claimed". Right for one player
	KEYBOARD, ## keyboard and mouse only
	CONTROLLER, ## one controller only, the one numbered below
}

const ACTIONS: Array[StringName] = [&"sprint", &"jump", &"crouch", &"interact", &"use_tool", &"aim", &"bag", &"build", &"book", &"torch", &"heal", &"next_tool", &"last_tool", &"page_last", &"page_next", &"drop",
	&"tool_1", &"tool_2", &"tool_3", &"tool_4", &"tool_5", &"tool_6", &"tool_7", &"tool_8", &"tool_9"]
const MOVE_DEADZONE := 0.18
const LOOK_DEADZONE := 0.12
const PULLED := 0.5 ## how far a trigger has to be pulled to count as pressed
const LET_GO := 0.3 ## and how far back it has to come before it can be pressed again
const FIRST_WAIT := 0.34 ## seconds a direction is held in a list before it starts to repeat
const NEXT_WAIT := 0.11
const MOUSE_STEP := 46.0 ## how far the mouse moves for one line of a list

@export var kind := Kind.ANYTHING
@export var controller := 0
@export var mouse_turn := 0.0022 ## radians for each dot the mouse moves
@export var stick_turn := Vector2(3.3, 2.2) ## radians a second at full tilt, sideways and up or down

## True when the last thing touched was a controller. Used to pick which button names to show.
var using_controller := false
## The controllers that are this person's, with ANYTHING. Nobody listens to any other one. See seats.gd.
var claimed: Array[int] = []
## While this is true, nothing anyone presses has any effect.
var asleep := false
## While a list is open on this person's screen, their buttons work the list and not their body.
## Each person has their own, so one can look something up while the other keeps a lookout.
var in_list := false:
	set(on):
		_list_push = _push().normalized() if in_list and _list_ready else Vector2.ZERO
		in_list = on
		_list_ready = false
		start_fresh()

static var _titles: Dictionary[int, String] = {}

var _pressed_at: Dictionary[StringName, float] = {}
var _mouse := Vector2.ZERO
var _full_tilt_for := 0.0
var _leftover: Dictionary[Vector2i, bool] = {} ## buttons still down from a menu: controller number, button number. Triggers count from 1000, mouse buttons are controller -1 and keys are -2
var _pulled: Dictionary[Vector2i, bool] = {} ## triggers that are down: controller number, axis
var _list_ready := false # a stick or key that was already pushed when the list opened has to be let go first
var _list_push := Vector2.ZERO # a direction that was only meant for the list. You don't walk that way until it is let go
var _list_way := 0
var _list_wait := 0.0
var _mouse_steps := 0.0
var _taps := 0 # lines to move that were asked for one press at a time
var _side_taps := 0 # and the same for sideways
var _side_way := 0
var _side_wait := 0.0
var _wheel := 0
var _pointer := Vector2.ZERO # how far the mouse went over an open list
var _last_pad := -1 # the controller that was touched last


func _ready() -> void:
	Input.joy_connection_changed.connect(func(id: int, _plugged_in: bool) -> void: _titles.erase(id))


func _unhandled_input(event: InputEvent) -> void:
	if asleep or not _is_mine(event):
		return
	_notice_device(event)
	if event is InputEventJoypadButton: # let go, or pressed again after being let go while nobody was listening
		_leftover.erase(Vector2i(event.device, (event as InputEventJoypadButton).button_index))
	if event is InputEventMouseMotion:
		# Some browsers never let a page take the mouse. There, hold the left button and drag to look.
		var dragging := OS.has_feature("web") and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT
		if _has_mouse() or dragging:
			if in_list:
				_pointer += (event as InputEventMouseMotion).screen_relative
				_mouse_steps += (event as InputEventMouseMotion).screen_relative.y / MOUSE_STEP
			else:
				_mouse += (event as InputEventMouseMotion).screen_relative
		return
	if event is InputEventJoypadMotion:
		_notice_trigger(event as InputEventJoypadMotion)
		return
	if event is InputEventKey and not event.is_echo():
		_leftover.erase(Vector2i(-2, (event as InputEventKey).physical_keycode))
	if event is InputEventMouseButton:
		_leftover.erase(Vector2i(-1, (event as InputEventMouseButton).button_index))
		if event.is_pressed() and not _has_mouse():
			return # this click is only asking for the mouse
	if in_list: # counted as they come, so that none is missed on a slow computer
		_taps += int(event.is_action_pressed(&"move_back")) - int(event.is_action_pressed(&"move_forward"))
		_side_taps += int(event.is_action_pressed(&"move_right")) - int(event.is_action_pressed(&"move_left"))
		if not event is InputEventJoypadButton: # those turn pages
			_wheel += int(event.is_action_pressed(&"next_tool")) - int(event.is_action_pressed(&"last_tool"))
	for action in ACTIONS:
		if event.is_action_pressed(action):
			_pressed_at[action] = _now()


## A trigger is not a button: it sends a stream of numbers as it moves. Count one press each time it is pulled.
func _notice_trigger(event: InputEventJoypadMotion) -> void:
	if event.axis != JOY_AXIS_TRIGGER_LEFT and event.axis != JOY_AXIS_TRIGGER_RIGHT:
		return
	var key := Vector2i(event.device, event.axis)
	if _pulled.get(key, false):
		if event.axis_value < LET_GO:
			_pulled.erase(key)
			_leftover.erase(Vector2i(event.device, 1000 + event.axis))
	elif event.axis_value > PULLED:
		_pulled[key] = true
		for action in ACTIONS:
			for e in InputMap.action_get_events(action):
				if e is InputEventJoypadMotion and (e as InputEventJoypadMotion).axis == event.axis:
					_pressed_at[action] = _now()


func _has_mouse() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless"


## Which way the person wants to go. x is right, y is forward, and the length is how hard, from 0 to 1.
func move() -> Vector2:
	if asleep or in_list:
		return Vector2.ZERO
	var v := _push()
	if _list_push != Vector2.ZERO and v.dot(_list_push) > v.length() * 0.5:
		return Vector2.ZERO
	_list_push = Vector2.ZERO
	return v


func _push() -> Vector2:
	var v := Vector2.ZERO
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
	if asleep or in_list:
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
	if asleep or in_list:
		return false
	if kind != Kind.CONTROLLER and _key_down(action, true):
		return true
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton:
			for id in _controllers():
				var button := (e as InputEventJoypadButton).button_index
				if Input.is_joy_button_pressed(id, button) and not _leftover.has(Vector2i(id, button)):
					return true
		elif e is InputEventJoypadMotion:
			for id in _controllers():
				var axis := (e as InputEventJoypadMotion).axis
				if Input.get_joy_axis(id, axis) > PULLED - 0.1 and not _leftover.has(Vector2i(id, 1000 + axis)):
					return true
		elif e is InputEventMouseButton and kind != Kind.CONTROLLER and _has_mouse():
			var button := (e as InputEventMouseButton).button_index
			if Input.is_mouse_button_pressed(button) and not _leftover.has(Vector2i(-1, button)):
				return true
	return false


## True once for each press. A press waits a moment to be used, so pressing jump just before landing still counts.
## While a list is open only the list may ask, and says so with "for_list".
func take(action: StringName, within := 0.15, for_list := false) -> bool:
	if in_list != for_list:
		return false
	if not _pressed_at.has(action) or _now() - _pressed_at[action] > within:
		return false
	_pressed_at.erase(action)
	return true


## How many lines to move in an open list since the last time this was asked: minus is up. Holding a direction repeats it.
func list_steps(delta: float) -> int:
	var steps := int(_mouse_steps) + take_wheel()
	_mouse_steps -= int(_mouse_steps)
	var taps := _taps
	_taps = 0
	steps += taps
	var way := 0
	if kind != Kind.CONTROLLER:
		way = int(_key_down(&"move_back")) - int(_key_down(&"move_forward"))
	for id in _controllers():
		var y := Input.get_joy_axis(id, JOY_AXIS_LEFT_Y)
		if absf(y) > 0.6:
			way = int(signf(y))
		way += int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_DOWN)) - int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_UP))
	way = signi(way)
	if not _list_ready:
		_list_ready = way == 0
		_list_way = 0
	elif way != _list_way:
		_list_way = way
		_list_wait = FIRST_WAIT
		if taps == 0: # a stick or the D-pad, which are not in the count
			steps += way
	elif way != 0:
		_list_wait -= delta
		if _list_wait <= 0.0:
			_list_wait = NEXT_WAIT
			steps += way
	return steps


## The same for a grid: how far to go sideways and up or down. Minus is left and up. It leaves out the mouse and its
## wheel, which have take_pointer() and take_wheel().
func list_way(delta: float) -> Vector2i:
	var wheel := _wheel
	_wheel = 0
	_mouse_steps = 0.0
	var was_ready := _list_ready
	var way := Vector2i(0, list_steps(delta))
	_wheel = wheel
	way.x = _side_taps
	var now := 0
	if kind != Kind.CONTROLLER:
		now = int(_key_down(&"move_right")) - int(_key_down(&"move_left"))
	for id in _controllers():
		var x := Input.get_joy_axis(id, JOY_AXIS_LEFT_X)
		if absf(x) > 0.6 and absf(x) > absf(Input.get_joy_axis(id, JOY_AXIS_LEFT_Y)):
			now = int(signf(x))
		now += int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_RIGHT)) - int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_LEFT))
	now = signi(now)
	if not was_ready and now == _side_way and now != 0: # still down from before the list opened
		_side_wait = FIRST_WAIT
	elif now != _side_way:
		_side_way = now
		_side_wait = FIRST_WAIT
		if _side_taps == 0:
			way.x += now
	elif now != 0:
		_side_wait -= delta
		if _side_wait <= 0.0:
			_side_wait = NEXT_WAIT
			way.x += now
	_side_taps = 0
	return way


## How far the mouse has moved over an open list since the last time this was asked, in dots of the screen. For lists with
## a pointer of their own.
func take_pointer() -> Vector2:
	var by := _pointer
	_pointer = Vector2.ZERO
	_mouse_steps = 0.0
	return by


## How far the wheel has turned over an open list: minus is up.
func take_wheel() -> int:
	var by := _wheel
	_wheel = 0
	return by


## This controller is theirs from now on.
func claim(id: int) -> void:
	controller = id
	if kind != Kind.CONTROLLER:
		claimed.erase(id)
		claimed.push_front(id)


func has_controller(id: int) -> bool:
	return _controllers().has(id)


## Did this come from something this person is holding?
func hears(event: InputEvent) -> bool:
	return _is_mine(event)


## Shakes the controller, if that is what is being used. weak and strong are its two motors, from 0 to 1.
## This is a plain buzz. For something with a shape to it, such as a heartbeat or a bite, see feel.gd.
func rumble(weak: float, strong: float, seconds: float) -> void:
	Feel.buzz(get_parent() as Player, weak, strong, seconds)


## The controllers that shake for this person. Just the one in their hands, if several are plugged in.
func pads() -> Array[int]:
	var mine := _controllers()
	if mine.has(_last_pad):
		mine = [_last_pad]
	return mine


func forget_everything() -> void:
	_pressed_at.clear()
	_mouse = Vector2.ZERO
	_mouse_steps = 0.0
	_taps = 0
	_side_taps = 0
	_side_way = 0
	_wheel = 0
	_pointer = Vector2.ZERO


## Call this when a menu closes, so that the button that closed it does nothing in the game until it is let go.
func start_fresh() -> void:
	interrupted.emit()
	forget_everything()
	_leftover.clear()
	for id in _controllers():
		for button in JOY_BUTTON_SDL_MAX:
			if Input.is_joy_button_pressed(id, button):
				_leftover[Vector2i(id, button)] = true
		for axis: int in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			if Input.get_joy_axis(id, axis) > PULLED - 0.1:
				_leftover[Vector2i(id, 1000 + axis)] = true
				_pulled[Vector2i(id, axis)] = true # or letting it go would look like a new pull
	for button: int in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if Input.is_mouse_button_pressed(button):
			_leftover[Vector2i(-1, button)] = true
	for action in ACTIONS:
		if action != &"sprint": # nothing in a menu uses that one, so keep running
			for e in InputMap.action_get_events(action):
				if e is InputEventKey and Input.is_physical_key_pressed((e as InputEventKey).physical_keycode):
					_leftover[Vector2i(-2, (e as InputEventKey).physical_keycode)] = true
	for key: Vector2i in _pulled.keys(): # a trigger can be let go while the game is stopped
		if Input.get_joy_axis(key.x, key.y as JoyAxis) < LET_GO:
			_pulled.erase(key)


## The name of the button to show for an action, for whatever is being used right now.
func button_name(action: StringName) -> String:
	for e in InputMap.action_get_events(action):
		if using_controller and e is InputEventJoypadButton:
			return pad_name((e as InputEventJoypadButton).button_index, _controllers()[0] if not _controllers().is_empty() else 0)
		if using_controller and e is InputEventJoypadMotion:
			return trigger_name((e as InputEventJoypadMotion).axis, _controllers()[0] if not _controllers().is_empty() else 0)
		if not using_controller and e is InputEventMouseButton and (_has_mouse() or not OS.has_feature("web")):
			match (e as InputEventMouseButton).button_index:
				MOUSE_BUTTON_LEFT: return "Left click"
				MOUSE_BUTTON_RIGHT: return "Right click"
				_: return "Wheel"
		if not using_controller and e is InputEventKey:
			var k := (e as InputEventKey).physical_keycode
			if DisplayServer.get_name() != "headless" and not OS.has_feature("web"): # neither knows the keyboard layout
				k = DisplayServer.keyboard_get_label_from_physical(k)
			return OS.get_keycode_string(k)
	return "?"


## What is printed on this button of this controller.
static func pad_name(button: JoyButton, id: int) -> String:
	var sony := _is_sony(id)
	var nintendo := _is_nintendo(id)
	match button:
		JOY_BUTTON_LEFT_SHOULDER: return "L1" if sony else ("L" if nintendo else "LB")
		JOY_BUTTON_RIGHT_SHOULDER: return "R1" if sony else ("R" if nintendo else "RB")
		JOY_BUTTON_DPAD_UP: return "D-pad up"
		JOY_BUTTON_DPAD_DOWN: return "D-pad down"
		JOY_BUTTON_DPAD_LEFT: return "D-pad left"
		JOY_BUTTON_A: return "Cross" if sony else ("B" if nintendo else "A")
		JOY_BUTTON_B: return "Circle" if sony else ("A" if nintendo else "B")
		JOY_BUTTON_X: return "Square" if sony else ("Y" if nintendo else "X")
		JOY_BUTTON_Y: return "Triangle" if sony else ("X" if nintendo else "Y")
		JOY_BUTTON_LEFT_STICK: return "Left stick"
		JOY_BUTTON_DPAD_RIGHT: return "D-pad right"
		JOY_BUTTON_START: return "Options" if sony else ("+" if nintendo else "Menu")
	return "Button %d" % button


static func trigger_name(axis: JoyAxis, id: int) -> String:
	var side := "L" if axis == JOY_AXIS_TRIGGER_LEFT else "R"
	return side + "2" if _is_sony(id) else ("Z" + side if _is_nintendo(id) else side + "T")


## What a controller calls itself, in small letters.
static func _title(id: int) -> String:
	if not OS.has_feature("web"):
		return Input.get_joy_name(id).to_lower()
	if not _titles.has(id): # here the engine calls them all the same, so ask the browser
		var pads: Variant = JavaScriptBridge.get_interface("navigator").getGamepads()
		var pad: Variant = pads[id] if pads else null
		if pad == null:
			return ""
		_titles[id] = str(pad.id).to_lower()
	return _titles[id]


static func _is_sony(id: int) -> bool:
	var title := _title(id)
	return title.contains("054c") or title.contains("ps4") or title.contains("ps5") or title.contains("dualsense") or title.contains("dualshock") or title.contains("playstation")


static func _is_nintendo(id: int) -> bool:
	var title := _title(id)
	return title.contains("057e") or title.contains("switch") or title.contains("nintendo") or title.contains("joy-con")


## fresh: leave out a key that has been down since a menu or a list closed.
func _key_down(action: StringName, fresh := false) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey and Input.is_physical_key_pressed((e as InputEventKey).physical_keycode):
			if not fresh or not _leftover.has(Vector2i(-2, (e as InputEventKey).physical_keycode)):
				return true
	return false


func _controllers() -> Array[int]:
	match kind:
		Kind.KEYBOARD: return []
		Kind.CONTROLLER: return [controller]
	return claimed


func _is_mine(event: InputEvent) -> bool:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return _controllers().has(event.device)
	return kind != Kind.CONTROLLER


func _notice_device(event: InputEvent) -> void:
	var pad := using_controller
	if event is InputEventJoypadButton:
		pad = true
		_last_pad = event.device
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > 0.35:
			pad = true
			_last_pad = event.device
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).screen_relative.length() > 4.0:
		pad = false
	if pad != using_controller:
		using_controller = pad
		device_changed.emit()


## Time in steps of the game, not on the wall. On a slow computer a press still counts when the game gets round to it.
func _now() -> float:
	return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
