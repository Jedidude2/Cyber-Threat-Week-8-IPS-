class_name SiteLamp
extends Node3D
## A lamp that comes on by itself after dark and in bad weather, so that you find a place at night. What shines are its children.

@export var blink := 0.0 ## seconds from one flash to the next, or 0 for a lamp that stays on
@export var flash := 0.7 ## and how long each one lasts


func _process(_delta: float) -> void:
	var dark := Weather.is_night() or Weather.storm > 0.3 or Weather.daylight < 0.4
	var on := dark and (blink <= 0.0 or fposmod(Sea.time, blink) < flash)
	if visible != on:
		visible = on
