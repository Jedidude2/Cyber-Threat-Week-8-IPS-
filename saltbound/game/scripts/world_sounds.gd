class_name WorldSounds
extends Node
## Short sounds that come from a place in the world, for anything that isn't a player, and loops that follow a thing.
## Use it from anywhere:  WorldSounds.play_at(&"break", where, -8.0)   or   WorldSounds.loop(&"sizzle", grill, -14.0)
##
## The files are assets/audio/<name>_<number>.ogg, or <name>.ogg for a loop. How many of each there are is counted here,
## and a name with no file is simply silent.

const FOLDER := "res://assets/audio/"
const VOICES := 20 ## how many can sound at once

static var _one: WorldSounds
static var _kept: Dictionary[String, AudioStream] = {}
static var _counts: Dictionary[StringName, int] = {}

var _voices: Array[AudioStreamPlayer3D] = []
var _next := 0


func _enter_tree() -> void:
	_one = self


func _exit_tree() -> void:
	if _one == self:
		_one = null


func _ready() -> void:
	for kind in _count():
		for i in _counts[kind]:
			sound("%s_%d" % [kind, i + 1])
	for i in VOICES:
		var v := AudioStreamPlayer3D.new()
		v.unit_size = 5.0
		v.max_distance = 70.0
		add_child(v)
		_voices.append(v)


## How many versions there are of each short sound.
static func _count() -> Dictionary[StringName, int]:
	if _counts.is_empty():
		for file in ResourceLoader.list_directory(FOLDER):
			var title := file.get_basename()
			var n := title.get_slice("_", title.get_slice_count("_") - 1)
			if file.ends_with(".ogg") and n.is_valid_int():
				var kind := StringName(title.trim_suffix("_" + n))
				_counts[kind] = maxi(_counts.get(kind, 0), int(n))
	return _counts


static func versions(kind: StringName) -> int:
	return _count().get(kind, 0)


## A sound file, loaded once and then kept. A browser hangs on to every copy it is given, so loading the same one
## again and again would slowly fill the memory. There it is unpacked now as well, and not in the middle of play.
static func sound(title: String) -> AudioStream:
	if not _kept.has(title):
		if not ResourceLoader.exists(FOLDER + title + ".ogg"):
			return null
		_kept[title] = load(FOLDER + title + ".ogg")
		if OS.has_feature("web"):
			AudioServer.register_stream_as_sample(_kept[title])
	return _kept[title]


static func play_at(kind: StringName, where: Vector3, loud := -12.0, pitch := 1.0) -> void:
	if _one == null or versions(kind) == 0:
		return
	var v := _one._voices[_one._next]
	_one._next = (_one._next + 1) % _one._voices.size()
	v.stream = sound("%s_%d" % [kind, randi_range(1, versions(kind))])
	v.global_position = where
	v.volume_db = loud
	v.pitch_scale = pitch * randf_range(0.94, 1.06)
	v.play()


## A loop that comes from a thing and goes where it goes. Set volume_db or stop() on what you get back, and free it
## when you are done, or let it go with the thing. "size" is how big the thing sounds, "reach" how far off you can hear it.
static func loop(kind: StringName, on: Node3D, loud := -14.0, size := 4.0, reach := 40.0) -> AudioStreamPlayer3D:
	var v := AudioStreamPlayer3D.new()
	v.unit_size = size
	v.max_distance = reach
	v.volume_db = loud
	v.stream = sound(kind)
	if v.stream is AudioStreamOggVorbis:
		(v.stream as AudioStreamOggVorbis).loop = true
	on.add_child(v)
	if v.stream:
		v.play(randf() * v.stream.get_length())
	return v
