extends "res://workshop/tests/test_kit.gd"
## The sound files and the two scripts that play them.

const LOOPS: Array[StringName] = [&"tank", &"reel", &"line_run", &"generator", &"radio", &"sail_full", &"hull_run", &"rain", &"rain_sea", &"wind_strong",
	&"cricket_night", &"colony", &"waves_rocks", &"fire", &"sizzle", &"furnace", &"spin", &"grind", &"bubbling", &"engine_idle", &"engine_run", &"radio_music"]


func _init() -> void:
	peaceful = true


func run() -> void:
	var sounds: WorldSounds = world.find_children("*", "WorldSounds", true, false)[0]
	files()
	await reading(sounds)
	await voices(sounds)
	await water()
	follows()


func files() -> void:
	var missing: Array[String] = []
	for kind in WorldSounds._count():
		for i in WorldSounds.versions(kind):
			if not ResourceLoader.exists("%s%s_%d.ogg" % [WorldSounds.FOLDER, kind, i + 1]):
				missing.append("%s_%d" % [kind, i + 1])
	check("every short sound is numbered from 1 with no gaps", missing.is_empty(), str(missing))
	check("every loop is there", LOOPS.all(func(kind: StringName) -> bool: return WorldSounds.sound(kind) != null))
	check("a name with no file is silent", WorldSounds.versions(&"no_such_sound") == 0)
	WorldSounds.play_at(&"no_such_sound", Vector3.ZERO)


func reading(sounds: WorldSounds) -> void:
	await seconds(3.0)
	check("all of them are read soon after the start", sounds._waiting.is_empty(), "%d to go" % sounds._waiting.size())


func voices(sounds: WorldSounds) -> void:
	var here := player.global_position
	WorldSounds.play_at(&"tree_fall", here)
	var falling: AudioStreamPlayer3D = null
	for v in sounds._voices:
		if v.stream and v.stream == WorldSounds.sound("tree_fall_%d" % WorldSounds._last[&"tree_fall"]):
			falling = v
	var twice := 0
	var last := 0
	for i in 60:
		WorldSounds.play_at(&"chop", here)
		twice += int(WorldSounds._last[&"chop"] == last)
		last = WorldSounds._last[&"chop"]
	check("sixty cuts at once don't cut off a falling tree", falling != null and falling.stream.resource_path.contains("tree_fall"))
	check("the same version never comes twice in a row", twice == 0, "%d times" % twice)
	check("a tree is heard from further off than a cut", falling != null and falling.max_distance > WorldSounds.SIZE.y * 2.0)
	for i in 40:
		player.sounds.play("step_wood")
	await ticks(2)


func water() -> void:
	var bus := AudioServer.get_bus_index(WorldSounds.WORLD)
	check("above water nothing is muffled", not AudioServer.is_bus_effect_enabled(bus, 0))
	var from := player.global_position
	for i in 60:
		player.global_position = Vector3(40, -4, 20)
		player.velocity = Vector3.ZERO
		await ticks(1)
	var water := AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
	check("under water the world is muffled", player.eyes_under and AudioServer.is_bus_effect_enabled(bus, 0) and water.cutoff_hz < 1000.0, "%.0f Hz" % water.cutoff_hz)
	check("but not the book, and not your own breath", WorldSounds.bus_of(&"page") == &"Master" and WorldSounds.bus_of(&"bubbles") == &"Master")
	player.global_position = from + Vector3.UP
	await seconds(1.0)
	check("and it is clear again on deck", not AudioServer.is_bus_effect_enabled(bus, 0))


func follows() -> void:
	var v := WorldSounds.loop(&"fire", player, -14.0, 3.0, 25.0)
	check("a loop goes round and is muffled by water too", (v.stream as AudioStreamOggVorbis).loop and v.bus == WorldSounds.WORLD)
	v.free()
