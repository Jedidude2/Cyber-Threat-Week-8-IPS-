class_name Visor
extends Control
## The dark sides of a welding helmet, over the edges of your own picture while you have one on. See outfit.gd, "sides".

const WIDE := 0.24 ## how much of the picture it covers on each side, at the most

var _shows := 0.0

@onready var player: Player = (get_parent() as Hud).player


func _process(delta: float) -> void:
	var was := _shows
	_shows = lerpf(_shows, player.outfit.covers_sides(), 1.0 - exp(-7.0 * delta))
	if _shows < 0.002:
		_shows = 0.0
	if _shows != was:
		queue_redraw()


func _draw() -> void:
	if _shows <= 0.0:
		return
	for side: float in [0.0, 1.0]:
		var edge := size.x * side
		var inward := 1.0 - 2.0 * side
		for layer in 4: # a soft edge in four steps, as a brush would leave it
			var deep := size.x * WIDE * _shows * (1.0 - layer * 0.045)
			var line: PackedVector2Array = [Vector2(edge, 0)]
			for i in 17:
				var t := i / 16.0
				line.append(Vector2(edge + inward * deep * (1.0 - 0.42 * sin(t * PI)), size.y * t))
			line.append(Vector2(edge, size.y))
			draw_colored_polygon(line, Color(0.03, 0.035, 0.05, 0.42))
