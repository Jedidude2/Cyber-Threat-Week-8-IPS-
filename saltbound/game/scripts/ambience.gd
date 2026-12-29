class_name Ambience
extends Node
## The sound of the place: sea, wind, small waves on the nearest beach, water knocking on the raft, timber creaking,
## and the world under the water. Every loop is equally loud to the ear (tools/make_sounds.py sees to that), so the
## numbers in _process set the balance.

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
var _hull: AudioStreamPlayer3D
var _creak: AudioStreamPlayer3D
var _creaks: Array[AudioStream] = []
var _wet := 0.0
var _until_creak := 4.0
var _lean := Vector3.UP


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # it plays on behind the menu, so the sound slider can be judged by ear
	_sea = _loop("sea")
	_wind = _loop("wind")
	_under = _loop("under")
	_shore = _spot("shore", 9.0, 90.0)
	_hull = _spot("hull", 2.5, 30.0)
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


## A loop that comes from one place in the world.
func _spot(title: String, size: float, farthest: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = _looped(title)
	p.unit_size = size
	p.max_distance = farthest
	p.volume_linear = 0.0
	add_child(p)
	p.play(randf() * 10.0)
	return p


func _process(delta: float) -> void:
	_let_the_mixer_finish()
	_wet = move_toward(_wet, 1.0 if player.eyes_under else 0.0, delta * 6.0)
	var dry := 1.0 - _wet
	var ear := player.camera.global_position
	var high := clampf(ear.y / 6.0, 0.0, 1.0)
	var out := Vector2(ear.x - island.global_position.x, ear.z - island.global_position.z)
	var ashore := 1.0 - smoothstep(0.55, 1.05, (out / ISLAND_SIZE).length()) # 1 in the middle of the island, 0 on the water
	_sea.volume_db = _db(dry * clampf(0.6 + 0.4 * Sea.calm_at(ear.x, ear.z), 0.0, 1.0) * (1.0 - 0.8 * ashore) * (1.0 - 0.3 * high), -11.0)
	_wind.volume_db = _db(dry * (0.6 + 0.4 * high) * lerpf(0.8, 1.5, clampf(Sea.roughness - 0.8, 0.0, 1.0)), -19.0)
	_under.volume_db = _db(_wet, -10.0)

	# Waves come from the closest bit of beach.
	var way := (out / ISLAND_SIZE).normalized() if out.length() > 0.5 else Vector2.RIGHT
	_shore.global_position = island.global_position + Vector3(way.x * ISLAND_SIZE.x, 0.0, way.y * ISLAND_SIZE.y)
	_shore.volume_db = _db(dry, -13.0)
	_hull.global_position = ship.global_position
	_hull.volume_db = _db(dry + _wet * 0.35, -15.0)

	# Timber creaks more when the deck is moving more.
	var up := ship.global_basis.y
	var moving := up.distance_to(_lean) / maxf(delta, 0.001)
	_lean = up
	_until_creak -= delta * (0.5 + minf(moving * 18.0, 3.0))
	if _until_creak <= 0.0:
		_until_creak = randf_range(5.0, 14.0)
		_creak.global_position = ship.to_global(Vector3(randf_range(-2, 2), randf_range(-0.2, 1.6), randf_range(-2, 2)))
		_creak.stream = _creaks.pick_random()
		_creak.pitch_scale = randf_range(0.8, 1.1)
		_creak.volume_db = _db(dry, randf_range(-26.0, -19.0))
		_creak.play()


## Stops a rare crash inside Godot 4.8. Sound is mixed on a thread of its own, and Godot throws away a sound's old volume
## about a frame after it changes. If the computer stalls the mixer for that long in the middle of reading it, the game
## goes down. Waiting here for the mixer to finish its step, once a frame, means it never reads anything thrown away.
func _let_the_mixer_finish() -> void:
	AudioServer.lock()
	AudioServer.unlock()


func _db(amount: float, full: float) -> float:
	return full + linear_to_db(maxf(amount, 0.0001))
