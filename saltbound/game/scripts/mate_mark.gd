class_name MateMark
extends Control
## Where your mate is, on your own screen: their name over them when they are far off or behind something, and an arrow at
## the edge when they are out of view. If they are down it is always there, with the seconds they have left.

const INK := Color(0.04, 0.05, 0.07)
const PAPER := Color(0.95, 0.93, 0.86)
const RED := Color(0.96, 0.36, 0.26)
const COLOURS: Array[Color] = [Color(0.45, 0.76, 0.98), Color(1.0, 0.60, 0.28)] ## the first player's mark, and the second's
const FAR := 12.0 ## metres. Nearer than this and in plain view, you can see for yourself
const CLOSE := 5.0 ## nearer than this there is no arrow either
const WORDS := 28
const MARGIN := 78.0 ## how far in from the edge it stays

var _hidden := false # something is in the way
var _until := 0.0
var _seen := 0.0

@onready var player: Player = (get_parent() as Hud).player


func _process(delta: float) -> void:
	var other := player.mate.other
	if other == null or not is_instance_valid(other):
		if visible:
			hide()
		return
	_until -= delta
	if _until <= 0.0:
		_until = 0.2
		var from := player.head.global_position
		var ray := PhysicsRayQueryParameters3D.create(from, other.head.global_position, 1 | 2, [player.get_rid(), other.get_rid()])
		_hidden = not player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	show()
	queue_redraw()


func _draw() -> void:
	var other := player.mate.other
	if other == null or not is_instance_valid(other):
		return
	var over := other.head.global_position + Vector3.UP * 0.55
	var far := player.head.global_position.distance_to(over)
	var down := other.mate.is_down()
	var p := player.camera.global_transform.affine_inverse() * over
	var middle := size * 0.5
	var at := player.camera.unproject_position(over) if p.z < -0.1 else middle + Vector2(p.x if absf(p.x) > 0.05 else 0.05, absf(p.z) * 0.25).normalized() * size.length()
	var inside := Rect2(Vector2.ZERO, size).grow(-MARGIN)
	var off := not inside.has_point(at)
	if not down and ((off and far < CLOSE) or (not off and far < FAR and not _hidden)):
		return
	var colour := RED if down else COLOURS[other.number % COLOURS.size()]
	var font := get_theme_default_font()
	var words := "Player %d" % (other.number + 1)
	if down:
		words += "  down  %d" % ceili(other.mate.down_for)
	elif far >= FAR:
		words += "  %d m" % roundi(far)
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, WORDS).x
	var where := at + Vector2(-wide * 0.5, -10.0)
	if off:
		var way := at - middle
		var shrink := minf(inside.size.x * 0.5 / maxf(absf(way.x), 0.001), inside.size.y * 0.5 / maxf(absf(way.y), 0.001))
		at = middle + way * minf(shrink, 1.0)
		way = way.normalized()
		_arrow(at + way * 34.0, way, 18.0, INK)
		_arrow(at + way * 33.0, way, 12.0, colour)
		where = at - way * (Vector2(wide * 0.5 + 12.0, 26.0) - Vector2(6.0, 6.0)) + Vector2(-wide * 0.5, 10.0) # on the inner side of the arrow
	else:
		_arrow(at + Vector2(0, 8), Vector2.DOWN, 13.0, INK)
		_arrow(at + Vector2(0, 7), Vector2.DOWN, 8.0, colour)
	where.x = clampf(where.x, 14.0, size.x - wide - 14.0)
	draw_string_outline(font, where, words, HORIZONTAL_ALIGNMENT_LEFT, -1, WORDS, 9, INK)
	draw_string(font, where, words, HORIZONTAL_ALIGNMENT_LEFT, -1, WORDS, colour.lerp(PAPER, 0.25))


func _arrow(tip: Vector2, way: Vector2, half: float, colour: Color) -> void:
	var side := way.orthogonal() * half
	draw_colored_polygon(PackedVector2Array([tip, tip - way * half * 1.5 + side, tip - way * half * 1.5 - side]), colour)
