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
@onready var group: HBoxContainer = %Group

var _shown_group := [] # what the row of pictures was made from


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
	picture.texture = Catalogue.icon(builder.shown())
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
	_show_group()
	ring.power = builder.held_for / Builder.HOLD


func _on_refused(words: String, missing: Dictionary) -> void:
	_warn = words
	_warn_time = 2.2
	if not missing.is_empty():
		cost.flash()


func _button_words() -> String:
	var c := hud.player.controls
	var parts: Array[String] = ["[%s]  %s" % [c.button_name(&"use_tool"), "mend" if builder.mending else "build"]]
	if builder.can_turn():
		parts.append("[%s]  turn" % c.button_name(&"aim"))
	var last := c.button_name(&"last_tool")
	var next := c.button_name(&"next_tool")
	parts.append("[%s]  change" % (next if last == next else last + "  " + next))
	if not builder.undo.is_empty():
		parts.append("[%s]  hold to take apart the %s" % [c.button_name(&"interact"), (Catalogue.RECIPES[builder.undo.kind].name as String).to_lower()])
	parts.append("[%s]  leave" % c.button_name(&"crouch"))
	return "      ".join(parts)


## A dark strip behind the row, or nobody could read it over grass and sand.
func _draw_strip() -> void:
	var from := 1e6
	var to := -1e6
	for n: Control in group.get_children():
		from = minf(from, n.position.x)
		to = maxf(to, n.position.x + n.size.x)
	if to > from:
		group.draw_rect(Rect2(from - 16.0, -3.0, to - from + 32.0, group.size.y + 6.0), Color(0.06, 0.13, 0.17, 0.86))


## The name of the group and a small picture of every piece in it.
func _show_group() -> void:
	if not group.draw.is_connected(_draw_strip):
		group.draw.connect(_draw_strip)
	group.queue_redraw()
	var which := Builder.group_of(builder.kind)
	var all := builder.in_group(which)
	var key := hud.player.controls.button_name(&"torch")
	var now := [which, all, key]
	if now != _shown_group:
		_shown_group = now
		for n in group.get_children():
			n.free()
		var title := Label.new()
		title.text = "[%s]  %s  " % [key, Builder.GROUPS[which]]
		title.add_theme_font_size_override("font_size", 32)
		title.add_theme_color_override("font_color", Color(0.98, 0.72, 0.26))
		group.add_child(title)
		for kind in all:
			var one := TextureRect.new()
			one.name = String(kind)
			one.texture = Catalogue.icon(kind if kind != &"floor" or not builder.is_ashore() else &"foundation")
			one.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			one.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			one.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			one.custom_minimum_size = Vector2(52, 52)
			one.pivot_offset = Vector2(26, 26)
			one.mouse_filter = Control.MOUSE_FILTER_IGNORE
			group.add_child(one)
	for n in group.get_children():
		if n is TextureRect:
			var mine := n.name == String(builder.kind)
			(n as TextureRect).modulate.a = 1.0 if mine else 0.6
			(n as TextureRect).scale = Vector2.ONE * (1.15 if mine else 0.9)


func _fit() -> void:
	var room := (get_parent() as Control).size
	var s := minf(1.0, minf(room.x / SPACE.x, room.y / SPACE.y))
	scale = Vector2(s, s)
	var lift := -175.0 if room.x < Hud.NARROW else 0.0 # beside the other player it has to sit over the bars
	offset_top = lift
	offset_bottom = lift
