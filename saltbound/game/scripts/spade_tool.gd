class_name SpadeTool
extends HandTool
## A spade. Hold the button to keep digging: in, down on the handle, and the sand goes over your shoulder.

const REACH := 2.9 ## metres from your eyes
const STROKE := 1.02 ## seconds for one spadeful
const BITES := 0.34 ## when in the stroke the blade goes in
const THROWS := 0.70 ## and when the sand flies

## The right hand through one stroke: when, where, and turned how far, in degrees
const RIGHT := [
	[0.00, Vector3(0.23, -0.27, -0.30), Vector3(24, 26, -8)],
	[0.20, Vector3(0.17, -0.02, -0.22), Vector3(-26, 12, -6)],
	[0.34, Vector3(0.13, -0.17, -0.37), Vector3(-40, 8, -4)],
	[0.40, Vector3(0.13, -0.18, -0.38), Vector3(-39, 8, -4)],
	[0.58, Vector3(0.17, -0.36, -0.24), Vector3(-8, 10, -4)],
	[0.72, Vector3(0.24, -0.26, -0.24), Vector3(34, 24, -26)],
	[0.84, Vector3(0.27, -0.17, -0.20), Vector3(74, 40, -44)],
	[1.02, Vector3(0.23, -0.27, -0.30), Vector3(24, 26, -8)],
]
const LEFT_HAND := Vector3(0.0, 0.0, -0.44) ## how far down the handle the other hand is

var digging := false

var _clock := 0.0
var _bitten := false
var _thrown := false
var _hit := {}
var _said := 0.0

@onready var _load := get_parent().get_node_or_null(^"Right/SpadeInHand/Load") as Node3D


func work(delta: float) -> void:
	var c := player.controls
	_said = maxf(_said - delta, 0.0)
	if digging:
		_dig(delta)
		return
	if not player.hands.ready_to_use():
		return
	if c.take(&"use_tool", 0.2) or (c.held(&"use_tool") and _said <= 0.0):
		_start()


func put_away() -> void:
	digging = false
	_clock = 0.0
	if _load:
		_load.hide()


## Looks at the ground ahead, and sets to if it can be dug.
func _start() -> void:
	var hunt := TreasureHunt.of(player)
	_hit = look()
	var words := hunt.trouble(_hit) if hunt else "There is nothing to dig here"
	if words != "":
		if _said <= 0.0:
			_said = 1.4
			player.say(words, 2.4)
			player.sounds.play("cant", -20.0)
			player.controls.rumble(0.0, 0.2, 0.06)
		return
	digging = true
	_clock = 0.0
	_bitten = false
	_thrown = false


## What the spade would meet. A hole that is there already draws it in, so that the next spadeful goes deeper and not beside it.
func look() -> Dictionary:
	var eyes := player.camera.global_transform
	var ask := PhysicsRayQueryParameters3D.create(eyes.origin, eyes.origin - eyes.basis.z * REACH, 1 | 2 | 16, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ask)
	var hunt := TreasureHunt.of(player)
	if not hit.is_empty() and hunt:
		var hole := hunt.hole_near(hit.position, 0.95)
		if hole:
			hit.position = hole.global_position
	return hit


func _dig(delta: float) -> void:
	_clock += delta * player.needs.pace()
	if _clock >= BITES and not _bitten:
		_bitten = true
		var hunt := TreasureHunt.of(player)
		player.sounds.play("dig", -8.0, 0.05)
		player.controls.rumble(0.45, 0.25, 0.10)
		player.shake(0.10)
		var got := hunt.dig(player, _hit.position, _hit.normal)
		if _load:
			_load.visible = got != &"nothing" and got != &"wood"
	if _clock >= THROWS and not _thrown:
		_thrown = true
		if _load and _load.visible:
			_load.hide()
			var eyes := player.camera.global_transform
			SandBurst.over_shoulder(self, eyes * Vector3(0.36, -0.02, -0.62), eyes.basis)
	if _clock >= STROKE:
		digging = false
		_clock = 0.0
		if player.controls.held(&"use_tool"):
			_start()


func pose() -> Array[Transform3D]:
	var at := _right(_clock if digging else 0.0)
	return [at, at * Transform3D(Basis(Vector3.BACK, 0.4), LEFT_HAND)]


func grips() -> Array[StringName]:
	return [&"hold", &"hold"]


static func _right(t: float) -> Transform3D:
	for i in RIGHT.size() - 1:
		if t <= RIGHT[i + 1][0]:
			var k := smoothstep(0.0, 1.0, inverse_lerp(RIGHT[i][0], RIGHT[i + 1][0], t))
			if i == 1: # it goes in fast
				k = pow(inverse_lerp(RIGHT[i][0], RIGHT[i + 1][0], t), 2.2)
			var a := Hands.at(RIGHT[i][1], RIGHT[i][2])
			var b := Hands.at(RIGHT[i + 1][1], RIGHT[i + 1][2])
			return a.interpolate_with(b, k)
	return Hands.at(RIGHT[0][1], RIGHT[0][2])
