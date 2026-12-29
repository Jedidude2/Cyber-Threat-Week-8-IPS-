class_name MenuPad
extends Node
## Lets a controller work a menu. Put one inside the menu it should work.
##
## D-pad or left stick: move, and keep moving while held. Left and right: change the line you are on.
## Pressing (A) and going back (B) are ui_accept and ui_cancel in the Input Map. Godot leaves both without a
## controller button, so workshop/setup_project.gd adds them. Moving is done here because Godot's own version
## stops after one line, however long you hold the stick.

signal sideways(line: Control, way: int) ## left (-1) or right (+1) on a line that is not a slider
signal device_changed ## the last thing touched is now a controller, or no longer is

const PUSHED := 0.6 ## how far the stick has to go before it counts
const LET_GO := 0.4 ## and how far back it has to come before it stops
const FIRST_WAIT := 0.36 ## seconds held before it starts to repeat
const NEXT_WAIT := 0.10
const D_PAD := {
	JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN,
	JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT,
}

@export var first: Control ## what to select when nothing is

## The controller used last, or -1 when it was the mouse or the keyboard.
var pad := -1
## With two players the menu belongs to whoever opened it, and the other one's buttons do nothing to it.
var only: Player = null

@onready var menu: Control = get_parent()

var _seen: Dictionary[int, bool] = {} ## every controller that has done something
var _way := Vector2i.ZERO
var _until_next := 0.0
var _waiting_for_middle := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	menu.visibility_changed.connect(_on_shown)


## A stick that was already pushed when the menu opened does nothing until it has been let go.
func _on_shown() -> void:
	_waiting_for_middle = true
	_way = Vector2i.ZERO


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_seen[event.device] = true
	if not menu.is_visible_in_tree():
		return
	if only and not only.controls.hears(event):
		if not event.is_action_pressed(&"pause"): # which brings the menu over to them
			get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > PUSHED:
			_use(event.device)
		get_viewport().set_input_as_handled() # _process reads the stick
	elif event is InputEventJoypadButton:
		_use(event.device)
		if D_PAD.has((event as InputEventJoypadButton).button_index):
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"ui_accept"):
			_make_sure_something_is_selected()
	elif event is InputEventMouseMotion:
		if (event as InputEventMouseMotion).screen_relative.length() > 2.0:
			_use(-1)
	elif event is InputEventKey or event is InputEventMouseButton:
		_use(-1)
		var way := int(event.is_action_pressed(&"ui_right")) - int(event.is_action_pressed(&"ui_left"))
		if way != 0 and _selected() and not _selected() is Range:
			get_viewport().set_input_as_handled()
			sideways.emit(_selected(), way)


func _process(delta: float) -> void:
	if not menu.is_visible_in_tree():
		return
	var way := _pushed_way()
	if _waiting_for_middle:
		_waiting_for_middle = way != Vector2i.ZERO
		return
	if way != _way:
		_way = way
		_until_next = FIRST_WAIT
		if way != Vector2i.ZERO:
			_go(way)
	elif way != Vector2i.ZERO:
		_until_next -= delta
		if _until_next <= 0.0:
			_until_next = NEXT_WAIT
			_go(way)


func _go(way: Vector2i) -> void:
	if _make_sure_something_is_selected():
		return
	var line := _selected()
	if way.x != 0:
		if line is Range:
			(line as Range).value += (line as Range).step * way.x
		elif _until_next == FIRST_WAIT: # flicking an option over and over while held is no use to anyone
			sideways.emit(line, way.x)
		return
	var next := line.find_valid_focus_neighbor(SIDE_BOTTOM if way.y > 0 else SIDE_TOP)
	if next:
		next.grab_focus()


## The one direction being pushed, on any controller.
func _pushed_way() -> Vector2i:
	var ids := _seen.duplicate()
	for id in Input.get_connected_joypads():
		ids[id] = true
	for id: int in ids:
		if only and not only.controls.has_controller(id):
			continue
		for button: JoyButton in D_PAD:
			if Input.is_joy_button_pressed(id, button):
				return D_PAD[button]
		var s := Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y))
		if s.length() > (PUSHED if _way == Vector2i.ZERO else LET_GO):
			return Vector2i(int(signf(s.x)), 0) if absf(s.x) > absf(s.y) else Vector2i(0, int(signf(s.y)))
	return Vector2i.ZERO


func _selected() -> Control:
	var line := get_viewport().gui_get_focus_owner()
	return line if line and menu.is_ancestor_of(line) else null


## A mouse click on nothing takes the selection away. True if it had to be put back.
func _make_sure_something_is_selected() -> bool:
	if _selected():
		return false
	first.grab_focus()
	return true


func _use(which: int) -> void:
	if which == pad:
		return
	pad = which
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if pad < 0 else Input.MOUSE_MODE_HIDDEN
	device_changed.emit()
