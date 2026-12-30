extends Node
## The hour, the wind and the rain. It moves the sun and the moon, and tells every kind of paint how much light there is.
##
## Ask it things like:  Weather.hour   Weather.is_night()   Weather.wind_at(x, z)   Weather.rain   Weather.storm   Weather.is_foul()
## Tests and pictures stand still at the hour they start with, unless they set  Weather.held = false

signal dawn
signal dusk
signal storm_coming ## there is one on the horizon
signal storm_here ## it breaks
signal storm_over

const KEPT_AS := "weather"

const START := 17.0 ## every new raft sets out in the late afternoon
const SUNRISE := 5.75
const SUNSET := 18.65
const DAWN := 5.4 ## when it counts as morning
const DUSK := 19.0 ## and when it counts as night
const SUN_SETS_AT := 62.0 ## degrees to the right of -z, which is over the shipwreck
const NOON_LEAN := 20.0 ## how far off straight up the sun is at noon, in degrees
const MOON_HIGH := 31.0 ## how high the moon gets, in degrees. Low enough to leave a long path on the sea
const MOONRISE := 18.9
const MOONSET := 5.3
const FIRST_EVENING := 0.42 ## the first evening goes by slower than any other, so that nobody meets the night before the hook

## From this hour on, one hour lasts this many seconds. A whole day comes to 24 minutes, and the dark part of it to 6 and a half.
const PACE := [[0.0, 42.0], [4.75, 80.0], [7.0, 56.5], [15.5, 92.0], [18.75, 120.0], [19.5, 42.0]]

const SQUALL_WIDE := 210.0 ## metres from the middle of a squall to where its rain stops
const SQUALL_FAR := 1050.0 ## how far off it is when you first see it, and when it has gone
const SQUALL_PACE := 6.5 ## metres a second
const SQUALLS := Vector2(20.0, 42.0) ## hours between one and the next, at the least and at the most
const ROUGH := 1.5 ## how rough the sea gets under one. See sea.gd

## A storm is far bigger than a squall and comes for the crew wherever they are. All of these are seconds, metres and metres a second.
const STORM_WIDE := 520.0 ## from the middle of its rain to where the rain ends
const STORM_PACE := 9.0
const STORM_WIND := 17.0
const STORM_SHOWS := 25.0 ## how long its wall of cloud takes to come up over the horizon
const STORM_CLEARS := 130.0 ## and how long after it the sea takes to lie down again
const STORM_WARNS := 210.0 ## one that comes by itself can be seen this long before
const FIRST_STORM := Vector2(26.0, 44.0) ## hours from the first time somebody raises a sail, at the least and at the most
const STORMS := Vector2(62.0, 104.0) ## and from one to the next

const SKY_TURN := 0.4458 ## how far the first evening's sky is turned, so that its bright side is where the sun is
const DRIFT := 0.012 ## how much of a whole turn the clouds move in an hour

## How each hour looks. Between two of them it is a mixture. The first four rows of colours are what you see,
## the light is how much of it falls on things, and all of 17.0 is the evening the game has always started with.
const LOOK := {
	0.0: {top = "#050a1d", middle = "#0a1b3a", low = "#1a3a58", glow = "#1a3a58", spread = 0.0, lit = "#34507a", dark = "#0c1730", warm = "#34507a", haze = "#10263c",
		above = Vector3(0.024, 0.040, 0.080), below = Vector3(0.012, 0.024, 0.052), sun = "#000000", power = 0.0, under = Vector3(0.006, 0.045, 0.075), sea = Vector3(0.9, 1.0, 1.15), shoal = Vector3(0.9, 1.0, 1.1), mirror = 0.9, teal = 0.25},
	4.3: {top = "#0a1430", middle = "#1c3058", low = "#4a5478", glow = "#7a6a80", spread = 0.3, lit = "#465a86", dark = "#141f3c", warm = "#8a7088", haze = "#28344e",
		above = Vector3(0.035, 0.050, 0.092), below = Vector3(0.018, 0.030, 0.058), sun = "#000000", power = 0.0, under = Vector3(0.008, 0.055, 0.085), sea = Vector3(1.0, 1.0, 1.15), shoal = Vector3(1.0, 1.0, 1.05), mirror = 0.9, teal = 0.2},
	5.0: {top = "#27406e", middle = "#6b7ba4", low = "#d3a39c", glow = "#f6b98a", spread = 0.75, lit = "#c79aa4", dark = "#4c557e", warm = "#f2b08e", haze = "#8a8296",
		above = Vector3(0.150, 0.155, 0.215), below = Vector3(0.080, 0.100, 0.140), sun = "#ffb08a", power = 0.0, under = Vector3(0.030, 0.170, 0.200), sea = Vector3(1.35, 1.10, 1.15), shoal = Vector3(1.05, 1.0, 1.0), mirror = 0.95, teal = 0.12},
	5.5: {top = "#4c74aa", middle = "#a3b2cc", low = "#f0cfc0", glow = "#ffd9a6", spread = 0.85, lit = "#f3d2c6", dark = "#8389ab", warm = "#ffd8ac", haze = "#b9b2b8",
		above = Vector3(0.330, 0.330, 0.390), below = Vector3(0.185, 0.215, 0.255), sun = "#ffc39a", power = 0.0, under = Vector3(0.055, 0.290, 0.320), sea = Vector3(1.6, 1.20, 1.15), shoal = Vector3(1.0, 1.0, 1.0), mirror = 0.95, teal = 0.15},
	6.1: {top = "#4a86c4", middle = "#9cc3dd", low = "#f8dcb6", glow = "#ffe7ae", spread = 0.75, lit = "#ffe8d0", dark = "#98a2bc", warm = "#ffe2a8", haze = "#c0c2be",
		above = Vector3(0.300, 0.330, 0.390), below = Vector3(0.175, 0.235, 0.270), sun = "#ffd09c", power = 0.75, under = Vector3(0.075, 0.370, 0.390), sea = Vector3(1.3, 1.15, 1.15), shoal = Vector3(1.0, 1.0, 1.0), mirror = 0.95, teal = 0.25},
	7.0: {top = "#2f7ec6", middle = "#7fbde4", low = "#d6e6e2", glow = "#fff2c2", spread = 0.45, lit = "#fff6e4", dark = "#a0b1c8", warm = "#fff0c4", haze = "#a9bcc0",
		above = Vector3(0.300, 0.370, 0.430), below = Vector3(0.175, 0.270, 0.310), sun = "#ffe2b4", power = 1.15, under = Vector3(0.090, 0.430, 0.460), sea = Vector3(0.95, 1.12, 1.18), shoal = Vector3(0.95, 1.03, 1.06), mirror = 0.95, teal = 0.35},
	9.5: {top = "#1267bf", middle = "#45a3e6", low = "#aadcee", glow = "#fffbe6", spread = 0.15, lit = "#ffffff", dark = "#9ab4d0", warm = "#ffffff", haze = "#9cc0cf",
		above = Vector3(0.330, 0.420, 0.500), below = Vector3(0.200, 0.320, 0.370), sun = "#fff4da", power = 1.30, under = Vector3(0.090, 0.480, 0.530), sea = Vector3(0.70, 1.22, 1.50), shoal = Vector3(0.85, 1.06, 1.12), mirror = 0.9, teal = 0.35},
	12.2: {top = "#0a52b2", middle = "#2b8fe4", low = "#98daf2", glow = "#ffffff", spread = 0.05, lit = "#ffffff", dark = "#92add0", warm = "#ffffff", haze = "#98c4d8",
		above = Vector3(0.330, 0.430, 0.520), below = Vector3(0.200, 0.330, 0.390), sun = "#fffaec", power = 1.40, under = Vector3(0.080, 0.500, 0.560), sea = Vector3(0.60, 1.28, 1.70), shoal = Vector3(0.80, 1.08, 1.16), mirror = 0.9, teal = 0.35},
	15.0: {top = "#0b5cb2", middle = "#2f9ade", low = "#9ed6e6", glow = "#fff6da", spread = 0.10, lit = "#fffcf2", dark = "#93abc6", warm = "#fffbe8", haze = "#94b8c0",
		above = Vector3(0.310, 0.395, 0.460), below = Vector3(0.180, 0.300, 0.350), sun = "#fff0d0", power = 1.38, under = Vector3(0.090, 0.460, 0.500), sea = Vector3(0.80, 1.15, 1.30), shoal = Vector3(0.92, 1.03, 1.05), mirror = 0.95, teal = 0.42},
	17.0: {top = "#005fa6", middle = "#1294cf", low = "#8fb9c4", glow = "#ffe6ac", spread = 0.35, lit = "#d5d3c8", dark = "#75899b", warm = "#ffe2a4", haze = "#63756f",
		above = Vector3(0.285, 0.350, 0.380), below = Vector3(0.155, 0.270, 0.320), sun = "#ffdba8", power = 1.35, under = Vector3(0.090, 0.430, 0.456), sea = Vector3.ONE, shoal = Vector3.ONE, mirror = 1.0, teal = 0.45},
	18.0: {top = "#1c5497", middle = "#6397bc", low = "#f6cd92", glow = "#ffc05a", spread = 0.70, lit = "#ffd9a8", dark = "#646c8a", warm = "#ffb44c", haze = "#98887c",
		above = Vector3(0.240, 0.265, 0.310), below = Vector3(0.150, 0.205, 0.250), sun = "#ffbe74", power = 1.35, under = Vector3(0.070, 0.330, 0.360), sea = Vector3(0.95, 0.98, 1.10), shoal = Vector3(0.95, 0.98, 1.0), mirror = 1.0, teal = 0.25},
	18.5: {top = "#1f3878", middle = "#6c62a0", low = "#f39a5e", glow = "#ff9430", spread = 0.90, lit = "#f59a78", dark = "#51466f", warm = "#ff8a2c", haze = "#7d5a60",
		above = Vector3(0.175, 0.170, 0.250), below = Vector3(0.105, 0.125, 0.185), sun = "#ff9246", power = 1.30, under = Vector3(0.050, 0.220, 0.265), sea = Vector3(0.85, 0.95, 1.40), shoal = Vector3(0.85, 0.95, 1.12), mirror = 0.95, teal = 0.05},
	18.95: {top = "#14245a", middle = "#46407c", low = "#c4626a", glow = "#ff7a40", spread = 0.95, lit = "#a65f8c", dark = "#2e2a54", warm = "#ff7044", haze = "#4a3a54",
		above = Vector3(0.105, 0.100, 0.175), below = Vector3(0.060, 0.070, 0.120), sun = "#ff6a30", power = 0.0, under = Vector3(0.028, 0.130, 0.175), sea = Vector3(0.80, 0.98, 1.45), shoal = Vector3(0.85, 0.97, 1.12), mirror = 0.85, teal = 0.12},
	19.5: {top = "#0b1738", middle = "#1d2e5c", low = "#5a4a76", glow = "#a34f66", spread = 0.9, lit = "#56507e", dark = "#1a1f40", warm = "#a05070", haze = "#2a2c48",
		above = Vector3(0.048, 0.058, 0.108), below = Vector3(0.026, 0.036, 0.070), sun = "#000000", power = 0.0, under = Vector3(0.012, 0.070, 0.105), sea = Vector3(1.1, 1.0, 1.1), shoal = Vector3(1.0, 1.0, 1.05), mirror = 0.95, teal = 0.12},
	20.3: {top = "#060d22", middle = "#0c1d3e", low = "#1f3d5c", glow = "#33405e", spread = 0.4, lit = "#34507a", dark = "#0d1832", warm = "#3a4c74", haze = "#12283e",
		above = Vector3(0.026, 0.042, 0.082), below = Vector3(0.013, 0.025, 0.053), sun = "#000000", power = 0.0, under = Vector3(0.007, 0.048, 0.078), sea = Vector3(0.9, 1.0, 1.15), shoal = Vector3(0.9, 1.0, 1.1), mirror = 0.9, teal = 0.25},
}
const MOONLIGHT := Vector3(0.105, 0.165, 0.260)

## How a storm paints the world once it is overhead, by day and by night. "low" is the pale band under the edge of its cloud.
const STORM_DAY := {top = "#0d1518", middle = "#202d31", low = "#cfd08c", glow = "#e9e2a6", lit = "#64767a", dark = "#080d10", warm = "#a7aa78", haze = "#6b7965",
	above = Vector3(0.198, 0.248, 0.244), below = Vector3(0.056, 0.086, 0.092), under = Vector3(0.030, 0.150, 0.165), sea = Vector3(0.45, 0.84, 0.80), shoal = Vector3(0.70, 0.92, 0.86), mirror = 0.80, teal = 0.25}
const STORM_NIGHT := {top = "#04070b", middle = "#0a1219", low = "#2d4248", glow = "#33474c", lit = "#1b2833", dark = "#020406", warm = "#33474c", haze = "#14222a",
	above = Vector3(0.024, 0.037, 0.058), below = Vector3(0.009, 0.017, 0.029), under = Vector3(0.006, 0.038, 0.058), sea = Vector3(0.75, 1.0, 1.05), shoal = Vector3(0.8, 0.95, 1.0), mirror = 0.9, teal = 0.25}
## The light in the last minutes before it, when the sun comes in under the cloud from far away.
const STRANGE := {top = "#365a5e", middle = "#8aa67e", low = "#efe39a", glow = "#fff3ae", lit = "#e6dfa6", dark = "#5c6f60", warm = "#fbeaa0", haze = "#b2b483",
	above = Vector3(0.330, 0.372, 0.250), below = Vector3(0.130, 0.190, 0.130), under = Vector3(0.060, 0.300, 0.270), sea = Vector3(0.75, 1.05, 0.85), shoal = Vector3(0.90, 1.05, 0.85), mirror = 1.0, teal = 0.35}
const STORM_AIR := 0.0030 ## how much thicker the air is in the middle of one
const CLOUD_FOOT := 170.0 ## metres. How high the underside of its cloud hangs
const HARD_LIGHT := 0.075 ## seconds that a close bolt throws shadows

## How far each bank of clouds has grown: hour, evening clouds, fair weather clouds.
const GROWN := [[0.0, 0.0, 0.74], [3.6, 0.0, 0.62], [4.8, 0.62, 0.25], [5.4, 0.92, 0.0], [6.2, 0.82, 0.0], [7.0, 0.62, 0.15], [8.6, 0.0, 0.70], [10.5, 0.0, 0.95], [15.2, 0.0, 1.0],
	[16.0, 0.62, 0.45], [16.7, 1.0, 0.0], [18.9, 1.0, 0.0], [19.7, 0.72, 0.15], [20.6, 0.0, 0.66], [24.0, 0.0, 0.74]]

var hour := START ## 0 to 24
var day := 1 ## days since you set out
var daylight := 1.0 ## 0 in the dead of night, 1 by day
var wind := Vector2(5.0, 2.1) ## where it blows to, in metres a second
var rain := 0.0 ## 0 to 1
var wet := 0.0 ## 0 is dry timber and 1 is soaked through
var gale := 0.0 ## 0 to 1, how much it blows more than usual
var squall_near := 0.0 ## 0 when there is no squall about, 1 when it is right over you
var storm := 0.0 ## how hard a storm is right here, 0 to 1
var storm_in := INF ## seconds until one breaks. 0 while it lasts, and INF when there is none
var eerie := 0.0 ## 0 to 1, how strange the light is in the last minute before one
var held := false ## the clock and the weather stand still, for tests and pictures

var _gone := Vector2.ZERO # how far the gusts have travelled
var _clock := 0.0
var _first := true # the first evening
var _rows: Array[Dictionary] = []
var _storm_day := {}
var _storm_night := {}
var _strange := {}
var _sun: DirectionalLight3D
var _above: Environment
var _below: Environment
var _depths: Dictionary[int, Environment] = {} # the haze under water for each pair of eyes, because it is darker further down
var _screen := false # the browser version
var _stamp := 0.0
var _until_stamp := 0.0
var _was_night := false
var _squall := Vector2.ZERO # where the middle of it is
var _squall_way := Vector2.RIGHT # and where it is going
var _squall_hard := 0.0
var _squall_on := false
var _squall_leaves := false # it has gone past
var _next_squall := 24.0 + 24.0 + 10.5 # in hours since the first midnight. The first one comes on the morning after the first night
var _bow := 0.0
var _bow_due := true
var _until_bolt := 8.0
var _since_bolt := 99.0
var _bolt_stays := false # for a picture
var _bolt_way := 0.0
var _bolt_shape := 0.0
var _deep := Vector3.ZERO # the colour of the haze under water, near the top
var _over := 0.0 # how much of the light the squall's cloud takes
var _wide := SQUALL_WIDE # how far the rain reaches from the middle of whatever is about
var _storm_on := false # from the first sight of it until the sea is calm again
var _storm_t := 0.0 # seconds since it broke. Before that it is less than 0
var _storm_lasts := 240.0
var _storm_way := Vector2.RIGHT
var _storm_told := 0 # which of its three signals have been sent
var _wall := 0.0 # how far its cloud has come up over the horizon, 0 to 1
var _next_storm := INF # in hours since the first midnight. None come by themselves before somebody has raised a sail
var _fair_wind := Vector2(5.0, 2.1) # what it would blow without the storm
var _bolt_far := 1000.0
var _washed := 0.0 # how clean the sky is after a storm


func _init() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_priority = -900 # after the sea, before anything that asks how bright it is
	for h: float in LOOK:
		var row := {h = h}
		for part: String in LOOK[h]:
			var v: Variant = LOOK[h][part]
			row[part] = _plain(Color(v as String)) if v is String else v
		_rows.append(row)
	for pair: Array in [[STORM_DAY, _storm_day], [STORM_NIGHT, _storm_night], [STRANGE, _strange]]:
		for part: String in pair[0]:
			var v: Variant = pair[0][part]
			pair[1][part] = _plain(Color(v as String)) if v is String else v


func _ready() -> void:
	add_to_group(&"kept")
	held = get_tree().get_script() != null # tests and pictures run from a script of their own
	_screen = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	_paint()


## The world hands over its light and its air when it starts.
func look_after(sun: DirectionalLight3D, above: Environment, below: Environment) -> void:
	_sun = sun
	_above = above
	_below = below
	_sun.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _screen:
		_above.fog_aerial_perspective = 0.0 # the browser version can't do it
	_until_stamp = 0.0
	_paint()


# ---------------------------------------------------------------- what others ask

func is_night() -> bool:
	return hour >= DUSK or hour < DAWN


## The wind at one spot, gusts and all, in metres a second.
func wind_at(x: float, z: float) -> Vector2:
	return wind * (0.72 + 0.62 * gust_at(x, z))


## 0 between gusts and 1 in the middle of one. The sea is darker there. shaders/wind.gdshaderinc works out the same.
func gust_at(x: float, z: float) -> float:
	var qx := x - _gone.x
	var qz := z - _gone.y
	var a := sin(qx * 0.041 + qz * 0.017 + 1.3 * sin(qz * 0.023)) * sin(qz * 0.037 - qx * 0.013 + 1.7 * sin(qx * 0.019))
	var b := sin(qx * 0.093 - qz * 0.071 + 2.0 * sin(qz * 0.031 + 1.0))
	return smoothstep(0.05, 0.75, a * 0.8 + b * 0.35)


## How hard it is raining at one spot, 0 to 1. A roof makes no difference here. See Rain.is_covered for that.
func rain_at(x: float, z: float) -> float:
	if not _squall_on:
		return 0.0
	return _squall_hard * (1.0 - smoothstep(_wide * 0.7, _wide, _squall.distance_to(Vector2(x, z))))


## The water round one pair of eyes. Everyone has their own, because it gets darker and bluer further down.
func below_for(eyes: Camera3D) -> Environment:
	var id := eyes.get_instance_id()
	if not _depths.has(id):
		for old: int in _depths.keys():
			if not is_instance_id_valid(old):
				_depths.erase(old)
		_depths[id] = _below.duplicate() as Environment
	var down := minf(eyes.global_position.y + 1.5, 0.0)
	var deep := _deep * Vector3(pow(2.0, down * 0.12), pow(2.0, down * 0.045), pow(2.0, down * 0.015)) # the same as ink_deep in shaders/ink.gdshaderinc
	var air := _depths[id]
	air.background_color = _shown(deep)
	air.fog_light_color = _shown(deep)
	air.ambient_light_color = _below.ambient_light_color
	return air


## Where the squall is, for anyone who wants to point at it, or Vector2.INF if there is none.
func squall_at() -> Vector2:
	return _squall if _squall_on else Vector2.INF


## Weather nobody goes out in by choice.
func is_foul() -> bool:
	return rain > 0.35 or squall_near > 0.4 or storm > 0.05 or storm_in < 75.0 or Sea.swell > 0.3 or Sea.roughness > ROUGH * 0.87


## Brings a storm: it breaks over the crew in so many seconds, wherever they are by then, and lasts for so many.
## If there is one already, that one hurries up or goes on for longer. "towards" is the way they have to go in it, so that it
## doesn't blow in their faces all the way.
func bring_storm(in_seconds := 120.0, lasts := 240.0, towards := Vector2.ZERO) -> void:
	in_seconds = maxf(in_seconds, 0.0)
	lasts = maxf(lasts, 40.0)
	if _storm_on and _storm_t < _storm_lasts:
		if _storm_t < 0.0:
			_storm_t = maxf(_storm_t, -in_seconds)
			_storm_lasts = maxf(_storm_lasts, lasts)
		else:
			_storm_lasts = maxf(_storm_lasts, _storm_t + lasts)
		return
	_storm_on = true
	_storm_t = -in_seconds
	_storm_lasts = lasts
	_storm_told = 0
	_wall = minf(squall_near, 0.6) if _squall_on else 0.0
	_squall_on = true
	_squall_leaves = false
	_storm_way = _fair_wind.normalized() if _fair_wind.length() > 0.1 else Vector2.RIGHT
	if towards.length() > 0.1:
		_storm_way = towards
	_storm_way = Vector2.from_angle(_near(_storm_way.angle(), -0.5, 0.9)) # near enough to the way its waves run
	_squall_way = _storm_way
	_bow_due = true
	_until_bolt = 6.0
	_run_storm(0.0)


## The angle between these two that is closest to this one.
static func _near(angle: float, from: float, to: float) -> float:
	var middle := (from + to) / 2.0
	return middle + clampf(angle_difference(middle, angle), from - middle, to - middle)


## Which way the storm goes, x and z. It comes from the other side.
func storm_way() -> Vector2:
	return _storm_way


## Lets it blow itself out within a minute, if there is one.
func end_storm() -> void:
	if _storm_on:
		if _storm_t < 0.0:
			_storm_t = 0.0
		_storm_lasts = minf(_storm_lasts, _storm_t + 15.0)


## Somebody has raised a sail for the first time. From now on storms come by themselves, now and then.
func has_sailed() -> void:
	if _next_storm == INF:
		_next_storm = day * 24.0 + hour + randf_range(FIRST_STORM.x, FIRST_STORM.y)


## For sleeping. Time goes on to this hour, today or tomorrow.
func skip_to(new_hour: float) -> void:
	new_hour = fposmod(new_hour, 24.0)
	if new_hour <= hour:
		day += 1
	_first = false
	hour = new_hour
	if _storm_on: # it has blown over in the meantime
		_storm_t = _storm_lasts + STORM_CLEARS
		_run_storm(0.0)
	_until_stamp = 0.0
	_paint()
	_tell()


## For pictures: stand still at this hour, or in this much rain or wind. See workshop/shoot.gd.
func pose(what: String, how: String) -> void:
	held = true
	match what:
		"hour":
			hour = fposmod(float(how), 24.0)
		"wind":
			var v := how.split_floats(",")
			wind = Vector2(v[0], v[1])
		"rain": # right over you
			_squall_on = float(how) > 0.0
			_squall_hard = float(how)
			_squall = _here()
			wet = minf(float(how) * 1.5, 1.0)
		"squall": # squall:500,30  is 500 m off and 30 degrees to the right of -z
			var v := how.split_floats(",")
			_squall_on = true
			_squall_hard = 1.0
			var to := _level(v[1]) * v[0]
			_squall = _here() + Vector2(to.x, to.z)
		"storm": # storm:-60  is a minute before it breaks, storm:60 a minute after that, and storm:240,240 the end of one that lasts 240 seconds
			var v := how.split_floats(",")
			_storm_on = false
			_fair_wind = wind
			bring_storm(0.0, v[1] if v.size() > 1 else 240.0)
			_storm_told = 3
			_wall = 1.0
			_storm_t = v[0]
			_run_storm(0.0, true)
			wet = smoothstep(0.0, 20.0, _storm_t)
			_since_bolt = 99.0
		"bolt": # a flash, this way. bolt:40,300,0.08,0.6  is 300 m off, 0.08 s after it struck and of the shape 0.6
			var v := how.split_floats(",")
			_bolt_way = deg_to_rad(v[0])
			_bolt_far = v[1] if v.size() > 1 else 300.0
			_since_bolt = v[2] if v.size() > 2 else 0.02
			_bolt_shape = v[3] if v.size() > 3 else 0.37
			_bolt_stays = true
		"bow":
			_bow = float(how)
	_squalls(0.0)
	_until_stamp = 0.0
	_paint()


func pack() -> Dictionary:
	var d := {"hour": snappedf(hour, 0.01), "day": day, "first": _first, "wind": snappedf(_clock, 1.0), "squall": snappedf(_next_squall, 0.1)}
	if _next_storm != INF:
		d.next_storm = snappedf(_next_storm, 0.1)
	if _storm_on:
		d.storm = {"at": snappedf(_storm_t, 0.1), "lasts": snappedf(_storm_lasts, 0.1), "way": snappedf(_storm_way.angle(), 0.01), "told": _storm_told}
	return d


func unpack(d: Dictionary) -> void:
	hour = _number(d, "hour", START, 0.0, 23.99)
	day = roundi(_number(d, "day", 1.0, 1.0, 99999.0))
	_clock = _number(d, "wind", 0.0, 0.0, 1.0e7)
	_first = d.get("first") is bool and d.first if d.has("first") else d.is_empty()
	var now := day * 24.0 + hour
	_next_squall = _number(d, "squall", now + 17.5, now + 1.0, now + SQUALLS.y)
	_squall_on = false
	_squall_hard = 0.0
	wet = 0.0
	_bow = 0.0
	_was_night = is_night()
	_until_stamp = 0.0
	_next_storm = _number(d, "next_storm", INF, now + 0.5, now + STORMS.y)
	_take_up_storm(d.get("storm") if d.get("storm") is Dictionary else {})
	_blow(0.0)
	_paint()


## Carries on in the middle of the storm there was when the game was saved, or in fair weather.
func _take_up_storm(d: Dictionary) -> void:
	_storm_on = false
	_wide = SQUALL_WIDE
	storm = 0.0
	storm_in = INF
	eerie = 0.0
	gale = 0.0
	_over = 0.0
	_washed = 0.0
	Sea.swell = 0.0
	Sea.roughness = 1.0
	if d.is_empty():
		return
	_storm_lasts = _number(d, "lasts", 240.0, 40.0, 1200.0)
	_storm_t = _number(d, "at", 0.0, -900.0, _storm_lasts + STORM_CLEARS)
	_storm_way = Vector2.from_angle(_number(d, "way", 0.4, -PI, PI))
	_storm_told = roundi(_number(d, "told", 0.0, 0.0, 3.0))
	_squall_way = _storm_way
	_storm_on = true
	_squall_on = true
	_wall = 1.0
	_run_storm(0.0, true)
	wet = smoothstep(0.0, 20.0, _storm_t)


func _number(d: Dictionary, part: String, usual: float, low: float, high: float) -> float:
	var v: Variant = d.get(part)
	return clampf(float(v), low, high) if (v is float or v is int) and is_finite(float(v)) else usual


# ---------------------------------------------------------------- time goes by

func _process(delta: float) -> void:
	if not _bolt_stays:
		_since_bolt += delta
	if _storm_on and held: # one that was asked for goes on, even in a test where the clock stands still
		_run_storm(delta)
		wind = _stormy(_fair_wind)
		_gone += wind * delta * 1.15
	if not held:
		_clock += delta
		if _storm_on:
			_run_storm(delta)
		_blow(delta)
		_squalls(delta)
		var pace := 60.0
		for p: Array in PACE:
			if hour >= p[0]:
				pace = p[1]
		hour += delta / pace * (FIRST_EVENING if _first else 1.0)
		if hour >= 24.0:
			hour -= 24.0
			day += 1
		if hour >= DUSK or hour < START - 0.01:
			_first = false
		_tell()
	if not _storm_on:
		_washed = move_toward(_washed, 0.0, delta / 260.0)
	_until_stamp -= delta
	_paint()


func _tell() -> void:
	if is_night() != _was_night:
		_was_night = is_night()
		if _was_night:
			dusk.emit()
		else:
			dawn.emit()


func _blow(delta: float) -> void:
	var t := _clock
	var way := 0.40 + 0.55 * sin(t * 0.0089) + 0.35 * sin(t * 0.0213 + 0.4) * cos(t * 0.0031)
	var strength := 5.4 + 1.6 * sin(t * 0.0127 + 0.2) + 0.8 * sin(t * 0.031)
	wind = Vector2.from_angle(way) * clampf(strength, 3.0, 8.0)
	_fair_wind = wind
	if _storm_on:
		wind = _stormy(wind)
	elif gale > 0.0: # it blows out of the squall, and harder
		wind = wind.lerp(_squall_way * (6.5 + 5.5 * gale), minf(gale * 1.4, 1.0))
	_gone += wind * delta * 1.15


# ---------------------------------------------------------------- squalls

## Where the crew is: at their ship, or wherever the first of them is.
func _here() -> Vector2:
	for group: StringName in [&"ships", &"players"]:
		var n := get_tree().get_first_node_in_group(group) as Node3D
		if n:
			return Vector2(n.global_position.x, n.global_position.z)
	return Vector2.ZERO


## Brings a squall up over the horizon, over the crew and away.
func _squalls(delta: float) -> void:
	if _storm_on:
		return
	var here := _here()
	if not held:
		if day * 24.0 + hour > _next_storm:
			_next_storm = day * 24.0 + hour + (randf_range(STORMS.x, STORMS.y) if _is_fair_for_a_storm() else 1.5)
			if _next_storm > day * 24.0 + hour + 2.0:
				bring_storm(STORM_WARNS, randf_range(150.0, 230.0))
				return
		if not _squall_on and day * 24.0 + hour > _next_squall:
			_squall_on = true
			_squall_leaves = false
			_squall_hard = 0.0
			_squall_way = wind.normalized()
			_squall = here - _squall_way * SQUALL_FAR + _squall_way.orthogonal() * randf_range(-60.0, 60.0)
			_bow_due = randf() < 0.7
			_until_bolt = 12.0
		if _squall_on:
			_squall += _squall_way * SQUALL_PACE * delta
			var past := (_squall - here).dot(_squall_way)
			_squall_leaves = past > 0.0
			_squall_hard = move_toward(_squall_hard, 0.0 if past > SQUALL_FAR * 0.8 else 1.0, delta / 24.0)
			if past > SQUALL_FAR * 0.8 and _squall_hard <= 0.0:
				_squall_on = false
				_next_squall = day * 24.0 + hour + randf_range(SQUALLS.x, SQUALLS.y)
			_until_bolt -= delta
			if _until_bolt <= 0.0:
				_strike(here)
	var far := here.distance_to(_squall) if _squall_on else 1.0e6
	squall_near = (1.0 - smoothstep(SQUALL_WIDE, SQUALL_FAR * 1.3, far)) * minf(_squall_hard * 2.0, 1.0)
	_over = (1.0 - smoothstep(SQUALL_WIDE * 0.75, SQUALL_WIDE * 2.3, far)) * _squall_hard
	rain = rain_at(here.x, here.y)
	if held:
		return
	gale = (1.0 - smoothstep(SQUALL_WIDE * 0.8, SQUALL_WIDE * (2.0 if _squall_leaves else 3.0), far)) * _squall_hard
	wet = clampf(wet + (rain * 0.20 if rain > 0.02 else -0.010) * delta, 0.0, 1.0)
	Sea.roughness = move_toward(Sea.roughness, lerpf(1.0, ROUGH, maxf(_over, gale * 0.7)), delta * 0.022)
	var up := sun_way(hour).y
	var bow := 1.0 if _squall_on and _squall_leaves and _bow_due and rain < 0.2 and far < SQUALL_WIDE * 4.0 and up > 0.03 and up < 0.60 else 0.0
	_bow = move_toward(_bow, bow, delta / 9.0)


## Lightning somewhere in the squall, and thunder once the sound gets here.
func _strike(here: Vector2) -> void:
	var to := _squall - here
	var far := to.length()
	_until_bolt = randf_range(5.0, 17.0)
	if _squall_hard < 0.5:
		return
	_bolt_way = atan2(to.x, -to.y) + randf_range(-0.42, 0.42) if far > SQUALL_WIDE * 0.6 else randf_range(-PI, PI)
	_bolt_shape = randf()
	_since_bolt = 0.0
	var way := Vector3(sin(_bolt_way), 0.35, -cos(_bolt_way))
	var loud := lerpf(-4.0, -20.0, clampf(far / SQUALL_FAR, 0.0, 1.0))
	get_tree().create_timer(clampf(far / 340.0 + 0.3, 0.3, 4.0), false).timeout.connect(func() -> void:
		var there := _here()
		WorldSounds.play_at(&"thunder", Vector3(there.x, 3.0, there.y) + way * 9.0, loud, randf_range(0.8, 1.05)))


# ---------------------------------------------------------------- storms

## Is anybody fit to meet one just now?
func _is_fair_for_a_storm() -> bool:
	if day < 3 or _squall_on:
		return false
	for n in get_tree().get_nodes_in_group(&"wants_no_storm"): # something that brings its own, or can't do with one
		if n.has_method(&"wants_no_storm") and n.call(&"wants_no_storm"):
			return false
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		if not who.controls.asleep and who.needs.health > 45.0 and who.mode != Player.Mode.DOWN:
			return true
	return false


## One step in the life of a storm. "at_once" jumps to how it is at this moment, for pictures and for carrying on a saved game.
func _run_storm(delta: float, at_once := false) -> void:
	_storm_t += delta
	var t := _storm_t
	var left := _storm_lasts - t # seconds until its rain begins to give out
	var here := _here()
	storm = smoothstep(0.0, 16.0, t) * smoothstep(-16.0, 14.0, left)
	storm_in = maxf(-t, 0.0) if left > -16.0 else INF
	if _storm_told < 1:
		_storm_told = 1
		storm_coming.emit()
	if _storm_told < 2 and t >= 0.0:
		_storm_told = 2
		storm_here.emit()
	if _storm_told < 3 and left <= -16.0:
		_storm_told = 3
		storm_over.emit()
	if left < -STORM_CLEARS:
		_storm_on = false
		_squall_on = false
		_squall_hard = 0.0
		_wide = SQUALL_WIDE
		_over = 0.0
		eerie = 0.0
		storm = 0.0
		Sea.swell = 0.0
		if not held:
			_next_squall = maxf(_next_squall, day * 24.0 + hour + SQUALLS.x * 0.5)
		return
	_wide = STORM_WIDE
	_wall = 1.0 if at_once else move_toward(_wall, 1.0, delta / STORM_SHOWS)
	_squall_hard = smoothstep(0.0, 1.0, _wall)
	# The edge of its rain comes on at a steady pace, passes over, and the other edge follows when its time is up.
	var edge := STORM_WIDE * 0.985
	var along := minf(-edge + (t * STORM_PACE if t < 0.0 else t * 12.0), STORM_WIDE * -0.35)
	var pace := maxf(5.6, edge * 2.0 / (_storm_lasts + 14.0)) # a short one passes over faster, or its far edge would be here before it breaks
	along = maxf(along, edge - pace * (left + 14.0) if left > -14.0 else edge - 11.0 * (left + 14.0))
	_squall = here + _storm_way * along
	_squall_leaves = left < 20.0
	squall_near = maxf(smoothstep(-150.0, -20.0, t) * smoothstep(-STORM_CLEARS, -30.0, left) * _squall_hard, 0.02)
	_over = smoothstep(-75.0, 9.0, t) * smoothstep(-50.0, 10.0, left)
	eerie = smoothstep(-130.0, -45.0, t) * (1.0 - smoothstep(0.0, 20.0, t))
	gale = maxf(smoothstep(-22.0, -10.0, t) * 0.45, smoothstep(-6.0, 12.0, t)) * smoothstep(-45.0, 15.0, left)
	rain = rain_at(here.x, here.y)
	wet = clampf(wet + (rain * 0.20 if rain > 0.02 else -0.010) * delta, 0.0, 1.0)
	_washed = smoothstep(10.0, -40.0, left)
	var swell := smoothstep(-85.0, 35.0, t) * smoothstep(-STORM_CLEARS, 15.0, left)
	Sea.swell = swell if at_once else move_toward(Sea.swell, swell, delta * 0.03)
	Sea.roughness = 1.0 if at_once else move_toward(Sea.roughness, 1.0, delta * 0.03)
	var up := sun_way(hour).y
	var bow := 1.0 if _squall_leaves and rain < 0.2 and left > -95.0 and up > 0.03 and up < 0.60 else 0.0
	_bow = move_toward(_bow, bow, delta / 9.0)
	_until_bolt -= delta
	if _until_bolt <= 0.0 and t > -70.0 and left > -40.0:
		_strike_storm()


## What a storm makes of the wind: first it drops, then come a few cold gusts, and then all of it.
func _stormy(fair: Vector2) -> Vector2:
	var lull := smoothstep(-80.0, -45.0, _storm_t) * (1.0 - smoothstep(-16.0, 0.0, _storm_t))
	return (fair * (1.0 - 0.65 * lull)).lerp(_storm_way * (8.0 + (STORM_WIND - 8.0) * gale), minf(gale * 1.4, 1.0))


## Lightning anywhere round the crew: far off before it breaks, and close once it is over them.
func _strike_storm() -> void:
	_until_bolt = lerpf(randf_range(9.0, 16.0), randf_range(3.5, 11.0), storm)
	var close := storm * randf()
	_bolt_far = lerpf(randf_range(1100.0, 2600.0), randf_range(170.0, 700.0), close)
	var front := atan2(-_storm_way.x, _storm_way.y) * (1.0 if _storm_t < _storm_lasts else -1.0)
	_bolt_way = randf_range(-PI, PI) if storm > 0.5 else front + randf_range(-0.7, 0.7)
	_bolt_shape = randf()
	_since_bolt = 0.0
	_thunder()


## Sound takes three seconds for a kilometre.
func _thunder() -> void:
	var far := _bolt_far
	var way := Vector3(sin(_bolt_way), 0.35, -cos(_bolt_way))
	get_tree().create_timer(maxf(far / 340.0, 0.25), false).timeout.connect(func() -> void:
		var there := _here()
		var kind := &"thunder_near" if far < 650.0 else &"thunder_far"
		if WorldSounds.versions(kind) == 0:
			kind = &"thunder"
		WorldSounds.play_at(kind, Vector3(there.x, 3.0, there.y) + way * 9.0, lerpf(0.0, -17.0, clampf((far - 200.0) / 2200.0, 0.0, 1.0)), randf_range(0.82, 1.05)))


## How bright the flash is just now. It flickers twice.
func _flash() -> float:
	var t := _since_bolt
	return maxf(exp(-t * 11.0), 0.7 * exp(-absf(t - 0.17) * 16.0)) if t < 0.8 else 0.0


## For a blink a bolt close by is the only light there is, and everything throws a black shadow away from it.
func _is_hard_light() -> bool:
	return storm > 0.4 and _since_bolt < HARD_LIGHT and _bolt_far < 750.0 and fmod(_bolt_shape * 0.999 * 7.0, 1.0) >= 0.34 # not one behind the cloud


# ---------------------------------------------------------------- light

## Where the sun is at an hour. It goes down almost straight, the way it does near the equator.
static func sun_way(at: float) -> Vector3:
	var a := PI * (at - SUNRISE) / (SUNSET - SUNRISE) # half a turn from one horizon to the other
	if at < SUNRISE - 4.0 or at > SUNSET + 4.0: # deep under the world, where nobody sees how it gets back to the other side
		a = -PI * 0.5
	var west := _level(SUN_SETS_AT)
	var side := _level(SUN_SETS_AT + 90.0)
	var lean := deg_to_rad(NOON_LEAN) * smoothstep(0.39, 1.0, sin(a))
	return (west * -cos(a) + (Vector3.UP * cos(lean) + side * sin(lean)) * sin(a)).normalized()


static func moon_way(at: float) -> Vector3:
	var gone := fposmod(at - MOONRISE, 24.0)
	var long := fposmod(MOONSET - MOONRISE, 24.0)
	var a := PI * gone / long
	if gone > long + 1.5:
		a = -PI * 0.5
	var high := deg_to_rad(MOON_HIGH)
	return (_level(SUN_SETS_AT) * -cos(a) + (Vector3.UP * sin(high) - _level(SUN_SETS_AT + 90.0) * cos(high)) * sin(a)).normalized()


static func _level(degrees: float) -> Vector3:
	var a := deg_to_rad(degrees)
	return Vector3(sin(a), 0.0, -cos(a))


static func _plain(c: Color) -> Vector3:
	c = c.srgb_to_linear()
	return Vector3(c.r, c.g, c.b)


static func _shown(v: Vector3) -> Color:
	return Color(v.x, v.y, v.z).linear_to_srgb()


## Everything to do with colour at this hour.
func _look() -> Dictionary:
	var from := _rows[-1]
	var to := _rows[0]
	var gap := 24.0
	for i in _rows.size():
		if hour >= _rows[i].h:
			from = _rows[i]
			to = _rows[(i + 1) % _rows.size()]
	gap = fposmod((to.h as float) - (from.h as float), 24.0)
	var t := clampf((hour - (from.h as float)) / maxf(gap, 0.001), 0.0, 1.0)
	var now := {}
	for part: String in from:
		now[part] = lerp(from[part], to[part], t)
	return now


func _paint() -> void:
	var now := _look()
	var sun_at := sun_way(hour)
	var moon_at := moon_way(hour)
	var golden := smoothstep(15.6, 16.6, hour) * (1.0 - smoothstep(17.3, 18.2, hour)) # near enough to the hour it all starts
	var first := smoothstep(16.5, 16.95, hour) * (1.0 - smoothstep(17.05, 17.85, hour))
	var dark := 1.0 - smoothstep(-0.22, 0.02, sun_at.y)
	daylight = smoothstep(-0.12, 0.16, sun_at.y)

	# One light does for both the sun and the moon. While it is weakest it swings over the top from one to the other.
	var by_sun := smoothstep(-0.03, 0.05, sun_at.y)
	var by_moon := smoothstep(0.02, 0.10, moon_at.y) * (1.0 - by_sun)
	var way := (Vector3.UP * maxf(1.0 - by_sun - by_moon, 0.0) + sun_at * by_sun + moon_at * by_moon).normalized()
	var sun_light: Vector3 = (now.sun as Vector3) * (now.power as float) * smoothstep(0.0, 0.05, sun_at.y)
	sun_light += MOONLIGHT * smoothstep(0.08, 0.30, moon_at.y) * dark * by_moon
	var above: Vector3 = now.above
	var below: Vector3 = now.below
	var flash := _flash()
	if _storm_on:
		sun_light *= Vector3.ONE.lerp(Vector3(0.92, 0.84, 0.46), _paint_storm(now)) * (1.0 - 0.97 * smoothstep(0.0, 0.8, _over))
		above = now.above
		below = now.below
	elif _over > 0.0: # a heavy cloud takes the sun and most of the colour
		sun_light *= 1.0 - 0.94 * _over
		above = above.lerp(Vector3(0.62, 0.70, 0.74) * above.dot(Vector3(0.3, 0.5, 0.2)), _over)
		below = below.lerp(Vector3(0.66, 0.74, 0.78) * below.dot(Vector3(0.3, 0.5, 0.2)), _over)
		now.haze = (now.haze as Vector3).lerp(above * 0.95, _over)
		now.under = (now.under as Vector3) * (1.0 - 0.45 * _over)
	if _washed > 0.0 and _over < 1.0: # the air is clean after it, and every colour deeper
		var clean := _washed * (1.0 - _over) * daylight
		now.top = (now.top as Vector3) * Vector3.ONE.lerp(Vector3(0.62, 0.80, 0.98), clean)
		now.middle = (now.middle as Vector3) * Vector3.ONE.lerp(Vector3(0.70, 0.94, 1.08), clean)
		now.haze = (now.haze as Vector3).lerp((now.middle as Vector3) * 0.92, 0.5 * clean)
		sun_light *= 1.0 + 0.10 * clean
	if flash > 0.0 and squall_near > 0.0:
		if _is_hard_light():
			above *= 0.35
			below *= 0.15
			way = Vector3(sin(_bolt_way) * 0.88, 0.46, -cos(_bolt_way) * 0.88)
			sun_light = Vector3(1.55, 1.75, 2.05)
		else:
			above += Vector3(0.20, 0.25, 0.34) * flash * squall_near
	var up := above + sun_light * 0.62 # what a level sea gets
	if _screen and golden > 0.0:
		var soft := above + _power(sun_light, 2.2) * 0.6976 * 0.62
		up = up.lerp(_power(soft, 1.0 / 2.2), golden)

	_send(&"sun_direction", way)
	_send(&"light_above", above)
	_send(&"light_below", below)
	_send(&"light_under", now.under)
	_send(&"light_sun", sun_light)
	_send(&"night", Vector4(dark, dark * dark, wet, flash * squall_near))
	_send(&"flat_light", golden)
	_send(&"sun_at", sun_at)
	_send(&"moon_at", moon_at)
	_send(&"sky_top", now.top)
	_send(&"sky_middle", now.middle)
	_send(&"sky_low", now.low)
	_send(&"sky_glow", _four(now.glow, now.spread))
	_send(&"sky_haze", now.haze)
	_send(&"cloud_lit", now.lit)
	_send(&"cloud_dark", now.dark)
	_send(&"cloud_glow", _four(now.warm, lerpf(0.35, 1.0, smoothstep(-0.16, 0.0, sun_at.y))))
	var grown := _grown() * (1.0 - 0.75 * _washed) * (1.0 - 0.9 * _over * float(_storm_on))
	_send(&"cloud_grow", Vector4(grown.x, grown.y, 0.0, first))
	var gone := fposmod(hour - START + 12.0, 24.0) - 12.0
	_send(&"cloud_turn", Vector4(SKY_TURN + DRIFT * gone, 0.34 + DRIFT * gone, 0.1 + DRIFT * 3.0 * gone, hour * TAU / 24.0))
	_send_storm(flash)
	_send(&"sea_tint", now.sea)
	_send(&"sea_shoal", now.shoal)
	var mirror := (Vector3.ONE * (now.mirror as float)).lerp(up, golden)
	_send(&"sea_mirror", _four(mirror, now.teal))
	var glint := (sun_light * 1.05).lerp(up * Vector3(1.2, 0.685, 0.205), golden) if by_moon <= 0.0 else sun_light * 3.4
	_send(&"sea_glint", _four(glint, smoothstep(0.0, 0.05, maxf(sun_light.x, sun_light.z))))
	_send(&"wind", Vector4(wind.x, wind.y, _gone.x, _gone.y))
	if _sun:
		_light_the_world(now, way, sun_light, golden)


## The squall as the sky sees it: which way, how high it stands and how much of the horizon it takes up.
func _send_storm(flash: float) -> void:
	_send(&"foul", Vector4(storm, Sea.swell, STORM_AIR * storm, eerie))
	if not _storm_on:
		_send(&"wall", Vector4(0.0, 0.0, 0.0, _washed))
	if not _squall_on:
		_send(&"storm_at", Vector4.ZERO)
		_send(&"squall", Vector4.ZERO)
		_send(&"bolt", Vector4(0.0, 0.0, 0.0, _bow))
		return
	if _storm_on:
		_send_big_storm(flash)
		return
	var to := _squall - _here()
	var far := maxf(to.length(), 0.1)
	var on_top := 1.0 - smoothstep(SQUALL_WIDE * 0.6, SQUALL_WIDE * 1.7, far)
	var high := lerpf(sin(atan2(330.0, maxf(far - SQUALL_WIDE * 0.6, 20.0))), 1.75, on_top) * smoothstep(0.0, 0.6, _squall_hard)
	var narrow := 1.0 / (1.0 - cos(asin(minf(SQUALL_WIDE * 1.7 / far, 1.0))))
	_send(&"storm_at", Vector4(to.x / far, to.y / far, high, lerpf(narrow, 0.10, on_top)))
	_send(&"squall", Vector4(_squall.x, _squall.y, SQUALL_WIDE, _squall_hard))
	_send(&"bolt", Vector4(_bolt_way, flash, _bolt_shape, _bow))


## Turns the colours of this hour into those of a storm, as far as it has come. Gives back how strange the light is.
func _paint_storm(now: Dictionary) -> float:
	var strange := eerie * smoothstep(0.1, 0.7, daylight) * (1.0 - _over)
	var heavy := smoothstep(0.0, 1.0, _over)
	for part: String in _storm_day:
		now[part] = lerp(now[part], _strange[part], strange)
		now[part] = lerp(now[part], lerp(_storm_night[part], _storm_day[part], daylight), heavy)
	now.spread = lerpf(now.spread, 0.9, maxf(strange, heavy))
	return strange


## The cloud of a storm: which way its near edge lies, and how far off that and the far one are. Below 0 is behind you.
func _send_big_storm(flash: float) -> void:
	var left := _storm_lasts - _storm_t
	var near := (-_storm_t - 6.0) * (STORM_PACE if _storm_t < -6.0 else 13.0) / CLOUD_FOOT
	var far := (left + 20.0) * 13.0 / CLOUD_FOOT
	var way := -_storm_way
	if far < 0.0: # it has gone over, and stands on the other side now
		way = _storm_way
		var last := far
		far = -near
		near = -last
	_send(&"storm_at", Vector4(way.x, way.y, 0.0, 0.0))
	var there := smoothstep(0.0, 1.0, _wall) * (smoothstep(-STORM_CLEARS, -70.0, left) if left < 0.0 else 1.0)
	_send(&"wall", Vector4(there, near, clampf(far, 0.0, 60.0), _washed))
	_send(&"squall", Vector4(_squall.x, _squall.y, STORM_WIDE, _squall_hard))
	_send(&"bolt", Vector4(_bolt_way, flash, _bolt_shape * 0.999 + floorf(clampf(1.15 - _bolt_far / 1400.0, 0.0, 1.0) * 8.0), _bow))


func _light_the_world(now: Dictionary, way: Vector3, sun_light: Vector3, golden: float) -> void:
	_sun.global_basis = Basis.looking_at(-way, Vector3.UP if absf(way.y) < 0.99 else Vector3.BACK)
	var power := maxf(sun_light.x, maxf(sun_light.y, sun_light.z))
	_sun.light_color = _shown(sun_light / maxf(power, 0.0001))
	_sun.light_energy = maxf(lerpf(power, pow(power, 1.0 / 2.2), golden) if _screen else power, 0.001) # never quite out: it carries the light of the sky as well
	var haze: Vector3 = now.haze
	if _screen:
		_above.fog_light_color = _shown(haze)
	else:
		_above.fog_light_color = _shown(haze).lerp(Color(0.68, 0.76, 0.74), golden)
	_above.fog_density = 0.0009 * (1.0 - 0.6 * _washed * (1.0 - rain)) + 0.0060 * rain * (1.0 - 0.75 * storm) + STORM_AIR * storm # the sea works its own out, see ocean.gdshader
	_above.ambient_light_color = _shown((now.above as Vector3) * 1.6)
	_deep = (now.under as Vector3) * Vector3(0.026, 0.092, 0.130)
	_below.background_color = _shown(_deep)
	_below.fog_light_color = _shown(_deep)
	_below.ambient_light_color = _shown(now.under as Vector3)
	if _until_stamp <= 0.0 and not _screen: # the full version colours its haze from the sky, and needs telling to look again
		_until_stamp = 2.0
		_stamp += 1.0
		(_above.sky.sky_material as ShaderMaterial).set_shader_parameter(&"stamp", _stamp)


func _grown() -> Vector2:
	for i in GROWN.size() - 1:
		var a: Array = GROWN[i]
		var b: Array = GROWN[i + 1]
		if hour < b[0]:
			var t: float = clampf((hour - a[0]) / (b[0] - a[0]), 0.0, 1.0)
			return Vector2(lerpf(a[1], b[1], t), lerpf(a[2], b[2], t))
	return Vector2.ZERO


func _send(title: StringName, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set(title, value)


func _four(v: Vector3, last: float) -> Vector4:
	return Vector4(v.x, v.y, v.z, last)


func _power(v: Vector3, by: float) -> Vector3:
	return Vector3(pow(v.x, by), pow(v.y, by), pow(v.z, by))
