class_name CraftLine
extends Control
## One line of the list of things to make: what it is, what it is for and what it costs.

const GOLD := Color(0.98, 0.72, 0.26)
const INK := Color(0.04, 0.05, 0.07)
const DARK := Color(0.08, 0.16, 0.19, 0.93)
const LIT := Color(0.15, 0.30, 0.33, 0.97)
const OUT := 18.0 ## how far the line you are on slides out

var kind := &""
var picked := false

var _out := 0.0

@onready var box: PanelContainer = $Box
@onready var cost: CostRow = %Cost
@onready var note: Label = %Note

var _look: StyleBoxFlat


func _ready() -> void:
	_look = box.get_theme_stylebox(&"panel").duplicate()
	box.add_theme_stylebox_override(&"panel", _look)


func show_recipe(what: StringName) -> void:
	kind = what
	var recipe := Catalogue.RECIPES[what]
	(%Picture as TextureRect).texture = load("res://assets/icons/%s.png" % what)
	(%Title as Label).text = recipe.name
	(%Says as Label).text = recipe.says
	cost.show_cost(recipe.cost)


## owned: it is a tool you already have, and one is enough. anyway: it can be picked without the goods for it.
func refresh(have: Dictionary, owned: bool, anyway := false) -> void:
	var can := not owned
	for good: StringName in Catalogue.RECIPES[kind].cost:
		can = can and have.get(good, 0) >= Catalogue.RECIPES[kind].cost[good]
	note.text = "You have one" if owned else ""
	cost.visible = not owned
	cost.refresh(have)
	var faint := Color.WHITE if can or anyway else Color(1, 1, 1, 0.62 if picked else 0.45)
	for c: CanvasItem in [%Picture, %Title, %Says]: # what it takes stays easy to read, because that is what you need to know
		c.modulate = faint


func _process(delta: float) -> void:
	_out = lerpf(_out, 1.0 if picked else 0.0, 1.0 - exp(-26.0 * delta))
	box.position.x = OUT * _out
	_look.bg_color = DARK.lerp(LIT, _out)
	_look.border_color = GOLD if picked else INK
