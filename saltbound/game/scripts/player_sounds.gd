class_name PlayerSounds
extends Node
## What one player hears of themselves: footsteps, landings, splashes, swimming.
## Every file is equally loud to the ear (tools/make_sounds.py sees to that), so the numbers here set the balance.
## Any short sound in assets/audio can be played by its name, and a name with no file is simply silent.

const STEP := {&"wood": -14.0, &"sand": -14.0, &"grass": -15.0, &"water": -15.0} ## decibels, at a walk

@onready var player: Player = get_parent()

var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}
var _stroke := 0.0
var _left_foot := false


func _ready() -> void:
	for i in 10:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_voices.append(v)
	player.stepped.connect(_on_stepped)
	player.jumped.connect(func() -> void: _on_stepped(player.ground(), -3.0))
	player.landed.connect(_on_landed)
	player.splashed.connect(func(speed: float) -> void:
		play("splash_big" if speed > 3.0 else "splash_small", clampf(-14.0 + speed * 0.9, -13.0, -5.0)))
	player.climbed.connect(func() -> void: play("climb", -12.0))


func _process(delta: float) -> void:
	if player.mode != Player.Mode.SWIM:
		_stroke = 0.7
		return
	var speed := player.velocity.length()
	if speed > 0.6:
		_stroke += delta * clampf(speed / 2.8, 0.6, 1.5)
		if _stroke > 1.15:
			_stroke = 0.0
			play("swim", -23.0 if player.eyes_under else -16.0, 0.1)


## Plays one version of a sound, never the same one twice in a row.
func play(kind: String, loud := 0.0, spread := 0.07, pitch := 1.0) -> void:
	var many := WorldSounds.versions(kind)
	if many == 0:
		return
	var n := randi() % many
	if many > 1 and n == _last.get(kind, -1):
		n = (n + 1) % many
	_last[kind] = n
	var v := _voices[_next]
	_next = (_next + 1) % _voices.size()
	v.stream = WorldSounds.sound("%s_%d" % [kind, n + 1])
	v.volume_db = loud
	v.pitch_scale = pitch * randf_range(1.0 - spread, 1.0 + spread)
	v.play()


## One foot always lands a little heavier than the other, and no two steps are quite the same.
func _on_stepped(ground: StringName, louder := 0.0) -> void:
	_left_foot = not _left_foot
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var loud: float = STEP[ground] + clampf((speed - player.walk_speed) * 1.4, -7.0, 3.5) + louder
	play("step_" + ground, loud + randf_range(-1.5, 0.5) - (1.0 if _left_foot else 0.0), 0.05, 0.96 if _left_foot else 1.02)


func _on_landed(speed: float) -> void:
	var ground := player.ground()
	var loud := clampf(-17.0 + speed * 1.2, -15.0, -5.0)
	if ground == &"water":
		play("splash_small", loud)
	else:
		play("land_wood" if ground == &"wood" else "land_sand", loud)
