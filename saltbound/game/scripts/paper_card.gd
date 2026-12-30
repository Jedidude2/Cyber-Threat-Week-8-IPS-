class_name PaperCard
extends Control
## A bit of paper that comes up on a player's own screen for a while: what a sign says, a letter out of a bottle, or what somebody
## has just found out. The game goes on behind it.
##
##   PaperCard.show_to(who, {"title": "Moved", "says": "Follow the arrow", "hand": &"tug", "strike": "The arch"}, 7.0)

const WIDE := 460.0
const PAD := 34.0

var card := {} ## what is on it, or nothing
var left := 0.0 ## seconds

const SKETCH := 132.0 ## how high the picture on it is, when there is one

var _slide := 0.0
var _high := 200.0
var _lines: PackedStringArray = []
var _who := &"nan"
var _size := 28
var _age := 0.0


static func of(who: Player) -> PaperCard:
	return who.hud.get_node_or_null(^"PaperCard") as PaperCard if who.hud else null


## No seconds means long enough to read it.
static func show_to(who: Player, what: Dictionary, seconds := 0.0) -> void:
	var one := of(who)
	if one:
		one.begin(what, seconds)


static func show_all(near: Node, what: Dictionary, seconds := 0.0) -> void:
	for who: Player in near.get_tree().get_nodes_in_group(&"players"):
		show_to(who, what, seconds)


func begin(what: Dictionary, seconds: float) -> void:
	card = what
	_who = StringName(str(what.get("hand", "nan")))
	if not JobNote.HANDS.has(_who):
		_who = &"nan"
	_size = roundi(29.0 * float(JobNote.HANDS[_who].big))
	var says := String(what.get("says", ""))
	left = seconds if seconds > 0.0 else 4.5 + says.length() * 0.062
	_age = 0.0
	_lines = JobNote.break_up(_who, says, _size, WIDE - PAD * 2.0)
	_high = _top() + PAD + 62.0 + (46.0 if what.has("strike") else 0.0) + (SKETCH if what.has("sketch") else 0.0) + _lines.size() * JobNote.step_of(_who, _size)
	((get_parent() as Hud).player).sounds.play("page", -18.0, 0.05, 1.1)
	queue_redraw()


## Where the writing begins on this sort of paper.
func _top() -> float:
	return maxf(WIDE * float(JobNote.HANDS[_who].top), PAD - 4.0)


func _process(delta: float) -> void:
	left -= delta
	_age += delta
	_slide = move_toward(_slide, 1.0 if left > 0.0 else 0.0, delta * 4.0)
	visible = _slide > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	if card.is_empty():
		return
	var s := minf(1.0, minf(size.x / 900.0, size.y / 640.0))
	var hud := get_parent() as Hud
	var t := 1.0 - pow(1.0 - _slide, 3.0)
	var to := Vector2(size.x - (WIDE + 70.0) * s, size.y * 0.5 - _high * s * 0.62)
	if hud.is_narrow():
		to = Vector2((size.x - WIDE * s) * 0.5, size.y * 0.20)
	var from := Vector2(size.x + 40.0, to.y + 60.0)
	draw_set_transform(from.lerp(to, t), lerpf(0.16, 0.02, t), Vector2(s, s))
	var ink: Color = JobNote.HANDS[_who].ink
	var r := Rect2(0, 0, WIDE, _high)
	for i in 3:
		draw_rect(Rect2(Vector2(5, 7) + Vector2(i, i) * 2.5, r.size - Vector2(i, i) * 2.0), Color(0, 0, 0, 0.14))
	JobNote.paper(self, r, _who)
	var y := _top()
	var room := WIDE - PAD * 2.0
	if card.has("sketch"): # a place somebody has just drawn for you
		var chart := Chart.of(self)
		var look := chart.look_of(StringName(str(card.sketch))) if chart else &"spot"
		var upto := clampf((_age - 0.35) / 1.5, 0.0, 1.0)
		ChartInk.picture(self, look, Vector2(WIDE * 0.5, y + SKETCH * 0.48), SKETCH * 0.44, ink, 3.2, upto)
		y += SKETCH
	if card.has("strike"): # what it said before somebody thought better of it
		var old := String(card.strike)
		var small := Letters.fitting(old, 34, room, true)
		var long := Letters.write(self, old, Vector2(PAD, y), small, Color(ink, 0.55), 0, Letters.LEFT, true)
		for i in 3:
			Letters.stroke(self, Vector2(PAD - 8.0, y + 16.0 + i * 7.0), Vector2(PAD + long + 10.0, y + 25.0 - i * 6.0), 3.4, JobNote.RED)
		y += 46.0
	var title := String(card.get("title", ""))
	var head := roundi(43.0 * float(JobNote.HANDS[_who].big))
	while head > 16 and JobNote.pen(_who).get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, head).x > room:
		head -= 1
	JobNote.write(self, _who, title, Vector2(PAD, y), head, ink, Letters.LEFT, true)
	y += 56.0
	for line in _lines:
		JobNote.write(self, _who, line, Vector2(PAD, y), _size, ink)
		y += JobNote.step_of(_who, _size)
