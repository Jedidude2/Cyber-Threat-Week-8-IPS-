extends "res://workshop/tests/test_split.gd"
## What Container Town sounds like at different hours and from how far, what a step sounds like on each part of it, and
## the roar of a storm.

const FLOORS := { ## a place in the town's own frame, and what you stand on there
	"a pontoon": [Vector3(-54.0, 0.95, 20.0), &"wood"], "the roof of a container": [Vector3(-35.4, 3.55, 19.6), &"roof"],
	"the old deck": [Vector3(-61.0, 8.75, -3.6), &"metal"], "the bridge": [Vector3(-94.8, 24.35, 3.0), &"metal"],
}

var town: TownPlace
var sounds: TownSounds
var weather: Node


func _init() -> void:
	peaceful = true


func run() -> void:
	weather = get_node("/root/Weather")
	town = TownPlace.of(player)
	sounds = world.get_node_or_null(^"TownSounds")
	check("the town and its sounds are there", town != null and sounds != null)
	if town == null or sounds == null:
		return
	_every_name_has_a_sound()
	await _by_the_hour()
	await _floors()
	await _storm()
	await _two_pairs_of_ears()


func _every_name_has_a_sound() -> void:
	var silent: Array[String] = []
	for kind in TownSounds.NOW_AND_THEN:
		if WorldSounds.versions(kind) == 0:
			silent.append(kind)
		for title: String in TownSounds.NOW_AND_THEN[kind][0]:
			if not title.ends_with("_") and not town.has_spot(title):
				silent.append("no spot " + title)
	for on: StringName in PlayerSounds.STEP:
		var title: String = PlayerSounds.STEP_SOUND.get(on, "step_" + on)
		if WorldSounds.versions(title) < 3:
			silent.append(title)
	check("everything in the list can be heard", silent.is_empty(), str(silent))


func loud(v: AudioStreamPlayer3D) -> float:
	return v.volume_db if v.playing else -99.0


func hour(h: float) -> void:
	weather.call("pose", "hour", str(h))
	await seconds(0.3)


func stand(local: Vector3) -> void:
	player.go_home(Transform3D(Basis.IDENTITY, town.to_global(local) + Vector3.UP * 0.05))
	await seconds(0.5)


func _by_the_hour() -> void:
	await stand(FLOORS["a pontoon"][0])
	await hour(11.0)
	var ear := player.camera.global_position
	check("the market murmurs at noon", loud(sounds._day[0]) > -14.0 and loud(sounds._night[0]) < -90.0, "%.1f and %.1f dB" % [loud(sounds._day[0]), loud(sounds._night[0])])
	check("from close by", sounds._day[0].global_position.distance_to(ear) < 9.0, "%.1f m off" % sounds._day[0].global_position.distance_to(ear))
	check("the hold and the accordion are silent", loud(sounds._hold) < -90.0 and loud(sounds._tune) < -90.0)
	await hour(21.0)
	check("at nine in the evening it is ropes and an accordion", loud(sounds._day[0]) < -90.0 and loud(sounds._night[0]) > -14.0 and loud(sounds._tune) > -20.0 and loud(sounds._hold) > -20.0)
	await hour(2.0)
	check("at two nobody plays", loud(sounds._tune) < -90.0 and loud(sounds._night[0]) > -14.0)
	player.go_home(Transform3D(Basis.IDENTITY, Vector3(-30.0, 3.0, -44.0)))
	await hour(11.0)
	var on := 0
	for v in sounds.find_children("*", "AudioStreamPlayer3D", true, false):
		on += int((v as AudioStreamPlayer3D).playing)
	check("nothing of it plays at home", town.how_far(player.global_position) < TownSounds.GONE or on == 0, "%d play, %.0f m off" % [on, town.how_far(player.global_position)])


func _floors() -> void:
	for title: String in FLOORS:
		await stand(FLOORS[title][0])
		check("%s sounds like %s" % [title, FLOORS[title][1]], player.ground() == FLOORS[title][1], player.ground())
	await stand(FLOORS["the roof of a container"][0])
	var heard: Array[StringName] = []
	player.stepped.connect(func(on: StringName) -> void: heard.append(on))
	key(KEY_W, true)
	await seconds(1.2)
	key(KEY_W, false)
	check("steps on it are heard", not heard.is_empty() and heard[0] == &"roof", str(heard))


func _storm() -> void:
	await raft(4, 4)
	await put_on_deck(Vector3(-1.0, 0.0, 1.4))
	weather.call("pose", "hour", "13.0")
	weather.call("pose", "storm", "60")
	await seconds(2.5)
	var rain: Rain = world.find_children("*", "Rain", true, false)[0] if not world.find_children("*", "Rain", true, false).is_empty() else null
	check("there is a storm", float(weather.get("storm")) > 0.6, "%.2f" % float(weather.get("storm")))
	if rain:
		var on: Array[String] = []
		for kind: StringName in [&"storm_wind", &"storm_sea", &"rain_deck"]:
			if (rain._loops[kind] as AudioStreamPlayer).playing:
				on.append(kind)
		check("it roars, the sea with it, and the rain drums on the deck", on.size() == 3, str(on))


## At two ends of the market each has their own crowd. Side by side they share one, or it would be twice as loud.
func _two_pairs_of_ears() -> void:
	weather.call("pose", "storm", "400,240") # long gone
	weather.call("pose", "hour", "11.0")
	seats = world.get_node("Screen/Seats")
	controls.claim(0)
	await press(JOY_BUTTON_RIGHT_SHOULDER, 0)
	await join()
	check("there are two of them", world.players.size() == 2 and two != player)
	await stand(FLOORS["a pontoon"][0])
	two.go_home(Transform3D(Basis.IDENTITY, town.to_global(Vector3(-8.0, 0.95, 20.0))))
	await seconds(0.8)
	var far := [sounds._day[0].global_position.distance_to(player.camera.global_position), sounds._day[1].global_position.distance_to(two.camera.global_position)]
	check("each has people of the market near them", far[0] < 9.0 and far[1] < 9.0 and loud(sounds._day[0]) > -16.0 and loud(sounds._day[1]) > -16.0, "%.1f m %.1f dB, %.1f m %.1f dB" % [far[0], loud(sounds._day[0]), far[1], loud(sounds._day[1])])
	two.go_home(Transform3D(Basis.IDENTITY, player.global_position + Vector3(1.0, 0.05, 0.0)))
	await seconds(0.8)
	check("side by side they hear the same ones", loud(sounds._day[1]) < -90.0 and loud(sounds._day[0]) > -16.0, "%.1f and %.1f dB" % [loud(sounds._day[0]), loud(sounds._day[1])])
	two.go_home(Transform3D(Basis.IDENTITY, Vector3(-30.0, 3.0, -44.0)))
	await seconds(0.8)
	check("one of them at home hears nothing of it", loud(sounds._day[0]) > -16.0 and two.camera.global_position.distance_to(sounds._day[0].global_position) > sounds._day[0].max_distance)
