class_name WorldSounds
extends Node
## Short sounds that come from a place in the world, for anything that isn't a player.
## Use it from anywhere:  WorldSounds.play_at(&"break", where, -8.0)

const FOLDER := "res://assets/audio/"
## name: how many versions there are
const KINDS: Dictionary[StringName, int] = {&"catch": 4, &"knock": 4, &"bite": 3, &"break": 2, &"fin": 3, &"splash_big": 3, &"splash_small": 4, &"stab_hit": 3, &"drip": 2}

static var _one: WorldSounds
static var _kept: Dictionary[String, AudioStream] = {}

var _voices: Array[AudioStreamPlayer3D] = []
var _next := 0


func _enter_tree() -> void:
	_one = self


func _exit_tree() -> void:
	if _one == self:
		_one = null


func _ready() -> void:
	for kind in KINDS:
		for i in KINDS[kind]:
			sound("%s_%d" % [kind, i + 1])
	for i in 10:
		var v := AudioStreamPlayer3D.new()
		v.unit_size = 5.0
		v.max_distance = 70.0
		add_child(v)
		_voices.append(v)


## A sound file, loaded once and then kept. A browser hangs on to every copy it is given, so loading the same one
## again and again would slowly fill the memory. There it is unpacked now as well, and not in the middle of play.
static func sound(title: String) -> AudioStream:
	if not _kept.has(title):
		_kept[title] = load(FOLDER + title + ".ogg")
		if OS.has_feature("web"):
			AudioServer.register_stream_as_sample(_kept[title])
	return _kept[title]


static func play_at(kind: StringName, where: Vector3, loud := -12.0, pitch := 1.0) -> void:
	if _one == null:
		return
	var v := _one._voices[_one._next]
	_one._next = (_one._next + 1) % _one._voices.size()
	v.stream = sound("%s_%d" % [kind, randi_range(1, KINDS[kind])])
	v.global_position = where
	v.volume_db = loud
	v.pitch_scale = pitch * randf_range(0.94, 1.06)
	v.play()
