class_name SpeechCard
extends Control
## What somebody says to you, on a slip of paper near the bottom of your own screen: their name and a line or two.
## SpeechCard.of(player).show_line("Nola", "Mind the winch.", 4.0)

const WIDE := 700.0 ## as laid out for a full screen
const BIG := 31

var who_says := ""
var line := ""
var left := 0.0

var _shown := 0.0 # how much of it has slid in
var _letters := 0.0 # how much of the line has been said


## This person's card. It is made the first time somebody talks to them. Null while they have no screen yet.
static func of(who: Player) -> SpeechCard:
	if who.hud == null:
		return null
	var card := who.hud.get_node_or_null(^"SpeechCard") as SpeechCard
	if card == null:
		card = SpeechCard.new()
		card.name = "SpeechCard"
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.set_anchors_preset(Control.PRESET_FULL_RECT)
		who.hud.add_child(card)
		who.hud.move_child(card, 0) # under everything you can press
	return card


func show_line(from: String, words: String, seconds := 4.0) -> void:
	if words != line or left <= 0.0:
		_letters = 0.0
	who_says = from
	line = words
	left = seconds
	show()
	queue_redraw()


func _process(delta: float) -> void:
	left -= delta
	_shown = move_toward(_shown, 1.0 if left > 0.0 else 0.0, delta * 5.0)
	if _shown <= 0.0:
		hide()
		return
	_letters = minf(_letters + delta * 46.0, line.length())
	queue_redraw()


func _draw() -> void:
	if line == "" or _shown <= 0.0:
		return
	var small := clampf(minf(size.x / 960.0, size.y / 560.0), 0.42, 1.0)
	if size.y >= 1000.0 and size.x >= 1800.0:
		small = 1.12
	var from := 0.0 # an open bag or trade page keeps the left side, and the words go beside it if there is room
	var bag := get_parent().get_node_or_null(^"BagScreen") as BagScreen
	if bag and bag.open:
		var edge := (bag.sheet.get_global_rect().end.x - get_global_rect().position.x) / small
		from = edge if size.x / small - edge > 420.0 else 0.0
	var wide := minf(WIDE, size.x / small - from - 60.0)
	var lines := Letters.break_up(line, BIG, wide - 64.0)
	var step := Letters.high(BIG) * 0.96
	var high := 62.0 + step * lines.size() + 20.0
	var slide := 1.0 - pow(1.0 - _shown, 3.0)
	var where := Vector2(from + (size.x / small - from - wide) / 2.0, size.y / small * 0.70 - high * 0.5 + (1.0 - slide) * 60.0)
	draw_set_transform(where * small, deg_to_rad(-0.6), Vector2(small, small))
	modulate.a = slide
	draw_style_box(BagCard.paper(), Rect2(0, 0, wide, high))
	Letters.write(self, who_says, Vector2(32, 12), 36, Letters.RUST, 0, Letters.LEFT, true)
	var said := int(_letters)
	for i in lines.size():
		var part := lines[i].substr(0, maxi(said, 0))
		said -= lines[i].length() + 1
		if part != "":
			Letters.write(self, part, Vector2(32, 58 + i * step), BIG, Letters.INK, 0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
