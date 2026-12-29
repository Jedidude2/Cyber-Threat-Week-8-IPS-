class_name CostRow
extends HBoxContainer
## What something costs: a little picture of each material, with how many you have and how many it takes.

const ENOUGH := Color(0.95, 0.93, 0.86)
const SHORT := Color(1.0, 0.47, 0.30)

@export var picture_size := 40.0
@export var letters := 30

var _cost := {}
var _numbers: Dictionary[StringName, Label] = {}
var _flash := 0.0


func show_cost(cost: Dictionary) -> void:
	if cost == _cost:
		return
	_cost = cost
	_numbers.clear()
	for n in get_children():
		n.free()
	for good in Catalogue.GOODS:
		if cost.get(good, 0) > 0:
			var one := HBoxContainer.new()
			one.add_theme_constant_override("separation", 5)
			var picture := TextureRect.new()
			picture.texture = load("res://assets/icons/%s.png" % good)
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			picture.custom_minimum_size = Vector2(picture_size, picture_size)
			picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			one.add_child(picture)
			var number := Label.new()
			number.add_theme_font_size_override("font_size", letters)
			one.add_child(number)
			add_child(one)
			_numbers[good] = number


## have: how many of each material can be used right now.
func refresh(have: Dictionary) -> void:
	for good in _numbers:
		var short: bool = have.get(good, 0) < _cost[good]
		_numbers[good].text = "%d/%d" % [have.get(good, 0), _cost[good]]
		var lit := short and _flash > 0.0 and fmod(_flash, 0.22) > 0.11
		_numbers[good].add_theme_color_override("font_color", Color.WHITE if lit else (SHORT if short else ENOUGH))


## Makes the numbers you are short of blink.
func flash() -> void:
	_flash = 0.66


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
