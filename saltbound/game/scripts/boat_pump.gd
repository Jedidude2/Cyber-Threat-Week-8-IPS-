class_name BoatPump
extends Bench
## A hand pump in a boat that takes on water. Press again each time the handle comes up and every stroke is a good one. Hold the
## button and it goes by itself, a bit slower.

const DOWN := 0.34 ## seconds the handle takes to go down
const UP := 0.42 ## and to come up again
const IN_TIME := 0.32 ## a press this soon after it is up keeps time
const GOOD := 0.052 ## how much of a full boat a stroke takes out if it keeps time
const POOR := 0.030

@export var boat: AdriftBoat

var _stroke := -1.0 # seconds since the handle was pushed down, or -1 while it is up
var _idle := 9.0
var _early := false
var _worth := 0.0
var _taught := false

@onready var bar: Node3D = $Bar
@onready var gush: CPUParticles3D = $Gush

var _bar_home := 0.0


func _ready() -> void:
	_bar_home = bar.position.y
	gush.emitting = false


func prompt_at(_part: StringName, _who: Player) -> String:
	if boat.water < 0.03:
		return "There is no water in it"
	return "Pump     %s" % words_for(boat.water)


static func words_for(water: float) -> String:
	if water < 0.25:
		return "a little water in it"
	if water < 0.5:
		return "up to your ankles"
	return "up to your knees" if water < 0.78 else "nearly full"


func use_at(_part: StringName, who: Player) -> void:
	if boat.going_down:
		return
	if boat.water < 0.03:
		who.sounds.play("cant", -20.0)
	elif _stroke >= 0.0:
		_early = true # it was not up yet, and that breaks the rhythm
	else:
		_push(who, GOOD if (_idle <= IN_TIME or _idle > 1.2) and not _early else POOR)
		if not _taught:
			_taught = true
			who.say("Press [%s] each time the handle comes up. Or hold it, and it goes slower" % who.controls.button_name(&"interact"), 5.0)


func _push(who: Player, worth: float) -> void:
	_stroke = 0.0
	_worth = worth
	_early = false
	var work := BenchWork.of(who)
	if work and (not work.is_busy() or work.bench != self) and not work.has_bar():
		work.begin(self)
	keep_hands(who, DOWN + UP + 0.5)
	WorldSounds.play_at(&"pump_hand" if WorldSounds.versions(&"pump_hand") > 0 else &"pump", global_position + Vector3.UP * 0.6, -10.0 if worth >= GOOD else -14.0, 1.0 if worth >= GOOD else 1.1)
	Feel.play(who, &"stroke", 1.0 if worth >= GOOD else 0.5)


## Both hands on the bar.
func hands_at(who: Player) -> Array[Transform3D]:
	var side := bar.global_basis.x.normalized()
	return [reach_to(who, bar.global_transform * Vector3(0.11, 0.10, 0), -side), reach_to(who, bar.global_transform * Vector3(-0.11, 0.10, 0), side)]


func grips_at(_who: Player) -> Array[StringName]:
	return [&"hold", &"hold"]


func _physics_process(delta: float) -> void:
	if _stroke >= 0.0:
		if _stroke < DOWN:
			boat.bail(_worth * minf(delta, DOWN - _stroke) / DOWN)
		_stroke += delta
		if _stroke >= DOWN + UP:
			_stroke = -1.0
			_idle = 0.0
	else:
		_idle += delta
		if _idle > IN_TIME and boat.water > 0.03 and not boat.going_down:
			for who in people():
				if held_on(&"bar", who):
					_push(who, POOR)
					break
		if _idle > 1.2:
			_early = false
	gush.emitting = _stroke >= 0.0 and _stroke < DOWN and boat.water > 0.02
	let_go(delta)


func _process(_delta: float) -> void:
	var low := 0.0
	if _stroke >= DOWN:
		low = 1.0 - smoothstep(0.0, 1.0, (_stroke - DOWN) / UP)
	elif _stroke >= 0.0:
		low = smoothstep(0.0, 1.0, _stroke / DOWN)
	bar.position.y = _bar_home - 0.27 * low
