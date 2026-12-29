class_name Ambience
extends Node
## The sound of the place: sea, wind, surf on the nearest beach, the raft creaking, and the world under the water.

const FOLDER := "res://assets/audio/"
const CREAKS := 5
const ISLAND_SIZE := Vector2(25.0, 20.0) ## roughly how far the beach is from the middle of the island

@export var player: Player
@export var ship: Ship
@export var island: Node3D

var _sea: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _under: AudioStreamPlayer
var _shore: AudioStreamPlayer3D
var _creak: AudioStreamPlayer3D
var _creaks: Array[AudioStream] = []
var _wet := 0.0
var _until_creak := 4.0
var _lean := Vector3.UP


func _ready() -> void:
	_sea = _loop("sea")
	_wind = _loop("wind")
	_under = _loop("under")
	_shore = AudioStreamPlayer3D.new()
	_shore.stream = _looped("shore")
	_shore.unit_size = 14.0
	_shore.max_distance = 110.0
	add_child(_shore)
	_shore.play()
	_creak = AudioStreamPlayer3D.new()
	_creak.unit_size = 3.0
	_creak.max_distance = 30.0
	add_child(_creak)
	for i in CREAKS:
		_creaks.append(load("%screak_%d.ogg" % [FOLDER, i + 1]))
	_process(0.0)


func _looped(title: String) -> AudioStream:
	var s: AudioStreamOggVorbis = load(FOLDER + title + ".ogg")
	s.loop = true
	return s


func _loop(title: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = _looped(title)
	p.volume_linear = 0.0
	add_child(p)
	p.play(randf() * 10.0)
	return p


func _process(delta: float) -> void:
	_wet = move_toward(_wet, 1.0 if player.eyes_under else 0.0, delta * 6.0)
	var dry := 1.0 - _wet
	var ear := player.camera.global_position
	var high := clampf(ear.y / 6.0, 0.0, 1.0)
	_sea.volume_linear = dry * clampf(0.38 + 0.60 * Sea.calm_at(ear.x, ear.z), 0.0, 1.2) * (1.0 - 0.45 * high)
	_wind.volume_linear = dry * (0.20 + 0.22 * high) * lerpf(0.8, 1.5, clampf(Sea.roughness - 0.8, 0.0, 1.0))
	_under.volume_linear = _wet * 0.75

	# Surf comes from the closest bit of beach.
	var out := Vector2(ear.x - island.global_position.x, ear.z - island.global_position.z)
	var way := (out / ISLAND_SIZE).normalized() if out.length() > 0.5 else Vector2.RIGHT
	_shore.global_position = island.global_position + Vector3(way.x * ISLAND_SIZE.x, 0.0, way.y * ISLAND_SIZE.y)
	_shore.volume_linear = dry * 1.3

	# Timber creaks more when the deck is moving more.
	var up := ship.global_basis.y
	var moving := up.distance_to(_lean) / maxf(delta, 0.001)
	_lean = up
	_until_creak -= delta * (0.5 + minf(moving * 18.0, 3.0))
	if _until_creak <= 0.0:
		_until_creak = randf_range(3.5, 9.0)
		_creak.global_position = ship.to_global(Vector3(randf_range(-2, 2), randf_range(-0.2, 1.6), randf_range(-2, 2)))
		_creak.stream = _creaks.pick_random()
		_creak.pitch_scale = randf_range(0.85, 1.15)
		_creak.volume_linear = dry * randf_range(0.16, 0.42)
		_creak.play()
