class_name BoltThief
extends Node3D
## A gull that likes shiny things. It comes down while you work, takes a bolt out of your fingers and sits down with it a little
## way off. Go after it and it drops the bolt. See job_repair.gd.

signal dropped(where: Vector3) ## it has let go of the bolt, which lies here now

enum Doing { COMES, TAKES_OFF, SITS, LEAVES }

const PACE := 7.5 ## metres a second
const NERVE := 3.4 ## metres
const FROM := Vector3(9.0, 8.0, 12.0) ## where it comes from, measured from the bolt

var doing := Doing.COMES
var at := Vector3.ZERO ## the bird
var bolt_at := Vector3.ZERO ## where the bolt was
var perch := Vector3.ZERO ## where it sits down with it
var below := Vector3.ZERO ## and where the bolt lands

var _yaw := 0.0
var _bank := 0.0
var _beat := 0.0
var _clock := 0.0
var _until_call := 0.6

@onready var bird: MultiMeshInstance3D = $Bird
@onready var bolt: Node3D = $Bolt


## If it is put back from a file it sits there already.
static func make(home: Node, from: Vector3, sits: Vector3, lands: Vector3, already: bool) -> BoltThief:
	var g := (load("res://scenes/jobs/bolt_thief.tscn") as PackedScene).instantiate() as BoltThief
	g.bolt_at = from
	g.perch = sits
	g.below = lands
	g.at = sits if already else from + FROM
	g.doing = Doing.SITS if already else Doing.COMES
	home.add_child(g)
	return g


func _ready() -> void:
	bird.top_level = true
	bird.global_transform = Transform3D.IDENTITY
	bird.multimesh = bird.multimesh.duplicate()
	bolt.top_level = true
	bolt.visible = doing == Doing.SITS


func _process(delta: float) -> void:
	_clock += delta
	_until_call -= delta
	if _until_call <= 0.0:
		_until_call = randf_range(2.5, 5.0)
		WorldSounds.play_at(&"gull", at, -9.0, randf_range(1.0, 1.15))
	var fold := 0.0
	var hard := 0.8
	var pitch := 0.0
	match doing:
		Doing.COMES:
			pitch = -0.35
			if _fly_to(bolt_at, delta, 1.35):
				doing = Doing.TAKES_OFF
				bolt.show()
				WorldSounds.play_at(&"gull", at, -3.0, 1.2)
				WorldSounds.play_at(&"spanner", at, -9.0, 1.4)
		Doing.TAKES_OFF:
			pitch = 0.25
			if _fly_to(perch, delta, 1.0):
				doing = Doing.SITS
				_clock = 0.0
		Doing.SITS:
			at = perch
			fold = 1.0
			hard = 0.0
			var who := _nearest()
			if who:
				var off := who.global_position - at
				_yaw = lerp_angle(_yaw, atan2(-off.x, -off.z) + 0.7 * sin(_clock * 1.3), 1.0 - exp(-3.0 * delta))
				if Vector2(off.x, off.z).length() < NERVE and absf(off.y) < 2.6 and _clock > 0.5:
					_drop()
		Doing.LEAVES:
			pitch = 0.2
			if _fly_to(perch + Vector3(-30.0, 22.0, 34.0), delta, 1.0) or _clock > 12.0:
				bird.hide() # the bolt stays where it is until somebody has it
				set_process(false)
	_beat = fposmod(_beat + delta * 2.6 * (0.35 + hard), 1.0)
	var where := Transform3D(Basis.from_euler(Vector3(pitch, _yaw, _bank)), at)
	bird.multimesh.set_instance_transform(0, where)
	bird.multimesh.set_instance_custom_data(0, Color(_beat, hard, fold, 0.0))
	if bolt.visible and doing != Doing.LEAVES:
		bolt.global_transform = where * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.23 if doing == Doing.SITS else 0.06, -0.34))


## True when it is there.
func _fly_to(to: Vector3, delta: float, fast: float) -> bool:
	var goes := to - at
	var step := PACE * fast * delta
	if goes.length() <= step * 1.5:
		at = to
		_bank = 0.0
		return true
	var want := atan2(-goes.x, -goes.z)
	var by := clampf(angle_difference(_yaw, want), -5.0 * delta, 5.0 * delta)
	_yaw += by
	_bank = lerpf(_bank, clampf(by / maxf(delta, 0.0001), -1.0, 1.0) * 0.6, 1.0 - exp(-4.0 * delta))
	at += goes.normalized() * step
	return false


func _drop() -> void:
	doing = Doing.LEAVES
	_clock = 0.0
	WorldSounds.play_at(&"gull", at, -4.0, 1.25)
	var from := bolt.global_position
	var t := create_tween()
	t.tween_method(func(k: float) -> void: bolt.global_position = from.lerp(below, k) + Vector3.UP * 0.3 * sin(k * PI), 0.0, 1.0, 0.45)
	t.tween_callback(func() -> void:
		WorldSounds.play_at(&"spanner", below, -7.0, 1.6)
		dropped.emit(below))


func _nearest() -> Player:
	var best: Player = null
	var least := INF
	for p: Player in get_tree().get_nodes_in_group(&"players"):
		var far := p.global_position.distance_to(at)
		if far < least:
			least = far
			best = p
	return best
