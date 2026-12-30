class_name Flare
extends Node3D
## A red flare. It goes up, hangs there under the clouds, and comes down slowly. You can see it from a long way off.
## Flare.send(near, from) lights one.

const UP := 62.0 ## metres
const RISES := 2.4 ## seconds
const BURNS := 11.0
const FALLS := 2.6 ## metres a second

var age := 0.0

var _from := Vector3.ZERO
var _drift := Vector3.ZERO
var _popped := false

@onready var ball: Node3D = $Ball
@onready var lamp: OmniLight3D = $Lamp
@onready var smoke: CPUParticles3D = $Smoke


static func send(near: Node, from: Vector3) -> Flare:
	var it: Flare = (load("res://scenes/jobs/flare.tscn") as PackedScene).instantiate()
	it._from = from
	it.position = from
	near.add_child(it)
	it.global_position = from
	WorldSounds.play_at(&"flare", from, 6.0)
	return it


func _ready() -> void:
	add_to_group(&"flares")
	var far := INF
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		far = minf(far, who.global_position.distance_to(global_position))
	var much := clampf(far * 0.012, 0.6, 3.5) # the same goes for its trail
	smoke.scale_amount_min *= much
	smoke.scale_amount_max *= much
	_drift = Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))


func _process(delta: float) -> void:
	age += delta
	var at := _from + _drift * (age / RISES)
	if age < RISES:
		at.y += UP * (1.0 - pow(1.0 - age / RISES, 2.0))
	else:
		at.y += UP - FALLS * (age - RISES)
		if not _popped:
			_popped = true
			WorldSounds.play_at(&"flare_pop", at, 8.0)
	global_position = at
	var left := RISES + BURNS - age
	var bright := smoothstep(0.0, 1.6, left) * (0.86 + 0.14 * sin(age * 31.0) * sin(age * 17.0))
	if age < RISES:
		bright *= 0.55
	var far := INF
	for who: Player in get_tree().get_nodes_in_group(&"players"):
		far = minf(far, who.global_position.distance_to(at))
	ball.scale = Vector3.ONE * maxf(bright, 0.01) * clampf(far * 0.016, 0.7, 7.0) # from far off it would be too small to see
	lamp.light_energy = 5.0 * bright
	smoke.emitting = left > 1.0
	if left < -4.0:
		queue_free()


func is_burning() -> bool:
	return age > RISES * 0.5 and age < RISES + BURNS - 1.0
