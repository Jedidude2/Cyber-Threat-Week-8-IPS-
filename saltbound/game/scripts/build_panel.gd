class_name BuildPanel
extends Control
## The panel at the bottom of the screen while you build: what it is, what it costs, and which button does what.

const PLAIN := Color(0.95, 0.93, 0.86)
const WARN := Color(1.0, 0.62, 0.42)
const SPACE := Vector2(1290, 700) ## the screen it was laid out for. On a smaller one it shrinks

var _warn := ""
var _warn_time := 0.0

@onready var hud: Hud = get_parent().get_parent()
@onready var builder: Builder = hud.player.builder
@onready var picture: TextureRect = %Picture
@onready var title: Label = %Title
@onready var says: Label = %Says
@onready var cost: CostRow = %Cost
@onready var buttons: Label = %Buttons
@onready var ring: Sight = %Ring


func _ready() -> void:
	builder.refused.connect(_on_refused)
	(get_parent() as Control).resized.connect(_fit)
	_fit()
	hide()


func _process(delta: float) -> void:
	visible = builder.active
	ring.visible = visible and builder.held_for > 0.0
	hud.tools.visible = not visible
	if not visible:
		_warn_time = 0.0
		return
	hud.hints.hide() # the panel has its own
	var pockets := hud.player.pockets
	var recipe := Catalogue.RECIPES[builder.shown()]
	picture.texture = load("res://assets/icons/%s.png" % builder.shown())
	title.text = "Mend the %s" % (recipe.name as String).to_lower() if builder.mending else recipe.name as String
	cost.show_cost(builder.price())
	var have := {}
	for good: StringName in builder.price():
		have[good] = pockets.have(good)
	cost.refresh(have)
	_warn_time = maxf(_warn_time - delta, 0.0)
	var trouble := builder.trouble()
	var usual: String = "Makes it as good as new" if builder.mending else recipe.says
	says.text = _warn if _warn_time > 0.0 else (trouble if trouble != "" else usual)
	says.add_theme_color_override("font_color", WARN if _warn_time > 0.0 or builder.in_the_way else PLAIN)
	buttons.text = _button_words()
	ring.power = builder.held_for / Builder.HOLD


func _on_refused(words: String, missing: Dictionary) -> void:
	_warn = words
	_warn_time = 2.2
	if not missing.is_empty():
		cost.flash()


func _button_words() -> String:
	var c := hud.player.controls
	var parts: Array[String] = ["[%s]  %s" % [c.button_name(&"use_tool"), "mend" if builder.mending else "build"]]
	if builder.goes() == &"on":
		parts.append("[%s]  turn" % c.button_name(&"aim"))
	var last := c.button_name(&"last_tool")
	var next := c.button_name(&"next_tool")
	parts.append("[%s]  change" % (next if last == next else last + "  " + next))
	if not builder.undo.is_empty():
		parts.append("[%s]  hold to take apart the %s" % [c.button_name(&"interact"), (Catalogue.RECIPES[builder.undo.kind].name as String).to_lower()])
	parts.append("[%s]  leave" % c.button_name(&"crouch"))
	return "      ".join(parts)


func _fit() -> void:
	var room := (get_parent() as Control).size
	var s := minf(1.0, minf(room.x / SPACE.x, room.y / SPACE.y))
	scale = Vector2(s, s)
