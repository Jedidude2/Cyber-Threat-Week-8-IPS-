class_name PauseMenu
extends Control
## The menu. Works with a mouse, a keyboard, or one stick and one button.

signal opened
signal closed
signal go_home_pressed

@onready var first: Button = %Resume
@onready var mouse_speed: HSlider = %MouseSpeed
@onready var stick_speed: HSlider = %StickSpeed
@onready var volume: HSlider = %Volume
@onready var invert: Button = %Invert
@onready var graphics: Button = %Graphics
@onready var fullscreen: Button = %Fullscreen
@onready var quit: Button = %Quit
@onready var help: Label = %Help
@onready var pad: MenuPad = $MenuPad

const GRAPHICS_NAMES: Array[String] = ["Automatic", "Low", "Medium", "High"]

var _filling := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	first.pressed.connect(close)
	%Home.pressed.connect(func() -> void: go_home_pressed.emit())
	quit.pressed.connect(func() -> void: get_tree().quit())
	quit.visible = not OS.has_feature("web")
	fullscreen.visible = not OS.has_feature("web")
	var last: Control = quit if quit.visible else %Home as Control
	first.focus_neighbor_top = first.get_path_to(last) # up from the top goes to the bottom, and back
	last.focus_neighbor_bottom = last.get_path_to(first)
	mouse_speed.value_changed.connect(func(v: float) -> void: _set_option(&"mouse_speed", v))
	stick_speed.value_changed.connect(func(v: float) -> void: _set_option(&"stick_speed", v))
	volume.value_changed.connect(func(v: float) -> void: _set_option(&"volume", v))
	invert.pressed.connect(func() -> void: _set_option(&"invert_look", not Settings.invert_look))
	fullscreen.pressed.connect(func() -> void: _set_option(&"fullscreen", not Settings.fullscreen))
	graphics.pressed.connect(func() -> void: _step_graphics(1))
	pad.sideways.connect(_on_sideways)
	pad.device_changed.connect(_show_help)


## controller: the number of the controller that asked for the menu, or -1 for the keyboard and mouse.
func open(controller := -1) -> void:
	if visible:
		return
	pad.pad = controller
	_filling = true
	mouse_speed.value = Settings.mouse_speed
	stick_speed.value = Settings.stick_speed
	volume.value = Settings.volume
	_name_buttons()
	_filling = false
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if controller < 0 else Input.MOUSE_MODE_HIDDEN
	_show_help()
	first.grab_focus()
	opened.emit()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	Settings.save_all()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		close()


## Left and right change an option, the same as pressing it.
func _on_sideways(line: Control, way: int) -> void:
	if line == graphics:
		_step_graphics(way)
	elif line == invert or line == fullscreen:
		(line as Button).pressed.emit()


func _step_graphics(way: int) -> void:
	_set_option(&"graphics", posmod(Settings.graphics + way, GRAPHICS_NAMES.size()))


func _show_help() -> void:
	if pad.pad < 0:
		help.text = "Enter  select      Escape  back"
	else:
		help.text = "%s  select      %s  back" % [PlayerInput.pad_name(JOY_BUTTON_A, pad.pad), PlayerInput.pad_name(JOY_BUTTON_B, pad.pad)]


func _set_option(option: StringName, value: Variant) -> void:
	if _filling:
		return
	Settings.set(option, value)
	Settings.apply()
	_name_buttons()


func _name_buttons() -> void:
	invert.text = "Invert look:  %s" % ("On" if Settings.invert_look else "Off")
	fullscreen.text = "Full screen:  %s" % ("On" if Settings.fullscreen else "Off")
	graphics.text = "Graphics:  %s" % GRAPHICS_NAMES[Settings.graphics]
