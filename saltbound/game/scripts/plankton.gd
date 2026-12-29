class_name Plankton
extends Node3D
## At night the plankton lights up wherever the water is stirred. This remembers where that was for a few seconds, as a
## small picture of the sea that shaders/ocean.gdshader and shaders/motes.gdshader look at.
##
## To light the water up from anywhere:  Plankton.stir(where, size, strength)
## Anything in the group "wakes" that moves through the water leaves a trail by itself. Swimmers, ships and creatures do anyway.

const CELLS := 256 ## pixels along one side of the picture
const CELL := 0.5 ## metres that each one covers. The picture repeats after 128 m, and nobody sees that far
const EVERY := 0.05 ## seconds between one look and the next
const FADES := 0.52 ## how much of the light is left after a second
const MOST := 1500 ## pixels lit at once

static var _one: Plankton

var _light := PackedByteArray()
var _level := PackedFloat32Array()
var _lit := PackedInt32Array()
var _picture: Image
var _map: ImageTexture
var _until := 0.0
var _before: Dictionary[int, Vector3] = {} # where each thing was when last looked at
var _stroke := 0.0
var _dark := false


static func stir(where: Vector3, size := 0.7, strength := 0.8) -> void:
	if _one and _one._dark:
		_one._stir(where, size, strength)


func _enter_tree() -> void:
	_one = self


func _exit_tree() -> void:
	if _one == self:
		_one = null


func _ready() -> void:
	_light.resize(CELLS * CELLS)
	_level.resize(CELLS * CELLS)
	_picture = Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_R8, _light)
	_map = ImageTexture.create_from_image(_picture)
	for file: String in ["sea", "motes"]:
		(load("res://materials/%s.tres" % file) as ShaderMaterial).set_shader_parameter(&"stirred", _map)


func _physics_process(delta: float) -> void:
	_dark = Weather.daylight < 0.45
	if not _dark and _lit.is_empty():
		return
	_until -= delta
	if _until > 0.0:
		return
	var gone := EVERY - _until
	_until = EVERY
	if _dark:
		_look(gone)
	_fade(gone)
	_picture.set_data(CELLS, CELLS, false, Image.FORMAT_R8, _light)
	_map.update(_picture)


## Finds everything that is moving through the water.
func _look(gone: float) -> void:
	_stroke += gone
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if who.mode != Player.Mode.SWIM and who.depth < 0.15:
			_before.erase(who.get_instance_id())
			continue
		var at := who.global_position + Vector3.UP * (0.9 if who.mode == Player.Mode.SWIM else 0.0)
		var pace := _pace(who, at, gone)
		var deep := exp(minf(at.y + 0.6, 0.0) * 0.45)
		_stir(at, 0.75, (0.34 + 0.20 * pace) * deep)
		if who.mode == Player.Mode.SWIM and pace > 0.5: # one arm and then the other
			var side := signf(sin(_stroke * 5.2))
			var turn := Basis(Vector3.UP, who.camera.global_rotation.y)
			_stir(at + turn * Vector3(side * 0.65, 0.0, -0.55), 0.45, 0.95 * deep)
	for n in get_tree().get_nodes_in_group(&"creatures") + get_tree().get_nodes_in_group(&"wakes"):
		var c := n as Node3D
		if c == null or not c.is_visible_in_tree() or c.global_position.y > 0.6 or c.global_position.y < -4.5:
			continue
		var pace := _pace(c, c.global_position, gone)
		if pace > 0.35:
			_stir(c.global_position, 0.9, minf(0.25 + 0.16 * pace, 0.95) * exp(minf(c.global_position.y + 0.3, 0.0) * 0.5))
	for ship: Ship in get_tree().get_nodes_in_group(&"ships"):
		_wake(ship, gone)


## A ship drags light along its sides, more the faster it goes.
func _wake(ship: Ship, gone: float) -> void:
	var pace := _pace(ship, ship.global_position, gone)
	if pace < 0.45 or ship.deck.floors.is_empty():
		return
	var cells := ship.deck.floors.keys()
	for i in 4:
		var cell: Vector2i = cells.pick_random()
		for side in ship.deck.open_sides(cell):
			var out := Deck.centre_of(cell) + Vector3(side.x, 0.0, side.y) * 0.85
			_stir(ship.to_global(out), 0.8, minf(0.20 + 0.22 * pace, 0.95))


func _pace(what: Node3D, at: Vector3, gone: float) -> float:
	var id := what.get_instance_id()
	var pace := 0.0
	if _before.has(id):
		pace = minf(_before[id].distance_to(at) / maxf(gone, 0.001), 12.0)
	elif _before.size() > 200: # things that are no longer there
		_before.clear()
	_before[id] = at
	return pace


func _stir(where: Vector3, size: float, strength: float) -> void:
	if _lit.size() > MOST:
		return
	var x := where.x / CELL
	var z := where.z / CELL
	var r := maxf(size / CELL, 0.8)
	for iz in range(floori(z - r), ceili(z + r) + 1):
		for ix in range(floori(x - r), ceili(x + r) + 1):
			var near := 1.0 - Vector2(ix + 0.5 - x, iz + 0.5 - z).length() / (r + 0.5)
			if near <= 0.0:
				continue
			var i := posmod(iz, CELLS) * CELLS + posmod(ix, CELLS)
			var was := _level[i]
			var now := minf(maxf(was, strength * minf(near * 1.7, 1.0)), 1.0)
			if now > was:
				if was <= 0.0:
					_lit.append(i)
				_level[i] = now
				_light[i] = roundi(now * 255.0)


func _fade(gone: float) -> void:
	var left := pow(FADES, gone)
	var still_lit := PackedInt32Array()
	for i in _lit:
		var now := _level[i] * left - 0.004
		if now > 0.02:
			_level[i] = now
			_light[i] = roundi(now * 255.0)
			still_lit.append(i)
		else:
			_level[i] = 0.0
			_light[i] = 0
	_lit = still_lit
