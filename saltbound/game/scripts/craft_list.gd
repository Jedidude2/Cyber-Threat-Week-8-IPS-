class_name CraftList
extends Control
## The list of things one person can make. It lies over their own screen only, and the game goes on behind it.
##
## "bag" opens and closes it. While it is open the buttons belong to the list (see PlayerInput.in_list).
## A tool is made on the spot. A piece for the raft goes to build mode, which is builder.gd.

const LINE := "res://scenes/craft_line.tscn"
const ROOM := 7 ## lines on show at once. A longer list scrolls
const PLAIN := Color(0.95, 0.93, 0.86)
const WARN := Color(1.0, 0.62, 0.42)
const SPACE := Vector2(880, 1080) ## the screen it was laid out for. On a smaller one, such as half of a split screen, it shrinks

var open := false
var at := 0 ## the line you are on. It is remembered for next time

var _lines: Array[CraftLine] = []
var _slide := 0.0
var _warn_time := 0.0
var _until_count := 0.0

@onready var hud: Hud = get_parent()
@onready var player: Player = hud.player
@onready var list: Control = $List
@onready var help: Label = $List/Help


func _ready() -> void:
	_fill()
	list.hide()
	player.needs.gave_out.connect(close)
	player.controls.device_changed.connect(_show_help)
	resized.connect(_fit)
	_fit()


## One line for everything that can be made now. A blueprint adds more.
func _fill() -> void:
	var crew := Crew.of(player)
	var want := Catalogue.RECIPES.keys().filter(func(k: StringName) -> bool: return Catalogue.is_open(k, crew))
	if want.size() == _lines.size():
		return
	for line in _lines:
		line.free()
	_lines.clear()
	for kind: StringName in want:
		var line: CraftLine = (load(LINE) as PackedScene).instantiate()
		$List/Lines.add_child(line)
		line.show_recipe(kind)
		_lines.append(line)
	at = clampi(at, 0, _lines.size() - 1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED: # the menu has opened
		close()


func _process(delta: float) -> void:
	var c := player.controls
	if open:
		if player.mode == Player.Mode.SWIM:
			close()
		elif c.take(&"bag", 0.3, true) or c.take(&"crouch", 0.3, true) or c.take(&"aim", 0.3, true):
			player.sounds.play("page", -23.0, 0.05, 0.9)
			close()
		else:
			_go(c.list_steps(delta))
			if c.take(&"jump", 0.3, true) or c.take(&"use_tool", 0.3, true) or c.take(&"interact", 0.3, true):
				_pick()
	elif not player.builder.active and c.take(&"bag", 0.3):
		show_list()
	_slide = move_toward(_slide, 1.0 if open else 0.0, delta * 9.0)
	list.visible = _slide > 0.0
	if not list.visible:
		return
	hud.hints.hide() # they would show through the gaps
	list.position.x = -90.0 * pow(1.0 - _slide, 2.0) * list.scale.x
	list.modulate.a = _slide
	_warn_time -= delta
	if _warn_time < 0.0 and _warn_time + delta >= 0.0:
		_show_help()
	_until_count -= delta
	if _until_count <= 0.0:
		_until_count = 0.1
		_count()


func show_list() -> void:
	if player.mode != Player.Mode.WALK:
		player.say("Climb out of the water first", 2.5)
		player.sounds.play("cant", -19.0)
		return
	_fill()
	open = true
	player.controls.in_list = true
	player.sounds.play("page", -22.0)
	_warn_time = -1.0
	_show_help()
	_mark()
	_count()


func close() -> void:
	if not open:
		return
	open = false
	player.controls.in_list = false


func _go(steps: int) -> void:
	var to := clampi(at + steps, 0, _lines.size() - 1)
	if to != at:
		at = to
		player.sounds.play("tick", -26.0)
		_warn_time = minf(_warn_time, 0.0)
		_mark()


func _mark() -> void:
	var first := clampi(at - ROOM + 2, 0, maxi(_lines.size() - ROOM, 0))
	for i in _lines.size():
		_lines[i].picked = i == at
		_lines[i].visible = i >= first and i < first + ROOM


func _pick() -> void:
	var kind := _lines[at].kind
	var recipe := Catalogue.RECIPES[kind]
	var missing := player.pockets.short_of(recipe.cost)
	if recipe.goes == &"hand" and player.hands.has(kind):
		_refuse("You already have one")
	elif not missing.is_empty() and not _can_mend_with(kind):
		_lines[at].cost.flash()
		_refuse(Builder.short_words(missing))
	elif recipe.goes in [&"hand", &"bag", &"arms"]:
		close()
		player.builder.make(kind)
	elif player.ship == null:
		_refuse("Stand on your raft to build this")
	else:
		player.sounds.play("page", -23.0, 0.05, 0.9)
		close()
		player.builder.start(kind)


## With something aboard to mend, a floor piece can be picked just for that, without the goods for a new one.
func _can_mend_with(kind: StringName) -> bool:
	return kind == &"floor" and player.builder.could_mend()


func _refuse(words: String) -> void:
	player.sounds.play("cant", -19.0)
	player.controls.rumble(0.0, 0.3, 0.07)
	help.text = words
	help.add_theme_color_override("font_color", WARN)
	_warn_time = 2.5


func _show_help() -> void:
	var c := player.controls
	help.text = "[%s]  make      [%s]  close" % [c.button_name(&"jump"), c.button_name(&"bag")]
	help.add_theme_color_override("font_color", PLAIN)


func _count() -> void:
	var have := {}
	for good in Catalogue.GOODS:
		have[good] = player.pockets.have(good)
	for line in _lines:
		line.refresh(have, Catalogue.RECIPES[line.kind].goes == &"hand" and player.hands.has(line.kind), _can_mend_with(line.kind))


func _fit() -> void:
	var s := minf(1.0, minf(size.x / SPACE.x, size.y / SPACE.y))
	list.scale = Vector2(s, s)
