class_name Meter
extends Control
## A bar with a picture beside it. It flashes when there is not much left.

@export var picture: Texture2D
@export var colour := Color.WHITE
@export var low := 25.0 ## below this it flashes

const INK := Color(0.04, 0.05, 0.07)
const LEAN := 7.0 ## how far the bar slants

var value := 100.0

var _shown := -1.0
var _flash := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(delta: float) -> void:
	var before := _shown
	_shown = value if _shown < 0.0 else lerpf(_shown, value, 1.0 - exp(-8.0 * delta))
	if absf(_shown - value) < 0.05:
		_shown = value
	_flash = _flash + delta if value < low else 0.0
	if _shown != before or _flash > 0.0:
		queue_redraw()


func _draw() -> void:
	var tall := size.y
	draw_texture_rect(picture, Rect2(0, 0, tall, tall), false)
	var from := Vector2(tall + 14.0, tall * 0.22)
	var long := size.x - from.x - LEAN
	var high := tall * 0.56
	_slab(from - Vector2(4, 4), long + 8.0, high + 8.0, INK)
	_slab(from, long, high, Color(0.10, 0.17, 0.19))
	var bright := 0.5 + 0.5 * sin(_flash * 9.0) if _flash > 0.0 else 0.0
	_slab(from, long * clampf(_shown / 100.0, 0.0, 1.0), high, colour.lerp(Color(1.0, 0.95, 0.80), bright * 0.7))


func _slab(at: Vector2, long: float, high: float, c: Color) -> void:
	if long < 1.0:
		return
	var s := LEAN * high / size.y
	draw_colored_polygon(PackedVector2Array([at + Vector2(s, 0), at + Vector2(long + s, 0), at + Vector2(long, high), at + Vector2(0, high)]), c)
