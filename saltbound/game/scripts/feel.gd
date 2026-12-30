class_name Feel
extends Node
## What a person feels in their hands. Everyone has one of these, and it is felt only on that person's own controller.
##
##   Feel.play(who, &"chop", 0.8)       a short pattern, once. The number is how hard, and 1 is as it is written below
##   Feel.hold(who, &"band", amount)    one that goes on and changes. Call it every step for as long as it lasts
##   Feel.stop(who, &"band")            ends one
##
## Any number can go on at once. They are added up so that each one still shows and the sum never goes over the top.
## Someone with a mouse, or with the rumble turned off, sees it as pen strokes at the edge of the picture instead, and
## everybody's hands move a little. It makes no sound, so play that yourself.

## Short ones. Each moment is: seconds from the start, how hard the small quick motor turns (that is the right hand), and how
## hard the big slow one does (the left). In between it slides from one to the next. A big motor needs about 0.06 s to get going.
const PATTERNS: Dictionary[StringName, Array] = {
	# the body
	&"heartbeat": [Vector3(0.0, 0.0, 0.0), Vector3(0.02, 0.05, 0.46), Vector3(0.08, 0.03, 0.22), Vector3(0.13, 0.0, 0.0), Vector3(0.25, 0.0, 0.0), Vector3(0.27, 0.03, 0.32), Vector3(0.34, 0.02, 0.12), Vector3(0.40, 0.0, 0.0)],
	&"gasp": [Vector3(0.0, 0.10, 0.30), Vector3(0.15, 0.20, 0.20), Vector3(0.50, 0.05, 0.0), Vector3(0.70, 0.0, 0.0)],
	&"splash": [Vector3(0.0, 0.30, 0.50), Vector3(0.10, 0.30, 0.35), Vector3(0.35, 0.08, 0.08), Vector3(0.50, 0.0, 0.0)],
	&"stroke": [Vector3(0.0, 0.0, 0.05), Vector3(0.15, 0.05, 0.26), Vector3(0.40, 0.02, 0.12), Vector3(0.55, 0.0, 0.0)],
	# the spear
	&"release": [Vector3(0.0, 0.85, 0.90), Vector3(0.07, 0.60, 0.90), Vector3(0.11, 0.15, 0.25), Vector3(0.20, 0.0, 0.0)],
	&"spear_hit": [Vector3(0.0, 0.70, 1.0), Vector3(0.08, 0.50, 1.0), Vector3(0.11, 0.10, 0.12), Vector3(0.15, 0.60, 0.10), Vector3(0.19, 0.08, 0.05), Vector3(0.23, 0.52, 0.08), Vector3(0.27, 0.08, 0.04),
		Vector3(0.31, 0.44, 0.06), Vector3(0.35, 0.06, 0.03), Vector3(0.40, 0.32, 0.04), Vector3(0.45, 0.05, 0.0), Vector3(0.51, 0.20, 0.0), Vector3(0.60, 0.0, 0.0)],
	&"clean_hit": [Vector3(0.0, 0.50, 1.0), Vector3(0.10, 0.25, 0.95), Vector3(0.28, 0.02, 0.22), Vector3(0.50, 0.0, 0.0)], # dead at once: one deep knock, and then nothing
	&"stone_hit": [Vector3(0.0, 1.0, 0.80), Vector3(0.05, 0.80, 0.70), Vector3(0.07, 0.60, 0.05), Vector3(0.24, 0.20, 0.0), Vector3(0.36, 0.0, 0.0)], # the shaft rings
	&"tail_kick": [Vector3(0.0, 0.10, 0.10), Vector3(0.04, 0.35, 0.78), Vector3(0.12, 0.20, 0.45), Vector3(0.20, 0.0, 0.0)],
	&"tear": [Vector3(0.0, 0.40, 0.70), Vector3(0.10, 0.80, 0.30), Vector3(0.13, 0.0, 0.0), Vector3(0.17, 0.50, 0.0), Vector3(0.24, 0.0, 0.0)], # the point pulls out, and it is gone
	&"latch": [Vector3(0.0, 0.60, 0.55), Vector3(0.06, 0.45, 0.50), Vector3(0.09, 0.0, 0.0)], # something clicks into its place
	# lines and fish
	&"line_slip": [Vector3(0.0, 0.50, 0.0), Vector3(0.05, 0.22, 0.0), Vector3(0.09, 0.60, 0.05), Vector3(0.14, 0.20, 0.0), Vector3(0.18, 0.55, 0.0), Vector3(0.26, 0.0, 0.0)],
	&"line_snap": [Vector3(0.0, 1.0, 0.25), Vector3(0.05, 0.70, 0.55), Vector3(0.11, 0.0, 0.0)],
	&"nibble": [Vector3(0.0, 0.36, 0.0), Vector3(0.05, 0.30, 0.05), Vector3(0.08, 0.0, 0.0)],
	&"strike": [Vector3(0.0, 0.60, 0.90), Vector3(0.10, 0.40, 1.0), Vector3(0.20, 0.20, 0.40), Vector3(0.32, 0.0, 0.0)],
	&"flop": [Vector3(0.0, 0.20, 0.45), Vector3(0.05, 0.05, 0.10), Vector3(0.10, 0.25, 0.40), Vector3(0.15, 0.04, 0.08), Vector3(0.21, 0.20, 0.30), Vector3(0.28, 0.0, 0.0)],
	# harm
	&"bite": [Vector3(0.0, 1.0, 1.0), Vector3(0.16, 1.0, 1.0), Vector3(0.20, 0.35, 0.45), Vector3(0.26, 0.90, 1.0), Vector3(0.34, 0.25, 0.35), Vector3(0.42, 0.70, 0.90), Vector3(0.50, 0.20, 0.25), Vector3(0.60, 0.40, 0.50), Vector3(0.75, 0.0, 0.0)],
	&"sting": [Vector3(0.0, 1.0, 0.12), Vector3(0.06, 0.80, 0.0), Vector3(0.10, 0.22, 0.0), Vector3(0.14, 0.70, 0.0), Vector3(0.20, 0.20, 0.0), Vector3(0.26, 0.45, 0.0), Vector3(0.50, 0.10, 0.0), Vector3(0.70, 0.0, 0.0)],
	&"pinch": [Vector3(0.0, 0.90, 0.35), Vector3(0.08, 0.90, 0.35), Vector3(0.10, 0.20, 0.0), Vector3(0.25, 0.0, 0.0)],
	&"bump": [Vector3(0.0, 0.05, 0.20), Vector3(0.05, 0.15, 0.75), Vector3(0.14, 0.08, 0.50), Vector3(0.28, 0.0, 0.0)],
	&"growl": [Vector3(0.0, 0.0, 0.0), Vector3(0.20, 0.0, 0.28), Vector3(0.45, 0.04, 0.38), Vector3(0.70, 0.0, 0.25), Vector3(1.0, 0.0, 0.0)],
	&"wave": [Vector3(0.0, 0.05, 0.25), Vector3(0.10, 0.12, 0.80), Vector3(0.22, 0.10, 0.95), Vector3(0.42, 0.06, 0.45), Vector3(0.70, 0.02, 0.15), Vector3(0.90, 0.0, 0.0)], # a wave hits the raft
	# work
	&"chop": [Vector3(0.0, 0.75, 1.0), Vector3(0.06, 0.60, 0.90), Vector3(0.09, 0.25, 0.20), Vector3(0.15, 0.30, 0.08), Vector3(0.22, 0.0, 0.0)],
	&"crack": [Vector3(0.0, 0.90, 0.30), Vector3(0.04, 0.50, 0.20), Vector3(0.06, 0.10, 0.0), Vector3(0.10, 0.80, 0.40), Vector3(0.15, 0.10, 0.05), Vector3(0.19, 0.60, 0.50), Vector3(0.28, 0.0, 0.0)],
	&"thud": [Vector3(0.0, 0.15, 0.90), Vector3(0.10, 0.10, 1.0), Vector3(0.25, 0.05, 0.55), Vector3(0.50, 0.0, 0.15), Vector3(0.65, 0.0, 0.0)],
	&"dig": [Vector3(0.0, 0.30, 0.40), Vector3(0.06, 0.50, 0.30), Vector3(0.16, 0.35, 0.12), Vector3(0.26, 0.0, 0.0)],
	&"clunk": [Vector3(0.0, 0.90, 0.90), Vector3(0.06, 0.50, 0.60), Vector3(0.09, 0.50, 0.10), Vector3(0.20, 0.15, 0.0), Vector3(0.30, 0.0, 0.0)],
	&"tap": [Vector3(0.0, 0.0, 0.36), Vector3(0.05, 0.0, 0.30), Vector3(0.08, 0.0, 0.0)],
}

## Ones that go on. How hard each motor turns at an amount of 0 and of 1, how fast it flutters then in beats a second, and how
## much of it flutters: 0 is steady and 1 dies away between two beats. hold() can also be told where in a beat it is, to keep
## time with something you see.
const HOLDS: Dictionary[StringName, Dictionary] = {
	&"band": {"quick": Vector2(0.03, 0.34), "slow": Vector2(0.0, 0.15), "beats": Vector2(10.0, 16.0), "flutter": 0.30}, # rubber on the stretch
	&"strain": {"quick": Vector2(0.05, 0.50), "slow": Vector2(0.0, 0.14), "beats": Vector2(9.0, 11.0), "flutter": 0.90}, # an arm that shakes
	&"fish_run": {"quick": Vector2(0.05, 0.40), "slow": Vector2(0.06, 0.88), "beats": Vector2(2.5, 6.0), "flutter": 0.65},
	&"line_run": {"quick": Vector2(0.10, 0.55), "slow": Vector2(0.0, 0.10), "beats": Vector2(16.0, 30.0), "flutter": 0.50},
	&"reel": {"quick": Vector2(0.12, 0.32), "slow": Vector2(0.0, 0.06), "beats": Vector2(7.0, 20.0), "flutter": 1.0},
	&"saw": {"quick": Vector2(0.20, 0.45), "slow": Vector2(0.08, 0.40), "beats": Vector2(1.5, 3.5), "flutter": 0.80},
	&"creak": {"quick": Vector2(0.04, 0.40), "slow": Vector2(0.0, 0.40), "beats": Vector2(5.0, 9.0), "flutter": 0.80}, # timber about to go
	&"engine": {"quick": Vector2(0.03, 0.12), "slow": Vector2(0.08, 0.32), "beats": Vector2(8.0, 14.0), "flutter": 0.40},
	&"wind": {"quick": Vector2(0.0, 0.10), "slow": Vector2(0.02, 0.24), "beats": Vector2(0.5, 1.4), "flutter": 0.80},
}

const STRENGTHS: Array[float] = [0.0, 0.5, 1.0] ## off, soft and full. See Settings.rumble
const FORGOTTEN := 0.25 ## seconds until one that goes on dies away because nobody called hold() again
const EVERY := 0.033 ## seconds between orders to the motors
const EVERY_IN_A_BROWSER := 0.05
const LASTS := 0.12 ## each order runs a little longer than that, so if the game stops, so does the shaking
const JUMP := 0.12 ## a change bigger than this doesn't wait

var now := Vector2.ZERO ## all of it together at this moment, quick and slow, before the setting for how strong

var _playing: Array[Dictionary] = []
var _going: Dictionary[StringName, Dictionary] = {}
var _sent := Vector2.ZERO
var _sent_to: Array[int] = []
var _until_send := 0.0
var _seen := Vector2.ZERO # the same thing for the eye. It dies away more slowly
var _clock := 0.0
var _edge: ColorRect = null
var _drawn := 0 # pictures so far

static var _nothing: Variant = null # an answer for the browser when it has something to say about a controller

@onready var player: Player = get_parent()


# ---------------------------------------------------------------- for everyone to use

## A short pattern, once.
static func play(who: Player, what: StringName, strength := 1.0) -> void:
	var one := of(who)
	if one and PATTERNS.has(what) and strength > 0.0:
		one._playing.append({"what": what, "points": PATTERNS[what], "at": 0.0, "hard": strength})


## One that goes on. "amount" goes from 0 to 1. Call it every step, and it ends by itself soon after you stop.
## "beat" is where in a beat it is, in radians, for keeping time with a tail or a saw.
static func hold(who: Player, what: StringName, amount: float, beat := NAN) -> void:
	var one := of(who)
	if one == null or not HOLDS.has(what):
		return
	if amount <= 0.0:
		one._going.erase(what)
		return
	if not one._going.has(what):
		one._going[what] = {"phase": 0.0}
	var h := one._going[what]
	h.amount = clampf(amount, 0.0, 1.0)
	h.left = FORGOTTEN
	h.beat = beat


## Ends a pattern, short or long.
static func stop(who: Player, what: StringName) -> void:
	var one := of(who)
	if one:
		one._going.erase(what)
		one._playing = one._playing.filter(func(p: Dictionary) -> bool: return p.what != what)


## A plain buzz. PlayerInput.rumble() comes here.
static func buzz(who: Player, quick: float, slow: float, seconds: float) -> void:
	var one := of(who)
	if one and seconds > 0.0:
		one._playing.append({"what": &"buzz", "points": [Vector3(0.0, quick, slow), Vector3(seconds, quick, slow)], "at": 0.0, "hard": 1.0})


## The Feel of this person. There is always one.
static func of(who: Player) -> Feel:
	if who == null or not is_instance_valid(who) or not who.is_inside_tree():
		return null
	var one := who.get_node_or_null(^"Feel") as Feel
	if one == null:
		one = Feel.new()
		one.name = "Feel"
		who.add_child(one)
	return one


# ---------------------------------------------------------------- adding it up

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # it has to be there to stop the motors when the game is paused
	process_priority = 10 # straight after the hands have moved


func _exit_tree() -> void:
	_send_to_motors(Vector2.ZERO, LASTS)


func _process(delta: float) -> void:
	if get_tree().paused:
		_playing.clear()
		_going.clear()
		now = Vector2.ZERO
		if _sent != Vector2.ZERO:
			_send_to_motors(Vector2.ZERO, LASTS)
		return
	_clock += delta
	now = _add_up(delta)
	_shake_hands()
	_draw_edge(delta)
	_until_send -= delta
	var out := (now * STRENGTHS[clampi(Settings.rumble, 0, 2)]).clampf(0.0, 1.0) if player.controls.using_controller else Vector2.ZERO
	if out == Vector2.ZERO and _sent == Vector2.ZERO:
		return
	if _until_send <= 0.0 or out == Vector2.ZERO or absf(out.x - _sent.x) > JUMP or absf(out.y - _sent.y) > JUMP:
		_send_to_motors(out, maxf(LASTS, delta * 1.5))


func _add_up(delta: float) -> Vector2:
	var still := Vector2.ONE # how much of each motor is not in use yet
	for p in _playing:
		var level := _most(p.points, p.at, p.at + delta) * float(p.hard)
		p.at += delta
		still *= Vector2.ONE - level.clampf(0.0, 1.0)
	_playing = _playing.filter(func(p: Dictionary) -> bool: return p.at < (p.points[-1] as Vector3).x)
	for what: StringName in _going.keys():
		var h := _going[what]
		h.left -= delta
		if h.left <= 0.0:
			_going.erase(what)
			continue
		var how := HOLDS[what]
		var a: float = h.amount
		h.phase = fmod(float(h.phase) + TAU * lerpf(how.beats.x, how.beats.y, a) * delta, TAU)
		var beat: float = h.phase if is_nan(h.beat) else h.beat
		var part := 1.0 - float(how.flutter) * (0.5 - 0.5 * sin(beat))
		still *= Vector2.ONE - Vector2(lerpf(how.quick.x, how.quick.y, a), lerpf(how.slow.x, how.slow.y, a)) * part
	return Vector2.ONE - still


## The hardest a pattern gets between two moments. A slow computer must not step right over a knock.
static func _most(points: Array, from: float, to: float) -> Vector2:
	var out := _level(points, from).max(_level(points, to))
	for p: Vector3 in points:
		if p.x >= from and p.x <= to:
			out = out.max(Vector2(p.y, p.z))
	return out


static func _level(points: Array, at: float) -> Vector2:
	var last: Vector3 = points[0]
	if at < last.x:
		return Vector2.ZERO
	for p: Vector3 in points:
		if p.x > at:
			var t := inverse_lerp(last.x, p.x, at)
			return Vector2(lerpf(last.y, p.y, t), lerpf(last.z, p.z, t))
		last = p
	return Vector2.ZERO


# ---------------------------------------------------------------- the motors

func _send_to_motors(out: Vector2, seconds: float) -> void:
	var pads: Array[int] = []
	if player and player.controls:
		pads = player.controls.pads()
	for id in _sent_to:
		if not pads.has(id): # a different controller is being used now
			turn_motors(id, 0.0, 0.0, seconds)
	for id in pads:
		turn_motors(id, out.x, out.y, seconds)
	_sent = out
	_sent_to = pads
	_until_send = EVERY_IN_A_BROWSER if OS.has_feature("web") else EVERY


## Turns the two motors of one controller for this long. It never complains if there are none.
static func turn_motors(id: int, quick: float, slow: float, seconds: float) -> void:
	if not OS.has_feature("web"):
		if quick + slow > 0.0:
			Input.start_joy_vibration(id, quick, slow, seconds)
		else:
			Input.stop_joy_vibration(id)
		return
	# The browser version of Godot 4.8 does nothing with those, so ask the page. Chrome, Edge and Safari can do it.
	var pads: Variant = JavaScriptBridge.get_interface("navigator").getGamepads()
	var pad: Variant = pads[id] if pads else null
	var motors: Variant = pad.vibrationActuator if pad else null
	if motors == null:
		return
	var how: Variant = JavaScriptBridge.create_object("Object")
	how.duration = roundi(seconds * 1000.0) if quick + slow > 0.0 else 1
	how.weakMagnitude = quick
	how.strongMagnitude = slow
	var answer: Variant = motors.playEffect("dual-rumble", how)
	if answer: # a controller that has just been unplugged may say no
		if _nothing == null:
			_nothing = JavaScriptBridge.create_callback(func(_a: Array) -> void: pass)
		answer.call("catch", _nothing)


# ---------------------------------------------------------------- for the eye

## A knock pushes your hands back, and a buzz makes them shiver. Hands puts them where they belong again for each picture.
func _shake_hands() -> void:
	if now == Vector2.ZERO or not player.hands.visible:
		return
	player.hands.position += Vector3(sin(_clock * 171.0) * now.x * 0.0030, sin(_clock * 143.0 + 1.0) * now.x * 0.0026 - now.y * 0.006, now.y * 0.016)
	player.hands.rotation += Vector3(now.y * 0.020, 0.0, sin(_clock * 157.0 + 2.0) * now.x * 0.010)


## Is there no motor to feel it with?
func _needs_to_see() -> bool:
	return not player.controls.using_controller or Settings.rumble == 0


func _draw_edge(delta: float) -> void:
	if _edge == null:
		_edge = player.hud.get_node_or_null(^"FeelEdge") as ColorRect if player.hud else null
		if _edge == null:
			return
		_edge.material = _edge.material.duplicate() # two people may be looking at two of these
	_seen = _seen.move_toward(Vector2.ZERO, delta * 5.0).max(now)
	_drawn += 1
	var on := _needs_to_see() and _seen.x + _seen.y > 0.08
	_edge.visible = on or _drawn < 6 # the first pictures are behind a black screen, and the graphics card has to get to know it
	if on:
		var paint := _edge.material as ShaderMaterial
		paint.set_shader_parameter(&"quick", _seen.x)
		paint.set_shader_parameter(&"slow", _seen.y)
		paint.set_shader_parameter(&"aspect", _edge.size.x / maxf(_edge.size.y, 1.0))
		paint.set_shader_parameter(&"shuffle", floorf(_clock * 24.0))
