class_name WorldSounds
extends Node
## Short sounds that come from a place in the world, for anything that isn't a player, and loops that follow a thing.
## Use it from anywhere:  WorldSounds.play_at(&"break", where, -8.0)   or   WorldSounds.loop(&"sizzle", grill, -14.0)
##
## The files are assets/audio/<name>_<number>.ogg, or <name>.ogg for a loop. How many of each there are is counted here,
## and a name with no file is simply silent.
##
## All of it, and most of what PlayerSounds plays, goes through a bus of its own that is muffled while your ears are under
## water. In a browser a bus can't take the top off a sound, so there it is only softer.

const FOLDER := "res://assets/audio/"
const VOICES := 24 ## how many can sound at once
const WORLD := &"World" ## the bus that the water muffles
const MUFFLED := 850.0 ## hertz. Above this a sound is lost under water
const SIZE := Vector2(5.0, 70.0) ## how big an ordinary sound is and how far off it can be heard, in metres
## Big things carry further.
const BIG: Dictionary[StringName, Vector2] = {
	&"thunder": Vector2(80.0, 1200.0), &"boat_horn": Vector2(28.0, 400.0), &"ship_bell": Vector2(8.0, 140.0),
	&"tree_fall": Vector2(13.0, 180.0), &"tree_crack": Vector2(9.0, 130.0), &"tree_creak": Vector2(6.0, 90.0), &"thud_big": Vector2(9.0, 130.0),
	&"anvil": Vector2(6.0, 100.0), &"metal_door": Vector2(6.0, 90.0), &"generator_start": Vector2(6.0, 90.0), &"growl_low": Vector2(8.0, 90.0),
	&"thunder_near": Vector2(12.0, 1500.0), &"thunder_far": Vector2(12.0, 2500.0), &"buoy_bell": Vector2(16.0, 320.0), &"fog_horn": Vector2(40.0, 900.0),
	&"flare": Vector2(18.0, 400.0), &"flare_pop": Vector2(45.0, 900.0), &"whistle": Vector2(14.0, 220.0), &"crowd_cheer": Vector2(10.0, 140.0), &"steam": Vector2(9.0, 130.0),
	&"hammering": Vector2(8.0, 130.0), &"crane_stop": Vector2(7.0, 110.0), &"gate_iron": Vector2(7.0, 110.0), &"crate_smash": Vector2(8.0, 120.0), &"spark_big": Vector2(7.0, 100.0), &"boat_bump": Vector2(6.0, 90.0),
	&"tune": Vector2(7.0, 110.0),
}
## A sound gets louder the closer you are to it, up to 3 decibels over the file. These stop earlier, so that nothing in town
## or on a boat shouts into your ear.
const LOUDEST: Dictionary[StringName, float] = {
	&"thunder_near": 2.0, &"thunder_far": 0.0, &"buoy_bell": -4.0, &"fog_horn": -7.0, &"whistle": -8.0, &"flare": -2.0, &"flare_pop": -2.0, &"crowd_cheer": -5.0,
	&"crane_stop": -7.0, &"lift_bell": -8.0, &"gate_iron": -6.0, &"mooring": -5.0, &"rope_tie": -7.0, &"rope_slip": -7.0, &"bail": -5.0, &"pump_hand": -5.0,
	&"crate_slide": -5.0, &"valve_turn": -5.0, &"spanner": -6.0, &"steam": -5.0, &"spark_big": -4.0, &"hiss_out": -5.0, &"hammering": -8.0, &"locker_rattle": -6.0,
	&"footsteps_run": -6.0, &"kettle": -8.0, &"cat": -8.0, &"tune": -8.0,
	&"outboard": -8.0, &"crane_motor": -14.0, &"fire_smoke": -8.0, &"water_in": -12.0, &"radio_static": -8.0, # and these are loops
}
## These two only have a loop. Whoever plays them once gets a short piece instead.
const ONCE: Dictionary[StringName, StringName] = {&"accordion": &"tune", &"radio_static": &"radio_call"}
## Loops that start in the middle of play. They are read at the start with the short ones, so that nothing waits for them then.
const EARLY: Array[String] = ["outboard", "water_in", "fire_smoke", "crane_motor", "radio_static"]
## Water leaves these alone: they were made for ears under water, or they belong to the book, the bag and your own body.
const CLEAR: Array[StringName] = [
	&"bubbles", &"breath_in", &"gasp", &"heartbeat", &"hurt", &"eat", &"drink", &"tug", &"growl_low", &"bite_snap", &"sting",
	&"band_stretch", &"spear_shot", &"spear_hit_fish", &"spear_hit_rock", &"line_zip",
	&"tick", &"page", &"undo", &"cant", &"done", &"craft", &"pop", &"stow", &"new_catch", &"coins", &"ready", &"bag_open", &"bag_close",
	&"item_move", &"item_put", &"wear", &"wear_heavy", &"page_talk", &"coins_bag", &"sketch", &"lie_reveal", &"radio_click", &"radio_call",
]

static var _one: WorldSounds
static var _kept: Dictionary[String, AudioStream] = {}
static var _counts: Dictionary[StringName, int] = {}
static var _last: Dictionary[StringName, int] = {}

var _voices: Array[AudioStreamPlayer3D] = []
var _over := PackedInt64Array() ## when each voice will have finished, in thousandths
var _waiting: Array[String] = []
var _wet := 0.0


func _enter_tree() -> void:
	_one = self
	if AudioServer.get_bus_index(WORLD) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, WORLD)
		var water := AudioEffectLowPassFilter.new()
		water.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(AudioServer.bus_count - 1, water)
	_muffle(0.0)
	get_tree().process_frame.connect(_load_some)


func _exit_tree() -> void:
	_muffle(0.0)
	if get_tree().process_frame.is_connected(_load_some):
		get_tree().process_frame.disconnect(_load_some)
	if _one == self:
		_one = null


func _ready() -> void:
	_waiting.assign(EARLY)
	for kind in _count():
		for i in _counts[kind]:
			_waiting.append("%s_%d" % [kind, i + 1])
	for i in VOICES:
		var v := AudioStreamPlayer3D.new()
		v.bus = WORLD
		add_child(v)
		_voices.append(v)
	_over.resize(VOICES)


## Goes under when every pair of ears is under. On a shared screen somebody may still be up on deck.
func _process(delta: float) -> void:
	var ears := get_tree().get_nodes_in_group(&"players")
	var under := not ears.is_empty() and ears.all(func(p: Player) -> bool: return p.eyes_under)
	var wet := move_toward(_wet, 1.0 if under else 0.0, delta * 6.0)
	if wet != _wet:
		_muffle(wet)


func _muffle(wet: float) -> void:
	_wet = wet
	var bus := AudioServer.get_bus_index(WORLD)
	(AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter).cutoff_hz = MUFFLED * pow(20.0, 1.0 - wet)
	AudioServer.set_bus_effect_enabled(bus, 0, wet > 0.0)
	AudioServer.set_bus_volume_db(bus, wet * -3.0)


## Reads a few files each frame until all of them are in, so that the start isn't slow and nothing is read in the middle of play.
func _load_some() -> void:
	var from := Time.get_ticks_msec()
	while not _waiting.is_empty() and Time.get_ticks_msec() - from < 4:
		sound(_waiting.pop_back())
	if _waiting.is_empty():
		get_tree().process_frame.disconnect(_load_some)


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
	kind = ONCE.get(kind, kind)
	if _one == null or versions(kind) == 0:
		return
	var i := next_voice(_one._over)
	var v := _one._voices[i]
	v.stream = sound("%s_%d" % [kind, pick(kind, _last)])
	v.bus = bus_of(kind)
	v.global_position = where
	v.unit_size = BIG.get(kind, SIZE).x
	v.max_distance = BIG.get(kind, SIZE).y
	v.max_db = LOUDEST.get(kind, 3.0)
	v.volume_db = loud + randf_range(-1.5, 0.5)
	v.pitch_scale = pitch * randf_range(0.94, 1.06)
	v.play()
	_one._over[i] = Time.get_ticks_msec() + int(v.stream.get_length() / v.pitch_scale * 1000.0)


## One of the versions of a sound, from 1, and never the one that was picked last time.
static func pick(kind: StringName, last: Dictionary[StringName, int]) -> int:
	var many := versions(kind)
	var n := randi_range(1, many)
	if n == last.get(kind, 0):
		n = n % many + 1
	last[kind] = n
	return n


## A voice that is free, or else the one that will be free soonest, so that a rush of chips never cuts off a falling tree.
static func next_voice(over: PackedInt64Array) -> int:
	var best := 0
	for i in over.size():
		if over[i] < over[best]:
			best = i
	return best


static func bus_of(kind: StringName) -> StringName:
	return &"Master" if CLEAR.has(kind) else WORLD


## A loop that comes from a thing and goes where it goes. Set volume_db or stop() on what you get back, and free it
## when you are done, or let it go with the thing. "size" is how big the thing sounds, "reach" how far off you can hear it.
static func loop(kind: StringName, on: Node3D, loud := -14.0, size := 4.0, reach := 40.0) -> AudioStreamPlayer3D:
	var v := AudioStreamPlayer3D.new()
	v.bus = WORLD
	v.unit_size = size
	v.max_distance = reach
	v.max_db = LOUDEST.get(kind, 3.0)
	v.volume_db = loud
	v.stream = sound(kind)
	if v.stream is AudioStreamOggVorbis:
		(v.stream as AudioStreamOggVorbis).loop = true
	on.add_child(v)
	if v.stream:
		v.play(randf() * v.stream.get_length())
	return v
