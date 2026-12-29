class_name Hud
extends Control
## What one player sees over the picture: a dot to aim with, what they can use, how they are holding up,
## what they carry and what to do next.

@export var player: Player

const POP_TIME := 2.4 ## seconds a "+2 Timber" stays up
const GOLD := Color(0.98, 0.72, 0.26)
const INK := Color(0.04, 0.05, 0.07)
const ALWAYS: Array[StringName] = [&"timber", &"plastic", &"rope"] ## the goods at the top of the screen even when you have none

@onready var sight: Sight = $Sight
@onready var use_label: Label = $Use
@onready var hints: Label = $Hints
@onready var message: Label = $Message
@onready var under: ColorRect = $Under
@onready var hurt: ColorRect = $Hurt
@onready var health: Meter = $Meters/Health
@onready var water: Meter = $Meters/Water
@onready var food: Meter = $Meters/Food
@onready var goods: Control = $Goods
@onready var tools: Control = $Tools
@onready var pops: Control = $Pops
@onready var goal: Control = $Goal
@onready var fader: ColorRect = $Fade

var _thing: Node = null
var _hint_time := 0.0 # starts counting once you start moving
var _message_time := 0.0
var _hurt := 0.0
var _tools_time := 0.0
var _goal_time := 0.0
var _until_goods := 0.0
var _rows: Dictionary[StringName, Dictionary] = {} # the "+2 Timber" lines on show


func _enter_tree() -> void:
	if player: # it is set before this goes on screen
		player.hud = self


func _ready() -> void:
	player.hud = self
	player.looking_at.connect(_on_looking_at)
	player.said.connect(say)
	player.controls.device_changed.connect(_refresh)
	player.pockets.changed.connect(_show_goods)
	player.pockets.got.connect(_on_got)
	player.pockets.no_room.connect(func(kind: StringName) -> void: _pop(&"full_" + kind, kind, "No room for more %s" % Catalogue.GOODS[kind].to_lower(), 0))
	player.needs.hurt.connect(func(amount: float) -> void: _hurt = clampf(_hurt + amount / 30.0, 0.35, 1.0))
	player.hands.swapped.connect(func(_tool: StringName) -> void: _show_tools())
	player.goals.changed.connect(_show_goal)
	_refresh()
	_show_goods()
	_show_tools()
	_show_goal()


func _process(delta: float) -> void:
	if _hint_time > 0.0 or player.velocity.length() > 1.0:
		_hint_time += delta
	hints.modulate.a = clampf(1.0 - (_hint_time - 16.0) / 2.0, 0.0, 1.0)
	hints.visible = hints.modulate.a > 0.0
	_message_time -= delta
	message.modulate.a = clampf(_message_time, 0.0, 1.0)
	under.visible = player.eyes_under
	health.value = player.needs.health
	water.value = player.needs.water
	food.value = player.needs.food
	sight.power = player.hands.hook.power
	_hurt = move_toward(_hurt, 0.0, delta * 1.3)
	var faint := 0.55 * (1.0 - smoothstep(10.0, 35.0, player.needs.health)) * (0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.006))
	hurt.visible = maxf(_hurt, faint) > 0.01
	if hurt.visible:
		(hurt.material as ShaderMaterial).set_shader_parameter(&"amount", maxf(_hurt, faint))
	_until_goods -= delta
	if _until_goods <= 0.0: # what is in the lockers changes too, and counts only while you are aboard
		_until_goods = 0.25
		_show_goods()
	_tools_time -= delta
	tools.modulate.a = clampf(_tools_time, 0.0, 1.0)
	_goal_time -= delta
	goal.modulate = GOLD.lerp(Color.WHITE, clampf(1.0 - _goal_time, 0.0, 1.0))
	for key: StringName in _rows.keys():
		var r: Dictionary = _rows[key]
		r.age += delta
		(r.line as Control).modulate.a = clampf((POP_TIME - r.age) / 0.5, 0.0, 1.0)
		if r.age > POP_TIME:
			(r.line as Control).queue_free()
			_rows.erase(key)
	if _thing and is_instance_valid(_thing) and not player.controls.in_list:
		_show_use()
	else:
		use_label.visible = player.carrying != null and not player.controls.in_list
		if use_label.visible:
			use_label.text = player.carrying.words(player)


func say(text: String, seconds := 4.0) -> void:
	message.text = text
	_message_time = seconds


## A reminder that comes up again and again. It waits until nothing else is being said.
func hint(text: String) -> void:
	if _message_time <= 0.0 or message.text == text:
		say(text, 1.0)


## Darkens the whole picture, or brings it back. Wait for it with "await".
func fade(to: float, seconds: float) -> void:
	var t := create_tween()
	t.tween_property(fader, "modulate:a", to, seconds)
	await t.finished


func _on_looking_at(thing: Node) -> void:
	_thing = thing


func _show_use() -> void:
	var words: String = _thing.call(&"prompt", player)
	use_label.visible = words != ""
	use_label.text = "[%s]  %s" % [player.controls.button_name(&"interact"), words]


func _show_goods() -> void:
	for row: Control in goods.get_children():
		var kind := StringName(row.name.to_snake_case())
		var mine: int = player.pockets.goods.get(kind, 0)
		var stored := player.pockets.have(kind) - mine
		row.visible = mine + stored > 0 or kind in ALWAYS
		(row.get_node("Mine") as Label).text = str(mine)
		(row.get_node("Stored") as Label).text = "+%d" % stored if stored > 0 else ""


func _on_got(kind: StringName, amount: int) -> void:
	_pop(kind, kind, "", amount)


## A line that floats up beside the dot. Getting more of the same thing adds to the line that is already there.
func _pop(key: StringName, kind: StringName, words: String, amount: int) -> void:
	if not _rows.has(key):
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var picture := TextureRect.new()
		picture.texture = Catalogue.icon(kind)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.custom_minimum_size = Vector2(46, 46)
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		line.add_child(picture)
		var label := Label.new()
		label.add_theme_font_size_override("font_size", 34)
		line.add_child(label)
		pops.add_child(line)
		_rows[key] = {"line": line, "label": label, "age": 0.0, "amount": 0}
	var r := _rows[key]
	r.age = 0.0
	r.amount += amount
	(r.label as Label).text = words if words != "" else "+%d  %s" % [r.amount, Catalogue.GOODS[kind]]


func _show_tools() -> void:
	for slot in tools.get_children():
		var tool := StringName(slot.name.to_snake_case())
		(slot as Control).visible = player.hands.has(tool)
		var box := (slot as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
		box.border_color = GOLD if player.hands.holding == tool else INK
	_tools_time = 3.0 if player.hands.tools.size() > 1 else 0.0


func _show_goal() -> void:
	var g := player.goals
	var words := goal.get_node("Lines/Words") as Label
	if words.text != g.now or g.ticked:
		_goal_time = 2.0
	goal.visible = g.now != ""
	words.text = g.now
	(goal.get_node("Lines/How") as Label).text = g.how
	(goal.get_node("Tick") as TickBox).ticked = g.ticked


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
