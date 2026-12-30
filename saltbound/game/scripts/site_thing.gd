class_name SiteThing
extends Area3D
## Something at one of the new places that you can use. What it is comes from "kind":
##   locker  open it and take what is in it        find   something small that somebody hid, gone once you have it
##   crank   hold the button to wind up the lamp   pump   each press is one stroke, and after a few there is fresh water
##   book    what somebody wrote down

signal drew(who: Player) ## the pump has given water

const WINDS := 4.2 ## seconds to wind the clockwork right up
const BURNS := 13.0 ## hours the lamp burns for that
const PRIMES := 4 ## strokes before the pump draws
const SIP := 7.0 ## how much a stroke of fresh water is worth to somebody thirsty
const TOO_FAR := 3.2

@export var kind := &"locker"
@export var what := "locker" ## what the prompt calls it
@export var goods := {} ## what is in it
@export var money := 0 ## and what somebody had put by
@export var says: PackedStringArray = PackedStringArray() ## for the book
@export var part: Node3D ## the lid, the crank or the handle that moves
@export var water: GPUParticles3D ## what comes out of the spout

var how_far := 0.0
var dry := false ## the pump is broken and only sucks air. See job_repair.gd

var _who: Player = null
var _strokes := 0
var _stroke := 0.0 # 1 as the handle goes down, and dies away
var _dry := 0.0 # seconds since the last stroke
var _clicks := 0
var _page := 0

@onready var sites := Sites.of(self)


func _ready() -> void:
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	if sites:
		sites.changed.connect(catch_up)
	catch_up()


func _id() -> String:
	return "%s/%s" % [owner.name if owner else &"", name]


func gone() -> bool:
	return sites != null and sites.taken.has(_id())


## Looks the way it was left.
func catch_up() -> void:
	if kind == &"find":
		visible = not gone()
	elif kind == &"locker" and part and gone():
		part.rotation_degrees.x = -72.0
	elif kind == &"crank" and sites and _who == null:
		how_far = 1.0 if sites.lamp_burns() else 0.0


func usable(who: Player) -> bool:
	match kind:
		&"locker", &"find": return not gone() and who.carrying == null
		&"crank": return sites != null and not sites.lamp_burns()
	return true


func prompt(_player: Player) -> String:
	match kind:
		&"locker": return "Open the " + what
		&"find": return "Take the " + what
		&"crank": return "Hold to wind up the lamp" if _who == null else ""
		&"pump": return "Pump. It only sucks air" if dry else ("Pump" if _strokes < PRIMES else "Pump, and drink")
		&"book": return "Read the " + what
	return ""


func use(who: Player) -> void:
	match kind:
		&"locker", &"find": _open(who)
		&"crank":
			if _who == null:
				_who = who
				_clicks = 0
		&"pump": _pump(who)
		&"book":
			if not says.is_empty():
				who.say(says[_page % says.size()], 7.0)
				who.sounds.play("page", -8.0)
				_page += 1


func _open(who: Player) -> void:
	who.pockets.add_or_drop(goods)
	if money > 0:
		Crew.of(self).earn(money)
		who.sounds.play("coins", -12.0)
		who.say("$%d, and it isn't anybody's now" % money, 4.0)
	WorldSounds.play_at(&"chest" if kind == &"locker" else &"stow", global_position, -8.0, 1.1)
	Feel.play(who, &"clunk", 0.5)
	who.sounds.play("done", -14.0)
	if part:
		create_tween().tween_property(part, ^"rotation_degrees:x", -72.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	sites.take(_id())


func _pump(who: Player) -> void:
	if _stroke > 0.45:
		return
	_stroke = 1.0
	_dry = 0.0
	_strokes += 1
	WorldSounds.play_at(&"pump_hand", global_position, -5.0, 1.0)
	Feel.play(who, &"clunk", 0.45)
	if dry:
		_strokes = 0
	elif _strokes >= PRIMES:
		drew.emit(who)
		if water:
			water.restart()
			water.emitting = true
		WorldSounds.play_at(&"splash_small", global_position + Vector3.DOWN * 0.6, -9.0, 1.1)
		if who.needs.water < 99.0:
			who.needs.drink(SIP)
			who.sounds.play("drink", -10.0)


func _physics_process(delta: float) -> void:
	match kind:
		&"crank": _wind(delta)
		&"pump":
			if _stroke > 0.0 or _strokes > 0:
				_stroke = move_toward(_stroke, 0.0, delta * 2.6)
				_dry += delta
				if _dry > 25.0:
					_strokes = 0
				if part:
					part.rotation_degrees.x = -24.0 + 52.0 * sin(clampf(_stroke, 0.0, 1.0) * PI)


func _wind(delta: float) -> void:
	if _who == null:
		return
	if not is_instance_valid(_who) or not _who.controls.held(&"interact") or _who.camera.global_position.distance_to(global_position) > TOO_FAR:
		_who = null
		return
	how_far += delta / WINDS
	if part:
		part.rotate_object_local(Vector3.BACK, -delta * TAU * 1.25)
	Feel.hold(_who, &"wind", 0.35 + how_far * 0.5)
	var n := int(how_far * 16.0)
	if n > _clicks:
		_clicks = n
		WorldSounds.play_at(&"tick", global_position, -6.0, 0.75 + how_far * 0.35)
		if n % 4 == 0:
			WorldSounds.play_at(&"valve_turn", global_position, -9.0, 1.1)
	if how_far >= 1.0:
		how_far = 1.0
		var who := _who
		_who = null
		WorldSounds.play_at(&"lift_bell", global_position, -8.0, 1.2)
		Feel.play(who, &"latch", 1.0)
		sites.lamp_until = Sites.now() + BURNS
		who.say("The lamp is wound up. It will burn until morning" if Weather.is_night() or Weather.hour > 14.0 else "The lamp is wound up. It burns once it gets dark", 4.0)
		sites.keep()
