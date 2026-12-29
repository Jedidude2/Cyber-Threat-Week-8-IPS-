class_name SpearTool
extends HandTool
## A long stick with a sharp end. Works from the deck and in the water.

const REACH := 3.1 ## metres from your eyes
const REST := 0.62 ## seconds between stabs

var _clock := 9.0
var _done := true


func in_water() -> bool:
	return true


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
	var back := Hands.at(Vector3(0.225 - 0.07 * k, -0.235 + 0.03 * k, -0.33 - 0.34 * k), Vector3(9 - 6 * k, 15 - 9 * k, 0))
	return [back, back * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.27 + 0.04 * k))] # the left hand holds further along it


func grips() -> Array[StringName]:
	return [&"hold", &"hold"]
