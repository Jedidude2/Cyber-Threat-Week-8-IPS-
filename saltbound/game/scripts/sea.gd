extends Node
## The sea. One place decides the shape of the waves, for the picture and for the physics.
##
## Ask it things like:  Sea.height_at(x, z)  or  Sea.normal_at(x, z)
## Turn the weather up or down with:  Sea.roughness = 1.6

const GRAVITY := 9.81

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

## 0 is flat calm, 1 is a fair breeze, 2 is rough.
var roughness := 1.0

## Calm water round the island: centre, then the radius where it is calmest, then where open sea starts.
var shelter_centre := Vector2(-24.0, -44.0)
var shelter_inner := 30.0
var shelter_outer := 95.0
var shelter_floor := 0.16

var time := 0.0

var _kx := PackedFloat64Array()
var _kz := PackedFloat64Array()
var _speed := PackedFloat64Array()
var _start := PackedFloat64Array()
var _dir_x := PackedFloat64Array()
var _dir_z := PackedFloat64Array()
var _height := PackedFloat64Array()
var _phase := PackedFloat64Array()


func _init() -> void:
	process_physics_priority = -1000 # before everything that floats
	process_priority = -1000
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for w: Array in WAVES:
		var k: float = TAU / w[0]
		var a := deg_to_rad(w[2])
		_dir_x.append(cos(a))
		_dir_z.append(sin(a))
		_kx.append(cos(a) * k)
		_kz.append(sin(a) * k)
		_speed.append(sqrt(GRAVITY * k))
		_height.append(w[1])
		_start.append(w[3])
		_phase.append(w[3])


func _ready() -> void:
	_send_to_shaders(time)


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
	var d := Vector2(x, z).distance_to(shelter_centre)
	return roughness * lerpf(shelter_floor, 1.0, smoothstep(shelter_inner, shelter_outer, d))


## Height of the water above still sea level, in metres.
func height_at(x: float, z: float) -> float:
	# Waves also push water sideways, so first find which bit of still water ended up here.
	var px := x
	var pz := z
	for pass_number in 3:
		var calm := calm_at(px, pz)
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
	RenderingServer.global_shader_parameter_set(&"sea_shelter", Vector4(shelter_centre.x, shelter_centre.y, shelter_inner, shelter_outer))
	RenderingServer.global_shader_parameter_set(&"sea_shelter_floor", shelter_floor)
