class_name GoodsNews
extends Control
## What has just changed in your bag, in the corner of your screen: "+2  Timber  (14)" slides in, waits and fades. Getting
## more of the same thing adds to the line that is there. A small bag sign shows while nothing more would fit.

const LINES := 5 ## at most this many at once
const STAYS := 3.2 ## seconds
const HIGH := 50.0
const SPACE := Vector2(880, 540) ## the screen it is laid out for. On a smaller one it shrinks

var _lines: Array[Dictionary] = [] # {"kind", "n", "words", "age", "in", "y", "hop"}
var _full := 0.0 # how much of the bag sign shows
var _full_hop := 0.0
var _until_look := 0.0
var _is_full := false

@onready var player: Player = (get_parent() as Hud).player


func _ready() -> void:
	player.pockets.got.connect(func(kind: StringName, n: int) -> void: _add(kind, n))
	player.pockets.spent.connect(func(kind: StringName, n: int) -> void: _add(kind, -n))
	player.pockets.no_room.connect(_no_room)


func _add(kind: StringName, n: int) -> void:
	if n == 0:
		return
	for l in _lines:
		if l.kind == kind and l.words == "" and signi(l.n) == signi(n) and l.age < STAYS:
			l.n += n
			l.age = 0.0
			l.hop = 1.0
			return
	_push(kind, n, "")


func _no_room(kind: StringName) -> void:
	_full_hop = 1.0
	for l in _lines:
		if l.kind == kind and l.words != "":
			l.age = 0.0
			return
	_push(kind, 0, "No room")


func _push(kind: StringName, n: int, words: String) -> void:
	_lines.append({"kind": kind, "n": n, "words": words, "age": 0.0, "in": 0.0, "y": float(_lines.size()) * HIGH, "hop": 0.0})
	if _lines.size() > LINES: # the oldest makes way
		_lines.pop_front()


func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.3
		_is_full = player.pockets.is_full()
	var was := _full
	_full = move_toward(_full, float(_is_full), delta * 4.0)
	_full_hop = move_toward(_full_hop, 0.0, delta * 3.5)
	if _lines.is_empty() and _full == 0.0 and was == 0.0:
		return
	var y := 0.0
	for l in _lines:
		l.age += delta
		l["in"] = move_toward(l["in"], 1.0, delta * 6.0)
		l.hop = move_toward(l.hop, 0.0, delta * 5.0)
		l.y = lerpf(l.y, y, 1.0 - exp(-14.0 * delta))
		y += HIGH
	_lines = _lines.filter(func(l: Dictionary) -> bool: return l.age < STAYS + 0.5)
	queue_redraw()


func _draw() -> void:
	var s := minf(1.0, minf(size.x / SPACE.x, size.y / SPACE.y))
	draw_set_transform(Vector2(size.x, 0.0), 0.0, Vector2(s, s))
	var top := 34.0
	if _full > 0.0:
		var big := 66.0 * (1.0 + 0.25 * sin(_full_hop * PI))
		draw_texture_rect(Letters.sheet(&"ui_bag"), Rect2(-44.0 - 33.0 - big * 0.5, top + 33.0 - big * 0.5, big, big), false, Color(1, 1, 1, _full))
		Letters.write(self, "Bag full", Vector2(-122.0, top + 14.0), 29, Color(Letters.WARN, _full), 10, Letters.RIGHT)
		top += 76.0 * _full
	for l in _lines:
		var out := clampf((STAYS + 0.5 - l.age) / 0.5, 0.0, 1.0)
		var come := 1.0 - pow(1.0 - float(l["in"]), 3.0)
		var x := -44.0 + (1.0 - come) * 260.0
		var y: float = top + l.y
		var see := out * come
		var hop := 1.0 + 0.20 * sin(float(l.hop) * PI)
		var pic := 46.0 * hop
		draw_texture_rect(Letters.picture(l.kind), Rect2(x - 23.0 - pic * 0.5, y + 23.0 - pic * 0.5, pic, pic), false, Color(1, 1, 1, see))
		x -= 60.0
		var title: String = Catalogue.GOODS.get(l.kind, "")
		if l.words != "":
			Letters.write(self, "No room for more %s" % title.to_lower(), Vector2(x, y + 5.0), 29, Color(Letters.WARN, see), 9, Letters.RIGHT)
			continue
		x -= Letters.write(self, "(%d)" % player.pockets.have(l.kind), Vector2(x, y + 8.0), 25, Color(Letters.PAPER, see * 0.8), 8, Letters.RIGHT) + 10.0
		x -= Letters.write(self, title, Vector2(x, y + 4.0), 31, Color(Letters.PAPER, see), 10, Letters.RIGHT) + 12.0
		Letters.write(self, "%+d" % l.n, Vector2(x, y + 4.0), 31, Color(Letters.GOLD if l.n > 0 else Letters.WARN, see), 10, Letters.RIGHT)
