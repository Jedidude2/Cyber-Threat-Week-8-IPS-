class_name CatchCard
extends Control
## The moment you land a fish: a card with its picture, its name and what it weighs, and whether it is your first or your heaviest.

const LASTS := 4.6 ## seconds
const PAPER := Color(0.95, 0.93, 0.86)
const INK := Color(0.04, 0.05, 0.07)
const GOLD := Color(0.98, 0.72, 0.26)

var _left := 0.0
var _in := 0.0
var _gold := false

@onready var hud: Hud = get_parent()
@onready var player: Player = hud.player
@onready var card: Control = $Card
@onready var picture: TextureRect = $Card/Picture
@onready var title: Label = $Card/Title
@onready var weight: Label = $Card/Weight
@onready var news: Label = $Card/News


func _ready() -> void:
	card.hide()
	_listen.call_deferred()
	resized.connect(_fit)
	_fit()


func _listen() -> void:
	var crew := Crew.of(self)
	if crew:
		crew.new_catch.connect(show_catch)


func show_catch(kind: StringName, kilos: float, who: Player, what: StringName) -> void:
	if who != player:
		return
	_left = LASTS
	_gold = what != &""
	picture.texture = LogBook.picture_of(kind)
	title.text = Species.ALL[kind].name
	weight.text = Species.in_words(kilos)
	news.text = {&"first": "First one", &"best": "Heaviest yet"}.get(what, "")
	player.sounds.play("new_catch", -9.0 if _gold else -14.0, 0.0, 1.0 if _gold else 1.12)
	card.queue_redraw()


func _process(delta: float) -> void:
	_left -= delta
	_in = lerpf(_in, 1.0 if _left > 0.0 else 0.0, 1.0 - exp(-(11.0 if _left > 0.0 else 7.0) * delta))
	card.visible = _in > 0.01 and not player.controls.in_list
	card.modulate.a = clampf(_in * 1.4, 0.0, 1.0)
	card.position.y = lerpf(-60.0, 0.0, _in) * card.scale.y
	card.rotation = lerpf(-0.10, -0.022, _in)


func _fit() -> void:
	var s := clampf(minf(size.x / 960.0, size.y / 620.0), 0.5, 1.0)
	card.scale = Vector2(s, s)


## Drawn by the Card itself, see build/fishing.gd.
func draw_card(on: Control) -> void:
	var r := Rect2(-250, 214, 500, 190)
	on.draw_colored_polygon(_slab(r.grow(7.0), 12.0), INK)
	on.draw_colored_polygon(_slab(r, 10.0), PAPER)
	on.draw_rect(Rect2(r.position + Vector2(18, 16), Vector2(216, 158)), Color(0.74, 0.84, 0.80))
	on.draw_rect(Rect2(r.position + Vector2(18, 16), Vector2(216, 158)), INK, false, 4.0)
	if _gold:
		on.draw_polyline(_ring(_slab(r.grow(-6.0), 10.0)), GOLD, 5.0, true)


static func _slab(r: Rect2, lean: float) -> PackedVector2Array:
	return PackedVector2Array([r.position + Vector2(lean, 0), Vector2(r.end.x + lean, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


static func _ring(p: PackedVector2Array) -> PackedVector2Array:
	p.append(p[0])
	return p
