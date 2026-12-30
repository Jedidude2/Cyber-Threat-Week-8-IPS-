class_name Hud
extends Control
## What one player sees over the picture: a dot to aim with, what they can use, how they are holding up,
## and what to do next. What they carry is in bag_screen.gd and goods_news.gd.
## SIZE RULE: with two players this screen is half as wide or half as high, so call  hud.fit(panel, Vector2(wide, high))  once with the size your panel was laid out for, and it shrinks when it has to.
##
## hud.room is how big this screen is now, and it sends "resized" when that changes. hud.scale_for(Vector2(wide, high)) is
## the scale on its own, for those who would rather do something cleverer than shrink. A whole screen is 1920 x 1080 at
## least, half of one is 957 x 1080 or 1920 x 537.

@export var player: Player

const GOLD := Color(0.98, 0.72, 0.26)
const INK := Color(0.04, 0.05, 0.07)
const NARROW := 1400.0 ## a screen less wide than this is half of one, with the other player beside you
const LOW := 800.0 ## and one less high than this has the other player above or below it

@onready var sight: Sight = $Sight
@onready var use_label: Label = $Use
@onready var hints: Label = $Hints
@onready var message: Label = $Message
@onready var under: ColorRect = $Under
@onready var hurt: ColorRect = $Hurt
@onready var health: Meter = $Meters/Health
@onready var water: Meter = $Meters/Water
@onready var food: Meter = $Meters/Food
@onready var tools: Control = $Tools
@onready var goal: Control = $Goal
@onready var fader: ColorRect = $Fade

var _thing: Node = null
var _hint_time := 0.0 # starts counting once you start moving
var _message_time := 0.0
var _hurt := 0.0
var _tools_time := 0.0
var _goal_time := 0.0
var _goal_words := ""
var _usual: Dictionary[Control, Array] = {} # where things are on a whole screen, once they have been moved

var room: Vector2: ## how much space there is on this screen, in the units everything is laid out in
	get:
		return size


func _enter_tree() -> void:
	if player: # it is set before this goes on screen
		player.hud = self


func _ready() -> void:
	player.hud = self
	player.looking_at.connect(_on_looking_at)
	player.said.connect(say)
	player.controls.device_changed.connect(_refresh)
	player.needs.hurt.connect(func(amount: float) -> void: _hurt = clampf(_hurt + amount / 30.0, 0.35, 1.0))
	player.hands.swapped.connect(func(_tool: StringName) -> void: _show_tools())
	player.goals.changed.connect(_show_goal)
	tools.grow_horizontal = Control.GROW_DIRECTION_BOTH
	resized.connect(_arrange)
	_arrange()
	_refresh()
	_show_tools()
	_show_goal()


func _process(delta: float) -> void:
	if _hint_time > 0.0 or player.velocity.length() > 1.0:
		_hint_time += delta
	hints.modulate.a = clampf(1.0 - (_hint_time - 16.0) / 2.0, 0.0, 1.0)
	var card := get_node_or_null(^"SpeechCard") as CanvasItem # on half a screen it lies where the hints are
	hints.visible = hints.modulate.a > 0.0 and not ((is_narrow() or is_low()) and card != null and card.visible)
	_message_time -= delta
	message.modulate.a = clampf(_message_time, 0.0, 1.0)
	under.visible = player.eyes_under
	health.value = player.needs.health
	water.value = player.needs.water
	food.value = player.needs.food
	sight.power = maxf(player.hands.hook.power, player.mate.held_for)
	if player.mate.is_down(): # it gets darker the longer nobody comes
		fader.modulate.a = lerpf(0.72, 0.30, player.mate.down_for / Mate.DOWN_TIME)
	_hurt = move_toward(_hurt, 0.0, delta * 1.3)
	var faint := 0.55 * (1.0 - smoothstep(10.0, 35.0, player.needs.health)) * (0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.006))
	hurt.visible = maxf(_hurt, faint) > 0.01
	if hurt.visible:
		(hurt.material as ShaderMaterial).set_shader_parameter(&"amount", maxf(_hurt, faint))
	_tools_time -= delta
	tools.modulate.a = clampf(_tools_time, 0.0, 1.0)
	_goal_time -= delta
	goal.modulate = GOLD.lerp(Color.WHITE, clampf(1.0 - _goal_time, 0.0, 1.0))
	if is_low() and player.controls.in_list: # there is only room for one or the other
		goal.modulate.a = 0.0
	if player.mate.words != "":
		use_label.visible = true
		use_label.text = player.mate.words
	elif _thing and is_instance_valid(_thing) and not player.controls.in_list:
		_show_use()
	else:
		var busy: Node = player.carrying if player.carrying else player.holding_on
		use_label.visible = is_instance_valid(busy) and not player.controls.in_list
		if use_label.visible:
			use_label.text = busy.call(&"words", player)


# ---------------------------------------------------------------- half a screen

## Takes up this part of the window. An empty one means all of it.
func fill(place: Rect2) -> void:
	clip_contents = place.has_area()
	if clip_contents:
		_put(self, Vector4.ZERO, Vector4(place.position.x, place.position.y, place.end.x, place.end.y))
	else:
		_put(self, Vector4(0, 0, 1, 1), Vector4.ZERO)


func is_narrow() -> bool:
	return size.x < NARROW


func is_low() -> bool:
	return size.y < LOW


## How much something of this size has to shrink to fit on this screen: 1 if it fits as it is.
func scale_for(needs: Vector2) -> Vector2:
	return Vector2.ONE * minf(1.0, minf(size.x / maxf(needs.x, 1.0), size.y / maxf(needs.y, 1.0)))


## Shrinks a panel whenever this screen is too small for it. "needs" is the size of screen it was laid out for.
## It shrinks towards the point it is anchored to: the middle, a corner or an edge.
func fit(panel: Control, needs: Vector2) -> void:
	var now := func() -> void:
		var hangs_on := Vector2(panel.anchor_left + panel.anchor_right, panel.anchor_top + panel.anchor_bottom) * 0.5
		panel.pivot_offset = (panel.get_parent() as Control).size * hangs_on - panel.position if panel.get_parent() is Control else Vector2.ZERO
		panel.scale = scale_for(needs)
	resized.connect(now)
	panel.resized.connect(now)
	now.call()


## Half a screen has no room for everything in its usual place.
func _arrange() -> void:
	for c in _usual:
		var was := _usual[c]
		_put(c, was[0], was[1])
	message.autowrap_mode = TextServer.AUTOWRAP_OFF
	hints.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_show_goal.call_deferred()
	if is_narrow():
		_move(goal, Vector4(0, 0, 1, 0), Rect2(32, 26, -64, 56))
		_move(message, Vector4(0, 0, 1, 0), Rect2(40, 200, -80, 60))
		message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_move(use_label, Vector4(0, 0.5, 1, 0.5), Rect2(20, 46, -40, 50))
		_move(tools, Vector4(0.5, 1, 0.5, 1), Rect2(-300, -290, 600, 80)) # over the meters
	elif is_low():
		_move(message, Vector4(0.5, 0, 0.5, 0), Rect2(-700, 112, 1400, 60))
		_move(hints, Vector4(1, 1, 1, 1), Rect2(-604, -362, 560, 330))
		hints.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## anchors: left, top, right, bottom. Where: from those, and the size is on top of what lies between them.
func _move(c: Control, anchors: Vector4, where: Rect2) -> void:
	if not _usual.has(c):
		_usual[c] = [Vector4(c.anchor_left, c.anchor_top, c.anchor_right, c.anchor_bottom), Vector4(c.offset_left, c.offset_top, c.offset_right, c.offset_bottom)]
	_put(c, anchors, Vector4(where.position.x, where.position.y, where.end.x, where.end.y))


func _put(c: Control, anchors: Vector4, offsets: Vector4) -> void:
	c.anchor_left = anchors.x
	c.anchor_top = anchors.y
	c.anchor_right = anchors.z
	c.anchor_bottom = anchors.w
	c.offset_left = offsets.x
	c.offset_top = offsets.y
	c.offset_right = offsets.z
	c.offset_bottom = offsets.w


# ---------------------------------------------------------------- words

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
	var words := StormDeck.words_for(_thing, player, _thing.call(&"prompt", player))
	use_label.visible = words != ""
	use_label.text = "[%s]  %s" % [player.controls.button_name(&"interact"), words]


func _show_tools() -> void:
	for slot in tools.get_children():
		var tool := StringName(slot.name.to_snake_case())
		(slot as Control).visible = player.hands.has(tool)
		var box := (slot as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
		box.border_color = GOLD if player.hands.holding == tool else INK
	_tools_time = 3.0 if player.hands.tools.size() > 1 else 0.0


func _show_goal() -> void:
	var g := player.goals
	if _goal_words != g.now or g.ticked:
		_goal_time = 2.0
	_goal_words = g.now
	goal.visible = g.now != ""
	var room := size.x - goal.position.x - 90.0
	_one_line(goal.get_node("Lines/Words") as Label, g.now, 34, room if is_narrow() else minf(room, size.x * 0.5 - 420.0)) # the compass is beside it
	_one_line(goal.get_node("Lines/How") as Label, g.how, 29, room if is_narrow() else minf(room, size.x * 0.5 - 60.0))
	(goal.get_node("Tick") as TickBox).ticked = g.ticked


## Puts words into a label in one line: smaller if it has to be, and without the last sentence if even that is too long.
func _one_line(label: Label, text: String, usual: int, space: float) -> void:
	var font := label.get_theme_font(&"font")
	var big := usual
	while true:
		big = usual
		while big > usual * 3 / 4 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > space:
			big -= 1
		if not text.contains(". ") or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x <= space:
			break
		text = text.left(text.rfind(". "))
	label.add_theme_font_size_override(&"font_size", big)
	label.text = text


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
