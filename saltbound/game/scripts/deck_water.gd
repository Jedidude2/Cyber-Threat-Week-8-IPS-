class_name DeckWater
extends MeshInstance3D
## Rain and sea on the boards of a raft: rings and little splashes, and a thin sheet of water that runs to the low side with every
## roll. One flat square for each floor piece, painted by shaders/deck_water.gdshader. It costs nothing while the boards are dry.

const OVER := 0.007 ## metres above the boards
const DRAINS := 0.16 ## how much of it runs off in a second

@export var ship: Ship

var _ran := Vector2.ZERO
var _speed := Vector2.ZERO
var _deep := 0.0
var _white := 0.0
var _paint: ShaderMaterial


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint = material_override as ShaderMaterial
	_build()
	ship.deck.changed.connect(_build)
	visible = false
	var storm := StormDeck.of(self)
	if storm:
		storm.hit.connect(_on_hit)


## A wave has hit the raft, and some of it comes over the side.
func _on_hit(which: Ship, _way: Vector3, hard: float) -> void:
	if which == ship:
		_deep = minf(_deep + hard * 0.8, 1.0)
		_white = maxf(_white, hard)


func _process(delta: float) -> void:
	var here := ship.global_position
	var rain := Weather.rain_at(here.x, here.z)
	_deep = maxf(_deep - DRAINS * delta, smoothstep(0.25, 0.9, Weather.wet) * lerpf(0.10, 0.42, rain))
	_white = move_toward(_white, 0.0, delta * 0.35)
	visible = Weather.wet > 0.12 or rain > 0.02 or _deep > 0.05
	if not visible:
		return
	var down := ship.global_basis.inverse() * Vector3.DOWN
	_speed = _speed.lerp(Vector2(down.x, down.z) * -7.0, 1.0 - exp(-2.4 * delta))
	_ran += _speed * delta
	_ran = Vector2(fposmod(_ran.x, 2000.0), fposmod(_ran.y, 2000.0))
	_paint.set_shader_parameter(&"run", Vector4(_ran.x, _ran.y, _deep, _white))
	_paint.set_shader_parameter(&"pour", rain)


func _build() -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var index := PackedInt32Array()
	for cell: Vector2i in ship.deck.floors:
		if ship.deck.floors[cell].kind != &"floor":
			continue
		var open := 1.0
		for up: Vector3i in ship.deck.upper:
			if up.x == cell.x and up.y == cell.y:
				open = 0.0
		var first := verts.size()
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			var p := (Vector2(cell) + corner) * Deck.CELL
			verts.append(Vector3(p.x, OVER, p.y))
			normals.append(Vector3.UP)
			colours.append(Color(open, 0.0, 0.0))
		index.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])
	if verts.is_empty():
		mesh = null
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = m
