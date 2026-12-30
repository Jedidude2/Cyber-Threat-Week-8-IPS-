class_name WetView
extends Control
## Drops of rain and spray that land on somebody's picture now and then and run down it. Only in the rain with no roof over their
## head, and more of them when they look up into it or when a wave hits the raft. It draws nothing at all while it is dry.

const MOST := 9
const INK := Color(0.03, 0.05, 0.07)
const EVERY := 0.05 ## seconds between two drawings

var _drops: Array[Dictionary] = [] # {"at", "r", "age", "lasts", "falls", "from"}
var _until := 1.0
var _until_draw := 0.0
var _covered := false

@onready var hud: Hud = get_parent()
@onready var player: Player = hud.player


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	var storm := StormDeck.of(self)
	if storm:
		storm.hit.connect(func(ship: Ship, way: Vector3, hard: float) -> void:
			if player.ship == ship and hard > 0.45 and player.camera.global_basis.z.dot(way) > -0.3: # it comes at them, not from behind
				for i in 1 + roundi(hard * 3.0):
					_land(1.35))


func _process(delta: float) -> void:
	var eye := player.camera.global_position
	var rain := Weather.rain_at(eye.x, eye.z)
	if rain < 0.05 and _drops.is_empty():
		if visible:
			hide()
		return
	_until -= delta
	if _until <= 0.0:
		var up := -player.camera.global_basis.z.y
		_until = randf_range(0.5, 1.4) / maxf((0.35 + 0.65 * Weather.storm) * (1.0 + 2.2 * maxf(up, 0.0)), 0.1)
		var rains := get_tree().current_scene.get_node_or_null(^"Rain") as Rain
		_covered = rains != null and rains.is_covered(eye)
		if rain > 0.3 and not _covered and not player.eyes_under and up > -0.55: # not while they look down at their feet
			_land(1.0)
	for d: Dictionary in _drops.duplicate():
		d.age += delta
		if d.age > d.lasts or player.eyes_under:
			_drops.erase(d)
		elif d.age > d.waits:
			d.at.y += d.falls * delta * smoothstep(0.0, 0.35, d.age - d.waits)
	visible = not _drops.is_empty()
	_until_draw -= delta
	if _until_draw <= 0.0:
		_until_draw = EVERY
		queue_redraw()


func _land(big: float) -> void:
	if _drops.size() >= MOST:
		return
	var at := Vector2(randf_range(0.04, 0.96), randf_range(0.03, 0.72))
	if absf(at.x - 0.5) < 0.13 and absf(at.y - 0.5) < 0.16: # never on what they are looking at
		at.x += 0.22 * (1.0 if randf() < 0.5 else -1.0)
	var r := randf_range(0.006, 0.013) * big
	_drops.append({"at": at, "r": r, "age": 0.0, "waits": randf_range(0.3, 1.1), "lasts": randf_range(1.6, 3.0), "falls": r * randf_range(7.0, 16.0), "from": at.y})


func _draw() -> void:
	var high := size.y
	var light := clampf(Weather.daylight * 0.75 + 0.18, 0.0, 1.0)
	for d: Dictionary in _drops:
		var at := Vector2(d.at.x * size.x, d.at.y * high)
		var there := minf(1.0, (d.lasts - d.age) * 2.5)
		var r: float = d.r * high * lerpf(1.55, 1.0, smoothstep(0.0, 0.09, d.age))
		var tail: float = (d.at.y - d.from) * high
		if tail > r:
			var end := Vector2(d.at.x * size.x, maxf(d.from, d.at.y - 0.16) * high)
			draw_line(end, at, Color(light, light, light, 0.13 * there), r * 0.7)
		var shape := PackedVector2Array()
		for i in 14:
			var a := TAU * i / 14.0
			shape.append(at + Vector2(cos(a) * r * 0.86, sin(a) * r * (1.12 if sin(a) > 0.0 else 1.3)))
		draw_colored_polygon(shape, Color(light * 0.82, light * 0.93, light * 0.95, 0.16 * there))
		draw_arc(at, r * 0.98, PI * 1.05, PI * 1.95, 9, Color(INK, 0.45 * there), maxf(r * 0.16, 1.0), true) # the world stands on its head in a drop: dark at the top
		draw_arc(at + Vector2(0.0, r * 0.12), r * 0.72, PI * 0.15, PI * 0.85, 9, Color(light, light, light * 0.97, 0.62 * there), maxf(r * 0.24, 1.0), true)
		draw_circle(at + Vector2(-r * 0.34, -r * 0.42), maxf(r * 0.16, 0.8), Color(1.0, 1.0, 1.0, 0.75 * there * light), true, -1.0, true)
