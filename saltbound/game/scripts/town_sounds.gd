class_name TownSounds
extends Node3D
## What Container Town sounds like: the murmur of its market by day, ropes ringing on masts and low voices after dark,
## somebody at work on iron, an accordion two rooms away, ropes at the berths, and a fog horn when the weather turns.
##
## It finds the town and its marked spots by their names, and is silent while there is no town. The murmur comes from among
## the people nearest to you, and with two players each of them has their own. Nothing plays when nobody is near.

const GONE := 330.0 ## metres from the town where all of it stops
const MURMUR := -9.5 ## decibels, in the middle of the crowd at noon
const NIGHT := -11.0
const HOLD := -13.0 ## the voices in the hold, after dark
const TUNE := -9.0
const HUM := -21.0
const WATER := -17.0 ## under the pontoons
const HORN := Vector2(38.0, 56.0) ## seconds between two blasts of the fog horn

## Small sounds, now and then: the spots each may come from, metres up from there, the hours, seconds between two, how loud,
## and how near somebody must be. Nobody hammers while you talk to them, so the last number is how near is too near.
const NOW_AND_THEN: Dictionary[StringName, Array] = {
	&"hammering": [["Tug"], 1.1, Vector2(7.4, 17.6), Vector2(8.0, 26.0), -13.0, 120.0, 7.0],
	&"spark": [["Tug"], 1.0, Vector2(8.0, 17.0), Vector2(16.0, 45.0), -17.0, 45.0, 7.0],
	&"spark_big": [["Tug"], 1.0, Vector2(8.0, 17.0), Vector2(45.0, 120.0), -21.0, 70.0, 9.0],
	&"crate_slide": [["DropOff", "Crowd_"], 0.2, Vector2(6.5, 18.5), Vector2(14.0, 38.0), -22.0, 45.0, 5.0],
	&"coins": [["Nan", "Tug", "Crowd_"], 1.2, Vector2(7.0, 19.0), Vector2(10.0, 30.0), -25.0, 25.0, 3.0],
	&"rope_tie": [["Berth", "OwnBerth", "TowIn"], 0.9, Vector2(5.5, 20.5), Vector2(20.0, 55.0), -20.0, 40.0, 4.0],
	&"chop_board": [["Nan"], 1.0, Vector2(6.5, 18.5), Vector2(20.0, 55.0), -21.0, 22.0, 4.0],
	&"kettle": [["Nan"], 1.2, Vector2(6.0, 19.5), Vector2(25.0, 60.0), -20.0, 20.0, 0.0],
	&"gull": [["Watch_2", "Nan", "Pip"], 9.0, Vector2(5.3, 18.8), Vector2(14.0, 45.0), -15.0, 90.0, 0.0],
	&"drip": [["Cutter"], 4.0, Vector2(0.0, 24.0), Vector2(3.0, 10.0), -19.0, 22.0, 0.0],
	&"mooring": [["Berth", "OwnBerth", "TowIn"], 0.6, Vector2(0.0, 24.0), Vector2(12.0, 34.0), -19.0, 60.0, 0.0],
	&"boat_bump": [["Berth", "OwnBerth", "TowIn"], 0.2, Vector2(0.0, 24.0), Vector2(9.0, 26.0), -21.0, 60.0, 0.0],
	&"metal_groan": [["Watch_2", "Pip", "Tug"], 5.0, Vector2(0.0, 24.0), Vector2(35.0, 90.0), -17.0, 130.0, 0.0],
}

var _town: TownPlace
var _crowd := PackedVector3Array()
var _day: Array[AudioStreamPlayer3D] = [] # one for each pair of ears
var _night: Array[AudioStreamPlayer3D] = []
var _hold: AudioStreamPlayer3D
var _tune: AudioStreamPlayer3D
var _hum: AudioStreamPlayer3D
var _water: AudioStreamPlayer3D
var _until: Dictionary[StringName, float] = {}
var _until_horn := 5.0
var _look_again := 0.0


## 1 while the market is busy, 0 at night.
static func busy(hour: float) -> float:
	return smoothstep(5.6, 8.0, hour) * (1.0 - smoothstep(17.8, 20.2, hour))


## 1 after dark.
static func late(hour: float) -> float:
	return 1.0 - smoothstep(5.0, 6.6, hour) * (1.0 - smoothstep(18.2, 19.8, hour))


## Somebody plays in the evening, until it is time to sleep.
static func playing(hour: float) -> float:
	return smoothstep(17.4, 18.2, hour) * (1.0 - smoothstep(23.0, 23.6, hour))


func _process(delta: float) -> void:
	if _town == null:
		_look_again -= delta
		if _look_again > 0.0 or not _find():
			return
	var ears := PackedVector3Array()
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		ears.append(who.camera.global_position)
	if ears.is_empty():
		return
	var off := INF
	for e in ears:
		off = minf(off, _town.how_far(e))
	_blow_the_horn(delta, off)
	var near := 1.0 - smoothstep(GONE * 0.7, GONE, off)
	var foul := maxf(Weather.storm, Weather.rain * 0.5) # they go inside
	for i in 2:
		var there := i < ears.size()
		var from := _among(ears[i]) if there else Vector3.ZERO
		var share := 1.0 if i == 0 else smoothstep(8.0, 30.0, from.distance_to(_day[0].global_position)) if there else 0.0 # side by side they hear the same one
		if there:
			_day[i].global_position = from
			_night[i].global_position = from
		_sound_out(_day[i], near * share * busy(Weather.hour) * (1.0 - 0.85 * foul) * _full(), MURMUR)
		_sound_out(_night[i], near * share * late(Weather.hour) * (1.0 - 0.5 * foul), NIGHT)
	_sound_out(_hold, near * (1.0 if _town.hold_is_open() else 0.0) * (1.0 - 0.4 * foul), HOLD)
	_sound_out(_tune, near * playing(Weather.hour) * (1.0 - foul), TUNE)
	_sound_out(_hum, near, HUM)
	_water.global_position = Vector3(_day[0].global_position.x, 0.0, _day[0].global_position.z)
	_sound_out(_water, near, WATER)
	if near > 0.0:
		_now_and_then(delta, ears, foul)


## Finds the town, and hangs up what plays in it.
func _find() -> bool:
	_look_again = 1.0
	_town = TownPlace.of(self)
	if _town == null:
		return false
	for m in _town.spots_named("Crowd_"):
		_crowd.append(m.global_position)
	for title: String in ["Nan", "Tug", "Board"]:
		if _town.has_spot(title):
			_crowd.append(_town.spot(title).origin)
	if _crowd.is_empty():
		_crowd.append(_town.global_position)
	for i in 2:
		_day.append(_hang(&"market", Vector3.ZERO, 9.0, 220.0))
		_night.append(_hang(&"market_night", Vector3.ZERO, 9.0, 220.0))
		for v: AudioStreamPlayer3D in [_day[i], _night[i]]:
			v.panning_strength = 0.4 # it is all around you, only a little more on one side
	_hold = _hang(&"market", _at("Cutter", Vector3(0.0, 1.6, 2.0)), 5.0, 60.0)
	_hold.pitch_scale = 0.84 # an iron room
	_tune = _hang(&"accordion", _at("Pip", Vector3(-3.0, 3.0, 4.0)), 7.0, 150.0)
	_hum = _hang(&"generator", _at("Tug", Vector3(6.0, 0.8, 3.0)), 3.0, 40.0)
	_water = _hang(&"hull", Vector3.ZERO, 5.0, 60.0)
	for kind in NOW_AND_THEN:
		_until[kind] = randf() * (NOW_AND_THEN[kind][3] as Vector2).y
	return true


func _hang(kind: StringName, at: Vector3, size: float, reach: float) -> AudioStreamPlayer3D:
	var v := WorldSounds.loop(kind, self, -80.0, size, reach)
	v.position = at
	v.stop()
	return v


func _at(title: String, more: Vector3) -> Vector3:
	return _town.spot(title) * more


func _sound_out(v: AudioStreamPlayer3D, amount: float, full: float) -> void:
	if amount < 0.01 or v.stream == null:
		if v.playing:
			v.stop()
		return
	v.volume_db = full + linear_to_db(amount)
	v.max_db = v.volume_db # and no louder, however close you are
	if not v.playing:
		v.play(randf() * v.stream.get_length())


## A place among the people nearest to somebody. It glides along with them and never jumps.
func _among(ear: Vector3) -> Vector3:
	var sum := Vector3.ZERO
	var all := 0.0
	for p in _crowd:
		var w := 1.0 / pow(p.distance_squared_to(ear) + 16.0, 1.5)
		sum += p * w
		all += w
	return sum / all + Vector3.UP * 1.4


## More people come as the town grows.
func _full() -> float:
	var town := Town.of(self)
	return lerpf(0.7, 1.0, clampf(town.grown.size() / 12.0, 0.0, 1.0)) if town else 0.8


func _now_and_then(delta: float, ears: PackedVector3Array, foul: float) -> void:
	for kind in NOW_AND_THEN:
		_until[kind] -= delta
		if _until[kind] > 0.0:
			continue
		var how: Array = NOW_AND_THEN[kind]
		var gap := how[3] as Vector2
		_until[kind] = randf_range(gap.x, gap.y)
		var hours := how[2] as Vector2
		var work := hours.y - hours.x < 23.0
		if Weather.hour < hours.x or Weather.hour > hours.y or (work and randf() < foul * 1.5):
			continue
		var where := _pick(how[0] as Array) + Vector3.UP * float(how[1])
		var far := INF
		for e in ears:
			far = minf(far, e.distance_to(where))
		if far < float(how[6]) or far > float(how[5]):
			continue
		var loud := float(how[4])
		if not work and kind != &"drip": # ropes, hulls and old iron, which the sea moves
			loud += 7.0 * Weather.gale
			_until[kind] /= 1.0 + 1.5 * Weather.gale
		WorldSounds.play_at(kind, where, loud, randf_range(0.92, 1.05))


## One of the spots with these names, or with names that start like this.
func _pick(titles: Array) -> Vector3:
	var title := titles.pick_random() as String
	if title.ends_with("_"):
		var some := _town.spots_named(title)
		return (some.pick_random() as Marker3D).global_position if not some.is_empty() else _town.global_position
	return _town.spot(title).origin


## From the bridge, before a storm and all through it, so that whoever is out there finds the way home.
func _blow_the_horn(delta: float, off: float) -> void:
	if Weather.storm_in > 80.0 and Weather.storm < 0.05:
		_until_horn = minf(_until_horn, 12.0)
		return
	_until_horn -= delta
	if _until_horn <= 0.0:
		_until_horn = randf_range(HORN.x, HORN.y)
		if off < 850.0:
			WorldSounds.play_at(&"fog_horn", _at("Marrow", Vector3(0.0, 5.0, 0.0)), -7.0, 1.0)
