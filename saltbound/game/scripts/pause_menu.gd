class_name PauseMenu
extends Control
## The menu. Works with a mouse, a keyboard, or one stick and one button.

signal opened
signal closed
signal go_home_pressed
signal start_again_pressed
signal quit_pressed

@onready var first: Button = %Resume
@onready var mouse_speed: HSlider = %MouseSpeed
@onready var stick_speed: HSlider = %StickSpeed
@onready var volume: HSlider = %Volume
@onready var invert: Button = %Invert
@onready var rumble: Button = %Rumble
@onready var graphics: Button = %Graphics
@onready var fullscreen: Button = %Fullscreen
@onready var again: Button = %Again
@onready var quit: Button = %Quit
@onready var help: Label = %Help
@onready var pad: MenuPad = $MenuPad

const GRAPHICS_NAMES: Array[String] = ["Automatic", "Low", "Medium", "High"]
const RUMBLE_NAMES: Array[String] = ["Off", "Soft", "Full"]
const WARN := Color(1.0, 0.62, 0.42)

var saves: Saves:
	set(s):
		saves = s
		saves.saved.connect(func(_worked: bool) -> void: _show_help())

var _filling := false
var _sure := false # "Start again" has been pressed once
var _asked_for := 0.0 # and the question has been up this long


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	first.pressed.connect(close)
	%Home.pressed.connect(func() -> void: go_home_pressed.emit())
	quit.pressed.connect(func() -> void: quit_pressed.emit())
	again.pressed.connect(_on_again)
	again.focus_exited.connect(_unsure)
	again.mouse_exited.connect(_unsure)
	quit.visible = not OS.has_feature("web")
	fullscreen.visible = not OS.has_feature("web")
	var last: Control = quit if quit.visible else %Home as Control
	first.focus_neighbor_top = first.get_path_to(last) # up from the top goes to the bottom, and back
	last.focus_neighbor_bottom = last.get_path_to(first)
	mouse_speed.value_changed.connect(func(v: float) -> void: _set_option(&"mouse_speed", v))
	stick_speed.value_changed.connect(func(v: float) -> void: _set_option(&"stick_speed", v))
	volume.value_changed.connect(func(v: float) -> void: _set_option(&"volume", v))
	invert.pressed.connect(func() -> void: _set_option(&"invert_look", not Settings.invert_look))
	rumble.pressed.connect(func() -> void: _step_rumble(1))
	fullscreen.pressed.connect(func() -> void: _set_option(&"fullscreen", not Settings.fullscreen))
	graphics.pressed.connect(func() -> void: _step_graphics(1))
	pad.sideways.connect(_on_sideways)
	pad.device_changed.connect(_show_help)


## controller: the number of the controller that asked for the menu, or -1 for the keyboard and mouse.
func open(controller := -1) -> void:
	if visible:
		return
	pad.pad = controller
	_unsure()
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


func _process(delta: float) -> void:
	_asked_for += delta


## Losing a raft takes two presses. Moving off the line in between puts it back as it was.
func _on_again() -> void:
	if not _sure:
		_sure = true
		_asked_for = 0.0
		_name_buttons()
	elif _asked_for > 0.7: # a double click is not an answer
		start_again_pressed.emit()


func _unsure() -> void:
	_sure = false
	_name_buttons()


## Left and right change an option, the same as pressing it.
func _on_sideways(line: Control, way: int) -> void:
	if line == graphics:
		_step_graphics(way)
	elif line == rumble:
		_step_rumble(way)
	elif line == invert or line == fullscreen:
		(line as Button).pressed.emit()


func _step_graphics(way: int) -> void:
	_set_option(&"graphics", posmod(Settings.graphics + way, GRAPHICS_NAMES.size()))


## The controller shakes once the way it will from now on. The game stands still behind the menu, so this goes straight to it.
func _step_rumble(way: int) -> void:
	_set_option(&"rumble", posmod(Settings.rumble + way, RUMBLE_NAMES.size()))
	if pad.pad >= 0:
		var hard := Feel.STRENGTHS[Settings.rumble]
		Feel.turn_motors(pad.pad, 0.4 * hard, 0.9 * hard, 0.18)


func _show_help() -> void:
	if pad.pad < 0:
		help.text = "Enter  select      Escape  back"
	else:
		help.text = "%s  select      %s  back" % [PlayerInput.pad_name(JOY_BUTTON_A, pad.pad), PlayerInput.pad_name(JOY_BUTTON_B, pad.pad)]
	if saves and saves.in_words() != "":
		help.text += "\n" + saves.in_words()


func _set_option(option: StringName, value: Variant) -> void:
	if _filling:
		return
	Settings.set(option, value)
	Settings.apply()
	Settings.save_soon()
	_name_buttons()


func _name_buttons() -> void:
	invert.text = "Invert look:  %s" % ("On" if Settings.invert_look else "Off")
	rumble.text = "Rumble:  %s" % RUMBLE_NAMES[Settings.rumble]
	fullscreen.text = "Full screen:  %s" % ("On" if Settings.fullscreen else "Off")
	graphics.text = "Graphics:  %s" % GRAPHICS_NAMES[Settings.graphics]
	again.text = "Press again to lose this raft" if _sure else "Start again"
	for part: StringName in [&"font_color", &"font_focus_color", &"font_hover_color"]:
		if _sure:
			again.add_theme_color_override(part, WARN)
		else:
			again.remove_theme_color_override(part)
