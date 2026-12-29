class_name Queasy
extends Node
## What bad food feels like. The picture sways for a few seconds and heaves twice. A part of the player.

const LASTS := 7.0
const HEAVES: Array[float] = [0.7, 2.9] ## seconds in

var left := 0.0 ## seconds still to go

var _hurt_at := -1

@onready var player: Player = get_parent()


func _ready() -> void:
	process_priority = 5 # after your eyes have moved and before your hands follow them
	var needs := player.get_node(^"Needs") as Needs
	needs.hurt.connect(func(_amount: float) -> void: _hurt_at = Engine.get_physics_frames())
	needs.ate.connect(func(kind: StringName) -> void:
		if _hurt_at == Engine.get_physics_frames() and Catalogue.FOOD.get(kind, {}).has("sick"): # it hurt as it went down
			begin())


func begin() -> void:
	left = LASTS


func _process(delta: float) -> void:
	if left <= 0.0:
		return
	var before := LASTS - left
	left = maxf(left - delta, 0.0)
	var t := LASTS - left
	var much := smoothstep(0.0, 0.5, t) * smoothstep(0.0, 3.0, left)
	var heave := 0.0
	for h in HEAVES:
		if before < h and t >= h:
			player.sounds.play("gasp", -20.0, 0.05, 0.6)
			player.controls.rumble(0.35, 0.1, 0.25)
			player.shake(0.35)
		heave += exp(-pow((t - h - 0.12) * 7.0, 2.0))
	var eyes := player.camera
	eyes.rotate_object_local(Vector3.FORWARD, (0.075 * sin(t * 2.1) + 0.02 * sin(t * 5.3)) * much)
	eyes.rotate_object_local(Vector3.RIGHT, 0.045 * sin(t * 1.55 + 1.0) * much - 0.16 * heave)
