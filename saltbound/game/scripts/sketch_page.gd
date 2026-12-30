class_name SketchPage
extends Control
## The drawings in the log book, one on each side of the fold. Left and right turn over to the next two.

const SHEET := Vector2(420, 315)

var player: Player

var _at := 0
var _sheets: Array[ColorRect] = []
var _words: Array[Label] = []


func _init() -> void:
	for i in 2:
		var r := ColorRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(r)
		_sheets.append(r)
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_color_override(&"font_color", Letters.FADED)
		l.add_theme_constant_override(&"outline_size", 0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		_words.append(l)


func _ready() -> void:
	for r in _sheets:
		r.material = (load("res://materials/sketch_page.tres") as ShaderMaterial).duplicate()
	visibility_changed.connect(_show)
	resized.connect(_show)


func turn(way: Vector2i) -> void:
	if way.x != 0:
		_at += way.x * 2
		_show()


func _show() -> void:
	if not is_visible_in_tree() or not is_instance_valid(player):
		return
	var sketches := Sketches.of(player)
	var n := sketches.all.size() if sketches else 0
	_at = posmod(_at, maxi(ceili(n / 2.0) * 2, 2))
	for i in 2:
		var left := 46.0 + 508.0 * i
		_sheets[i].position = Vector2(left, 74)
		_sheets[i].size = SHEET
		_words[i].position = Vector2(left, 74 + SHEET.y + 14.0)
		_words[i].size = Vector2(SHEET.x, 90)
		_sheets[i].visible = _at + i < n
		_words[i].text = ""
		if _at + i >= n:
			continue
		var d := sketches.all[_at + i]
		var picture := Sketches.image_of(d)
		var m := _sheets[i].material as ShaderMaterial
		m.set_shader_parameter(&"view", picture)
		m.set_shader_parameter(&"drawn", 1.0 if picture else 0.0)
		_words[i].text = "%s\nDay %d" % [Places.ALL[StringName(d.place)].name, int(d.day)]
	if n == 0:
		_words[0].position.y = 200.0
		_words[0].text = "No drawings yet. Now and then somebody in the town wants to know what a place really looks like"
