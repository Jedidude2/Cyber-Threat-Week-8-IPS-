class_name FindCard
extends Control
## A short card on the finder's own screen: what it is, and how many of the eight that makes.

const SHOWS := 3.0 ## seconds, as long as the thing is up in front of your eyes
const LATE := 0.75 ## it waits until the thing is up in front of your eyes

@export var hud: Hud

var _clock := 100.0

@onready var _box := $Box as Control
@onready var _name := $Box/Lines/Name as Label
@onready var _line := $Box/Lines/Line as Label
@onready var _dots := $Box/Lines/Dots as HBoxContainer


func _ready() -> void:
	hide()


func show_treasure(id: StringName) -> void:
	var crew := Crew.of(self)
	var have := crew.treasure.size() if crew else 1
	_name.text = Treasures.ALL[id].name
	_line.text = "That is all eight of them" if have >= Treasures.ALL.size() else ("The first of eight treasures" if have == 1 else "%d of the 8 treasures found" % have)
	var i := 0
	for dot: CanvasItem in _dots.get_children():
		dot.modulate = Color(0.98, 0.72, 0.26) if i < have else Color(1, 1, 1, 0.22)
		i += 1
	_dots.show()
	_begin()


## Anything else worth a card.
func show_words(title: String, words: String) -> void:
	_name.text = title
	_line.text = words
	_dots.hide()
	_begin()


func _begin() -> void:
	_clock = -LATE
	show()
	_place()


func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	if _clock > SHOWS:
		hide()
	_place()


func _place() -> void:
	var on := smoothstep(0.0, 0.28, _clock) * (1.0 - smoothstep(SHOWS - 0.5, SHOWS, _clock))
	modulate.a = on
	# it has to fit on half a screen, whichever way that is cut
	var fits := minf(minf(size.x / 660.0, size.y / 560.0), 1.0)
	_box.scale = Vector2.ONE * fits * lerpf(0.86, 1.0, on)
	_box.pivot_offset = _box.size * Vector2(0.5, 1.0)
	_box.position = Vector2((size.x - _box.size.x) * 0.5, size.y * (0.80 if size.x < Hud.NARROW else 0.905) - _box.size.y + (1.0 - on) * 26.0)
