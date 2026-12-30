class_name GuideGull
extends Clue
## A gull on a buoy that isn't on any chart. Come close and it gives you a look, takes off, and flies to where it gets its scraps,
## which is where you want to be. The mark on the compass goes with it.

enum Doing { SITS, FLIES, CIRCLES }

const NERVE := 13.0 ## metres
const PACE := 6.5 ## metres a second. A raft can't keep up, but it can see where it goes
const HIGH := 11.0
const ROUND := 9.0 ## metres, the circle it flies when it gets there

var doing := Doing.SITS
var at := Vector3.ZERO ## the bird

var _yaw := 0.0
var _bank := 0.0
var _beat := 0.0
var _clock := 0.0
var _until_call := 2.0
var _from := Vector3.ZERO

@onready var buoy: Node3D = $Buoy
@onready var perch: Node3D = $Buoy/Perch
@onready var bird: MultiMeshInstance3D = $Bird


func _ready() -> void:
	bird.top_level = true
	bird.global_transform = Transform3D.IDENTITY
	bird.multimesh = bird.multimesh.duplicate()
	at = perch.global_position


func words() -> String:
	return "Only a buoy with a gull on it, and it isn't on the chart" if doing == Doing.SITS else "The gull knows something. Go after it"


func mark(told: Vector3) -> Vector3:
	return told if doing == Doing.SITS else Vector3(at.x, 0.0, at.z)


func spent() -> void:
	doing = Doing.CIRCLES
	at = to + Vector3(ROUND, HIGH, 0.0)


func prompt(_who: Player) -> String:
	return "Shoo it off" if doing == Doing.SITS else ""


func use(_who: Player) -> void:
	_take_off()


func _take_off() -> void:
	if doing != Doing.SITS:
		return
	doing = Doing.FLIES
	_from = at
	_clock = 0.0
	WorldSounds.play_at(&"gull", at, -6.0, 1.1)
	twist.job.tell_all("Off it goes. Follow the gull", 4.0)
	twist.job.jobs.changed()


func _process(delta: float) -> void:
	_clock += delta
	_until_call -= delta
	if _until_call <= 0.0:
		_until_call = randf_range(4.0, 8.0)
		WorldSounds.play_at(&"gull", at, -13.0, randf_range(1.0, 1.15))
	var fold := 0.0
	var hard := 0.5
	var pitch := 0.0
	match doing:
		Doing.SITS:
			at = perch.global_position
			fold = 1.0
			hard = 0.0
			var who := twist.job.nearest(at) if twist else null
			if who:
				var off := who.global_position - at
				_yaw = lerp_angle(_yaw, atan2(-off.x, -off.z) + 0.9 * sin(_clock * 0.7), 1.0 - exp(-2.0 * delta))
				if off.length() < NERVE:
					_take_off()
		Doing.FLIES:
			var goes := Vector3(to.x, HIGH, to.z) - at
			var flat := Vector2(goes.x, goes.z)
			_turn_to(atan2(-flat.x, -flat.y), delta)
			var climb := clampf((HIGH - at.y) * 0.5, -1.5, 2.4)
			pitch = climb * 0.12
			at += Vector3(-sin(_yaw) * PACE, climb, -cos(_yaw) * PACE) * delta
			hard = 1.0 if _clock < 3.0 else 0.35 + 0.35 * sin(_clock * 0.8)
			if flat.length() < ROUND * 1.5:
				doing = Doing.CIRCLES
				twist.call(&"_learn", null)
		Doing.CIRCLES:
			var out := Vector2(at.x - to.x, at.z - to.z)
			var ahead := out.rotated(-0.5).normalized() * ROUND + Vector2(to.x - at.x, to.z - at.z)
			_turn_to(atan2(-ahead.x, -ahead.y), delta)
			at += Vector3(-sin(_yaw), 0.0, -cos(_yaw)) * PACE * 0.8 * delta
			at.y = lerpf(at.y, HIGH + sin(_clock * 0.5) * 1.5, delta)
			hard = maxf(sin(_clock * 0.9), 0.0) * 0.5
	_beat = fposmod(_beat + delta * 2.6 * (0.35 + hard), 1.0)
	bird.multimesh.set_instance_transform(0, Transform3D(Basis.from_euler(Vector3(pitch, _yaw, _bank)), at))
	bird.multimesh.set_instance_custom_data(0, Color(_beat, hard, fold, 0.0))


func _turn_to(want: float, delta: float) -> void:
	var by := clampf(angle_difference(_yaw, want), -0.9 * delta, 0.9 * delta)
	_yaw += by
	_bank = lerpf(_bank, clampf(by / maxf(delta, 0.0001), -0.8, 0.8) * 0.7, 1.0 - exp(-3.0 * delta))
