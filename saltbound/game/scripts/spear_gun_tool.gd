class_name SpearGunTool
extends HuntTool
## The spear gun. One shot, a long way, and then work: wind the shaft in, brace the gun against your hip and pull the bands
## back in two goes. Hold the aim button to look along it.

const LOADS := 2.0 ## seconds for both pulls, if you keep still
const WINDS := 3.6 ## metres of line a second
const POINT := Vector3(0.0, 0.0, -1.185) ## where the point is on the shaft's model
const LEAN := 72.0 ## degrees. A fist round the grip points up, and the gun points forward
const FRONT := -0.77 ## where the bands are tied on, measured from the grip
const LIE := 0.095 ## and how high they lie
const RELAXED := 0.25 ## how long they are at rest, at the first notch and at the second
const NOTCHES: Array[float] = [0.495, 0.775]

var loaded := 0.0 ## 0 to 1. At a half the first notch holds, and at 1 it is ready

var _fresh := false # the button has been let go since it was loaded
var _aims := 0.0
var _kick := 0.0
var _until_click := 0.0
var _loading := false

@onready var in_hand: Node3D = $"../Right/SpearGunInHand"
@onready var _shaft_in_it: Node3D = in_hand.get_node(^"Shaft")
@onready var _band: Node3D = in_hand.get_node(^"Band")
@onready var _wire: Node3D = in_hand.get_node(^"Wire")


func _ready() -> void:
	super()
	drives = 2.0
	held_as = &"spear_gun"


func line_start() -> Vector3:
	return in_hand.global_transform * Vector3(0.0, 0.085, FRONT - 0.03)


func work(delta: float) -> void:
	var c := player.controls
	var nerves := Nerves.of(player)
	var hunt := Hunt.of(self)
	var aiming := c.held(&"aim") and not shaft.is_out() and in_arms == null and not _loading
	_aims = move_toward(_aims, 1.0 if aiming else 0.0, delta * 5.0)
	_kick = move_toward(_kick, 0.0, delta * 3.5)
	_loading = false
	if in_arms:
		if _arms_for > 0.5 and c.take(&"use_tool", 0.2):
			_hang_it()
		return
	if fighting():
		_pull = c.held(&"use_tool")
		return
	if shaft.is_out():
		if c.held(&"use_tool"):
			_wind_in(delta)
		elif hunt and shaft.state in [SpearShaft.State.STUCK, SpearShaft.State.ADRIFT]:
			hunt.tell(player, "wind", "Hold [%s] to wind the shaft back in" % c.button_name(&"use_tool"))
		return
	if not player.hands.ready_to_use():
		return
	if loaded < 1.0:
		if hunt:
			hunt.tell(player, "load", "Hold [%s] to brace it on your hip and pull the bands back. It is quicker if you keep still" % c.button_name(&"use_tool"))
		if c.held(&"use_tool"):
			_load_it(delta)
		else: # it slips back to the last notch
			loaded = 0.5 if loaded >= 0.5 else move_toward(loaded, 0.0, delta * 3.0)
		power = loaded
		_fresh = false
		c.take(&"use_tool", 9.0) # this press was for loading
		return
	power = 0.0
	nerves.aim(lerpf(0.55, 1.0, _aims), 1.0 + 0.42 * _aims)
	if not c.held(&"use_tool"):
		_fresh = true
	if _fresh and c.take(&"use_tool", 0.2):
		_fire(hunt)


func _load_it(delta: float) -> void:
	_loading = true
	var was := loaded
	var part := fmod(loaded, 0.5) * 2.0
	if part < 0.02:
		_sound(&"band_stretch", &"throw", -15.0, 0.75 if loaded < 0.5 else 0.68)
	loaded = minf(loaded + delta / LOADS / (1.0 + 0.9 * clampf(player.effort, 0.0, 1.5)), 1.0)
	Feel.hold(player, &"band", 0.25 + 0.75 * part)
	if part > 0.6:
		Feel.hold(player, &"strain", (part - 0.6) * (1.0 if was < 0.5 else 1.8))
	if (was < 0.5 and loaded >= 0.5) or (was < 1.0 and loaded >= 1.0):
		Feel.play(player, &"latch", 1.0 if loaded >= 1.0 else 0.8)
		player.sounds.play("metal_door" if WorldSounds.versions(&"switch") == 0 else "switch", -13.0, 0.03, 0.8 if loaded >= 1.0 else 0.95)
		player.shake(0.10)


func _wind_in(delta: float) -> void:
	if shaft.state not in [SpearShaft.State.STUCK, SpearShaft.State.ADRIFT]:
		return
	if shaft.state == SpearShaft.State.STUCK:
		Feel.play(player, &"line_slip", 0.7)
		SpearBits.sand(self, shaft.point(), 0.6)
	shaft.wind(WINDS * delta, line_start())
	_pulls += delta / PULL_EVERY
	Feel.hold(player, &"reel", 0.6)
	_until_click -= delta
	if _until_click <= 0.0:
		_until_click = PULL_EVERY * 0.5
		player.sounds.play("tug", -22.0, 0.08, 1.1)


func _fire(hunt: Hunt) -> void:
	var from := _shaft_in_it.global_transform * Transform3D(Basis.IDENTITY, POINT)
	loaded = 0.0
	_fresh = false
	_kick = 1.0
	Feel.play(player, &"release")
	player.shake(0.22)
	_sound(&"spear_shot", &"throw", -8.0, 0.85)
	shaft.shoot(from, _aim_point(shaft.line_long + 1.5), 1.0, line_start())
	if hunt:
		hunt.noise(player.camera.global_position, 0.3)


# ---------------------------------------------------------------- how it looks

func _process(delta: float) -> void:
	super(delta)
	_shaft_in_it.visible = not shaft.is_out()
	var long := RELAXED
	if loaded >= 1.0:
		long = NOTCHES[1]
	elif loaded >= 0.5:
		long = lerpf(NOTCHES[0], NOTCHES[1], smoothstep(0.0, 1.0, (loaded - 0.5) * 2.0))
	elif loaded > 0.0:
		long = lerpf(RELAXED, NOTCHES[0], smoothstep(0.0, 1.0, loaded * 2.0))
	var thin := lerpf(1.15, 0.80, inverse_lerp(RELAXED, NOTCHES[1], long))
	_band.scale = Vector3(1.0, thin, long)
	_band.position = Vector3(0.0, LIE - (0.012 if loaded <= 0.0 else 0.0), FRONT)
	_wire.position = _band.position + Vector3(0.0, 0.0, long)


## Where the gun is, measured from the eyes, pointing along -z.
func _gun() -> Transform3D:
	if _loading or (loaded > 0.0 and loaded < 1.0): # the back end against your hip, the front end up in front of you
		var heave := sin(minf(fmod(loaded, 0.5) * 2.0, 1.0) * PI) if _loading else 0.0 # it gives a little under the pull
		return Hands.at(Vector3(0.10, -0.300 - 0.012 * heave, -0.21 + 0.02 * heave), Vector3(26.0 + 3.0 * heave, 13, 8)) # any further out and you would see your own elbow
	var k := smoothstep(0.0, 1.0, _aims)
	var low := Hands.at(Vector3(0.20, -0.245, -0.33), Vector3(5, 7, 0))
	var high := Hands.at(Vector3(0.006, -0.158, -0.24), Vector3(0.6, 0, 0))
	var g := low.interpolate_with(high, k)
	g.origin += Vector3(0.0, 0.020, 0.075) * _kick
	return g * Transform3D(Basis(Vector3.RIGHT, 0.12 * _kick), Vector3.ZERO)


func pose() -> Array[Transform3D]:
	if in_arms:
		return _arms_round_it()
	var gun := _gun()
	var right := gun * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(LEAN)), Vector3.ZERO)
	if fighting() or (shaft.is_out() and shaft.state != SpearShaft.State.FLYING): # the gun hangs from one hand and the other one works the line
		gun = Hands.at(Vector3(0.24, -0.29, -0.28), Vector3(4, 9, -10))
		right = gun * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(LEAN)), Vector3.ZERO)
		var pull := _haul(_pulls)
		return [right, gun * Transform3D(Basis(Vector3.UP, deg_to_rad(8.0)), Vector3(-0.055 - 0.05 * float(pull[1]), 0.10, -0.42 - float(pull[0]) * 1.1))]
	if _loading or (loaded > 0.0 and loaded < 1.0): # the left hand has the wire
		return [right, gun * Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), _wire.position + Vector3(-0.015, 0.020, 0.030))]
	return [right, gun * Transform3D(Basis.IDENTITY, Vector3(0.003, 0.074, -0.30))] # under the fore end


func grips() -> Array[StringName]:
	if in_arms:
		return [&"thick", &"cradle"]
	if fighting() or (shaft.is_out() and shaft.state != SpearShaft.State.FLYING):
		return [&"hold", &"rest" if _haul(_pulls)[1] > 0.25 else &"fist"]
	if _loading or (loaded > 0.0 and loaded < 1.0):
		return [&"hold", &"fist"]
	return [&"hold", &"fore"]
