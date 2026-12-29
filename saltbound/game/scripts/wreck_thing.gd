class_name WreckThing
extends Area3D
## Something aboard the wreck that you can use. What it is comes from "kind":
##   engine  hold the button to pull its cord      socket  wants the plug or the fuse      switch  hold the button to throw it
##   locker  open it and take what is in it        torch   a light for your head           plans   the rudder and the sail
##   radio   still playing                         door    shut until the power gets to it

const HOLD_ENGINE := 2.3 ## seconds
const HOLD_SWITCH := 2.2
const TOO_FAR := 3.4

@export var kind := &"locker"
@export var which := 0 ## the number of the break it belongs to
@export var wants := &"" ## the thing that goes in the socket
@export var part: Node3D ## the door, the lid, the cord or the handle that moves
@export var body: Node3D ## the engine, which shakes
@export var goods := {} ## what is in the locker
@export var swing := Vector3.ZERO ## how far the moving part turns, in degrees

var how_far := 0.0 ## 0 to 1, for the things you hold the button for

var _who: Player = null
var _rest := Vector3.ZERO
var _home := Transform3D.IDENTITY
var _body_home := Transform3D.IDENTITY
var _sound: AudioStreamPlayer3D = null
var _start: AudioStreamPlayer3D = null
var _until_spark := 1.0
var _coughs := 0
var _t := 0.0

@onready var wreck := Wreck.of(self)


func _ready() -> void:
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	add_to_group(&"wreck_things")
	if part:
		_rest = part.rotation_degrees
		_home = part.transform
	if body:
		_body_home = body.transform
	if kind == &"radio":
		_sound = WorldSounds.loop(&"radio", self, -19.0, 2.6, 22.0)
	if kind == &"engine":
		_start = AudioStreamPlayer3D.new()
		_start.unit_size = 5.0
		_start.max_distance = 60.0
		_start.stream = WorldSounds.sound("generator_start_1")
		add_child(_start)
	catch_up()


## After a save has been read: look the way you were left.
func catch_up() -> void:
	how_far = 0.0
	match kind:
		&"engine":
			if wreck.running:
				_hum()
			elif _sound:
				_sound.queue_free()
				_sound = null
		&"switch":
			how_far = 1.0 if wreck.fixed[which] else 0.0
			_turn(how_far)
		&"locker":
			_turn(1.0 if gone() else 0.0)
		&"torch", &"plans":
			part.visible = not gone()
		&"socket":
			if part:
				part.visible = wreck.fixed[which]


func gone() -> bool:
	return wreck.taken.has(String(name))


func _turn(t: float) -> void:
	if part:
		part.rotation_degrees = _rest + swing * t


# ---------------------------------------------------------------- what people see and do

func usable(_player: Player) -> bool:
	match kind:
		&"engine": return not wreck.running
		&"switch", &"socket": return not wreck.fixed[which]
		&"radio": return true
		&"door": return not wreck.door_open
	return not gone()


func prompt(who: Player) -> String:
	match kind:
		&"engine": return "Hold to pull the cord" if _who == null else ""
		&"switch": return "Hold to throw the switch" if _who == null else ""
		&"socket":
			var has := who.carrying != null and who.carrying.kind == wants
			if wants == &"wreck_plug":
				return "Push the plug in" if has else "The plug has come out"
			return "Fit the fuse" if has else "The fuse is missing"
		&"door": return "Locked. No power gets here"
		&"locker": return "Open it"
		&"torch": return "Take the head torch"
		&"plans": return "Take the plans"
		&"radio": return "Turn on the radio" if _sound.stream_paused else "Turn off the radio"
	return ""


func use(who: Player) -> void:
	match kind:
		&"engine", &"switch":
			if _who == null:
				_who = who
				_coughs = 0
				if kind == &"switch":
					WorldSounds.play_at(&"creak", global_position, -10.0, 0.7)
		&"socket": _fit(who)
		&"locker": _empty(who)
		&"torch":
			wreck.taken.append(String(name))
			part.hide()
			who.needs.give_torch()
			who.sounds.play("switch", -12.0)
			wreck.keep()
		&"plans":
			wreck.taken.append(String(name))
			part.hide()
			var crew := Crew.of(self)
			crew.learn(&"tiller", who)
			crew.learn(&"sail", who)
			who.sounds.play("page", -8.0)
			who.sounds.play("done", -12.0)
			Feel.play(who, &"latch", 1.0)
			wreck.keep()
		&"radio":
			WorldSounds.play_at(&"switch", global_position, -12.0)
			_sound.stream_paused = not _sound.stream_paused
		&"door":
			WorldSounds.play_at(&"knock", global_position, -6.0, 0.6)
			Feel.play(who, &"tap", 1.0)


func _fit(who: Player) -> void:
	if who.carrying == null or who.carrying.kind != wants:
		who.sounds.play("cant", -14.0)
		return
	var thing := who.hand_over()
	thing.queue_free()
	if part:
		part.show()
	WorldSounds.play_at(&"switch", global_position, -2.0, 0.6)
	WorldSounds.play_at(&"spark", global_position, -8.0)
	Feel.play(who, &"clunk", 1.0)
	who.shake(0.18)
	wreck.mend(which)


func _empty(who: Player) -> void:
	wreck.taken.append(String(name))
	var left := who.pockets.add_all(goods)
	WorldSounds.play_at(&"metal_door", global_position, -13.0, 1.35)
	Feel.play(who, &"clunk", 0.4)
	create_tween().tween_property(part, ^"rotation_degrees", _rest + swing, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not left.is_empty():
		who.say("Your pockets are full", 3.0)
	wreck.keep()


# ---------------------------------------------------------------- holding the button, sparks, and the engine's noise

func _physics_process(delta: float) -> void:
	_t += delta
	if _who:
		if not is_instance_valid(_who) or not _who.controls.held(&"interact") or _who.camera.global_position.distance_to(global_position) > TOO_FAR:
			_who = null
			if _start and not wreck.running:
				_start.stop()
	match kind:
		&"engine": _pull(delta)
		&"switch": _throw(delta)
	if (kind == &"socket" or kind == &"switch") and not wreck.fixed[which] and wreck.has_power(which) and wreck.power >= wreck.ends[which] - 0.01:
		_spark(delta)


## Two coughs and then it catches.
func _pull(delta: float) -> void:
	if wreck.running:
		if body and _sound:
			body.transform = _body_home.translated_local(Vector3(sin(_t * 71.0), sin(_t * 83.0) * 0.7, sin(_t * 59.0)) * 0.0022)
		how_far = move_toward(how_far, 0.0, delta * 3.0)
	elif _who:
		how_far += delta / HOLD_ENGINE
		var n := mini(int(how_far * 3.0), 2) + 1
		if n > _coughs:
			_coughs = n
			WorldSounds.play_at(&"tug", global_position, -4.0, 1.2)
			_start.pitch_scale = [0.78, 0.86, 1.0][n - 1]
			_start.volume_db = -5.0
			_start.play(1.0 if n < 3 else 0.9)
			Feel.play(_who, &"tail_kick" if n < 3 else &"thud", 0.8)
			_who.shake(0.12 * n)
			_puff(n)
		if n < 3 and fposmod(how_far * 3.0, 1.0) > 0.55:
			_start.volume_db -= delta * 90.0 # it dies again
		if how_far >= 1.0:
			how_far = 1.0
			_who = null
			wreck.start_engine()
			_hum()
			_puff(6)
	else:
		how_far = move_toward(how_far, 0.0, delta * 2.0)
	if part: # the handle comes out and snaps back, once for each pull
		var out := sin(clampf(fposmod(how_far * 3.0, 1.0) / 0.45, 0.0, 1.0) * PI) if _who else 0.0
		part.transform = _home.translated_local(Vector3(-0.06, 0.05, -0.45) * out)
	if body and not wreck.running and _who:
		body.transform = _body_home.translated_local(Vector3(sin(_t * 40.0), sin(_t * 47.0), 0.0) * 0.006)


func _hum() -> void:
	if _sound == null:
		_sound = WorldSounds.loop(&"generator", self, -40.0, 5.0, 75.0)
		create_tween().tween_property(_sound, ^"volume_db", -9.0, 1.6)


func _puff(n: int) -> void:
	for i in n:
		Bits.splash(self, global_transform * Vector3(0.3, 0.45, 0.2), 0.25)


## It springs back if you let go too soon.
func _throw(delta: float) -> void:
	if wreck.fixed[which]:
		return
	if _who:
		how_far = minf(how_far + delta / HOLD_SWITCH * lerpf(1.25, 0.75, how_far), 1.0)
		Feel.hold(_who, &"strain", how_far)
		_turn(how_far * 0.86 + sin(_t * 60.0) * 0.012 * how_far)
		if how_far >= 1.0:
			var who := _who
			_who = null
			Feel.stop(who, &"strain")
			create_tween().tween_property(part, ^"rotation_degrees", _rest + swing, 0.07)
			WorldSounds.play_at(&"valve", global_position, -4.0, 0.7)
			WorldSounds.play_at(&"switch", global_position, 2.0, 0.5)
			Feel.play(who, &"clunk", 1.0)
			who.shake(0.3)
			wreck.mend(which)
	elif how_far > 0.0:
		how_far = move_toward(how_far, 0.0, delta * 4.0)
		_turn(how_far * 0.86)


func _spark(delta: float) -> void:
	_until_spark -= delta
	if _until_spark <= 0.0:
		_until_spark = randf_range(0.35, 1.7)
		WorldSounds.play_at(&"spark", global_position, -13.0, randf_range(0.85, 1.2))
		WreckSparks.burst(self, global_position)
