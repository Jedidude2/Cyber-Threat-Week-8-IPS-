class_name SpearTool
extends Node3D
## A long stick with a sharp end. Works from the deck and in the water.

const REACH := 3.1 ## metres from your eyes
const REST := 0.62 ## seconds between stabs

var _clock := 9.0
var _done := true

@onready var player: Player = owner


func work(delta: float) -> void:
	_clock += delta
	if _clock > REST and player.hands.ready_to_use() and player.controls.take(&"use_tool", 0.25):
		_clock = 0.0
		_done = false
		player.sounds.play("stab", -15.0)
	if not _done and _clock > 0.08:
		_done = true
		_strike()


func _strike() -> void:
	var from := player.camera.global_position
	var to := from - player.camera.global_basis.z * REACH
	for n in get_tree().get_nodes_in_group(&"creatures"):
		if n.call(&"touched_by", from, to, 0.30):
			n.call(&"hurt", player)
			player.controls.rumble(0.4, 0.9, 0.18)
			player.shake(0.35)
			return
	if from.y > Sea.height_at(from.x, from.z) and to.y < Sea.height_at(to.x, to.z):
		WorldSounds.play_at(&"splash_small", to, -18.0, 1.2)
		Bits.splash(self, Vector3(to.x, Sea.height_at(to.x, to.z), to.z), 0.4)


func pose() -> Array[Transform3D]:
	var k := sin(clampf(_clock / 0.10, 0.0, 1.0) * PI / 2.0) if _clock < 0.10 else 1.0 - smoothstep(0.10, 0.45, _clock)
	return [Hands.at(Vector3(0.25 - 0.10 * k, -0.215 + 0.025 * k, -0.40 - 0.48 * k), Vector3(7 - 5 * k, 8 - 5 * k, -4)),
		Hands.at(Vector3(-0.3, -0.9, -0.4), Vector3.ZERO)]
