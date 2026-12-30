class_name SketchFrame
extends Control
## The frame that lies over the view while you hold up the drawing block, with a small ring round each of the three things that
## have to be in it. See sketch_block.gd.

const INK := Color(0.04, 0.05, 0.07)
const PAPER := Color(0.95, 0.93, 0.86)
const GOLD := Color(0.98, 0.72, 0.26)

var _shown := 0.0

@onready var hud: Hud = get_parent()
@onready var player: Player = hud.player


func _ready() -> void:
	_add_page.call_deferred()


func _add_page() -> void:
	var book := LogBook.of(player)
	if book:
		var page := SketchPage.new()
		page.player = player
		book.add_page("Drawings", page)


func _process(delta: float) -> void:
	var block := player.carrying as SketchBlock
	_shown = move_toward(_shown, 1.0 if block and block.up > 0.9 else 0.0, delta * 6.0)
	visible = _shown > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	var block := player.carrying as SketchBlock
	if block == null:
		return
	var half := Vector2(hud.size.y * SketchBlock.HIGH * 0.5 * 4.0 / 3.0, hud.size.y * SketchBlock.HIGH * 0.5)
	var ok := block.trouble == "" and not block.marks.is_empty()
	var fade := Color(1, 1, 1, _shown)
	for sx: float in [-1.0, 1.0]: # the four corners, like the ones on a sheet of paper
		for sy: float in [-1.0, 1.0]:
			var c := Vector2(half.x * sx, half.y * sy)
			var line := PackedVector2Array([c - Vector2(54.0 * sx, 0), c, c - Vector2(0, 54.0 * sy)])
			draw_polyline(line, Color(INK, 0.85) * fade, 9.0, true)
			draw_polyline(line, (GOLD if ok else PAPER) * fade, 4.0, true)
	for i in block.marks.size():
		var p := block.spots[i]
		if absf(p.x) > 1.0 or absf(p.y) > 1.0:
			continue
		var at := Vector2(p.x * half.x, -p.y * half.y)
		draw_arc(at, 15.0, 0.0, TAU, 28, Color(INK, 0.85) * fade, 7.0, true)
		draw_arc(at, 15.0, 0.0, TAU, 28, (GOLD if block.seen[i] else Color(PAPER, 0.6)) * fade, 3.0, true)
	if block.drawn > 0.0 and block.drawn < 1.0:
		var y := half.y + 16.0
		draw_line(Vector2(-half.x, y), Vector2(half.x, y), Color(INK, 0.8) * fade, 9.0)
		draw_line(Vector2(-half.x + 2.0, y), Vector2(-half.x + 2.0 + (half.x * 2.0 - 4.0) * block.drawn, y), GOLD * fade, 5.0)
