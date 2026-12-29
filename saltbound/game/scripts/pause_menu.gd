class_name PauseMenu
extends Control
## The menu. Works with a mouse, a keyboard, or one stick and one button.

signal opened
signal closed
signal go_home_pressed
signal start_again_pressed
signal quit_pressed
signal second_pressed ## someone else wants to play, or the second player wants to leave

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
@onready var second: Button = %Second
@onready var split: Button = %Split
@onready var help: Label = %Help
@onready var part: Control = $Part ## the part of the screen it is on: all of it, or one player's half
@onready var list: BoxContainer = $Part/List
@onready var more: BoxContainer = $Part/More ## a second column, for a screen that is too low for one
@onready var title: Label = $Part/List/Title
@onready var pad: MenuPad = $MenuPad

const GRAPHICS_NAMES: Array[String] = ["Automatic", "Low", "Medium", "High"]
const RUMBLE_NAMES: Array[String] = ["Off", "Soft", "Full"]
const SPLIT_NAMES: Array[String] = ["Side by side", "One above the other"]
const WARN := Color(1.0, 0.62, 0.42)

var who: Player = null ## whose menu it is, with two players. Nobody with one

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
	mouse_speed.value_changed.connect(func(v: float) -> void: _set_option(&"mouse_speed", v))
	stick_speed.value_changed.connect(func(v: float) -> void: _set_option(&"stick_speed", v))
	volume.value_changed.connect(func(v: float) -> void: _set_option(&"volume", v))
	invert.pressed.connect(func() -> void: _set_option(&"invert_look", not Settings.invert_look))
	rumble.pressed.connect(func() -> void: _step_rumble(1))
	fullscreen.pressed.connect(func() -> void: _set_option(&"fullscreen", not Settings.fullscreen))
	graphics.pressed.connect(func() -> void: _step_graphics(1))
	split.pressed.connect(func() -> void: _set_option(&"split", 1 - Settings.split))
	second.pressed.connect(func() -> void: second_pressed.emit())
	Settings.changed.connect(func() -> void: _lay_out.call_deferred()) # the halves may be somewhere else now
	pad.sideways.connect(_on_sideways)
	pad.device_changed.connect(_show_help)


## controller: the number of the controller that asked for the menu, or -1 for the keyboard and mouse. With two players,
## "by" is the one who pressed it, and the menu comes up on their half of the screen.
func open(controller := -1, by: Player = null) -> void:
	if visible:
		return
	_belong_to(by, controller)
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
	_lay_out()
	first.grab_focus()
	opened.emit()


func _belong_to(by: Player, controller: int) -> void:
	var people := get_tree().get_nodes_in_group(&"players")
	who = null
	if people.size() > 1 and get_tree().get_nodes_in_group(&"views").size() > 1:
		who = by if by else people[0] as Player
	pad.only = who
	pad.pad = controller


## The lines in the order they come in, from top to bottom. In two columns the first column comes first.
func _in_order(low: bool) -> Array[Control]:
	var options: Array[Control] = [mouse_speed, stick_speed, volume, invert, rumble, fullscreen, graphics, split]
	var all: Array[Control] = [first, second]
	var others: Array[Control] = [again, %Home, quit]
	all.append_array(others if low else options)
	all.append_array(options if low else others)
	return all.filter(func(c: Control) -> bool: return c.visible)


## Fits the menu into the half of whoever opened it, or into the whole screen.
func _lay_out() -> void:
	if not visible:
		return
	var place := Rect2(who.hud.position, who.hud.size) if who and who.hud else Rect2(Vector2.ZERO, size)
	part.position = place.position
	part.size = place.size
	var low := place.size.y < Hud.LOW
	split.visible = who != null
	second.text = "Second player leaves" if who else "Second player"
	title.add_theme_font_size_override(&"font_size", 60 if low else 104)
	var order := _in_order(low)
	for i in order.size():
		var line := order[i]
		var row: Control = line.get_parent() if line is Range else line # a slider sits in a row with its name
		var home := more if low and (line is Range or line in [invert, rumble, fullscreen, graphics, split]) else list
		if row.get_parent() != home:
			row.reparent(home, false)
		home.move_child(row, -1)
		var above := order[posmod(i - 1, order.size())] # up from the top goes to the bottom, and back
		var below := order[(i + 1) % order.size()]
		line.focus_neighbor_top = line.get_path_to(above)
		line.focus_neighbor_bottom = line.get_path_to(below)
	list.move_child(help, -1)
	more.visible = low
	var gap := 8 if low else 11
	list.add_theme_constant_override(&"separation", gap)
	more.add_theme_constant_override(&"separation", gap)
	for column: BoxContainer in [list, more]:
		var tall := maxf(column.get_combined_minimum_size().y, 1.0)
		var small := minf(1.0, (place.size.y - 24.0) / tall)
		var wide := 630.0 if not low else 560.0
		column.size = Vector2(wide, tall)
		column.scale = Vector2.ONE * small
		var left := minf(130.0, maxf((place.size.x - wide) * 0.5, 20.0)) if not low else (130.0 if column == list else 130.0 + 700.0)
		column.position = Vector2(left, (place.size.y - tall * small) * 0.5)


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
		if who and not who.controls.hears(event):
			_move_over(event)
		else:
			close()


## The other player wants the menu, so it comes over to them.
func _move_over(event: InputEvent) -> void:
	for other: Player in get_tree().get_nodes_in_group(&"players"):
		if other.controls.hears(event):
			_belong_to(other, event.device if event is InputEventJoypadButton else -1)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if pad.pad < 0 else Input.MOUSE_MODE_HIDDEN
			_unsure()
			_show_help()
			_lay_out()
			first.grab_focus()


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
	elif line == invert or line == fullscreen or line == split:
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
	if who:
		help.text += "\nFor two, shadows and far things are simpler"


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
	split.text = "Screen:  %s" % SPLIT_NAMES[Settings.split]
	again.text = "Press again to lose this raft" if _sure else "Start again"
	for part: StringName in [&"font_color", &"font_focus_color", &"font_hover_color"]:
		if _sure:
			again.add_theme_color_override(part, WARN)
		else:
			again.remove_theme_color_override(part)
