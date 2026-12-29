class_name BagMarks
extends Control
## A small gold marker over each bag you dropped, with how far off it is. When the bag is out of sight, its marker
## waits at the edge of the screen on that side.

const INK := Color(0.04, 0.05, 0.07)
const PAPER := Color(0.95, 0.93, 0.86)
const GOLD := Color(0.98, 0.72, 0.26)
const CLOSE := 4.0 ## metres. Any nearer and you can see the bag for yourself
const SIZE := 13.0
const MARGIN := Rect2(80, 170, 80, 190) ## how far in from the left, top, right and bottom they stay

@onready var player: Player = (get_parent() as Hud).player

var _shown := false


func _process(_delta: float) -> void:
	var drift := Drift.of(self)
	var any := drift != null and not drift.bags().is_empty()
	if any or _shown:
		queue_redraw()
	_shown = any


func _draw() -> void:
	var drift := Drift.of(self)
	if drift == null:
		return
	var camera := player.camera
	var font := get_theme_default_font()
	for bag in drift.bags():
		var over := bag.get_global_transform_interpolated().origin + Vector3.UP * 1.5
		var far := camera.global_position.distance_to(over)
		var seen := clampf(far - CLOSE, 0.0, 1.0)
		if seen <= 0.0:
			continue
		var spot := _spot(camera, over)
		var at: Vector2 = spot[0]
		_diamond(at, SIZE + 5.0, Color(INK, seen))
		_diamond(at, SIZE, Color(GOLD, seen))
		if spot[1]: # out of sight, so point the way
			var way := (at - size * 0.5).normalized()
			var tip := at + way * (SIZE + 21.0)
			var side := way.orthogonal() * 9.0
			var back := at + way * (SIZE + 8.0)
			draw_colored_polygon(PackedVector2Array([tip + way * 7.0, back + side * 1.7 - way * 4.0, back - side * 1.7 - way * 4.0]), Color(INK, seen))
			draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), Color(GOLD, seen))
		var words := "%d m" % roundi(far)
		var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		var below := at + Vector2(-wide * 0.5, SIZE + 34.0)
		draw_string_outline(font, below, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 9, Color(INK, seen))
		draw_string(font, below, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(PAPER, seen))


## Where a point in the world is on the screen, and whether it had to be pulled in from outside it.
func _spot(camera: Camera3D, point: Vector3) -> Array:
	var p := camera.global_transform.affine_inverse() * point
	var middle := size * 0.5
	var at: Vector2
	if p.z < -0.1:
		at = camera.unproject_position(point)
	else: # behind you
		at = middle + Vector2(p.x if absf(p.x) > 0.05 else 0.05, absf(p.z) * 0.25).normalized() * size.length()
	var low := Vector2(MARGIN.position.x, MARGIN.position.y)
	var high := size - Vector2(MARGIN.size.x, MARGIN.size.y)
	if at.x >= low.x and at.x <= high.x and at.y >= low.y and at.y <= high.y:
		return [at, false]
	# Slide it back towards the middle until it is inside.
	var out := at - middle
	var shrink := 1.0
	if out.x != 0.0:
		shrink = minf(shrink, ((high.x if out.x > 0.0 else low.x) - middle.x) / out.x)
	if out.y != 0.0:
		shrink = minf(shrink, ((high.y if out.y > 0.0 else low.y) - middle.y) / out.y)
	return [middle + out * shrink, true]


func _diamond(at: Vector2, half: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -half), at + Vector2(half, 0), at + Vector2(0, half), at + Vector2(-half, 0)]), c)
