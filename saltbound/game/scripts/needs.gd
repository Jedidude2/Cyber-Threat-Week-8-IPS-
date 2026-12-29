class_name Needs
extends Node
## How one person is holding up. Both run from 0 to 100.
##
## Thirst is gentle: a full person has about ten minutes, then slows down, and only then starts to come to harm.

signal hurt(amount: float)
signal gave_out
signal drank

const PER_MINUTE := 9.0 ## how much water you use up standing about
const HARD_WORK := 1.5 ## sprinting and swimming use it this much faster
const THIRSTY := 25.0 ## below this you slow down
const DRY_HARM := 0.7 ## health lost each second with no water at all
const HEALING := 1.6 ## health gained each second, once you have had no knocks for a while
const AWAKE_FOR := 300.0 ## seconds after a rest before you can rest again

var health := 100.0
var water := 75.0
var until_tired := 0.0

var _since_hurt := 99.0
var _out := false

@onready var player: Player = get_parent()


func _physics_process(delta: float) -> void:
	if _out:
		return
	until_tired = maxf(until_tired - delta, 0.0)
	var busy := player.mode == Player.Mode.SWIM or player.velocity.length() > player.walk_speed + 0.5
	water = maxf(water - PER_MINUTE / 60.0 * (HARD_WORK if busy else 1.0) * delta, 0.0)
	_since_hurt += delta
	if water <= 0.0:
		health -= DRY_HARM * delta
	elif _since_hurt > 8.0 and water > THIRSTY:
		health = minf(health + HEALING * delta, 100.0)
	if health <= 0.0:
		_give_out()


## 1 when you are fine, less when you are parched or badly hurt. Walking and swimming are slowed by this much.
func pace() -> float:
	return lerpf(0.62, 1.0, clampf(water / THIRSTY, 0.0, 1.0)) * lerpf(0.75, 1.0, clampf(health / 30.0, 0.0, 1.0))


func drink(amount: float) -> void:
	water = minf(water + amount, 100.0)
	drank.emit()


## Tired, or badly hurt. Nobody can rest all day.
func can_rest() -> bool:
	return until_tired <= 0.0 or health <= 60.0


func harm(amount: float) -> void:
	if _out:
		return
	health -= amount
	_since_hurt = 0.0
	hurt.emit(amount)
	if health <= 0.0:
		_give_out()


func recover() -> void:
	health = 60.0
	water = maxf(water, 50.0)
	_since_hurt = 99.0
	_out = false


func _give_out() -> void:
	health = 0.0
	_out = true
	gave_out.emit()
