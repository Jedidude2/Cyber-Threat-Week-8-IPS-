class_name MapPage
extends Control
## The maps in the log book. Left and right turn to the next one. A ring round the cross means that it has been dug up.

var player: Player

var _sheet := MapSheet.new()
var _words := Label.new()
var _at := 0


func _init() -> void:
	add_child(_sheet)
	add_child(_words)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.set_anchors_preset(Control.PRESET_FULL_RECT)
	_words.anchor_right = 0.5 # on one page, not over the fold
	_words.offset_left = 46.0
	_words.offset_right = -34.0
	_words.add_theme_color_override(&"font_color", Letters.FADED)
	_words.add_theme_constant_override(&"outline_size", 0)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	visibility_changed.connect(_show)
	resized.connect(_show)


func turn(way: Vector2i) -> void:
	if way.x != 0:
		_at += way.x
		_show()


func _show() -> void:
	if not is_visible_in_tree() or not is_instance_valid(player):
		return
	var hunt := TreasureHunt.of(player)
	var all := MapTool.in_order(hunt) if hunt else ([] as Array[int])
	_sheet.visible = not all.is_empty()
	_words.text = "" if not all.is_empty() else "No maps yet. Now and then a bottle drifts by with something rolled up in it"
	if all.is_empty():
		return
	_at = posmod(_at, all.size())
	var k := minf(size.x / MapSheet.SIZE.x, size.y / MapSheet.SIZE.y)
	_sheet.scale = Vector2.ONE * k
	_sheet.position = (size - MapSheet.SIZE * k) * 0.5
	var d := hunt.spots[all[_at]]
	_sheet.show_way(hunt.land(StringName(d.place)), d, d.out)
