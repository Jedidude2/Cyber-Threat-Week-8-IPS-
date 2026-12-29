class_name HandTool
extends Node3D
## One tool that a person can hold. Each has a script of its own that extends this, and is a child of Camera/Hands with
## the tool's name. What it looks like is a node called "<Tool>InHand" under Hands/Right, or Left, or both.

@onready var player: Player = owner


## Every physics step while this is in your hand and up. Read player.controls here.
func work(_delta: float) -> void:
	pass


## Stop at once, whatever it was doing: you opened a menu, swapped, fell in or passed out.
func put_away() -> void:
	pass


## Can it be used while you swim?
func in_water() -> bool:
	return false


## Where the right hand and the left hand are, measured from the camera. The handle runs along z, forward is -z.
func pose() -> Array[Transform3D]:
	return [Hands.at(Vector3(0.25, -0.215, -0.46), Vector3(40, 12, -6)), Hands.AWAY]


## How the right hand and the left hand hold on. See hands.gd for the names.
func grips() -> Array[StringName]:
	return [&"hold", &"none"]
