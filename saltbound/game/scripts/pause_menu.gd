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
	graphics.pressed.connect(func() -> void:
		_set_option(&"graphics", (Settings.graphics + 1) % GRAPHICS_NAMES.size()))


func open() -> void:
	if visible:
		return
	_filling = true
	mouse_speed.value = Settings.mouse_speed
	stick_speed.value = Settings.stick_speed
	volume.value = Settings.volume
	_name_buttons()
	_filling = false
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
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
