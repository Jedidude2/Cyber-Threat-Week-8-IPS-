class_name Rain
extends Node3D
## Keeps the rain off everything under a roof, and plays what the weather and the night sound like.
##
## The drops themselves are drawn by shaders/rain.gdshader. It needs to know how high the topmost solid thing is, so
## while it rains this feels for it with a few rays in every step and keeps the answers in a small picture.

const CELLS := 64
const CELL := 0.75 ## metres
const TALL := 25.5 ## the height that white stands for in the picture
const ROUND := 9 ## how many cells it looks at to each side of a player
const EACH_STEP := 14 ## rays
const LAYERS := 1 | 2 ## the world and ships

@export var streaks: MeshInstance3D
@export var curtain: MeshInstance3D
@export var spray: MeshInstance3D ## blown off the crests in a storm
@export var motes: MeshInstance3D
@export var island: Node3D

var _heights := PackedByteArray()
var _picture: Image
var _map: ImageTexture
var _next := 0
var _loops: Dictionary[StringName, AudioStreamPlayer] = {}
var _covered := 0.0
var _aboard := 0.0 # on planks, where the rain drums
var _crickets: AudioStreamPlayer3D


func _ready() -> void:
	_heights.resize(CELLS * CELLS)
	_picture = Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_R8, _heights)
	_map = ImageTexture.create_from_image(_picture)
	(streaks.material_override as ShaderMaterial).set_shader_parameter(&"roofs", _map)
	(load("res://materials/deck_water.tres") as ShaderMaterial).set_shader_parameter(&"roofs", _map)
	for kind: StringName in [&"rain", &"rain_sea", &"rain_deck", &"wind_strong", &"storm_wind", &"storm_sea"]:
		var s := WorldSounds.sound(kind)
		if s:
			if s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = true
			var p := AudioStreamPlayer.new()
			p.stream = s
			p.volume_linear = 0.0
			add_child(p)
			_loops[kind] = p
	if island and WorldSounds.sound("cricket_night"):
		_crickets = WorldSounds.loop(&"cricket_night", island, -80.0, 9.0, 70.0)
		_crickets.position.y = 2.0


func _process(delta: float) -> void:
	var wet := 0.0
	var dry := 1.0
	var planks := 0.0
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		var eye := who.camera.global_position
		wet = maxf(wet, Weather.rain_at(eye.x, eye.z))
		dry = minf(dry, 1.0 if who.eyes_under else 0.0)
		planks = maxf(planks, 1.0 if who.ship else 0.0)
		_covered = move_toward(_covered, 1.0 if is_covered(eye) else 0.0, delta * 2.0)
	streaks.visible = Weather.squall_near > 0.0
	curtain.visible = Weather.squall_near > 0.0
	motes.visible = Weather.daylight < 0.5
	spray.visible = Weather.storm > 0.05
	if _crickets:
		_crickets.volume_db = -16.0 + linear_to_db(maxf((1.0 - Weather.daylight) * (1.0 - Weather.rain) * (1.0 - dry), 0.0001))
	_aboard = move_toward(_aboard, planks, delta * 1.5)
	var storm := Weather.storm
	_play(&"rain", wet * (1.0 - dry) * (1.0 - 0.45 * _covered) * (1.0 - 0.4 * _aboard), -14.0)
	_play(&"rain_deck", wet * (1.0 - dry) * _aboard, -15.0)
	_play(&"rain_sea", wet * (1.0 - dry) * (1.0 - 0.75 * _covered), -15.0)
	_play(&"wind_strong", Weather.gale * (1.0 - dry) * (1.0 - 0.6 * _covered) * (1.0 - 0.7 * storm), -15.0)
	_play(&"storm_wind", storm * (1.0 - dry) * (1.0 - 0.5 * _covered), -9.0)
	_play(&"storm_sea", storm * (1.0 - 0.8 * dry) * (1.0 - 0.4 * _covered), -10.0)


func _play(kind: StringName, amount: float, full: float) -> void:
	var p: AudioStreamPlayer = _loops.get(kind)
	if p == null:
		return
	if amount < 0.01:
		if p.playing:
			p.stop()
		return
	if not p.playing:
		p.play(randf() * p.stream.get_length())
	p.volume_db = full + linear_to_db(amount)


## Is there a roof over this point?
func is_covered(at: Vector3) -> bool:
	return _heights[_index(floori(at.x / CELL), floori(at.z / CELL))] / 255.0 * TALL > at.y + 0.25


func _physics_process(_delta: float) -> void:
	if Weather.squall_near <= 0.0:
		return
	var people := get_tree().get_nodes_in_group(&"players")
	if people.is_empty():
		return
	var side := ROUND * 2 + 1
	var space := get_world_3d().direct_space_state
	for i in EACH_STEP:
		_next += 1
		var who := people[_next % people.size()] as Player
		var spot := (_next / people.size() * 7) % (side * side) # hops about, so that every part gets a turn soon
		var x := floori(who.global_position.x / CELL) + spot % side - ROUND
		var z := floori(who.global_position.z / CELL) + spot / side - ROUND
		var from := Vector3((x + 0.5) * CELL, TALL, (z + 0.5) * CELL)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, Vector3(from.x, -0.2, from.z), LAYERS))
		_heights[_index(x, z)] = 0 if hit.is_empty() else clampi(roundi((hit.position as Vector3).y / TALL * 255.0), 0, 255)
	if _next / EACH_STEP % 5 == 0:
		_picture.set_data(CELLS, CELLS, false, Image.FORMAT_R8, _heights)
		_map.update(_picture)


func _index(x: int, z: int) -> int:
	return posmod(z, CELLS) * CELLS + posmod(x, CELLS)
