class_name Hud
extends Control
## What one player sees over the picture: a dot to aim with, what you can use, and the controls to begin with.

@export var player: Player

@onready var dot: Control = $Dot
@onready var use_label: Label = $Use
@onready var hints: Label = $Hints
@onready var message: Label = $Message
@onready var under: ColorRect = $Under

var _thing: Node = null
var _hint_time := 0.0 # starts counting once you start moving
var _message_time := 0.0


func _ready() -> void:
	player.looking_at.connect(_on_looking_at)
	player.controls.device_changed.connect(_refresh)
	_refresh()


func _process(delta: float) -> void:
	if _hint_time > 0.0 or player.velocity.length() > 1.0:
		_hint_time += delta
	hints.modulate.a = clampf(1.0 - (_hint_time - 16.0) / 2.0, 0.0, 1.0)
	hints.visible = hints.modulate.a > 0.0
	_message_time -= delta
	message.modulate.a = clampf(_message_time, 0.0, 1.0)
	under.visible = player.eyes_under
	if _thing:
		_show_use()


func say(text: String, seconds := 4.0) -> void:
	message.text = text
	_message_time = seconds


func _on_looking_at(thing: Node) -> void:
	_thing = thing
	use_label.visible = thing != null
	if thing:
		_show_use()


func _show_use() -> void:
	use_label.text = "[%s]  %s" % [player.controls.button_name(&"interact"), _thing.call(&"prompt")]


func _refresh() -> void:
	var c := player.controls
	var rows: Array[String] = []
	if c.using_controller:
		rows = ["Left stick  move", "Right stick  look", "%s  jump, swim up, climb" % c.button_name(&"jump"), "Click left stick  sprint",
			"%s  crouch or dive" % c.button_name(&"crouch"), "%s  use" % c.button_name(&"interact"), "%s  menu" % c.button_name(&"pause")]
	else:
		rows = ["W A S D  move", "Mouse  look", "%s  jump, swim up, climb" % c.button_name(&"jump"), "%s  sprint" % c.button_name(&"sprint"),
			"%s  crouch or dive" % c.button_name(&"crouch"), "%s  use" % c.button_name(&"interact"), "%s  menu" % c.button_name(&"pause")]
	hints.text = "\n".join(rows)
	if _thing:
		_show_use()
