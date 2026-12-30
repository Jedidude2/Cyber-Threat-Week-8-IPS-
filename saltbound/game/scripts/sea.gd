extends Node
## The sea. One place decides the shape of the waves, for the picture and for the physics.
##
## Ask it things like:  Sea.height_at(x, z)  or  Sea.normal_at(x, z)
## Turn the weather up or down with:  Sea.roughness = 1.6

const GRAVITY := 9.81
const Where := preload("res://scripts/places.gd") # by its file, because this is loaded before the names of the other scripts are known

## Each wave: length in metres, height in metres, direction in degrees, starting point.
const WAVES := [
	[38.0, 0.36, 12.0, 0.0],
	[27.0, 0.22, -24.0, 1.7],
	[17.0, 0.14, 33.0, 4.1],
	[11.0, 0.085, -11.0, 2.6],
	[7.3, 0.050, 47.0, 5.2],
	[5.1, 0.032, -41.0, 0.9],
	[3.7, 0.020, 6.0, 3.3],
	[2.6, 0.012, -64.0, 1.2],
]
## What each of them turns into in a storm: length, height, direction. The two shortest die down and two long ones rise in their place.
const STORM := [
	[38.0, 0.74, 12.0],
	[27.0, 0.42, -24.0],
	[17.0, 0.25, 33.0],
	[11.0, 0.145, -11.0],
	[7.3, 0.080, 47.0],
	[5.1, 0.045, -41.0],
	[62.0, 0.88, 20.0],
	[46.0, 0.56, -7.0],
]
const TURNS_AT := 0.12 ## the swell at which the two shortest are gone and the long ones begin
const ROOM := 8 ## places with calm water round them that the shader has room for

## 0 is flat calm, 1 is a fair breeze, 2 is rough.
var roughness := 1.0

## How far the long steep waves of a storm have built up, 0 to 1. weather.gd sets it.
var swell := 0.0:
	set(to):
		to = clampf(to, 0.0, 1.0)
		if to != swell:
			swell = to
			_shape()

var time := 0.0

var _kx := PackedFloat64Array()
var _kz := PackedFloat64Array()
var _speed := PackedFloat64Array()
var _start := PackedFloat64Array()
var _dir_x := PackedFloat64Array()
var _dir_z := PackedFloat64Array()
var _height := PackedFloat64Array()
var _phase := PackedFloat64Array()
# Calm water round some of the places in places.gd: the middle, where it is calmest, where open sea starts, and what is left of the waves.
var _calm_x := PackedFloat64Array()
var _calm_z := PackedFloat64Array()
var _calm_from := PackedFloat64Array()
var _calm_to := PackedFloat64Array()
var _calm_least := PackedFloat64Array()
var _told_shelters := false


func _init() -> void:
	process_physics_priority = -1000 # before everything that floats
	process_priority = -1000
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for some: PackedFloat64Array in [_kx, _kz, _speed, _start, _dir_x, _dir_z, _height, _phase]:
		some.resize(WAVES.size())
	for i in WAVES.size():
		_start[i] = WAVES[i][3]
		_phase[i] = WAVES[i][3]
	_shape()
	for id: StringName in Where.SHELTERS.slice(0, ROOM):
		var place: Dictionary = Where.ALL[id]
		_calm_x.append((place.at as Vector2).x)
		_calm_z.append((place.at as Vector2).y)
		_calm_from.append(place.calm)
		_calm_to.append(place.open)
		_calm_least.append(place.waves)


func _ready() -> void:
	_send_to_shaders(time)


## Something big keeps the waves off the water beside it, such as a barge. "waves" is how much of them is left there. There is only
## one of these at a time, after the places in places.gd, and  no_lee()  takes it away again.
func lee(at: Vector2, calm := 14.0, open := 46.0, waves := 0.5) -> void:
	no_lee()
	_calm_x.append(at.x)
	_calm_z.append(at.y)
	_calm_from.append(calm)
	_calm_to.append(open)
	_calm_least.append(waves)
	_told_shelters = false


func no_lee() -> void:
	for some: PackedFloat64Array in [_calm_x, _calm_z, _calm_from, _calm_to, _calm_least]:
		if some.size() > Where.SHELTERS.size():
			some.resize(Where.SHELTERS.size())
	_told_shelters = false


## Works out the waves for this much swell.
func _shape() -> void:
	for i in WAVES.size():
		var fair: Array = WAVES[i]
		var storm: Array = STORM[i]
		if fair[0] == storm[0]:
			_make_wave(i, fair[0], lerpf(fair[1], storm[1], swell), fair[2])
		elif swell < TURNS_AT: # it changes its length while there is nothing of it to be seen
			_make_wave(i, fair[0], fair[1] * (1.0 - swell / TURNS_AT), fair[2])
		else:
			_make_wave(i, storm[0], storm[1] * (swell - TURNS_AT) / (1.0 - TURNS_AT), storm[2])


func _make_wave(i: int, long: float, high: float, way: float) -> void:
	var k := TAU / long
	var a := deg_to_rad(way)
	_dir_x[i] = cos(a)
	_dir_z[i] = sin(a)
	_kx[i] = cos(a) * k
	_kz[i] = sin(a) * k
	_speed[i] = sqrt(GRAVITY * k)
	_height[i] = high
	_phase[i] = fposmod(_start[i] - _speed[i] * time, TAU)


func _physics_process(delta: float) -> void:
	time += delta
	for i in WAVES.size():
		_phase[i] = fposmod(_start[i] - _speed[i] * time, TAU)


func _process(_delta: float) -> void:
	# The picture is drawn part way between two physics steps, so the waves must be too.
	var step := 1.0 / Engine.physics_ticks_per_second
	_send_to_shaders(time - step * (1.0 - Engine.get_physics_interpolation_fraction()))


## How much of the full wave height reaches this spot.
func calm_at(x: float, z: float) -> float:
	var least := 1.0
	for i in _calm_x.size():
		var dx := x - _calm_x[i]
		var dz := z - _calm_z[i]
		var to := _calm_to[i]
		var far := dx * dx + dz * dz
		if far < to * to: # the places are far enough apart that it is hardly ever more than one
			least = minf(least, lerpf(_calm_least[i], 1.0, smoothstep(_calm_from[i], to, sqrt(far))))
	return roughness * least


## Height of the water above still sea level, in metres.
func height_at(x: float, z: float) -> float:
	# Waves also push water sideways, so first find which bit of still water ended up here.
	var px := x
	var pz := z
	var calm := calm_at(x, z) # it hardly changes in the half metre that the water is pushed
	for pass_number in (3 if swell < 0.3 else 4):
		var mx := 0.0
		var mz := 0.0
		for i in _kx.size():
			var s := sin(_kx[i] * px + _kz[i] * pz + _phase[i]) * _height[i] * calm
			mx -= _dir_x[i] * s
			mz -= _dir_z[i] * s
		px = x - mx
		pz = z - mz
	var y := 0.0
	for i in _kx.size():
		y += cos(_kx[i] * px + _kz[i] * pz + _phase[i]) * _height[i]
	return y * calm_at(px, pz)


## How fast the water itself goes to and fro up there as the waves pass, in metres a second, x and z.
func flow_at(x: float, z: float) -> Vector2:
	var out := Vector2.ZERO
	for i in _kx.size():
		var fast := cos(_kx[i] * x + _kz[i] * z + _phase[i]) * _height[i] * _speed[i]
		out += Vector2(_dir_x[i], _dir_z[i]) * fast
	return out * calm_at(x, z)


## Which way the surface faces. Good for tilting small floating things.
func normal_at(x: float, z: float, spread := 0.6) -> Vector3:
	var dx := height_at(x + spread, z) - height_at(x - spread, z)
	var dz := height_at(x, z + spread) - height_at(x, z - spread)
	return Vector3(-dx, spread * 2.0, -dz).normalized()


func _send_to_shaders(at_time: float) -> void:
	var a: Array[Vector4] = []
	for i in _kx.size():
		a.append(Vector4(_kx[i], _kz[i], _height[i] * roughness, fposmod(_start[i] - _speed[i] * at_time, TAU)))
	RenderingServer.global_shader_parameter_set(&"sea_waves_a", Projection(a[0], a[1], a[2], a[3]))
	RenderingServer.global_shader_parameter_set(&"sea_waves_b", Projection(a[4], a[5], a[6], a[7]))
	if not _told_shelters: # they hardly ever change
		_told_shelters = true
		var calm: Array[Vector4] = []
		var least: Array[float] = []
		for i in ROOM:
			var is_one := i < _calm_x.size()
			calm.append(Vector4(_calm_x[i], _calm_z[i], _calm_from[i], _calm_to[i]) if is_one else Vector4(1.0e6, 1.0e6, 1.0, 2.0))
			least.append(_calm_least[i] if is_one else 1.0)
		RenderingServer.global_shader_parameter_set(&"sea_shelters", Projection(calm[0], calm[1], calm[2], calm[3]))
		RenderingServer.global_shader_parameter_set(&"sea_shelters_b", Projection(calm[4], calm[5], calm[6], calm[7]))
		RenderingServer.global_shader_parameter_set(&"sea_shelter_least", Vector4(least[0], least[1], least[2], least[3]))
		RenderingServer.global_shader_parameter_set(&"sea_shelter_least_b", Vector4(least[4], least[5], least[6], least[7]))
